import Foundation

public enum HostSortMode: Sendable {
    case ip
    case name
    case latency
}

public enum HostFormatting {
    public static let commonPortLabels: [Int: String] = [
        22: "SSH",
        80: "HTTP",
        443: "HTTPS",
        445: "SMB",
        548: "AFP",
        3389: "RDP",
        8080: "HTTP Alt",
    ]

    public static let sweepPorts: [Int] = [80, 443, 22, 445]
    public static let detailPorts: [Int] = [22, 80, 443, 445, 548, 3389, 8080]

    public static func latencyBadge(milliseconds: Double?) -> String {
        guard let milliseconds else { return "-" }
        if milliseconds < 1 { return "<1 ms" }
        if milliseconds >= 100 { return "\(Int(milliseconds.rounded())) ms" }
        if milliseconds >= 10 { return "\(Int(milliseconds.rounded())) ms" }
        return String(format: "%.1f ms", milliseconds)
    }

    public static func openPortsSummary(ports: [Int]) -> String {
        guard !ports.isEmpty else { return "No open ports" }
        return ports.sorted().map(String.init).joined(separator: ", ")
    }

    public static func hostShareSummary(host: HostRecord) -> String {
        let name = host.hostname?.isEmpty == false ? host.hostname : nil
        let title = name ?? host.ip
        var lines = [title, host.ip]
        lines.append("Open ports: \(openPortsSummary(ports: host.openPorts))")
        lines.append("Latency: \(latencyBadge(milliseconds: host.latencyMilliseconds))")
        if !host.bonjourServices.isEmpty {
            let services = host.bonjourServices.map { "\($0.name) (\($0.type))" }.joined(separator: ", ")
            lines.append("Services: \(services)")
        }
        return lines.joined(separator: "\n")
    }

    public static func scanSummaryLine(hostCount: Int, durationSeconds: Double, subnet: String) -> String {
        let rounded = durationSeconds < 10
            ? String(format: "%.1f s", durationSeconds)
            : "\(Int(durationSeconds.rounded())) s"
        let hostLabel = hostCount == 1 ? "1 host" : "\(hostCount) hosts"
        return "\(hostLabel) in \(rounded) on \(subnet)"
    }

    public static func sortHosts(_ hosts: [HostRecord], mode: HostSortMode) -> [HostRecord] {
        switch mode {
        case .ip:
            return hosts.sorted { lhs, rhs in
                let left = IPv4Address(string: lhs.ip)?.rawValue ?? UInt32.max
                let right = IPv4Address(string: rhs.ip)?.rawValue ?? UInt32.max
                if left == right {
                    return (lhs.hostname ?? "") < (rhs.hostname ?? "")
                }
                return left < right
            }
        case .name:
            return hosts.sorted { lhs, rhs in
                let leftName = (lhs.hostname?.isEmpty == false ? lhs.hostname : lhs.ip) ?? lhs.ip
                let rightName = (rhs.hostname?.isEmpty == false ? rhs.hostname : rhs.ip) ?? rhs.ip
                if leftName == rightName {
                    return lhs.ip < rhs.ip
                }
                return leftName.localizedCaseInsensitiveCompare(rightName) == .orderedAscending
            }
        case .latency:
            return hosts.sorted { lhs, rhs in
                let left = lhs.latencyMilliseconds ?? Double.greatestFiniteMagnitude
                let right = rhs.latencyMilliseconds ?? Double.greatestFiniteMagnitude
                if left == right {
                    let leftIP = IPv4Address(string: lhs.ip)?.rawValue ?? UInt32.max
                    let rightIP = IPv4Address(string: rhs.ip)?.rawValue ?? UInt32.max
                    return leftIP < rightIP
                }
                return left < right
            }
        }
    }

    public static func label(forPort port: Int) -> String {
        commonPortLabels[port] ?? "TCP \(port)"
    }
}