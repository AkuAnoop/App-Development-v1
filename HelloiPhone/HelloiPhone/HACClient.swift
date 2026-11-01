import Foundation
import Security
import SwiftSoup

enum HACError: LocalizedError {
    case wrongCredentials, unreachable, unexpectedPage, storageFailed

    var errorDescription: String? {
        switch self {
        case .wrongCredentials: "Home Access Center didn't accept that username and password."
        case .unreachable: "Couldn't reach Home Access Center. Check your connection and try again."
        case .unexpectedPage: "Home Access Center sent back a page School Hub couldn't read. Try again later, or open HAC in Browse."
        case .storageFailed: "Couldn't save your Home Access Center login on this iPhone."
        }
    }
}

/// Signs in to Leander ISD's Home Access Center and reads grades, GPA and attendance.
/// Talks only to the district's HAC server; nothing goes anywhere else.
struct HACClient {
    static let base = URL(string: "https://lis-hac.eschoolplus.powerschool.com/HomeAccess/")!

    let credentials: HACCredentials
    private let session: URLSession

    init(credentials: HACCredentials) {
        self.credentials = credentials
        // Ephemeral: the HAC session cookie lives only in memory for this one refresh.
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 30
        configuration.httpAdditionalHeaders = [
            "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Mobile/15E148 Safari/604.1",
        ]
        session = URLSession(configuration: configuration)
    }

    func fetchReport() async throws -> GradeReport {
        try await signIn()
        async let classwork = page("Content/Student/Assignments.aspx")
        async let transcript = page("Content/Student/Transcript.aspx")
        async let calendar = page("Content/Attendance/MonthlyView.aspx")

        let courses = try HACParser.courses(from: try await classwork)
        // GPA and attendance are extras: younger students have no transcript, so don't fail without them.
        let gpas = (try? await transcript).flatMap { try? HACParser.gpas(from: $0) } ?? []
        let attendance = (try? await calendar).flatMap { try? HACParser.attendance(from: $0) }
        return GradeReport(courses: courses, gpas: gpas, attendance: attendance, fetchedAt: .now)
    }

    private func signIn() async throws {
        let loginURL = URL(string: "Account/LogOn?ReturnUrl=%2fHomeAccess", relativeTo: Self.base)!.absoluteURL
        let form = try HACParser.loginForm(from: try await get(loginURL), username: credentials.username, password: credentials.password)

        var request = URLRequest(url: form.action.flatMap { URL(string: $0, relativeTo: loginURL)?.absoluteURL } ?? loginURL)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(Self.formEncode(form.fields).utf8)
        let html = try await send(request)
        if HACParser.isLoginPage(html) { throw HACError.wrongCredentials }
    }

    private func page(_ path: String) async throws -> String {
        let html = try await get(URL(string: path, relativeTo: Self.base)!.absoluteURL)
        if HACParser.isLoginPage(html) { throw HACError.wrongCredentials }
        return html
    }

    private func get(_ url: URL) async throws -> String {
        try await send(URLRequest(url: url))
    }

    private func send(_ request: URLRequest) async throws -> String {
        let data: Data, response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw HACError.unreachable
        }
        guard let http = response as? HTTPURLResponse, (200..<400).contains(http.statusCode),
              http.url?.host() == Self.base.host()
        else { throw HACError.unexpectedPage }
        return String(decoding: data, as: UTF8.self)
    }

    private static func formEncode(_ fields: [(String, String)]) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._*")
        func encode(_ s: String) -> String {
            (s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s).replacingOccurrences(of: "%20", with: "+")
        }
        return fields.map { "\(encode($0.0))=\(encode($0.1))" }.joined(separator: "&")
    }
}

/// Reads the HTML pages HAC serves. Kept separate from networking so it can be tested with saved pages.
enum HACParser {
    struct LoginForm {
        var action: String?
        var fields: [(String, String)]
    }

    static func isLoginPage(_ html: String) -> Bool {
        html.contains("LogOnDetails.Password")
    }

    /// Copies every field from HAC's sign-in form (including its anti-forgery token) and fills in the login.
    static func loginForm(from html: String, username: String, password: String) throws -> LoginForm {
        let doc = try SwiftSoup.parse(html)
        guard let form = try doc.select("form:has(input[type=password])").first() ?? doc.select("form").first() else {
            throw HACError.unexpectedPage
        }
        var fields: [(String, String)] = []
        for input in try form.select("input[name]").array() {
            let name = try input.attr("name")
            let type = try input.attr("type").lowercased()
            if ["submit", "button", "image"].contains(type) { continue }
            if ["checkbox", "radio"].contains(type) && !input.hasAttr("checked") { continue }
            let value: String
            if type == "password" {
                value = password
            } else if name.localizedCaseInsensitiveContains("UserName") {
                value = username
            } else {
                value = try input.attr("value")
            }
            fields.append((name, value))
        }
        for select in try form.select("select[name]").array() {
            let selected = try select.select("option[selected]").first() ?? select.select("option").first()
            fields.append((try select.attr("name"), try selected?.attr("value") ?? ""))
        }
        guard fields.contains(where: { $0.0.localizedCaseInsensitiveContains("Password") }) else {
            throw HACError.unexpectedPage
        }
        let action = try form.attr("action")
        return LoginForm(action: action.isEmpty ? nil : action, fields: fields)
    }

    // MARK: Classwork

    static func courses(from html: String) throws -> [Course] {
        let doc = try SwiftSoup.parse(html)
        return try doc.select("div.AssignmentClass").array().enumerated().map { index, block in
            let heading = try block.select("a.sg-header-heading").first()?.text() ?? "Class \(index + 1)"
            let averageText = try block.select("span.sg-header-heading.sg-right").first()?.text() ?? ""
            var assignments: [Assignment] = []
            var categories: [GradeCategory] = []
            for table in try block.select("table.sg-asp-table").array() {
                let rows = try rowsByHeader(table)
                guard let headers = rows.first?.keys else { continue }
                if headers.contains(where: { $0.hasPrefix("Assignment") }) {
                    assignments = rows.compactMap(assignment)
                } else if headers.contains(where: { $0.contains("Weight") }) {
                    categories = rows.compactMap(category)
                }
            }
            let name = courseName(heading)
            return Course(id: "\(index)-\(name)", name: name, average: lastNumber(in: averageText),
                          assignments: assignments, categories: categories)
        }
    }

    /// "2312C - 1 AP Calculus AB" → "AP Calculus AB"
    static func courseName(_ heading: String) -> String {
        let heading = heading.trimmingCharacters(in: .whitespacesAndNewlines)
        if let match = heading.firstMatch(of: /^\S+\s*-\s*\S+\s+(.+)$/) {
            return String(match.output.1)
        }
        return heading
    }

    private static func assignment(_ row: [String: String]) -> Assignment? {
        guard let name = value(row, "Assignment"), !name.isEmpty else { return nil }
        let scoreText = value(row, "Score") ?? ""
        let score = Double(scoreText)
        let status: Assignment.Status = switch scoreText.lowercased() {
        case _ where score != nil: .graded
        case "m", "missing", "z", "msg": .missing
        case "x", "exc", "excused", "exempt", "ex": .excused
        default: .notGraded
        }
        return Assignment(
            name: name.replacingOccurrences(of: "*", with: "").trimmingCharacters(in: .whitespaces),
            category: value(row, "Category") ?? "",
            dueDate: value(row, "Date Due").flatMap(dateFormatter.date(from:)),
            score: score, total: value(row, "Total Points").flatMap(Double.init), status: status)
    }

    private static func category(_ row: [String: String]) -> GradeCategory? {
        guard let name = value(row, "Category"), !name.isEmpty, name.lowercased() != "total" else { return nil }
        let earned = row.first { $0.key.contains("Student") }.flatMap { Double($0.value) } ?? 0
        let possible = row.first { $0.key.contains("Maximum") }.flatMap { Double($0.value) } ?? 0
        let weight = row.first { $0.key.contains("Weight") && !$0.key.contains("Points") }.flatMap { Double($0.value) } ?? 0
        return GradeCategory(name: name, earned: earned, possible: possible, weight: weight)
    }

    // MARK: Transcript

    static func gpas(from html: String) throws -> [GPA] {
        let doc = try SwiftSoup.parse(html)
        var result: [GPA] = []
        for row in try doc.select("table[id*=CumGPA] tr").array() {
            let cells = try row.select("td").array().map { clean(try $0.text()) }
            guard cells.count >= 2, cells[0].contains("GPA"), let value = Double(cells[1]) else { continue }
            result.append(GPA(label: cells[0].replacingOccurrences(of: "*", with: "").trimmingCharacters(in: .whitespaces), value: value))
        }
        if result.isEmpty, let match = try doc.text().firstMatch(of: /((?:Un)?[Ww]eighted )?GPA\*?:?\s*(\d\.\d{1,4})/) {
            result.append(GPA(label: "\(match.output.1 ?? "")GPA", value: Double(match.output.2) ?? 0))
        }
        return result
    }

    // MARK: Attendance

    /// Counts the coded days on HAC's monthly calendar. Days with nothing to report have no title.
    static func attendance(from html: String) throws -> AttendanceSummary? {
        let doc = try SwiftSoup.parse(html)
        guard let calendar = try doc.select("table[id*=cldAttendance]").first() ?? doc.select("table.sg-asp-calendar").first() else {
            return nil
        }
        var summary = AttendanceSummary(month: Date.now.formatted(.dateTime.month(.wide)), absences: 0, tardies: 0, other: 0)
        for cell in try calendar.select("td[title]").array() {
            let title = try cell.attr("title").lowercased()
            if title.isEmpty { continue }
            if title.contains("tard") {
                summary.tardies += 1
            } else if title.contains("absen") {
                summary.absences += 1
            } else {
                summary.other += 1
            }
        }
        return summary
    }

    // MARK: Helpers

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "MM/dd/yyyy"
        return formatter
    }()

    /// Turns a table into one dictionary per data row, keyed by column header.
    private static func rowsByHeader(_ table: Element) throws -> [[String: String]] {
        let rows = try table.select("tr").array()
        guard let headerRow = try table.select("tr.sg-asp-table-header-row").first() ?? rows.first else { return [] }
        let headers = try headerRow.select("td, th").array().map { clean(try $0.text()) }
        return try rows.filter { $0 !== headerRow }.compactMap { row in
            let cells = try row.select("td").array().map { clean(try $0.text()) }
            guard cells.count == headers.count else { return nil }
            return Dictionary(zip(headers, cells), uniquingKeysWith: { first, _ in first })
        }
    }

    private static func value(_ row: [String: String], _ header: String) -> String? {
        row[header] ?? row.first { $0.key.hasPrefix(header) }?.value
    }

    private static func clean(_ text: String) -> String {
        text.replacingOccurrences(of: "\u{00A0}", with: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func lastNumber(in text: String) -> Double? {
        text.matches(of: /\d+(?:\.\d+)?/).last.flatMap { Double($0.output) }
    }
}

// MARK: - Keychain

struct HACCredentials: Codable {
    var username: String
    var password: String
}

/// The HAC login, saved in this iPhone's Keychain under the School Hub account that connected it.
enum HACCredentialStore {
    private static let service = "com.akuanoop.HelloiPhone.hac"

    private static func query(for accountEmail: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: accountEmail]
    }

    static func load(for accountEmail: String) -> HACCredentials? {
        var q = query(for: accountEmail)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(HACCredentials.self, from: data)
    }

    static func save(_ credentials: HACCredentials, for accountEmail: String) throws {
        delete(for: accountEmail)
        var q = query(for: accountEmail)
        q[kSecValueData as String] = try JSONEncoder().encode(credentials)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        guard SecItemAdd(q as CFDictionary, nil) == errSecSuccess else { throw HACError.storageFailed }
    }

    static func delete(for accountEmail: String) {
        SecItemDelete(query(for: accountEmail) as CFDictionary)
    }
}
