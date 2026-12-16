import SwiftUI

@main
struct CloudRulesApp: App {
    @StateObject private var store = RuleStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .preferredColorScheme(.dark)
        }
    }
}
