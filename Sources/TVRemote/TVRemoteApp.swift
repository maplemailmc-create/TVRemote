import SwiftUI

@main
struct TVRemoteApp: App {
    @State private var viewModel = TVRemoteViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView(viewModel: viewModel)
                .preferredColorScheme(.dark)
        }
    }
}
