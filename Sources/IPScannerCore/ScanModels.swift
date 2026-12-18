import Foundation

public struct BonjourServiceRecord: Hashable, Sendable, Codable {
    public var name: String
    public var type: String

    public init(name: String, type: String) {
        self.name = name
        self.type = type
    }
}

public struct PortStatus: Hashable, Sendable, Codable {
    public enum State: String, Sendable, Codable {
        case unknown
        case open
        case closed
        case timeout
    }

    public var port: Int
    public var state: State
    public var label: String

    public init(port: Int, state: State, label: String) {
        self.port = port
        self.state = state
        self.label = label
    }
}

public struct HostRecord: Hashable, Sendable, Codable, Identifiable {
    public var id: String { ip }
    public var ip: String
    public var hostname: String?
    public var latencyMilliseconds: Double?
    public var openPorts: [Int]
    public var bonjourServices: [BonjourServiceRecord]

    public init(
        ip: String,
        hostname: String? = nil,
        latencyMilliseconds: Double? = nil,
        openPorts: [Int] = [],
        bonjourServices: [BonjourServiceRecord] = []
    ) {
        self.ip = ip
        self.hostname = hostname
        self.latencyMilliseconds = latencyMilliseconds
        self.openPorts = openPorts.sorted()
        self.bonjourServices = bonjourServices
    }
}

public struct ScanRecord: Hashable, Sendable, Codable, Identifiable {
    public var id: UUID
    public var startedAt: Date
    public var durationSeconds: Double
    public var subnetCIDR: String
    public var interfaceName: String?
    public var hosts: [HostRecord]

    public init(
        id: UUID = UUID(),
        startedAt: Date = Date(),
        durationSeconds: Double,
        subnetCIDR: String,
        interfaceName: String? = nil,
        hosts: [HostRecord]
    ) {
        self.id = id
        self.startedAt = startedAt
        self.durationSeconds = durationSeconds
        self.subnetCIDR = subnetCIDR
        self.interfaceName = interfaceName
        self.hosts = hosts
    }
}