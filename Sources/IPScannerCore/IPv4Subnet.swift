import Foundation

public enum IPv4SubnetError: Error, Equatable {
    case invalidCIDR
    case invalidNetmask
    case hostCountExceedsLimit(Int)
    case notPrivateOrLinkLocal
}

public struct IPv4Subnet: Hashable, Sendable {
    public static let maxHostCount = 1024
    public static let minimumPrefixLength = 22

    public let network: IPv4Address
    public let broadcast: IPv4Address
    public let netmask: IPv4Netmask
    public let prefixLength: Int

    public var cidrNotation: String {
        "\(network.dottedDecimal)/\(prefixLength)"
    }

    public var hostCount: Int {
        let span = Int(broadcast.rawValue - network.rawValue) + 1
        return span
    }

    public init?(cidr string: String) {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let slash = trimmed.lastIndex(of: "/") else { return nil }
        let addressPart = String(trimmed[..<slash])
        let prefixPart = String(trimmed[trimmed.index(after: slash)...])
        guard let address = IPv4Address(string: addressPart),
              let prefix = Int(prefixPart),
              let mask = IPv4Netmask(prefixLength: prefix)
        else { return nil }
        self.init(address: address, netmask: mask)
    }

    public init?(address: IPv4Address, netmask: IPv4Netmask) {
        let networkValue = address.rawValue & netmask.rawValue
        let broadcastValue = networkValue | ~netmask.rawValue
        self.network = IPv4Address(rawValue: networkValue)
        self.broadcast = IPv4Address(rawValue: broadcastValue)
        self.netmask = netmask
        self.prefixLength = netmask.prefixLength
    }

    public func scanAddresses() -> [IPv4Address] {
        let start: UInt32
        let end: UInt32
        if prefixLength >= 31 {
            start = network.rawValue
            end = broadcast.rawValue
        } else {
            start = network.rawValue + 1
            end = broadcast.rawValue - 1
        }
        guard start <= end else { return [] }

        var results: [IPv4Address] = []
        results.reserveCapacity(Int(end - start + 1))
        var cursor = start
        while cursor <= end {
            results.append(IPv4Address(rawValue: cursor))
            cursor += 1
        }
        return results
    }

    public func validateForScanning(allowDocumentationRanges: Bool = false) throws {
        if prefixLength < Self.minimumPrefixLength {
            throw IPv4SubnetError.hostCountExceedsLimit(hostCount)
        }
        guard Self.isAllowedRange(network: network, prefixLength: prefixLength, allowDocumentation: allowDocumentationRanges) else {
            throw IPv4SubnetError.notPrivateOrLinkLocal
        }
    }

    public static func isAllowedRange(network: IPv4Address, prefixLength: Int, allowDocumentation: Bool) -> Bool {
        if isPrivateOrLinkLocal(network: network) { return true }
        if allowDocumentation, isDocumentation(network: network) { return true }
        return false
    }

    public static func isPrivateOrLinkLocal(network: IPv4Address) -> Bool {
        let value = network.rawValue
        let octet1 = (value >> 24) & 0xFF
        let octet2 = (value >> 16) & 0xFF

        if octet1 == 10 { return true }
        if octet1 == 172, (16 ... 31).contains(octet2) { return true }
        if octet1 == 192, octet2 == 168 { return true }
        if octet1 == 169, octet2 == 254 { return true }
        return false
    }

    public static func isDocumentation(network: IPv4Address) -> Bool {
        let value = network.rawValue
        let octet1 = (value >> 24) & 0xFF
        let octet2 = (value >> 16) & 0xFF
        if octet1 == 192, octet2 == 0 { return true }
        if octet1 == 198, octet2 == 51 { return true }
        if octet1 == 203, octet2 == 0 { return true }
        return false
    }
}