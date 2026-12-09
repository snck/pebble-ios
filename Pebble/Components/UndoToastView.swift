import SwiftUI

struct UndoToastView: View {
    let message: String
    let onUndo: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text(message)
                .font(.system(size: 15))
                .foregroundStyle(Theme.bg)
                .lineLimit(1)

            Spacer(minLength: 8)

            Button("Undo", action: onUndo)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.bg)
                .padding(.horizontal, 8)
                .frame(minHeight: 36)
        }
        .padding(.leading, 16)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .background(Theme.text, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .shadow(color: Theme.shadow, radius: 12, y: 4)
        .task {
            try? await Task.sleep(for: .seconds(5))
            if !Task.isCancelled {
                onDismiss()
            }
        }
        .accessibilityElement(children: .combine)
    }
}
