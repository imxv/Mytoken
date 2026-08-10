import Foundation

struct HistoryPoint: Codable, Equatable, Identifiable {
    let date: String
    let day: Int
    let used: Double
    let quota: Double
    let userId: String?
    let recordedAt: Date?

    var id: String { "\(userId ?? "legacy"):\(date)" }

    init(
        date: String,
        day: Int,
        used: Double,
        quota: Double,
        userId: String? = nil,
        recordedAt: Date? = nil
    ) {
        self.date = date
        self.day = day
        self.used = used
        self.quota = quota
        self.userId = userId
        self.recordedAt = recordedAt
    }

    var monthKey: String {
        let parts = date.split(separator: "-")
        guard parts.count >= 2 else { return date }
        return "\(parts[0])-\(parts[1])"
    }

    var elapsedMonthDays: Double {
        guard let recordedAt else { return Double(day) }

        let calendar = Calendar.autoupdatingCurrent
        let start = calendar.startOfDay(for: recordedAt)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else {
            return Double(day)
        }
        let duration = end.timeIntervalSince(start)
        guard duration > 0 else { return Double(day) }

        let fraction = recordedAt.timeIntervalSince(start) / duration
        return Double(max(0, day - 1)) + min(1, max(0, fraction))
    }
}

final class HistoryStore {
    private let fileURL: URL
    private let maxPoints = 120
    private(set) var points: [HistoryPoint] = []
    private var persistTask: Task<Void, Never>?

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        let folder = base.appendingPathComponent("MytokenBar", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        fileURL = folder.appendingPathComponent("history.json")
        load()
    }

    deinit {
        persistTask?.cancel()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([HistoryPoint].self, from: data) else { return }
        points = decoded.sorted { $0.date < $1.date }
    }

    private func persist() {
        persistTask?.cancel()
        let snapshot = points
        let url = fileURL
        persistTask = Task.detached(priority: .utility) {
            guard let data = try? JSONEncoder().encode(snapshot) else { return }
            try? data.write(to: url, options: .atomic)
        }
    }

    func record(_ dashboard: Dashboard) {
        migrateLegacyPoints(to: dashboard.userId)

        let point = HistoryPoint(
            date: dashboard.currentDate,
            day: dashboard.dayOfMonth,
            used: dashboard.creditUsed,
            quota: dashboard.monthlyQuotaCredit,
            userId: dashboard.userId,
            recordedAt: Date()
        )
        if let index = points.firstIndex(where: {
            $0.userId == dashboard.userId && $0.date == point.date
        }) {
            points[index] = point
        } else {
            points.append(point)
            points.sort { $0.date < $1.date }
        }
        if points.count > maxPoints {
            points.removeFirst(points.count - maxPoints)
        }
        persist()
    }

    func series(for dashboard: Dashboard) -> [HistoryPoint] {
        points.filter { point in
            point.userId == dashboard.userId
                && point.monthKey == dashboard.monthKey
                && point.date <= dashboard.currentDate
                && (1...max(1, dashboard.currentMonthTotalDays)).contains(point.day)
                && point.used.isFinite
                && point.used >= 0
                && point.quota.isFinite
                && point.quota > 0
        }
        .sorted { $0.elapsedMonthDays < $1.elapsedMonthDays }
    }

    private func migrateLegacyPoints(to userId: String) {
        guard points.contains(where: { $0.userId == nil }) else { return }
        points = points.map { point in
            guard point.userId == nil else { return point }
            return HistoryPoint(
                date: point.date,
                day: point.day,
                used: point.used,
                quota: point.quota,
                userId: userId,
                recordedAt: point.recordedAt
            )
        }
    }
}
