import AVFoundation
import SwiftUI

/// A call, as libjami reports it: `IncomingCall`, then `StateChange` (INCOMING,
/// CONNECTING, RINGING, CURRENT, HOLD, HUNGUP, BUSY, FAILURE, OVER); its video comes as
/// sinks (`DecodingStarted` with an id that holds the call's).
struct Call: Identifiable, Equatable {
    let id: String
    /// The other side (bare Jami id), and the conversation it belongs to.
    let peer: String
    let conversation: String?
    let incoming: Bool
    var state: String
    /// When it was answered (CURRENT the first time).
    var since: Date?
    var muted = false
    var speaker = false
    /// The call carries video (either side's), and whether our camera sends.
    var video = false
    var cameraOn = false
    /// The other side's pictures (shim sinks).
    var sinks: [String] = []

    var over: Bool { ["HUNGUP", "BUSY", "FAILURE", "OVER", "INACTIVE"].contains(state) }
    var ringing: Bool { incoming && state == "INCOMING" }
}

extension Model {
    static let audioMedia = "MEDIA_TYPE_AUDIO"
    static let videoMedia = "MEDIA_TYPE_VIDEO"

    /// The call shown on screen: the one going on, else the newest.
    var activeCall: Call? {
        calls.values.first { !$0.over && $0.state == "CURRENT" } ?? calls.values.first { !$0.over }
            ?? calls.values.first
    }

    /// libjami's MediaMaps: the microphone, and the camera when the call has video.
    private static func media(video: Bool, camera: Bool, muted: Bool = false) -> [[String: String]] {
        var m = [["MEDIA_TYPE": audioMedia, "ENABLED": "true", "MUTED": muted ? "true" : "false",
                  "SOURCE": "", "LABEL": "audio_0"]]
        if video {
            m.append(["MEDIA_TYPE": videoMedia, "ENABLED": "true", "MUTED": camera ? "false" : "true",
                      "SOURCE": Camera.source, "LABEL": "video_0"])
        }
        return m
    }

    /// Calls the conversation's peer (a group: everyone in it, `swarm:<id>`).
    func call(_ conv: String, video: Bool = false) async {
        guard let account, let c = conversations[conv], let peer = c.peers.first,
              activeCall == nil || activeCall!.over else { return }
        guard await microphone() else { return }
        let camera = video ? await cameraAllowed() : false
        voice.stop()
        let to = c.peers.count == 1 ? peer : "swarm:\(conv)"
        guard let id = try? Jami.call("placeCallWithMedia", [account, to, Model.media(video: video, camera: camera)]) as? String,
              !id.isEmpty else {
            callNote = "the call could not start"
            return
        }
        calls[id] = Call(id: id, peer: peer, conversation: conv, incoming: false, state: "CONNECTING",
                         video: video, cameraOn: camera)
    }

    /// Answers; `camera`: with your camera on (a video call).
    func answer(_ id: String, camera: Bool = false) async {
        guard let account, var c = calls[id] else { return }
        guard await microphone() else { refuse(id); return }
        let on = camera && c.video ? await cameraAllowed() : false
        voice.stop()
        c.cameraOn = on
        calls[id] = c
        _ = try? Jami.call("acceptWithMedia", [account, id, Model.media(video: c.video, camera: on)])
    }

    func refuse(_ id: String) {
        guard let account else { return }
        _ = try? Jami.call("refuse", [account, id])
        calls[id] = nil
    }

    func hangUp(_ id: String) {
        guard let account else { return }
        _ = try? Jami.call("hangUp", [account, id])
    }

    func toggleMute(_ id: String) {
        guard let account, var c = calls[id] else { return }
        c.muted.toggle()
        _ = try? Jami.call("muteLocalMedia", [account, id, Model.audioMedia, c.muted])
        calls[id] = c
    }

    /// Your camera on or off; an audio call gets video (libjami asks the other side).
    func toggleCamera(_ id: String) async {
        guard let account, var c = calls[id] else { return }
        let on = !c.cameraOn
        if on, !(await cameraAllowed()) { return }
        if c.video {
            _ = try? Jami.call("muteLocalMedia", [account, id, Model.videoMedia, !on])
        } else {
            _ = try? Jami.call("requestMediaChange", [account, id, Model.media(video: true, camera: true, muted: c.muted)])
            c.video = true
        }
        c.cameraOn = on
        calls[id] = c
    }

    /// The loudspeaker, or back to the headset or earpiece.
    func toggleSpeaker(_ id: String) {
        guard var c = calls[id] else { return }
        c.speaker.toggle()
        // Off: back to the headset if one is on, else the earpiece.
        try? AVAudioSession.sharedInstance().overrideOutputAudioPort(c.speaker ? .speaker : .none)
        calls[id] = c
    }

    /// The speaker button shows where the sound goes (a headset coming or going, or
    /// libjami opening its audio again, moves it).
    func followRoute() {
        Task {
            for await _ in NotificationCenter.default.notifications(named: AVAudioSession.routeChangeNotification) {
                let speaker = AVAudioSession.sharedInstance().currentRoute.outputs
                    .contains { $0.portType == .builtInSpeaker }
                for (id, c) in calls where c.speaker != speaker { calls[id]?.speaker = speaker }
            }
        }
    }

    private func microphone() async -> Bool {
        if await AVAudioApplication.requestRecordPermission() { return true }
        callNote = "copper cannot use the microphone: Settings → copper → Microphone"
        return false
    }

    private func cameraAllowed() async -> Bool {
        if await AVCaptureDevice.requestAccess(for: .video) { return true }
        callNote = "copper cannot use the camera: Settings → copper → Camera"
        return false
    }

    func callSignal(_ s: Signal) {
        switch s.name {
        case "IncomingCall" where s.s(0) == account:
            let id = s.s(1), peer = bareURI(s.s(2))
            // One call at a time: a second one while talking is declined (busy).
            if let a = activeCall, !a.over, a.id != id { refuse(id); return }
            let video = s.list(3).contains { ($0["MEDIA_TYPE"] as? String) == Model.videoMedia }
            calls[id] = Call(id: id, peer: peer, conversation: conversation(with: peer),
                             incoming: true, state: "INCOMING", video: video)
            voice.stop()
        case "StateChange" where s.s(0) == account:
            let id = s.s(1), state = s.s(2)
            guard var c = calls[id] else { return }
            c.state = state
            if state == "CURRENT" && c.since == nil {
                c.since = Date()
                // Video on the earpiece is no use: the loudspeaker, unless a headset is on.
                let route = AVAudioSession.sharedInstance().currentRoute.outputs
                if c.video && route.contains(where: { $0.portType == .builtInReceiver }) {
                    try? AVAudioSession.sharedInstance().overrideOutputAudioPort(.speaker)
                    c.speaker = true
                }
            }
            calls[id] = c
            if c.over {
                for sink in c.sinks { _ = try? Jami.call("detachSink", [sink]) }
                if state == "BUSY" { callNote = "\(name(c.peer)) is busy" }
                if state == "FAILURE" && c.since == nil { callNote = "the call did not go through" }
                // The screen shows how it ended for a moment, then goes.
                Task {
                    try? await Task.sleep(for: .seconds(1.5))
                    if calls[id]?.over == true { calls[id] = nil }
                }
            }
        case "MediaChangeRequested" where s.s(0) == account:
            // The other side turns its camera on in an audio call: take its video, ours
            // stays off until the camera button.
            let id = s.s(1)
            guard let account, var c = calls[id] else { return }
            let video = s.list(2).contains { ($0["MEDIA_TYPE"] as? String) == Model.videoMedia }
            c.video = c.video || video
            calls[id] = c
            _ = try? Jami.call("answerMediaChangeRequest",
                               [account, id, Model.media(video: c.video, camera: c.cameraOn, muted: c.muted)])
        case "DecodingStarted":
            let sink = s.s(0)
            guard let (id, c) = calls.first(where: { sink.contains($0.key) }), !c.sinks.contains(sink) else { return }
            _ = try? Jami.call("attachSink", [sink, s.n(2), s.n(3)])
            calls[id]?.sinks.append(sink)
            calls[id]?.video = true
        case "DecodingStopped":
            let sink = s.s(0)
            for (id, c) in calls where c.sinks.contains(sink) {
                _ = try? Jami.call("detachSink", [sink])
                calls[id]?.sinks.removeAll { $0 == sink }
            }
        default:
            break
        }
    }
}

/// The call over everything: the other side's video (when it sends any) behind, your
/// camera in a corner, who and how long, the buttons; an incoming one offers decline,
/// answer and (a video call) answer with your camera.
struct CallView: View {
    @Environment(Model.self) private var model
    let call: Call
    private var camera: CameraState { CameraState.shared }

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            if let sink = call.sinks.last {
                SinkView(id: sink).ignoresSafeArea()
            }
            VStack(spacing: 24) {
                if call.sinks.isEmpty { Spacer() }
                VStack(spacing: 8) {
                    Text(model.name(call.peer)).font(.title).foregroundStyle(Theme.bright)
                        .multilineTextAlignment(.center).padding(.horizontal)
                    TimelineView(.periodic(from: .now, by: 1)) { t in
                        Text(status(at: t.date)).monospacedDigit().foregroundStyle(Theme.quiet)
                    }
                }
                .padding(8)
                .background(call.sinks.isEmpty ? Color.clear : Theme.background.opacity(0.6))
                Spacer()
                if call.ringing {
                    HStack(spacing: 40) {
                        round("phone.down.fill", "Decline", Color.red) { model.refuse(call.id) }
                        round("phone.fill", "Answer", Color.green) { Task { await model.answer(call.id) } }
                        if call.video {
                            round("video.fill", "With video", Color.green) {
                                Task { await model.answer(call.id, camera: true) }
                            }
                        }
                    }
                } else {
                    HStack(spacing: 18) {
                        round(call.muted ? "mic.slash.fill" : "mic.fill", call.muted ? "Unmute" : "Mute",
                              call.muted ? Theme.accent : Theme.panel) { model.toggleMute(call.id) }
                        round(call.cameraOn ? "video.fill" : "video.slash.fill", call.cameraOn ? "Camera off" : "Camera",
                              call.cameraOn ? Theme.accent : Theme.panel) { Task { await model.toggleCamera(call.id) } }
                        round("speaker.wave.2.fill", call.speaker ? "Earpiece" : "Speaker",
                              call.speaker ? Theme.accent : Theme.panel) { model.toggleSpeaker(call.id) }
                        round("phone.down.fill", "Hang up", Color.red) { model.hangUp(call.id) }
                            .disabled(call.over)
                    }
                }
                Spacer().frame(height: 32)
            }
        }
        .overlay(alignment: .topTrailing) {
            if call.cameraOn && camera.running {
                // The preview layer mirrors the front camera by itself.
                CameraPreview()
                    .frame(width: 108, height: 192)
                    .clipShape(Rectangle())
                    .overlay(alignment: .bottomTrailing) {
                        Button { Camera.shared.flip() } label: {
                            Image(systemName: "arrow.triangle.2.circlepath.camera")
                                .foregroundStyle(Theme.bright).padding(6)
                                .background(Theme.background.opacity(0.6))
                        }
                        .accessibilityLabel("Switch camera")
                    }
                    .padding(12)
            }
        }
    }

    private func status(at now: Date) -> String {
        switch call.state {
        case "INCOMING": return "calling you…"
        case "CONNECTING": return "connecting…"
        case "RINGING": return "ringing…"
        case "HOLD": return "on hold"
        case "CURRENT":
            let s = Int(now.timeIntervalSince(call.since ?? now))
            return String(format: "%d:%02d", s / 60, s % 60)
        case "BUSY": return "busy"
        case "FAILURE": return "failed"
        default: return "call ended"
        }
    }

    private func round(_ icon: String, _ label: String, _ fill: Color, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 24))
                    .foregroundStyle(fill == Theme.panel ? Theme.bright : Theme.background)
                    .frame(width: 64, height: 64)
                    .background(Circle().fill(fill))
                Text(label).font(.caption).foregroundStyle(Theme.quiet)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
