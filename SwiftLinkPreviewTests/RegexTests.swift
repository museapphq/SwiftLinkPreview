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

        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [EmptyFileURLProtocol.self]
        let slp = SwiftLinkPreview(sessionConfig: config)

        EmptyFileURLProtocol.requestedURLs = []

        // The preview ends with an error, because the file isn't a web page. Only the requested URLs matter here.
        let finished = expectation(description: "The preview finished")
        slp.preview("https://www.example.com/?url=www.example.org/page",
                    onSuccess: { _ in finished.fulfill() },
                    onError: { _ in finished.fulfill() })
        wait(for: [finished], timeout: 30)

        XCTAssertEqual(EmptyFileURLProtocol.requestedURLs.map { $0.absoluteString },
                       ["https://www.example.com/?url=www.example.org/page", "https://www.example.org/page"])

    }

    func testCanonicalURL() {

        for url in URLs.bunch {

            let finalUrl = URL(string: url[1])

            let canonical = self.slp.extractCanonicalURL(finalUrl!)

            // print(canonical, url[2])

            XCTAssertEqual(canonical, url[2])

        }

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

        // Keep this a non-text type. For text, extractInfo can load the page again with Data(contentsOf:),
        // which ignores this stub and uses the network.
        let headers = ["Content-Type": "application/octet-stream"]
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: headers)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

}
