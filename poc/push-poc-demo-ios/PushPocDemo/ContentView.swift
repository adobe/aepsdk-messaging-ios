import SwiftUI

struct ContentView: View {
    @State private var status = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Local notifications, no server and no AEP SDK. Each button posts a different template.")
                .font(.footnote)
            Text("Timer").font(.headline).padding(.top, 12)
            button("Timer (30 s count-down, then expired view)") { PocNotifications.postTimer(seconds: 30) }
            button("Timer (10 s, quick expiry check)") { PocNotifications.postTimer(seconds: 10) }
            Text("Image only").font(.headline).padding(.top, 12)
            button("A: attachment only, no title / no body") { PocNotifications.postImageOnlyAttachment() }
            button("B: content extension, image view only") { PocNotifications.postImageOnlyExtension() }
            Button("Refresh delivered / pending") {
                PocNotifications.summary { text in DispatchQueue.main.async { status = text } }
            }
            .buttonStyle(.bordered)
            .frame(maxWidth: .infinity)
            Text(status).font(.caption).foregroundColor(.secondary).padding(.top, 12)
            Spacer()
        }
        .padding(20)
    }

    private func button(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title) {
            action()
            status = "Posted: \(title). Long-press or pull down the banner to expand it."
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                PocNotifications.summary { text in DispatchQueue.main.async { status += "\n" + text } }
            }
        }
        .buttonStyle(.bordered)
        .frame(maxWidth: .infinity)
    }
}
