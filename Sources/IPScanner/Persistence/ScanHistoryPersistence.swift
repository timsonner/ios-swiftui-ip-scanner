import Foundation
import IPScannerCore

public enum ScanHistoryPersistence {
    public static func load() -> [ScanRecord] {
        guard let url = storeURL(),
              let data = try? Data(contentsOf: url)
        else { return [] }
        return (try? ScanHistoryStore.decode(from: data)) ?? []
    }

    public static func save(_ scans: [ScanRecord]) {
        guard let url = storeURL(),
              let data = try? ScanHistoryStore.encode(scans)
        else { return }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try data.write(to: url, options: .atomic)
        } catch {}
    }

    private static func storeURL() -> URL? {
        guard let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return nil
        }
        return base.appendingPathComponent("IPScanner", isDirectory: true)
            .appendingPathComponent("scan-history.json")
    }
}