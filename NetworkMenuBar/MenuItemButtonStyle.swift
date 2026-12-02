import SwiftUI

/// A full-width, menu-like row that highlights on hover.
struct MenuItemButtonStyle: ButtonStyle {
    /// Fits the label instead of filling the row, for values inside a row.
    var isCompact = false

    func makeBody(configuration: Configuration) -> some View {
        MenuItem(label: configuration.label, isPressed: configuration.isPressed, isCompact: isCompact)
    }

    private struct MenuItem<Label: View>: View {
        let label: Label
        let isPressed: Bool
        let isCompact: Bool
        @Environment(\.isEnabled) private var isEnabled
        @State private var isHovered = false

        var body: some View {
            label
                .frame(maxWidth: isCompact ? nil : .infinity, alignment: .leading)
                .padding(.horizontal, isCompact ? 4 : 8)
                .padding(.vertical, isCompact ? 1 : 4)
                .background(
                    RoundedRectangle(cornerRadius: 5)
                        .fill(Color.primary.opacity(highlightOpacity))
                )
                .contentShape(Rectangle())
                .onHover { isHovered = $0 }
        }

        private var highlightOpacity: Double {
            guard isEnabled else { return 0 }
            return isPressed ? 0.15 : isHovered ? 0.08 : 0
        }
    }
}
