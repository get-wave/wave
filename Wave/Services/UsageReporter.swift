import Foundation

enum UsageFeature: String, Codable, CaseIterable {
    case dictation, aiMode, transform, autoPolish, appProfile
}

/// Everything Wave sends for one day of use: no text, no app names and no identifier.
/// `week` and `firstThisWeek` are enough to measure retention without following anyone.
struct UsageReport: Codable, Equatable {
    let version: String
    /// Whole weeks since the first dictation on this Mac.
    let week: Int
    let firstThisWeek: Bool
    var words = 0
    var features: Set<UsageFeature> = []
}

/// Counts a day's use on this Mac and sends it once that day is over. `AppState` calls it only
/// when the user has opted in and offline mode is off.
@MainActor
final class UsageReporter {
    #if DEBUG
    private static let endpoint = URL(string: "http://localhost:4321/api/ping")!
    #else
    private static let endpoint = URL(string: "https://wave.mxv.sh/api/ping")!
    #endif

    /// Reports by day. The day stays on this Mac; only the report is sent.
    private var pending: [String: UsageReport] = [:]
    private var isSending = false

    init() {
        if let data = UserDefaults.standard.data(forKey: "usageReports"),
           let decoded = try? JSONDecoder().decode([String: UsageReport].self, from: data) {
            pending = decoded
        }
    }

    func record(words: Int, features: Set<UsageFeature>, firstUse: Date, now: Date = Date()) {
        let day = UsageStats.dayKey(for: now)
        var report = pending[day] ?? newReport(firstUse: firstUse, now: now)
        report.words += words
        report.features.formUnion(features)
        pending[day] = report
        // Days that couldn't be sent for a week are dropped.
        for old in pending.keys.sorted().dropLast(7) { pending[old] = nil }
        save()
    }

    func sendFinishedDays(now: Date = Date()) async {
        guard !isSending else { return }
        isSending = true
        defer { isSending = false }
        let today = UsageStats.dayKey(for: now)
        for day in pending.keys.sorted() where day < today {
            guard let report = pending[day], await send(report) else { return }
            pending[day] = nil
            save()
        }
    }

    func clear() {
        // The week's first report was never sent, so the next one should count as first.
        if pending.values.contains(where: \.firstThisWeek) {
            UserDefaults.standard.removeObject(forKey: "usageLastReportedWeek")
        }
        pending = [:]
        save()
    }

    private func newReport(firstUse: Date, now: Date) -> UsageReport {
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: firstUse), to: calendar.startOfDay(for: now)).day ?? 0
        let week = max(0, days / 7)
        let lastWeek = UserDefaults.standard.object(forKey: "usageLastReportedWeek") as? Int
        UserDefaults.standard.set(week, forKey: "usageLastReportedWeek")
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        return UsageReport(version: version, week: week, firstThisWeek: week != lastWeek)
    }

    private func send(_ report: UsageReport) async -> Bool {
        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 10
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONEncoder().encode(report)
        guard let (_, response) = try? await URLSession(configuration: .ephemeral).data(for: request) else { return false }
        return (response as? HTTPURLResponse)?.statusCode == 204
    }

    private func save() {
        if let data = try? JSONEncoder().encode(pending) {
            UserDefaults.standard.set(data, forKey: "usageReports")
        }
    }
}
