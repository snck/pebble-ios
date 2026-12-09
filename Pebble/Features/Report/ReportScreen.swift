import SwiftUI

struct ReportScreen: View {
    @Bindable var store: PebbleStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var openCategory: Category?

    private var canNext: Bool {
        !PebbleDate.isCurrentMonth(store.reportMonth, today: store.today)
    }

    private var monthLabel: String {
        PebbleDate.formatMonth(store.reportMonth)
    }

    private var relativeLabel: String? {
        PebbleDate.relativeMonthName(store.reportMonth, today: store.today)
    }

    private var report: Report {
        ReportEngine.computeReport(
            expenses: store.monthExpenses,
            categoriesById: store.categories.byId,
            includeFixed: store.includeFixed
        )
    }

    private var previousReport: Report {
        ReportEngine.computeReport(
            expenses: store.previousMonthExpenses,
            categoriesById: store.categories.byId,
            includeFixed: store.includeFixed
        )
    }

    private var changes: [String: String] {
        ReportEngine.compareShares(current: report, previous: previousReport)
    }

    private var totals: ReportTotals? {
        guard store.showReportAmounts, !report.rows.isEmpty else { return nil }
        return ReportEngine.computeTotals(
            expenses: store.monthExpenses,
            categoriesById: store.categories.byId,
            includeFixed: store.includeFixed
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            PeriodNavView(
                title: relativeLabel ?? monthLabel,
                subtitle: relativeLabel != nil ? monthLabel : nil,
                unit: "month",
                canNext: canNext,
                onPrev: { store.reportMonth = PebbleDate.addMonths(store.reportMonth, by: -1) },
                onNext: { store.reportMonth = PebbleDate.addMonths(store.reportMonth, by: 1) }
            )
            .background(Theme.bg)

            GeometryReader { geo in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("Where is my money going?")
                            .font(.system(size: 21, weight: .bold))
                            .foregroundStyle(Theme.text)
                            .padding(.top, 16)
                            .padding(.bottom, 12)

                        if !store.monthExpenses.isEmpty {
                            VStack(spacing: 0) {
                                Toggle(isOn: $store.includeFixed) {
                                    Text("Include fixed costs")
                                        .font(.system(size: 16))
                                        .foregroundStyle(Theme.text)
                                }
                                .tint(Theme.accent)
                                .frame(minHeight: 44)

                                if !report.rows.isEmpty {
                                    Toggle(isOn: $store.showReportAmounts.animation(reduceMotion ? nil : .easeInOut(duration: 0.2))) {
                                        Text("Show amounts")
                                            .font(.system(size: 16))
                                            .foregroundStyle(Theme.text)
                                    }
                                    .tint(Theme.accent)
                                    .frame(minHeight: 44)
                                }
                            }
                            .padding(.bottom, 8)
                        }

                        if !report.rows.isEmpty {
                            if let totals {
                                let formattedTotal = Money.formatAmount(totals.totalAmount, currency: store.settings.currency)
                                HStack {
                                    Text("Total")
                                        .font(.system(size: 15.5))
                                        .foregroundStyle(Theme.muted)
                                    Spacer(minLength: 12)
                                    Text(formattedTotal)
                                        .font(.system(size: 20, weight: .semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(Theme.text)
                                }
                                .padding(.horizontal, 14)
                                .frame(minHeight: 52)
                                .background(
                                    Theme.surface,
                                    in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                                )
                                .padding(.bottom, 12)
                                .accessibilityElement(children: .combine)
                                .accessibilityLabel("Total spending for \(monthLabel), \(formattedTotal)")
                                .transition(.opacity)
                            }

                            VStack(spacing: 0) {
                                ForEach(report.rows) { row in
                                    let amountText: String? = totals.flatMap { t in
                                        t.byCategoryId[row.category.id].map {
                                            Money.formatAmount($0, currency: store.settings.currency)
                                        }
                                    }
                                    ReportBarRow(
                                        row: row,
                                        change: changes[row.category.id],
                                        amountText: amountText,
                                        onOpen: { openCategory = row.category }
                                    )
                                }
                            }

                            Text("Based on \(report.expenseCount) \(report.expenseCount == 1 ? "expense" : "expenses")")
                                .font(.system(size: 14))
                                .foregroundStyle(Theme.muted)
                                .padding(.top, 12)
                        } else if report.hiddenFixedCount > 0 {
                            Spacer(minLength: 24)
                            EmptyStateView(
                                title: "Only fixed costs so far",
                                hint: "Turn on “Include fixed costs” to see how they're shared out."
                            )
                            Spacer(minLength: 32)
                        } else {
                            Spacer(minLength: 24)
                            EmptyStateView(
                                title: "Nothing logged this month",
                                hint: "As you add expenses, you'll see which categories take the biggest share."
                            )
                            Spacer(minLength: 32)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 32)
                    .frame(maxWidth: Theme.maxContentWidth)
                    .frame(minHeight: geo.size.height, alignment: .top)
                    .frame(maxWidth: .infinity)
                }
                .scrollBounceBehavior(.basedOnSize)
                .horizontalSwipe(
                    canNext: canNext,
                    canPrev: true,
                    onNext: { store.reportMonth = PebbleDate.addMonths(store.reportMonth, by: 1) },
                    onPrev: { store.reportMonth = PebbleDate.addMonths(store.reportMonth, by: -1) }
                )
            }
        }
        .background(Theme.bg.ignoresSafeArea())
        .sheet(item: $openCategory) { category in
            CategoryExpensesSheet(
                category: category,
                monthLabel: monthLabel,
                expenses: store.monthExpenses.filter { $0.categoryId == category.id },
                currency: store.settings.currency
            )
        }
    }
}

private struct ReportBarRow: View {
    let row: ReportRow
    let change: String?
    let amountText: String?
    let onOpen: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    HStack(spacing: 6) {
                        if let emoji = row.category.emoji, !emoji.isEmpty {
                            Text(emoji)
                                .accessibilityHidden(true)
                        }
                        Text(row.category.name)
                            .font(.system(size: 16))
                            .foregroundStyle(Theme.text)
                            .lineLimit(1)
                        if row.category.isFixed {
                            Text("Fixed")
                                .font(.system(size: 11))
                                .foregroundStyle(Theme.muted)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Theme.chip, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if let amountText {
                        Text(amountText)
                            .font(.system(size: 16, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(Theme.text)
                            .fixedSize(horizontal: true, vertical: false)
                    } else {
                        HStack(spacing: 0) {
                            Text(row.label)
                                .font(.system(size: 16, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(Theme.text)
                            if let change {
                                Text(" · \(change)")
                                    .font(.system(size: 13.5))
                                    .foregroundStyle(Theme.muted)
                            }
                        }
                        .fixedSize(horizontal: true, vertical: false)
                    }
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Theme.chip)
                        Capsule()
                            .fill(Theme.accent)
                            .frame(width: max(4, geo.size.width * row.fraction))
                            .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: row.fraction)
                    }
                }
                .frame(height: 10)
                .accessibilityHidden(true)

                if amountText != nil {
                    HStack(spacing: 0) {
                        Text(row.label)
                            .font(.system(size: 13, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(Theme.muted)
                        if let change {
                            Text(" · \(change)")
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.muted)
                        }
                    }
                }
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }

    private var accessibilityLabel: String {
        let amountPart = amountText.map { ", \($0)" } ?? ""
        let changePart = change.map { ", \($0)" } ?? ""
        return "\(row.category.name)\(amountPart), \(row.label) of spending\(changePart). Show expenses"
    }
}
