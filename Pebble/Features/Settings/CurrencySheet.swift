import SwiftUI

struct CurrencySheet: View {
    let current: String
    let onSelect: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var allCurrencies: [CurrencyOption] = Currencies.listCurrencies()

    private var filtered: [CurrencyOption] {
        let ordered = allCurrencies.filter { $0.code == current } + allCurrencies.filter { $0.code != current }
        return Currencies.filterCurrencies(ordered, query: query)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Color.clear.frame(width: 64, height: 44)
                Spacer()
                Text("Currency")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Spacer()
                Button("Done") { dismiss() }
                    .foregroundStyle(Theme.accent)
                    .frame(minWidth: 64, minHeight: 44, alignment: .trailing)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            // Search bar
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Theme.muted)
                TextField("Search currencies", text: $query)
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

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    Text("Amounts you've logged keep the numbers you typed. Switching to a currency without decimals rounds them to whole numbers.")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                        .padding(.vertical, 10)

                    VStack(spacing: 0) {
                        if filtered.isEmpty {
                            Text("No currency matches “\(query)”.")
                                .font(.system(size: 15))
                                .foregroundStyle(Theme.muted)
                                .padding(.horizontal, 14)
                                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                        } else {
                            ForEach(Array(filtered.enumerated()), id: \.element.code) { index, option in
                                if index > 0 {
                                    Divider().overlay(Theme.line)
                                }
                                Button {
                                    onSelect(option.code)
                                    dismiss()
                                } label: {
                                    HStack(spacing: 8) {
                                        Text(option.name)
                                            .font(.system(size: 16))
                                            .foregroundStyle(Theme.text)
                                            .frame(maxWidth: .infinity, alignment: .leading)

                                        Text(option.code)
                                            .font(.system(size: 14))
                                            .foregroundStyle(Theme.muted)

                                        Text(option.code == current ? "✓" : "")
                                            .font(.system(size: 16, weight: .semibold))
                                            .foregroundStyle(Theme.accent)
                                            .frame(width: 24)
                                    }
                                    .padding(.horizontal, 14)
                                    .frame(minHeight: 52)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .background(Theme.bg, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
        }
        .background(Theme.surface.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }
}
