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
                    if model.pathObserver.isExpensive {
                        Text("This connection is marked expensive.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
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
                            NavigationLink(value: scan) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(scan.subnetCIDR)
                                        .font(.body.weight(.semibold))
                                    Text(HostFormatting.scanSummaryLine(
                                        hostCount: scan.hosts.count,
                                        durationSeconds: scan.durationSeconds,
                                        subnet: scan.subnetCIDR
                                    ))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                }
                            }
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
                if let data = try? ScanHistoryStore.encode([scan]),
                   let text = String(data: data, encoding: .utf8)
                {
                    ShareLink(item: text) {
                        Label("Share JSON", systemImage: "curlybraces")
                    }
                }
            }

            Section {
                TextField("Search", text: $query)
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