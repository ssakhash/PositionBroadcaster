import SwiftUI

@main
struct PositionBroadcasterApp: App {
  @State private var viewModel = AppViewModel()

  var body: some Scene {
    WindowGroup {
      ContentView(viewModel: viewModel)
        .task {
          await viewModel.handleAppear()
        }
    }
  }
}
