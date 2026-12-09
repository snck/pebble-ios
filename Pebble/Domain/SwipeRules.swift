import Foundation

/// Pure swipe-gesture rules, matching Pebble's exact thresholds and resistance.
enum SwipeRules {
    /// Movement needed before deciding whether a gesture is horizontal or vertical.
    static let axisSlop: Double = 10
    /// A slow drag commits once it travels this far.
    static let swipeDistance: Double = 60
    /// A quick flick commits from this distance if it's fast enough.
    static let flickDistance: Double = 24
    /// Points per millisecond.
    static let flickVelocity: Double = 0.35

    enum Axis: Equatable, Sendable {
        case x
        case y
    }

    enum Outcome: Equatable, Sendable {
        case next
        case prev
    }

    /// Which axis a gesture belongs to, or nil while movement is still too small to tell.
    static func axisLock(dx: Double, dy: Double) -> Axis? {
        if hypot(dx, dy) < axisSlop { return nil }
        return abs(dx) > abs(dy) ? .x : .y
    }

    /// Whether a horizontal gesture should move to the next or previous item.
    /// Finger moving right-to-left (dx < 0) goes forward, like turning a page.
    static func swipeOutcome(dx: Double, durationMs: Double) -> Outcome? {
        let distance = abs(dx)
        let fast = durationMs > 0 && (distance / durationMs) >= flickVelocity
        if distance >= swipeDistance || (distance >= flickDistance && fast) {
            return dx < 0 ? .next : .prev
        }
        return nil
    }

    /// How far content follows the finger: 1:1 when allowed, 1:4 resistance when not.
    static func dragOffset(dx: Double, allowed: Bool) -> Double {
        allowed ? dx : dx / 4
    }
}
