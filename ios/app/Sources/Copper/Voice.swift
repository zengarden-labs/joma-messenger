import AVFoundation
import JamiBridge
import SwiftUI

/// Voice messages: one plays at a time. iOS plays .m4a (Jami for Android), .mp3, .wav,
/// .aac and .flac itself; the desktop's .ogg (Opus) goes through libjami's FFmpeg into a
/// .wav in Caches/copper-voice first, once. Each sound gets its length and level bars.
@MainActor @Observable final class Voice: NSObject, AVAudioPlayerDelegate {
    struct Sound { let url: URL; let duration: TimeInterval; let bars: [Float] }

    /// Ready to play, by file id.
    private(set) var sounds: [String: Sound] = [:]
    private(set) var preparing: Set<String> = []
    private(set) var failed: Set<String> = []
    /// The file playing or paused.
    private(set) var current: String?
    private(set) var playing = false
    @ObservationIgnored private var player: AVAudioPlayer?

    nonisolated static let types: Set<String> = ["ogg", "opus", "oga", "m4a", "mp3", "wav", "flac", "aac"]
    nonisolated private static let native: Set<String> = ["m4a", "mp3", "wav", "aac", "flac"]
    nonisolated static let barCount = 32

    /// Where the player is in `id`, 0…1.
    func progress(_ id: String) -> Double {
        guard id == current, let p = player, p.duration > 0 else { return 0 }
        return p.currentTime / p.duration
    }

    func elapsed(_ id: String) -> TimeInterval { id == current ? player?.currentTime ?? 0 : 0 }

    /// Decodes and measures the sound of a saved file, once.
    func prepare(_ id: String, _ url: URL) {
        guard sounds[id] == nil, !preparing.contains(id), !failed.contains(id) else { return }
        preparing.insert(id)
        Task {
            let sound = await Task.detached { Voice.load(id, url) }.value
            preparing.remove(id)
            if let sound { sounds[id] = sound } else { failed.insert(id) }
        }
    }

    /// Stops whatever plays (before recording).
    func stop() {
        player?.stop()
        player = nil
        current = nil
        playing = false
    }

    func toggle(_ id: String) {
        if id == current, let p = player {
            if p.isPlaying { p.pause(); playing = false } else { start(p) }
            return
        }
        guard let s = sounds[id], let p = try? AVAudioPlayer(contentsOf: s.url) else { return }
        player?.stop()
        p.delegate = self
        player = p
        current = id
        start(p)
    }

    /// Jumps to `at` (0…1) in `id` and plays from there.
    func seek(_ id: String, to at: Double) {
        if id != current { toggle(id) }
        guard id == current, let p = player else { return }
        p.currentTime = max(0, min(1, at)) * p.duration
        if !p.isPlaying { start(p) }
    }

    private func start(_ p: AVAudioPlayer) {
        // Playback: heard with the ring/silent switch on silent, like any messenger's.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try? AVAudioSession.sharedInstance().setActive(true)
        playing = p.play()
    }

    nonisolated func audioPlayerDidFinishPlaying(_ p: AVAudioPlayer, successfully: Bool) {
        Task { @MainActor in
            self.playing = false
            self.current = nil
            self.player = nil
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    nonisolated private static func load(_ id: String, _ url: URL) -> Sound? {
        var playable = url
        if !native.contains(url.pathExtension.lowercased()) {
            let dir = URL.cachesDirectory.appending(path: "copper-voice")
            let wav = dir.appending(path: "\(id).wav")
            if !FileManager.default.fileExists(atPath: wav.path) {
                try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                let tmp = dir.appending(path: "\(id).part.wav")
                guard copper_audio_to_wav(url.path, tmp.path) == 0,
                      (try? FileManager.default.moveItem(at: tmp, to: wav)) != nil else {
                    try? FileManager.default.removeItem(at: tmp)
                    return nil
                }
            }
            playable = wav
        }
        guard let file = try? AVAudioFile(forReading: playable) else { return nil }
        let rate = file.processingFormat.sampleRate
        let frames = AVAudioFrameCount(file.length)
        guard rate > 0, frames > 0 else { return nil }
        return Sound(url: playable, duration: Double(frames) / rate, bars: bars(file, frames))
    }

    /// The loudest sample of each slice, scaled so the loudest slice fills the bar.
    nonisolated private static func bars(_ file: AVAudioFile, _ frames: AVAudioFrameCount) -> [Float] {
        let flat = [Float](repeating: 0.3, count: barCount)
        // Past half an hour the bars are not worth reading it all.
        guard Double(frames) / file.processingFormat.sampleRate < 1800,
              let buf = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: frames),
              (try? file.read(into: buf)) != nil, let ch = buf.floatChannelData else { return flat }
        let n = Int(buf.frameLength), per = max(1, n / barCount)
        var peaks = (0..<barCount).map { i -> Float in
            let from = i * per, to = min(n, from + per)
            guard from < to else { return 0 }
            var m: Float = 0
            for j in from..<to { m = max(m, abs(ch[0][j])) }
            return m
        }
        let top = peaks.max() ?? 0
        guard top > 0 else { return flat }
        peaks = peaks.map { max(0.08, $0 / top) }
        return peaks
    }
}

/// A voice message: a round play button, the bars (tap or drag along them to move), the time.
struct VoiceBubble: View {
    @Environment(Model.self) private var model
    let conversation: String
    let message: Message
    let file: FileRef
    let mine: Bool
    let group: Bool
    let transcript: String?
    @State private var more = false
    /// Where a finger on the bars is (0…1): shown while dragging, played from on release.
    @State private var scrub: Double?

    var body: some View {
        let saved = model.savedFile(conversation, file)
        let voice = model.voice
        let sound = voice.sounds[file.id]
        VStack(alignment: .leading, spacing: 6) {
            if !mine && group {
                Text(model.name(message.author)).font(.caption).foregroundStyle(Theme.accent)
            }
            HStack(spacing: 10) {
                Button {
                    if sound != nil { voice.toggle(file.id) } else { model.download(conversation, message) }
                } label: {
                    Image(systemName: button(saved, sound))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.background)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Theme.accent))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(voice.current == file.id && voice.playing ? "Pause" : "Play")
                bars(sound)
            }
            HStack {
                // Redrawn while this one plays.
                TimelineView(.animation(minimumInterval: 0.25, paused: !live)) { _ in
                    Text(status(saved, sound)).font(.caption2).foregroundStyle(Theme.quiet)
                }
                Spacer()
                Text(shortTime(message.time)).font(.caption2).foregroundStyle(Theme.quiet)
            }
            if let transcript, !transcript.isEmpty {
                Text(transcript).font(.footnote).foregroundStyle(Theme.bright)
                    .lineLimit(more ? nil : 4).textSelection(.enabled)
                if transcript.count > 200 {
                    Button(more ? "less" : "more") { more.toggle() }
                        .font(.caption).foregroundStyle(Theme.accent).buttonStyle(.plain)
                }
            }
        }
        .padding(10)
        .frame(width: 260, alignment: .leading)
        .background(mine ? Theme.mine : Theme.panel)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear { load(saved) }
        .onChange(of: saved) { _, s in load(s) }
    }

    private func load(_ saved: URL?) {
        if let saved {
            model.voice.prepare(file.id, saved)
        } else if file.size > 0 && file.size <= Model.autoDownload && !model.failedFiles.contains(file.id) {
            model.download(conversation, message)
        }
    }

    private var live: Bool { model.voice.current == file.id && model.voice.playing }

    private func bars(_ sound: Voice.Sound?) -> some View {
        let levels = sound?.bars ?? Array(repeating: 0.3, count: Voice.barCount)
        return GeometryReader { g in
            TimelineView(.animation(minimumInterval: 0.1, paused: !live)) { _ in
            let at = scrub ?? model.voice.progress(file.id)
            HStack(alignment: .center, spacing: 2) {
                ForEach(levels.indices, id: \.self) { i in
                    let done = Double(i) / Double(levels.count) < at
                    Capsule().fill(done ? Theme.accent : Theme.quiet.opacity(0.5))
                        .frame(height: max(3, CGFloat(levels[i]) * g.size.height))
                }
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { d in
                    if sound != nil { scrub = max(0, min(1, d.location.x / g.size.width)) }
                }
                .onEnded { _ in
                    if let at = scrub { model.voice.seek(file.id, to: at) }
                    scrub = nil
                })
            }
        }
        .frame(height: 28)
    }

    private func button(_ saved: URL?, _ sound: Voice.Sound?) -> String {
        if sound != nil { return model.voice.current == file.id && model.voice.playing ? "pause.fill" : "play.fill" }
        if saved == nil && !model.downloading.contains(file.id) { return "arrow.down" }
        return model.failedFiles.contains(file.id) || model.voice.failed.contains(file.id) ? "exclamationmark" : "ellipsis"
    }

    private func status(_ saved: URL?, _ sound: Voice.Sound?) -> String {
        if let sound {
            let shown = scrub.map { $0 * sound.duration }
                ?? (model.voice.current == file.id ? model.voice.elapsed(file.id) : sound.duration)
            return clock(shown)
        }
        if model.voice.failed.contains(file.id) { return "cannot play this sound" }
        if model.failedFiles.contains(file.id) { return "not received, tap to try again" }
        if saved == nil {
            let size = ByteCountFormatter.string(fromByteCount: file.size, countStyle: .file)
            return model.downloading.contains(file.id) ? "\(size) · coming…" : "\(size) · tap to download"
        }
        return "…"
    }

    private func clock(_ t: TimeInterval) -> String {
        let s = Int(t.rounded())
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

/// Recording a voice message: AAC in .m4a, mono, as Jami for Android records them (the
/// desktop plays and transcribes those), named the same way (`audio_YYYYMMDD_HHMMSS.m4a`).
@MainActor @Observable final class Recorder {
    private(set) var recording = false
    /// The microphone was refused (Settings → copper → Microphone gives it back).
    private(set) var refused = false
    @ObservationIgnored private var recorder: AVAudioRecorder?

    /// Seconds recorded so far.
    var elapsed: TimeInterval { recorder?.currentTime ?? 0 }

    /// The sound's level now, 0…1.
    func level() -> Double {
        guard let r = recorder else { return 0 }
        r.updateMeters()
        // -50 dB and below is silence.
        return max(0, min(1, (Double(r.averagePower(forChannel: 0)) + 50) / 50))
    }

    func start() async {
        guard !recording else { return }
        guard await AVAudioApplication.requestRecordPermission() else { refused = true; return }
        refused = false
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
            try session.setActive(true)
        } catch { return }
        let f = DateFormatter()
        f.dateFormat = "yyyyMMdd_HHmmss"
        let url = URL.temporaryDirectory.appending(path: "audio_\(f.string(from: Date())).m4a")
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100,
            AVNumberOfChannelsKey: 1, AVEncoderBitRateKey: 64_000,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
        ]
        guard let r = try? AVAudioRecorder(url: url, settings: settings) else { return }
        r.isMeteringEnabled = true
        guard r.record() else { return }
        recorder = r
        recording = true
    }

    /// Stops; the recording's file, unless it is shorter than half a second.
    func finish() -> URL? {
        guard let r = recorder else { return nil }
        let long = r.currentTime >= 0.5
        r.stop()
        end()
        if long { return r.url }
        try? FileManager.default.removeItem(at: r.url)
        return nil
    }

    func cancel() {
        guard let r = recorder else { return }
        r.stop()
        r.deleteRecording()
        end()
    }

    private func end() {
        recorder = nil
        recording = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}
