import SwiftUI

struct PendingImport: Identifiable, Equatable {
    let id = UUID()
    let data: BackupData
    let exportedAt: String
    let currentExpensesCount: Int
    let currentCategoriesCount: Int
}

/// The app's one confirm step: replacing everything cannot be undone.
struct ImportConfirmSheet: View {
    let pending: PendingImport
    let onExportFirst: () -> Void
    let onConfirm: () -> Void

    @Environment(\.dismiss) private var dismiss

    private var formattedExportDate: String? {
        guard !pending.exportedAt.isEmpty else { return nil }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let parsed = iso.date(from: pending.exportedAt) ?? ISO8601DateFormatter().date(from: pending.exportedAt)
        guard let date = parsed else { return nil }
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = .none
        return df.string(from: date)
    }

    private func plural(_ n: Int, _ singular: String, _ plural: String) -> String {
        "\(n) \(n == 1 ? singular : plural)"
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Cancel") { dismiss() }
                    .foregroundStyle(Theme.accent)
                    .frame(minWidth: 64, minHeight: 44, alignment: .leading)
                Spacer()
                Text("Replace all data?")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Spacer()
                Color.clear.frame(width: 64, height: 44)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)

            VStack(spacing: 12) {
                let currentDesc = "\(plural(pending.currentExpensesCount, "expense", "expenses")) and \(plural(pending.currentCategoriesCount, "category", "categories"))"
                let incomingDesc = "\(plural(pending.data.expenses.count, "expense", "expenses")) and \(plural(pending.data.categories.count, "category", "categories"))"
                let exportedSuffix = formattedExportDate.map { " (exported \($0))" } ?? ""

                Text("Your \(currentDesc) on this device will be replaced with \(incomingDesc) from this backup\(exportedSuffix). This can't be undone.")
                    .font(.system(size: 15.5))
                    .foregroundStyle(Theme.text)
                    .lineSpacing(3)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    onConfirm()
                    dismiss()
                } label: {
                    Text("Replace with backup")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.accentContrast)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(Theme.accent, in: Capsule())
                }
                .buttonStyle(.plain)
                .padding(.top, 4)

                Button("Export current data first") {
                    onExportFirst()
                }
                .font(.system(size: 16))
                .foregroundStyle(Theme.accent)
                .frame(minHeight: 44)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 24)

            Spacer(minLength: 0)
        }
        .background(Theme.surface.ignoresSafeArea())
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}
