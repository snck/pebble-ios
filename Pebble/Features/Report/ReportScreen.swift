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

    private var totals: ReportTotals? {
        guard store.reportVisibility.hasAnyRevealed, !report.rows.isEmpty else { return nil }
        return ReportEngine.computeTotals(
            expenses: store.monthExpenses,
            categoriesById: store.categories.byId,
            includeFixed: store.includeFixed
        )
    }

    private var includeFixedBinding: Binding<Bool> {
        Binding(
            get: { store.includeFixed },
            set: { newValue in
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                    store.includeFixed = newValue
                }
            }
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
                            Toggle(isOn: includeFixedBinding) {
                                Text("Include fixed costs")
                                    .font(.system(size: 16))
                                    .foregroundStyle(Theme.text)
                            }
                            .tint(Theme.accent)
                            .frame(minHeight: 44)
                            .padding(.bottom, 8)
                        }

                        if !report.rows.isEmpty {
                            Text("Tap any category to see its amount.")
                                .font(.system(size: 13.5))
                                .foregroundStyle(Theme.muted)
                                .padding(.bottom, 8)

                            VStack(spacing: 0) {
                                ForEach(report.rows) { row in
                                    let isRevealed = store.reportVisibility.revealedCategoryIds.contains(row.category.id)
                                    let revealedAmount: String? = isRevealed
                                        ? totals?.byCategoryId[row.category.id].map {
                                            Money.formatAmount($0, currency: store.settings.currency)
                                        }
                                        : nil

                                    ReportBarRow(
                                        row: row,
                                        revealedAmount: revealedAmount,
                                        onToggleAmount: {
                                            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                                                store.toggleReportCategoryAmount(id: row.category.id)
                                            }
                                        },
                                        onOpenExpenses: {
                                            openCategory = row.category
                                        }
                                    )
                                }
                            }

                            let revealedMonthlyTotal: String? = store.reportVisibility.isMonthlyTotalRevealed
                                ? totals.map { Money.formatAmount($0.totalAmount, currency: store.settings.currency) }
                                : nil

                            MonthlyTotalCard(
                                includeFixed: store.includeFixed,
                                revealedTotal: revealedMonthlyTotal,
                                onToggle: {
                                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
                                        store.toggleReportMonthlyTotal()
                                    }
                                }
                            )
                            .padding(.top, 16)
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
    let revealedAmount: String?
    let onToggleAmount: () -> Void
    let onOpenExpenses: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: onToggleAmount) {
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

                    Text(row.label)
                        .font(.system(size: 16, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Theme.text)
                        .fixedSize(horizontal: true, vertical: false)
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

                if let revealedAmount {
                    Text(revealedAmount)
                        .font(.system(size: 13.5))
                        .monospacedDigit()
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .transition(.opacity)
                }
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 12, style: .continuous))
        .contextMenu {
            Button(action: onOpenExpenses) {
                Label("View expenses", systemImage: "list.bullet")
            }
        }
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint(revealedAmount == nil ? "Double-tap to reveal amount" : "Double-tap to hide amount")
        .accessibilityAction(named: "View expenses", onOpenExpenses)
        .accessibilityIdentifier("report-category-row-\(row.category.name)")
    }

    private var accessibilityLabel: String {
        let fixedPart = row.category.isFixed ? ", fixed cost" : ""
        let amountPart = revealedAmount.map { ", \($0)" } ?? ""
        return "\(row.category.name)\(fixedPart), \(row.label) of spending\(amountPart)"
    }
}

private struct MonthlyTotalCard: View {
    let includeFixed: Bool
    let revealedTotal: String?
    let onToggle: () -> Void

    private var scopeCaption: String {
        includeFixed ? "Including fixed costs" : "Excluding fixed costs"
    }

    var body: some View {
        Button(action: onToggle) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Monthly total")
                        .font(.system(size: 15.5, weight: .medium))
                        .foregroundStyle(Theme.text)
                    Text(scopeCaption)
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                }

                Spacer(minLength: 12)

                HStack(spacing: 6) {
                    if let revealedTotal {
                        Text(revealedTotal)
                            .font(.system(size: 16, weight: .semibold))
                            .monospacedDigit()
                            .foregroundStyle(Theme.text)
                            .fixedSize(horizontal: true, vertical: false)
                        Image(systemName: "eye.slash")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Theme.muted)
                            .accessibilityHidden(true)
                    } else {
                        Text("Reveal")
                            .font(.system(size: 14.5, weight: .medium))
                            .foregroundStyle(Theme.muted)
                        Image(systemName: "eye")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Theme.muted)
                            .accessibilityHidden(true)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(minHeight: 56)
            .background(
                Theme.surface,
                in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
            )
            .contentShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityValue(revealedTotal == nil ? "Hidden" : "")
        .accessibilityHint(revealedTotal == nil ? "Double-tap to reveal amount" : "Double-tap to hide amount")
        .accessibilityIdentifier("report-monthly-total")
    }

    private var accessibilityLabel: String {
        if let revealedTotal {
            return "Monthly total, \(scopeCaption), \(revealedTotal)"
        }
        return "Monthly total, \(scopeCaption)"
    }
}
