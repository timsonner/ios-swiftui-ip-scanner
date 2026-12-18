import SwiftUI

enum ScannerTheme {
    static let cardCorner: CGFloat = 16
    static let cardPadding: CGFloat = 16

    static func cardBackground() -> some View {
        RoundedRectangle(cornerRadius: cardCorner, style: .continuous)
            .fill(.background.secondary)
    }
}

struct ScannerCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(ScannerTheme.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ScannerTheme.cardBackground())
    }
}

struct LatencyBadge: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(.thinMaterial))
            .accessibilityLabel("Latency")
            .accessibilityValue(text)
    }
}

struct OpenPortsBadge: View {
    let summary: String

    var body: some View {
        Text(summary)
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(2)
            .multilineTextAlignment(.trailing)
            .accessibilityLabel("Open ports")
            .accessibilityValue(summary)
    }
}