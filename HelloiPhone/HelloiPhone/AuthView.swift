import SwiftUI

/// The first screen: sign in, or create a School Hub account.
struct AuthView: View {
    private enum Mode: String, CaseIterable {
        case signIn = "Sign In"
        case signUp = "Create Account"
    }

    private enum Field: Hashable {
        case name, email, password, confirmation
    }

    @Environment(AppModel.self) private var model
    @State private var mode = Mode.signIn
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirmation = ""
    @State private var errorMessage: String?
    @State private var isWorking = false
    @FocusState private var focus: Field?

    var body: some View {
        ScrollView {
            VStack(spacing: 28) {
                header
                Picker("Mode", selection: $mode) {
                    ForEach(Mode.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)
                .onChange(of: mode) { errorMessage = nil }

                fields

                if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Button(action: submit) {
                    Group {
                        if isWorking {
                            ProgressView()
                        } else {
                            Text(mode.rawValue)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(isWorking)

                footer
            }
            .padding(24)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var header: some View {
        VStack(spacing: 12) {
            Image(systemName: "square.grid.2x2.fill")
                .font(.system(size: 64))
                .foregroundStyle(.tint)
                .padding(.top, 32)
            Text("School Hub")
                .font(.largeTitle.bold())
            Text("Your Leander ISD tools in one place: grades, messages, buses, menus and more.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
    }

    private var fields: some View {
        VStack(spacing: 0) {
            if mode == .signUp {
                TextField("Your name", text: $name)
                    .textContentType(.name)
                    .focused($focus, equals: .name)
                    .submitLabel(.next)
                    .onSubmit { focus = .email }
                    .padding()
                Divider()
            }
            TextField("Email", text: $email)
                .textContentType(.emailAddress)
                .keyboardType(.emailAddress)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .focused($focus, equals: .email)
                .submitLabel(.next)
                .onSubmit { focus = .password }
                .padding()
            Divider()
            SecureField(mode == .signUp ? "Password (8+ characters)" : "Password", text: $password)
                .textContentType(mode == .signUp ? .newPassword : .password)
                .focused($focus, equals: .password)
                .submitLabel(mode == .signUp ? .next : .go)
                .onSubmit { mode == .signUp ? (focus = .confirmation) : submit() }
                .padding()
            if mode == .signUp {
                Divider()
                SecureField("Confirm password", text: $confirmation)
                    .textContentType(.newPassword)
                    .focused($focus, equals: .confirmation)
                    .submitLabel(.go)
                    .onSubmit(submit)
                    .padding()
            }
        }
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 14))
    }

    private var footer: some View {
        VStack(spacing: 12) {
            NoteCard(text: "This is your School Hub account, kept on this iPhone. It's separate from your Leander ISD logins. Never enter your HAC or school password here.")
            Text("Independent app, not an official Leander ISD product.")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
    }

    private func submit() {
        focus = nil
        errorMessage = nil
        isWorking = true
        let (mode, name, email, password, confirmation) = (mode, name, email, password, confirmation)
        // Password hashing is deliberately slow, so keep it off the main thread.
        Task.detached {
            let result = Result {
                switch mode {
                case .signIn: try AccountStore.signIn(email: email, password: password)
                case .signUp: try AccountStore.signUp(name: name, email: email, password: password, confirmation: confirmation)
                }
            }
            await MainActor.run {
                isWorking = false
                switch result {
                case .success(let account):
                    model.signIn(account)
                case .failure(let error):
                    errorMessage = error.localizedDescription
                }
            }
        }
    }
}
