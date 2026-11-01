import SwiftUI

/// The "You" tab: role, school, children, display options, and what the app does with data.
struct ProfileView: View {
    @Environment(AppModel.self) private var model
    @State private var editingStudent: StudentProfile?
    @State private var confirmingReset = false
    @State private var confirmingDelete = false
    @State private var isConnecting = false
    @State private var confirmingDisconnect = false

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            Form {
                if let account = model.account {
                    Section("Account") {
                        LabeledContent("Name", value: account.name)
                        LabeledContent("Email", value: account.email)
                        Button("Sign out") { model.signOut() }
                    }
                }

                Section("About you") {
                    Picker("I am a", selection: $model.role) {
                        ForEach(Role.allCases) { Text($0.label).tag($0) }
                    }
                    NavigationLink {
                        SchoolPickerView(selection: $model.schoolID)
                    } label: {
                        LabeledContent("My school", value: Catalog.school(id: model.schoolID)?.name ?? "Not set")
                    }
                }

                if model.role == .parent {
                    Section {
                        ForEach(model.students) { student in
                            Button {
                                editingStudent = student
                            } label: {
                                LabeledContent(student.nickname, value: Catalog.school(id: student.schoolID)?.name ?? "")
                            }
                            .foregroundStyle(.primary)
                        }
                        .onDelete { offsets in
                            offsets.map { model.students[$0] }.forEach(model.removeStudent)
                        }
                        Button {
                            editingStudent = StudentProfile(nickname: "", schoolID: model.schoolID ?? Catalog.schools[0].id)
                        } label: {
                            Label("Add a child", systemImage: "plus")
                        }
                    } header: {
                        Text("My children")
                    } footer: {
                        Text("Only a nickname and campus are saved, on this iPhone. Switch between children on the Home tab.")
                    }
                }

                Section {
                    if model.grades.isConnected {
                        LabeledContent("Home Access Center") {
                            Label("Connected", systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        }
                        Toggle(isOn: Binding(
                            get: { model.lockGrades },
                            set: { newValue in
                                Task {
                                    // Confirm it's really the owner before changing the lock either way.
                                    if await DeviceLock.unlock(reason: "Change the grades lock") {
                                        model.lockGrades = newValue
                                    }
                                }
                            })) {
                            Label("Lock grades with Face ID", systemImage: "faceid")
                        }
                        .disabled(!DeviceLock.isAvailable)
                        Button("Disconnect Home Access Center", role: .destructive) { confirmingDisconnect = true }
                    } else {
                        Button {
                            isConnecting = true
                        } label: {
                            Label("Connect Home Access Center", systemImage: "link")
                        }
                    }
                } header: {
                    Text("Grades")
                } footer: {
                    Text(model.grades.isConnected
                         ? "Your HAC login is kept in this iPhone's Keychain and sent only to Leander ISD's HAC site."
                         : "See GPA, class averages, missing work and attendance right in School Hub.")
                }

                Section {
                    Toggle("Simple home screen", isOn: $model.simpleHome)
                } footer: {
                    Text("Shows only your school, quick access and favorites.")
                }

                Section("Privacy") {
                    Label("Your School Hub account and choices stay on this iPhone. Delete them any time below.", systemImage: "iphone")
                    Label("If you connect HAC, grades are read straight from Leander ISD and saved only on this iPhone. No other server ever sees them.", systemImage: "lock")
                    Label("Grade summaries are written on your iPhone with Apple Intelligence when it's turned on.", systemImage: "apple.intelligence")
                    Label("Other sign-ins, like ParentSquare and LaunchPad, happen on their own official sites.", systemImage: "hand.raised")
                }
                .font(.subheadline)

                Section("About") {
                    Text("School Hub is an independent app, not an official Leander ISD product. Official district sites are always the source of truth.")
                        .font(.subheadline)
                    LabeledContent("Links last checked", value: Catalog.lastChecked)
                    Button("Reset my settings", role: .destructive) { confirmingReset = true }
                    Button("Delete my account", role: .destructive) { confirmingDelete = true }
                }
            }
            .navigationTitle("You")
            .sheet(item: $editingStudent) { student in
                StudentEditor(student: student)
            }
            .sheet(isPresented: $isConnecting) { ConnectHACView() }
            .confirmationDialog("Disconnect Home Access Center?", isPresented: $confirmingDisconnect, titleVisibility: .visible) {
                Button("Disconnect", role: .destructive) { model.grades.disconnect() }
            } message: {
                Text("This removes your HAC login and saved grades from this iPhone. You can connect again any time.")
            }
            .confirmationDialog("Reset your settings?", isPresented: $confirmingReset, titleVisibility: .visible) {
                Button("Reset and start setup again", role: .destructive) { model.reset() }
            } message: {
                Text("This removes your school, children and favorites. Your account stays.")
            }
            .confirmationDialog("Delete your account?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                Button("Delete account and all data", role: .destructive) { model.deleteAccount() }
            } message: {
                Text("This permanently removes your School Hub account and everything saved with it from this iPhone.")
            }
        }
    }
}

private struct StudentEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var student: StudentProfile

    private var isNew: Bool {
        !model.students.contains { $0.id == student.id }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Nickname or first name", text: $student.nickname)
                        .textContentType(.nickname)
                } footer: {
                    Text("Just something to tell your children apart, like \"Sam\" or \"Oldest\".")
                }
                Section {
                    NavigationLink {
                        SchoolPickerView(selection: Binding(
                            get: { student.schoolID },
                            set: { if let id = $0 { student.schoolID = id } }))
                    } label: {
                        LabeledContent("School", value: Catalog.school(id: student.schoolID)?.name ?? "")
                    }
                }
            }
            .navigationTitle(isNew ? "Add a child" : "Edit child")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        student.nickname = student.nickname.trimmingCharacters(in: .whitespaces)
                        if let index = model.students.firstIndex(where: { $0.id == student.id }) {
                            model.students[index] = student
                        } else {
                            model.students.append(student)
                        }
                        dismiss()
                    }
                    .disabled(student.nickname.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}
