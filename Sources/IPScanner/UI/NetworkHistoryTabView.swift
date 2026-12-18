import IPScannerCore
import SwiftUI

struct NetworkHistoryTabView: View {
    @Environment(AppModel.self) private var model
    @State private var confirmClear = false

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            List {
                Section("Connection") {
                    LabeledContent("Status", value: connectionLabel)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Connection status")
                        .accessibilityValue(connectionLabel)
                    if model.pathObserver.isExpensive {
                        Text("This connection is marked expensive.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .accessibilityLabel("Connection cost")
                            .accessibilityValue("Expensive data connection")
                    }
                }

                Section("Interfaces") {
                    if model.pathObserver.interfaces.isEmpty {
                        ContentUnavailableView(
                            "No IPv4 interfaces",
                            systemImage: "network.slash",
                            description: Text("An active local IPv4 interface is required to scan.")
                        )
                    } else {
                        ForEach(model.pathObserver.interfaces) { iface in
                            InterfaceCard(interface: iface)
                        }
                    }
                }

                Section("Saved scans") {
                    if model.savedScans.isEmpty {
                        ContentUnavailableView(
                            "No saved scans",
                            systemImage: "clock.arrow.circlepath",
                            description: Text("Completed scans appear here for quick reference.")
                        )
                    } else {
                        ForEach(model.savedScans) { scan in
                            let summary = HostFormatting.scanSummaryLine(
                                hostCount: scan.hosts.count,
                                durationSeconds: scan.durationSeconds,
                                subnet: scan.subnetCIDR
                            )
                            NavigationLink(value: scan) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(scan.subnetCIDR)
                                        .font(.body.weight(.semibold))
                                    Text(summary)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .accessibilityLabel("Saved scan \(scan.subnetCIDR)")
                            .accessibilityValue(summary)
                        }
                        .onDelete { offsets in
                            model.deleteScan(at: offsets)
                        }
                    }
                }

                if !model.savedScans.isEmpty {
                    Section {
                        Button(role: .destructive) {
                            confirmClear = true
                        } label: {
                            Text("Clear scan history")
                        }
                        .accessibilityLabel("Clear scan history")
                        .accessibilityValue("Removes all saved scans")
                    }
                }
            }
            .navigationTitle("Network")
            .navigationDestination(for: ScanRecord.self) { scan in
                SavedScanHostsView(scan: scan, context: model.hostContext)
            }
            .confirmationDialog(
                "Clear all saved scans?",
                isPresented: $confirmClear,
                titleVisibility: .visible
            ) {
                Button("Clear history", role: .destructive) {
                    model.clearHistory()
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    private var connectionLabel: String {
        switch model.pathObserver.connectionKind {
        case .offline: return "Offline"
        case .wifi: return "Wi-Fi"
        case .wired: return "Ethernet"
        case .cellular: return "Cellular"
        case .other: return "Connected"
        }
    }
}

struct InterfaceCard: View {
    let interface: LocalIPv4Interface

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(interface.name)
                .font(.headline)
            LabeledContent("Address", value: interface.address)
            LabeledContent("Netmask", value: interface.netmask)
            LabeledContent("Broadcast", value: interface.broadcast)
            LabeledContent("CIDR", value: interface.cidr)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Interface \(interface.name)")
        .accessibilityValue(
            "Address \(interface.address), netmask \(interface.netmask), broadcast \(interface.broadcast), CIDR \(interface.cidr)"
        )
    }
}

struct SavedScanHostsView: View {
    let scan: ScanRecord
    let context: HostDetailContext

    @State private var query = ""

    private var hosts: [HostRecord] {
        HostSearch.filtered(hosts: scan.hosts, query: query, mode: .all)
    }

    var body: some View {
        List {
            Section {
                ShareLink(item: exportCSV()) {
                    Label("Share CSV", systemImage: "tablecells")
                }
                .accessibilityLabel("Share scan as CSV")
                .accessibilityValue("Exports \(scan.hosts.count) hosts from \(scan.subnetCIDR)")
                if let data = try? ScanHistoryStore.encode([scan]),
                   let text = String(data: data, encoding: .utf8)
                {
                    ShareLink(item: text) {
                        Label("Share JSON", systemImage: "curlybraces")
                    }
                    .accessibilityLabel("Share scan as JSON")
                    .accessibilityValue("Exports \(scan.hosts.count) hosts from \(scan.subnetCIDR)")
                }
            }

            Section {
                TextField("Search", text: $query)
                    .accessibilityLabel("Search saved scan hosts")
                    .accessibilityValue(query.isEmpty ? "No filter" : query)
            }

            Section {
                if hosts.isEmpty {
                    ContentUnavailableView.search
                } else {
                    ForEach(hosts) { host in
                        NavigationLink(value: host) {
                            HostRowView(host: host)
                        }
                    }
                }
            }
        }
        .navigationTitle(scan.subnetCIDR)
        .navigationDestination(for: HostRecord.self) { host in
            HostDetailView(
                host: host,
                context: HostDetailContext(
                    subnetCIDR: scan.subnetCIDR,
                    interfaceName: scan.interfaceName ?? context.interfaceName,
                    networkAddress: context.networkAddress,
                    interfaceCIDR: context.interfaceCIDR
                )
            )
        }
    }

    private func exportCSV() -> String {
        var lines = ["ip,hostname,latency_ms,open_ports"]
        for host in scan.hosts {
            let name = host.hostname ?? ""
            let latency = host.latencyMilliseconds.map { String($0) } ?? ""
            let ports = host.openPorts.map(String.init).joined(separator: ";")
            lines.append("\(host.ip),\(name),\(latency),\(ports)")
        }
        return lines.joined(separator: "\n")
    }
}