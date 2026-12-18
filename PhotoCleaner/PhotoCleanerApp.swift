import SwiftUI

@main
struct PhotoCleanerApp: App {
    @State private var store = PhotoCleanerStore()

    var body: some Scene {
        WindowGroup {
            RootView(store: store)
                .tint(CleanerTheme.brandAccent)
        }
    }
}
