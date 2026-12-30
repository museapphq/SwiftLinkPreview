//
//  RegexTests.swift
//  SwiftLinkPreview
//
//  Created by Leonardo Cardoso on 16/07/2016.
//  Copyright © 2016 leocardz.com. All rights reserved.
//

import XCTest
@testable import SwiftLinkPreview

// This class tests URLs
class RegexTests: XCTestCase {

    // MARK: - Vars
    let slp = SwiftLinkPreview()

    // MARK: - Functions
    func testURL() {

        for url in URLs.bunch {

            let extracted = slp.extractURL(text: url[0])

            // print(extracted?.absoluteString, url[1])

            XCTAssertEqual(extracted?.absoluteString, url[1])

        }

    }

    func testExplicitSchemeIsKept() {

        XCTAssertEqual(slp.extractURL(text: "aaa http://www.example.com aaa")?.absoluteString, "http://www.example.com")
        XCTAssertEqual(slp.extractURL(text: "aaa someone@example.com aaa")?.absoluteString, "mailto:someone@example.com")

    }

    func testRedirectionWithoutSchemeUsesHTTPS() {

        // The preview ends with an error, because the file isn't a web page. Only the requested URLs matter here.
        let result = previewWithoutNetwork("https://www.example.com/?url=www.example.org/page")

        XCTAssertEqual(result.requestedURLs,
                       ["https://www.example.com/?url=www.example.org/page", "https://www.example.org/page"])

    }

    func testRedirectionToImageWithoutSchemeUsesHTTPS() {

        for (link, expected) in [
            ("https://www.example.com/?url=www.example.org/photo.png", "https://www.example.org/photo.png"),
            ("https://www.example.com/?url=www.example.org:8080/photo.png", "https://www.example.org:8080/photo.png"),
            // The target doesn't take the http of the link around it
            ("http://www.example.com/?url=//www.example.org/photo.png", "https://www.example.org/photo.png")
        ] {

            let result = previewWithoutNetwork(link)

            XCTAssertEqual(result.response?.finalUrl?.absoluteString, expected)
            XCTAssertEqual(result.response?.image, expected)
            XCTAssertEqual(result.response?.images, [expected])

        }

    }

    func testOtherRedirectionsAreKept() {

        // An explicit http
        let explicit = previewWithoutNetwork("https://www.example.com/?url=http://www.example.org/photo.png")
        XCTAssertEqual(explicit.response?.finalUrl?.absoluteString, "http://www.example.org/photo.png")

        // An explicit http, percent-encoded, for a page that has to be requested
        let encoded = previewWithoutNetwork("https://www.example.com/?url=http%3A%2F%2Fwww.example.org%2Fpage")
        XCTAssertEqual(encoded.requestedURLs,
                       ["https://www.example.com/?url=http%3A%2F%2Fwww.example.org%2Fpage", "http://www.example.org/page"])

        // A path on the same site
        let path = previewWithoutNetwork("https://www.example.com/?url=/photo.png")
        XCTAssertEqual(path.response?.image, "https://www.example.com/photo.png")

        // No target at all
        let empty = previewWithoutNetwork("https://www.example.com/photo.png?url=")
        XCTAssertEqual(empty.response?.finalUrl?.absoluteString, "https://www.example.com/photo.png?url=")

    }

    func testRedirectionKeepsFragmentAndIgnoresOtherParameters() {

        for (link, expected) in [
            ("https://www.example.com/404?url=http%3A%2F%2Fwww.example.org%2Fpage#specs", "http://www.example.org/page#specs"),
            ("https://www.example.com/404?a=1&url=http%3A%2F%2Fwww.example.org%2Fpage&b=2", "http://www.example.org/page"),
            // Only the first target is used
            ("https://www.example.com/404?url=http%3A%2F%2Fwww.example.org%2Fpage&url=http%3A%2F%2Fwww.example.net%2F", "http://www.example.org/page")
        ] {

            XCTAssertEqual(previewWithoutNetwork(link).requestedURLs, [link, expected])

        }

    }

    func testParameterWithLongerNameIsNotARedirection() {

        // A login page has the page to go back to in its query
        for link in [
            "https://www.example.com/login?return_url=https%3A%2F%2Fwww.example.org%2Fpage",
            "https://www.example.com/login?a=1&return_url=https%3A%2F%2Fwww.example.org%2Fpage",
            "https://www.example.com/share?imageurl=https%3A%2F%2Fwww.example.org%2Fphoto.png",
            // The url is part of the value of next
            "https://www.example.com/login?next=/search?url=https%3A%2F%2Fwww.example.org%2Fpage"
        ] {

            // The link itself is requested twice: a HEAD to find redirects, then a GET for the page
            XCTAssertEqual(previewWithoutNetwork(link).requestedURLs, [link, link])

        }

    }

    func testRedirectionToPathOfPageIsIgnored() {

        let link = "https://www.example.com/login?url=%2Fmembers%2Fpost"

        XCTAssertEqual(previewWithoutNetwork(link).requestedURLs, [link, link])

    }

    func testImageSearchResultIsPreviewedAsItsImage() {

        // Google and Bing have the image in a parameter with a longer name. The page of the image can come before it.
        for link in [
            "https://www.google.com/imgres?imgurl=https%3A%2F%2Fwww.example.org%2Fphoto.png&imgrefurl=https%3A%2F%2Fwww.example.org%2Fpage",
            "https://www.google.com/imgres?imgrefurl=https%3A%2F%2Fwww.example.org%2Fpage&imgurl=https%3A%2F%2Fwww.example.org%2Fphoto.png",
            "https://www.bing.com/images/search?view=detailV2&mediaurl=https%3a%2f%2fwww.example.org%2fphoto.png&exph=600"
        ] {

            XCTAssertEqual(previewWithoutNetwork(link).response?.image, "https://www.example.org/photo.png", link)

        }

    }

    func testRedirectionAfterParameterWithLongerName() {

        let link = "https://www.example.com/login?return_url=%2Faccount&url=https%3A%2F%2Fwww.example.org%2Fpage"

        XCTAssertEqual(previewWithoutNetwork(link).requestedURLs, [link, "https://www.example.org/page"])

    }

    func testRedirectionOutsideTheQueryIsIgnored() {

        for link in [
            "https://www.example.com/url=https%3A%2F%2Fwww.example.org%2Fpage",
            "https://www.example.com/page#url=https%3A%2F%2Fwww.example.org%2Fpage",
            "https://www.example.com/page#?url=https%3A%2F%2Fwww.example.org%2Fpage",
            "https://www.example.com/page?a=1#tab=details&url=https%3A%2F%2Fwww.example.org%2Fpage"
        ] {

            XCTAssertEqual(previewWithoutNetwork(link).requestedURLs, [link, link])

        }

    }

    func testRedirectionToOtherSchemeIsNotRequested() {

        for link in [
            "https://www.example.com/?url=ftp://www.example.org/page",
            "https://www.example.com/?url=mailto%3Ahelp%40example.org",
            "https://www.example.com/?url=tel%3A%2B15551234567",
            "https://www.example.com/?url=tel%3A5551234567"
        ] {

            let result = previewWithoutNetwork(link)

            XCTAssertEqual(result.requestedURLs, [link])

            if case .invalidURL? = result.error { continue }
            XCTFail("Expected invalidURL for \(link), got \(String(describing: result.error))")

        }

    }

    func testCanonicalURL() {

        for url in URLs.bunch {

            let finalUrl = URL(string: url[1])

            let canonical = self.slp.extractCanonicalURL(finalUrl!)

            // print(canonical, url[2])

            XCTAssertEqual(canonical, url[2])

        }

    }

    // MARK: - Helpers
    private func previewWithoutNetwork(_ text: String) -> (requestedURLs: [String], response: Response?, error: PreviewError?) {

        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [EmptyFileURLProtocol.self]
        let slp = SwiftLinkPreview(sessionConfig: config)

        EmptyFileURLProtocol.requestedURLs = []

        var response: Response?
        var error: PreviewError?
        let finished = expectation(description: "The preview finished")
        slp.preview(text,
                    onSuccess: { response = $0; finished.fulfill() },
                    onError: { error = $0; finished.fulfill() })
        wait(for: [finished], timeout: 30)

        return (EmptyFileURLProtocol.requestedURLs.map { $0.absoluteString }, response, error)

    }

}

// Answers every request with an empty file instead of using the network, and records the requested URLs
private class EmptyFileURLProtocol: URLProtocol {

    static var requestedURLs: [URL] = []

    override class func canInit(with request: URLRequest) -> Bool {
        return true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        return request
    }

    override func startLoading() {
        let url = request.url!
        EmptyFileURLProtocol.requestedURLs.append(url)

        // Keep this a non-text type. A web page is requested once more, to look for a refresh.
        let headers = ["Content-Type": "application/octet-stream"]
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: headers)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

}
