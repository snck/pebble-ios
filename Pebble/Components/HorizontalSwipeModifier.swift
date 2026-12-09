import SwiftUI

/// Interactive horizontal swipe modifier that follows the finger, applies 1:4 resistance
/// when movement is blocked, and prevents child buttons from firing taps after a swipe.
struct HorizontalSwipeModifier: ViewModifier {
    let canNext: Bool
    let canPrev: Bool
    /// Set true on non-scrolling views (e.g. WeekStripView) so drags >= 10pt take priority
    /// over child buttons. Keep false on ScrollViews so vertical scrolling stays native.
    let prioritize: Bool
    let onNext: () -> Void
    let onPrev: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var offsetX: CGFloat = 0
    @State private var contentOpacity: Double = 1
    @State private var lockedAxis: SwipeRules.Axis?
    @State private var gestureStartTime: Date?
    @State private var swipeHapticCount = 0

    private var isSwipingHorizontally: Bool {
        lockedAxis == .x
    }

    private var dragGesture: some Gesture {
        // Measure in `.global` so `.offset(x: offsetX)` on the inner content never
        // distorts `value.translation.width`.
        DragGesture(minimumDistance: CGFloat(SwipeRules.axisSlop), coordinateSpace: .global)
            .onChanged { value in
                if gestureStartTime == nil {
                    gestureStartTime = value.time
                }
                let dx = Double(value.translation.width)
                let dy = Double(value.translation.height)
                if lockedAxis == nil {
                    lockedAxis = SwipeRules.axisLock(dx: dx, dy: dy)
                }
                guard lockedAxis == .x else { return }
                let allowed = dx < 0 ? canNext : canPrev
                offsetX = CGFloat(SwipeRules.dragOffset(dx: dx, allowed: allowed))
            }
            .onEnded { value in
                let axis = lockedAxis
                let start = gestureStartTime
                lockedAxis = nil
                gestureStartTime = nil

                guard axis == .x else {
                    if offsetX != 0 {
                        withAnimation(.easeOut(duration: 0.2)) { offsetX = 0 }
                    }
                    return
                }

                let dx = Double(value.translation.width)
                let durationMs = max(1, value.time.timeIntervalSince(start ?? value.time) * 1000)
                let outcome = SwipeRules.swipeOutcome(dx: dx, durationMs: durationMs)

                if outcome == .next && canNext {
                    onNext()
                    swipeHapticCount += 1
                    enterFrom(side: 1)
                } else if outcome == .prev && canPrev {
                    onPrev()
                    swipeHapticCount += 1
                    enterFrom(side: -1)
                } else {
                    withAnimation(.easeOut(duration: 0.2)) {
                        offsetX = 0
                    }
                }
            }
    }

    func body(content: Content) -> some View {
        let container = ZStack {
            content
                .allowsHitTesting(!isSwipingHorizontally)
                .offset(x: offsetX)
                .opacity(contentOpacity)
        }
        .clipped()
        .contentShape(Rectangle())
        .sensoryFeedback(.selection, trigger: swipeHapticCount)

        if prioritize {
            container.highPriorityGesture(dragGesture)
        } else {
            container.simultaneousGesture(dragGesture)
        }
    }

    private func enterFrom(side: CGFloat) {
        if reduceMotion {
            offsetX = 0
            contentOpacity = 1
            return
        }
        offsetX = side * 48
        contentOpacity = 0
        withAnimation(.easeOut(duration: 0.2)) {
            offsetX = 0
            contentOpacity = 1
        }
    }
}

extension View {
    func horizontalSwipe(
        canNext: Bool,
        canPrev: Bool,
        prioritize: Bool = false,
        onNext: @escaping () -> Void,
        onPrev: @escaping () -> Void
    ) -> some View {
        modifier(
            HorizontalSwipeModifier(
                canNext: canNext,
                canPrev: canPrev,
                prioritize: prioritize,
                onNext: onNext,
                onPrev: onPrev
            )
        )
    }
}
