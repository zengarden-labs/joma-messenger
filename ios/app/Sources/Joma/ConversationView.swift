import SwiftUI

/// A conversation with text messages: yours on the right in the desktop's `sent`, theirs
/// on the left in the panel's fill, events as quiet lines; square, like the desktop.
struct ConversationView: View {
    @Environment(Model.self) private var model
    let id: String
    @State private var draft = ""

    private var conversation: Conversation? { model.conversations[id] }

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { scroll in
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(conversation?.messages ?? []) { m in
                            line(m).id(m.id)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                }
                .defaultScrollAnchor(.bottom)
                .onChange(of: conversation?.messages.last?.id) { _, last in
                    if let last { withAnimation { scroll.scrollTo(last, anchor: .bottom) } }
                }
            }
            Rectangle().fill(Theme.hair).frame(height: 1)
            if !(conversation?.ready ?? false) && (conversation?.loaded ?? false) {
                Text("This chat is still arriving from your other devices. Keep one of them on; you can write once it is here.")
                    .font(.footnote).foregroundStyle(Theme.quiet)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(Theme.panel)
            } else {
            HStack(spacing: 8) {
                TextField("Message", text: $draft, axis: .vertical)
                    .lineLimit(1...5)
                    .foregroundStyle(Theme.bright)
                    .onSubmit(send)
                Button(action: send) {
                    Image(systemName: "arrow.up").foregroundStyle(draft.isEmpty ? Theme.quiet : Theme.accent)
                }
                .disabled(draft.isEmpty)
            }
            .padding(12)
            .background(Theme.panel)
            }
        }
        .background(Theme.background)
        .navigationTitle(conversation?.title ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.panel, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .onAppear { model.load(id, count: 50) }
    }

    @ViewBuilder private func line(_ m: Message) -> some View {
        let mine = m.author == model.me
        switch m.kind {
        case .event, .notice:
            Text(m.author.isEmpty || m.kind == .notice ? m.text : "\(model.name(m.author)) \(m.text)")
                .font(.caption).foregroundStyle(m.kind == .notice ? Theme.accent : Theme.quiet)
                .frame(maxWidth: .infinity)
        case .text:
            HStack {
                if mine { Spacer(minLength: 48) }
                VStack(alignment: .leading, spacing: 4) {
                    if !mine && (conversation?.group ?? false) {
                        Text(model.name(m.author)).font(.caption).foregroundStyle(Theme.accent)
                    }
                    Text(m.text).foregroundStyle(Theme.bright).textSelection(.enabled)
                    Text(shortTime(m.time)).font(.caption2).foregroundStyle(Theme.quiet)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .padding(10)
                .background(mine ? Theme.mine : Theme.panel)
                .fixedSize(horizontal: false, vertical: true)
                if !mine { Spacer(minLength: 48) }
            }
        }
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        model.send(text, to: id)
        draft = ""
    }
}
