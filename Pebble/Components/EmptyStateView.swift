import SwiftUI

/// Centered calm empty state matching Pebble's stacked-pebbles art and no-spend leaf badge.
struct EmptyStateView<Action: View>: View {
    let emojiArt: String?
    let title: String
    let hint: String
    let positive: Bool
    @ViewBuilder let action: () -> Action

    init(
        emojiArt: String? = nil,
        title: String,
        hint: String,
        positive: Bool = false,
        @ViewBuilder action: @escaping () -> Action = { EmptyView() }
    ) {
        self.emojiArt = emojiArt
        self.title = title
        self.hint = hint
        self.positive = positive
        self.action = action
    }

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(positive ? Theme.positiveBadge : Theme.chip)
                    .frame(width: 96, height: 96)

                if let emojiArt {
                    Text(emojiArt)
                        .font(.system(size: 44))
                } else {
                    PebblesArtView()
                        .frame(width: 52, height: 52)
                        .foregroundStyle(Theme.muted.opacity(0.55))
                }
            }
            .padding(.bottom, 8)
            .accessibilityHidden(true)

            Text(title)
                .font(.system(size: 18.5, weight: .semibold))
                .foregroundStyle(Theme.text)

            Text(hint)
                .font(.system(size: 15))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)

            action()
                .padding(.top, 12)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 24)
        .frame(maxWidth: .infinity)
    }
}

/// Three stacked pebbles: calm and neutral about whether money was spent.
struct PebblesArtView: View {
    var body: some View {
        Canvas { ctx, size in
            let sx = size.width / 48
            let sy = size.height / 48
            let ellipses: [(cx: CGFloat, cy: CGFloat, rx: CGFloat, ry: CGFloat)] = [
                (24, 38, 16, 6),
                (24, 26.5, 11, 5),
                (24, 16.5, 7, 4),
            ]
            for e in ellipses {
                let rect = CGRect(
                    x: (e.cx - e.rx) * sx,
                    y: (e.cy - e.ry) * sy,
                    width: (e.rx * 2) * sx,
                    height: (e.ry * 2) * sy
                )
                ctx.fill(Path(ellipseIn: rect), with: .foreground)
            }
        }
    }
}
