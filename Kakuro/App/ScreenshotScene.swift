import Foundation

#if DEBUG
/// App Store screenshot scenes: `-KakuroScreenshotScene game` opens a medium
/// board part-solved, with a square selected in a run that is half filled so
/// the combinations have something to show. Debug builds only, like
/// `-KakuroNearlySolved`: the whole type is compiled out of Release.
enum ScreenshotScene: String {
    case game

    static let flag = "-KakuroScreenshotScene"

    static var current: ScreenshotScene? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
        return ScreenshotScene(rawValue: args[i + 1])
    }

    var initialPath: [Route] {
        switch self {
        case .game: [.game(size: .medium, difficulty: .medium)]
        }
    }

    /// Fills about half the board with its solution, then selects an empty
    /// square in the longest across run that already has digits in it.
    @MainActor
    func stage(_ game: KakuroGame) {
        guard self == .game, game.phase == .playing, !game.hasMoves else { return }
        game.setElapsedForScreenshot(253)   // a believable clock for half a board
        let whites = game.puzzle.whitePositions.sorted()
        for (index, pos) in whites.enumerated() where (index * 7) % 11 < 6 {
            if case .white(let solution) = game.puzzle.cells[pos.row][pos.col] {
                game.place(solution, at: pos)
            }
        }
        let runs = game.puzzle.runs
            .filter { $0.orientation == .across && $0.length >= 3 }
            .filter { run in
                run.cells.contains { game.board.entry(at: $0) == nil }
                    && run.cells.contains { game.board.entry(at: $0) != nil }
            }
            .sorted { $0.length > $1.length }
        if let run = runs.first {
            game.selected = run.cells.first { game.board.entry(at: $0) == nil }
        }
    }
}
#endif

#if DEBUG
import SwiftUI

/// `-KakuroWindow 951x669` lays the app out in a window of exactly that size,
/// scaled down to fit the screen it runs on. For checking the iPhone Duo's
/// inner-display shapes (669×951, 951×669, folded with `-KakuroDebugFold`) on
/// a simulator that cannot open or fold a Duo. Layout only: the size class is
/// whatever the host device has, so run it on an iPad for the regular one.
struct DebugWindowFrame: ViewModifier {
    static let flag = "-KakuroWindow"

    static var size: CGSize? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
        let parts = args[i + 1].split(separator: "x").compactMap { Double($0) }
        guard parts.count == 2 else { return nil }
        return CGSize(width: parts[0], height: parts[1])
    }

    func body(content: Content) -> some View {
        if let size = Self.size {
            GeometryReader { proxy in
                let scale = min(1, proxy.size.width / size.width, proxy.size.height / size.height)
                content
                    .frame(width: size.width, height: size.height)
                    .border(Color.red.opacity(0.5))
                    .scaleEffect(scale)
                    .frame(width: proxy.size.width, height: proxy.size.height)
            }
        } else {
            content
        }
    }
}
#endif
