import SwiftUI

@main
struct CarGuardProApp: App {
    @StateObject private var viewModel = CarGuardViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(viewModel)
                .environment(\.layoutDirection, .rightToLeft)
                .preferredColorScheme(.light)
        }
    }
}
