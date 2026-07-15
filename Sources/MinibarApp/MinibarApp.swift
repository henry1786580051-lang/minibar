import SwiftUI

@main
struct MinibarApp: App {
    @StateObject private var model = QuotaViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 520, minHeight: 540)
                .task { await model.start() }
        }
        .windowResizability(.contentSize)

        Settings {
            SettingsView()
                .environmentObject(model)
                .frame(width: 480)
                .padding(24)
        }
    }
}
