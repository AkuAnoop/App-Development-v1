import Foundation

enum Role: String, CaseIterable, Codable, Identifiable {
    case parent
    case student

    var id: String { rawValue }

    var label: String {
        switch self {
        case .parent: "Parent or guardian"
        case .student: "Student"
        }
    }

    var icon: String {
        switch self {
        case .parent: "figure.and.child.holdinghands"
        case .student: "backpack"
        }
    }
}

enum Category: String, CaseIterable, Identifiable {
    case academics, learning, communication, calendar, transportation, meals, collegeCareer, health, involvement, news, forms

    var id: String { rawValue }

    var title: String {
        switch self {
        case .academics: "Grades & Academics"
        case .learning: "Learning Platforms"
        case .communication: "Messages & Communication"
        case .calendar: "Calendars & School Times"
        case .transportation: "Transportation & Buses"
        case .meals: "Meals & Cafeteria"
        case .collegeCareer: "College & Career"
        case .health: "Health, Safety & Support"
        case .involvement: "Get Involved & Special Programs"
        case .news: "News & Announcements"
        case .forms: "Enrollment, Forms & Contacts"
        }
    }

    var icon: String {
        switch self {
        case .academics: "graduationcap"
        case .learning: "laptopcomputer"
        case .communication: "bubble.left.and.bubble.right"
        case .calendar: "calendar"
        case .transportation: "bus"
        case .meals: "fork.knife"
        case .collegeCareer: "briefcase"
        case .health: "heart.text.square"
        case .involvement: "person.3"
        case .news: "megaphone"
        case .forms: "doc.text"
        }
    }

    /// Shown at the top of a category to explain what the app can and can't do there.
    var note: String? {
        switch self {
        case .communication:
            "Messages stay in ParentSquare. This app links to it but doesn't read or combine your messages."
        case .transportation:
            "Find your bus stop and times with Find My Bus Stop. We couldn't confirm a live bus-tracking app for Leander ISD."
        case .health:
            "In an emergency, call 911. Anonymous Alerts is for reporting concerns, not emergencies."
        case .academics:
            "Every LISD campus uses the same Home Access Center login. Connect it in the Grades tab to see grades right in School Hub, or sign in on the official page below."
        default:
            nil
        }
    }
}

struct Resource: Identifiable, Hashable {
    let id: String
    let title: String
    let summary: String
    let url: URL
    let category: Category
    var audience: Set<Role> = [.parent, .student]
    var keywords: [String] = []

    /// The site the link opens, shown so people know it's an official service.
    var sourceLabel: String {
        if url.scheme == "tel" { return "Phone call" }
        return url.host()?.replacingOccurrences(of: "www.", with: "") ?? url.absoluteString
    }
}

enum SchoolLevel: String, CaseIterable {
    case elementary = "Elementary Schools"
    case middle = "Middle Schools"
    case high = "High Schools"
    case other = "Other Campuses"
}

struct School: Identifiable, Hashable {
    let id: String
    let name: String
    let level: SchoolLevel
    let url: URL
}

/// A child a parent keeps organized resources for. Only a nickname and campus are stored.
struct StudentProfile: Identifiable, Codable, Hashable {
    var id = UUID()
    var nickname: String
    var schoolID: String
}
