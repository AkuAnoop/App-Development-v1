import Foundation
import SwiftUI

/// One row from a class's gradebook in Home Access Center.
struct Assignment: Identifiable, Codable, Hashable {
    enum Status: String, Codable {
        case graded, missing, excused, notGraded
    }

    var id = UUID()
    var name: String
    var category: String
    var dueDate: Date?
    var score: Double?
    var total: Double?
    var status: Status

    var percent: Double? {
        guard status == .graded, let score, let total, total > 0 else { return nil }
        return score / total * 100
    }
}

/// A weighted part of a class grade, like "Major" or "Daily".
struct GradeCategory: Codable, Hashable {
    var name: String
    var earned: Double
    var possible: Double
    var weight: Double

    var percent: Double? {
        possible > 0 ? earned / possible * 100 : nil
    }
}

struct Course: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var average: Double?
    var assignments: [Assignment]
    var categories: [GradeCategory]

    var missingCount: Int {
        assignments.filter { $0.status == .missing }.count
    }

    /// Category names to offer in the What-if calculator.
    var categoryNames: [String] {
        let names = categories.isEmpty ? assignments.map(\.category) : categories.map(\.name)
        var seen = Set<String>()
        return names.filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    /// The class average recomputed from the gradebook, optionally with made-up scores added.
    /// Uses category weights when HAC provides them, otherwise total points.
    func projectedAverage(adding extra: [Assignment] = []) -> Double? {
        if !categories.isEmpty {
            var categories = categories
            for item in extra {
                guard let score = item.score, let total = item.total else { continue }
                if let index = categories.firstIndex(where: { $0.name == item.category }) {
                    categories[index].earned += score
                    categories[index].possible += total
                } else {
                    categories.append(GradeCategory(name: item.category, earned: score, possible: total, weight: 0))
                }
            }
            let counted = categories.filter { $0.possible > 0 && $0.weight > 0 }
            let totalWeight = counted.reduce(0) { $0 + $1.weight }
            if totalWeight > 0 {
                return counted.reduce(0) { $0 + $1.weight * ($1.percent ?? 0) } / totalWeight
            }
            let possible = categories.reduce(0) { $0 + $1.possible }
            return possible > 0 ? categories.reduce(0) { $0 + $1.earned } / possible * 100 : nil
        }
        let graded = (assignments + extra).filter { $0.percent != nil }
        let possible = graded.reduce(0) { $0 + ($1.total ?? 0) }
        return possible > 0 ? graded.reduce(0) { $0 + ($1.score ?? 0) } / possible * 100 : nil
    }

    /// The lowest score needed on one more assignment to reach `target`, or nil if it's out of reach.
    func scoreNeeded(for target: Double, in category: String, outOf total: Double) -> Double? {
        func average(with score: Double) -> Double {
            let item = Assignment(name: "", category: category, score: score, total: total, status: .graded)
            return projectedAverage(adding: [item]) ?? 0
        }
        guard total > 0 else { return nil }
        if average(with: 0) >= target { return 0 }
        guard average(with: total) >= target else { return nil }
        var low = 0.0, high = total
        for _ in 0..<40 {
            let mid = (low + high) / 2
            if average(with: mid) >= target { high = mid } else { low = mid }
        }
        return high
    }
}

struct GPA: Codable, Hashable {
    var label: String
    var value: Double
}

/// Attendance codes on HAC's monthly calendar for the current month.
struct AttendanceSummary: Codable, Hashable {
    var month: String
    var absences: Int
    var tardies: Int
    var other: Int
}

struct GradeReport: Codable {
    var courses: [Course]
    var gpas: [GPA]
    var attendance: AttendanceSummary?
    var fetchedAt: Date

    /// Weighted GPA when HAC shows one, since that's what Leander ISD uses for rank.
    var mainGPA: GPA? {
        gpas.first { $0.label.localizedCaseInsensitiveContains("weighted") && !$0.label.localizedCaseInsensitiveContains("unweighted") }
            ?? gpas.first
    }

    var overallAverage: Double? {
        let averages = courses.compactMap(\.average)
        return averages.isEmpty ? nil : averages.reduce(0, +) / Double(averages.count)
    }

    var missingCount: Int {
        courses.reduce(0) { $0 + $1.missingCount }
    }
}

/// Texas grading scale: 70 is passing, and there's no D.
enum GradeStyle {
    static func letter(for average: Double?) -> String {
        guard let average else { return "–" }
        switch average {
        case 90...: return "A"
        case 80..<90: return "B"
        case 70..<80: return "C"
        default: return "F"
        }
    }

    static func color(for average: Double?) -> Color {
        guard let average else { return .secondary }
        switch average {
        case 90...: return .green
        case 80..<90: return .blue
        case 70..<80: return .orange
        default: return .red
        }
    }

    static func format(_ value: Double?, digits: Int = 1) -> String {
        guard let value else { return "–" }
        return value.formatted(.number.precision(.fractionLength(0...digits)))
    }
}

extension GradeReport {
    /// Made-up grades for previews and the `-demoRole` launch argument.
    static var sample: GradeReport {
        func day(_ offset: Int) -> Date {
            Calendar.current.date(byAdding: .day, value: -offset, to: .now) ?? .now
        }
        func graded(_ name: String, _ category: String, _ score: Double, _ total: Double = 100, _ daysAgo: Int) -> Assignment {
            Assignment(name: name, category: category, dueDate: day(daysAgo), score: score, total: total, status: .graded)
        }
        return GradeReport(
            courses: [
                Course(
                    id: "0", name: "AP Biology", average: 96.4,
                    assignments: [
                        graded("Cell Structure Lab", "Daily", 98, 100, 30),
                        graded("Photosynthesis Quiz", "Daily", 92, 100, 21),
                        graded("Unit 2 Test", "Major", 97, 100, 14),
                        graded("Enzyme Lab Report", "Daily", 100, 100, 6),
                    ],
                    categories: [
                        GradeCategory(name: "Major", earned: 97, possible: 100, weight: 60),
                        GradeCategory(name: "Daily", earned: 290, possible: 300, weight: 40),
                    ]),
                Course(
                    id: "1", name: "Algebra II Honors", average: 81.3,
                    assignments: [
                        graded("Polynomials Quiz", "Daily", 74, 100, 25),
                        graded("Unit 3 Test", "Major", 82, 100, 18),
                        graded("Homework 3.4", "Daily", 90, 100, 9),
                        Assignment(name: "Homework 3.6", category: "Daily", dueDate: day(3), status: .missing),
                        Assignment(name: "Unit 4 Test", category: "Major", dueDate: day(-4), status: .notGraded),
                    ],
                    categories: [
                        GradeCategory(name: "Major", earned: 82, possible: 100, weight: 60),
                        GradeCategory(name: "Daily", earned: 164, possible: 200, weight: 40),
                    ]),
                Course(
                    id: "2", name: "English II Pre-AP", average: 91.0,
                    assignments: [
                        graded("Essay: Of Mice and Men", "Major", 89, 100, 20),
                        graded("Vocab Quiz 5", "Daily", 95, 100, 12),
                        graded("Reading Log", "Daily", 92, 100, 4),
                    ],
                    categories: [
                        GradeCategory(name: "Major", earned: 89, possible: 100, weight: 60),
                        GradeCategory(name: "Daily", earned: 187, possible: 200, weight: 40),
                    ]),
                Course(
                    id: "3", name: "World History", average: 88.7,
                    assignments: [
                        graded("Map Project", "Major", 86, 100, 16),
                        graded("Chapter 7 Quiz", "Daily", 93, 100, 8),
                    ],
                    categories: [
                        GradeCategory(name: "Major", earned: 86, possible: 100, weight: 60),
                        GradeCategory(name: "Daily", earned: 93, possible: 100, weight: 40),
                    ]),
                Course(
                    id: "4", name: "Spanish II", average: 94.2,
                    assignments: [
                        graded("Oral Presentation", "Major", 94, 100, 11),
                        graded("Verb Quiz", "Daily", 95, 100, 5),
                    ],
                    categories: []),
            ],
            gpas: [GPA(label: "Weighted GPA", value: 4.21), GPA(label: "Unweighted GPA", value: 3.74)],
            attendance: AttendanceSummary(month: Date.now.formatted(.dateTime.month(.wide)), absences: 0, tardies: 1, other: 0),
            fetchedAt: .now)
    }
}
