import Foundation
import IPScannerCore
import Network

public struct BonjourHostEntry: Hashable, Sendable {
    public var ip: String
    public var services: [BonjourServiceRecord]
}

@MainActor
public final class BonjourDiscovery {
    public static let serviceTypes = [
        "_http._tcp",
        "_https._tcp",
        "_ssh._tcp",
        "_smb._tcp",
        "_afpovertcp._tcp",
        "_rfb._tcp",
        "_airplay._tcp",
        "_ipp._tcp",
        "_printer._tcp",
        "_googlecast._tcp",
        "_hap._tcp",
        "_device-info._tcp",
    ]

    private var browsers: [NWBrowser] = []
    private var entries: [String: [BonjourServiceRecord]] = [:]

    public init() {}

    public func start() {
        stop()
        for type in Self.serviceTypes {
            let browser = NWBrowser(for: .bonjour(type: type, domain: nil), using: .tcp)
            browser.stateUpdateHandler = { _ in }
            browser.browseResultsChangedHandler = { [weak self] results, _ in
                Task { @MainActor in
                    self?.merge(results: results, type: type)
                }
            }
            browser.start(queue: .main)
            browsers.append(browser)
        }
    }

    public func stop() {
        for browser in browsers {
            browser.cancel()
        }
        browsers = []
    }

    public func snapshot() -> [BonjourHostEntry] {
        entries.map { key, services in
            BonjourHostEntry(ip: key, services: services.sorted { $0.name < $1.name })
        }.sorted { $0.ip < $1.ip }
    }

    public func hostname(for ip: String) -> String? {
        guard let services = entries[ip], let first = services.first else { return nil }
        return first.name
    }

    private func merge(results: Set<NWBrowser.Result>, type: String) {
        for result in results {
            let endpoint = result.endpoint
            guard case let .service(name, serviceType, _, _) = endpoint else {
                continue
            }
            resolve(endpoint: endpoint, name: name, type: serviceType)
        }
    }

    private func resolve(endpoint: NWEndpoint, name: String, type: String) {
        let connection = NWConnection(to: endpoint, using: .tcp)
        connection.stateUpdateHandler = { [weak self] state in
            guard let self else { return }
            if case .ready = state {
                if let path = connection.currentPath,
                   let remote = path.remoteEndpoint,
                   case let .hostPort(host, _) = remote,
                   let ip = Self.ipString(from: host)
                {
                    Task { @MainActor in
                        var list = self.entries[ip, default: []]
                        let record = BonjourServiceRecord(name: name, type: type)
                        if !list.contains(record) {
                            list.append(record)
                            self.entries[ip] = list
                        }
                    }
                }
                connection.cancel()
            } else if case .failed = state {
                connection.cancel()
            }
        }
        connection.start(queue: .global(qos: .utility))
    }

    private static func ipString(from host: NWEndpoint.Host) -> String? {
        switch host {
        case .ipv4(let ipv4):
            return "\(ipv4)"
        case .name(let hostname, _):
            return hostname
        default:
            return nil
        }
    }
}