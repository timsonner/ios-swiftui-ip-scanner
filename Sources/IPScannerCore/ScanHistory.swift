import Foundation

public enum ScanHistoryError: Error, Equatable {
    case decodeFailed
    case encodeFailed
}

public struct ScanHistoryStore: Sendable {
    public static let maxScans = 20

    public static func decode(from data: Data) throws -> [ScanRecord] {
        guard !data.isEmpty else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        do {
            return try decoder.decode([ScanRecord].self, from: data)
        } catch {
            throw ScanHistoryError.decodeFailed
        }
    }

    public static func encode(_ scans: [ScanRecord]) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        do {
            return try encoder.encode(scans)
        } catch {
            throw ScanHistoryError.encodeFailed
        }
    }

    public static func append(_ scan: ScanRecord, to existing: [ScanRecord]) -> [ScanRecord] {
        var items = [scan] + existing
        if items.count > maxScans {
            items = Array(items.prefix(maxScans))
        }
        return items
    }
}