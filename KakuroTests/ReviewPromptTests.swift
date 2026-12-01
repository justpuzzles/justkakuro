import Foundation
import Testing
@testable import Kakuro

@Suite struct ReviewPromptTests {
    private func freshDefaults() -> UserDefaults {
        let name = "ReviewPromptTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private func days(_ n: Double) -> Date { start.addingTimeInterval(n * 86_400) }

    @Test func asksOnlyFromTheFifthWin() {
        let d = freshDefaults()
        ReviewPrompt.registerLaunch(now: start, defaults: d)
        for _ in 1..<ReviewPrompt.winsBeforeAsking {
            #expect(!ReviewPrompt.recordWin(now: days(10), version: "1.3", defaults: d))
        }
        #expect(ReviewPrompt.recordWin(now: days(10), version: "1.3", defaults: d))
    }

    @Test func waitsThreeDaysAfterFirstLaunch() {
        let d = freshDefaults()
        ReviewPrompt.registerLaunch(now: start, defaults: d)
        for _ in 0..<ReviewPrompt.winsBeforeAsking {
            _ = ReviewPrompt.recordWin(now: days(1), version: "1.3", defaults: d)
        }
        #expect(!ReviewPrompt.shouldAsk(now: days(2.9), version: "1.3", defaults: d))
        #expect(ReviewPrompt.shouldAsk(now: days(3), version: "1.3", defaults: d))
    }

    @Test func asksOncePerVersion() {
        let d = freshDefaults()
        ReviewPrompt.registerLaunch(now: start, defaults: d)
        for _ in 0..<ReviewPrompt.winsBeforeAsking {
            _ = ReviewPrompt.recordWin(now: days(5), version: "1.3", defaults: d)
        }
        ReviewPrompt.markAsked(version: "1.3", defaults: d)
        #expect(!ReviewPrompt.recordWin(now: days(6), version: "1.3", defaults: d))
        #expect(ReviewPrompt.recordWin(now: days(6), version: "1.4", defaults: d))
    }

    @Test func neverAsksWithoutALaunchDate() {
        let d = freshDefaults()
        for _ in 0..<10 { _ = ReviewPrompt.recordWin(now: days(30), version: "1.3", defaults: d) }
        #expect(!ReviewPrompt.shouldAsk(now: days(30), version: "1.3", defaults: d))
    }

    @Test func secondLaunchKeepsTheFirstDate() {
        let d = freshDefaults()
        ReviewPrompt.registerLaunch(now: start, defaults: d)
        ReviewPrompt.registerLaunch(now: days(5), defaults: d)
        for _ in 0..<ReviewPrompt.winsBeforeAsking {
            _ = ReviewPrompt.recordWin(now: days(5), version: "1.3", defaults: d)
        }
        #expect(ReviewPrompt.shouldAsk(now: days(5), version: "1.3", defaults: d))
    }
}
