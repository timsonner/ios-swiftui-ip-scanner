import Foundation

public enum HostFilter: String, Sendable, CaseIterable {
    case all
    case named
    case openPorts
}

public struct HostSearch {
    public static func matches(host: HostRecord, query: String) -> Bool {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return true }

        if host.ip.localizedCaseInsensitiveContains(needle) { return true }
        if let hostname = host.hostname, hostname.localizedCaseInsensitiveContains(needle) { return true }

        for port in host.openPorts where String(port).contains(needle) {
            return true
        }

        for service in host.bonjourServices {
            if service.name.localizedCaseInsensitiveContains(needle) { return true }
            if service.type.localizedCaseInsensitiveContains(needle) { return true }
        }
        return false
    }

    public static func filter(hosts: [HostRecord], mode: HostFilter) -> [HostRecord] {
        switch mode {
        case .all:
            return hosts
        case .named:
            return hosts.filter { host in
                guard let hostname = host.hostname else { return false }
                return !hostname.isEmpty
            }
        case .openPorts:
            return hosts.filter { !$0.openPorts.isEmpty }
        }
    }

    public static func filtered(
        hosts: [HostRecord],
        query: String,
        mode: HostFilter
    ) -> [HostRecord] {
        filter(hosts: hosts, mode: mode).filter { matches(host: $0, query: query) }
    }
}