import SwiftUI

struct CategoryPickerSheet: View {
    let categories: [Category]
    let selectedCategoryId: String?
    let onSelect: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var pickHaptic = 0

    private var filtered: [Category] {
        CategoryRules.filterCategories(categories, query: query)
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Color.clear.frame(width: 64, height: 44)
                Spacer()
                Text("Category")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Spacer()
                Button("Done") { dismiss() }
                    .foregroundStyle(Theme.accent)
                    .frame(minWidth: 64, minHeight: 44, alignment: .trailing)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            // Search bar (unfocused by default so the full list is immediately tappable)
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Theme.muted)
                TextField("Search categories", text: $query)
                    .font(.system(size: 16))
                    .foregroundStyle(Theme.text)
                    .autocorrectionDisabled()
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(Theme.muted)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 44)
            .background(Theme.bg, in: RoundedRectangle(cornerRadius: Theme.inputRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.inputRadius, style: .continuous)
                    .stroke(Theme.line, lineWidth: 1)
            )
            .padding(.horizontal, 16)
            .padding(.top, 4)
            .padding(.bottom, 12)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    VStack(spacing: 0) {
                        if filtered.isEmpty {
                            Text("No category matches “\(trimmedQuery)”.")
                                .font(.system(size: 15))
                                .foregroundStyle(Theme.muted)
                                .padding(.horizontal, 14)
                                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                        } else {
                            ForEach(Array(filtered.enumerated()), id: \.element.id) { index, category in
                                if index > 0 {
                                    Divider().overlay(Theme.line)
                                }
                                let isSelected = category.id == selectedCategoryId
                                Button {
                                    pickHaptic += 1
                                    onSelect(category.id)
                                    dismiss()
                                } label: {
                                    HStack(spacing: 8) {
                                        Text(category.emoji ?? "•")
                                            .font(.system(size: 19))
                                            .frame(width: 24)
                                            .accessibilityHidden(true)

                                        Text(category.name)
                                            .font(.system(size: 16))
                                            .foregroundStyle(Theme.text)
                                            .multilineTextAlignment(.leading)
                                            .frame(maxWidth: .infinity, alignment: .leading)

                                        if category.isFixed {
                                            Text("Fixed")
                                                .font(.system(size: 11))
                                                .foregroundStyle(Theme.muted)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(
                                                    Theme.chip,
                                                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                                                )
                                        }

                                        if category.archived {
                                            Text("Archived")
                                                .font(.system(size: 11))
                                                .foregroundStyle(Theme.muted)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(
                                                    Theme.chip,
                                                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                                                )
                                        }

                                        Text(isSelected ? "✓" : "")
                                            .font(.system(size: 16, weight: .semibold))
                                            .foregroundStyle(Theme.accent)
                                            .frame(width: 24)
                                            .accessibilityHidden(true)
                                    }
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .frame(minHeight: 52)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(isSelected ? .isSelected : [])
                            }
                        }
                    }
                    .background(Theme.bg, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Theme.surface.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.selection, trigger: pickHaptic)
    }
}
