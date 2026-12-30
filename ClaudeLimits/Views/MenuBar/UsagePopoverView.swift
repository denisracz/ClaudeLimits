//
//  UsagePopoverView.swift
//  ClaudeLimits
//
//  Created by Edd on 2025-11-14.
//

import SwiftUI
import AppKit

/// Usage popover view with detailed metrics
struct UsagePopoverView: View {
    @Bindable var appModel: AppModel
    let onRequestClose: (() -> Void)?
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Claude Usage")
                    .font(.title2)
                    .fontWeight(.bold)

                Spacer()

                // Refresh button
                Button(action: {
                    Task {
                        await appModel.refreshUsage(forceRefresh: true)
                    }
                }) {
                    if appModel.isRefreshing {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .buttonStyle(.plain)
                .disabled(appModel.isRefreshing)
                .help("Refresh usage data")
                .keyboardShortcut("r", modifiers: .command)
            }
            .padding()

            Divider()

            if let account = appModel.settings.accounts.first, appModel.settings.accounts.count == 1 {
                singleAccount(account, state: appModel.state(of: account))
            } else {
                accountCards
            }

            Divider()

            // Footer with settings button
            HStack {
                Button("Settings") {
                    openSettingsFront()
                }
                .buttonStyle(.plain)
                .keyboardShortcut(",", modifiers: .command)
                .accessibilityLabel("Open settings window")

                Spacer()

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.plain)
                .keyboardShortcut("q", modifiers: .command)
                .accessibilityLabel("Quit application")
            }
            .padding()
        }
        .frame(width: 320, height: appModel.settings.accounts.count == 1 ? 460 : nil)
        .background(Color(nsColor: .windowBackgroundColor))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Usage Dashboard")
    }

    /// Large cards, as long as there is only one account
    @ViewBuilder
    private func singleAccount(_ account: ClaudeAccount, state: AccountState) -> some View {
        // Error banner
        if let errorMessage = state.errorMessage {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                    Text(errorMessage)
                        .font(.callout)
                        .foregroundColor(.primary)

                    Spacer()
                }

                HStack(spacing: 8) {
                    // Retry button for recoverable errors
                    Button("Retry") {
                        Task {
                            await appModel.refreshUsage(forceRefresh: true)
                        }
                    }
                    .buttonStyle(.bordered)

                    // Only offer this when Claude rejected the current session
                    if state.isSessionExpired {
                        Button("Sign in again") {
                            Task {
                                await appModel.signInAgain(to: account)
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(appModel.isAddingAccounts)
                    }
                }
            }
            .padding()
            .background(Color.orange.opacity(0.1))

            Divider()
        }

        // Content
        if let usageData = state.usageData {
            ScrollView {
                VStack(spacing: 16) {
                    // Session usage card (hidden when the account has no 5-hour limit)
                    if let sessionUsage = usageData.sessionUsage {
                        UsageCardView(
                            title: "5-Hour Session",
                            usageLimit: sessionUsage,
                            icon: "gauge.with.dots.needle.67percent",
                            windowDuration: Constants.Pacing.sessionWindow
                        )
                    }

                    // Weekly usage card
                    UsageCardView(
                        title: "Weekly Usage",
                        usageLimit: usageData.weeklyUsage,
                        icon: "calendar",
                        windowDuration: Constants.Pacing.weeklyWindow
                    )

                    // Sonnet usage card (conditional rendering)
                    if appModel.settings.isSonnetUsageShown, let sonnetUsage = usageData.sonnetUsage {
                        UsageCardView(
                            title: "Weekly Sonnet",
                            usageLimit: sonnetUsage,
                            icon: "sparkles",
                            windowDuration: Constants.Pacing.weeklyWindow
                        )
                    }
                }
                .padding()
            }
        } else {
            // Loading state
            VStack(spacing: 16) {
                ProgressView()
                Text("Loading usage data...")
                    .font(.callout)
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding()
        }
    }

    private var accountCards: some View {
        ScrollView {
            VStack(spacing: 12) {
                ForEach(appModel.settings.accounts) { account in
                    AccountCardView(
                        account: account,
                        state: appModel.state(of: account),
                        isSonnetUsageShown: appModel.settings.isSonnetUsageShown,
                        isSelected: appModel.settings.menuBarAccountMode == .selected
                            ? account.id == appModel.selectedAccount?.id
                            : nil,
                        isSignInDisabled: appModel.isAddingAccounts,
                        onSelect: { appModel.selectAccount(account) },
                        onSignInAgain: {
                            Task {
                                await appModel.signInAgain(to: account)
                            }
                        }
                    )
                }
            }
            .padding()
        }
        // As high as the cards, scrolling only when there are many
        .frame(maxHeight: 440)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func openSettingsFront() {
        onRequestClose?()
        if let keyWindow = NSApp.keyWindow, keyWindow.level != .normal {
            keyWindow.orderOut(nil)
        }
        NSApp.activate(ignoringOtherApps: true)
        openSettings()
    }
}
