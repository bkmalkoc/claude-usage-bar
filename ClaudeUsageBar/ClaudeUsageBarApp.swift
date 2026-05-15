import SwiftUI

@main
struct ClaudeUsageBarApp: App {
    @StateObject private var store = UsageStore()

    var body: some Scene {
        MenuBarExtra(store.menuBarTitle) {
            MenuContent(store: store)
                .onAppear { store.start() }
        }
        .menuBarExtraStyle(.window)
    }
}
