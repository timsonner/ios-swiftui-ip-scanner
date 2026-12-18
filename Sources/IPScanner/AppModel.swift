import Foundation
import IPScannerCore
import Observation

@MainActor
@Observable
final class AppModel {
    var customCIDR: String = ""
    var selectedSubnet: IPv4Subnet?
    var subnetError: String?
    var searchText: String = ""
    var hostFilter: HostFilter = .all
    var savedScans: [ScanRecord] = []
    var scanStartedAt: Date?
    var lastScanFinishedAt: Date?
    var showAbout = false
    var localNetworkDenied = false

    let pathObserver = PathObserver()
    let bonjour = BonjourDiscovery()
    let scanner = SubnetScanner()

    init() {
        selectedSubnet = LocalInterfaceProvider.preferredSubnet()
        savedScans = ScanHistoryPersistence.load()
        bonjour.start()
    }

    var activeSubnetLabel: String {
        if let selectedSubnet {
            return selectedSubnet.cidrNotation
        }
        return "No subnet detected"
    }

    var filteredHosts: [HostRecord] {
        HostSearch.filtered(hosts: scanner.hosts, query: searchText, mode: hostFilter)
    }

    func refreshDetectedSubnet() {
        selectedSubnet = LocalInterfaceProvider.preferredSubnet()
        validateSubnet()
    }

    func validateSubnet() {
        subnetError = nil
        let candidate: IPv4Subnet?
        if customCIDR.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            candidate = selectedSubnet
        } else if let parsed = IPv4Subnet(cidr: customCIDR) {
            candidate = parsed
        } else {
            subnetError = "Enter a valid CIDR such as 192.168.1.0/24."
            return
        }
        guard let candidate else {
            subnetError = "Connect to Wi-Fi to detect your subnet, or enter a custom CIDR."
            return
        }
        do {
            try candidate.validateForScanning()
            selectedSubnet = candidate
        } catch IPv4SubnetError.hostCountExceedsLimit {
            subnetError = "This network has more than 1,024 addresses. Use a prefix of /22 or longer."
        } catch IPv4SubnetError.notPrivateOrLinkLocal {
            subnetError = "Only private or link-local ranges can be scanned."
        } catch {
            subnetError = "This subnet cannot be scanned."
        }
    }

    func startScan() {
        validateSubnet()
        guard subnetError == nil, let subnet = selectedSubnet else { return }
        if pathObserver.connectionKind == .offline {
            subnetError = "You are offline. Connect to a local network to scan."
            return
        }
        scanStartedAt = Date()
        bonjour.start()
        scanner.scan(subnet: subnet, bonjour: bonjour)
    }

    func stopScan() {
        scanner.cancel()
    }

    func saveCompletedScan(interfaceName: String?) {
        guard !scanner.isScanning, let started = scanStartedAt else { return }
        let duration = Date().timeIntervalSince(started)
        guard let subnet = selectedSubnet else { return }
        let record = ScanRecord(
            durationSeconds: duration,
            subnetCIDR: subnet.cidrNotation,
            interfaceName: interfaceName,
            hosts: scanner.hosts
        )
        savedScans = ScanHistoryStore.append(record, to: savedScans)
        ScanHistoryPersistence.save(savedScans)
        scanStartedAt = nil
        lastScanFinishedAt = Date()
    }

    func deleteScan(at offsets: IndexSet) {
        var copy = savedScans
        copy.remove(atOffsets: offsets)
        savedScans = copy
        ScanHistoryPersistence.save(savedScans)
    }

    func clearHistory() {
        savedScans = []
        ScanHistoryPersistence.save(savedScans)
    }

    func exportJSON(for scan: ScanRecord) -> Data? {
        try? ScanHistoryStore.encode([scan])
    }
}