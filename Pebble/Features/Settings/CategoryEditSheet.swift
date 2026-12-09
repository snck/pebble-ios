import SwiftUI

struct CategoryEditSheet: View {
    let category: Category?
    let onSave: (CategoryInput) -> CategoryError?
    let onArchive: (() -> CategoryError?)?

    @Environment(\.dismiss) private var dismiss
    @FocusState private var nameFocused: Bool

    @State private var name: String
    @State private var emoji: String
    @State private var isFixed: Bool
    @State private var error: CategoryError?

    init(
        category: Category?,
        onSave: @escaping (CategoryInput) -> CategoryError?,
        onArchive: (() -> CategoryError?)? = nil
    ) {
        self.category = category
        self.onSave = onSave
        self.onArchive = onArchive
        _name = State(initialValue: category?.name ?? "")
        _emoji = State(initialValue: category?.emoji ?? "")
        _isFixed = State(initialValue: category?.isFixed ?? false)
    }

    private var canSave: Bool {
        !CategoryRules.normalizeCategoryName(name).isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Cancel") { dismiss() }
                    .foregroundStyle(Theme.accent)
                    .frame(minWidth: 64, minHeight: 44, alignment: .leading)

                Spacer()

                Text(category == nil ? "New category" : "Edit category")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.text)

                Spacer()

                Button("Save") { submit() }
                    .foregroundStyle(Theme.accent)
                    .opacity(canSave ? 1 : 0.4)
                    .disabled(!canSave)
                    .frame(minWidth: 64, minHeight: 44, alignment: .trailing)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Emoji")
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.muted)
                            TextField("🙂", text: $emoji)
                                .font(.system(size: 22))
                                .multilineTextAlignment(.center)
                                .frame(width: 72, height: 44)
                                .background(Theme.bg, in: RoundedRectangle(cornerRadius: Theme.inputRadius, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: Theme.inputRadius, style: .continuous)
                                        .stroke(Theme.line, lineWidth: 1)
                                )
                                .onChange(of: emoji) { _, newValue in
                                    let single = CategoryRules.lastGrapheme(newValue)
                                    if single != newValue {
                                        emoji = single
                                    }
                                }
                                .accessibilityLabel("Emoji")
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Name")
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.muted)
                            TextField("Category name", text: $name)
                                .font(.system(size: 16))
                                .foregroundStyle(Theme.text)
                                .padding(.horizontal, 12)
                                .frame(height: 44)
                                .background(Theme.bg, in: RoundedRectangle(cornerRadius: Theme.inputRadius, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: Theme.inputRadius, style: .continuous)
                                        .stroke(Theme.line, lineWidth: 1)
                                )
                                .focused($nameFocused)
                                .submitLabel(.done)
                                .onSubmit { submit() }
                                .onChange(of: name) { _, newValue in
                                    if newValue.count > CategoryRules.maxCategoryName {
                                        name = String(newValue.prefix(CategoryRules.maxCategoryName))
                                    }
                                    error = nil
                                }
                                .accessibilityLabel("Name")
                        }
                    }

                    Toggle(isOn: $isFixed) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Fixed cost")
                                .font(.system(size: 16))
                                .foregroundStyle(Theme.text)
                            Text("Rent, bills and the like. Left out of the report unless you include fixed costs. Applies to all months.")
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.muted)
                        }
                        .padding(.trailing, 8)
                    }
                    .tint(Theme.accent)

                    if let error {
                        Text(error.message)
                            .font(.system(size: 14.5))
                            .foregroundStyle(Theme.text)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Theme.chip, in: RoundedRectangle(cornerRadius: Theme.inputRadius, style: .continuous))
                    }

                    if let category, !category.archived, let onArchive {
                        Divider().overlay(Theme.line)
                            .padding(.top, 4)

                        VStack(alignment: .leading, spacing: 4) {
                            Button("Archive category") {
                                if let err = onArchive() {
                                    error = err
                                } else {
                                    dismiss()
                                }
                            }
                            .font(.system(size: 16))
                            .foregroundStyle(Theme.accent)
                            .frame(minHeight: 44, alignment: .leading)

                            Text("Its past expenses stay as they are. You can restore it any time.")
                                .font(.system(size: 13))
                                .foregroundStyle(Theme.muted)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
        }
        .background(Theme.surface.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onAppear {
            if category == nil {
                nameFocused = true
            }
        }
    }

    private func submit() {
        let input = CategoryInput(name: name, emoji: emoji, isFixed: isFixed)
        if let err = onSave(input) {
            error = err
        } else {
            dismiss()
        }
    }
}
