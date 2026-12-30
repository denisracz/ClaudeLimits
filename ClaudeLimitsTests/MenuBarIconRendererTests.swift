//
//  MenuBarIconRendererTests.swift
//  ClaudeLimitsTests
//
//  Created by Edd on 2026-01-09.
//

import AppKit
import XCTest
@testable import ClaudeLimits

@MainActor
final class MenuBarIconRendererTests: XCTestCase {
    func test_menuBarIconRendersForAllStyles() {
        for style in IconStyle.allCases {
            let image = render([makeEntry()], style: style)

            XCTAssertGreaterThan(image.size.width, 0)
            XCTAssertGreaterThan(image.size.height, 0)
        }
    }

    func test_menuBarIconRendersWhenLoadingOrStale() {
        var loading = makeEntry()
        loading.isLoading = true
        var stale = makeEntry()
        stale.isStale = true

        let loadingImage = render([loading])
        let staleImage = render([stale])

        XCTAssertGreaterThan(loadingImage.size.width, 0)
        XCTAssertGreaterThan(loadingImage.size.height, 0)
        XCTAssertGreaterThan(staleImage.size.width, 0)
        XCTAssertGreaterThan(staleImage.size.height, 0)
    }

    func test_menuBarIconWithTwoAccounts_isWiderThanWithOne() {
        let one = render([makeEntry()])
        let two = render([makeEntry(label: "W"), makeEntry(label: "P")])

        XCTAssertGreaterThan(two.size.width, one.size.width * 2)
        XCTAssertEqual(two.size.height, one.size.height)
    }

    func test_menuBarIconIsRenderedAsTemplateImageWhenMonochromeModeSelected() {
        XCTAssertTrue(render([makeEntry()], isColored: false).isTemplate)
    }

    func test_menuBarIconIsRenderedAsNonTemplateImageWhenColorModeSelected() {
        XCTAssertFalse(render([makeEntry()], isColored: true).isTemplate)
    }
}

// MARK: - Helpers

@MainActor
private func render(
    _ entries: [MenuBarIconContent.Entry],
    style: IconStyle = .battery,
    isColored: Bool = true
) -> NSImage {
    MenuBarIconRenderer().render(MenuBarIconContent(entries: entries, iconStyle: style, isColored: isColored))
}

private func makeEntry(label: String? = nil) -> MenuBarIconContent.Entry {
    MenuBarIconContent.Entry(
        label: label,
        percentage: TestConstants.sessionPercentage,
        weeklyPercentage: TestConstants.weeklyPercentage
    )
}
