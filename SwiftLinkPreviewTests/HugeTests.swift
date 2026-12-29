//
//  HugeTests.swift
//  SwiftLinkPreview
//
//  Created by Leonardo Cardoso on 19/07/2016.
//  Copyright © 2016 leocardz.com. All rights reserved.
//

import XCTest
@testable import SwiftLinkPreview

// This class tests body texts in a huge page
class HugeTests: XCTestCase {

    // MARK: - Vars
    let slp = SwiftLinkPreview()

    // MARK: - Huge
    func testHuge() {

        let expectedTitle = "The front page of a huge website"
        let expectedDescription = String(repeating: "A paragraph that is long enough to be a description. ", count: 3).trim

        // Build the page locally, so the result doesn't depend on the network or on what a live site serves
        let source = """
            <html><body>
            \(self.filler(rows: 1000))
            <p>Log in</p>
            <p>\(expectedTitle)</p>
            <p>\(expectedDescription)</p>
            \(self.filler(rows: 9000))
            <p>Past the search limit</p>
            </body></html>
            """.extendedTrim

        // Regex.pregMatchAll only searches the first 300,000 characters, so it doesn't reach the last paragraph
        let paragraphs = Regex.pregMatchAll(source, regex: Regex.tagPattern("p"), index: 2)
        XCTAssertEqual(paragraphs, ["Log in", expectedTitle, expectedDescription])

        let title = self.slp.crawlCode(source, minimum: SwiftLinkPreview.titleMinimumRelevant)
        let description = self.slp.crawlCode(source, minimum: SwiftLinkPreview.decriptionMinimumRelevant)

        XCTAssertEqual(title, expectedTitle)
        XCTAssertEqual(description, expectedDescription)

    }

    // Markup without any paragraphs, to make the page huge
    private func filler(rows: Int) -> String {

        return (0 ..< rows).map { "<div class=\"row\"><a href=\"/item/\($0)\">Item \($0)</a></div>" }.joined(separator: "\n")

    }

}
