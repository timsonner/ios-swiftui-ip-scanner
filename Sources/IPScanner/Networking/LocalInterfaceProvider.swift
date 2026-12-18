import Foundation
import IPScannerCore

#if canImport(Darwin)
import Darwin
#endif

public struct LocalIPv4Interface: Identifiable, Hashable, Sendable {
    public var id: String { name }
    public var name: String
    public var address: String
    public var netmask: String
    public var broadcast: String
    public var cidr: String
}

public enum LocalInterfaceProvider {
    public static func activeInterfaces() -> [LocalIPv4Interface] {
        #if canImport(Darwin)
        return interfacesFromGetifaddrs()
        #else
        return []
        #endif
    }

    public static func preferredSubnet() -> IPv4Subnet? {
        let interfaces = activeInterfaces()
        let ordered = interfaces.sorted { lhs, rhs in
            score(name: lhs.name) > score(name: rhs.name)
        }
        for item in ordered {
            if let address = IPv4Address(string: item.address),
               let mask = IPv4Netmask(dottedDecimal: item.netmask),
               let subnet = IPv4Subnet(address: address, netmask: mask)
            {
                return subnet
            }
        }
        return nil
    }

    private static func score(name: String) -> Int {
        if name == "en0" { return 100 }
        if name.hasPrefix("en") { return 50 }
        if name.hasPrefix("bridge") { return 10 }
        return 1
    }

    #if canImport(Darwin)
    private static func interfacesFromGetifaddrs() -> [LocalIPv4Interface] {
        var ifaddrPointer: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPointer) == 0, let first = ifaddrPointer else { return [] }
        defer { freeifaddrs(ifaddrPointer) }

        var results: [LocalIPv4Interface] = []
        var pointer: UnsafeMutablePointer<ifaddrs>? = first
        while let current = pointer {
            defer { pointer = current.pointee.ifa_next }

            let name = String(cString: current.pointee.ifa_name)
            if name == "lo0" { continue }

            guard let addressString = sockaddrString(pointer: current, keyPath: \.ifa_addr),
                  let netmaskString = sockaddrString(pointer: current, keyPath: \.ifa_netmask)
            else { continue }

            var broadcastString = addressString
            if let broad = sockaddrString(pointer: current, keyPath: \.ifa_dstaddr) {
                broadcastString = broad
            } else if let ipv4 = IPv4Address(string: addressString),
                      let mask = IPv4Netmask(dottedDecimal: netmaskString),
                      let subnet = IPv4Subnet(address: ipv4, netmask: mask)
            {
                broadcastString = subnet.broadcast.dottedDecimal
            }

            let cidr: String
            if let ipv4 = IPv4Address(string: addressString),
               let mask = IPv4Netmask(dottedDecimal: netmaskString),
               let subnet = IPv4Subnet(address: ipv4, netmask: mask)
            {
                cidr = subnet.cidrNotation
            } else {
                cidr = "\(addressString)/?"
            }

            results.append(
                LocalIPv4Interface(
                    name: name,
                    address: addressString,
                    netmask: netmaskString,
                    broadcast: broadcastString,
                    cidr: cidr
                )
            )
        }
        return results
    }

    private static func sockaddrString(
        pointer: UnsafeMutablePointer<ifaddrs>,
        keyPath: KeyPath<ifaddrs, UnsafeMutablePointer<sockaddr>?>
    ) -> String? {
        guard let raw = pointer.pointee[keyPath: keyPath],
              raw.pointee.sa_family == UInt8(AF_INET)
        else { return nil }
        var addr = raw.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee }
        var buffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
        guard inet_ntop(AF_INET, &addr.sin_addr, &buffer, socklen_t(INET_ADDRSTRLEN)) != nil else {
            return nil
        }
        return String(cString: buffer)
    }
    #endif
}