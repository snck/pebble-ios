import SwiftUI

struct WeekScreen: View {
    @Bindable var store: PebbleStore

    @State private var sheetTarget: ExpenseSheetTarget?
    @State private var deletedExpense: Expense?
    @State private var saveHaptic = 0
    @State private var noSpendHaptic = 0

    private var weekStart: String { store.weekStart }
    private var canNextWeek: Bool { !PebbleDate.isCurrentWeek(weekStart, today: store.today) }
    private var canNextDay: Bool { store.selectedDate < store.today }

    private var loggedDates: Set<String> {
        Set(store.weekExpenses.map(\.date))
    }

    private var selectedDayExpenses: [Expense] {
        store.weekExpenses.filter { $0.date == store.selectedDate }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                // Sticky header: period nav + 7-day calendar strip
                VStack(spacing: 0) {
                    let range = PebbleDate.formatWeekRange(weekStart: weekStart)
                    let relative = PebbleDate.relativeWeekName(weekStart, today: store.today)

                    PeriodNavView(
                        title: relative ?? range,
                        subtitle: relative != nil ? range : nil,
                        unit: "week",
                        canNext: canNextWeek,
                        onPrev: { store.selectedDate = PebbleDate.shiftWeeks(store.selectedDate, weeks: -1, today: store.today) },
                        onNext: { store.selectedDate = PebbleDate.shiftWeeks(store.selectedDate, weeks: 1, today: store.today) }
                    )

                    WeekStripView(
                        weekStart: weekStart,
                        today: store.today,
                        selectedDate: store.selectedDate,
                        loggedDates: loggedDates,
                        noSpendDates: store.weekNoSpendDates,
                        onSelect: { store.selectedDate = $0 }
                    )
                    .horizontalSwipe(
                        canNext: canNextWeek,
                        canPrev: true,
                        prioritize: true,
                        onNext: { store.selectedDate = PebbleDate.shiftWeeks(store.selectedDate, weeks: 1, today: store.today) },
                        onPrev: { store.selectedDate = PebbleDate.shiftWeeks(store.selectedDate, weeks: -1, today: store.today) }
                    )
                }
                .background(Theme.bg)

                // Swipeable day content filling remaining vertical space
                GeometryReader { geo in
                    ScrollView {
                        ExpenseListView(
                            date: store.selectedDate,
                            today: store.today,
                            expenses: selectedDayExpenses,
                            isNoSpend: store.weekNoSpendDates.contains(store.selectedDate),
                            categoriesById: store.categories.byId,
                            currency: store.settings.currency,
                            onEdit: { expense in
                                sheetTarget = .edit(expense: expense)
                            },
                            onMarkNoSpend: { date in
                                store.markNoSpend(date: date)
                                noSpendHaptic += 1
                            },
                            onUnmarkNoSpend: { date in
                                store.unmarkNoSpend(date: date)
                            }
                        )
                        .padding(.horizontal, 16)
                        .padding(.bottom, 104)
                        .frame(maxWidth: Theme.maxContentWidth)
                        .frame(minHeight: geo.size.height, alignment: .top)
                        .frame(maxWidth: .infinity)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .horizontalSwipe(
                        canNext: canNextDay,
                        canPrev: true,
                        onNext: { store.selectedDate = PebbleDate.addDays(store.selectedDate, by: 1) },
                        onPrev: { store.selectedDate = PebbleDate.addDays(store.selectedDate, by: -1) }
                    )
                }
            }
            .background(Theme.bg.ignoresSafeArea())

            // Bottom overlay: UndoToast (leading) + Floating Add Button (trailing)
            HStack(alignment: .bottom, spacing: 12) {
                if let deleted = deletedExpense {
                    UndoToastView(
                        message: "Expense deleted",
                        onUndo: {
                            let toRestore = deleted
                            deletedExpense = nil
                            store.restoreExpense(toRestore)
                        },
                        onDismiss: {
                            if deletedExpense?.id == deleted.id {
                                deletedExpense = nil
                            }
                        }
                    )
                    .id(deleted.id)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                Spacer(minLength: 8)

                Button {
                    sheetTarget = .add(date: store.selectedDate)
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 28, weight: .regular))
                        .foregroundStyle(Theme.accentContrast)
                        .frame(width: 64, height: 64)
                        .background(Theme.accent, in: Circle())
                        .shadow(color: Theme.shadow, radius: 12, y: 6)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add expense")
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
            .frame(maxWidth: Theme.maxContentWidth)
            .animation(.easeOut(duration: 0.2), value: deletedExpense?.id)
        }
        .sensoryFeedback(.success, trigger: saveHaptic)
        .sensoryFeedback(.impact(flexibility: .soft), trigger: noSpendHaptic)
        .sheet(item: $sheetTarget) { target in
            ExpenseSheet(
                target: target,
                categories: store.categories.active,
                categoriesById: store.categories.byId,
                currency: store.settings.currency,
                today: store.today,
                onSave: { input, editingId in
                    store.saveExpense(input, editingId: editingId)
                    saveHaptic += 1
                },
                onDelete: { id in
                    if let deleted = store.deleteExpense(id: id) {
                        deletedExpense = deleted
                    }
                }
            )
        }
    }
}
