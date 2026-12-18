import IPScannerCore
import SwiftUI
#if os(iOS)
import UIKit
#endif

struct HostDetailContext {
    var subnetCIDR: String
    var interfaceName: String?
    var networkAddress: String?
    var interfaceCIDR: String?
}

struct HostDetailView: View {
    let host: HostRecord
    let context: HostDetailContext

    @State private var portStates: [Int: PortStatus] = [:]
    @State private var isProbing = false
    @State private var copyTrigger = false
    @State private var showWebPreview = false
    private let probe = TCPProbe()

    private var httpOpen: Bool {
        portStates[80]?.state == .open || host.openPorts.contains(80)
    }

    private var httpsOpen: Bool {
        portStates[443]?.state == .open || host.openPorts.contains(443)
    }

    private var canPreviewWeb: Bool {
        httpOpen || httpsOpen
    }

    var body: some View {
        List {
            Section("Host") {
                LabeledContent("IP", value: host.ip)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("IP address")
                    .accessibilityValue(host.ip)
                if let hostname = host.hostname, !hostname.isEmpty {
                    LabeledContent("Name", value: hostname)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Hostname")
                        .accessibilityValue(hostname)
                }
                LabeledContent("Latency", value: HostFormatting.latencyBadge(milliseconds: host.latencyMilliseconds))
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Latency")
                    .accessibilityValue(HostFormatting.latencyBadge(milliseconds: host.latencyMilliseconds))
            }

            Section("Network") {
                LabeledContent("Scan subnet", value: context.subnetCIDR)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Scan subnet")
                    .accessibilityValue(context.subnetCIDR)
                if let interfaceName = context.interfaceName {
                    LabeledContent("Interface", value: interfaceName)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Network interface")
                        .accessibilityValue(interfaceName)
                }
                if let networkAddress = context.networkAddress {
                    LabeledContent("Network", value: networkAddress)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Network address")
                        .accessibilityValue(networkAddress)
                }
                if let interfaceCIDR = context.interfaceCIDR {
                    LabeledContent("Interface CIDR", value: interfaceCIDR)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Interface CIDR")
                        .accessibilityValue(interfaceCIDR)
                }
            }

            if !host.bonjourServices.isEmpty {
                Section("Bonjour services") {
                    ForEach(host.bonjourServices, id: \.self) { service in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(service.name)
                                .font(.body.weight(.medium))
                            Text(service.type)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Bonjour service")
                        .accessibilityValue("\(service.name), type \(service.type)")
                    }
                }
            }

            if canPreviewWeb {
                Section("Web") {
                    Button {
                        showWebPreview = true
                    } label: {
                        Label("Open web preview", systemImage: "safari")
                    }
                    .accessibilityLabel("Open web preview")
                    .accessibilityValue(webPreviewAccessibilityValue)
                }
            }

            Section("TCP ports") {
                if isProbing {
                    ProgressView("Checking common ports")
                        .accessibilityLabel("Port check")
                        .accessibilityValue("Checking common ports")
                }
                ForEach(HostFormatting.detailPorts, id: \.self) { port in
                    let status = portStates[port]
                    HStack {
                        Text(HostFormatting.label(forPort: port))
                        Spacer()
                        Text(stateLabel(for: status))
                            .foregroundStyle(stateColor(for: status))
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(HostFormatting.label(forPort: port))")
                    .accessibilityValue(stateLabel(for: status))
                }
            }

            Section {
                LatencyBarView(latencyMs: host.latencyMilliseconds)
            } header: {
                Text("Latency")
            }
        }
        .navigationTitle(host.hostname ?? host.ip)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                ShareLink(item: HostFormatting.hostShareSummary(host: host)) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                .accessibilityLabel("Share host summary")
                .accessibilityValue(host.ip)
                Button {
                    copyTrigger.toggle()
                    #if os(iOS)
                    UIPasteboard.general.string = HostFormatting.hostShareSummary(host: host)
                    #endif
                } label: {
                    Label("Copy", systemImage: "doc.on.doc")
                }
                .sensoryFeedback(.success, trigger: copyTrigger)
                .accessibilityLabel("Copy host summary")
                .accessibilityValue(host.ip)
            }
        }
        .sheet(isPresented: $showWebPreview) {
            WebPreviewSheet(host: host, httpsOpen: httpsOpen, httpOpen: httpOpen)
        }
        .task {
            await runPortProbe()
        }
    }

    private func runPortProbe() async {
        isProbing = true
        var updated: [Int: PortStatus] = [:]
        for port in HostFormatting.detailPorts {
            if host.openPorts.contains(port) {
                updated[port] = PortStatus(port: port, state: .open, label: HostFormatting.label(forPort: port))
                portStates = updated
                continue
            }
            let result = await probe.probe(host: host.ip, port: port)
            let state: PortStatus.State
            switch result {
            case .open: state = .open
            case .closed: state = .closed
            case .timeout: state = .timeout
            case .failed: state = .timeout
            }
            updated[port] = PortStatus(port: port, state: state, label: HostFormatting.label(forPort: port))
            portStates = updated
        }
        isProbing = false
    }

    private var webPreviewAccessibilityValue: String {
        switch (httpsOpen, httpOpen) {
        case (true, true): return "HTTPS and HTTP available"
        case (true, false): return "HTTPS available"
        case (false, true): return "HTTP available"
        default: return "Web ports open"
        }
    }

    private func stateLabel(for status: PortStatus?) -> String {
        guard let status else { return "Pending" }
        switch status.state {
        case .open: return "Open"
        case .closed: return "Closed"
        case .timeout: return "Timeout"
        case .unknown: return "Pending"
        }
    }

    private func stateColor(for status: PortStatus?) -> Color {
        guard let status else { return .secondary }
        switch status.state {
        case .open: return .green
        case .closed: return .secondary
        case .timeout: return .orange
        case .unknown: return .secondary
        }
    }
}

struct LatencyBarView: View {
    let latencyMs: Double?

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let fraction = normalizedLatency
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(.quaternary)
                .overlay(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(.tint)
                        .frame(width: max(4, width * fraction))
                }
        }
        .frame(height: 10)
        .accessibilityLabel("Latency bar")
        .accessibilityValue(HostFormatting.latencyBadge(milliseconds: latencyMs))
    }

    private var normalizedLatency: CGFloat {
        guard let latencyMs else { return 0 }
        let clamped = min(max(latencyMs, 0), 200)
        return CGFloat(clamped / 200)
    }
}