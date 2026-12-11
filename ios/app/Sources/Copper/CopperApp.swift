import SwiftUI

@main
struct CopperApp: App {
    @State private var model = Model()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .task { await model.start() }
        }
    }
}

/// libjami starting, then the restore screen until there is an account, then the chats.
struct RootView: View {
    @Environment(Model.self) private var model

    var body: some View {
        Group {
            switch model.daemon {
            case .starting:
                ProgressView().tint(Theme.quiet)
            case .failed:
                Text("libjami did not start.").foregroundStyle(Theme.red)
            case .running:
                if model.account == nil { RestoreView() } else { MainView() }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
        .foregroundStyle(Theme.foreground)
        .tint(Theme.accent)
        .fontDesign(.monospaced)
        .preferredColorScheme(Theme.palette.dark ? .dark : .light)
        // A new theme: draw everything again with its colours.
        .id(model.themeName)
    }
}
