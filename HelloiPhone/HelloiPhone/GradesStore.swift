import CryptoKit
import Foundation
import Observation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Grades from Home Access Center for the signed-in School Hub account.
/// The last report is cached on this iPhone so grades show instantly, then refreshed in the background.
@MainActor
@Observable
final class GradesStore {
    struct Insight: Equatable {
        var text: String
        var isAppleIntelligence: Bool
    }

    private(set) var report: GradeReport?
    private(set) var isConnected = false
    private(set) var isRefreshing = false
    private(set) var lastError: String?
    private(set) var insight: Insight?
    /// Whether Face ID has been passed since the app last went to the background.
    var isUnlocked = false

    private var accountEmail: String?
    private var isSample = false
    private var insightTask: Task<Void, Never>?

    func attach(to email: String?) {
        accountEmail = email
        isSample = false
        isUnlocked = false
        lastError = nil
        report = nil
        insight = nil
        isConnected = email.flatMap(HACCredentialStore.load(for:)) != nil
        if isConnected, let cached = loadCache() {
            report = cached
            updateInsight()
        }
    }

    func useSample() {
        isSample = true
        isConnected = true
        apply(.sample)
    }

    /// Checks the login with HAC before saving it, so a typo never gets stored.
    func connect(username: String, password: String) async throws {
        guard let accountEmail else { return }
        let credentials = HACCredentials(username: username.trimmingCharacters(in: .whitespaces), password: password)
        let report = try await HACClient(credentials: credentials).fetchReport()
        try HACCredentialStore.save(credentials, for: accountEmail)
        isConnected = true
        isUnlocked = true
        lastError = nil
        apply(report)
    }

    func refresh() async {
        guard !isRefreshing, !isSample, let accountEmail,
              let credentials = HACCredentialStore.load(for: accountEmail)
        else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            apply(try await HACClient(credentials: credentials).fetchReport())
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
    }

    /// Refreshes when there's nothing cached or the cache is more than 15 minutes old.
    func refreshIfStale() async {
        guard let fetchedAt = report?.fetchedAt, fetchedAt.timeIntervalSinceNow > -15 * 60 else {
            await refresh()
            return
        }
    }

    /// Forgets the HAC login and cached grades on this iPhone.
    func disconnect() {
        if let accountEmail { HACCredentialStore.delete(for: accountEmail) }
        if let cacheURL { try? FileManager.default.removeItem(at: cacheURL) }
        insightTask?.cancel()
        isSample = false
        isConnected = false
        report = nil
        insight = nil
        lastError = nil
    }

    private func apply(_ report: GradeReport) {
        self.report = report
        if !isSample { saveCache(report) }
        updateInsight()
    }

    // MARK: Insight

    private func updateInsight() {
        insightTask?.cancel()
        guard let report else { insight = nil; return }
        insight = Insight(text: GradeInsights.summary(of: report), isAppleIntelligence: false)
        insightTask = Task {
            if let text = await GradeInsights.appleIntelligenceSummary(of: report), !Task.isCancelled {
                insight = Insight(text: text, isAppleIntelligence: true)
            }
        }
    }

    // MARK: Cache

    private var cacheURL: URL? {
        accountEmail.map { email in
            let hash = SHA256.hash(data: Data(email.utf8)).map { String(format: "%02x", $0) }.joined()
            return URL.applicationSupportDirectory.appending(path: "grades-\(hash.prefix(16)).json")
        }
    }

    private func loadCache() -> GradeReport? {
        cacheURL
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? JSONDecoder().decode(GradeReport.self, from: $0) }
    }

    private func saveCache(_ report: GradeReport) {
        guard let cacheURL, let data = try? JSONEncoder().encode(report) else { return }
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        try? data.write(to: cacheURL, options: [.atomic, .completeFileProtection])
    }
}

/// A short, plain-language read of a report card.
enum GradeInsights {
    static func summary(of report: GradeReport) -> String {
        let graded = report.courses.filter { $0.average != nil }
        guard let best = graded.max(by: { $0.average! < $1.average! }),
              let lowest = graded.min(by: { $0.average! < $1.average! })
        else { return "No grades are posted yet for this grading period." }

        var sentences = ["Strongest class: \(best.name) at \(GradeStyle.format(best.average))."]
        if lowest.id != best.id {
            var line = "\(lowest.name) needs the most attention at \(GradeStyle.format(lowest.average))"
            if let weak = lowest.categories.filter({ $0.percent != nil }).min(by: { $0.percent! < $1.percent! }),
               let percent = weak.percent, percent < (lowest.average ?? 100) {
                line += ", mostly from \(weak.name) (\(GradeStyle.format(percent, digits: 0))%)"
            }
            sentences.append(line + ".")
        }
        if let course = report.courses.first(where: { $0.missingCount > 0 }) {
            let total = report.missingCount
            sentences.append(total == 1
                ? "Turn in the missing assignment in \(course.name)."
                : "You have \(total) missing assignments, starting with \(course.name).")
        }
        return sentences.joined(separator: " ")
    }

    /// Rewrites the summary with the on-device model when Apple Intelligence is turned on. Nothing leaves the iPhone.
    static func appleIntelligenceSummary(of report: GradeReport) async -> String? {
        #if canImport(FoundationModels)
        guard case .available = SystemLanguageModel.default.availability, !report.courses.isEmpty else { return nil }
        var facts = report.courses.map { course in
            var line = "- \(course.name): average \(GradeStyle.format(course.average))"
            if course.missingCount > 0 { line += ", \(course.missingCount) missing" }
            let categories = course.categories.compactMap { c in c.percent.map { "\(c.name) \(GradeStyle.format($0, digits: 0))%" } }
            if !categories.isEmpty { line += " (\(categories.joined(separator: ", ")))" }
            return line
        }
        if let gpa = report.mainGPA { facts.insert("\(gpa.label): \(GradeStyle.format(gpa.value, digits: 2))", at: 0) }
        if let a = report.attendance { facts.append("\(a.month): \(a.absences) absences, \(a.tardies) tardies") }

        let session = LanguageModelSession(instructions: """
            You are an encouraging school assistant for a Texas student and their family. \
            In two short sentences (under 45 words total), sum up these grades and give the single most useful next step. \
            Grades are out of 100; 90+ is an A and below 70 is failing. Use only the facts given. No markdown, no emoji.
            """)
        do {
            let text = try await session.respond(to: facts.joined(separator: "\n")).content
            return text.trimmingCharacters(in: .whitespacesAndNewlines)
        } catch {
            return nil
        }
        #else
        return nil
        #endif
    }
}
