import Foundation

public enum IPv4NetmaskError: Error, Equatable {
    case invalidFormat
    case nonContiguous
}

public struct IPv4Netmask: Hashable, Sendable {
    public let rawValue: UInt32
    public let prefixLength: Int

    public init?(prefixLength: Int) {
        guard (0 ... 32).contains(prefixLength) else { return nil }
        if prefixLength == 0 {
            self.rawValue = 0
            self.prefixLength = 0
            return
        }
        let mask = UInt32.max << (32 - prefixLength)
        self.rawValue = mask
        self.prefixLength = prefixLength
    }

    public init?(dottedDecimal string: String) {
        guard let address = IPv4Address(string: string) else { return nil }
        let mask = address.rawValue
        guard IPv4Netmask.isContiguous(mask) else { return nil }
        self.rawValue = mask
        self.prefixLength = IPv4Netmask.prefixLength(for: mask)
    }

    public static func isContiguous(_ mask: UInt32) -> Bool {
        if mask == 0 { return true }
        let inverted = ~mask
        return inverted & (inverted + 1) == 0
    }

    public static func prefixLength(for mask: UInt32) -> Int {
        var count = 0
        var value = mask
        while value & 0x8000_0000 != 0 {
            count += 1
            value <<= 1
        }
        return count
    }

    public var dottedDecimal: String {
        IPv4Address(rawValue: rawValue).dottedDecimal
    }
}