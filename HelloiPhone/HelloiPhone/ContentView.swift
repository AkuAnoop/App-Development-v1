import SwiftUI

struct ContentView: View {
    @State private var taps = 0

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "iphone.gen3")
                .font(.system(size: 64))
                .foregroundStyle(.tint)

            Text("Hello from VS Code!")
                .font(.largeTitle.bold())

            Text("Built and deployed with iPhone Deployer.")
                .foregroundStyle(.secondary)

            Button("Tapped \(taps) times") {
                taps += 1
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding()
    }
}

#Preview {
    ContentView()
}
