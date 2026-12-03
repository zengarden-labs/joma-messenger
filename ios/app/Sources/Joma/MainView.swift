import SwiftUI

/// The phone layout Android and the desktop's compact panel share: one page at a time,
/// a bar along the bottom (chats, contacts, settings).
struct MainView: View {
    enum Page: CaseIterable { case chats, contacts, settings }

    @State private var page: Page = .chats
    /// The conversation open on the chats page (a contact's chat opens there).
    @State private var path = NavigationPath()

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch page {
                case .chats: ChatsView(path: $path)
                case .contacts: ContactsView { id in path = NavigationPath([id]); page = .chats }
                case .settings: SettingsView()
                }
            }
            .frame(maxHeight: .infinity)
            Rectangle().fill(Theme.hair).frame(height: 1)
            HStack(spacing: 0) {
                ForEach(Page.allCases, id: \.self) { p in
                    Button {
                        if p == page && p == .chats { path = NavigationPath() }
                        page = p
                    } label: {
                        Image(systemName: icon(p))
                            .font(.system(size: 20))
                            .foregroundStyle(p == page ? Theme.accent : Theme.quiet)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(label(p))
                }
            }
            .background(Theme.bar)
        }
    }

    private func icon(_ p: Page) -> String {
        switch p {
        case .chats: "bubble.left.and.bubble.right"
        case .contacts: "person.2"
        case .settings: "gearshape"
        }
    }

    private func label(_ p: Page) -> String {
        switch p {
        case .chats: "Chats"
        case .contacts: "Contacts"
        case .settings: "Settings"
        }
    }
}

/// A page's top bar in the panel's fill, as the chats and conversation have it.
extension View {
    func jomaBar(_ title: String) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Theme.panel, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
    }
}
