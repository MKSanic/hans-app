import SwiftUI

/// The number keys used wherever an amount is entered.
struct Keypad: View {
    @Binding var entry: AmountEntry

    var body: some View {
        Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            ForEach([1, 4, 7], id: \.self) { first in
                GridRow {
                    ForEach(first..<first + 3, id: \.self) { digitKey($0) }
                }
            }
            GridRow {
                Color.clear.frame(height: 1)
                digitKey(0)
                Button {
                    entry.deleteLast()
                } label: {
                    keyLabel(Image(systemName: "delete.left"))
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Delete last digit")
                .accessibilityIdentifier("key-delete")
            }
        }
    }

    private func digitKey(_ digit: Int) -> some View {
        Button {
            entry.append(digit)
        } label: {
            keyLabel(Text(String(digit)))
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier("key-\(digit)")
    }

    private func keyLabel(_ content: some View) -> some View {
        content
            .font(.title2.weight(.medium))
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Theme.surface, in: .rect(cornerRadius: 12))
    }
}
