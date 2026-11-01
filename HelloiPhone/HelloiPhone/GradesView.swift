import Charts
import LocalAuthentication
import SwiftUI

/// The Grades tab: GPA, class averages, missing work and attendance from Home Access Center.
struct GradesView: View {
    @Environment(AppModel.self) private var model
    @State private var isConnecting = false

    private var grades: GradesStore { model.grades }

    var body: some View {
        NavigationStack {
            Group {
                if !grades.isConnected {
                    ConnectPrompt { isConnecting = true }
                } else if model.lockGrades && !grades.isUnlocked {
                    LockedGradesView()
                } else {
                    content
                }
            }
            .background(Backdrop())
            .navigationTitle("Grades")
            .navigationDestination(for: Course.self) { CourseDetailView(course: $0) }
            .sheet(isPresented: $isConnecting) { ConnectHACView() }
        }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let error = grades.lastError {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline)
                        .foregroundStyle(.orange)
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .card()
                }
                if let report = grades.report {
                    SummaryHero(report: report)
                    if let insight = grades.insight {
                        InsightCard(insight: insight)
                    }
                    Text("Classes")
                        .font(.title3.bold())
                        .accessibilityAddTraits(.isHeader)
                    if report.courses.isEmpty {
                        NoteCard(text: "No classes are posted for this grading period yet.")
                    }
                    VStack(spacing: 10) {
                        ForEach(report.courses) { course in
                            NavigationLink(value: course) { CourseRow(course: course) }
                                .buttonStyle(.plain)
                        }
                    }
                    Text("Updated \(report.fetchedAt, format: .relative(presentation: .named)) from Home Access Center. Pull down to refresh.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ProgressView("Getting your grades…")
                        .frame(maxWidth: .infinity)
                        .padding(.top, 80)
                }
            }
            .padding()
        }
        .refreshable { await grades.refresh() }
        .task { await grades.refreshIfStale() }
        .sensoryFeedback(.success, trigger: grades.report?.fetchedAt)
    }
}

// MARK: - Summary

private struct SummaryHero: View {
    let report: GradeReport

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    if let gpa = report.mainGPA {
                        Text(gpa.label)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(GradeStyle.format(gpa.value, digits: 2))
                            .font(.system(size: 52, weight: .bold, design: .rounded))
                            .contentTransition(.numericText())
                    } else {
                        Text("Average across classes")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(GradeStyle.format(report.overallAverage))
                            .font(.system(size: 52, weight: .bold, design: .rounded))
                            .contentTransition(.numericText())
                    }
                }
                Spacer()
                GradeRing(average: report.overallAverage, size: 76)
            }
            Divider()
            HStack {
                Stat(value: GradeStyle.format(report.overallAverage), label: "Average")
                Stat(value: "\(report.missingCount)", label: "Missing",
                     color: report.missingCount > 0 ? .red : nil)
                if let attendance = report.attendance {
                    Stat(value: "\(attendance.absences)", label: "Absences",
                         color: attendance.absences > 0 ? .orange : nil)
                    Stat(value: "\(attendance.tardies)", label: "Tardies",
                         color: attendance.tardies > 0 ? .orange : nil)
                }
            }
            if let attendance = report.attendance {
                Text("Attendance shown for \(attendance.month).")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(20)
        .card(cornerRadius: 28)
    }

    private struct Stat: View {
        let value: String
        let label: String
        var color: Color?

        var body: some View {
            VStack(spacing: 2) {
                Text(value)
                    .font(.title3.bold().monospacedDigit())
                    .foregroundStyle(color ?? .primary)
                Text(label)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
        }
    }
}

/// A ring that fills to the average, with the letter grade in the middle.
struct GradeRing: View {
    let average: Double?
    var size: CGFloat = 44

    var body: some View {
        let color = GradeStyle.color(for: average)
        ZStack {
            Circle().stroke(color.opacity(0.2), lineWidth: size / 9)
            Circle()
                .trim(from: 0, to: min(max((average ?? 0) / 100, 0), 1))
                .stroke(color, style: StrokeStyle(lineWidth: size / 9, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(GradeStyle.letter(for: average))
                .font(.system(size: size * 0.38, weight: .bold, design: .rounded))
                .foregroundStyle(color)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private struct InsightCard: View {
    let insight: GradesStore.Insight

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(insight.isAppleIntelligence ? "Summary · Apple Intelligence" : "Summary",
                  systemImage: insight.isAppleIntelligence ? "apple.intelligence" : "sparkles")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tint)
            Text(insight.text)
                .font(.subheadline)
                .contentTransition(.opacity)
                .animation(.default, value: insight)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

private struct CourseRow: View {
    let course: Course

    var body: some View {
        HStack(spacing: 14) {
            GradeRing(average: course.average)
            VStack(alignment: .leading, spacing: 4) {
                Text(course.name)
                    .font(.body.weight(.semibold))
                    .multilineTextAlignment(.leading)
                if course.missingCount > 0 {
                    Label("\(course.missingCount) missing", systemImage: "exclamationmark.circle.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.red)
                }
            }
            Spacer(minLength: 0)
            Text(GradeStyle.format(course.average))
                .font(.title3.bold().monospacedDigit())
                .foregroundStyle(GradeStyle.color(for: course.average))
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding()
        .contentShape(Rectangle())
        .card()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(course.name), \(GradeStyle.format(course.average))\(course.missingCount > 0 ? ", \(course.missingCount) missing" : "")")
    }
}

// MARK: - Class detail

struct CourseDetailView: View {
    let course: Course
    @State private var isCalculating = false

    private var scored: [Assignment] {
        course.assignments
            .filter { $0.percent != nil }
            .sorted { ($0.dueDate ?? .distantPast) < ($1.dueDate ?? .distantPast) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    VStack(alignment: .leading) {
                        Text("Class average")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Text(GradeStyle.format(course.average, digits: 2))
                            .font(.system(size: 44, weight: .bold, design: .rounded))
                            .foregroundStyle(GradeStyle.color(for: course.average))
                    }
                    Spacer()
                    GradeRing(average: course.average, size: 68)
                }
                .padding(20)
                .card(cornerRadius: 28)

                Button {
                    isCalculating = true
                } label: {
                    Label("What do I need?", systemImage: "function")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)

                if scored.count >= 2 {
                    section("Scores") {
                        Chart {
                            ForEach(scored) { item in
                                BarMark(x: .value("Assignment", item.name), y: .value("Score", item.percent ?? 0))
                                    .foregroundStyle(GradeStyle.color(for: item.percent).gradient)
                                    .cornerRadius(4)
                            }
                            if let average = course.average {
                                RuleMark(y: .value("Average", average))
                                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                                    .foregroundStyle(.secondary)
                                    .annotation(position: .top, alignment: .leading) {
                                        Text("Average").font(.caption2).foregroundStyle(.secondary)
                                    }
                            }
                        }
                        .chartXAxis(.hidden)
                        .chartYScale(domain: 0...max(100, scored.compactMap(\.percent).max() ?? 100))
                        .frame(height: 180)
                        .padding()
                        .card()
                    }
                }

                if !course.categories.isEmpty {
                    section("Categories") {
                        VStack(spacing: 14) {
                            ForEach(course.categories, id: \.name) { category in
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(category.name).font(.subheadline.weight(.semibold))
                                        if category.weight > 0 {
                                            Text("\(GradeStyle.format(category.weight, digits: 0))% of grade")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        Text(category.percent.map { "\(GradeStyle.format($0))%" } ?? "–")
                                            .font(.subheadline.bold().monospacedDigit())
                                            .foregroundStyle(GradeStyle.color(for: category.percent))
                                    }
                                    ProgressView(value: min((category.percent ?? 0) / 100, 1))
                                        .tint(GradeStyle.color(for: category.percent))
                                }
                            }
                        }
                        .padding()
                        .card()
                    }
                }

                section("Assignments") {
                    if course.assignments.isEmpty {
                        NoteCard(text: "No assignments posted yet.")
                    } else {
                        VStack(spacing: 0) {
                            ForEach(course.assignments.sorted { ($0.dueDate ?? .distantPast) > ($1.dueDate ?? .distantPast) }) { item in
                                AssignmentRow(assignment: item)
                                    .padding(.vertical, 10)
                                Divider()
                            }
                        }
                        .padding(.horizontal)
                        .card()
                    }
                }
            }
            .padding()
        }
        .background(Backdrop())
        .navigationTitle(course.name)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $isCalculating) {
            WhatIfView(course: course)
                .presentationDetents([.medium, .large])
        }
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
            content()
        }
    }
}

private struct AssignmentRow: View {
    let assignment: Assignment

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(assignment.name)
                    .font(.subheadline.weight(.semibold))
                Text([assignment.category, assignment.dueDate?.formatted(.dateTime.month(.abbreviated).day())]
                    .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            switch assignment.status {
            case .graded:
                VStack(alignment: .trailing, spacing: 2) {
                    Text(GradeStyle.format(assignment.percent))
                        .font(.subheadline.bold().monospacedDigit())
                        .foregroundStyle(GradeStyle.color(for: assignment.percent))
                    if let score = assignment.score, let total = assignment.total, total != 100 {
                        Text("\(GradeStyle.format(score))/\(GradeStyle.format(total))")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            case .missing:
                Badge(text: "Missing", color: .red)
            case .excused:
                Badge(text: "Excused", color: .secondary)
            case .notGraded:
                Text("Not graded").font(.caption).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private struct Badge: View {
        let text: String
        let color: Color

        var body: some View {
            Text(text)
                .font(.caption.weight(.bold))
                .foregroundStyle(color)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(color.opacity(0.15), in: Capsule())
        }
    }
}

// MARK: - Calculator

/// Answers "what do I need on the next one?" and "what if I get this score?" for a class.
struct WhatIfView: View {
    private enum Mode: String, CaseIterable {
        case need = "What do I need?"
        case whatIf = "What if…"
    }

    let course: Course
    @Environment(\.dismiss) private var dismiss
    @State private var mode = Mode.need
    @State private var category = ""
    @State private var total = 100.0
    @State private var target = 90.0
    @State private var score = 90.0

    var body: some View {
        NavigationStack {
            Form {
                Picker("Mode", selection: $mode) {
                    ForEach(Mode.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                Section("Next assignment") {
                    if !course.categoryNames.isEmpty {
                        Picker("Category", selection: $category) {
                            ForEach(course.categoryNames, id: \.self) { Text($0).tag($0) }
                        }
                    }
                    LabeledContent("Out of") {
                        TextField("Points", value: $total, format: .number)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                    if mode == .whatIf {
                        LabeledContent("My score") {
                            TextField("Score", value: $score, format: .number)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                        }
                    } else {
                        Picker("I want at least", selection: $target) {
                            Text("A (90)").tag(90.0)
                            Text("B (80)").tag(80.0)
                            Text("Passing (70)").tag(70.0)
                        }
                    }
                }

                Section {
                    result
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                } footer: {
                    Text("Estimated from the grades and category weights in Home Access Center. Your teacher's gradebook is the final word.")
                }
            }
            .navigationTitle(course.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear { category = course.categoryNames.first(where: { $0.localizedCaseInsensitiveContains("major") }) ?? course.categoryNames.first ?? "" }
            .sensoryFeedback(.selection, trigger: target)
        }
    }

    @ViewBuilder
    private var result: some View {
        let current = course.projectedAverage()
        switch mode {
        case .need:
            if let needed = course.scoreNeeded(for: target, in: category, outOf: total) {
                VStack(spacing: 4) {
                    Text(needed == 0 ? "You're already there" : "You need")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if needed > 0 {
                        Text("\(GradeStyle.format(needed.rounded(.up), digits: 0)) / \(GradeStyle.format(total, digits: 0))")
                            .font(.system(size: 40, weight: .bold, design: .rounded))
                            .foregroundStyle(GradeStyle.color(for: target))
                            .contentTransition(.numericText())
                    }
                    Text("to keep at least \(GradeStyle.format(target, digits: 0)) in this class.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } else {
                VStack(spacing: 4) {
                    Image(systemName: "arrow.up.forward.circle")
                        .font(.largeTitle)
                        .foregroundStyle(.orange)
                    Text("Even a perfect score won't reach \(GradeStyle.format(target, digits: 0)) with one assignment.")
                        .multilineTextAlignment(.center)
                    Text("Try a bigger assignment, or ask your teacher about missing work.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
        case .whatIf:
            let item = Assignment(name: "", category: category, score: score, total: total, status: .graded)
            let projected = course.projectedAverage(adding: [item])
            HStack(spacing: 24) {
                VStack {
                    Text("Now").font(.caption).foregroundStyle(.secondary)
                    Text(GradeStyle.format(current)).font(.title.bold().monospacedDigit())
                }
                Image(systemName: "arrow.right").foregroundStyle(.secondary)
                VStack {
                    Text("Would be").font(.caption).foregroundStyle(.secondary)
                    Text(GradeStyle.format(projected))
                        .font(.title.bold().monospacedDigit())
                        .foregroundStyle(GradeStyle.color(for: projected))
                        .contentTransition(.numericText())
                }
                if let current, let projected {
                    let change = projected - current
                    Text("\(change >= 0 ? "+" : "")\(GradeStyle.format(change))")
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(change >= 0 ? .green : .red)
                }
            }
        }
    }
}

// MARK: - Connecting

private struct ConnectPrompt: View {
    let connect: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Image(systemName: "chart.bar.doc.horizontal.fill")
                    .font(.system(size: 60))
                    .foregroundStyle(.tint)
                    .padding(.top, 40)
                Text("See your grades here")
                    .font(.title.bold())
                Text("Connect Home Access Center once. Then GPA, class averages, missing work and attendance show up every time you open School Hub.")
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                Button(action: connect) {
                    Text("Connect Home Access Center")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                PrivacyPoints()
            }
            .padding(24)
        }
    }
}

/// Short promises about where the HAC login goes, shown wherever someone is asked for it.
struct PrivacyPoints: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Your HAC login is saved only in this iPhone's Keychain.", systemImage: "lock.fill")
            Label("School Hub talks straight to Leander ISD's HAC. No other server sees your grades.", systemImage: "building.columns.fill")
            Label("Disconnect any time in the You tab.", systemImage: "xmark.circle")
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ConnectHACView: View {
    private enum Field: Hashable { case username, password }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var username = ""
    @State private var password = ""
    @State private var errorMessage: String?
    @State private var isWorking = false
    @FocusState private var focus: Field?
    var onConnected: () -> Void = {}

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("HAC username", text: $username)
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .username)
                        .submitLabel(.next)
                        .onSubmit { focus = .password }
                    SecureField("HAC password", text: $password)
                        .textContentType(.password)
                        .focused($focus, equals: .password)
                        .submitLabel(.go)
                        .onSubmit(connect)
                } header: {
                    Text("Home Access Center login")
                } footer: {
                    Text(model.role == .parent
                         ? "Use the parent login from the district. With more than one child, School Hub shows the student HAC opens to first."
                         : "Use the same username and password you use for HAC on the web.")
                }

                if let errorMessage {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    Button(action: connect) {
                        HStack {
                            Spacer()
                            if isWorking {
                                ProgressView()
                                Text("Checking with HAC…").padding(.leading, 6)
                            } else {
                                Text("Connect").bold()
                            }
                            Spacer()
                        }
                    }
                    .disabled(isWorking || username.isEmpty || password.isEmpty)
                }

                Section {
                    PrivacyPoints()
                    if let hac = Catalog.resource(id: "hachelp") {
                        OfficialLink(url: hac.url) {
                            Label("Don't have a HAC login?", systemImage: "questionmark.circle")
                        }
                    }
                }
            }
            .navigationTitle("Connect HAC")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .interactiveDismissDisabled(isWorking)
            .onAppear { focus = .username }
            .sensoryFeedback(.error, trigger: errorMessage) { $1 != nil }
        }
    }

    private func connect() {
        guard !username.isEmpty, !password.isEmpty, !isWorking else { return }
        focus = nil
        errorMessage = nil
        isWorking = true
        Task {
            do {
                try await model.grades.connect(username: username, password: password)
                isWorking = false
                dismiss()
                onConnected()
            } catch {
                isWorking = false
                errorMessage = error.localizedDescription
            }
        }
    }
}

// MARK: - Face ID lock

enum DeviceLock {
    static var isAvailable: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }

    static func unlock(reason: String) async -> Bool {
        // Without a passcode there's nothing to check against, so don't lock people out.
        guard isAvailable else { return true }
        return (try? await LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) ?? false
    }
}

private struct LockedGradesView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.fill")
                .font(.system(size: 48))
                .foregroundStyle(.tint)
            Text("Grades are locked")
                .font(.title2.bold())
            Button {
                Task { await unlock() }
            } label: {
                Label("Unlock with Face ID", systemImage: "faceid")
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { await unlock() }
    }

    private func unlock() async {
        if await DeviceLock.unlock(reason: "Unlock your grades") {
            model.grades.isUnlocked = true
        }
    }
}

// MARK: - Home snapshot

/// The first thing on Home: today's grade picture, or an invitation to connect HAC.
struct GradesSnapshotCard: View {
    @Environment(AppModel.self) private var model
    @State private var isConnecting = false

    var body: some View {
        let grades = model.grades
        Button {
            if grades.isConnected {
                model.selectedTab = .grades
            } else {
                isConnecting = true
            }
        } label: {
            Group {
                if !grades.isConnected {
                    HStack(spacing: 14) {
                        Image(systemName: "chart.bar.doc.horizontal.fill")
                            .font(.title)
                            .foregroundStyle(.tint)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("See grades in School Hub").font(.headline)
                            Text("Connect Home Access Center once.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                    }
                } else if model.lockGrades && !grades.isUnlocked {
                    Label("Grades are locked. Tap to open.", systemImage: "lock.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else if let report = grades.report {
                    HStack(spacing: 16) {
                        GradeRing(average: report.overallAverage, size: 58)
                        VStack(alignment: .leading, spacing: 4) {
                            if let gpa = report.mainGPA {
                                Text("\(GradeStyle.format(gpa.value, digits: 2)) \(gpa.label)")
                                    .font(.title3.bold())
                            } else {
                                Text("\(GradeStyle.format(report.overallAverage)) average")
                                    .font(.title3.bold())
                            }
                            Text(details(report))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                    }
                } else {
                    HStack {
                        ProgressView()
                        Text("Getting your grades…").foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding()
            .contentShape(Rectangle())
            .card(cornerRadius: 24)
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $isConnecting) { ConnectHACView() }
        .task { await grades.refreshIfStale() }
    }

    private func details(_ report: GradeReport) -> String {
        var parts = ["\(report.courses.count) classes"]
        parts.append(report.missingCount == 0 ? "nothing missing" : "\(report.missingCount) missing")
        if let attendance = report.attendance {
            parts.append(attendance.absences == 1 ? "1 absence" : "\(attendance.absences) absences")
        }
        return parts.joined(separator: " · ")
    }
}
