import AVFoundation
import SwiftUI

/// A call (audio for now), as libjami reports it: `IncomingCall`, then `StateChange`
/// (INCOMING, CONNECTING, RINGING, CURRENT, HOLD, HUNGUP, BUSY, FAILURE, OVER).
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

    var over: Bool { ["HUNGUP", "BUSY", "FAILURE", "OVER", "INACTIVE"].contains(state) }
    var ringing: Bool { incoming && state == "INCOMING" }
}

extension Model {
    static let audioMedia = "MEDIA_TYPE_AUDIO"

    /// The call shown on screen: the one going on, else the newest.
    var activeCall: Call? {
        calls.values.first { !$0.over && $0.state == "CURRENT" } ?? calls.values.first { !$0.over }
            ?? calls.values.first
    }

    /// The media of an audio call: libjami's MediaMap.
    private static func audio(muted: Bool = false) -> [[String: String]] {
        [["MEDIA_TYPE": audioMedia, "ENABLED": "true", "MUTED": muted ? "true" : "false",
          "SOURCE": "", "LABEL": "audio_0"]]
    }

    /// Calls the conversation's peer (a group: everyone in it, `swarm:<id>`).
    func call(_ conv: String) async {
        guard let account, let c = conversations[conv], let peer = c.peers.first,
              activeCall == nil || activeCall!.over else { return }
        guard await microphone() else { return }
        voice.stop()
        let to = c.peers.count == 1 ? peer : "swarm:\(conv)"
        guard let id = try? Jami.call("placeCallWithMedia", [account, to, Model.audio()]) as? String,
              !id.isEmpty else {
            callNote = "the call could not start"
            return
        }
        calls[id] = Call(id: id, peer: peer, conversation: conv, incoming: false, state: "CONNECTING")
    }

    func answer(_ id: String) async {
        guard let account, calls[id] != nil else { return }
        guard await microphone() else { refuse(id); return }
        voice.stop()
        _ = try? Jami.call("acceptWithMedia", [account, id, Model.audio()])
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
        callNote = "joma cannot use the microphone: Settings → joma → Microphone"
        return false
    }

    func callSignal(_ s: Signal) {
        switch s.name {
        case "IncomingCall" where s.s(0) == account:
            let id = s.s(1), peer = bareURI(s.s(2))
            // One call at a time: a second one while talking is declined (busy).
            if let a = activeCall, !a.over, a.id != id { refuse(id); return }
            calls[id] = Call(id: id, peer: peer, conversation: conversation(with: peer),
                             incoming: true, state: "INCOMING")
            voice.stop()
        case "StateChange" where s.s(0) == account:
            let id = s.s(1), state = s.s(2)
            guard var c = calls[id] else { return }
            c.state = state
            if state == "CURRENT" && c.since == nil { c.since = Date() }
            calls[id] = c
            if c.over {
                if state == "BUSY" { callNote = "\(name(c.peer)) is busy" }
                if state == "FAILURE" && c.since == nil { callNote = "the call did not go through" }
                // The screen shows how it ended for a moment, then goes.
                Task {
                    try? await Task.sleep(for: .seconds(1.5))
                    if calls[id]?.over == true { calls[id] = nil }
                }
            }
        default:
            break
        }
    }
}

/// The call over everything: who, how long, mute, speaker, hang up; an incoming one
/// offers answer and decline.
struct CallView: View {
    @Environment(Model.self) private var model
    let call: Call

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Text(model.name(call.peer)).font(.title).foregroundStyle(Theme.bright)
                .multilineTextAlignment(.center).padding(.horizontal)
            TimelineView(.periodic(from: .now, by: 1)) { t in
                Text(status(at: t.date)).monospacedDigit().foregroundStyle(Theme.quiet)
            }
            Spacer()
            if call.ringing {
                HStack(spacing: 64) {
                    round("phone.down.fill", "Decline", Color.red) { model.refuse(call.id) }
                    round("phone.fill", "Answer", Color.green) { Task { await model.answer(call.id) } }
                }
            } else {
                HStack(spacing: 40) {
                    round(call.muted ? "mic.slash.fill" : "mic.fill", call.muted ? "Unmute" : "Mute",
                          call.muted ? Theme.accent : Theme.panel) { model.toggleMute(call.id) }
                    round("speaker.wave.2.fill", call.speaker ? "Earpiece" : "Speaker",
                          call.speaker ? Theme.accent : Theme.panel) { model.toggleSpeaker(call.id) }
                    round("phone.down.fill", "Hang up", Color.red) { model.hangUp(call.id) }
                        .disabled(call.over)
                }
            }
            Spacer().frame(height: 40)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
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
