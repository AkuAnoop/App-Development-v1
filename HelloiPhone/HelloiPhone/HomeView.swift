import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model

    private let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    greeting
                    if model.role == .parent && !model.students.isEmpty {
                        studentSwitcher
                    }
                    schoolCard
                    section("Quick access") {
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(Catalog.quickActions(for: model.role)) { ResourceTile(resource: $0) }
                        }
                    }
                    favoritesSection
                    if !model.simpleHome {
                        section("Good to know") {
                            VStack(alignment: .leading, spacing: 12) {
                                ForEach(goodToKnow, id: \.resource.id) { item in
                                    OfficialLink(url: item.resource.url) {
                                        Label(item.text, systemImage: item.resource.category.icon)
                                            .multilineTextAlignment(.leading)
                                    }
                                }
                            }
                            .padding()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.background.secondary, in: RoundedRectangle(cornerRadius: 16))
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("School Hub")
        }
    }

    private var greeting: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Hi, \(model.account?.name.split(separator: " ").first.map(String.init) ?? "there")!")
                .font(.title2.bold())
            Label(model.role == .parent ? "Parent view" : "Student view", systemImage: model.role.icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.tint)
        }
    }

    /// Short role-specific tips, each linking to an official page.
    private var goodToKnow: [(text: String, resource: Resource)] {
        let tips: [(String, String)] = switch model.role {
        case .parent: [
            ("Child is sick? See how to report an absence", "attendance"),
            ("Find your bus stop and pickup times", "busstop"),
            ("New to Leander ISD? Start here", "begin"),
        ]
        case .student: [
            ("Locked out? Reset your school password", "passwords"),
            ("Planning next year? Browse the course catalog", "coursecatalog"),
            ("Something wrong? Report it anonymously", "anonymousalerts"),
        ]
        }
        return tips.compactMap { text, id in Catalog.resource(id: id).map { (text, $0) } }
    }

    private var studentSwitcher: some View {
        @Bindable var model = model
        return Picker("Viewing", selection: $model.activeStudentID) {
            Text("Me").tag(UUID?.none)
            ForEach(model.students) { student in
                Text(student.nickname).tag(Optional(student.id))
            }
        }
        .pickerStyle(.segmented)
    }

    @ViewBuilder
    private var schoolCard: some View {
        if let school = model.activeSchool {
            OfficialLink(url: school.url) {
                HStack(spacing: 12) {
                    Image(systemName: "building.columns.fill")
                        .font(.title)
                        .foregroundStyle(.white)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.activeStudent.map { "\($0.nickname)'s school" } ?? "My school")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.85))
                        Text(school.name)
                            .font(.headline)
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.leading)
                        Text("Open campus website")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .foregroundStyle(.white)
                }
                .padding()
                .background(.tint, in: RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(.plain)
        } else {
            NoteCard(text: "Choose your school in the You tab to see your campus here.")
        }
    }

    private var favoritesSection: some View {
        section("Favorites") {
            if model.favorites.isEmpty {
                NoteCard(text: "Tap the star next to any resource to pin it here.")
            } else {
                VStack(spacing: 0) {
                    ForEach(model.favorites) { resource in
                        ResourceRow(resource: resource)
                            .padding(.vertical, 8)
                        if resource.id != model.favorites.last?.id {
                            Divider()
                        }
                    }
                }
                .padding(.horizontal)
                .background(.background.secondary, in: RoundedRectangle(cornerRadius: 16))
            }
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }
}
