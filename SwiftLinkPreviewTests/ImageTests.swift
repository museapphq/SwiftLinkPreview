//
//  ImageTests.swift
//  SwiftLinkPreview
//
//  Created by Leonardo Cardoso on 05/07/2016.
//  Copyright © 2016 leocardz.com. All rights reserved.
//

import XCTest
@testable import SwiftLinkPreview

// This class tests body images
class ImageTests: XCTestCase {

    // MARK: - Vars
    var singleImageTemplate = ""
    var galleryImageTemplate = ""
    let slp = SwiftLinkPreview()

    // MARK: - SetUps
    // Those setup functions get that template, and fulfil determinated areas with rand texts, images and tags
    override func setUp() {
        super.setUp()

        self.singleImageTemplate = File.toString(Constants.bodyImageSingle)
        self.galleryImageTemplate = File.toString(Constants.bodyImageGallery)

    }

    // MARK: - Single
    func setUpSingle() {

        let data = [Constants.image: String.randomImage()]

        var singleImageTemplate = self.singleImageTemplate
        singleImageTemplate = singleImageTemplate.replace(Constants.headRandom, with: String.randomTag())
        singleImageTemplate = singleImageTemplate.replace(Constants.bodyRandomPre, with: String.randomTag())
        singleImageTemplate = singleImageTemplate.replace(Constants.bodyRandomPos, with: String.randomTag())

        singleImageTemplate = singleImageTemplate.replace(Constants.image, with: data[Constants.image]!)

        singleImageTemplate = singleImageTemplate.replace(Constants.bodyRandom, with: String.randomTag()).extendedTrim

        let result = self.slp.crawlImages(singleImageTemplate, result:
        Response())

        XCTAssertEqual(result.image, data[Constants.image])

    }

    func testSingle() {

        for _ in 0 ..< 100 {

            self.setUpSingle()

        }

    }

    // MARK: - Gallery
    func setUpGallery() {

        let data = [
            Constants.image1: String.randomImage(),
            Constants.image2: String.randomImage(),
            Constants.image3: String.randomImage()
        ]

        var galleryImageTemplate = self.galleryImageTemplate
        galleryImageTemplate = galleryImageTemplate.replace(Constants.headRandom, with: String.randomTag())
        galleryImageTemplate = galleryImageTemplate.replace(Constants.bodyRandomPre, with: String.randomTag())
        galleryImageTemplate = galleryImageTemplate.replace(Constants.bodyRandomPos, with: String.randomTag())

        galleryImageTemplate = galleryImageTemplate.replace(Constants.image1, with: data[Constants.image1]!)
        galleryImageTemplate = galleryImageTemplate.replace(Constants.image2, with: data[Constants.image2]!)
        galleryImageTemplate = galleryImageTemplate.replace(Constants.image3, with: data[Constants.image3]!)

        galleryImageTemplate = galleryImageTemplate.replace(Constants.bodyRandom, with: String.randomTag()).extendedTrim

        let result = self.slp.crawlImages(galleryImageTemplate, result: Response())

        XCTAssertEqual(result.images?[0], data[Constants.image1])
        XCTAssertEqual(result.images?[1], data[Constants.image2])
        XCTAssertEqual(result.images?[2], data[Constants.image3])

    }

    func testGallery() {

        for _ in 0 ..< 100 {

            self.setUpGallery()

        }

    }
    
    func testImgur() {
        
        do {

            let source = try String(contentsOf: URL(string: "https://imgur.com/GoAkW6w")!).extendedTrim

            let result = self.slp.crawlMetaTags(source, result: Response())

            print(result)

        } catch let err as NSError {

            print("\(err)")

        }
    }

    // MARK: - Relative URLs
    // Preview a page that is served locally, so the result doesn't depend on the network
    private func previewPage(at url: String = "https://example.com/blog/post", head: String = "", body: String = "", file: StaticString = #filePath, line: UInt = #line) throws -> Response {

        PageStub.html = "<html><head><title>A page with images</title>\(head)</head><body>\(body)</body></html>"

        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [PageStub.self]
        let slp = SwiftLinkPreview(sessionConfig: config)

        var response: Response?
        let finished = expectation(description: "Preview of \(url)")
        slp.preview(url, onSuccess: {
            response = $0
            finished.fulfill()
        }, onError: {
            XCTFail("\($0)", file: file, line: line)
            finished.fulfill()
        })
        wait(for: [finished], timeout: 30)

        return try XCTUnwrap(response, file: file, line: line)

    }

    private func openGraphImage(_ url: String) -> String {

        return "<meta property=\"og:image\" content=\"\(url)\" />"

    }

    func testOpenGraphImageWithoutScheme() throws {

        let result = try previewPage(head: openGraphImage("//cdn.example.org/photo.png"))

        XCTAssertEqual(result.image, "https://cdn.example.org/photo.png")
        XCTAssertEqual(result.images, ["https://cdn.example.org/photo.png"])

    }

    func testOpenGraphImageRelativeToPage() throws {

        let result = try previewPage(head: openGraphImage("images/a.png"))

        XCTAssertEqual(result.image, "https://example.com/blog/images/a.png")
        XCTAssertEqual(result.images, ["https://example.com/blog/images/a.png"])

    }

    func testOpenGraphImageRelativeToHost() throws {

        let result = try previewPage(head: openGraphImage("/a.png"))

        XCTAssertEqual(result.image, "https://example.com/a.png")

    }

    func testOpenGraphImageWithAbsoluteURL() throws {

        let result = try previewPage(head: openGraphImage("https://cdn.example.org/photo.png?w=1&h=2"))

        XCTAssertEqual(result.image, "https://cdn.example.org/photo.png?w=1&h=2")

    }

    func testImageTagRelativeToPage() throws {

        let image = "<img class=\"a\" src=\"images/a.png\" alt=\"\">"

        XCTAssertEqual(try previewPage(body: image).image, "https://example.com/blog/images/a.png")
        XCTAssertEqual(try previewPage(at: "https://example.com", body: image).image, "https://example.com/images/a.png")

    }

    func testImagesWithBaseTag() throws {

        let base = "<base href=\"https://host/resource/index/\" target=\"_self\">"

        XCTAssertEqual(try previewPage(head: base + openGraphImage("/a.png")).image, "https://host/a.png")
        XCTAssertEqual(try previewPage(head: base + openGraphImage("a.png")).image, "https://host/resource/index/a.png")
        XCTAssertEqual(try previewPage(head: base, body: "<img class=\"a\" src=\"a.png\" alt=\"\">").image, "https://host/resource/index/a.png")
        XCTAssertEqual(try previewPage(head: base + "<link rel=\"icon\" href=\"icon.png\">").icon, "https://host/resource/index/icon.png")

    }

    func testImageWithBaseTagWithoutHref() throws {

        // The href of a later tag isn't the base of the page
        let result = try previewPage(head: "<base target=\"_blank\">" + openGraphImage("a.png"), body: "<a href=\"/other/page/\" class=\"a\">Other</a>")

        XCTAssertEqual(result.image, "https://example.com/blog/a.png")

    }

    func testImageWithBaseTagInComment() throws {

        let result = try previewPage(head: "<!--\n<base href=\"https://staging/\">\n-->" + openGraphImage("a.png"))

        XCTAssertEqual(result.image, "https://example.com/blog/a.png")

    }

    func testImageWithOtherFormsOfBaseTag() throws {

        let image = openGraphImage("a.png")

        XCTAssertEqual(try previewPage(head: "<base href='https://host/resource/'>" + image).image, "https://host/resource/a.png")
        XCTAssertEqual(try previewPage(head: "<base target=\"_self\" href = \"/resource/\">" + image).image, "https://example.com/resource/a.png")
        XCTAssertEqual(try previewPage(head: "<base href=\"/resource/\"/>" + image).image, "https://example.com/resource/a.png")
        XCTAssertEqual(try previewPage(head: "<base href=/resource/>" + image).image, "https://example.com/resource/a.png")
        XCTAssertEqual(try previewPage(head: "<base href=/>" + image).image, "https://example.com/a.png")
        XCTAssertEqual(try previewPage(head: "<base href=\" /my%20photos[1]/ \">" + image).image, "https://example.com/my%20photos%5B1%5D/a.png")
        XCTAssertEqual(try previewPage(head: "<base data-href=\"https://host/resource/\">" + image).image, "https://example.com/blog/a.png")

    }

    func testVideoRelativeToPage() throws {

        let result = try previewPage(head: "<meta property=\"og:video\" content=\"videos/a.mp4\" />")

        XCTAssertEqual(result.video, "https://example.com/blog/videos/a.mp4")

    }

    func testBaseURLOfResponseIsTheHost() throws {

        XCTAssertEqual(try previewPage(head: openGraphImage("a.png")).baseURL, "https://example.com")

    }

    func testImageWithColonInFileName() throws {

        let result = try previewPage(head: openGraphImage("2025-06-14T12:30:00.jpg"))

        XCTAssertEqual(result.image, "https://example.com/blog/2025-06-14T12:30:00.jpg")

    }

    func testImageWithSpacesAroundURL() throws {

        XCTAssertEqual(try previewPage(head: openGraphImage(" /a.png ")).image, "https://example.com/a.png")
        XCTAssertEqual(try previewPage(head: openGraphImage(" https://cdn.example.org/a.png ")).image, "https://cdn.example.org/a.png")

    }

    func testImageWithCharactersThatNeedEncoding() throws {

        XCTAssertEqual(try previewPage(head: openGraphImage("my photo.png")).image, "https://example.com/blog/my%20photo.png")
        XCTAssertEqual(try previewPage(head: openGraphImage("my%20photo[1].png")).image, "https://example.com/blog/my%20photo%5B1%5D.png")
        XCTAssertEqual(try previewPage(head: openGraphImage("50% off.png")).image, "https://example.com/blog/50%25%20off.png")

        // URL(string:) encodes a space or an accent since iOS 17, so check the encoding for older systems by itself
        XCTAssertEqual("my photo é.png?w=1&h=2#top".invalidURLCharactersEncoded, "my%20photo%20%C3%A9.png?w=1&h=2#top")
        XCTAssertEqual("my%20photo.png".invalidURLCharactersEncoded, "my%20photo.png")

    }

}

// Serves the same HTML for every request
private class PageStub: URLProtocol {

    static var html = ""

    override class func canInit(with request: URLRequest) -> Bool {
        return true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        return request
    }

    override func startLoading() {
        let headers = ["Content-Type": "text/html; charset=utf-8"]
        let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: headers)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(PageStub.html.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() { }

}
