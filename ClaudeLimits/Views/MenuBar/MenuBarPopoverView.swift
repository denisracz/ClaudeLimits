//
//  MenuBarPopoverView.swift
//  ClaudeLimits
//
//  Created by Edd on 2026-01-14.
//

import SwiftUI

/// Root view for the menu bar popover, switching between setup and usage.
struct MenuBarPopoverView: View {
    @Bindable var appModel: AppModel
    let onRequestClose: () -> Void

    var body: some View {
        if appModel.isSetupComplete {
            UsagePopoverView(appModel: appModel, onRequestClose: onRequestClose)
        } else if appModel.isReady {
            SetupWizardView(appModel: appModel)
        } else {
            // After an update macOS can ask for Keychain access before the accounts are known
            ProgressView()
                .frame(width: 320, height: 160)
        }
    }
}
