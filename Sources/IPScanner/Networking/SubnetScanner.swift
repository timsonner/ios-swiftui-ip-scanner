import Foundation
import IPScannerCore

public struct ScanProgress: Sendable {
    public var scanned: Int
    public var total: Int
}

public struct SubnetScanResult: Sendable {
    public var hosts: [HostRecord]
    public var progress: ScanProgress
}

@MainActor
public final class SubnetScanner {
    public private(set) var isScanning = false
    public private(set) var progress = ScanProgress(scanned: 0, total: 0)
    public private(set) var hosts: [HostRecord] = []

    private var scanTask: Task<Void, Never>?
    private let probe = TCPProbe()
    private let maxConcurrency = 32

    public init() {}

    public func cancel() {
        scanTask?.cancel()
        scanTask = nil
        isScanning = false
    }

    public func scan(subnet: IPv4Subnet, bonjour: BonjourDiscovery) {
        cancel()
        let addresses = subnet.scanAddresses()
        progress = ScanProgress(scanned: 0, total: addresses.count)
        hosts = []
        isScanning = true

        scanTask = Task { [weak self] in
            guard let self else { return }
            await self.runScan(addresses: addresses, bonjour: bonjour)
        }
    }

    private func runScan(addresses: [IPv4Address], bonjour: BonjourDiscovery) async {
        var discovered: [String: HostRecord] = [:]
        var scannedCount = 0

        await withTaskGroup(of: HostRecord?.self) { group in
            var iterator = addresses.makeIterator()

            func enqueueNext() {
                guard let next = iterator.next() else { return }
                let ip = next.dottedDecimal
                group.addTask { [probe] in
                    if Task.isCancelled { return nil }
                    var openPorts: [Int] = []
                    var bestLatency: Double?
                    var isAlive = false
                    for port in HostFormatting.sweepPorts {
                        let result = await probe.probe(host: ip, port: port)
                        switch result {
                        case .open(let latency):
                            isAlive = true
                            openPorts.append(port)
                            if let bestLatency {
                                bestLatency = min(bestLatency, latency)
                            } else {
                                bestLatency = latency
                            }
                        case .closed(let latency):
                            isAlive = true
                            if let bestLatency {
                                bestLatency = min(bestLatency, latency)
                            } else {
                                bestLatency = latency
                            }
                        default:
                            break
                        }
                    }
                    guard isAlive else { return nil }
                    let hostname = await MainActor.run { bonjour.hostname(for: ip) }
                    return HostRecord(
                        ip: ip,
                        hostname: hostname,
                        latencyMilliseconds: bestLatency,
                        openPorts: openPorts
                    )
                }
            }

            for _ in 0 ..< min(maxConcurrency, addresses.count) {
                enqueueNext()
            }

            while let result = await group.next() {
                scannedCount += 1
                if let host = result {
                    discovered[host.ip] = host
                }
                progress = ScanProgress(scanned: scannedCount, total: addresses.count)
                hosts = HostFormatting.sortHosts(Array(discovered.values), mode: .ip)
                enqueueNext()
                if Task.isCancelled { group.cancelAll() }
            }
        }

        let bonjourMap = bonjour.snapshot().reduce(into: [String: [BonjourServiceRecord]]()) { partial, entry in
            partial[entry.ip] = entry.services
        }
        for (ip, record) in discovered {
            var updated = record
            if let services = bonjourMap[ip], !services.isEmpty {
                updated.bonjourServices = services
                if updated.hostname == nil, let name = services.first?.name {
                    updated.hostname = name
                }
            }
            discovered[ip] = updated
        }
        for entry in bonjour.snapshot() where discovered[entry.ip] == nil {
            discovered[entry.ip] = HostRecord(
                ip: entry.ip,
                hostname: entry.services.first?.name,
                openPorts: [],
                bonjourServices: entry.services
            )
        }
        hosts = HostFormatting.sortHosts(Array(discovered.values), mode: .ip)
        isScanning = false
        scanTask = nil
    }
}