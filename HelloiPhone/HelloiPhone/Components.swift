import SafariServices
import SwiftUI

/// Shows an official website inside the app, with Safari's address bar so people can see where they are.
struct SafariView: UIViewControllerRepresentable {
    let url: URL
    let onDone: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onDone: onDone)
    }

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let controller = SFSafariViewController(url: url)
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}

    final class Coordinator: NSObject, SFSafariViewControllerDelegate {
        let onDone: () -> Void

        init(onDone: @escaping () -> Void) {
            self.onDone = onDone
        }

        func safariViewControllerDidFinish(_ controller: SFSafariViewController) {
            onDone()
        }
    }
}

/// A button that opens an official link: websites in-app, phone numbers in the Phone app.
struct OfficialLink<Label: View>: View {
    let url: URL
    @ViewBuilder let label: () -> Label

    @State private var isPresented = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button {
            // App Store links open the App Store; other websites open in-app.
            if url.scheme?.hasPrefix("http") == true && url.host() != "apps.apple.com" {
                isPresented = true
            } else {
                openURL(url)
            }
        } label: {
            label()
        }
        .fullScreenCover(isPresented: $isPresented) {
            SafariView(url: url) { isPresented = false }
                .ignoresSafeArea()
        }
    }
}

struct FavoriteButton: View {
    @Environment(AppModel.self) private var model
    let resource: Resource

    var body: some View {
        let isFavorite = model.isFavorite(resource)
        Button {
            model.toggleFavorite(resource)
        } label: {
            Image(systemName: isFavorite ? "star.fill" : "star")
                .foregroundStyle(isFavorite ? .yellow : .secondary)
                .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(isFavorite ? "Remove \(resource.title) from favorites" : "Add \(resource.title) to favorites")
    }
}

struct ResourceRow: View {
    let resource: Resource

    var body: some View {
        HStack(spacing: 4) {
            OfficialLink(url: resource.url) {
                HStack(spacing: 12) {
                    Image(systemName: resource.category.icon)
                        .font(.title3)
                        .foregroundStyle(.tint)
                        .frame(width: 32)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(resource.title)
                            .font(.body.weight(.semibold))
                        Text(resource.summary)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Label(resource.sourceLabel, systemImage: resource.url.scheme == "tel" ? "phone" : "checkmark.seal")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the official site")

            FavoriteButton(resource: resource)
        }
    }
}

struct ResourceTile: View {
    let resource: Resource

    var body: some View {
        OfficialLink(url: resource.url) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: resource.category.icon)
                    .font(.title2)
                    .foregroundStyle(.tint)
                    .frame(height: 30, alignment: .leading)
                Text(resource.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2, reservesSpace: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .contentShape(Rectangle())
            .card()
        }
        .buttonStyle(.plain)
    }
}

struct NoteCard: View {
    let text: String

    var body: some View {
        Label(text, systemImage: "info.circle")
            .font(.subheadline)
            .foregroundStyle(.secondary)
    }
}

struct SchoolPickerView: View {
    @Binding var selection: String?
    var allowsNone = false
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            if allowsNone && query.isEmpty {
                Button("Skip for now") {
                    selection = nil
                    dismiss()
                }
            }
            ForEach(SchoolLevel.allCases, id: \.self) { level in
                let schools = Catalog.schools.filter {
                    $0.level == level && (query.isEmpty || $0.name.localizedCaseInsensitiveContains(query))
                }
                if !schools.isEmpty {
                    Section(level.rawValue) {
                        ForEach(schools) { school in
                            Button {
                                selection = school.id
                                dismiss()
                            } label: {
                                HStack {
                                    Text(school.name)
                                    Spacer()
                                    if selection == school.id {
                                        Image(systemName: "checkmark").foregroundStyle(.tint)
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(selection == school.id ? .isSelected : [])
                        }
                    }
                }
            }
        }
        .searchable(text: $query, prompt: "Search schools")
        .navigationTitle("Choose a school")
    }
}

extension View {
    /// The app's standard surface: a Liquid Glass panel with rounded corners.
    func card(cornerRadius: CGFloat = 20) -> some View {
        glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
    }
}

/// A soft mesh gradient in the role's color, for glass cards to sit on.
struct Backdrop: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let tint: Color = model.role == .student ? .purple : .blue
        MeshGradient(
            width: 3, height: 3,
            points: [[0, 0], [0.5, 0], [1, 0], [0, 0.5], [0.6, 0.4], [1, 0.5], [0, 1], [0.5, 1], [1, 1]],
            colors: [
                tint.opacity(0.35), .mint.opacity(0.25), tint.opacity(0.2),
                .clear, tint.opacity(0.12), .clear,
                .clear, .clear, .clear,
            ])
            .background(Color(.systemGroupedBackground))
            .ignoresSafeArea()
    }
}
