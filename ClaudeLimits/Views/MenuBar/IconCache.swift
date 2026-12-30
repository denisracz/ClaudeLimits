//
//  IconCache.swift
//  ClaudeLimits
//
//  Created by Edd on 2026-01-09.
//

import AppKit

/// Simple in-memory cache for rendered menu bar icons.
final class IconCache {
    private var images: [MenuBarIconContent: NSImage] = [:]

    func get(_ content: MenuBarIconContent) -> NSImage? {
        images[content]
    }

    func set(_ image: NSImage, for content: MenuBarIconContent) {
        if images.count >= Constants.Cache.maxIconCacheSize {
            images.removeAll()
        }
        images[content] = image
    }
}
