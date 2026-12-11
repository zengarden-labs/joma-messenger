import SwiftUI

/// Your contacts, online first then by name; a tap opens your chat with them.
struct ContactsView: View {
    @Environment(Model.self) private var model
    let open: (String) -> Void

    private var sorted: [Model.Contact] {
        model.contacts.sorted {
            let a = model.online.contains($0.uri), b = model.online.contains($1.uri)
            return a != b ? a : model.name($0.uri).localizedCaseInsensitiveCompare(model.name($1.uri)) == .orderedAscending
        }
    }

    var body: some View {
        NavigationStack {
            List(sorted) { c in
                Button { if let id = model.conversation(with: c.uri) { open(id) } } label: { row(c) }
                    .listRowBackground(Theme.background)
                    .listRowSeparatorTint(Theme.hair)
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .overlay {
                if model.contacts.isEmpty { Text("No contacts yet.").foregroundStyle(Theme.quiet) }
            }
            .copperBar("Contacts")
        }
    }

    private func row(_ c: Model.Contact) -> some View {
        HStack(spacing: 8) {
            Text(model.name(c.uri)).foregroundStyle(Theme.bright).lineLimit(1)
            Spacer(minLength: 4)
            Text(state(c)).font(.caption).foregroundStyle(model.online.contains(c.uri) ? Theme.accent : Theme.quiet)
        }
        .padding(.vertical, 4)
    }

    private func state(_ c: Model.Contact) -> String {
        if !c.confirmed { return "request sent" }
        return model.online.contains(c.uri) ? "online" : "offline"
    }
}
