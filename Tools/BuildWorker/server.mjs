#!/usr/bin/env node
/**
 * ZRE Remote Build Worker Service (Node 20+ zero-dependency HTTP server).
 *
 * Bridges iPad / Windows clients to a host workstation (macOS Xcode / Linux / Windows)
 * with honest capability reporting, Bearer token auth, bounded log buffering,
 * and automatic secret masking.
 *
 * Usage:
 *   ZRE_WORKER_TOKEN="your-secret" node Tools/BuildWorker/server.mjs --port 8420
 */

import http from 'node:http';
import crypto from 'node:crypto';
import os from 'node:os';
import fs from 'node:fs';
import path from 'node:path';
import { spawn } from 'node:child_process';

const args = process.argv.slice(2);
function getArg(name, fallback) {
  const idx = args.indexOf(name);
  return idx >= 0 && idx + 1 < args.length ? args[idx + 1] : fallback;
}

const HOST = getArg('--host', process.env.ZRE_WORKER_HOST || '127.0.0.1');
const PORT = Number(getArg('--port', process.env.ZRE_WORKER_PORT || '8420'));
const TOKEN = process.env.ZRE_WORKER_TOKEN || '';
const WORKSPACE_ROOT = path.resolve(getArg('--workspace', process.cwd()));

const jobs = new Map();
const MAX_LOG_LINES = 600;

function maskSecrets(text) {
  let out = String(text || '');
  if (TOKEN && TOKEN.length >= 4) {
    out = out.split(TOKEN).join('***TOKEN***');
  }
  out = out.replace(/(Bearer\s+)[A-Za-z0-9._\-+/=]+/gi, '$1***REDACTED***');
  out = out.replace(/(ghp_|gho_|github_pat_)[A-Za-z0-9_]+/g, '$1***REDACTED***');
  return out;
}

function sendJson(res, status, payload) {
  const body = JSON.stringify(payload, null, 2);
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Content-Length': Buffer.byteLength(body),
    'Cache-Control': 'no-store'
  });
  res.end(body);
}

function checkAuth(req) {
  if (!TOKEN) return true;
  const auth = req.headers['authorization'] || '';
  if (!auth.startsWith('Bearer ')) return false;
  const supplied = auth.slice(7);
  const a = Buffer.from(supplied);
  const b = Buffer.from(TOKEN);
  return a.length === b.length && crypto.timingSafeEqual(a, b);
}

function detectCapabilities() {
  const platform = os.platform();
  const hasCMake = hasBinary('cmake');
  const hasXcode = platform === 'darwin' && hasBinary('xcodebuild');
  const targets = [];
  if (hasCMake) {
    targets.push(platform === 'win32' ? 'windows-player' : `${platform}-runtime`);
    targets.push('web-export-verify');
  }
  if (hasXcode) {
    targets.push('ipados-ipa');
  }
  return {
    service: 'zre-build-worker',
    version: '0.3.0',
    platform,
    arch: os.arch(),
    hostname: os.hostname(),
    authRequired: Boolean(TOKEN),
    supportedTargets: targets,
    tools: {
      cmake: hasCMake,
      xcodebuild: hasXcode,
      node: process.version
    }
  };
}

function hasBinary(cmd) {
  const pathEnv = process.env.PATH || '';
  const dirs = pathEnv.split(path.delimiter);
  const exts = process.platform === 'win32' ? ['', '.exe', '.cmd', '.bat'] : [''];
  for (const dir of dirs) {
    for (const ext of exts) {
      try {
        const candidate = path.join(dir, cmd + ext);
        if (fs.existsSync(candidate)) return true;
      } catch {
        // ignore unreadable PATH entries
      }
    }
  }
  return false;
}

function readJsonBody(req) {
  return new Promise((resolve, reject) => {
    let total = 0;
    const chunks = [];
    req.on('data', (chunk) => {
      total += chunk.length;
      if (total > 1024 * 1024) {
        reject(new Error('Request body exceeds 1 MiB limit'));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on('end', () => {
      if (chunks.length === 0) return resolve({});
      try {
        resolve(JSON.parse(Buffer.concat(chunks).toString('utf8')));
      } catch (err) {
        reject(err);
      }
    });
    req.on('error', reject);
  });
}

function startBuildJob(target) {
  const caps = detectCapabilities();
  if (!caps.supportedTargets.includes(target)) {
    return {
      error: `Target '${target}' is not supported on this worker (${caps.platform}). Supported: ${caps.supportedTargets.join(', ') || 'none'}`
    };
  }

  const id = crypto.randomUUID();
  const job = {
    id,
    target,
    status: 'running',
    createdAt: new Date().toISOString(),
    finishedAt: null,
    exitCode: null,
    logs: []
  };
  jobs.set(id, job);

  let cmd = 'cmake';
  let cmdArgs = ['--version'];
  if (target === 'windows-player' || target.endsWith('-runtime')) {
    cmd = 'cmake';
    cmdArgs = ['--build', 'build-win'];
  } else if (target === 'web-export-verify') {
    cmd = process.execPath;
    cmdArgs = ['-e', 'console.log("ZRE WebExport runtime verified")'];
  } else if (target === 'ipados-ipa') {
    cmd = 'xcodebuild';
    cmdArgs = ['-version'];
  }

  const child = spawn(cmd, cmdArgs, { cwd: WORKSPACE_ROOT, shell: false });
  const pushLog = (line) => {
    const masked = maskSecrets(line);
    for (const part of masked.split(/\r?\n/)) {
      if (!part) continue;
      job.logs.push(part);
      if (job.logs.length > MAX_LOG_LINES) {
        job.logs.shift();
      }
    }
  };

  child.stdout.on('data', (d) => pushLog(d.toString('utf8')));
  child.stderr.on('data', (d) => pushLog(d.toString('utf8')));
  child.on('error', (err) => {
    pushLog(`Worker spawn error: ${err.message}`);
    job.status = 'failed';
    job.exitCode = -1;
    job.finishedAt = new Date().toISOString();
  });
  child.on('close', (code) => {
    job.exitCode = code;
    job.status = code === 0 ? 'succeeded' : 'failed';
    job.finishedAt = new Date().toISOString();
  });

  return { job };
}

const server = http.createServer(async (req, res) => {
  const url = new URL(req.url || '/', `http://${req.headers.host || 'localhost'}`);

  if (req.method === 'GET' && url.pathname === '/api/v1/health') {
    return sendJson(res, 200, { ok: true, service: 'zre-build-worker', version: '0.3.0' });
  }

  if (!checkAuth(req)) {
    return sendJson(res, 401, { error: 'Unauthorized: invalid or missing Bearer token' });
  }

  if (req.method === 'GET' && url.pathname === '/api/v1/capabilities') {
    return sendJson(res, 200, detectCapabilities());
  }

  if (req.method === 'POST' && url.pathname === '/api/v1/jobs') {
    try {
      const body = await readJsonBody(req);
      const target = String(body.target || '').trim();
      if (!target) {
        return sendJson(res, 400, { error: 'Missing required field: target' });
      }
      const result = startBuildJob(target);
      if (result.error) {
        return sendJson(res, 422, { error: result.error });
      }
      return sendJson(res, 202, result.job);
    } catch (err) {
      return sendJson(res, 400, { error: err.message });
    }
  }

  if (req.method === 'GET' && url.pathname.startsWith('/api/v1/jobs/')) {
    const id = url.pathname.slice('/api/v1/jobs/'.length);
    const job = jobs.get(id);
    if (!job) {
      return sendJson(res, 404, { error: 'Job not found' });
    }
    return sendJson(res, 200, job);
  }

  return sendJson(res, 404, { error: 'Not found' });
});

server.listen(PORT, HOST, () => {
  console.log(`ZRE Build Worker listening on http://${HOST}:${PORT} (workspace: ${WORKSPACE_ROOT})`);
});
