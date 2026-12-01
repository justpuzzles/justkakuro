import SwiftUI

/// A quiet card under the combinations in a wide window's side column: the
/// best time for this board, the daily streak, and the next lesson.
///
/// The side column is taller than the controls need. Rather than leave a
/// hole between the combinations and the keypad, it carries the context a
/// player glances at between moves, the "additional level of hierarchy" the
/// HIG asks a wide layout to add instead of stretching the narrow one.
/// Rows with nothing to say are left out rather than shown empty.
struct SessionCard: View {
    let game: KakuroGame
    @Environment(ProgressStore.self) private var progress
    @Environment(MasteryTracker.self) private var mastery
    @Environment(TodayClock.self) private var clock

    private var size: BoardSize {
        BoardSize.allCases.first { $0.dimension == game.puzzle.rows } ?? .small
    }

    private var nextLesson: Technique? {
        Technique.allCases.first { !mastery.record(for: $0).lessonCompleted }
    }

    var body: some View {
        let streak = progress.displayStreak(today: clock.today)
        VStack(spacing: 0) {
            row("Best \(size.displayName.lowercased()) \(game.difficultyForRecords.displayName.lowercased())",
                value: progress.bestTime(size: size, difficulty: game.difficultyForRecords)
                    .map(TimeFormatting.clock) ?? "None yet")
            if streak > 0 {
                Divider().overlay(Theme.hairline)
                row("Daily streak", value: streak == 1 ? "1 day" : "\(streak) days")
            }
            if let nextLesson {
                Divider().overlay(Theme.hairline)
                row("Next lesson", value: nextLesson.displayName)
            }
        }
        .padding(.horizontal, 16)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Theme.hairline, lineWidth: 1)
        )
    }

    private func row(_ title: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .foregroundStyle(Theme.inkSoft)
            Spacer(minLength: 8)
            Text(value)
                .fontWeight(.semibold)
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }
}
