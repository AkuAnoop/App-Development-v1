import Foundation
import Observation

enum AppTab: Hashable {
    case home, grades, browse, you, search
}

/// The signed-in account and everything they've chosen. Saved per account, on this device only.
@MainActor
@Observable
final class AppModel {
    private struct Snapshot: Codable {
        var hasOnboarded = false
        var role = Role.parent
        var schoolID: String?
        var favoriteIDs: [String] = []
        var students: [StudentProfile] = []
        var activeStudentID: UUID?
        var simpleHome = false
        // Optional so settings saved before this existed still decode.
        var lockGrades: Bool?
    }

    private static let sessionKey = "schoolHub.signedInEmail"

    private(set) var account: Account?
    let grades = GradesStore()
    var selectedTab = AppTab.home
    private var isRestoring = false

    var hasOnboarded = false { didSet { save() } }
    var role = Role.parent { didSet { save() } }
    var schoolID: String? { didSet { save() } }
    var favoriteIDs: [String] = [] { didSet { save() } }
    var students: [StudentProfile] = [] { didSet { save() } }
    var activeStudentID: UUID? { didSet { save() } }
    var simpleHome = false { didSet { save() } }
    var lockGrades = false { didSet { save() } }

    init() {
        #if DEBUG
        // Development shortcut: launch with `-demoRole parent` or `-demoRole student` to skip sign-in.
        if let demo = UserDefaults.standard.string(forKey: "demoRole").flatMap(Role.init(rawValue:)) {
            account = Account(email: "demo-\(demo.rawValue)@example.com", name: demo == .parent ? "Jordan Lee" : "Sam Lee")
            apply(Snapshot(hasOnboarded: true, role: demo, schoolID: demo == .parent ? "cpms" : "cphs"))
            grades.useSample()
            if UserDefaults.standard.string(forKey: "demoTab") == "grades" { selectedTab = .grades }
            return
        }
        #endif
        if let email = UserDefaults.standard.string(forKey: Self.sessionKey),
           let account = AccountStore.account(email: email) {
            signIn(account)
        }
    }

    private var storageKey: String? {
        account.map { "schoolHub.settings.\($0.email)" }
    }

    // MARK: - Account

    func signIn(_ account: Account) {
        self.account = account
        selectedTab = .home
        grades.attach(to: account.email)
        UserDefaults.standard.set(account.email, forKey: Self.sessionKey)
        let saved = storageKey
            .flatMap { UserDefaults.standard.data(forKey: $0) }
            .flatMap { try? JSONDecoder().decode(Snapshot.self, from: $0) }
        apply(saved ?? Snapshot())
    }

    func signOut() {
        account = nil
        grades.attach(to: nil)
        UserDefaults.standard.removeObject(forKey: Self.sessionKey)
        apply(Snapshot())
    }

    /// Removes the account and all of its settings from this iPhone.
    func deleteAccount() {
        guard let account, let storageKey else { return }
        UserDefaults.standard.removeObject(forKey: storageKey)
        grades.disconnect()
        AccountStore.delete(email: account.email)
        signOut()
    }

    /// Clears this account's school, children and favorites, keeping the account itself.
    func reset() {
        apply(Snapshot())
        save()
    }

    private func apply(_ snapshot: Snapshot) {
        isRestoring = true
        defer { isRestoring = false }
        hasOnboarded = snapshot.hasOnboarded
        role = snapshot.role
        schoolID = snapshot.schoolID
        favoriteIDs = snapshot.favoriteIDs
        students = snapshot.students
        activeStudentID = snapshot.activeStudentID
        simpleHome = snapshot.simpleHome
        lockGrades = snapshot.lockGrades ?? false
    }

    private func save() {
        guard !isRestoring, let storageKey else { return }
        let snapshot = Snapshot(
            hasOnboarded: hasOnboarded, role: role, schoolID: schoolID, favoriteIDs: favoriteIDs,
            students: students, activeStudentID: activeStudentID, simpleHome: simpleHome,
            lockGrades: lockGrades)
        UserDefaults.standard.set(try? JSONEncoder().encode(snapshot), forKey: storageKey)
    }

    // MARK: - Derived

    var activeStudent: StudentProfile? {
        students.first { $0.id == activeStudentID }
    }

    /// The campus the home screen is about: the selected child's school, or the user's own.
    var activeSchool: School? {
        Catalog.school(id: activeStudent?.schoolID ?? schoolID)
    }

    var favorites: [Resource] {
        favoriteIDs.compactMap(Catalog.resource(id:))
    }

    func isFavorite(_ resource: Resource) -> Bool {
        favoriteIDs.contains(resource.id)
    }

    func toggleFavorite(_ resource: Resource) {
        if let index = favoriteIDs.firstIndex(of: resource.id) {
            favoriteIDs.remove(at: index)
        } else {
            favoriteIDs.append(resource.id)
        }
    }

    func removeStudent(_ student: StudentProfile) {
        students.removeAll { $0.id == student.id }
        if activeStudentID == student.id { activeStudentID = nil }
    }
}
