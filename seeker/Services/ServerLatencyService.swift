import Foundation
import Observation

struct ServerEndpoint: Hashable, Sendable {
    let name: String
    let address: String
    let protocolName: String

    init(name: String, address: String, protocolName: String) {
        self.name = name
        self.address = address
        self.protocolName = protocolName.lowercased()
    }

    init(_ server: ProxyServer) {
        self.init(name: server.name, address: server.addr, protocolName: server.protocol.rawValue)
    }
}

enum ServerLatency: Equatable, Sendable {
    case untested
    case testing
    case measured(Double)
    case failed(String)

    var text: String {
        switch self {
        case .untested: return "—"
        case .testing: return "Testing…"
        case .measured(let milliseconds): return String(format: "%.0f ms", max(1, milliseconds))
        case .failed(let message):
            return message.localizedCaseInsensitiveContains("timed out")
                || message.localizedCaseInsensitiveContains("timeout") ? "Timeout" : "Failed"
        }
    }

    var errorMessage: String? {
        if case .failed(let message) = self { return message }
        return nil
    }
}

@MainActor
@Observable
final class ServerLatencyService {
    private(set) var isTesting = false
    private(set) var lastError: String?
    private var results: [ServerEndpoint: ServerLatency] = [:]
    private var pending: Set<ServerEndpoint> = []
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private let session: URLSession

    init(session: URLSession = .shared) { self.session = session }

    func status(for server: ProxyServer) -> ServerLatency {
        let key = ServerEndpoint(server)
        return pending.contains(key) ? .testing : (results[key] ?? .untested)
    }

    func update(from response: ApiStatsResponse) {
        var updated: [ServerEndpoint: ServerLatency] = [:]
        // The anonymous group contains every server and is refreshed by manual Ping.
        // Process it last so both UI surfaces use those same core measurements.
        for name in response.groups.keys.sorted(by: >) {
            guard let group = response.groups[name] else { continue }
            for server in group.servers {
                let key = ServerEndpoint(name: server.name, address: server.server, protocolName: server.protocol)
                if let latency = server.latency, latency.isFinite, latency >= 0, latency < 1e11,
                   (server.successRate ?? 0) > 0 {
                    updated[key] = .measured(latency)
                } else if (server.failure ?? 0) > 0 {
                    let error = server.pingResults?.first(where: { !$0.success })?.error
                    updated[key] = .failed(error ?? "The core's probes failed")
                }
            }
        }
        results = updated
    }

    func clear() { results = [:] }

    func ping(servers: [ProxyServer], apiAddress: String) {
        guard !isTesting, !servers.isEmpty else { return }
        guard !apiAddress.isEmpty, let url = URL(string: "http://\(apiAddress)/api/ping") else {
            lastError = "Configure Seeker's API address in General settings to test servers."
            return
        }
        isTesting = true
        lastError = nil
        pending = Set(servers.map(ServerEndpoint.init))
        task = Task { [weak self] in
            guard let self else { return }
            defer {
                self.pending = []
                self.task = nil
                self.isTesting = false
            }
            do {
                var request = URLRequest(url: url)
                request.httpMethod = "POST"
                request.timeoutInterval = max(60, Double(servers.count) * 10)
                let (data, response) = try await self.session.data(for: request)
                try Task.checkCancellation()
                guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
                switch http.statusCode {
                case 200:
                    self.update(from: try JSONDecoder().decode(ApiStatsResponse.self, from: data))
                case 404:
                    self.lastError = "Restart Seeker with the updated core to enable manual Ping."
                case 409:
                    self.lastError = "Seeker is already testing servers. Try again shortly."
                case 400:
                    self.lastError = "Configure Ping URLs in Performance settings before testing servers."
                default:
                    self.lastError = "Seeker could not complete the latency test."
                }
            } catch {
                if !Task.isCancelled {
                    self.lastError = "Could not reach Seeker. Start Seeker and try again."
                }
            }
        }
    }

    func cancel() { task?.cancel() }
}
