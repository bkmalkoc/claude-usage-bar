import Foundation

struct Usage: Equatable {
    var fiveHourPct: Int
    var fiveHourResetMinutes: Int
    var weeklyPct: Int
    var weeklyResetMinutes: Int
    var status: String
    var fetchedAt: Date
}

enum UsageState: Equatable {
    case loading
    case ok(Usage)
    case error(String)
}
