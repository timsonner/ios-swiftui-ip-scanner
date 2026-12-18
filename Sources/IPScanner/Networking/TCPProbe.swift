import Foundation
import Network

public enum TCPProbeResult: Sendable {
    case open(latencyMs: Double)
    case closed(latencyMs: Double)
    case timeout
    case failed
}

public struct TCPProbe: Sendable {
    public var timeoutNanoseconds: UInt64

    public init(timeoutNanoseconds: UInt64 = 750_000_000) {
        self.timeoutNanoseconds = timeoutNanoseconds
    }

    public func probe(host: String, port: Int) async -> TCPProbeResult {
        guard let nwPort = NWEndpoint.Port(rawValue: UInt16(port)) else {
            return .failed
        }
        let connection = NWConnection(
            host: NWEndpoint.Host(host),
            port: nwPort,
            using: .tcp
        )

        return await withCheckedContinuation { continuation in
            let lock = NSLock()
            var finished = false

            func finish(_ result: TCPProbeResult) {
                lock.lock()
                defer { lock.unlock() }
                guard !finished else { return }
                finished = true
                connection.cancel()
                continuation.resume(returning: result)
            }

            let start = DispatchTime.now()
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    let elapsed = Double(DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds) / 1_000_000
                    finish(.open(latencyMs: elapsed))
                case .failed(let error):
                    if case .posix(.ECONNREFUSED) = error {
                        let elapsed = Double(DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds) / 1_000_000
                        finish(.closed(latencyMs: elapsed))
                        return
                    }
                    finish(.failed)
                case .cancelled:
                    finish(.timeout)
                default:
                    break
                }
            }

            connection.start(queue: .global(qos: .utility))

            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + .nanoseconds(Int(timeoutNanoseconds))) {
                finish(.timeout)
            }
        }
    }
}