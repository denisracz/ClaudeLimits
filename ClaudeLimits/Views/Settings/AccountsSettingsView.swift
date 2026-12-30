import SwiftUI

/// Settings block to add, title and remove accounts
struct AccountsSettingsView: View {
    @Bindable var appModel: AppModel

    @State private var isPastingSessionKey: Bool = false
    @State private var pastedSessionKey: String = ""
    @State private var summary: AccountImportSummary?
    @State private var problem: Error?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Accounts")
                    .font(.subheadline)

                Text("Sign in to each account in its own browser profile, stay signed in, then add it here.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ForEach(appModel.settings.accounts) { account in
                VStack(alignment: .leading, spacing: 4) {
                    accountRow(account)

                    // Below the row, because the text is too long to fit next to the button
                    if let errorMessage = appModel.state(of: account).errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            if isPastingSessionKey {
                pasteRow
            }

            HStack {
                Button("Add from Browser") {
                    add { try await appModel.addAccountsFromBrowser() }
                }
                .disabled(appModel.isAddingAccounts)

                Button("Paste Session Key…") {
                    isPastingSessionKey.toggle()
                    pastedSessionKey = ""
                }
                .disabled(appModel.isAddingAccounts)

                if appModel.isAddingAccounts {
                    ProgressView()
                        .controlSize(.small)
                }

                if let summary {
                    Label(summary.message, systemImage: summary.added.isEmpty ? "info.circle" : "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(summary.added.isEmpty ? Color.secondary : Color.green)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }

                Spacer()
            }
            .controlSize(.small)

            if let problem {
                problemMessage(problem)
            }

            if appModel.settings.accounts.count > 1 {
                Divider()
                menuBarPicker
            }
        }
        .padding()
        .background(.quaternary.opacity(0.3))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    // MARK: - Rows

    private func accountRow(_ account: ClaudeAccount) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                // Without a title the field shows the email address as placeholder
                TextField(account.email.isEmpty ? "Title" : account.email, text: Binding(
                    get: { account.title },
                    set: { appModel.setTitle($0, of: account) }
                ))
                    .textFieldStyle(.roundedBorder)
                    .accessibilityLabel("Account title")

                if let subtitle = account.subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .padding(.leading, 6)
                        .help(subtitle)
                }
            }
            .frame(width: 190)

            Spacer()

            accountStatus(account)

            Button {
                remove(account)
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .disabled(appModel.isAddingAccounts)
            .help("Remove this account")
            .accessibilityLabel("Remove \(account.displayName)")
        }
    }

    @ViewBuilder
    private func accountStatus(_ account: ClaudeAccount) -> some View {
        let state = appModel.state(of: account)
        if state.isSessionExpired {
            Button("Sign in again") {
                Task { await appModel.signInAgain(to: account) }
            }
            .controlSize(.small)
            .disabled(appModel.isAddingAccounts)
        } else if state.errorMessage == nil, state.usageData != nil {
            Label("Connected", systemImage: "checkmark.circle")
                .font(.caption)
                .foregroundStyle(.green)
        }
    }

    private var pasteRow: some View {
        HStack {
            SecureField("sk-ant-...", text: $pastedSessionKey)
                .textFieldStyle(.roundedBorder)
                .font(.system(.body, design: .monospaced))
                .onSubmit(addPasted)
                .accessibilityLabel("Session key")

            Button("Add", action: addPasted)
                .controlSize(.small)
                .disabled(pastedSessionKey.isEmpty || appModel.isAddingAccounts)
        }
    }

    private var menuBarPicker: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Menu Bar Shows")
                    .font(.subheadline)
                Text(appModel.settings.menuBarAccountMode.explanation)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Picker("Menu Bar Shows", selection: $appModel.settings.menuBarAccountMode) {
                ForEach(MenuBarAccountMode.allCases) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
            .frame(width: 160)
        }
    }

    private func problemMessage(_ problem: Error) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(problem.localizedDescription, systemImage: "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundStyle(.orange)
                .fixedSize(horizontal: false, vertical: true)

            if (problem as? SessionKeyImportError)?.offersFullDiskAccessSettings == true {
                Button("Open Full Disk Access") {
                    SystemSettingsOpener.openFullDiskAccess()
                }
                .controlSize(.small)
            }
        }
    }

    // MARK: - Actions

    private func addPasted() {
        guard !pastedSessionKey.isEmpty else { return }
        let sessionKey = pastedSessionKey
        add {
            let summary = try await appModel.addAccounts(fromPasted: sessionKey)
            pastedSessionKey = ""
            isPastingSessionKey = false
            return summary
        }
    }

    private func add(_ addAccounts: @escaping @MainActor () async throws -> AccountImportSummary) {
        summary = nil
        problem = nil
        Task {
            do {
                let summary = try await addAccounts()
                self.summary = summary
                problem = summary.problem
            } catch {
                problem = error
            }
        }
    }

    private func remove(_ account: ClaudeAccount) {
        summary = nil
        problem = nil
        Task {
            do {
                try await appModel.removeAccount(account)
            } catch {
                problem = error
            }
        }
    }
}
