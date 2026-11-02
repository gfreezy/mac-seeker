import Foundation
import XCTest
@testable import seeker

@MainActor
final class ServerLatencyServiceTests: XCTestCase {
    func testPingUsesTheCoreAPIAndItsStatsResponse() async throws {
        let (service, session) = makeService()
        defer { session.invalidateAndCancel() }
        let server = ProxyServer(name: "runtime", addr: "runtime.example:443", protocol: .hysteria2)
        service.ping(servers: [server], apiAddress: "runtime.test:8080")
        XCTAssertTrue(service.isTesting)
        XCTAssertEqual(service.status(for: server), .testing)
        try await waitUntilFinished(service)
        XCTAssertEqual(service.status(for: server), .measured(37))
        XCTAssertNil(service.lastError)
    }

    func testAnOlderCoreKeepsExistingStatsAndExplainsWhyManualPingIsUnavailable() async throws {
        let (service, session) = makeService()
        defer { session.invalidateAndCancel() }
        let server = ProxyServer(name: "runtime", addr: "runtime.example:443", protocol: .hysteria2)
        service.update(from: try stats())
        service.ping(servers: [server], apiAddress: "old-core.test:8080")
        try await waitUntilFinished(service)
        XCTAssertEqual(service.status(for: server), .measured(37))
        XCTAssertNotNil(service.lastError)
    }

    func testCancellingTheAPIRequestClearsTestingState() async throws {
        let (service, session) = makeService()
        defer { session.invalidateAndCancel() }
        let server = ProxyServer(name: "runtime", addr: "runtime.example:443", protocol: .hysteria2)
        service.ping(servers: [server], apiAddress: "slow-core.test:8080")
        try await Task.sleep(for: .milliseconds(50))
        service.cancel()
        try await waitUntilFinished(service)
        XCTAssertEqual(service.status(for: server), .untested)
        XCTAssertNil(service.lastError)
    }

    func testStatsAllowUntestedServersAndDoNotDisplaySentinelLatencies() throws {
        let response = try JSONDecoder().decode(ApiStatsResponse.self, from: Data("""
            {"groups":{"":{"selected_server":{"name":"unknown","server":"unknown:443","protocol":"Hysteria2"},
            "servers":[
            {"name":"good","server":"good:443","protocol":"Hysteria2","latency":24,"success_rate":100,"success":1,"failure":0},
            {"name":"bad","server":"bad:443","protocol":"Hysteria2","latency":1000000000000,"success_rate":0,"success":0,"failure":2,
             "ping_results":[{"success":false,"error":"Timed out"}]},
            {"name":"unknown","server":"unknown:443","protocol":"Hysteria2"}]}}}
            """.utf8))
        let service = ServerLatencyService()
        service.update(from: response)
        XCTAssertEqual(service.status(for: ProxyServer(name: "good", addr: "good:443", protocol: .hysteria2)), .measured(24))
        XCTAssertEqual(service.status(for: ProxyServer(name: "bad", addr: "bad:443", protocol: .hysteria2)).text, "Timeout")
        XCTAssertEqual(service.status(for: ProxyServer(name: "unknown", addr: "unknown:443", protocol: .hysteria2)), .untested)
    }

    func testAnonymousGroupMeasurementsWinOverOlderNamedGroupStats() throws {
        let response = try JSONDecoder().decode(ApiStatsResponse.self, from: Data("""
            {"groups":{
            "":{"selected_server":{"name":"runtime","server":"runtime.example:443","protocol":"Hysteria2"},
                "servers":[{"name":"runtime","server":"runtime.example:443","protocol":"Hysteria2","latency":37,"success_rate":100}]},
            "work":{"selected_server":{"name":"runtime","server":"runtime.example:443","protocol":"Hysteria2"},
                "servers":[{"name":"runtime","server":"runtime.example:443","protocol":"Hysteria2","latency":200,"success_rate":100}]}
            }}
            """.utf8))
        let service = ServerLatencyService()
        service.update(from: response)
        XCTAssertEqual(service.status(for: ProxyServer(name: "runtime", addr: "runtime.example:443", protocol: .hysteria2)), .measured(37))
    }

    private func stats() throws -> ApiStatsResponse {
        try JSONDecoder().decode(ApiStatsResponse.self, from: PingURLProtocol.statsData)
    }

    private func makeService() -> (ServerLatencyService, URLSession) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [PingURLProtocol.self]
        let session = URLSession(configuration: configuration)
        return (ServerLatencyService(session: session), session)
    }

    private func waitUntilFinished(_ service: ServerLatencyService) async throws {
        let deadline = ContinuousClock.now + .seconds(3)
        while service.isTesting, ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertFalse(service.isTesting, "Ping must finish or cancel promptly")
    }
}

private final class PingURLProtocol: URLProtocol, @unchecked Sendable {
    static let statsData = Data("""
        {"groups":{"":{"selected_server":{"name":"runtime","server":"runtime.example:443","protocol":"Hysteria2"},
        "servers":[{"name":"runtime","server":"runtime.example:443","protocol":"Hysteria2","latency":37,"success_rate":100,"success":1,"failure":0}]}}}
        """.utf8)

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard request.httpMethod == "POST", request.url?.path == "/api/ping", let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        if url.host == "slow-core.test" { return }
        let status = url.host == "old-core.test" ? 404 : 200
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Self.statsData)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
