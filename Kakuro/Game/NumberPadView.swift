import SwiftUI

/// Digit input: 9 keys plus notes toggle and erase. Long-press (or the toggle)
/// switches to note entry; tapping a key with nothing selected highlights that
/// digit on the board.
struct NumberPadView: View {
    /// How the keys are arranged.
    enum Arrangement {
        /// Five across, Notes after the 9, Undo and Erase in a wide row
        /// beneath. Under the board in a tall window.
        case rows
        /// A 3×3 phone keypad with Notes, Undo and Erase as its fourth row.
        /// In the narrow side column of a wide window, where five keys
        /// across would be under 44pt wide.
        case keypad
    }

    let game: KakuroGame
    var arrangement: Arrangement = .rows
    /// Digit key height. 52 on a phone; the iPhone Duo's inner display holds
    /// the device in two hands and gets taller keys (54 under the board, 62 in
    /// the side column). Never below the platform's minimum target.
    var keyHeight: CGFloat = 52

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 8),
              count: arrangement == .rows ? 5 : 3)
    }

    var body: some View {
        switch arrangement {
        case .rows: rowsBody
        case .keypad: keypadBody
        }
    }

    private var keypadBody: some View {
        LazyVGrid(columns: columns, spacing: 8) {
            ForEach(1...9, id: \.self) { digit in
                digitKey(digit)
            }
            notesKey
            controlKey(symbol: "arrow.uturn.backward", label: "Undo", enabled: game.canUndo) {
                game.undo()
                Haptics.note()
            }
            controlKey(symbol: "eraser", label: "Erase", enabled: game.selected != nil) {
                game.clearSelected()
                Haptics.note()
            }
        }
    }

    private var notesKey: some View {
        controlKey(
            symbol: game.notesMode ? "pencil.circle.fill" : "pencil.circle",
            label: "Notes",
            active: game.notesMode
        ) {
            game.notesMode.toggle()
            Haptics.note()
        }
    }

    private var rowsBody: some View {
        VStack(spacing: 8) {
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(1...9, id: \.self) { digit in
                    digitKey(digit)
                }
                notesKey
            }
            HStack(spacing: 8) {
                wideControlKey(symbol: "arrow.uturn.backward", label: "Undo", enabled: game.canUndo) {
                    game.undo()
                    Haptics.note()
                }
                wideControlKey(symbol: "eraser", label: "Erase", enabled: game.selected != nil) {
                    game.clearSelected()
                    Haptics.note()
                }
            }
        }
    }

    private func digitKey(_ digit: Int) -> some View {
        Button {
            if game.selected != nil {
                game.enter(digit)
                Haptics.tap()
            } else {
                game.highlightedDigit = game.highlightedDigit == digit ? nil : digit
                Haptics.note()
            }
        } label: {
            Text("\(digit)")
                .font(Theme.digitFont(size: 24))
                .foregroundStyle(game.highlightedDigit == digit ? Theme.paper : Theme.ink)
                .frame(maxWidth: .infinity, minHeight: Metrics.target(keyHeight))
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(game.highlightedDigit == digit ? Theme.indigo : Theme.surface)
                )
        }
        .buttonStyle(.kakuro)
        .accessibilityLabel("\(digit)")
        .accessibilityAddTraits(game.highlightedDigit == digit ? .isSelected : [])
        .accessibilityHint(game.selected == nil ? "Shows where \(digit) can go" : "")
    }

    private func controlKey(symbol: String, label: String, active: Bool = false,
                            enabled: Bool = true,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: symbol)
                    // Scales with Dynamic Type, capped so the key keeps its
                    // height beside the digits (which are sized to their keys
                    // on purpose, docs/ACCESSIBILITY.md).
                    .scaledFont(20, weight: .medium, relativeTo: .title3)
                // The keypad's fourth row is three look-alike keys; a caption
                // tells Notes from Undo from Erase at a glance.
                if arrangement == .keypad {
                    Text(label)
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                .foregroundStyle(active ? Theme.paper : (enabled ? Theme.ink : Theme.inkSoft))
                .frame(maxWidth: .infinity, minHeight: Metrics.target(keyHeight))
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(active ? Theme.indigo : Theme.surface)
                )
        }
        .buttonStyle(.kakuro)
        .disabled(!enabled)
        .accessibilityLabel(label)
        .accessibilityValue(label == "Notes" ? (active ? "On" : "Off") : "")
    }

    private func wideControlKey(symbol: String, label: String, enabled: Bool,
                                action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(label, systemImage: symbol)
                .font(.system(.subheadline, weight: .medium))
                .foregroundStyle(enabled ? Theme.ink : Theme.inkSoft)
                .frame(maxWidth: .infinity, minHeight: Metrics.target(44))
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Theme.surface)
                )
        }
        .buttonStyle(.kakuro)
        .disabled(!enabled)
    }
}
