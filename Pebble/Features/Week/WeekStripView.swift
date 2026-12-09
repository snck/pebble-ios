import SwiftUI

struct WeekStripView: View {
    let weekStart: String
    let today: String
    let selectedDate: String
    let loggedDates: Set<String>
    let noSpendDates: Set<String>
    let onSelect: (String) -> Void

    @State private var selectionHaptic = 0

    var body: some View {
        HStack(spacing: 0) {
            ForEach(PebbleDate.weekDays(weekStart: weekStart), id: \.self) { date in
                let state = DayState.compute(
                    date: date,
                    today: today,
                    hasExpenses: loggedDates.contains(date),
                    isNoSpend: noSpendDates.contains(date)
                )
                let isToday = date == today
                let isSelected = date == selectedDate

                Button {
                    selectionHaptic += 1
                    onSelect(date)
                } label: {
                    VStack(spacing: 2) {
                        Text(PebbleDate.formatWeekdayNarrow(date))
                            .font(.system(size: 12))
                            .foregroundStyle(isSelected ? Theme.accentContrast.opacity(0.8) : Theme.muted)

                        Text(PebbleDate.formatDayNumber(date))
                            .font(.system(size: 18, weight: (isToday || isSelected) ? .semibold : .regular))
                            .monospacedDigit()
                            .foregroundStyle(isSelected ? Theme.accentContrast : Theme.text)
                            .frame(height: 28)

                        ZStack {
                            if state == .logged {
                                Circle()
                                    .fill(isSelected ? Theme.accentContrast : Theme.accent)
                                    .frame(width: 6, height: 6)
                            } else if state == .noSpend {
                                Text("🌿")
                                    .font(.system(size: 11))
                            }
                        }
                        .frame(height: 14)
                    }
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity)
                    .background {
                        DayPillBackground(isToday: isToday, isSelected: isSelected)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(state == .future)
                .opacity(state == .future ? 0.35 : 1)
                .accessibilityLabel(accessibilityLabel(date: date, isToday: isToday, state: state))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 4)
        .padding(.bottom, 8)
        .frame(maxWidth: Theme.maxContentWidth)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("week-strip")
        .sensoryFeedback(.selection, trigger: selectionHaptic)
    }

    private func accessibilityLabel(date: String, isToday: Bool, state: DayState) -> String {
        let full = PebbleDate.formatAccessibilityFullDate(date)
        return "\(isToday ? "Today, " : "")\(full), \(state.accessibilityLabel)"
    }
}

private struct DayPillBackground: View {
    let isToday: Bool
    let isSelected: Bool

    var body: some View {
        ZStack {
            if isToday && isSelected {
                // Selected today: outer accent ring, bg gap, inner accent fill.
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Theme.accent)
                    .padding(.horizontal, 2)
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Theme.bg, lineWidth: 2)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 2)
            } else if isSelected {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Theme.accent)
                    .padding(.horizontal, 2)
            } else if isToday {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Theme.accent, lineWidth: 2)
                    .padding(.horizontal, 2)
            }
        }
    }
}
