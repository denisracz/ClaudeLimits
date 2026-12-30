//
//  MenuBarIconRenderer.swift
//  ClaudeLimits
//
//  Created by Edd on 2026-01-09.
//

import AppKit
import SwiftUI

/// Renders the menu bar icon to NSImage using ImageRenderer.
@MainActor
struct MenuBarIconRenderer {
    func render(_ content: MenuBarIconContent) -> NSImage {
        let renderer = ImageRenderer(content: MenuBarAccountIconsView(content: content))
        renderer.scale = NSScreen.main?.backingScaleFactor ?? 2.0

        guard let nsImage = renderer.nsImage else {
            return NSImage(
                systemSymbolName: "exclamationmark.triangle",
                accessibilityDescription: "Error"
            ) ?? NSImage()
        }

        nsImage.isTemplate = !content.isColored
        return nsImage
    }
}
