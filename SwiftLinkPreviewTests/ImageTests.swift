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
    // Refreshes and redirects are listed by the path of the page that has them
    private func previewPage(at url: String = "https://example.com/blog/post", head: String = "", body: String = "", refreshes: [String: String] = [:], redirectsOfGET: [String: String] = [:], contentTypeOfHEAD: String = "text/html", file: StaticString = #filePath, line: UInt = #line) throws -> Response {

        PageStub.html = "<html><head><title>A page with images</title>\(head)</head><body>\(body)</body></html>"
        PageStub.refreshes = refreshes
        PageStub.redirectsOfGET = redirectsOfGET
        PageStub.contentTypeOfHEAD = contentTypeOfHEAD

        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [PageStub.self]
        let slp = SwiftLinkPreview(sessionConfig: config)

        var response: Response?
        let finished = expectation(description: "Preview of \(url)")
        let cancellable = slp.preview(url, onSuccess: {
            response = $0
            finished.fulfill()
        }, onError: {
            XCTFail("\($0)", file: file, line: line)
            finished.fulfill()
        })
        wait(for: [finished], timeout: 10)
        cancellable.cancel()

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

    // MARK: - HTML entities
    func testImageWithEntitiesInURL() throws {

        XCTAssertEqual(try previewPage(head: openGraphImage("https://cdn.example.org/p.png?w=1&amp;h=2")).image, "https://cdn.example.org/p.png?w=1&h=2")
        XCTAssertEqual(try previewPage(head: openGraphImage("/p.png?w=1&#038;h=2&#x26;q=3")).image, "https://example.com/p.png?w=1&h=2&q=3")
        XCTAssertEqual(try previewPage(body: "<img class=\"a\" src=\"/p.png?w=1&amp;h=2\" alt=\"\">").image, "https://example.com/p.png?w=1&h=2")
        XCTAssertEqual(try previewPage(head: "<base href=\"/r&amp;d/\">" + openGraphImage("a.png")).image, "https://example.com/r&d/a.png")

    }

    func testImageWithTextThatIsNotAnEntity() throws {

        // Only a complete entity is decoded, and only once
        XCTAssertEqual(try previewPage(head: openGraphImage("/p.png?w=1&copy=2")).image, "https://example.com/p.png?w=1&copy=2")
        XCTAssertEqual(try previewPage(head: openGraphImage("/p.png?q=a&amp;amp;b")).image, "https://example.com/p.png?q=a&amp;b")

    }

    // MARK: - Adjacent tags
    func testAdjacentOpenGraphImages() {

        let images = ["/first.png", "/second.png", "/third.png"]
        let tags = images.map { "<meta property=\"og:image\" content=\"\($0)\">" }.joined()

        XCTAssertEqual(slp.crawlImages(tags, result: Response()).images, images)

    }

    func testAdjacentImageTags() {

        let images = ["/first.png", "/second.png", "/third.png"]
        let tags = images.map { "<img src=\"\($0)\">" }.joined()

        XCTAssertEqual(slp.crawlImages(tags, result: Response()).images, images)

    }

    func testImageTagWithoutSource() throws {

        // The source of the next tag isn't the image
        XCTAssertEqual(try previewPage(body: "<img srcset=\"/a.png 2x\"><iframe src=\"/widget\"></iframe><img src=\"/b.png\">").image, "https://example.com/b.png")

        XCTAssertEqual(try previewPage(body: "<img alt=\"1 > 0\" src=\"/a.png\">").image, "https://example.com/a.png")
        XCTAssertEqual(try previewPage(body: "<img class=\"lazy\" data-src=\"/a.png\">").image, "https://example.com/a.png")

    }

    func testOpenGraphImageWithContentBeforeProperty() throws {

        // The content of the next tag isn't the image
        let result = try previewPage(head: "<meta content=\"/a.png\" property=\"og:image\"><meta property=\"og:title\" content=\"Title\">")

        XCTAssertEqual(result.image, "https://example.com/a.png")

    }

    // MARK: - Redirects
    func testImageWhenOnlyGETIsRedirected() throws {

        // Some servers don't answer HEAD with the type of the page
        for contentType in ["text/html", "text/plain"] {
            let result = try previewPage(at: "https://example.com/old/post", head: openGraphImage("a.png"), redirectsOfGET: ["/old/post": "https://www.example.org/new/post"], contentTypeOfHEAD: contentType)

            XCTAssertEqual(result.image, "https://www.example.org/new/a.png", contentType)
            XCTAssertEqual(result.url?.absoluteString, "https://example.com/old/post", contentType)
            XCTAssertEqual(result.finalUrl?.absoluteString, "https://www.example.org/new/post", contentType)
            XCTAssertEqual(result.canonicalUrl, "www.example.org", contentType)
            XCTAssertEqual(result.baseURL, "https://www.example.org", contentType)
        }

    }

    func testRedirectToURLWithAnotherURLInQuery() throws {

        // The page is the login page, not the one to return to
        let login = "https://example.com/login?return_url=%2Fmembers%2Fpost"

        for contentType in ["text/html", "text/plain"] {
            let result = try previewPage(head: openGraphImage("a.png"), redirectsOfGET: ["/blog/post": login], contentTypeOfHEAD: contentType)

            XCTAssertEqual(result.finalUrl?.absoluteString, login, contentType)
            XCTAssertEqual(result.image, "https://example.com/a.png", contentType)
        }

    }

    func testMetaRefresh() throws {

        for content in ["0;url=/next/post", "0; url=/next/post", "0; URL='/next/post'", "0; url = /next/post"] {
            let result = try previewPage(at: "https://example.com/old/post", head: openGraphImage("a.png"), refreshes: ["/old/post": content])

            XCTAssertEqual(result.finalUrl?.absoluteString, "https://example.com/next/post", content)
            XCTAssertEqual(result.image, "https://example.com/next/a.png", content)
        }

    }

    func testMetaRefreshWithOtherQuotes() throws {

        for tag in ["<meta http-equiv='refresh' content='0; url=\"/next\"'>", "<meta content=\"0; url=/next\" http-equiv=\"Refresh\" />", "<meta http-equiv=refresh content=0;url=/next>"] {
            XCTAssertEqual(try previewPage(head: tag).finalUrl?.absoluteString, "https://example.com/next", tag)
        }

    }

    func testMetaRefreshToURLWithSpecialCharacters() throws {

        for content in ["0; url=/next;id=1?a=1&amp;b=2&copy=3", "0; url='/next;id=1?a=1&amp;b=2&copy=3'"] {
            let result = try previewPage(refreshes: ["/blog/post": content])

            XCTAssertEqual(result.finalUrl?.absoluteString, "https://example.com/next;id=1?a=1&b=2&copy=3", content)
        }

    }

    func testMetaRefreshRelativeToRedirectedPage() throws {

        let result = try previewPage(at: "https://example.com/start", refreshes: ["/old/post": "0;url=next"], redirectsOfGET: ["/start": "https://example.com/old/post"])

        XCTAssertEqual(result.finalUrl?.absoluteString, "https://example.com/old/next")

    }

    func testMetaRefreshThatRepeats() throws {

        // A page that reloads itself, and two pages that refresh to each other
        XCTAssertEqual(try previewPage(refreshes: ["/blog/post": "300;url=/blog/post"]).finalUrl?.absoluteString, "https://example.com/blog/post")
        XCTAssertEqual(try previewPage(at: "https://example.com/a", refreshes: ["/a": "0;url=/b", "/b": "0;url=/a"]).finalUrl?.absoluteString, "https://example.com/b")

    }

    func testMetaRefreshThatNeverEnds() throws {

        // Every page refreshes to a new URL: /blog/wait/post, /blog/wait/wait/post, ...
        let result = try previewPage(head: "<meta http-equiv=\"refresh\" content=\"0;url=wait/post\">")

        XCTAssertEqual(result.title, "A page with images")

    }

    func testMetaRefreshThatIsNotActive() throws {

        // A browser that runs scripts ignores a refresh in any of these
        let refresh = "<meta http-equiv=\"refresh\" content=\"0; url=/next\">"

        for head in ["<noscript>\n\(refresh)\n</noscript >", "<!--\n\(refresh)\n-->", "<script>\nvar tag = '\(refresh)';\n</script>"] {
            XCTAssertEqual(try previewPage(head: head).finalUrl?.absoluteString, "https://example.com/blog/post", head)
        }

    }

}

// Serves the same HTML for every request, apart from the pages that refresh or redirect to another one
private class PageStub: URLProtocol {

    static var html = ""
    static var refreshes: [String: String] = [:]
    static var redirectsOfGET: [String: String] = [:]
    static var contentTypeOfHEAD = "text/html"

    override class func canInit(with request: URLRequest) -> Bool {
        return true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        return request
    }

    override func startLoading() {
        let url = request.url!
        let isHEAD = request.httpMethod == "HEAD"

        if !isHEAD, let target = PageStub.redirectsOfGET[url.path] {
            let response = HTTPURLResponse(url: url, statusCode: 302, httpVersion: "HTTP/1.1", headerFields: ["Location": target])!
            // The session loads the target with a new PageStub, so this one must not finish the task
            client?.urlProtocol(self, wasRedirectedTo: URLRequest(url: URL(string: target)!), redirectResponse: response)
            return
        }

        let contentType = isHEAD ? PageStub.contentTypeOfHEAD : "text/html"
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": contentType + "; charset=utf-8"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        if !isHEAD {
            let refresh = PageStub.refreshes[url.path].map { "<meta http-equiv=\"refresh\" content=\"\($0)\">" }
            client?.urlProtocol(self, didLoad: Data((refresh ?? PageStub.html).utf8))
        }
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() { }

}
