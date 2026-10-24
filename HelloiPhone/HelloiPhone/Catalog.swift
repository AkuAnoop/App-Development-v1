import Foundation

/// Official Leander ISD links, each tagged for parents, students or both. Every URL was
/// taken from leanderisd.org (or the login page it links to) and checked to load.
enum Catalog {
    static let lastChecked = "October 2026"

    static func link(_ string: String) -> URL {
        URL(string: string)!
    }

    private static let parents: Set<Role> = [.parent]
    private static let students: Set<Role> = [.student]

    static let resources: [Resource] = [
        // MARK: Grades & Academics
        Resource(
            id: "hac", title: "Home Access Center",
            summary: "Sign in to see grades, schedules and attendance. Same login at every LISD campus.",
            url: link("https://lis-hac.eschoolplus.powerschool.com/HomeAccess/Account/LogOn?ReturnUrl=%2fHomeAccess"),
            category: .academics,
            keywords: ["grades", "report card", "schedule", "attendance", "gpa", "check grades", "hac"]),
        Resource(
            id: "hachelp", title: "Get a HAC Account",
            summary: "How parents get Home Access Center logins, and password help.",
            url: link("https://www.leanderisd.org/homeaccesscenter/"), category: .academics, audience: parents,
            keywords: ["hac", "account", "forgot password", "username", "registrar"]),
        Resource(
            id: "coursecatalog", title: "Course Catalog",
            summary: "Middle and high school courses, to plan next year's schedule.",
            url: link("https://www.leanderisd.org/coursecatalog/"), category: .academics,
            keywords: ["classes", "course selection", "electives", "registration", "schedule"]),
        Resource(
            id: "advanced", title: "Advanced Programs",
            summary: "Gifted and talented, advanced and honors programs.",
            url: link("https://www.leanderisd.org/giftedadvancedprograms/"), category: .academics,
            keywords: ["gifted", "gt", "honors", "ap", "advanced", "quest"]),
        Resource(
            id: "staar", title: "STAAR Testing",
            summary: "State test dates and information.",
            url: link("https://www.leanderisd.org/staar/"), category: .academics,
            keywords: ["test", "exam", "staar", "state testing", "eoc"]),
        Resource(
            id: "library", title: "Library Services",
            summary: "School libraries, books and research resources.",
            url: link("https://www.leanderisd.org/libraryservices"), category: .academics,
            keywords: ["books", "ebooks", "reading", "research", "library"]),
        Resource(
            id: "summer", title: "Summer Information",
            summary: "Summer school and summer programs.",
            url: link("https://www.leanderisd.org/summer/"), category: .academics,
            keywords: ["summer school", "summer camp", "break"]),

        // MARK: Learning Platforms
        Resource(
            id: "launchpad", title: "LaunchPad",
            summary: "Sign in to every approved LISD learning app in one place (ClassLink).",
            url: link("https://launchpad.classlink.com/leander"), category: .learning, audience: students,
            keywords: ["login", "sign in", "classes", "assignments", "homework", "apps", "classlink"]),
        Resource(
            id: "passwords", title: "Student Password Help",
            summary: "Change your school password or get help signing in.",
            url: link("https://www.leanderisd.org/studentpasswordmanagement/"), category: .learning,
            keywords: ["password", "forgot password", "locked out", "login help"]),
        Resource(
            id: "mlisd", title: "mLISD Empowered Learning",
            summary: "How LISD uses student devices and technology for learning.",
            url: link("https://www.leanderisd.org/mlisd/"), category: .learning, audience: parents,
            keywords: ["device", "chromebook", "laptop", "ipad", "technology"]),

        // MARK: Messages & Communication
        Resource(
            id: "parentsquare", title: "ParentSquare",
            summary: "Sign in to read district and school messages. Replaced Remind.",
            url: link("https://www.parentsquare.com/signin"), category: .communication, audience: parents,
            keywords: ["messages", "teacher", "contact my school", "remind", "notifications", "alerts"]),
        Resource(
            id: "parentsquareapp", title: "Get the ParentSquare App",
            summary: "Download it to choose when and how you get school messages.",
            url: link("https://apps.apple.com/us/app/parentsquare/id908126679"), category: .communication,
            audience: parents,
            keywords: ["app", "download", "notifications", "messages"]),

        // MARK: Calendars & School Times
        Resource(
            id: "calendar", title: "District Calendar",
            summary: "School-year calendar, holidays and events.",
            url: link("https://www.leanderisd.org/calendar/"), category: .calendar,
            keywords: ["holidays", "breaks", "dates", "events", "no school", "early release", "no school dates"]),
        Resource(
            id: "schooltimes", title: "School Times",
            summary: "Start and end times (bell schedules) for every campus.",
            url: link("https://www.leanderisd.org/schooltimes"), category: .calendar,
            keywords: ["bell schedule", "start time", "end time", "dismissal", "when does school start"]),
        Resource(
            id: "weather", title: "Bad Weather Closures",
            summary: "How the district decides and announces weather closures and delays.",
            url: link("https://www.leanderisd.org/inclementweatherprotocol"), category: .calendar,
            keywords: ["weather", "snow", "ice", "closed", "delay", "closure"]),

        // MARK: Transportation
        Resource(
            id: "busstop", title: "Find My Bus Stop",
            summary: "Look up a bus stop location and pickup times (InfoFinder).",
            url: link("https://www.infofinderi.com/ifi/?cid=LI05015037847"), category: .transportation,
            keywords: ["bus", "stop", "times", "route", "pickup", "find bus information"]),
        Resource(
            id: "transportation", title: "Transportation & Bus Info",
            summary: "Bus routes, eligibility and transportation contacts.",
            url: link("https://www.leanderisd.org/transportation/"), category: .transportation,
            keywords: ["bus", "route", "eligibility", "drop-off", "find bus information"]),
        Resource(
            id: "transportationfaq", title: "Transportation FAQs",
            summary: "Answers to common bus and transportation questions.",
            url: link("https://www.leanderisd.org/transportation_faq/"), category: .transportation, audience: parents,
            keywords: ["bus", "questions", "help", "faq"]),

        // MARK: Meals & Cafeteria
        Resource(
            id: "menus", title: "School Menus",
            summary: "Breakfast and lunch menus.",
            url: link("https://www.leanderisd.org/childnutritionservices/menus/"), category: .meals,
            keywords: ["lunch", "breakfast", "menu", "food", "cafeteria"]),
        Resource(
            id: "myschoolbucks", title: "MySchoolBucks",
            summary: "Sign in to add money, check meal balances and see purchases.",
            url: link("https://www.myschoolbucks.com/"), category: .meals, audience: parents,
            keywords: ["pay for lunch", "money", "balance", "account", "payment"]),
        Resource(
            id: "nutrition", title: "Child Nutrition Services",
            summary: "Meal prices, free and reduced meals, and cafeteria contacts.",
            url: link("https://www.leanderisd.org/childnutritionservices/"), category: .meals, audience: parents,
            keywords: ["meal prices", "free meals", "reduced", "cafeteria"]),

        // MARK: College & Career
        Resource(
            id: "pathways", title: "Pathways & Innovation",
            summary: "Career pathways, certifications and dual credit options.",
            url: link("https://www.leanderisd.org/pathwaysinnovation/"), category: .collegeCareer,
            keywords: ["career", "cte", "certification", "dual credit", "college"]),
        Resource(
            id: "graduation", title: "Graduation",
            summary: "Graduation requirements, dates and ceremonies.",
            url: link("https://www.leanderisd.org/graduation/"), category: .collegeCareer,
            keywords: ["graduate", "requirements", "credits", "senior", "ceremony"]),
        Resource(
            id: "avid", title: "AVID",
            summary: "College-readiness program for students.",
            url: link("https://www.leanderisd.org/avid/"), category: .collegeCareer,
            keywords: ["college", "avid", "study skills"]),
        Resource(
            id: "jobboard", title: "Student Job Board",
            summary: "Part-time jobs shared by the district (Google Sheet).",
            url: link("https://docs.google.com/spreadsheets/d/1z2T5PJoauXZaAnPw216jcd-8bDS85VdB5ZSgSEtBYZc/edit?usp=sharing"),
            category: .collegeCareer, audience: students,
            keywords: ["job", "work", "part-time", "hiring"]),

        // MARK: Health, Safety & Support
        Resource(
            id: "counseling", title: "Counseling Services",
            summary: "School counselors for academic, college and personal support.",
            url: link("https://www.leanderisd.org/counselingservices"), category: .health,
            keywords: ["counselor", "talk to someone", "mental health", "stress", "help"]),
        Resource(
            id: "anonymousalerts", title: "Anonymous Alerts",
            summary: "Report bullying or a safety concern confidentially.",
            url: link("https://www.anonymousalerts.com/leanderisd/"), category: .health,
            keywords: ["report", "bullying", "safety", "anonymous", "tip"]),
        Resource(
            id: "bullying", title: "Bullying Prevention",
            summary: "What to do about bullying, and how to get help.",
            url: link("https://www.leanderisd.org/antibullying"), category: .health,
            keywords: ["bullying", "harassment", "help"]),
        Resource(
            id: "clinic", title: "School Clinic & Health",
            summary: "Nurse and clinic information, medications and health forms.",
            url: link("https://www.leanderisd.org/healthservices"), category: .health,
            keywords: ["nurse", "clinic", "sick", "medicine", "health"]),
        Resource(
            id: "attendance", title: "Attendance & Absences",
            summary: "How to report an absence and attendance rules.",
            url: link("https://www.leanderisd.org/attendance/"), category: .health, audience: parents,
            keywords: ["absent", "sick day", "report absence", "excuse note", "tardy"]),
        Resource(
            id: "immunizations", title: "Immunizations",
            summary: "Required vaccines and how to submit records.",
            url: link("https://www.leanderisd.org/immunizations"), category: .health, audience: parents,
            keywords: ["vaccines", "shots", "immunization records"]),
        Resource(
            id: "safety", title: "Safety & Security",
            summary: "How the district keeps campuses safe.",
            url: link("https://www.leanderisd.org/safetysecurity"), category: .health, audience: parents,
            keywords: ["safety", "security", "emergency"]),

        // MARK: Get Involved & Special Programs (parents)
        Resource(
            id: "volunteering", title: "Volunteering & PTA",
            summary: "Volunteer at school, join the PTA or a booster club.",
            url: link("https://www.leanderisd.org/volunteering"), category: .involvement, audience: parents,
            keywords: ["volunteer", "pta", "booster", "help at school"]),
        Resource(
            id: "committees", title: "District Committees",
            summary: "Ways for families to serve on district committees.",
            url: link("https://www.leanderisd.org/committees"), category: .involvement, audience: parents,
            keywords: ["committee", "get involved", "board"]),
        Resource(
            id: "specialprograms", title: "Special Programs & Services",
            summary: "Special education and other student support programs.",
            url: link("https://www.leanderisd.org/specialprograms/"), category: .involvement, audience: parents,
            keywords: ["special education", "sped", "iep", "support"]),
        Resource(
            id: "section504", title: "Section 504",
            summary: "Support for students with disabilities under Section 504.",
            url: link("https://www.leanderisd.org/section504"), category: .involvement, audience: parents,
            keywords: ["504", "accommodations", "disability"]),
        Resource(
            id: "dyslexia", title: "Dyslexia Services",
            summary: "Screening and support for dyslexia.",
            url: link("https://www.leanderisd.org/dyslexiaservices"), category: .involvement, audience: parents,
            keywords: ["dyslexia", "reading support"]),

        // MARK: News
        Resource(
            id: "website", title: "Leander ISD Website",
            summary: "Official district news and announcements.",
            url: link("https://www.leanderisd.org/"), category: .news,
            keywords: ["news", "updates", "announcements", "closures"]),

        // MARK: Enrollment, Forms & Contacts
        Resource(
            id: "handbooks", title: "Handbooks & Dress Code",
            summary: "Student handbook, code of conduct and dress code.",
            url: link("https://www.leanderisd.org/handbooks/"), category: .forms,
            keywords: ["handbook", "rules", "dress code", "code of conduct", "phone policy"]),
        Resource(
            id: "begin", title: "New to Leander ISD",
            summary: "Start here if you're new to the district or exploring enrollment options.",
            url: link("https://begin.leanderisd.org"), category: .forms, audience: parents,
            keywords: ["new family", "enroll", "moving", "start"]),
        Resource(
            id: "newregistration", title: "New-Student Registration",
            summary: "Register a student who is new to the district.",
            url: link("https://www.leanderisd.org/newstudentregistration"), category: .forms, audience: parents,
            keywords: ["enroll", "register", "new student", "forms"]),
        Resource(
            id: "registration", title: "Registration",
            summary: "District registration information.",
            url: link("https://www.leanderisd.org/registration/"), category: .forms, audience: parents,
            keywords: ["register", "forms", "documents"]),
        Resource(
            id: "transfer", title: "Student Transfer Info",
            summary: "Applying to attend from outside the district.",
            url: link("https://www.leanderisd.org/studenttransferinformation/"), category: .forms, audience: parents,
            keywords: ["transfer", "out of district", "apply"]),
        Resource(
            id: "directory", title: "Staff Directory",
            summary: "Find contact information for teachers and staff.",
            url: link("https://www.leanderisd.org/staffdirectory/"), category: .forms,
            keywords: ["teacher", "email", "contact my school", "staff", "counselor"]),
        Resource(
            id: "schools", title: "All Schools",
            summary: "Websites for every Leander ISD campus.",
            url: link("https://www.leanderisd.org/schools/"), category: .forms,
            keywords: ["campus", "school website"]),
        Resource(
            id: "support", title: "Help & Tech Support",
            summary: "Get help from the district with technology and other questions.",
            url: link("https://www.leanderisd.org/support/"), category: .forms,
            keywords: ["help", "tech support", "device", "broken"]),
        Resource(
            id: "phone", title: "Call the District Office",
            summary: "512-570-0000",
            url: link("tel:5125700000"), category: .forms, audience: parents,
            keywords: ["phone", "call", "contact"]),
    ]

    /// The shortcuts on the home screen for each role.
    static func quickActions(for role: Role) -> [Resource] {
        let ids = switch role {
        case .parent: ["hac", "parentsquare", "busstop", "myschoolbucks", "attendance", "calendar"]
        case .student: ["launchpad", "hac", "schooltimes", "calendar", "menus", "counseling"]
        }
        return ids.compactMap(resource(id:))
    }

    static func searchSuggestions(for role: Role) -> [String] {
        switch role {
        case .parent: ["Check grades", "Report absence", "Find bus information", "Pay for lunch", "Volunteer"]
        case .student: ["Check grades", "Bell schedule", "Forgot password", "Course selection", "Talk to someone"]
        }
    }

    static func resource(id: String) -> Resource? {
        resources.first { $0.id == id }
    }

    /// Categories that have at least one link for this role, in display order.
    static func categories(for role: Role) -> [Category] {
        Category.allCases.filter { !resources(in: $0, for: role).isEmpty }
    }

    static func resources(in category: Category, for role: Role) -> [Resource] {
        resources.filter { $0.category == category && $0.audience.contains(role) }
    }

    /// Matches every word of the query against this role's links: title, summary, keywords and category.
    static func search(_ query: String, role: Role) -> [Resource] {
        let words = query.lowercased().split(separator: " ").map(String.init)
        guard !words.isEmpty else { return [] }
        return resources.filter { r in
            guard r.audience.contains(role) else { return false }
            let haystack = ([r.title, r.summary, r.category.title] + r.keywords).joined(separator: " ").lowercased()
            return words.allSatisfy { haystack.contains($0) }
        }
    }
}
