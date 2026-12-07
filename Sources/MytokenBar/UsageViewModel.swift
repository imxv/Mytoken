import Foundation
import Combine

@MainActor
final class UsageViewModel: ObservableObject {
    @Published private(set) var dashboard: Dashboard?
    @Published private(set) var lastError: String?
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var series: [HistoryPoint] = []
    @Published private(set) var isRefreshing = false

    private let history = HistoryStore()
    private var inFlight: Task<Void, Never>?

    init() {}

    init(preview dashboard: Dashboard?, series: [HistoryPoint], error: String? = nil) {
        self.dashboard = dashboard
        self.series = series
        self.lastError = error
        self.lastUpdated = dashboard == nil ? nil : Date()
    }

    var level: UsageLevel? {
        dashboard.map { UsageLevel.from(availableRatio: $0.availableRatio) }
    }

    var hasLoadedOnce: Bool { dashboard != nil }

    func refresh(minimumInterval: TimeInterval = 0) {
        if let last = lastUpdated, minimumInterval > 0,
           Date().timeIntervalSince(last) < minimumInterval {
            return
        }
        guard inFlight == nil else { return }

        isRefreshing = true
        inFlight = Task { [weak self] in
            do {
                let dashboard = try await UsageAPI.fetch()
                guard let self else { return }
                self.history.record(dashboard)
                self.series = self.history.series(for: dashboard)
                self.dashboard = dashboard
                self.lastError = nil
                self.lastUpdated = Date()
            } catch {
                guard let self else { return }
                self.lastError = (error as? UsageError)?.errorDescription ?? error.localizedDescription
            }
            self?.isRefreshing = false
            self?.inFlight = nil
        }
    }
}
