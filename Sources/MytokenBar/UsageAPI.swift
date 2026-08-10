import Foundation

struct Dashboard: Codable, Equatable {
    let userId: String
    let monthlyQuotaCredit: Double
    let monthlyTotalCredit: Double
    let creditUsed: Double
    let creditAvailable: Double
    let availableRatio: Double
    let usedRatio: Double
    let currentDate: String
    let currentMonthTotalDays: Int
    var lastMonthSamePeriodDate: String?
    var lastMonthTotalDays: Int?
    var lastMonthQuotaCredit: Double?
    var lastMonthSamePeriodCreditUsed: Double?
    var lastMonthSamePeriodUsedRatio: Double?
    var showLastMonthComparison: Bool?
}

extension Dashboard {
    var isCurrentDate: Bool {
        let parts = currentDate.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return false }

        let current = Calendar.autoupdatingCurrent.dateComponents([.year, .month, .day], from: Date())
        return current.year == parts[0] && current.month == parts[1] && current.day == parts[2]
    }

    var dayOfMonth: Int {
        let parts = currentDate.split(separator: "-")
        guard parts.count == 3, let day = Int(parts[2]) else { return 1 }
        return day
    }

    var monthKey: String {
        let parts = currentDate.split(separator: "-")
        guard parts.count >= 2 else { return currentDate }
        return "\(parts[0])-\(parts[1])"
    }

    var elapsedMonthDays: Double {
        let totalDays = max(1, currentMonthTotalDays)
        let boundedDay = min(totalDays, max(1, dayOfMonth))
        guard isCurrentDate else {
            return Double(boundedDay)
        }

        let now = Date()
        let calendar = Calendar.autoupdatingCurrent
        let start = calendar.startOfDay(for: now)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else {
            return Double(boundedDay)
        }
        let duration = end.timeIntervalSince(start)
        guard duration > 0 else { return Double(boundedDay) }

        let fraction = min(1, max(0, now.timeIntervalSince(start) / duration))
        return Double(boundedDay - 1) + fraction
    }

    var monthProgress: Double {
        guard currentMonthTotalDays > 0 else { return 0 }
        return min(1, elapsedMonthDays / Double(currentMonthTotalDays))
    }

    var paceDelta: Double {
        usedRatio / 100 - monthProgress
    }

    var projectedMonthEnd: Double {
        guard elapsedMonthDays > 0 else { return creditUsed }
        return creditUsed / elapsedMonthDays * Double(currentMonthTotalDays)
    }

    var lastMonthDelta: Double? {
        guard showLastMonthComparison == true, let last = lastMonthSamePeriodUsedRatio else { return nil }
        return usedRatio - last
    }
}

enum UsageLevel {
    case healthy
    case warning
    case critical

    static func from(availableRatio: Double) -> UsageLevel {
        if availableRatio < 20 { return .critical }
        if availableRatio < 50 { return .warning }
        return .healthy
    }
}

struct Credentials {
    let token: String
    let userName: String
}

enum UsageError: LocalizedError, Equatable {
    case notLoggedIn
    case http(Int)
    case server(String)
    case malformed
    case offline(String)

    var errorDescription: String? {
        switch self {
        case .notLoggedIn:
            return "未找到登录凭证，请先在终端运行 codeflicker 完成登录"
        case .http(let code):
            return code == 401 || code == 403
                ? "登录已过期，请重新运行 codeflicker 登录"
                : "服务返回异常 (HTTP \(code))"
        case .server(let message):
            return message
        case .malformed:
            return "返回数据格式无法解析"
        case .offline(let detail):
            return "无法连接内网服务，请确认已连接公司网络\n\(detail)"
        }
    }
}

enum UsageAPI {
    static let endpoint = URL(string: "https://takumi.corp.kuaishou.com/rest/codeflicker/credit-dashboard")!
    static let usagePage = URL(string: "https://mytoken.corp.kuaishou.com/usage")!

    private static let tokenFiles = [".codeflicker/ai-token.json", ".takumi/ai-token.json"]

    private struct TokenFile: Decodable {
        struct UserInfo: Decodable {
            struct UserName: Decodable {
                let userName: String?
            }
            let token: String?
            let userName: UserName?
        }
        let userInfo: UserInfo?
    }

    private struct Envelope: Decodable {
        let success: Bool?
        let message: String?
        let data: Dashboard?
    }

    static func loadCredentials() -> Credentials? {
        let home = FileManager.default.homeDirectoryForCurrentUser
        for relative in tokenFiles {
            let url = home.appendingPathComponent(relative)
            guard let raw = try? Data(contentsOf: url),
                  let parsed = try? JSONDecoder().decode(TokenFile.self, from: raw),
                  let token = parsed.userInfo?.token, !token.isEmpty else { continue }
            let user = parsed.userInfo?.userName?.userName ?? "takumi"
            return Credentials(token: token, userName: user)
        }
        return nil
    }

    static func fetch() async throws -> Dashboard {
        guard let cred = loadCredentials() else { throw UsageError.notLoggedIn }

        var request = URLRequest(url: endpoint)
        request.httpMethod = "GET"
        request.timeoutInterval = 15
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("Bearer \(cred.token)", forHTTPHeaderField: "Authorization")
        request.setValue(cred.token, forHTTPHeaderField: "x-takumi-token")
        request.setValue(cred.userName, forHTTPHeaderField: "x-takumi-userName")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw UsageError.offline((error as NSError).localizedDescription)
        }

        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw UsageError.http(http.statusCode)
        }

        guard let envelope = try? JSONDecoder().decode(Envelope.self, from: data) else {
            throw UsageError.malformed
        }
        guard let dashboard = envelope.data else {
            throw UsageError.server(envelope.message ?? "获取用量信息失败")
        }
        return dashboard
    }
}
