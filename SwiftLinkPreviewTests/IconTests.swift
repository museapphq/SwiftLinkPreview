//
//  IconTests.swift
//  SwiftLinkPreview
//
//  Created by Vincent Toms on 7/21/17.
//  Copyright © 2017 leocardz.com. All rights reserved.
//

import XCTest
@testable import SwiftLinkPreview

class IconTests: XCTestCase {

    let slp = SwiftLinkPreview()

    var template = ""

    let iconList = [
        "/apple-touch-icon.png",
        "/touch-icon-ipad.png",
        "/touch-icon-iphone4.png",
        "http://github.com/images/touch-icon-iphone4.png",
        "http://github.com/images/touch-icon-ipad.png",
        "http://github.com/images/apple-touch-icon-57x57.png",
        "/favicon.ico",
        "/fluid-icon.png"
    ]

    let typeList = [
        "apple-touch-icon",
        "apple-touch-icon-precomposed",
        "shortcut icon",
        "fluid-icon"
    ]

    override func setUp() {
        super.setUp()

        template = File.toString(Constants.bodyIcon)
    }

    func testLink() {
        for _ in 1..<1000 {
            let icon = random(array: iconList)
            let type = random(array: typeList)
            var testTemplate = template

            testTemplate = testTemplate.replace(Constants.href, with: icon)
            testTemplate = testTemplate.replace(Constants.rel, with: type)

            var result = Response()
            result.url = URL(string: "google.com")
            result.canonicalUrl = "google.com"
            result.finalUrl = URL(string: "https://google.com")

            result = slp.crawIcon(testTemplate, result: result)

            let url = icon.range(of: "http") != nil ? icon : "https://google.com/\(icon)".replace("com//", with: "com/")

            XCTAssertEqual(url, result.icon)
        }
    }

    private func icon(_ htmlCode: String) -> String? {
        var result = Response()
        result.finalUrl = URL(string: "https://example.com/blog/post")
        return slp.crawIcon(htmlCode, result: result).icon
    }

    func testLinkThatIsNotAnIcon() {
        let link = "<link rel=\"icon\" href=\"/favicon.ico\">"

        XCTAssertEqual(icon("<link rel=\"stylesheet\" href=\"/css/icons.css\">" + link), "https://example.com/favicon.ico")
        XCTAssertEqual(icon("<link rel=\"stylesheet\" href=\"/css/apple-touch.css\">" + link), "https://example.com/favicon.ico")
        XCTAssertNil(icon("<link rel=\"stylesheet\" href=\"/css/icons.css\">"))
    }

    func testLinkToStartupImage() {
        let link = "<link rel=\"icon\" href=\"/favicon.ico\">"

        XCTAssertEqual(icon("<link rel='apple-touch-startup-image' href='/splash.png'>" + link), "https://example.com/favicon.ico")
        XCTAssertEqual(icon("<link rel=\"apple-touch-startup-image\" href=\"/splash.png\">" + link), "https://example.com/favicon.ico")
    }

    func testLinkWithoutUsableHref() {
        let link = "<link rel=\"shortcut icon\" href=\"/favicon.ico\">"

        XCTAssertEqual(icon("<link rel='shortcut icon' href=''>" + link), "https://example.com/favicon.ico")
        XCTAssertEqual(icon("<link rel=\"shortcut icon\">" + link), "https://example.com/favicon.ico")

        // Without its closing quote, it isn't known where this href ends
        XCTAssertEqual(icon("<link rel=\"icon\" href=\"/broken.ico><link rel=\"icon\" href=\"/favicon.ico\">"), "https://example.com/favicon.ico")
    }

    func testLinkOnSeveralLines() {
        XCTAssertEqual(icon("<link rel=\"icon\"\n  href=\"/favicon.ico\">"), "https://example.com/favicon.ico")
        XCTAssertEqual(icon("<link\r\n\trel='icon'\r\n\thref='/favicon.ico'\r\n/>"), "https://example.com/favicon.ico")
    }

    func testLinkWithGreaterThanInValue() {
        XCTAssertEqual(icon("<link rel=\"icon\" title=\"A > B\" href=\"/favicon.ico\">"), "https://example.com/favicon.ico")
        XCTAssertEqual(icon("<link rel='icon' title = 'A > B' href='/favicon.ico'/>"), "https://example.com/favicon.ico")

        let svg = "data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg'><text>A</text></svg>"
        XCTAssertEqual(icon("<link rel=\"icon\" href=\"\(svg)\"><link rel=\"icon\" href=\"/favicon.ico\">"), svg)
    }

    func testLinkAfterBrokenLink() {
        // The next quote on the page belongs to the next link, so it doesn't close the value of the broken one
        for broken in ["<link rel=\"icon\" href=\"/broken.ico>", "<link rel='icon' href='/broken.ico>", "<link rel=\"icon\" href=\"/broken.ico", "<link rel=\"icon\" "] {
            for link in ["<link rel=\"icon\" href=\"/favicon.ico\">", "<link rel='icon' href='/favicon.ico'>", "<link href = \"/favicon.ico\" rel = \"icon\" />"] {
                XCTAssertEqual(icon(broken + "\n" + link), "https://example.com/favicon.ico", broken + link)
            }
        }

        // The next single quote is an apostrophe with a space after it, like the end of a value
        let title = "<meta property=\"og:title\" content=\"The parents' guide\">"
        XCTAssertEqual(icon("<link rel='icon' href='/broken.ico><link rel=\"icon\" href=\"/favicon.ico\">" + title), "https://example.com/favicon.ico")

        // The next quote is in another kind of tag
        for next in ["<script src = \"/a.js\"></script>", "<style>\n.clearfix:after { content: \" \"; }\n</style>"] {
            XCTAssertEqual(icon("<link rel=\"icon\" href=\"/broken.ico>" + next + "<link rel=\"icon\" href=\"/favicon.ico\">"), "https://example.com/favicon.ico", next)
        }
    }

    func testTagsAfterBrokenLinkAreNotDeleted() {
        // Links are deleted from the page before the search for its title and description
        for next in ["<meta property=\"og:title\" content=\"The parents' guide\">", "<META property=\"og:title\" content=\"The parents' guide\">", "<title>The parents' guide</title>", "</head><body><p>The parents' guide</p>"] {
            XCTAssertEqual(("<link rel='stylesheet' href='/broken.css>" + next).deleteTagByPattern(Regex.linkPattern), next)
        }
    }

    func testLinkWithoutEnd() {
        // The next tag ends a link that has no ">"
        for next in ["</head>", "\n<link rel=\"stylesheet\" href=\"/a.css\">"] {
            XCTAssertEqual(icon("<link rel=\"icon\" href=\"/favicon.ico\"" + next), "https://example.com/favicon.ico", next)
        }
    }

    func testManyBrokenLinksOnLargePage() {
        // Searching the rest of the page again for every broken link would take minutes
        for broken in ["<link\n", "<link a=\"\n", "<link a='\n", "<link a=\">\n"] {
            let page = String(repeating: broken, count: 250_000 / broken.count) + "<link rel=\"icon\" href=\"/favicon.ico\">"
            let start = Date()

            XCTAssertEqual(icon(page), "https://example.com/favicon.ico", broken)
            XCTAssertLessThan(Date().timeIntervalSince(start), 5, broken)
        }
    }

    func testLinkWithOtherQuotes() {
        XCTAssertEqual(icon("<link rel='icon' href='/favicon.ico'>"), "https://example.com/favicon.ico")
        XCTAssertEqual(icon("<link rel=icon href=/favicon.ico>"), "https://example.com/favicon.ico")
        XCTAssertEqual(icon("<link href = \"/favicon.ico\" rel = \"icon\" />"), "https://example.com/favicon.ico")
    }

    func testLinkWithUppercaseRel() {
        XCTAssertEqual(icon("<link rel=\"SHORTCUT ICON\" href=\"/favicon.ico\">"), "https://example.com/favicon.ico")
        XCTAssertEqual(icon("<LINK REL=\"Shortcut Icon\" HREF=\"/images/logo.png\">"), "https://example.com/images/logo.png")
    }

    func testLinkWithEntitiesInHref() {
        XCTAssertEqual(icon("<link rel=\"icon\" href=\"/icon.png?v=1&amp;s=2\">"), "https://example.com/icon.png?v=1&s=2")
        XCTAssertEqual(icon("<link rel=\"icon\" href=\"/ic&ocirc;ne.png?v=1&AMP;s=2\">"), "https://example.com/ic%C3%B4ne.png?v=1&s=2")
    }

    fileprivate func random(array: [String]) -> String {
        let randomIndex = Int(arc4random_uniform(UInt32(array.count)))
        return array[randomIndex]
    }
}
