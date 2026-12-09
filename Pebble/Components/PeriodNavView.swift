import SwiftUI

/// "‹ This week / 27 Oct – 2 Nov ›" header shared by the Week and Report screens.
struct PeriodNavView: View {
    let title: String
    let subtitle: String?
    let unit: String
    let canNext: Bool
    let onPrev: () -> Void
    let onNext: () -> Void

    var body: some View {
        HStack {
            Button(action: onPrev) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(Theme.text)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Previous \(unit)")

            Spacer(minLength: 8)

            VStack(spacing: 1) {
                Text(title)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.text)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 13.5))
                        .foregroundStyle(Theme.muted)
                }
            }
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("period-nav-label")

            Spacer(minLength: 8)

            Button(action: onNext) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(Theme.text)
                    .opacity(canNext ? 1 : 0.25)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(!canNext)
            .accessibilityLabel("Next \(unit)")
        }
        .padding(.horizontal, 8)
        .padding(.top, 4)
        .frame(maxWidth: Theme.maxContentWidth)
    }
}
