import SwiftUI

struct AboutSheet: View {
    @Environment(\.dismiss) private var dismiss

    private var versionText: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    Image("BrandMark", bundle: .module)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 96, height: 96)
                        .accessibilityLabel("IP Scanner")

                    VStack(spacing: 8) {
                        Text("IP Scanner")
                            .font(.title2.weight(.bold))
                        Text(versionText)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    ScannerCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Local-first privacy")
                                .font(.headline)
                            Text("Scans stay on your device. The app probes only the local network you choose and does not upload results or use third-party lookup services.")
                                .font(.body)
                                .foregroundStyle(.secondary)
                            Text("Scan only networks you own or have permission to assess.")
                                .font(.body.weight(.medium))
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("About")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}