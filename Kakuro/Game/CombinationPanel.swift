import SwiftUI

/// The combinations, inline: what the sheet shows, without covering the board.
///
/// The sheet asked for `.presentationCompactAdaptation(.popover)` but was
/// presented with `.sheet`, so it became a sheet everywhere and hid the board
/// it was explaining, even on an iPad with room to spare. In a regular-width
/// window (iPad, the iPhone Duo's inner display, a Mac window) this panel takes
/// its place; compact windows keep the sheet.
///
/// It follows the board: a tapped clue's runs while one is pinned, otherwise
/// the runs through the selected square. Never a spoiler, the same as the
/// sheet: digit sets, never which square takes which digit.
struct CombinationPanel: View {
    enum Style {
        /// One line under the board in a tall window. Fixed height, so the
        /// board does not move as the selection changes; scrolls sideways
        /// when a run has more sets than fit.
        case strip
        /// A card in the side column of a wide window. Wraps.
        case card
    }

    let game: KakuroGame
    let style: Style

    private var runs: [Run] {
        let found: [Run]
        if let clue = game.combinationClue {
            found = game.puzzle.runs.filter { $0.clueCell == clue }
        } else if let selected = game.selected {
            found = game.puzzle.runs(containing: selected)
        } else {
            found = []
        }
        return found.sorted { $0.orientation == .across && $1.orientation != .across }
    }

    var body: some View {
        switch style {
        case .strip: strip
        case .card: card
        }
    }

    // MARK: - Strip

    private var strip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 18) {
                if runs.isEmpty {
                    placeholder
                } else {
                    ForEach(runs) { run in
                        HStack(spacing: 8) {
                            RunLabel(run: run)
                            chips(for: run)
                        }
                        .modifier(RunAccessibility(run: run, combinations: game.remainingCombinations(for: run)))
                    }
                }
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 56)
        }
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
    }

    // MARK: - Card

    /// As tall as its sets, and scrolling only once the column runs out: a
    /// run like 20 in 4 has twelve.
    private var card: some View {
        ViewThatFits(in: .vertical) {
            cardContent
            ScrollView { cardContent }
                .scrollBounceBehavior(.basedOnSize)
        }
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.surface))
    }

    private var cardContent: some View {
            VStack(alignment: .leading, spacing: 16) {
                if runs.isEmpty {
                    placeholder
                } else {
                    ForEach(runs) { run in
                        VStack(alignment: .leading, spacing: 10) {
                            RunLabel(run: run)
                            ChipFlow(spacing: 8) { chips(for: run) }
                        }
                        .modifier(RunAccessibility(run: run, combinations: game.remainingCombinations(for: run)))
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
    }

    // MARK: - Parts

    private var placeholder: some View {
        Text("Tap a clue or a square to see which digits fit.")
            .font(.subheadline)
            .foregroundStyle(Theme.inkSoft)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func chips(for run: Run) -> some View {
        let combinations = game.remainingCombinations(for: run)
        if combinations.isEmpty {
            Text("Nothing fits, so something in this run is off.")
                .font(.footnote)
                .foregroundStyle(Theme.error)
        } else {
            // One left is a magic block: the set is decided, so it is lit.
            let decided = combinations.count == 1
            ForEach(combinations, id: \.self) { combo in
                Text(DigitSet.digits(combo).map(String.init).joined(separator: "+"))
                    .scaledDigitFont(17)
                    .foregroundStyle(decided ? Theme.indigo : Theme.ink)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(decided ? Theme.indigoWash : Theme.paper))
            }
        }
    }
}

/// "→ 20 in 3", the run a set of chips belongs to.
private struct RunLabel: View {
    let run: Run

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: run.orientation == .across ? "arrow.right" : "arrow.down")
                .font(.system(size: Metrics.glyph, weight: .semibold))
            Text("\(run.sum) in \(run.length)")
                .font(.subheadline.weight(.medium))
                .monospacedDigit()
        }
        .foregroundStyle(Theme.inkSoft)
        .fixedSize()
    }
}

/// One element per run for VoiceOver, read as a sentence rather than a
/// string of chips and arrows.
private struct RunAccessibility: ViewModifier {
    let run: Run
    let combinations: [UInt16]

    func body(content: Content) -> some View {
        content
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(label)
    }

    private var label: String {
        let head = "\(run.orientation == .across ? "Across" : "Down"), \(run.sum) in \(run.length)"
        guard !combinations.isEmpty else { return head + ". Nothing fits, so something in this run is off." }
        let sets = combinations.map { DigitSet.digits($0).map(String.init).joined(separator: " plus ") }
        return head + ": " + sets.joined(separator: "; ")
    }
}

/// Chips left to right, wrapping onto new lines.
private struct ChipFlow: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let rows = arrange(subviews, width: width)
        let height = rows.last.map { $0.y + $0.height } ?? 0
        let used = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? used, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: bounds.minY + row.y),
                                      proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
        }
    }

    private struct Row {
        var indices: [Int] = []
        var y: CGFloat = 0
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = []
        var current = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let needed = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            if !current.indices.isEmpty, needed > width {
                rows.append(current)
                current = Row(y: current.y + current.height + spacing)
            }
            current.width = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            current.height = max(current.height, size.height)
            current.indices.append(index)
        }
        if !current.indices.isEmpty { rows.append(current) }
        return rows
    }
}
