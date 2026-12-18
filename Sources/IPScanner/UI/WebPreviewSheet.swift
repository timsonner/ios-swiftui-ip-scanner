import IPScannerCore
import SwiftUI

#if canImport(WebKit) && os(iOS)
import WebKit
#endif

struct WebPreviewSheet: View {
    let host: HostRecord
    let httpsOpen: Bool
    let httpOpen: Bool

    @State private var pageInfo: LocalWebPageInfo?
    @State private var isLoading = true
    @State private var selectedTab = 0
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView("Loading page info")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .accessibilityLabel("Loading page info")
                        .accessibilityValue("In progress")
                } else if let pageInfo {
                    VStack(spacing: 0) {
                        Picker("Section", selection: $selectedTab) {
                            Text("Preview").tag(0)
                            Text("Headers").tag(1)
                            Text("Details").tag(2)
                        }
                        .pickerStyle(.segmented)
                        .padding()
                        .accessibilityLabel("Web preview section")
                        .accessibilityValue(webPreviewSectionName)

                        switch selectedTab {
                        case 1:
                            headersTab(pageInfo: pageInfo)
                        case 2:
                            detailsTab(pageInfo: pageInfo)
                        default:
                            previewTab(pageInfo: pageInfo)
                        }
                    }
                } else {
                    ContentUnavailableView(
                        "Preview unavailable",
                        systemImage: "wifi.exclamationmark",
                        description: Text("Could not load a web page from this host.")
                    )
                }
            }
            .navigationTitle(host.hostname ?? host.ip)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                        .accessibilityLabel("Done")
                        .accessibilityValue("Closes web preview")
                }
            }
            .task {
                isLoading = true
                pageInfo = await LocalWebInspector.inspect(host: host.ip, httpsOpen: httpsOpen, httpOpen: httpOpen)
                isLoading = false
            }
        }
    }

    @ViewBuilder
    private func previewTab(pageInfo: LocalWebPageInfo) -> some View {
        #if canImport(WebKit) && os(iOS)
        LocalWebView(url: pageInfo.url)
            .ignoresSafeArea(edges: .bottom)
            .accessibilityLabel("Web page preview")
            .accessibilityValue(pageInfo.url.absoluteString)
        #else
        ContentUnavailableView("Preview on iOS", systemImage: "iphone")
        #endif
    }

    private func headersTab(pageInfo: LocalWebPageInfo) -> some View {
        List {
            if pageInfo.headers.isEmpty {
                Text("No response headers were returned.")
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Response headers")
                    .accessibilityValue("None returned")
            } else {
                ForEach(pageInfo.headers, id: \.self) { line in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(line.name)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(line.value)
                            .font(.body)
                            .textSelection(.enabled)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Header \(line.name)")
                    .accessibilityValue(line.value)
                }
            }
        }
    }

    private func detailsTab(pageInfo: LocalWebPageInfo) -> some View {
        List {
            LabeledContent("URL", value: pageInfo.url.absoluteString)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Page URL")
                .accessibilityValue(pageInfo.url.absoluteString)
            LabeledContent("Status", value: statusText(for: pageInfo.statusCode))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("HTTP status code")
                .accessibilityValue(statusText(for: pageInfo.statusCode))
            if let title = pageInfo.title, !title.isEmpty {
                LabeledContent("Title", value: title)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Page title")
                    .accessibilityValue(title)
            }
        }
    }

    private var webPreviewSectionName: String {
        switch selectedTab {
        case 1: return "Headers"
        case 2: return "Details"
        default: return "Preview"
        }
    }

    private func statusText(for code: Int?) -> String {
        guard let code else { return "Unknown" }
        return "\(code)"
    }
}

#if canImport(WebKit) && os(iOS)
struct LocalWebView: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.isInspectable = false
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        if webView.url != url {
            webView.load(URLRequest(url: url))
        }
    }
}
#endif