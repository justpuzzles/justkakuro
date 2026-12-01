import Foundation

/// Decides when to ask for an App Store rating.
///
/// Kakuro never asked, and every puzzle in the family sat at zero ratings in
/// the US and JP storefronts. The rules are the ones ai-Memo and Synchrona
/// ship, deliberately conservative: only after a few solved boards, not in the
/// first days after this code first ran, and once per version.
///
/// A win is the moment to ask: the board is done and the win sheet has just
/// been closed, so the system's sheet interrupts nothing. Lessons and drills
/// do not count; they end in the middle of a learning session.
///
/// Pure Foundation, so the rules are tested without a window. The view asks
/// the system (`RequestReviewAction`); this type only says whether to.
/// Candidate for PuzzleKit once a second puzzle adopts it.
nonisolated enum ReviewPrompt {
    private static let winsKey = "reviewPromptWins"
    private static let lastVersionKey = "reviewPromptLastVersion"
    private static let firstSeenKey = "reviewPromptFirstSeen"

    /// Solved boards before the first ask.
    static let winsBeforeAsking = 5
    /// Days since this code first ran. For someone updating from 1.2 that is
    /// the day of the update: there is no install date to read.
    static let minimumDays = 3

    static var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"
    }

    /// UI tests, audits and screenshot runs never ask: a Debug build shows the
    /// sheet every time it is requested.
    static let isSuppressed = ProcessInfo.processInfo.arguments.contains {
        $0.hasPrefix("-uiTest") || $0.hasPrefix("-Kakuro")
    }

    /// Call at launch, so the clock starts before any counting.
    static func registerLaunch(now: Date = .now, defaults: UserDefaults = .standard) {
        if defaults.object(forKey: firstSeenKey) == nil {
            defaults.set(now, forKey: firstSeenKey)
        }
    }

    /// Records one solved board and reports whether to ask now.
    static func recordWin(now: Date = .now, version: String = currentVersion,
                          defaults: UserDefaults = .standard) -> Bool {
        defaults.set(defaults.integer(forKey: winsKey) + 1, forKey: winsKey)
        return shouldAsk(now: now, version: version, defaults: defaults)
    }

    static func shouldAsk(now: Date = .now, version: String = currentVersion,
                          defaults: UserDefaults = .standard) -> Bool {
        guard defaults.integer(forKey: winsKey) >= winsBeforeAsking else { return false }
        // Apple throttles anyway; asking someone who already declined on this
        // version is only noise.
        guard defaults.string(forKey: lastVersionKey) != version else { return false }
        guard let firstSeen = defaults.object(forKey: firstSeenKey) as? Date else { return false }
        return now.timeIntervalSince(firstSeen) >= Double(minimumDays) * 86_400
    }

    static func markAsked(version: String = currentVersion, defaults: UserDefaults = .standard) {
        defaults.set(version, forKey: lastVersionKey)
    }
}
