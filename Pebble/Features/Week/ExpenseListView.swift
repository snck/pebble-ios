import SwiftUI

struct ExpenseListView: View {
    let date: String
    let today: String
    let expenses: [Expense]
    let isNoSpend: Bool
    let categoriesById: [String: Category]
    let currency: String
    let onEdit: (Expense) -> Void
    let onMarkNoSpend: (String) -> Void
    let onUnmarkNoSpend: (String) -> Void

    private var sortedExpenses: [Expense] {
        expenses.sorted { $0.createdAt > $1.createdAt }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(PebbleDate.relativeDayName(date, today: today) ?? PebbleDate.formatWeekdayLong(date))
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.text)

                Text(PebbleDate.formatDayMonthShort(date))
                    .font(.system(size: 14.5))
                    .foregroundStyle(Theme.muted)
            }
            .padding(.bottom, 8)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            if !sortedExpenses.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(sortedExpenses.enumerated()), id: \.element.id) { index, expense in
                        if index > 0 {
                            Divider()
                                .overlay(Theme.line)
                        }
                        ExpenseRowView(
                            expense: expense,
                            category: categoriesById[expense.categoryId],
                            currency: currency,
                            onTap: { onEdit(expense) }
                        )
                    }
                }
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
            } else if isNoSpend {
                Spacer(minLength: 16)
                EmptyStateView(
                    emojiArt: "🌿",
                    title: "No-spend day",
                    hint: "Nothing spent on this day.",
                    positive: true
                ) {
                    Button("Unmark") {
                        onUnmarkNoSpend(date)
                    }
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Theme.accent)
                    .frame(minWidth: 64, minHeight: 44)
                }
                Spacer(minLength: 32)
            } else {
                Spacer(minLength: 16)
                EmptyStateView(
                    title: "Nothing here yet",
                    hint: "Add an expense with +, or mark this as a no-spend day."
                ) {
                    Button {
                        onMarkNoSpend(date)
                    } label: {
                        Text("Mark as no-spend day")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Theme.accentContrast)
                            .padding(.horizontal, 24)
                            .frame(minHeight: 48)
                            .background(Theme.accent, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 32)
            }
        }
        .padding(.top, 16)
    }
}

private struct ExpenseRowView: View {
    let expense: Expense
    let category: Category?
    let currency: String
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Text(category?.emoji ?? "•")
                    .font(.system(size: 21))
                    .frame(width: 28)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(category?.name ?? "Uncategorized")
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)

                    if let note = expense.note, !note.isEmpty {
                        Text(note)
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.muted)
                            .lineLimit(1)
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
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
