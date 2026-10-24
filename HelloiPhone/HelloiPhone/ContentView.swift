import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if model.account == nil {
            AuthView()
        } else if model.hasOnboarded {
            TabView {
                HomeView()
                    .tabItem { Label("Home", systemImage: "house") }
                BrowseView()
                    .tabItem { Label("Browse", systemImage: "square.grid.2x2") }
                SearchView()
                    .tabItem { Label("Search", systemImage: "magnifyingglass") }
                ProfileView()
                    .tabItem { Label("You", systemImage: "person.crop.circle") }
            }
            // Students get their own color so the two views are easy to tell apart.
            .tint(model.role == .student ? .purple : .blue)
        } else {
            OnboardingView()
        }
    }
}

#Preview {
    ContentView()
        .environment(AppModel())
}
