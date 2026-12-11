import SwiftUI

/// The chat list: one line per conversation, newest first, as the desktop's compact
/// panel and Android's home screen show it.
struct ChatsView: View {
    @Environment(Model.self) private var model
    @Binding var path: NavigationPath

    var body: some View {
        NavigationStack(path: $path) {
            List(model.ordered) { c in
                NavigationLink(value: c.id) { row(c) }
                    .listRowBackground(Theme.background)
                    .listRowSeparatorTint(Theme.hair)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .overlay {
                if model.conversations.isEmpty {
                    Text("No chats yet.").foregroundStyle(Theme.quiet)
                }
            }
            .navigationDestination(for: String.self) { ConversationView(id: $0) }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 0) {
                        Text(model.accountName).foregroundStyle(Theme.bright)
                        Text(state).font(.caption2).foregroundStyle(model.registration == "REGISTERED" ? Theme.quiet : Theme.accent)
                    }
                }
            }
            .copperBar("")
        }
    }

    /// The account's state in words.
    private var state: String {
        switch model.registration {
        case "REGISTERED": "online"
        case "INITIALIZING": "setting up…"
        case "TRYING": "connecting…"
        case "UNREGISTERED": "offline"
        case "": ""
        case let s: s.lowercased().replacingOccurrences(of: "_", with: " ")
        }
    }

    private func row(_ c: Conversation) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(c.title).foregroundStyle(Theme.bright).lineLimit(1)
            Text(preview(c)).foregroundStyle(Theme.quiet).lineLimit(1)
            Spacer(minLength: 4)
            if let t = c.last?.time { Text(shortTime(t)).font(.caption).foregroundStyle(Theme.quiet) }
        }
        .padding(.vertical, 4)
    }

    private func preview(_ c: Conversation) -> String {
        if c.loaded && !c.ready { return "arriving from your other devices…" }
        guard let m = c.last else { return "" }
        let who = m.author == model.me ? "you: " : (c.group ? "\(model.name(m.author)): " : "")
        let text = m.file?.audio == true ? "voice message" : m.kind == .file ? "file · \(m.text)" : m.text
        return who + text.replacingOccurrences(of: "\n", with: " ")
    }
}
