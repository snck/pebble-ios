import SwiftUI

enum ExpenseSheetTarget: Identifiable, Equatable {
    case add(date: String)
    case edit(expense: Expense)

    var id: String {
        switch self {
        case let .add(date): return "add-\(date)"
        case let .edit(expense): return "edit-\(expense.id)"
        }
    }
}

struct ExpenseSheet: View {
    let target: ExpenseSheetTarget
    let categories: [Category]
    let categoriesById: [String: Category]
    let currency: String
    let today: String
    let onSave: (ExpenseInput, String?) -> Void
    let onDelete: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @FocusState private var amountFocused: Bool

    @State private var amountText: String
    @State private var selectedCategoryId: String?
    @State private var selectedDate: Date
    @State private var note: String
    @State private var chipHaptic = 0
    @State private var pickingCategory = false

    init(
        target: ExpenseSheetTarget,
        categories: [Category],
        categoriesById: [String: Category],
        currency: String,
        today: String,
        onSave: @escaping (ExpenseInput, String?) -> Void,
        onDelete: @escaping (String) -> Void
    ) {
        self.target = target
        self.categories = categories
        self.categoriesById = categoriesById
        self.currency = currency
        self.today = today
        self.onSave = onSave
        self.onDelete = onDelete

        switch target {
        case let .add(date):
            _amountText = State(initialValue: "")
            _selectedCategoryId = State(initialValue: nil)
            _selectedDate = State(initialValue: PebbleDate.fromISO(date) ?? Date())
            _note = State(initialValue: "")
        case let .edit(expense):
            _amountText = State(initialValue: Money.toAmountInput(expense.amount, currency: currency))
            _selectedCategoryId = State(initialValue: expense.categoryId)
            _selectedDate = State(initialValue: PebbleDate.fromISO(expense.date) ?? Date())
            _note = State(initialValue: expense.note ?? "")
        }
    }

    private var isEditing: Bool {
        if case .edit = target { return true }
        return false
    }

    private var editingId: String? {
        if case let .edit(expense) = target { return expense.id }
        return nil
    }

    private var chips: [Category] {
        if case let .edit(expense) = target,
           let cat = categoriesById[expense.categoryId],
           cat.archived {
            return categories + [cat]
        }
        return categories
    }

    private var parsedAmount: Int64? {
        Money.parseAmount(amountText, currency: currency)
    }

    private var dateISO: String {
        PebbleDate.toISO(selectedDate)
    }

    private var todayDate: Date {
        PebbleDate.fromISO(today) ?? Date()
    }

    private var canSave: Bool {
        parsedAmount != nil && selectedCategoryId != nil && dateISO <= today
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Button("Cancel") {
                    dismiss()
                }
                .foregroundStyle(Theme.accent)
                .frame(minWidth: 64, minHeight: 44, alignment: .leading)

                Spacer()

                Text(isEditing ? "Edit expense" : "New expense")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.text)

                Spacer()

                if let editingId {
                    Button("Delete") {
                        onDelete(editingId)
                        dismiss()
                    }
                    .foregroundStyle(Theme.accent)
                    .frame(minWidth: 64, minHeight: 44, alignment: .trailing)
                } else {
                    Color.clear.frame(width: 64, height: 44)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            // Amount field (always visible above scroll area)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Money.currencySymbol(for: currency))
                    .font(.system(size: 24))
                    .foregroundStyle(Theme.muted)

                TextField("0", text: $amountText)
                    .font(.system(size: 40, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(Theme.text)
                    .keyboardType(Money.fractionDigits(for: currency) == 0 ? .numberPad : .decimalPad)
                    .focused($amountFocused)
                    .accessibilityLabel("Amount")
            }
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 12)
            .contentShape(Rectangle())
            .onTapGesture { amountFocused = true }

            // Category chips (capped to 3 rows with "More ›" overflow) + Date & Note
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    CategoryChipsSection(
                        chips: chips,
                        selectedCategoryId: selectedCategoryId,
                        onSelect: { categoryId in
                            selectedCategoryId = categoryId
                            chipHaptic += 1
                        },
                        onOpenMore: {
                            amountFocused = false
                            pickingCategory = true
                        }
                    )
                    .sensoryFeedback(.selection, trigger: chipHaptic)

                    HStack(spacing: 8) {
                        DatePicker(
                            "Date",
                            selection: $selectedDate,
                            in: ...todayDate,
                            displayedComponents: .date
                        )
                        .labelsHidden()
                        .datePickerStyle(.compact)
                        .tint(Theme.accent)
                        .padding(.horizontal, 8)
                        .frame(minHeight: 44)
                        .background(Theme.bg, in: RoundedRectangle(cornerRadius: Theme.inputRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.inputRadius, style: .continuous)
                                .stroke(Theme.line, lineWidth: 1)
                        )
                        .accessibilityLabel("Date")

                        TextField("Note (optional)", text: $note)
                            .font(.system(size: 16))
                            .foregroundStyle(Theme.text)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                            .background(Theme.bg, in: RoundedRectangle(cornerRadius: Theme.inputRadius, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: Theme.inputRadius, style: .continuous)
                                    .stroke(Theme.line, lineWidth: 1)
                            )
                            .submitLabel(.done)
                            .onSubmit { saveIfValid() }
                            .accessibilityLabel("Note")
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }
            .scrollDismissesKeyboard(.interactively)

            // Pinned Save button
            Button {
                saveIfValid()
            } label: {
                Text("Save")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.accentContrast)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(Theme.accent, in: RoundedRectangle(cornerRadius: Theme.buttonRadius, style: .continuous))
                    .opacity(canSave ? 1 : 0.4)
            }
            .buttonStyle(.plain)
            .disabled(!canSave)
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 12)
        }
        .background(Theme.surface.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $pickingCategory) {
            CategoryPickerSheet(
                categories: chips,
                selectedCategoryId: selectedCategoryId,
                onSelect: { categoryId in
                    selectedCategoryId = categoryId
                }
            )
        }
        .onAppear {
            if !isEditing {
                amountFocused = true
            }
        }
    }

    private func saveIfValid() {
        guard let amount = parsedAmount, let categoryId = selectedCategoryId, dateISO <= today else {
            return
        }
        onSave(ExpenseInput(amount: amount, categoryId: categoryId, date: dateISO, note: note), editingId)
        dismiss()
    }
}

// MARK: - Bounded Category Chips

private struct CategoryChipsSection: View {
    private static let chipSpacing: CGFloat = 6
    private static let maxRows = 3

    let chips: [Category]
    let selectedCategoryId: String?
    let onSelect: (String) -> Void
    let onOpenMore: () -> Void

    @State private var containerWidth: CGFloat = 0
    @State private var measuredChipWidths: [String: CGFloat] = [:]
    @State private var measuredMoreWidth: CGFloat = 0

    private var packing: CategoryRules.ChipPacking {
        guard containerWidth > 0, measuredMoreWidth > 0 else {
            return CategoryRules.ChipPacking(visibleIndices: Array(chips.indices), showMore: false)
        }
        let widths = chips.map { Double(measuredChipWidths[$0.id] ?? 0) }
        guard !widths.contains(0) else {
            return CategoryRules.ChipPacking(visibleIndices: Array(chips.indices), showMore: false)
        }
        let selectedIndex = selectedCategoryId.flatMap { id in
            chips.firstIndex(where: { $0.id == id })
        }
        return CategoryRules.packCategoryChips(
            widths: widths,
            moreWidth: Double(measuredMoreWidth),
            selectedIndex: selectedIndex,
            maxWidth: Double(containerWidth),
            spacing: Double(Self.chipSpacing),
            maxRows: Self.maxRows
        )
    }

    var body: some View {
        let currentPacking = packing
        let visibleCategories = currentPacking.visibleIndices.map { chips[$0] }

        FlowLayout(spacing: Self.chipSpacing) {
            ForEach(visibleCategories) { category in
                let selected = category.id == selectedCategoryId
                Button {
                    onSelect(category.id)
                } label: {
                    CategoryChipLabel(category: category, selected: selected)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }

            if currentPacking.showMore {
                Button {
                    onOpenMore()
                } label: {
                    MoreCategoryChipLabel()
                }
                .buttonStyle(.plain)
                .accessibilityLabel("More categories")
                .accessibilityHint("Shows all categories")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { width in
            if abs(width - containerWidth) > 0.5 {
                containerWidth = width
            }
        }
        .background(
            ZStack(alignment: .topLeading) {
                ForEach(chips) { category in
                    CategoryChipLabel(category: category, selected: false)
                        .fixedSize()
                        .onGeometryChange(for: CGFloat.self) { proxy in
                            proxy.size.width
                        } action: { width in
                            if abs((measuredChipWidths[category.id] ?? 0) - width) > 0.5 {
                                measuredChipWidths[category.id] = width
                            }
                        }
                }
                MoreCategoryChipLabel()
                    .fixedSize()
                    .onGeometryChange(for: CGFloat.self) { proxy in
                        proxy.size.width
                    } action: { width in
                        if abs(width - measuredMoreWidth) > 0.5 {
                            measuredMoreWidth = width
                        }
                    }
            }
            .opacity(0)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
        )
    }
}

private struct CategoryChipLabel: View {
    let category: Category
    let selected: Bool

    var body: some View {
        HStack(spacing: 4) {
            if let emoji = category.emoji, !emoji.isEmpty {
                Text(emoji)
                    .accessibilityHidden(true)
            }
            Text(category.name)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .font(.system(size: 14.5))
        .foregroundStyle(selected ? Theme.accentContrast : Theme.text)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            selected ? Theme.accent : Theme.chip,
            in: Capsule()
        )
    }
}

private struct MoreCategoryChipLabel: View {
    var body: some View {
        HStack(spacing: 3) {
            Text("More")
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .accessibilityHidden(true)
        }
        .font(.system(size: 14.5, weight: .medium))
        .foregroundStyle(Theme.accent)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Theme.surface, in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(Theme.accent.opacity(0.4), lineWidth: 1)
        )
    }
}
