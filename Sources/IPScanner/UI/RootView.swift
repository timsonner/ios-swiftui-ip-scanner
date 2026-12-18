import SwiftUI

struct RootView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        TabView {
            ScannerTabView()
                .tabItem { Label("Scanner", systemImage: "dot.radiowaves.left.and.right") }
            NetworkHistoryTabView()
                .tabItem { Label("Network", systemImage: "network") }
        }
        .sheet(isPresented: $model.showAbout) {
            AboutSheet()
        }
    }
}