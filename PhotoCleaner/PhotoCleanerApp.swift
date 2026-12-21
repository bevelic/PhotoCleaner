import SwiftUI

@main
struct PhotoCleanerApp: App {
    @State private var store = PhotoCleanerStore()

    var body: some Scene {
        WindowGroup {
            RootView(store: store)
                .environment(\.cleanerAppearance, store.appearance)
                .preferredColorScheme(store.appearance.theme.colorScheme)
                .tint(store.appearance.resolvedAccent)
                .id(store.languageRefreshID)
        }
    }
}
