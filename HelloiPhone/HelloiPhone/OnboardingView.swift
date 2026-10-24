import SwiftUI

/// First-run setup after creating an account: who's using the app, and which school.
struct OnboardingView: View {
    @Environment(AppModel.self) private var model
    @State private var step = 0
    @State private var role = Role.parent
    @State private var schoolID: String?

    var body: some View {
        NavigationStack {
            Group {
                if step == 0 {
                    rolePicker
                } else {
                    schoolStep
                }
            }
            .animation(.default, value: step)
        }
    }

    private var rolePicker: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Welcome, \(model.account?.name ?? "there")!")
                .font(.title3)
                .foregroundStyle(.secondary)
            Text("Who's using School Hub?")
                .font(.title.bold())
            Text("We'll put the tools you need most on your home screen.")
                .foregroundStyle(.secondary)
            ForEach(Role.allCases) { option in
                Button {
                    role = option
                } label: {
                    HStack(spacing: 16) {
                        Image(systemName: option.icon)
                            .font(.title2)
                            .frame(width: 36)
                        Text(option.label)
                            .font(.headline)
                        Spacer()
                        Image(systemName: role == option ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(role == option ? Color.accentColor : .secondary)
                    }
                    .padding()
                    .background(.background.secondary, in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(role == option ? .isSelected : [])
            }
            Spacer()
            Button("Continue") { step = 1 }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .frame(maxWidth: .infinity)
        }
        .padding(24)
    }

    private var schoolStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(role == .parent ? "Which school does your child attend?" : "Which school do you attend?")
                .font(.title.bold())
            Text(role == .parent
                 ? "Have kids at more than one campus? You can add each child later in the You tab."
                 : "You can change this any time.")
                .foregroundStyle(.secondary)
            NavigationLink {
                SchoolPickerView(selection: $schoolID, allowsNone: true)
            } label: {
                HStack {
                    Image(systemName: "building.columns")
                    Text(Catalog.school(id: schoolID)?.name ?? "Choose a school")
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(.secondary)
                }
                .padding()
                .background(.background.secondary, in: RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)
            Spacer()
            Button(schoolID == nil ? "Skip for now" : "Finish") {
                model.role = role
                model.schoolID = schoolID
                model.hasOnboarded = true
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .frame(maxWidth: .infinity)
        }
        .padding(24)
    }
}
