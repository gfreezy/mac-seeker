import Foundation

// MARK: - Main Configuration Model

struct SeekerConfiguration: Codable, Equatable {
    // Basic settings
    var verbose: Bool = false
    var dnsStartIp: String = "11.0.0.10"
    var dnsServers: [String] = []
    var dnsTimeout: String = "1s"
    var dnsListens: [String] = []

    // TUN Device
    var tunName: String = ""
    var tunIp: String = "11.0.0.1"
    var tunCidr: String = "11.0.0.0/16"
    var tunBypassDirect: Bool = true

    // Mode settings
    var gatewayMode: Bool = false
    var redirMode: Bool = false

    // Performance settings
    var queueNumber: Int = 2
    var threadsPerQueue: Int = 3
    var probeTimeout: String = "200ms"
    var pingTimeout: String = "2s"
    var connectTimeout: String = "2s"
    var readTimeout: String = "300s"
    var writeTimeout: String = "300s"
    var maxConnectErrors: Int = 2

    // Paths
    var dbPath: String = "seeker.sqlite"
    var geoIp: String = ""

    // API Server
    var apiAddr: String = ""

    // Ping URLs
    var pingUrls: [PingUrl] = []

    // Remote config URLs
    var remoteConfigUrls: [String] = []

    // Servers, proxy groups, and rules
    var servers: [ProxyServer] = []
    var proxyGroups: [ProxyGroup] = []
    var rules: [String] = []

    // Additional fields that may exist in config
    var idleTimeout: String = "300s"

    enum CodingKeys: String, CodingKey {
        case verbose
        case dnsStartIp = "dns_start_ip"
        case dnsServers = "dns_servers"
        case dnsTimeout = "dns_timeout"
        case dnsListens = "dns_listens"
        case dnsListen = "dns_listen"  // Alternative singular form
        case tunName = "tun_name"
        case tunIp = "tun_ip"
        case tunCidr = "tun_cidr"
        case tunBypassDirect = "tun_bypass_direct"
        case gatewayMode = "gateway_mode"
        case redirMode = "redir_mode"
        case queueNumber = "queue_number"
        case threadsPerQueue = "threads_per_queue"
        case probeTimeout = "probe_timeout"
        case pingTimeout = "ping_timeout"
        case connectTimeout = "connect_timeout"
        case readTimeout = "read_timeout"
        case writeTimeout = "write_timeout"
        case idleTimeout = "idle_timeout"
        case maxConnectErrors = "max_connect_errors"
        case dbPath = "db_path"
        case geoIp = "geo_ip"
        case apiAddr = "api_addr"
        case pingUrls = "ping_urls"
        case remoteConfigUrls = "remote_config_urls"
        case servers
        case proxyGroups = "proxy_groups"
        case rules
    }

    init() {}

    /// Creates a default configuration with sensible defaults
    static func defaultConfiguration() -> SeekerConfiguration {
        var config = SeekerConfiguration()
        config.dnsServers = ["223.5.5.5:53", "114.114.114.114:53"]
        config.dnsListens = ["0.0.0.0:53"]
        config.pingUrls = [
            PingUrl(host: "www.google.com", port: 80, path: "/"),
            PingUrl(host: "www.youtube.com", port: 80, path: "/")
        ]
        return config
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        verbose = try container.decodeIfPresent(Bool.self, forKey: .verbose) ?? false
        dnsStartIp = try container.decodeIfPresent(String.self, forKey: .dnsStartIp) ?? "11.0.0.10"
        dnsServers = try container.decodeIfPresent([String].self, forKey: .dnsServers) ?? []
        dnsTimeout = try container.decodeIfPresent(String.self, forKey: .dnsTimeout) ?? "1s"

        // Handle both dns_listens (array) and dns_listen (single string)
        if let listens = try container.decodeIfPresent([String].self, forKey: .dnsListens) {
            dnsListens = listens
        } else if let listen = try container.decodeIfPresent(String.self, forKey: .dnsListen) {
            dnsListens = [listen]
        } else {
            dnsListens = []
        }

        tunName = try container.decodeIfPresent(String.self, forKey: .tunName) ?? ""
        tunIp = try container.decodeIfPresent(String.self, forKey: .tunIp) ?? "11.0.0.1"
        tunCidr = try container.decodeIfPresent(String.self, forKey: .tunCidr) ?? "11.0.0.0/16"
        tunBypassDirect = try container.decodeIfPresent(Bool.self, forKey: .tunBypassDirect) ?? true

        gatewayMode = try container.decodeIfPresent(Bool.self, forKey: .gatewayMode) ?? false
        redirMode = try container.decodeIfPresent(Bool.self, forKey: .redirMode) ?? false

        queueNumber = try container.decodeIfPresent(Int.self, forKey: .queueNumber) ?? 2
        threadsPerQueue = try container.decodeIfPresent(Int.self, forKey: .threadsPerQueue) ?? 3
        probeTimeout = try container.decodeIfPresent(String.self, forKey: .probeTimeout) ?? "200ms"
        pingTimeout = try container.decodeIfPresent(String.self, forKey: .pingTimeout) ?? "2s"
        connectTimeout = try container.decodeIfPresent(String.self, forKey: .connectTimeout) ?? "2s"
        readTimeout = try container.decodeIfPresent(String.self, forKey: .readTimeout) ?? "300s"
        writeTimeout = try container.decodeIfPresent(String.self, forKey: .writeTimeout) ?? "300s"
        idleTimeout = try container.decodeIfPresent(String.self, forKey: .idleTimeout) ?? "300s"
        maxConnectErrors = try container.decodeIfPresent(Int.self, forKey: .maxConnectErrors) ?? 2

        dbPath = try container.decodeIfPresent(String.self, forKey: .dbPath) ?? "seeker.sqlite"
        geoIp = try container.decodeIfPresent(String.self, forKey: .geoIp) ?? ""
        apiAddr = try container.decodeIfPresent(String.self, forKey: .apiAddr) ?? ""

        pingUrls = try container.decodeIfPresent([PingUrl].self, forKey: .pingUrls) ?? []
        remoteConfigUrls = try container.decodeIfPresent([String].self, forKey: .remoteConfigUrls) ?? []

        servers = try container.decodeIfPresent([ProxyServer].self, forKey: .servers) ?? []
        proxyGroups = try container.decodeIfPresent([ProxyGroup].self, forKey: .proxyGroups) ?? []
        rules = try container.decodeIfPresent([String].self, forKey: .rules) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        try container.encode(verbose, forKey: .verbose)
        try container.encode(dnsStartIp, forKey: .dnsStartIp)
        try container.encode(dnsServers, forKey: .dnsServers)
        try container.encode(dnsTimeout, forKey: .dnsTimeout)
        try container.encode(dnsListens, forKey: .dnsListens)

        let normalizedTunName = tunName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !normalizedTunName.isEmpty {
            try container.encode(normalizedTunName, forKey: .tunName)
        }
        try container.encode(tunIp, forKey: .tunIp)
        try container.encode(tunCidr, forKey: .tunCidr)
        try container.encode(tunBypassDirect, forKey: .tunBypassDirect)

        try container.encode(gatewayMode, forKey: .gatewayMode)
        try container.encode(redirMode, forKey: .redirMode)

        try container.encode(queueNumber, forKey: .queueNumber)
        try container.encode(threadsPerQueue, forKey: .threadsPerQueue)
        try container.encode(probeTimeout, forKey: .probeTimeout)
        try container.encode(pingTimeout, forKey: .pingTimeout)
        try container.encode(connectTimeout, forKey: .connectTimeout)
        try container.encode(readTimeout, forKey: .readTimeout)
        try container.encode(writeTimeout, forKey: .writeTimeout)
        try container.encode(idleTimeout, forKey: .idleTimeout)
        try container.encode(maxConnectErrors, forKey: .maxConnectErrors)

        try container.encode(dbPath, forKey: .dbPath)
        try container.encode(geoIp, forKey: .geoIp)
        if !apiAddr.isEmpty {
            try container.encode(apiAddr, forKey: .apiAddr)
        }

        try container.encode(pingUrls, forKey: .pingUrls)
        try container.encode(remoteConfigUrls, forKey: .remoteConfigUrls)

        try container.encode(servers, forKey: .servers)
        try container.encode(proxyGroups, forKey: .proxyGroups)
        try container.encode(rules, forKey: .rules)
    }
}

// MARK: - Ping URL

struct PingUrl: Codable, Equatable, Identifiable, Hashable {
    var id = UUID()
    var host: String = ""
    var port: Int = 80
    var path: String = "/"

    enum CodingKeys: String, CodingKey {
        case host, port, path
    }

    /// Display string for UI (e.g., "example.com:80/path")
    var displayString: String {
        let portPart = port == 80 ? "" : ":\(port)"
        return "\(host)\(portPart)\(path)"
    }

    init(host: String = "", port: Int = 80, path: String = "/") {
        self.host = host
        self.port = port
        self.path = path
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        host = try container.decode(String.self, forKey: .host)
        port = try container.decode(Int.self, forKey: .port)
        path = try container.decode(String.self, forKey: .path)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(host, forKey: .host)
        try container.encode(port, forKey: .port)
        try container.encode(path, forKey: .path)
    }
}

// MARK: - Server Source

enum ServerSource: Equatable, Hashable, Codable {
    case local
    case remote(url: String)

    var isRemote: Bool {
        if case .remote = self { return true }
        return false
    }
}

// MARK: - Proxy Server

struct WebSocketOptions: Codable, Equatable, Hashable {
    var path: String = "/"
    var headers: [String: String] = [:]

    init(path: String = "/", headers: [String: String] = [:]) {
        self.path = path
        self.headers = headers
    }

    enum CodingKeys: String, CodingKey { case path, headers }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        path = try container.decodeIfPresent(String.self, forKey: .path) ?? "/"
        headers = try container.decodeIfPresent([String: String].self, forKey: .headers) ?? [:]
    }
}

struct RealityOptions: Codable, Equatable, Hashable {
    var publicKey: String
    var shortID: String = ""
    var supportX25519MLKEM768: Bool = false

    init(publicKey: String, shortID: String = "", supportX25519MLKEM768: Bool = false) {
        self.publicKey = publicKey
        self.shortID = shortID
        self.supportX25519MLKEM768 = supportX25519MLKEM768
    }

    enum CodingKeys: String, CodingKey {
        case publicKey = "public-key"
        case shortID = "short-id"
        case supportX25519MLKEM768 = "support-x25519mlkem768"
        case publicKeyAlias = "public_key"
        case shortIDAlias = "short_id"
        case supportX25519MLKEM768Alias = "support_x25519mlkem768"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        publicKey = try container.decodeIfPresent(String.self, forKey: .publicKey)
            ?? container.decode(String.self, forKey: .publicKeyAlias)
        shortID = try container.decodeIfPresent(String.self, forKey: .shortID)
            ?? container.decodeIfPresent(String.self, forKey: .shortIDAlias) ?? ""
        supportX25519MLKEM768 = try container.decodeIfPresent(Bool.self, forKey: .supportX25519MLKEM768)
            ?? container.decodeIfPresent(Bool.self, forKey: .supportX25519MLKEM768Alias) ?? false
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(publicKey, forKey: .publicKey)
        try container.encode(shortID, forKey: .shortID)
        try container.encode(supportX25519MLKEM768, forKey: .supportX25519MLKEM768)
    }
}

struct ProxyServer: Codable, Equatable, Identifiable, Hashable {
    var id = UUID()
    var name: String = ""
    var addr: String = ""
    var username: String?
    var password: String?
    var `protocol`: ProxyProtocol = .http
    var method: String?
    var obfs: ObfsConfig?
    var sni: String?
    var obfsPassword: String?
    var insecure: Bool?
    var recvWindow: UInt64?
    var mimic: MimicConfig?
    var vmessSecurity: String?
    var flow: String?
    var network: String?
    var tls: Bool?
    var udp: Bool?
    var wsOpts: WebSocketOptions?
    var realityOpts: RealityOptions?
    var clientFingerprint: String?

    // Source tracking (not persisted to YAML)
    var source: ServerSource = .local

    enum CodingKeys: String, CodingKey {
        case name, addr, username, password
        case `protocol` = "protocol"
        case method, obfs
        case sni
        case obfsPassword = "obfs_password"
        case insecure
        case recvWindow = "recv_window"
        case mimic
        case vmessSecurity = "vmess_security"
        case flow
        case network, tls, udp
        case wsOpts = "ws-opts"
        case realityOpts = "reality-opts"
        case clientFingerprint = "client-fingerprint"
        case wsOptsAlias = "ws_opts"
        case realityOptsAlias = "reality_opts"
        case clientFingerprintAlias = "client_fingerprint"
        // Clash format alternatives
        case type, server, port, cipher
        case uuid
        case servername
        case skipCertVerify = "skip-cert-verify"
        // Note: source is not included - it's runtime only
    }

    init(
        name: String = "", addr: String = "", username: String? = nil,
        password: String? = nil, protocol: ProxyProtocol = .http,
        method: String? = nil, obfs: ObfsConfig? = nil,
        sni: String? = nil, obfsPassword: String? = nil,
        insecure: Bool? = nil, recvWindow: UInt64? = nil, mimic: MimicConfig? = nil,
        vmessSecurity: String? = nil, flow: String? = nil,
        network: String? = nil, tls: Bool? = nil, udp: Bool? = nil,
        wsOpts: WebSocketOptions? = nil, realityOpts: RealityOptions? = nil,
        clientFingerprint: String? = nil,
        source: ServerSource = .local
    ) {
        self.name = name
        self.addr = addr
        self.username = username
        self.password = password
        self.protocol = `protocol`
        self.method = method
        self.obfs = obfs
        self.sni = sni
        self.obfsPassword = obfsPassword
        self.insecure = insecure
        self.recvWindow = recvWindow
        self.mimic = mimic
        self.vmessSecurity = vmessSecurity
        self.flow = flow
        self.network = network
        self.tls = tls
        self.udp = udp
        self.wsOpts = wsOpts
        self.realityOpts = realityOpts
        self.clientFingerprint = clientFingerprint
        self.source = source
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decode(String.self, forKey: .name)

        // Handle both Seeker format (addr) and Clash format (server:port or server + port)
        if let addrValue = try container.decodeIfPresent(String.self, forKey: .addr) {
            addr = addrValue
        } else if let server = try container.decodeIfPresent(String.self, forKey: .server) {
            // Clash format: server might already contain port, or port is separate
            if server.contains(":") {
                addr = server
            } else if let port = try container.decodeIfPresent(Int.self, forKey: .port) {
                addr = "\(server):\(port)"
            } else {
                addr = server
            }
        } else {
            addr = ""
        }

        username = try container.decodeIfPresent(String.self, forKey: .username)
        password = try container.decodeIfPresent(String.self, forKey: .password)

        // Handle both "protocol" and "type" keys
        if let proto = try container.decodeIfPresent(ProxyProtocol.self, forKey: .protocol) {
            `protocol` = proto
        } else if let typeStr = try container.decodeIfPresent(String.self, forKey: .type) {
            `protocol` = ProxyProtocol(fromClashType: typeStr)
        } else {
            `protocol` = .http
        }

        // Handle both "method" and "cipher" keys
        if let m = try container.decodeIfPresent(String.self, forKey: .method) {
            method = m
        } else if let c = try container.decodeIfPresent(String.self, forKey: .cipher) {
            method = c
        } else {
            method = nil
        }

        obfs = try container.decodeIfPresent(ObfsConfig.self, forKey: .obfs)

        // New protocol fields with Clash alias fallbacks
        sni = try container.decodeIfPresent(String.self, forKey: .sni)
            ?? container.decodeIfPresent(String.self, forKey: .servername)
        obfsPassword = try container.decodeIfPresent(String.self, forKey: .obfsPassword)
        insecure = try container.decodeIfPresent(Bool.self, forKey: .insecure)
            ?? container.decodeIfPresent(Bool.self, forKey: .skipCertVerify)
        recvWindow = try container.decodeIfPresent(UInt64.self, forKey: .recvWindow)
        mimic = try container.decodeIfPresent(MimicConfig.self, forKey: .mimic)
        vmessSecurity = try container.decodeIfPresent(String.self, forKey: .vmessSecurity)
        flow = try container.decodeIfPresent(String.self, forKey: .flow)
        network = try container.decodeIfPresent(String.self, forKey: .network)
        tls = try container.decodeIfPresent(Bool.self, forKey: .tls)
        udp = try container.decodeIfPresent(Bool.self, forKey: .udp)
        wsOpts = try container.decodeIfPresent(WebSocketOptions.self, forKey: .wsOpts)
            ?? container.decodeIfPresent(WebSocketOptions.self, forKey: .wsOptsAlias)
        realityOpts = try container.decodeIfPresent(RealityOptions.self, forKey: .realityOpts)
            ?? container.decodeIfPresent(RealityOptions.self, forKey: .realityOptsAlias)
        clientFingerprint = try container.decodeIfPresent(String.self, forKey: .clientFingerprint)
            ?? container.decodeIfPresent(String.self, forKey: .clientFingerprintAlias)

        // Clash "uuid" field -> map to username for VMess/VLESS
        if username == nil {
            username = try container.decodeIfPresent(String.self, forKey: .uuid)
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        try container.encode(addr, forKey: .addr)
        try container.encodeIfPresent(username, forKey: .username)
        try container.encodeIfPresent(password, forKey: .password)
        try container.encode(`protocol`, forKey: .protocol)
        try container.encodeIfPresent(method, forKey: .method)
        try container.encodeIfPresent(obfs, forKey: .obfs)
        try container.encodeIfPresent(sni, forKey: .sni)
        try container.encodeIfPresent(obfsPassword, forKey: .obfsPassword)
        try container.encodeIfPresent(insecure, forKey: .insecure)
        try container.encodeIfPresent(recvWindow, forKey: .recvWindow)
        try container.encodeIfPresent(mimic, forKey: .mimic)
        try container.encodeIfPresent(vmessSecurity, forKey: .vmessSecurity)
        try container.encodeIfPresent(flow, forKey: .flow)
        try container.encodeIfPresent(network, forKey: .network)
        try container.encodeIfPresent(tls, forKey: .tls)
        try container.encodeIfPresent(udp, forKey: .udp)
        try container.encodeIfPresent(wsOpts, forKey: .wsOpts)
        try container.encodeIfPresent(realityOpts, forKey: .realityOpts)
        try container.encodeIfPresent(clientFingerprint, forKey: .clientFingerprint)
    }
}

enum ProxyProtocol: String, Codable, CaseIterable, Hashable {
    case http = "Http"
    case https = "Https"
    case socks5 = "Socks5"
    case shadowsocks = "Shadowsocks"
    case hysteria2 = "Hysteria2"
    case vmess = "Vmess"
    case vless = "Vless"

    var displayName: String {
        switch self {
        case .http: return "HTTP"
        case .https: return "HTTPS"
        case .socks5: return "SOCKS5"
        case .shadowsocks: return "Shadowsocks"
        case .hysteria2: return "Hysteria2"
        case .vmess: return "VMess"
        case .vless: return "VLESS"
        }
    }

    /// Initialize from Clash-style type string (e.g., "ss", "socks5", "http", "vmess", "vless", "hy2")
    init(fromClashType type: String) {
        switch type.lowercased() {
        case "ss", "shadowsocks":
            self = .shadowsocks
        case "socks5", "socks":
            self = .socks5
        case "https":
            self = .https
        case "http":
            self = .http
        case "hy2", "hysteria2":
            self = .hysteria2
        case "vmess":
            self = .vmess
        case "vless":
            self = .vless
        default:
            self = .http
        }
    }
}

enum ShadowsocksMethod: String, CaseIterable {
    case chacha20IetfPoly1305 = "chacha20-ietf-poly1305"
    case aes256Gcm = "aes-256-gcm"
    case aes128Gcm = "aes-128-gcm"
    case chacha20Ietf = "chacha20-ietf"
    case aes256Cfb = "aes-256-cfb"
    case aes128Cfb = "aes-128-cfb"
    case rc4Md5 = "rc4-md5"
    case plain = "plain"

    var displayName: String { rawValue }

    init?(from string: String?) {
        guard let string = string else { return nil }
        if let method = ShadowsocksMethod(rawValue: string) {
            self = method
        } else {
            return nil
        }
    }
}

enum VMessSecurity: String, CaseIterable {
    case auto = "auto"
    case aes128Gcm = "aes-128-gcm"
    case chacha20Poly1305 = "chacha20-poly1305"
    case aes128Cfb = "aes-128-cfb"
    case none = "none"

    var displayName: String { rawValue }

    init?(from string: String?) {
        guard let string = string else { return nil }
        if let s = VMessSecurity(rawValue: string) {
            self = s
        } else {
            return nil
        }
    }
}

enum VLESSFlow: String, CaseIterable {
    case none = ""
    case xtlsRprxVision = "xtls-rprx-vision"
    case xtlsRprxVisionUdp443 = "xtls-rprx-vision-udp443"

    var displayName: String {
        switch self {
        case .none: return "None"
        case .xtlsRprxVision: return "xtls-rprx-vision"
        case .xtlsRprxVisionUdp443: return "xtls-rprx-vision-udp443"
        }
    }

    init?(from string: String?) {
        guard let string = string, !string.isEmpty else {
            self = .none
            return
        }
        if let f = VLESSFlow(rawValue: string) {
            self = f
        } else {
            return nil
        }
    }
}

struct ObfsConfig: Codable, Equatable, Hashable {
    var mode: String = "Http"
    var host: String = ""
}

/// Keep omitted values absent so the bundled core supplies its defaults.
struct MimicConfig: Codable, Equatable, Hashable {
    var enabled: Bool?
    var interface: String?
    var tunName: String?
    var mtu: Int?
    var padding: MimicPadding?

    enum CodingKeys: String, CodingKey {
        case enabled, interface, mtu, padding
        case tunName = "tun_name"
    }

    var validationError: String? {
        if let mtu, !(1280...9000).contains(mtu) {
            return "Mimic MTU must be between 1280 and 9000."
        }
        if case .some(.fixed(let bytes)) = padding, bytes > 16 {
            return "Mimic padding must be between 0 and 16 bytes, or Random."
        }
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_.-")
        for (label, name) in [("Interface", interface), ("TUN device", tunName)] {
            if let name, name.isEmpty || name.utf8.count > 15 || !name.unicodeScalars.allSatisfy(allowed.contains) {
                return "\(label) must contain 1–15 letters, digits, dots, underscores, or hyphens."
            }
        }
        return nil
    }
}

enum MimicPadding: Codable, Equatable, Hashable {
    case fixed(UInt8)
    case random

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let bytes = try? container.decode(UInt8.self) {
            self = .fixed(bytes)
        } else {
            let mode = try container.decode(String.self)
            guard mode == "random" else {
                throw DecodingError.dataCorruptedError(
                    in: container, debugDescription: "Mimic padding must be a number or random"
                )
            }
            self = .random
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .fixed(let bytes):
            try container.encode(bytes)
        case .random:
            try container.encode("random")
        }
    }
}

// MARK: - Proxy Group

enum ProxyGroupType: String, Codable, CaseIterable, Hashable {
    case select
    case urlTest = "url_test"

    var displayName: String {
        switch self {
        case .select: return "Fixed"
        case .urlTest: return "Automatic"
        }
    }
}

struct ProxyGroup: Codable, Equatable, Identifiable, Hashable {
    var id = UUID()
    var name: String = ""
    var groupType: ProxyGroupType = .urlTest
    var defaultSelected: String?
    var proxies: [String] = []
    var pingUrls: [PingUrl]?
    var pingTimeout: String?

    enum CodingKeys: String, CodingKey {
        case name, proxies
        case groupType = "type"
        case defaultSelected = "default_selected"
        case pingUrls = "ping_urls"
        case pingTimeout = "ping_timeout"
    }

    init(
        name: String = "", groupType: ProxyGroupType = .urlTest,
        defaultSelected: String? = nil, proxies: [String] = [],
        pingUrls: [PingUrl]? = nil, pingTimeout: String? = nil
    ) {
        self.name = name
        self.groupType = groupType
        self.defaultSelected = defaultSelected
        self.proxies = proxies
        self.pingUrls = pingUrls
        self.pingTimeout = pingTimeout
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decode(String.self, forKey: .name)
        groupType = try container.decodeIfPresent(ProxyGroupType.self, forKey: .groupType) ?? .urlTest
        defaultSelected = try container.decodeIfPresent(String.self, forKey: .defaultSelected)
        proxies = try container.decode([String].self, forKey: .proxies)
        pingUrls = try container.decodeIfPresent([PingUrl].self, forKey: .pingUrls)
        pingTimeout = try container.decodeIfPresent(String.self, forKey: .pingTimeout)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(name, forKey: .name)
        try container.encode(groupType, forKey: .groupType)
        try container.encodeIfPresent(defaultSelected, forKey: .defaultSelected)
        try container.encode(proxies, forKey: .proxies)
        try container.encodeIfPresent(pingUrls, forKey: .pingUrls)
        try container.encodeIfPresent(pingTimeout, forKey: .pingTimeout)
    }
}

// MARK: - Rule Types

enum RuleType: String, CaseIterable {
    case domain = "DOMAIN"
    case domainSuffix = "DOMAIN-SUFFIX"
    case domainKeyword = "DOMAIN-KEYWORD"
    case ipCidr = "IP-CIDR"
    case geoip = "GEOIP"
    case match = "MATCH"

    var displayName: String {
        switch self {
        case .domain: return "Domain (Exact)"
        case .domainSuffix: return "Domain Suffix"
        case .domainKeyword: return "Domain Keyword"
        case .ipCidr: return "IP CIDR"
        case .geoip: return "GeoIP"
        case .match: return "Default Match"
        }
    }

    var needsValue: Bool { self != .match }

    var placeholder: String {
        switch self {
        case .domain: return "example.com"
        case .domainSuffix: return "example.com"
        case .domainKeyword: return "keyword"
        case .ipCidr: return "192.168.0.0/24"
        case .geoip: return "CN"
        case .match: return ""
        }
    }
}

enum RuleAction: Equatable, Hashable {
    case direct
    case reject
    case proxy(groupName: String)
    case probe(groupName: String)

    init(from string: String) {
        let trimmed = string.trimmingCharacters(in: .whitespaces)
        if trimmed == "DIRECT" {
            self = .direct
        } else if trimmed == "REJECT" {
            self = .reject
        } else if trimmed == "PROXY" {
            // PROXY without parentheses = proxy with empty group
            self = .proxy(groupName: "")
        } else if trimmed.hasPrefix("PROXY(") && trimmed.hasSuffix(")") {
            let groupName = String(trimmed.dropFirst(6).dropLast())
            self = .proxy(groupName: groupName)
        } else if trimmed == "PROBE" {
            // PROBE without parentheses = probe with empty group
            self = .probe(groupName: "")
        } else if trimmed.hasPrefix("PROBE(") && trimmed.hasSuffix(")") {
            let groupName = String(trimmed.dropFirst(6).dropLast())
            self = .probe(groupName: groupName)
        } else {
            self = .direct
        }
    }

    func toString() -> String {
        switch self {
        case .direct: return "DIRECT"
        case .reject: return "REJECT"
        case .proxy(let group): return group.isEmpty ? "PROXY" : "PROXY(\(group))"
        case .probe(let group): return group.isEmpty ? "PROBE" : "PROBE(\(group))"
        }
    }

    var displayName: String {
        switch self {
        case .direct: return "Direct"
        case .reject: return "Reject"
        case .proxy(let group): return group.isEmpty ? "Proxy" : "Proxy(\(group))"
        case .probe(let group): return group.isEmpty ? "Probe" : "Probe(\(group))"
        }
    }
}

// MARK: - Parsed Rule

struct ParsedRule: Equatable, Identifiable, Hashable {
    var type: RuleType
    var value: String
    var action: RuleAction

    // Stable ID based on content
    var id: String {
        "\(type.rawValue)|\(value)|\(action.toString())"
    }

    init(type: RuleType = .match, value: String = "", action: RuleAction = .direct) {
        self.type = type
        self.value = value
        self.action = action
    }

    init?(from string: String) {
        let parts = string.split(separator: ",", maxSplits: 2).map(String.init)

        guard parts.count >= 2 else { return nil }

        guard let ruleType = RuleType(rawValue: parts[0]) else { return nil }
        self.type = ruleType

        if parts.count == 3 {
            self.value = parts[1]
            self.action = RuleAction(from: parts[2])
        } else {
            self.value = ""
            self.action = RuleAction(from: parts[1])
        }
    }

    func toString() -> String {
        if type == .match {
            return "\(type.rawValue),\(action.toString())"
        }
        return "\(type.rawValue),\(value),\(action.toString())"
    }
}

// MARK: - API Stats Response Models

struct ApiStatsResponse: Decodable {
    var groups: [String: ApiGroupStats]
}

struct ApiGroupStats: Decodable {
    var selectedServer: ApiServerStats
    var servers: [ApiServerStats]

    enum CodingKeys: String, CodingKey {
        case selectedServer = "selected_server"
        case servers
    }
}

struct ApiServerStats: Decodable {
    var name: String
    var server: String
    var `protocol`: String
    var score: Double?
    var latency: Double?
    var successRate: Double?
    var success: Int?
    var failure: Int?
    var pingResults: [ApiPingResult]?

    enum CodingKeys: String, CodingKey {
        case name, server
        case `protocol` = "protocol"
        case score, latency
        case successRate = "success_rate"
        case success, failure
        case pingResults = "ping_results"
    }
}

struct ApiPingResult: Decodable {
    var success: Bool
    var error: String?
}
