import SwiftUI

@main
struct BudsBarApp: App {
    @State private var model = BudsModel()

    var body: some Scene {
        MenuBarExtra {
            MenuView().environment(model)
        } label: {
            Image(systemName: model.menuBarSymbol)
        }
        .menuBarExtraStyle(.window)

        Window("BudsBar Debug", id: "debug") {
            DebugView().environment(model)
        }
    }
}
