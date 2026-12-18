import Foundation
import Network
import Observation

@MainActor
@Observable
public final class PathObserver {
    public enum ConnectionKind: String, Sendable {
        case offline
        case wifi
        case wired
        case cellular
        case other
    }

    public private(set) var connectionKind: ConnectionKind = .offline
    public private(set) var isExpensive: Bool = false
    public private(set) var interfaces: [LocalIPv4Interface] = []

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.timsonner.IPScanner.path")

    public init() {
        monitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in
                self?.apply(path: path)
            }
        }
        monitor.start(queue: queue)
        interfaces = LocalInterfaceProvider.activeInterfaces()
    }

    deinit {
        monitor.cancel()
    }

    public func refreshInterfaces() {
        interfaces = LocalInterfaceProvider.activeInterfaces()
    }

    private func apply(path: NWPath) {
        if path.status != .satisfied {
            connectionKind = .offline
        } else if path.usesInterfaceType(.wifi) {
            connectionKind = .wifi
        } else if path.usesInterfaceType(.wiredEthernet) {
            connectionKind = .wired
        } else if path.usesInterfaceType(.cellular) {
            connectionKind = .cellular
        } else {
            connectionKind = .other
        }
        isExpensive = path.isExpensive
        refreshInterfaces()
    }
}