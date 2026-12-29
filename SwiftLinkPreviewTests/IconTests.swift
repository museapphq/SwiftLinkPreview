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

        // The link pattern stops at the first ">", so this href is incomplete
        XCTAssertEqual(icon("<link rel=\"icon\" href=\"data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg'><text>A</text></svg>\"><link rel=\"icon\" href=\"/favicon.ico\">"), "https://example.com/favicon.ico")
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
    }

    fileprivate func random(array: [String]) -> String {
        let randomIndex = Int(arc4random_uniform(UInt32(array.count)))
        return array[randomIndex]
    }
}
