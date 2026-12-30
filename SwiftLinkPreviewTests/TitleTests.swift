//
//  BodyTests.swift
//  SwiftLinkPreview
//
//  Created by Leonardo Cardoso on 05/07/2016.
//  Copyright © 2016 leocardz.com. All rights reserved.
//

import XCTest
@testable import SwiftLinkPreview

// This class tests head title
class TitleTests: XCTestCase {

    // MARK: - Vars
    var titleTemplate = ""
    let slp = SwiftLinkPreview()

    // MARK: - SetUps
    // Those setup functions get that template, and fulfil determinated areas with rand texts, images and tags
    override func setUp() {
        super.setUp()

        self.titleTemplate = File.toString(Constants.headTitle)

    }

    // MARK: - Title
    func setUpTitle() {

        let metaData =
            [
                Constants.title: String.randomText(),
                Constants.headRandom: String.randomTag(),
                Constants.bodyRandom: String.randomTag()
        ]

        var metaTemplate = self.titleTemplate
        metaTemplate = metaTemplate.replace(Constants.headRandomPre, with: metaData[Constants.headRandom]!)
        metaTemplate = metaTemplate.replace(Constants.headRandomPos, with: metaData[Constants.headRandom]!)

        metaTemplate = metaTemplate.replace(Constants.title, with: metaData[Constants.title]!)

        metaTemplate = metaTemplate.replace(Constants.bodyRandom, with: metaData[Constants.bodyRandom]!).extendedTrim

        let response = self.slp.crawlTitle(metaTemplate, result: Response())

        let comparable = response.result.title
        let comparison = comparable == metaData[Constants.title]!.decoded.extendedTrim ||
            comparable == metaData[Constants.headRandom]!.decoded.extendedTrim ||
            comparable == metaData[Constants.bodyRandom]!.decoded.extendedTrim

        XCTAssert(comparison)

    }

    func testTitle() {

        for _ in 0 ..< 100 {

            self.setUpTitle()

        }

    }

    // MARK: - Decoding
    func testDecodingPlainTextAndMarkup() {

        XCTAssertEqual("Two  spaces".decoded, "Two  spaces")

        XCTAssertEqual("A  &amp;  B".decoded.extendedTrim, "A & B")
        XCTAssertEqual("<b>Title</b>".decoded.extendedTrim, "Title")

    }

    func testDecodingText() {

        let texts = [
            "Caf&eacute; &amp; bar": "Café & bar",
            "It&#8217;s &#x201C;here&#x201D;": "It’s “here”",
            "One&nbsp;&nbsp;two": "One two",
            // Windows-1252 numbers, and old forms without a ";"
            "It&#146;s": "It’s",
            "&copy 2026 Tom &amp Jerry&#8217s": "© 2026 Tom & Jerry’s",
            // Text that isn't an entity
            "AT&T, Q&A & R&D": "AT&T, Q&A & R&D",
            "&unknown; &Amp;": "&unknown; &Amp;",
            // Entities are decoded once, and after the tags are removed
            "&amp;lt; &lt;b&gt;": "&lt; <b>",
            "5 < 6 and 7 > 3": "5 < 6 and 7 > 3",
            "One<br>two<p>three</p><b>fo</b>ur": "One two three four"
        ]

        for (html, text) in texts {
            XCTAssertEqual(html.decoded.extendedTrim, text, html)
        }

    }

    func testDecodingOnlyOnce() {

        // "&amp;nbsp;" is the text "&nbsp;", not a space
        let texts = [
            "a&amp;nbsp;b": "a&nbsp;b",
            "a&amp;amp;nbsp;b": "a&amp;nbsp;b",
            "a&#38;nbsp;b&#x26;eacute;c": "a&nbsp;b&eacute;c",
            "a&amp;#233;b&amp;copy c": "a&#233;b&copy c",
            "&amp;lt;b&amp;gt;": "&lt;b&gt;"
        ]

        for (html, text) in texts {
            XCTAssertEqual(html.decoded, text, html)
            XCTAssertEqual(html.entitiesDecoded, text, html)
            XCTAssertEqual(slp.crawlTitle("<title>\(html)</title>", result: Response()).result.title, text, html)
        }

    }

    func testDecodingTextWithAURL() {

        XCTAssertEqual("See /p?a=1&copy=2".decoded, "See /p?a=1&copy=2")

    }

    func testDecodingManyTexts() {

        let start = Date()
        for _ in 0 ..< 2000 {
            XCTAssertEqual("<b>Caf&eacute;</b> &Amp; bar".decoded, "Café &Amp; bar")
        }

        XCTAssertLessThan(Date().timeIntervalSince(start), 1)

    }

}
