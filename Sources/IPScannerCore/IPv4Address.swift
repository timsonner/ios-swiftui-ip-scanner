import Foundation

public struct IPv4Address: Hashable, Sendable, Codable, Comparable {
    public let rawValue: UInt32

    public init?(string: String) {
        guard !string.isEmpty else { return nil }
        if string.first == "+" || string.first == "-" { return nil }
        if string.contains(where: \.isWhitespace) { return nil }

        let parts = string.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else { return nil }

        var value: UInt32 = 0
        for part in parts {
            if part.isEmpty { return nil }
            if part.count > 1, part.first == "0" { return nil }
            guard let octet = UInt32(part), octet <= 255 else { return nil }
            value = (value << 8) | octet
        }
        self.rawValue = value
    }

    public init(rawValue: UInt32) {
        self.rawValue = rawValue
    }

    public var dottedDecimal: String {
        let a = (rawValue >> 24) & 0xFF
        let b = (rawValue >> 16) & 0xFF
        let c = (rawValue >> 8) & 0xFF
        let d = rawValue & 0xFF
        return "\(a).\(b).\(c).\(d)"
    }

    public static func < (lhs: IPv4Address, rhs: IPv4Address) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}