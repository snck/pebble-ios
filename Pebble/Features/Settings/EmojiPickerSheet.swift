import SwiftUI
import UIKit

struct EmojiPickerSheet: View {
    let selected: String
    let onSelect: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var customEmoji = ""
    @State private var pickHaptic = 0

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 6)

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                if !selected.isEmpty {
                    Button("Clear") {
                        onSelect("")
                        dismiss()
                    }
                    .foregroundStyle(Theme.accent)
                    .frame(minWidth: 64, minHeight: 44, alignment: .leading)
                } else {
                    Color.clear.frame(width: 64, height: 44)
                }

                Spacer()

                Text("Choose icon")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.text)

                Spacer()

                Button("Done") { dismiss() }
                    .foregroundStyle(Theme.accent)
                    .frame(minWidth: 64, minHeight: 44, alignment: .trailing)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            // Custom emoji input row (requests system Emoji keyboard when available)
            HStack(spacing: 10) {
                EmojiKeyboardTextField(
                    text: $customEmoji,
                    placeholder: "🙂",
                    onSubmit: applyCustomEmoji
                )
                .frame(width: 56, height: 44)
                .background(Theme.bg, in: RoundedRectangle(cornerRadius: Theme.inputRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.inputRadius, style: .continuous)
                        .stroke(Theme.line, lineWidth: 1)
                )
                .accessibilityLabel("Custom emoji")

                Text("Or type any emoji")
                    .font(.system(size: 14.5))
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if !customEmoji.isEmpty {
                    Button("Use") {
                        applyCustomEmoji()
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.accentContrast)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 36)
                    .background(Theme.accent, in: Capsule())
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 10)

            Divider().overlay(Theme.line)

            // Curated emoji sections
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(CategoryEmojiCatalog.sections) { section in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(section.title.uppercased())
                                .font(.system(size: 12, weight: .semibold))
                                .tracking(0.5)
                                .foregroundStyle(Theme.muted)

                            LazyVGrid(columns: columns, spacing: 8) {
                                ForEach(section.emojis, id: \.self) { emoji in
                                    let isSelected = emoji == selected
                                    Button {
                                        pickHaptic += 1
                                        onSelect(emoji)
                                        dismiss()
                                    } label: {
                                        Text(emoji)
                                            .font(.system(size: 26))
                                            .frame(maxWidth: .infinity, minHeight: 46)
                                            .background(
                                                isSelected ? Theme.accent.opacity(0.16) : Theme.bg,
                                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            )
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                    .stroke(isSelected ? Theme.accent : .clear, lineWidth: 2)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(emoji)
                                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 28)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Theme.surface.ignoresSafeArea())
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.selection, trigger: pickHaptic)
    }

    private func applyCustomEmoji() {
        let single = CategoryRules.lastGrapheme(customEmoji)
        guard !single.isEmpty else { return }
        pickHaptic += 1
        onSelect(single)
        dismiss()
    }
}

/// UIKit `UITextField` wrapper that prefers the system Emoji keyboard when enabled.
private struct EmojiKeyboardTextField: UIViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let onSubmit: () -> Void

    func makeUIView(context: Context) -> SystemEmojiTextField {
        let field = SystemEmojiTextField()
        field.textAlignment = .center
        field.font = .systemFont(ofSize: 22)
        field.placeholder = placeholder
        field.returnKeyType = .done
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.delegate = context.coordinator
        field.addTarget(context.coordinator, action: #selector(Coordinator.textChanged(_:)), for: .editingChanged)
        return field
    }

    func updateUIView(_ uiView: SystemEmojiTextField, context: Context) {
        if uiView.text != text {
            uiView.text = text
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    @MainActor
    final class Coordinator: NSObject, UITextFieldDelegate {
        let parent: EmojiKeyboardTextField

        init(_ parent: EmojiKeyboardTextField) {
            self.parent = parent
        }

        @objc func textChanged(_ sender: UITextField) {
            let single = CategoryRules.lastGrapheme(sender.text ?? "")
            if sender.text != single {
                sender.text = single
            }
            parent.text = single
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            parent.onSubmit()
            return true
        }
    }
}

private final class SystemEmojiTextField: UITextField {
    override var textInputContextIdentifier: String? { "" }

    override var textInputMode: UITextInputMode? {
        for mode in UITextInputMode.activeInputModes where mode.primaryLanguage == "emoji" {
            return mode
        }
        return super.textInputMode
    }
}
