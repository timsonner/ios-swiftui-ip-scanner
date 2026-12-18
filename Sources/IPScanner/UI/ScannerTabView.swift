import IPScannerCore
import SwiftUI

struct ScannerTabView: View {
    @Environment(AppModel.self) private var model
    @State private var scanStartFeedback = false
    @State private var scanDoneFeedback = false
    @State private var wasScanning = false

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            List {
                Section {
                    HStack {
                        Label(model.activeSubnetLabel, systemImage: "antenna.radiowaves.left.and.right")
                            .font(.subheadline.weight(.medium))
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("Detected subnet")
                            .accessibilityValue(model.activeSubnetLabel)
                        Spacer()
                        Button("Detect") {
                            model.refreshDetectedSubnet()
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Detect subnet")
                        .accessibilityValue("Refreshes from active network interface")
                    }

                    TextField("Custom CIDR (optional)", text: $model.customCIDR)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.asciiCapable)
                        .onSubmit { model.validateSubnet() }
                        .accessibilityLabel("Custom CIDR")
                        .accessibilityValue(
                            model.customCIDR.isEmpty ? "Not set" : model.customCIDR
                        )

                    if let error = model.subnetError {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .accessibilityLabel(error)
                    }
                } header: {
                    Text("Subnet")
                }

                Section {
                    if model.scanner.isScanning {
                        VStack(alignment: .leading, spacing: 8) {
                            ProgressView(
                                value: Double(model.scanner.progress.scanned),
                                total: Double(max(model.scanner.progress.total, 1))
                            )
                            Text("\(model.scanner.progress.scanned) of \(model.scanner.progress.total) addresses")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("Scan progress")
                        .accessibilityValue("\(model.scanner.progress.scanned) of \(model.scanner.progress.total)")

                        Button(role: .destructive) {
                            model.stopScan()
                        } label: {
                            Label("Stop scan", systemImage: "stop.fill")
                        }
                        .accessibilityLabel("Stop scan")
                        .accessibilityValue("Stops the current scan")
                    } else {
                        Button {
                            scanStartFeedback.toggle()
                            model.startScan()
                        } label: {
                            Label("Start scan", systemImage: "play.fill")
                        }
                        .disabled(model.pathObserver.connectionKind == .offline)
                        .sensoryFeedback(.start, trigger: scanStartFeedback)
                        .accessibilityLabel("Start scan")
                        .accessibilityValue(
                            model.pathObserver.connectionKind == .offline
                                ? "Unavailable while offline"
                                : "Starts scanning \(model.activeSubnetLabel)"
                        )
                    }
                }

                if model.pathObserver.connectionKind == .offline {
                    Section {
                        ContentUnavailableView(
                            "No connection",
                            systemImage: "wifi.slash",
                            description: Text("Connect to Wi-Fi or Ethernet to scan your local network.")
                        )
                    }
                } else if !model.scanner.isScanning && model.scanner.hosts.isEmpty {
                    Section {
                        if model.lastScanFinishedAt == nil && model.savedScans.isEmpty {
                            ContentUnavailableView(
                                "No hosts yet",
                                systemImage: "desktopcomputer",
                                description: Text("Start a scan to discover devices on your subnet.")
                            )
                        } else {
                            ContentUnavailableView(
                                "No hosts found",
                                systemImage: "magnifyingglass",
                                description: Text("Try another subnet or rescan when more devices are online.")
                            )
                        }
                    }
                }

                if !model.scanner.hosts.isEmpty || model.scanner.isScanning {
                    Section {
                        TextField("Search hosts", text: $model.searchText)
                            .accessibilityLabel("Search hosts")
                            .accessibilityValue(model.searchText.isEmpty ? "No filter" : model.searchText)
                        Picker("Filter", selection: $model.hostFilter) {
                            ForEach(HostFilter.allCases, id: \.self) { filter in
                                Text(filterLabel(filter)).tag(filter)
                            }
                        }
                        .accessibilityLabel("Host filter")
                        .accessibilityValue(filterLabel(model.hostFilter))
                    }

                    Section {
                        if model.filteredHosts.isEmpty {
                            ContentUnavailableView.search
                        } else {
                            ForEach(model.filteredHosts) { host in
                                NavigationLink(value: host) {
                                    HostRowView(host: host)
                                }
                            }
                        }
                    } header: {
                        Text(scanSummaryHeader)
                            .accessibilityLabel("Scan summary")
                            .accessibilityValue(scanSummaryHeader)
                    }
                }
            }
            .navigationTitle("IP Scanner")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        model.showAbout = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("About and settings")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        model.startScan()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(model.scanner.isScanning)
                    .accessibilityLabel("Rescan")
                    .accessibilityValue(
                        model.scanner.isScanning
                            ? "Unavailable while scanning"
                            : "Starts a new scan of \(model.activeSubnetLabel)"
                    )
                }
            }
            .navigationDestination(for: HostRecord.self) { host in
                HostDetailView(host: host, context: model.hostContext)
            }
            .onChange(of: model.scanner.isScanning) { _, isScanning in
                if wasScanning, !isScanning {
                    scanDoneFeedback.toggle()
                    model.saveCompletedScan(interfaceName: model.preferredInterfaceName)
                }
                wasScanning = isScanning
            }
            .sensoryFeedback(.success, trigger: scanDoneFeedback)
        }
    }

    private func filterLabel(_ filter: HostFilter) -> String {
        switch filter {
        case .all: return "All"
        case .named: return "Named"
        case .openPorts: return "Open ports"
        }
    }
}

private extension AppModel {
    var lastScanDuration: Double {
        if let started = scanStartedAt {
            return Date().timeIntervalSince(started)
        }
        return savedScans.first?.durationSeconds ?? 0
    }

    var preferredInterfaceName: String? {
        pathObserver.interfaces.first?.name
    }

    var hostContext: HostDetailContext {
        let iface = pathObserver.interfaces.first
        let network = selectedSubnet?.network.dottedDecimal
        return HostDetailContext(
            subnetCIDR: activeSubnetLabel,
            interfaceName: iface?.name,
            networkAddress: network,
            interfaceCIDR: iface?.cidr
        )
    }
}

struct HostRowView: View {
    let host: HostRecord

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: serviceIcon)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 28)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(host.hostname ?? host.ip)
                    .font(.body.weight(.semibold))
                    .lineLimit(2)
                if host.hostname != nil {
                    Text(host.ip)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                OpenPortsBadge(summary: HostFormatting.openPortsSummary(ports: host.openPorts))
            }

            Spacer(minLength: 8)

            LatencyBadge(text: HostFormatting.latencyBadge(milliseconds: host.latencyMilliseconds))
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(host.hostname ?? host.ip)
        .accessibilityValue(hostAccessibilityValue)
    }

    private var hostAccessibilityValue: String {
        var parts: [String] = []
        if host.hostname != nil {
            parts.append("IP \(host.ip)")
        }
        parts.append(HostFormatting.openPortsSummary(ports: host.openPorts))
        parts.append("Latency \(HostFormatting.latencyBadge(milliseconds: host.latencyMilliseconds))")
        return parts.joined(separator: ", ")
    }

    private var serviceIcon: String {
        if host.openPorts.contains(443) || host.openPorts.contains(80) {
            return "globe"
        }
        if host.openPorts.contains(22) {
            return "terminal"
        }
        if !host.bonjourServices.isEmpty {
            return "app.connected.to.app.below.fill"
        }
        return "desktopcomputer"
    }
}