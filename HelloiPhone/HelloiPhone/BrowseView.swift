import SwiftUI

struct BrowseView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            List(Catalog.categories(for: model.role)) { category in
                NavigationLink {
                    CategoryView(category: category)
                } label: {
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(category.title)
                            Text("\(Catalog.resources(in: category, for: model.role).count) official links")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: category.icon).foregroundStyle(.tint)
                    }
                }
            }
            .navigationTitle("Browse")
        }
    }
}

struct CategoryView: View {
    @Environment(AppModel.self) private var model
    let category: Category

    var body: some View {
        List {
            if let note = category.note {
                Section {
                    NoteCard(text: note)
                }
            }
            Section {
                ForEach(Catalog.resources(in: category, for: model.role)) { ResourceRow(resource: $0) }
            }
        }
        .navigationTitle(category.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct SearchView: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List {
                if query.isEmpty {
                    Section("Try searching for a task") {
                        ForEach(Catalog.searchSuggestions(for: model.role), id: \.self) { suggestion in
                            Button {
                                query = suggestion
                            } label: {
                                Label(suggestion, systemImage: "magnifyingglass")
                            }
                        }
                    }
                } else {
                    let results = Catalog.search(query, role: model.role)
                    if results.isEmpty {
                        ContentUnavailableView.search(text: query)
                    } else {
                        ForEach(results) { ResourceRow(resource: $0) }
                    }
                }
            }
            .searchable(text: $query, prompt: "What do you need to do?")
            .navigationTitle("Search")
        }
    }
}
