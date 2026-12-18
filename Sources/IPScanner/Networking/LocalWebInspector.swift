import Foundation

public struct LocalWebPageInfo: Sendable, Equatable {
    public var url: URL
    public var statusCode: Int?
    public var title: String?
    public var headers: [HTTPHeaderLine]

    public init(url: URL, statusCode: Int?, title: String?, headers: [HTTPHeaderLine]) {
        self.url = url
        self.statusCode = statusCode
        self.title = title
        self.headers = headers
    }
}

public struct HTTPHeaderLine: Hashable, Sendable {
    public var name: String
    public var value: String
}

public enum LocalWebInspector {
    public static func preferredURL(host: String, httpsOpen: Bool, httpOpen: Bool) -> URL? {
        if httpsOpen, let url = URL(string: "https://\(host)/") { return url }
        if httpOpen, let url = URL(string: "http://\(host)/") { return url }
        return nil
    }

    public static func inspect(host: String, httpsOpen: Bool, httpOpen: Bool) async -> LocalWebPageInfo? {
        guard let url = preferredURL(host: host, httpsOpen: httpsOpen, httpOpen: httpOpen) else {
            return nil
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 8
        request.setValue("IPScanner/1.0", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let http = response as? HTTPURLResponse
            let status = http?.statusCode
            let headerLines = headerLines(from: http)
            let title = parseTitle(from: data)
            return LocalWebPageInfo(url: url, statusCode: status, title: title, headers: headerLines)
        } catch {
            return LocalWebPageInfo(url: url, statusCode: nil, title: nil, headers: [])
        }
    }

    private static func headerLines(from response: HTTPURLResponse?) -> [HTTPHeaderLine] {
        guard let response else { return [] }
        return response.allHeaderFields
            .compactMap { key, value -> HTTPHeaderLine? in
                guard let name = key as? String else { return nil }
                return HTTPHeaderLine(name: name, value: String(describing: value))
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private static func parseTitle(from data: Data) -> String? {
        guard let html = String(data: data.prefix(128_000), encoding: .utf8)
            ?? String(data: data.prefix(128_000), encoding: .isoLatin1)
        else { return nil }

        guard let startRange = html.range(of: "<title", options: .caseInsensitive),
              let openEnd = html[startRange.upperBound...].range(of: ">")
        else { return nil }

        let afterOpen = html[openEnd.upperBound...]
        guard let closeStart = afterOpen.range(of: "</title>", options: .caseInsensitive) else { return nil }
        let title = afterOpen[..<closeStart.lowerBound]
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? nil : title
    }
}