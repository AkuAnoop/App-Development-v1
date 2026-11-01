import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        @Bindable var model = model
        if model.account == nil {
            AuthView()
        } else if model.hasOnboarded {
            TabView(selection: $model.selectedTab) {
                Tab("Home", systemImage: "house", value: .home) {
                    HomeView()
                }
                Tab("Grades", systemImage: "chart.bar.doc.horizontal", value: .grades) {
                    GradesView()
                }
                Tab("Browse", systemImage: "square.grid.2x2", value: .browse) {
                    BrowseView()
                }
                Tab("You", systemImage: "person.crop.circle", value: .you) {
                    ProfileView()
                }
                Tab(value: .search, role: .search) {
                    SearchView()
                }
            }
            .tabBarMinimizeBehavior(.onScrollDown)
            // Students get their own color so the two views are easy to tell apart.
            .tint(model.role == .student ? .purple : .blue)
            .sensoryFeedback(.selection, trigger: model.selectedTab)
            // Grades lock again whenever the app leaves the screen.
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { model.grades.isUnlocked = false }
            }
        } else {
            OnboardingView()
        }
    }
}

#Preview {
    ContentView()
        .environment(AppModel())
}
