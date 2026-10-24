import SwiftUI

/// The "You" tab: role, school, children, display options, and what the app does with data.
struct ProfileView: View {
    @Environment(AppModel.self) private var model
    @State private var editingStudent: StudentProfile?
    @State private var confirmingReset = false
    @State private var confirmingDelete = false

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
                    Toggle("Simple home screen", isOn: $model.simpleHome)
                } footer: {
                    Text("Shows only your school, quick access and favorites.")
                }

                Section("Privacy") {
                    Label("No accounts or passwords. Sign-ins happen on the district's own sites.", systemImage: "lock")
                    Label("No grades or student records are read or stored.", systemImage: "hand.raised")
                    Label("Your account and choices stay on this iPhone. Delete them any time below.", systemImage: "iphone")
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
