#include "Core/Exporter.hpp"
#include "Core/Json.hpp"
#include "Core/PathUtil.hpp"
#include "Core/Validator.hpp"

#include <filesystem>
#include <fstream>
#include <iomanip>
#include <sstream>

namespace zre {

namespace fs = std::filesystem;

std::string ExportReport::ToJson() const {
    JsonValue j = JsonValue::MakeObject();
    j["success"] = success;
    j["outputDir"] = outputDir;
    j["webExportDir"] = webExportDir;
    j["manifestChecksum"] = manifestChecksum;
    j["fileCount"] = fileCount;
    JsonValue fa = JsonValue::MakeArray();
    for (const auto& f : exportedFiles) fa.PushBack(f);
    j["exportedFiles"] = std::move(fa);
    JsonValue wa = JsonValue::MakeArray();
    for (const auto& w : warnings) wa.PushBack(w);
    j["warnings"] = std::move(wa);
    j["error"] = error;
    return j.Dump(0);
}

static std::string Fnv1aHex(const std::string& s) {
    uint64_t h = 14695981039346656037ull;
    for (unsigned char c : s) {
        h ^= c;
        h *= 1099511628211ull;
    }
    std::ostringstream oss;
    oss << std::hex << std::setw(16) << std::setfill('0') << h;
    return oss.str();
}

static bool WriteFileUtf8(const fs::path& p, const std::string& text, std::string& err) {
    std::error_code ec;
    fs::create_directories(p.parent_path(), ec);
    if (ec) {
        err = "Failed to create export directory: " + ec.message();
        return false;
    }
    std::ofstream ofs(p, std::ios::binary | std::ios::trunc);
    if (!ofs) {
        err = "Failed to write export file: " + PathToUtf8(p);
        return false;
    }
    ofs.write(text.data(), static_cast<std::streamsize>(text.size()));
    ofs.flush();
    return static_cast<bool>(ofs);
}

static std::string BuildWebIndexHtml(const std::string& projectName) {
    return R"(<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>)" + projectName + R"( — ZRE Web Runtime</title>
  <style>
    html,body{margin:0;padding:0;background:#0e1015;color:#f3f5f8;font-family:system-ui,-apple-system,sans-serif;overflow:hidden;height:100%}
    #topbar{display:flex;justify-content:space-between;align-items:center;padding:10px 16px;background:#161a23;border-bottom:1px solid #2b3242;font-size:13px}
    #hud{display:flex;gap:18px;font-weight:700;font-variant-numeric:tabular-nums}
    canvas{display:block;width:100%;height:calc(100vh - 44px)}
    .badge{padding:3px 8px;border-radius:6px;background:#222836;color:#4dc3ff;font-size:12px}
  </style>
</head>
<body>
  <div id="topbar">
    <div><strong>)" + projectName + R"(</strong> <span id="gpu-badge" class="badge">Checking GPU...</span></div>
    <div id="hud"><span id="hud-speed">0 KM/H</span><span id="hud-lap">LAP 1</span><span id="hud-pos">POS 1</span></div>
    <div>Controls: WASD / Arrows + Space (E-Brake)</div>
  </div>
  <canvas id="zre-canvas"></canvas>
  <script src="zre_web_player.js"></script>
</body>
</html>
)";
}

static std::string BuildWebPlayerJs() {
    return R"(// ZRE Standalone Web Runtime Player (WebGPU capability probe + Canvas2D track/physics runtime)
(async function () {
  const canvas = document.getElementById('zre-canvas');
  const ctx = canvas.getContext('2d');
  const gpuBadge = document.getElementById('gpu-badge');

  if (navigator.gpu) {
    try {
      const adapter = await navigator.gpu.requestAdapter();
      gpuBadge.textContent = adapter ? 'WebGPU Ready (Canvas2D Active)' : 'Canvas2D Fallback';
    } catch {
      gpuBadge.textContent = 'Canvas2D Fallback';
    }
  } else {
    gpuBadge.textContent = 'Canvas2D Fallback (No WebGPU)';
  }

  let bundle = null;
  try {
    const res = await fetch('bundle.json');
    bundle = await res.json();
  } catch (e) {
    gpuBadge.textContent = 'Serve over HTTP to load bundle.json';
    return;
  }

  const pts = (bundle.trackSamples || []);
  const keys = {};
  window.addEventListener('keydown', e => { keys[e.code] = true; });
  window.addEventListener('keyup', e => { keys[e.code] = false; });

  const player = { x: pts[0] ? pts[0][0] : 0, z: pts[0] ? pts[0][1] : 0, yaw: 0, speed: 0 };
  if (pts.length > 1) {
    player.yaw = Math.atan2(pts[1][0] - pts[0][0], pts[1][1] - pts[0][1]);
  }

  function resize() {
    canvas.width = canvas.clientWidth * devicePixelRatio;
    canvas.height = canvas.clientHeight * devicePixelRatio;
  }
  window.addEventListener('resize', resize);
  resize();

  let last = performance.now();
  function frame(now) {
    const dt = Math.min((now - last) / 1000, 0.05);
    last = now;

    const thr = (keys['KeyW'] || keys['ArrowUp']) ? 1 : 0;
    const brk = (keys['KeyS'] || keys['ArrowDown']) ? 1 : 0;
    const str = ((keys['KeyD'] || keys['ArrowRight']) ? 1 : 0) - ((keys['KeyA'] || keys['ArrowLeft']) ? 1 : 0);

    player.speed += (thr * 24 - brk * 30 - player.speed * 0.35) * dt;
    player.speed = Math.max(-15, Math.min(68, player.speed));
    if (Math.abs(player.speed) > 0.3) {
      player.yaw -= str * 2.1 * dt * (player.speed >= 0 ? 1 : -1);
    }
    player.x += Math.sin(player.yaw) * player.speed * dt;
    player.z += Math.cos(player.yaw) * player.speed * dt;

    document.getElementById('hud-speed').textContent = Math.round(Math.abs(player.speed) * 3.6) + ' KM/H';

    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.fillStyle = '#0e1118';
    ctx.fillRect(0, 0, canvas.width, canvas.height);

    const scale = 5.0 * devicePixelRatio;
    ctx.translate(canvas.width * 0.5 - player.x * scale, canvas.height * 0.5 - player.z * scale);

    if (pts.length > 1) {
      ctx.beginPath();
      pts.forEach((p, i) => i === 0 ? ctx.moveTo(p[0] * scale, p[1] * scale) : ctx.lineTo(p[0] * scale, p[1] * scale));
      if (bundle.closedLoop) ctx.closePath();
      ctx.lineWidth = 14 * scale;
      ctx.strokeStyle = '#2c313b';
      ctx.stroke();
      ctx.lineWidth = 2;
      ctx.strokeStyle = '#e52a36';
      ctx.stroke();
    }

    ctx.save();
    ctx.translate(player.x * scale, player.z * scale);
    ctx.rotate(-player.yaw);
    ctx.fillStyle = '#e52a36';
    ctx.fillRect(-1.1 * scale, -2.2 * scale, 2.2 * scale, 4.4 * scale);
    ctx.restore();

    requestAnimationFrame(frame);
  }
  requestAnimationFrame(frame);
})();
)";
}

ExportReport ProjectExporter::ExportRuntimeBundle(const ProjectInfo& info,
                                                  const std::vector<AssetRecord>& assets,
                                                  const Scene& scene,
                                                  const TrackDefinition& track,
                                                  const EnvironmentSettings& env,
                                                  const TerrainConfig& terrain,
                                                  const RaceConfig& raceCfg,
                                                  const UIScreen& uiScreen,
                                                  const BlockGraph& blockGraph,
                                                  const AnimationClip& animClip,
                                                  const ParticleEmitterConfig& particleCfg,
                                                  Logger& logger) {
    ExportReport rep;
    if (info.rootDir.empty()) {
        rep.error = "No project is currently loaded";
        return rep;
    }

    auto valReport = ProjectValidator::Validate(info, assets, scene, track, blockGraph);
    for (const auto& e : valReport.errors) rep.warnings.push_back(e);
    for (const auto& w : valReport.warnings) rep.warnings.push_back(w);

    fs::path projRoot = PathFromUtf8(info.rootDir);
    fs::path outRoot = projRoot / "Builds" / "RuntimeBundle";
    fs::path webRoot = projRoot / "Builds" / "WebExport";
    std::error_code ec;
    fs::remove_all(outRoot, ec);
    fs::remove_all(webRoot, ec);
    fs::create_directories(outRoot, ec);
    fs::create_directories(webRoot, ec);
    if (ec) {
        rep.error = "Unable to prepare export directories: " + ec.message();
        return rep;
    }

    auto writeRel = [&](const fs::path& base, const std::string& rel, const std::string& data) -> bool {
        std::string err;
        if (!WriteFileUtf8(base / PathFromUtf8(rel), data, err)) {
            rep.error = err;
            return false;
        }
        rep.exportedFiles.push_back(rel);
        return true;
    };

    if (!writeRel(outRoot, "Scenes/MainScene.json", scene.ToJson().Dump(2))) return rep;
    if (!writeRel(outRoot, "Tracks/MainTrack.json", track.ToJson().Dump(2))) return rep;

    JsonValue worldDoc = JsonValue::MakeObject();
    worldDoc["environment"] = env.ToJson();
    worldDoc["terrain"] = terrain.ToJson();
    if (!writeRel(outRoot, "Worlds/Environment.json", worldDoc.Dump(2))) return rep;
    if (!writeRel(outRoot, "Config/RaceConfig.json", raceCfg.ToJson().Dump(2))) return rep;
    if (!writeRel(outRoot, "Config/Particles.json", particleCfg.ToJson().Dump(2))) return rep;
    if (!writeRel(outRoot, "UI/MainHUD.json", uiScreen.ToJson().Dump(2))) return rep;
    if (!writeRel(outRoot, "Blocks/GameRules.json", blockGraph.ToJson().Dump(2))) return rep;
    if (!writeRel(outRoot, "Assets/Animations/MainClips.json", animClip.ToJson().Dump(2))) return rep;

    JsonValue licArr = JsonValue::MakeArray();
    for (const auto& a : assets) {
        fs::path src = projRoot / PathFromUtf8(a.relativeOriginalPath);
        if (fs::exists(src, ec)) {
            std::string relDst = "Assets/" + a.guid + "_" + a.originalFilename;
            fs::path dst = outRoot / PathFromUtf8(relDst);
            fs::create_directories(dst.parent_path(), ec);
            fs::copy_file(src, dst, fs::copy_options::overwrite_existing, ec);
            if (!ec) rep.exportedFiles.push_back(relDst);
        } else {
            rep.warnings.push_back("Missing source file for asset " + a.name);
        }
        JsonValue lj = JsonValue::MakeObject();
        lj["name"] = a.name;
        lj["provider"] = a.sourceProvider;
        lj["sourceUrl"] = a.sourceUrl;
        lj["license"] = a.license;
        lj["attribution"] = a.attribution;
        licArr.PushBack(std::move(lj));
    }
    JsonValue licDoc = JsonValue::MakeObject();
    licDoc["project"] = info.name;
    licDoc["entries"] = std::move(licArr);
    if (!writeRel(outRoot, "Licenses/ATTRIBUTION.json", licDoc.Dump(2))) return rep;

    JsonValue manifest = JsonValue::MakeObject();
    manifest["product"] = info.name;
    manifest["engineVersion"] = info.engineVersion;
    manifest["graphicsPreset"] = info.graphicsPreset;
    manifest["editorExcluded"] = true;
    manifest["mcpExcluded"] = true;
    manifest["entryScene"] = "Scenes/MainScene.json";
    manifest["entryTrack"] = "Tracks/MainTrack.json";
    manifest["entryUI"] = "UI/MainHUD.json";
    manifest["entryBlocks"] = "Blocks/GameRules.json";
    manifest["entryAnimations"] = "Assets/Animations/MainClips.json";
    manifest["entryParticles"] = "Config/Particles.json";
    std::string manifestText = manifest.Dump(2);
    if (!writeRel(outRoot, "RuntimeManifest.json", manifestText)) return rep;

    // Generate playable WebExport bundle
    auto samples = TrackBuilder::SampleTrack(track, 10);
    JsonValue webBundle = JsonValue::MakeObject();
    webBundle["name"] = info.name;
    webBundle["closedLoop"] = track.closedLoop;
    JsonValue pts = JsonValue::MakeArray();
    for (const auto& s : samples) {
        JsonValue p = JsonValue::MakeArray();
        p.PushBack(s.position.x);
        p.PushBack(s.position.z);
        pts.PushBack(std::move(p));
    }
    webBundle["trackSamples"] = std::move(pts);

    if (!writeRel(webRoot, "index.html", BuildWebIndexHtml(info.name))) return rep;
    if (!writeRel(webRoot, "zre_web_player.js", BuildWebPlayerJs())) return rep;
    if (!writeRel(webRoot, "bundle.json", webBundle.Dump(0))) return rep;

    rep.manifestChecksum = Fnv1aHex(manifestText);
    rep.outputDir = PathToUtf8(outRoot);
    rep.webExportDir = PathToUtf8(webRoot);
    rep.fileCount = static_cast<int>(rep.exportedFiles.size());
    rep.success = true;

    logger.Info("Build", "Exported RuntimeBundle + WebExport (" + std::to_string(rep.fileCount) +
                " files, checksum=" + rep.manifestChecksum + ")");
    return rep;
}

} // namespace zre
