import PhotosUI
import QuickLook
import SwiftUI

/// A conversation with text messages: yours on the right in the desktop's `sent`, theirs
/// on the left in the panel's fill, events as quiet lines; square, like the desktop.
struct ConversationView: View {
    @Environment(Model.self) private var model
    let id: String
    @State private var draft = ""
    /// The file Quick Look shows.
    @State private var showing: URL?
    @State private var photos: [PhotosPickerItem] = []
    @State private var pickingPhotos = false
    @State private var pickingFiles = false
    @State private var recorder = Recorder()

    private var conversation: Conversation? { model.conversations[id] }

    /// The desktop's transcript of a voice or video message: a reply that starts with
    /// "📝 " (crates/copper: media::MARK). Shown under the message, not as one of its own.
    private static let mark = "📝 "

    private func isTranscript(_ m: Message) -> Bool {
        guard m.kind == .text, m.text.hasPrefix(Self.mark), let r = m.replyTo else { return false }
        return conversation?.messages.contains { $0.id == r && $0.file != nil } ?? false
    }

    private var shown: [Message] { (conversation?.messages ?? []).filter { !isTranscript($0) } }

    private func transcript(of m: Message) -> String? {
        conversation?.messages.last { $0.replyTo == m.id && isTranscript($0) }
            .map { String($0.text.dropFirst(Self.mark.count)) }
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { scroll in
                ScrollView {
                    LazyVStack(spacing: 6) {
                        ForEach(shown) { m in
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
            } else if recorder.recording {
                recordingBar
            } else {
            HStack(spacing: 8) {
                Menu {
                    Button { pickingPhotos = true } label: { Label("Photos", systemImage: "photo") }
                    Button { pickingFiles = true } label: { Label("Files", systemImage: "folder") }
                } label: {
                    Image(systemName: "plus").foregroundStyle(Theme.quiet)
                }
                .accessibilityLabel("Attach")
                TextField(recorder.refused ? "The microphone is off: Settings → copper" : "Message",
                          text: $draft, axis: .vertical)
                    .lineLimit(1...5)
                    .foregroundStyle(Theme.bright)
                    .onSubmit(send)
                if draft.isEmpty {
                    // An empty box offers a voice message, as in Jami's apps.
                    Button {
                        model.voice.stop()
                        Task { await recorder.start() }
                    } label: {
                        Image(systemName: "mic").foregroundStyle(Theme.accent)
                    }
                    .accessibilityLabel("Record a voice message")
                } else {
                    Button(action: send) {
                        Image(systemName: "arrow.up").foregroundStyle(Theme.accent)
                    }
                }
            }
            .padding(12)
            .background(Theme.panel)
            }
        }
        .background(Theme.background)
        .copperBar(conversation?.title ?? "")
        .toolbar {
            if conversation?.ready ?? false {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { Task { await model.call(id, video: true) } } label: {
                        Image(systemName: "video").foregroundStyle(Theme.accent)
                    }
                    .accessibilityLabel("Video call")
                    Button { Task { await model.call(id) } } label: {
                        Image(systemName: "phone").foregroundStyle(Theme.accent)
                    }
                    .accessibilityLabel("Call")
                }
            }
        }
        .onAppear { model.load(id, count: 50) }
        // Leaving the conversation drops a recording not sent.
        .onDisappear { recorder.cancel() }
        .quickLookPreview($showing)
        .photosPicker(isPresented: $pickingPhotos, selection: $photos, maxSelectionCount: 10, matching: .any(of: [.images, .videos]))
        .onChange(of: photos) { _, items in
            guard !items.isEmpty else { return }
            photos = []
            Task { await sendPhotos(items) }
        }
        .fileImporter(isPresented: $pickingFiles, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            for url in (try? result.get()) ?? [] {
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url) {
                    model.sendCopy(of: data, name: url.lastPathComponent, to: id)
                }
            }
        }
    }

    @ViewBuilder private func line(_ m: Message) -> some View {
        let mine = m.author == model.me
        switch m.kind {
        case .event, .notice:
            Text(m.author.isEmpty || m.kind == .notice ? m.text : "\(model.name(m.author)) \(m.text)")
                .font(.caption).foregroundStyle(m.kind == .notice ? Theme.accent : Theme.quiet)
                .frame(maxWidth: .infinity)
        case .file:
            if let f = m.file, f.audio {
                HStack {
                    if mine { Spacer(minLength: 48) }
                    VoiceBubble(conversation: id, message: m, file: f, mine: mine,
                                group: conversation?.group ?? false, transcript: transcript(of: m))
                    if !mine { Spacer(minLength: 48) }
                }
            } else if let f = m.file {
                HStack {
                    if mine { Spacer(minLength: 48) }
                    FileBubble(conversation: id, message: m, file: f, mine: mine,
                               group: conversation?.group ?? false, open: { showing = $0 })
                    if !mine { Spacer(minLength: 48) }
                }
            }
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

    /// While recording: drop it, the time and the level, send it.
    private var recordingBar: some View {
        HStack(spacing: 12) {
            Button { recorder.cancel() } label: {
                Image(systemName: "trash").foregroundStyle(Theme.quiet)
            }
            .accessibilityLabel("Drop the recording")
            TimelineView(.animation(minimumInterval: 0.1)) { _ in
                let level = recorder.level()
                HStack(spacing: 8) {
                    Circle().fill(Color.red).frame(width: 8, height: 8)
                    Text(clock(recorder.elapsed)).monospacedDigit().foregroundStyle(Theme.bright)
                    GeometryReader { g in
                        Capsule().fill(Theme.accent)
                            .frame(width: max(4, g.size.width * level), height: 4)
                            .frame(maxHeight: .infinity)
                    }
                    .frame(height: 20)
                }
            }
            Button {
                if let url = recorder.finish(), let data = try? Data(contentsOf: url) {
                    model.sendCopy(of: data, name: url.lastPathComponent, to: id)
                    try? FileManager.default.removeItem(at: url)
                }
            } label: {
                Image(systemName: "arrow.up").foregroundStyle(Theme.accent)
            }
            .accessibilityLabel("Send the voice message")
        }
        .padding(12)
        .background(Theme.panel)
    }

    private func clock(_ t: TimeInterval) -> String {
        let s = Int(t)
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    /// Photos as files, named by their date and kind, as the Photos app gives them.
    private func sendPhotos(_ items: [PhotosPickerItem]) async {
        for item in items {
            guard let data = try? await item.loadTransferable(type: Data.self) else { continue }
            let ext = item.supportedContentTypes.first?.preferredFilenameExtension ?? "jpg"
            let f = DateFormatter()
            f.dateFormat = "yyyy-MM-dd HH.mm.ss"
            model.sendCopy(of: data, name: "\(f.string(from: Date())).\(ext)", to: id)
        }
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        model.send(text, to: id)
        draft = ""
    }
}

/// A file in a conversation: a picture shows itself (it comes by itself up to 50 MB),
/// another file its name and size; a tap opens it in Quick Look, or fetches it first.
struct FileBubble: View {
    @Environment(Model.self) private var model
    let conversation: String
    let message: Message
    let file: FileRef
    let mine: Bool
    let group: Bool
    let open: (URL) -> Void

    var body: some View {
        let saved = model.savedFile(conversation, file)
        VStack(alignment: .leading, spacing: 4) {
            if !mine && group {
                Text(model.name(message.author)).font(.caption).foregroundStyle(Theme.accent)
            }
            if file.picture, let saved, let image = Thumbnail.image(saved) {
                Image(uiImage: image).resizable().scaledToFit()
                    .frame(maxWidth: 260, maxHeight: 320)
            } else {
                HStack(spacing: 8) {
                    Image(systemName: icon(saved)).foregroundStyle(Theme.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(file.name).foregroundStyle(Theme.bright).lineLimit(2)
                        Text(state(saved)).font(.caption2).foregroundStyle(Theme.quiet)
                    }
                }
            }
            Text(shortTime(message.time)).font(.caption2).foregroundStyle(Theme.quiet)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(10)
        .background(mine ? Theme.mine : Theme.panel)
        .fixedSize(horizontal: false, vertical: true)
        .contentShape(Rectangle())
        .onTapGesture {
            if let saved { open(saved) } else { model.download(conversation, message) }
        }
        .onAppear {
            if saved == nil && file.picture && file.size > 0 && file.size <= Model.autoDownload
                && !model.failedFiles.contains(file.id) {
                model.download(conversation, message)
            }
        }
    }

    private func icon(_ saved: URL?) -> String {
        if saved != nil { return file.picture ? "photo" : "doc" }
        return model.failedFiles.contains(file.id) ? "exclamationmark.triangle" : "arrow.down.circle"
    }

    private func state(_ saved: URL?) -> String {
        let size = ByteCountFormatter.string(fromByteCount: file.size, countStyle: .file)
        if saved != nil { return size }
        if model.downloading.contains(file.id) { return "\(size) · coming…" }
        if model.failedFiles.contains(file.id) { return "\(size) · not received, tap to try again" }
        return "\(size) · tap to download"
    }
}

/// Pictures drawn small, kept while copper runs.
@MainActor enum Thumbnail {
    private static var cache: [URL: UIImage] = [:]

    static func image(_ url: URL) -> UIImage? {
        if let i = cache[url] { return i }
        guard let full = UIImage(contentsOfFile: url.path) else { return nil }
        let scale = min(1, 640 / max(full.size.width, full.size.height))
        let small = full.preparingThumbnail(of: CGSize(width: full.size.width * scale, height: full.size.height * scale)) ?? full
        cache[url] = small
        return small
    }
}
