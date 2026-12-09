import SwiftUI
import UIKit
import UniformTypeIdentifiers

private enum CategorySheetMode: Identifiable {
    case new
    case edit(Category)

    var id: String {
        switch self {
        case .new: return "new"
        case let .edit(cat): return cat.id
        }
    }

    var category: Category? {
        switch self {
        case .new: return nil
        case let .edit(cat): return cat
        }
    }
}

struct SettingsScreen: View {
    @Bindable var store: PebbleStore

    @State private var categorySheet: CategorySheetMode?
    @State private var reordering = false
    @State private var archivedExpanded = false
    @State private var choosingCurrency = false
    @State private var restoreError: CategoryError?
    @State private var importingFile = false
    @State private var pendingImport: PendingImport?
    @State private var dataMessage: String?

    var body: some View {
        VStack(spacing: 0) {
            Text("Settings")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(Theme.bg)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    categoriesSection
                    currencySection
                    dataSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 32)
                .frame(maxWidth: Theme.maxContentWidth)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Theme.bg.ignoresSafeArea())
        .sheet(item: $categorySheet) { mode in
            CategoryEditSheet(
                category: mode.category,
                onSave: { input in
                    if let existing = mode.category {
                        return store.updateCategory(id: existing.id, input: input)
                    } else {
                        return store.addCategory(input)
                    }
                },
                onArchive: mode.category.map { cat in
                    { store.archiveCategory(id: cat.id) }
                }
            )
        }
        .sheet(isPresented: $choosingCurrency) {
            CurrencySheet(current: store.settings.currency) { code in
                store.setCurrency(code)
            }
        }
        .sheet(item: $pendingImport) { pending in
            ImportConfirmSheet(
                pending: pending,
                onExportFirst: { exportBackup() },
                onConfirm: { confirmImport(pending) }
            )
        }
        .fileImporter(
            isPresented: $importingFile,
            allowedContentTypes: [.json],
            allowsMultipleSelection: false
        ) { result in
            handleFileImport(result)
        }
    }

    // MARK: - Sections

    private var categoriesSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("CATEGORIES")
                    .font(.system(size: 13, weight: .semibold))
                    .tracking(0.5)
                    .foregroundStyle(Theme.muted)
                Spacer()
                Button(reordering ? "Done" : "Reorder") {
                    reordering.toggle()
                }
                .font(.system(size: 15.5))
                .foregroundStyle(Theme.accent)
                .frame(minHeight: 44)
            }

            VStack(spacing: 0) {
                ForEach(Array(store.categories.active.enumerated()), id: \.element.id) { index, category in
                    if index > 0 {
                        Divider().overlay(Theme.line)
                    }
                    if reordering {
                        HStack(spacing: 4) {
                            CategoryRowLabel(category: category)
                            Spacer(minLength: 8)
                            Button {
                                store.moveCategory(id: category.id, direction: -1)
                            } label: {
                                Image(systemName: "chevron.up")
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundStyle(Theme.text)
                                    .opacity(index == 0 ? 0.25 : 1)
                                    .frame(width: 44, height: 44)
                                    .contentShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .disabled(index == 0)
                            .accessibilityLabel("Move \(category.name) up")

                            Button {
                                store.moveCategory(id: category.id, direction: 1)
                            } label: {
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundStyle(Theme.text)
                                    .opacity(index == store.categories.active.count - 1 ? 0.25 : 1)
                                    .frame(width: 44, height: 44)
                                    .contentShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .disabled(index == store.categories.active.count - 1)
                            .accessibilityLabel("Move \(category.name) down")
                        }
                        .padding(.leading, 14)
                        .padding(.trailing, 6)
                        .frame(minHeight: 52)
                    } else {
                        Button {
                            categorySheet = .edit(category)
                        } label: {
                            HStack(spacing: 8) {
                                CategoryRowLabel(category: category)
                                Spacer(minLength: 8)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(Theme.muted)
                            }
                            .padding(.horizontal, 14)
                            .frame(minHeight: 52)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }

                if !reordering {
                    Divider().overlay(Theme.line)
                    Button {
                        categorySheet = .new
                    } label: {
                        Text("+ Add category")
                            .font(.system(size: 16))
                            .foregroundStyle(Theme.accent)
                            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                            .padding(.horizontal, 14)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))

            if !store.categories.archived.isEmpty {
                DisclosureGroup(isExpanded: $archivedExpanded) {
                    VStack(spacing: 0) {
                        ForEach(Array(store.categories.archived.enumerated()), id: \.element.id) { index, category in
                            if index > 0 {
                                Divider().overlay(Theme.line)
                            }
                            HStack(spacing: 8) {
                                CategoryRowLabel(category: category)
                                Spacer(minLength: 8)
                                Button("Restore") {
                                    restoreError = store.restoreCategory(id: category.id)
                                }
                                .font(.system(size: 15.5))
                                .foregroundStyle(Theme.accent)
                                .frame(minWidth: 64, minHeight: 44, alignment: .trailing)
                            }
                            .padding(.horizontal, 14)
                            .frame(minHeight: 52)
                        }
                    }
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
                    .padding(.top, 4)

                    if let restoreError {
                        Text("\(restoreError.message) Rename one of them first.")
                            .font(.system(size: 14.5))
                            .foregroundStyle(Theme.text)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Theme.chip, in: RoundedRectangle(cornerRadius: Theme.inputRadius, style: .continuous))
                            .padding(.top, 8)
                    }
                } label: {
                    Text("Archived (\(store.categories.archived.count))")
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.muted)
                        .frame(minHeight: 44, alignment: .leading)
                }
                .tint(Theme.muted)
                .padding(.top, 8)
            }
        }
    }

    private var currencySection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("CURRENCY")
                .font(.system(size: 13, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(Theme.muted)
                .frame(minHeight: 36, alignment: .leading)

            Button {
                choosingCurrency = true
            } label: {
                HStack(spacing: 8) {
                    Text(Currencies.localizedName(for: store.settings.currency))
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.text)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Text(store.settings.currency)
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.muted)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.muted)
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 52)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private var dataSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("YOUR DATA")
                .font(.system(size: 13, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(Theme.muted)
                .frame(minHeight: 36, alignment: .leading)

            VStack(spacing: 0) {
                Button {
                    exportBackup()
                } label: {
                    Text("Export backup")
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.text)
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                        .padding(.horizontal, 14)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Divider().overlay(Theme.line)

                Button {
                    dataMessage = nil
                    importingFile = true
                } label: {
                    Text("Import backup")
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.text)
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                        .padding(.horizontal, 14)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))

            Text("Everything is stored only on this device. Export a backup now and then, and keep it somewhere safe.")
                .font(.system(size: 13))
                .foregroundStyle(Theme.muted)
                .padding(.horizontal, 4)
                .padding(.top, 8)

            if let dataMessage {
                Text(dataMessage)
                    .font(.system(size: 14.5))
                    .foregroundStyle(Theme.text)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.chip, in: RoundedRectangle(cornerRadius: Theme.inputRadius, style: .continuous))
                    .padding(.top, 10)
            }
        }
    }

    // MARK: - Backup actions

    private func exportBackup() {
        guard let data = store.exportBackupData() else { return }
        let json = BackupCodec.serializeBackup(data)
        let fileName = BackupCodec.backupFileName(today: store.today)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        do {
            try Data(json.utf8).write(to: url, options: .atomic)
            ShareSheetPresenter.present(fileURL: url)
        } catch {
            dataMessage = "Couldn't create backup file."
        }
    }

    private func handleFileImport(_ result: Result<[URL], Error>) {
        guard case let .success(urls) = result, let url = urls.first else { return }
        let didAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didAccess { url.stopAccessingSecurityScopedResource() }
        }
        guard let fileData = try? Data(contentsOf: url),
              let text = String(data: fileData, encoding: .utf8)
        else {
            dataMessage = "This file isn't a Pebble backup."
            return
        }

        switch BackupCodec.parseBackup(text) {
        case let .failure(errorMessage):
            dataMessage = errorMessage
        case let .ok(backupData, exportedAt):
            let current = store.exportBackupData()
            pendingImport = PendingImport(
                data: backupData,
                exportedAt: exportedAt,
                currentExpensesCount: current?.expenses.count ?? 0,
                currentCategoriesCount: current?.categories.count ?? 0
            )
        }
    }

    private func confirmImport(_ pending: PendingImport) {
        do {
            try store.replaceAll(with: pending.data)
            let n = pending.data.expenses.count
            dataMessage = "Backup restored: \(n) \(n == 1 ? "expense" : "expenses")."
        } catch {
            dataMessage = "Couldn't restore backup."
        }
    }
}

private struct CategoryRowLabel: View {
    let category: Category

    var body: some View {
        HStack(spacing: 8) {
            Text(category.emoji ?? "•")
                .font(.system(size: 19))
                .frame(width: 24)
                .accessibilityHidden(true)

            Text(category.name)
                .font(.system(size: 16))
                .foregroundStyle(Theme.text)
                .lineLimit(1)

            if category.isFixed {
                Text("Fixed")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.muted)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Theme.chip, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
        }
    }
}

@MainActor
private enum ShareSheetPresenter {
    static func present(fileURL: URL) {
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }),
              let root = scene.windows.first(where: \.isKeyWindow)?.rootViewController
        else { return }

        var top = root
        while let presented = top.presentedViewController {
            top = presented
        }

        let activity = UIActivityViewController(activityItems: [fileURL], applicationActivities: nil)
        if let popover = activity.popoverPresentationController {
            popover.sourceView = top.view
            popover.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.midY, width: 1, height: 1)
            popover.permittedArrowDirections = []
        }
        top.present(activity, animated: true)
    }
}
