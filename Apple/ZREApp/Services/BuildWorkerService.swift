import Foundation

struct ZREBuildWorkerCapabilities: Codable {
    var service: String
    var version: String
    var platform: String
    var arch: String
    var hostname: String
    var authRequired: Bool
    var supportedTargets: [String]
}

struct ZREBuildWorkerJob: Codable, Identifiable {
    var id: String
    var target: String
    var status: String
    var createdAt: String
    var finishedAt: String?
    var exitCode: Int?
    var logs: [String]
}

@MainActor
final class BuildWorkerService: ObservableObject {
    @Published var workerURL: String = "http://127.0.0.1:8420"
    @Published var bearerToken: String = ""
    @Published var capabilities: ZREBuildWorkerCapabilities?
    @Published var activeJob: ZREBuildWorkerJob?
    @Published var statusMessage: String = "Not connected — start Tools/BuildWorker/server.mjs on your build host."
    @Published var isBusy: Bool = false

    private func authorizedRequest(path: String, method: String = "GET", body: Data? = nil) -> URLRequest? {
        let trimmed = workerURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let base = URL(string: trimmed) else { return nil }
        let url = base.appendingPathComponent(path.trimmingCharacters(in: CharacterSet(charactersIn: "/")))
        var req = URLRequest(url: url, timeoutInterval: 8.0)
        req.httpMethod = method
        if !bearerToken.isEmpty {
            req.setValue("Bearer \(bearerToken)", forHTTPHeaderField: "Authorization")
        }
        if let body {
            req.httpBody = body
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        return req
    }

    func probeCapabilities() async {
        guard let req = authorizedRequest(path: "api/v1/capabilities") else {
            statusMessage = "Invalid worker URL."
            return
        }
        isBusy = true
        defer { isBusy = false }
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard let http = resp as? HTTPURLResponse else {
                statusMessage = "Non-HTTP response from worker."
                return
            }
            if http.statusCode == 401 {
                capabilities = nil
                statusMessage = "Unauthorized (401): check Bearer token."
                return
            }
            guard (200..<300).contains(http.statusCode) else {
                capabilities = nil
                statusMessage = "Worker returned HTTP \(http.statusCode)."
                return
            }
            let caps = try JSONDecoder().decode(ZREBuildWorkerCapabilities.self, from: data)
            capabilities = caps
            let targets = caps.supportedTargets.isEmpty ? "none" : caps.supportedTargets.joined(separator: ", ")
            statusMessage = "Connected to \(caps.hostname) (\(caps.platform)/\(caps.arch)) — Targets: \(targets)"
        } catch {
            capabilities = nil
            statusMessage = "Worker unreachable: \(error.localizedDescription)"
        }
    }

    func triggerJob(target: String) async {
        guard let body = try? JSONEncoder().encode(["target": target]),
              let req = authorizedRequest(path: "api/v1/jobs", method: "POST", body: body) else {
            statusMessage = "Failed to build job request."
            return
        }
        isBusy = true
        defer { isBusy = false }
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard let http = resp as? HTTPURLResponse else { return }
            if !(200..<300).contains(http.statusCode) {
                let errText = String(data: data, encoding: .utf8) ?? "HTTP \(http.statusCode)"
                statusMessage = "Job rejected (\(http.statusCode)): \(errText)"
                return
            }
            let job = try JSONDecoder().decode(ZREBuildWorkerJob.self, from: data)
            activeJob = job
            statusMessage = "Started job \(job.id.prefix(8)) for \(target)..."
            await pollJobUntilComplete(id: job.id)
        } catch {
            statusMessage = "Failed to start job: \(error.localizedDescription)"
        }
    }

    private func pollJobUntilComplete(id: String) async {
        for _ in 0..<60 {
            try? await Task.sleep(nanoseconds: 750_000_000)
            guard let req = authorizedRequest(path: "api/v1/jobs/\(id)") else { break }
            do {
                let (data, _) = try await URLSession.shared.data(for: req)
                let job = try JSONDecoder().decode(ZREBuildWorkerJob.self, from: data)
                activeJob = job
                if job.status != "running" {
                    statusMessage = "Job \(job.id.prefix(8)) \(job.status) (exit \(job.exitCode ?? -1))."
                    break
                }
            } catch {
                break
            }
        }
    }
}
