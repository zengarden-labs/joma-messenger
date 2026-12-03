import JamiBridge
import SwiftUI

// The first screen: libjami's version and whether its daemon started. The restore,
// chat list and conversation screens (the first milestone, D-27) come next.
struct ContentView: View {
    @State private var daemon = "starting libjami…"

    var body: some View {
        VStack(spacing: 12) {
            Text("joma")
            Text("libjami \(String(cString: joma_jami_version()))").monospaced()
            Text(daemon).monospaced()
        }
        .padding()
        .task {
            let ok = await Task.detached { joma_jami_start() == 1 }.value
            daemon = ok ? "daemon started" : "daemon failed to start"
        }
    }
}
