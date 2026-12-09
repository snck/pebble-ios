import SwiftUI

/// Read-only list of one category's expenses for a month.
/// Individual amounts only — never a sum.
struct CategoryExpensesSheet: View {
    let category: Category
    let monthLabel: String
    let expenses: [Expense]
    let currency: String

    @Environment(\.dismiss) private var dismiss

    private var sorted: [Expense] {
        expenses.sorted { a, b in
            if a.date != b.date { return a.date > b.date }
            return a.createdAt > b.createdAt
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Color.clear.frame(width: 64, height: 44)
                Spacer()
                HStack(spacing: 6) {
                    if let emoji = category.emoji, !emoji.isEmpty {
                        Text(emoji).accessibilityHidden(true)
                    }
                    Text(category.name)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                }
                Spacer()
                Button("Done") { dismiss() }
                    .foregroundStyle(Theme.accent)
                    .frame(minWidth: 64, minHeight: 44, alignment: .trailing)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            ScrollView {
                VStack(spacing: 12) {
                    Text(monthLabel)
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.muted)

                    VStack(spacing: 0) {
                        ForEach(Array(sorted.enumerated()), id: \.element.id) { index, expense in
                            if index > 0 {
                                Divider().overlay(Theme.line)
                            }
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(PebbleDate.formatWeekdayDayMonthShort(expense.date))
                                        .font(.system(size: 16))
                                        .foregroundStyle(Theme.text)
                                    if let note = expense.note, !note.isEmpty {
                                        Text(note)
                                            .font(.system(size: 14))
                                            .foregroundStyle(Theme.muted)
                                            .lineLimit(2)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)

                                Text(Money.formatAmount(expense.amount, currency: currency))
                                    .font(.system(size: 16))
                                    .monospacedDigit()
                                    .foregroundStyle(Theme.text)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .frame(minHeight: 56)
                        }
                    }
                    .background(Theme.bg, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
        }
        .background(Theme.surface.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
