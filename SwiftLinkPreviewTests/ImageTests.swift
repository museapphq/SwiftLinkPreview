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
    private func previewPage(at url: String = "https://example.com/blog/post", head: String = "", body: String = "", refreshes: [String: String] = [:], redirectsOfGET: [String: String] = [:], statusOfHEAD: Int = 200, contentTypeOfHEAD: String? = "text/html", contentTypeOfGET: String = "text/html; charset=utf-8", contentTypeOfSecondGET: String? = nil, encoding: String.Encoding = .utf8, cache: Cache = DisabledCache.instance, file: StaticString = #filePath, line: UInt = #line) throws -> Response {

        PageStub.html = "<html><head><title>A page with images</title>\(head)</head><body>\(body)</body></html>"
        PageStub.refreshes = refreshes
        PageStub.redirectsOfGET = redirectsOfGET
        PageStub.statusOfHEAD = statusOfHEAD
        PageStub.contentTypeOfHEAD = contentTypeOfHEAD
        PageStub.contentTypeOfGET = contentTypeOfGET
        PageStub.contentTypeOfSecondGET = contentTypeOfSecondGET
        PageStub.encoding = encoding
        PageStub.userAgentsOfGET = []
        PageStub.pathsOfHEAD = []

        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [PageStub.self]
        let slp = SwiftLinkPreview(sessionConfig: config, cache: cache)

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

    // MARK: - Icons
    func testIconThatIsNotActive() throws {

        let icon = "<link rel=\"icon\" href=\"/favicon.ico\">"
        let old = "<link rel='apple-touch-icon' href='/old.png'>"

        for head in ["<!--\n\(old)\n-->", "<script>\nvar tag = \"\(old)\";\n</script>"] {
            XCTAssertEqual(try previewPage(head: icon + head).icon, "https://example.com/favicon.ico", head)
        }

    }

    func testIconAfterLongStyles() throws {

        // Longer than the part of a page that Regex.pregMatchAll searches
        let styles = "<style>" + String(repeating: "a{b:c}", count: 60_000) + "</style>"

        XCTAssertEqual(try previewPage(head: styles + "<link rel=\"icon\" href=\"/favicon.ico\">").icon, "https://example.com/favicon.ico")

    }

    func testIconAndTitleOnSeveralLinesWithGreaterThan() throws {

        let result = try previewPage(head: "<link rel=\"icon\"\n  title=\"A > B\"\n  href=\"/favicon.ico\">\n<meta property=\"og:title\"\n  content=\"C > D\">")

        XCTAssertEqual(result.icon, "https://example.com/favicon.ico")
        XCTAssertEqual(result.title, "C > D")

    }

    func testTitleAfterLargeIcon() throws {

        // The regex engine runs out of memory if it can backtrack to every character or tag in the icon. Then the icon stays on
        // the page, and the title is after the part that Regex.pregMatchAll searches
        let png = "data:image/png;base64," + String(repeating: "A", count: 500_000)
        let svg = "data:image/svg+xml,<svg>" + String(repeating: "<path d='M0 0h1v1z'/>", count: 70_000) + "</svg>"

        for (type, url) in ["png": png, "svg": svg] {
            XCTAssertEqual(try previewPage(head: "<link rel=\"icon\" href=\"\(url)\"><meta property=\"og:title\" content=\"Title\">").title, "Title", type)
        }

    }

    // MARK: - HTML entities
    func testImageWithEntitiesInURL() throws {

        XCTAssertEqual(try previewPage(head: openGraphImage("https://cdn.example.org/p.png?w=1&amp;h=2")).image, "https://cdn.example.org/p.png?w=1&h=2")
        XCTAssertEqual(try previewPage(head: openGraphImage("/p.png?w=1&#038;h=2&#x26;q=3")).image, "https://example.com/p.png?w=1&h=2&q=3")
        XCTAssertEqual(try previewPage(body: "<img class=\"a\" src=\"/p.png?w=1&amp;h=2\" alt=\"\">").image, "https://example.com/p.png?w=1&h=2")
        XCTAssertEqual(try previewPage(head: "<base href=\"/r&amp;d/\">" + openGraphImage("a.png")).image, "https://example.com/r&d/a.png")

    }

    func testImageWithNamedEntitiesInURL() throws {

        XCTAssertEqual(try previewPage(head: openGraphImage("/p.png?w=1&AMP;h=2")).image, "https://example.com/p.png?w=1&h=2")
        XCTAssertEqual(try previewPage(body: "<img class=\"a\" src=\"/caf&eacute;.png\" alt=\"\">").image, "https://example.com/caf%C3%A9.png")
        XCTAssertEqual(try previewPage(head: "<base href=\"/caf&eacute;/\">" + openGraphImage("a.png")).image, "https://example.com/caf%C3%A9/a.png")
        XCTAssertEqual(try previewPage(refreshes: ["/blog/post": "0; url=/caf&eacute;?a=1&AMP;b=2"]).finalUrl?.absoluteString, "https://example.com/caf%C3%A9?a=1&b=2")

        // The case of a name matters
        XCTAssertEqual(try previewPage(head: openGraphImage("/&Eacute;t&eacute;.png")).image, "https://example.com/%C3%89t%C3%A9.png")

    }

    func testImageWithEntitiesInAbsoluteURL() throws {

        for entity in ["&eacute;", "&#233;", "&#xE9;"] {
            XCTAssertEqual(try previewPage(head: openGraphImage("https://cdn.example.org/caf\(entity).png")).image, "https://cdn.example.org/caf%C3%A9.png", entity)

            // URL(string:) can encode "%C3%A9" a second time if the space next to it isn't encoded too
            XCTAssertEqual(try previewPage(head: openGraphImage("https://cdn.example.org/caf\(entity) au lait.png")).image, "https://cdn.example.org/caf%C3%A9%20au%20lait.png", entity)
            XCTAssertEqual(try previewPage(refreshes: ["/blog/post": "0; url=https://example.com/caf\(entity) au lait"]).finalUrl?.absoluteString, "https://example.com/caf%C3%A9%20au%20lait", entity)
        }

        // A host isn't percent-encoded
        XCTAssertEqual(try previewPage(head: openGraphImage("https://bücher.example/caf&eacute;.png")).image, "https://bücher.example/caf%C3%A9.png")

    }

    func testNamedEntitiesOfEveryKind() {

        // An ASCII character, a digit in the name, an invisible character, one beyond U+FFFF and two at once
        XCTAssertEqual("a&num;b".entitiesDecoded, "a#b")
        XCTAssertEqual("a&semi;b".entitiesDecoded, "a;b")
        XCTAssertEqual("a&frac12;b".entitiesDecoded, "a½b")
        XCTAssertEqual("a&ZeroWidthSpace;b".entitiesDecoded, "a\u{200B}b")
        XCTAssertEqual("a&Afr;b".entitiesDecoded, "a\u{1D504}b")
        XCTAssertEqual("a&NotEqualTilde;b".entitiesDecoded, "a\u{2242}\u{338}b")

    }

    func testImageWithOldFormsOfEntitiesInURL() throws {

        // Some names, and all numbers, don't need a ";". The numbers from 128 to 159 are Windows-1252 characters
        XCTAssertEqual(try previewPage(head: openGraphImage("/caf&eacute.png")).image, "https://example.com/caf%C3%A9.png")
        XCTAssertEqual(try previewPage(head: openGraphImage("/caf&#233.png")).image, "https://example.com/caf%C3%A9.png")
        XCTAssertEqual(try previewPage(head: openGraphImage("/it&#146;s.png")).image, "https://example.com/it%E2%80%99s.png")

    }

    func testTwitterImageAndVideoWithTextThatIsNotAnEntity() throws {

        XCTAssertEqual(try previewPage(head: "<meta name=\"twitter:image\" content=\"/a.png?w=1&copy=2&amp;f=b.png\">").image, "https://example.com/a.png?w=1&copy=2&f=b.png")
        XCTAssertEqual(try previewPage(head: "<meta property=\"og:video\" content=\"/a.mp4?w=1&copy=2&amp;h=3\">").video, "https://example.com/a.mp4?w=1&copy=2&h=3")

    }

    func testTwitterImageAndVideoWithNoBreakSpace() throws {

        // It isn't the same file as one with a normal space
        XCTAssertEqual(try previewPage(head: "<meta name=\"twitter:image\" content=\"/a&nbsp;b.png\">").image, "https://example.com/a%C2%A0b.png")
        XCTAssertEqual(try previewPage(head: "<meta property=\"og:video\" content=\"/a&nbsp;b.mp4\">").video, "https://example.com/a%C2%A0b.mp4")

    }

    func testManyURLsWithEntities() {

        // A page can have the same entity, or text that only looks like one, in every image URL
        let start = Date()
        for _ in 0 ..< 2000 {
            XCTAssertEqual("/caf&eacute;.png?a=1&Amp;b=2".entitiesDecoded, "/café.png?a=1&Amp;b=2")
        }

        // The HTML importer took more than 20 seconds
        XCTAssertLessThan(Date().timeIntervalSince(start), 5)

    }

    func testPageWithEntitiesThatAreEncodedTwice() throws {

        let head = """
            <meta property="og:title" content="A&amp;nbsp;title">
            <meta property="og:description" content="A&amp;nbsp;description">
            <meta property="og:video" content="/a&amp;nbsp;video.mp4">
            <link rel="icon" href="/an&amp;nbsp;icon.png">
            """

        for image in [openGraphImage("/an&amp;nbsp;image.png"), "<meta name=\"twitter:image\" content=\"/an&amp;nbsp;image.png\">", "<img src=\"/an&amp;nbsp;image.png\">"] {
            let result = try previewPage(head: head, body: image)

            XCTAssertEqual(result.title, "A&nbsp;title")
            XCTAssertEqual(result.description, "A&nbsp;description")
            XCTAssertEqual(result.video, "https://example.com/a&nbsp;video.mp4")
            XCTAssertEqual(result.icon, "https://example.com/an&nbsp;icon.png")
            XCTAssertEqual(result.image, "https://example.com/an&nbsp;image.png", image)
        }

        XCTAssertEqual(try previewPage(refreshes: ["/blog/post": "0; url=/a&amp;nbsp;page"]).finalUrl?.absoluteString, "https://example.com/a&nbsp;page")

    }

    func testImageWithTextThatIsNotAnEntity() throws {

        // A name before a "=" isn't an entity, and an entity is only decoded once
        XCTAssertEqual(try previewPage(head: openGraphImage("/p.png?w=1&copy=2")).image, "https://example.com/p.png?w=1&copy=2")
        XCTAssertEqual(try previewPage(head: openGraphImage("/p.png?q=a&amp;amp;b")).image, "https://example.com/p.png?q=a&amp;b")
        XCTAssertEqual(try previewPage(head: openGraphImage("/p.png?q=a&amp;eacute;b")).image, "https://example.com/p.png?q=a&eacute;b")

        // These aren't names of entities. "&copyright;" starts with one, and "&Amp;" has the wrong case
        for text in ["&copyright;", "&Amp;", "&unknown;"] {
            XCTAssertEqual(try previewPage(head: openGraphImage("/p.png?q=a\(text)b")).image, "https://example.com/p.png?q=a\(text)b")
        }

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
        XCTAssertEqual(try previewPage(body: "<img alt='27\" monitor' src=\"/a.png\">").image, "https://example.com/a.png")
        XCTAssertEqual(try previewPage(body: "<img class=\"lazy\" data-src=\"/a.png\">").image, "https://example.com/a.png")

    }

    func testOpenGraphImageWithContentBeforeProperty() throws {

        // The content of the next tag isn't the image
        let result = try previewPage(head: "<meta content=\"/a.png\" property=\"og:image\"><meta property=\"og:title\" content=\"Title\">")

        XCTAssertEqual(result.image, "https://example.com/a.png")

    }

    func testOpenGraphImageWithoutImageExtension() throws {

        // The order of the attributes makes no difference
        for url in ["https://example.com/photo.jpg?w=1200", "https://example.com/photos/1200", "https://example.com/photo.webp"] {
            for tag in ["<meta property=\"og:image\" content=\"\(url)\">", "<meta content=\"\(url)\" property=\"og:image\">", "<meta data-rh=\"true\" content=\"\(url)\" property=\"og:image\" />"] {
                let result = try previewPage(head: tag, body: "<img class=\"a\" src=\"/body.png\" alt=\"\">")

                XCTAssertEqual(result.image, url, tag)
                XCTAssertEqual(result.images, [url], tag)
            }
        }

    }

    func testOpenGraphImagesWithAttributesInAnyOrder() {

        let tags = "<meta content=\"/first?w=1\" property=\"og:image\"><meta property=\"og:image\" content=\"/second?w=1\"><meta content=\"/third.png\" property=\"og:image\">"

        XCTAssertEqual(slp.crawlImages(tags, result: Response()).images, ["/first?w=1", "/second?w=1", "/third.png"])

    }

    func testOpenGraphImageWithContentBeforeOtherFormsOfProperty() throws {

        for property in ["property = \"og:image\"", "property='og:image'", "name=\"og:image\""] {
            XCTAssertEqual(try previewPage(head: "<meta content=\"/a?w=1\" \(property)>").image, "https://example.com/a?w=1", property)

            // The first image on the page is used, even if a later one has the usual form
            XCTAssertEqual(try previewPage(head: "<meta content=\"/first.png\" \(property)>" + openGraphImage("/second.png")).image, "https://example.com/first.png", property)
        }

    }

    func testOpenGraphImageWithContentBeforePropertyAndTwitterImage() throws {

        // The Open Graph image is used, like it is when its property comes first
        let result = try previewPage(head: "<meta name=\"twitter:image\" content=\"/twitter.png\"><meta content=\"/a.png?w=1200\" property=\"og:image\">")

        XCTAssertEqual(result.image, "https://example.com/a.png?w=1200")

    }

    func testContentThatIsNotAnOpenGraphImage() throws {

        let image = "<img class=\"a\" src=\"/body.png\" alt=\"\">"

        for tag in ["<meta content=\"1200\" property=\"og:image:width\">", "<meta property=\"og:description\" content=\"About og:image\">", "<meta content=\"About og:image\" property=\"og:description\">", "<meta content=\"\" property=\"og:image\">","<meta content=\"/other\" property=\"og:url\"><meta property=\"og:image\">"] {
            XCTAssertEqual(try previewPage(head: tag, body: image).image, "https://example.com/body.png", tag)
        }

    }

    // MARK: - Short URLs
    func testOpenGraphImageWithOneCharacterURL() throws {

        XCTAssertEqual(try previewPage(head: openGraphImage("a")).images, ["https://example.com/blog/a"])

        // The text up to the next quote isn't part of the image
        XCTAssertEqual(try previewPage(head: openGraphImage("a") + "<meta property=\"og:title\" content=\"Title\">").images, ["https://example.com/blog/a"])
        XCTAssertEqual(slp.crawlImages(openGraphImage("a") + openGraphImage("b"), result: Response()).images, ["a", "b"])

        // The first image is the main one, even if only a later one has a file extension
        let result = try previewPage(head: openGraphImage("a") + openGraphImage("b.png"))

        XCTAssertEqual(result.image, "https://example.com/blog/a")
        XCTAssertEqual(result.images, ["https://example.com/blog/a", "https://example.com/blog/b.png"])

    }

    func testImageTagWithOneCharacterURL() throws {

        XCTAssertEqual(try previewPage(body: "<img src=\"a\">").images, ["https://example.com/blog/a"])

        // The text up to the next quote isn't part of the image
        XCTAssertEqual(try previewPage(body: "<img src=\"a\" alt=\"Photo\">").images, ["https://example.com/blog/a"])
        XCTAssertEqual(slp.crawlImages("<img src=\"a\"><img src=\"b\">", result: Response()).images, ["a", "b"])

    }

    func testImageWithBlankURL() throws {

        // A blank URL would resolve to the folder of the page, which isn't an image
        for url in ["", " ", "\n  "] {
            XCTAssertNil(try previewPage(head: openGraphImage(url) + "<meta property=\"og:title\" content=\"Title\">").image, url.debugDescription)
            XCTAssertNil(try previewPage(body: "<img src=\"\(url)\" alt=\"Photo\">").image, url.debugDescription)
            XCTAssertEqual(try previewPage(head: openGraphImage(url), body: "<img src=\"\(url)\" alt=\"Photo\"><img src=\"/b.png\">").images, ["https://example.com/b.png"], url.debugDescription)
        }

    }

    // MARK: - Single quotes
    func testImageTagWithSingleQuotes() throws {

        for tag in ["<img src='/photo.jpg'>", "<img class=\"a\" src='/photo.jpg' alt=\"\"/>", "<img alt='27\" monitor' src='/photo.jpg'>", "<img class='lazy' data-src='/photo.jpg'>"] {
            XCTAssertEqual(try previewPage(body: tag).image, "https://example.com/photo.jpg", tag)
        }

        XCTAssertEqual(try previewPage(body: "<img src='/a.png'><img src=\"/b.png\"><img src='/c.png'>").images, ["https://example.com/a.png", "https://example.com/b.png", "https://example.com/c.png"])

    }

    func testOpenGraphImageWithSingleQuotes() throws {

        // Only an image with a known extension is found by crawlMetaTags. crawlImages finds the other one
        for url in ["https://example.com/photo.jpg", "https://example.com/photo?id=1"] {
            for tag in ["<meta property='og:image' content='\(url)'>", "<meta property=\"og:image\" content='\(url)' />", "<meta property='og:image' content=\"\(url)\">", "<meta content='\(url)' property='og:image'>"] {
                let result = try previewPage(head: tag, body: "<img src=\"/other.png\">")

                XCTAssertEqual(result.image, url, tag)
                XCTAssertEqual(result.images, [url], tag)
            }
        }

    }

    func testShortURLsWithSingleQuotes() throws {

        XCTAssertEqual(try previewPage(head: "<meta property='og:image' content='a'><meta property='og:title' content='Title'>").images, ["https://example.com/blog/a"])
        XCTAssertEqual(try previewPage(body: "<img src='a' alt='Photo'>").images, ["https://example.com/blog/a"])

        for url in ["", " "] {
            XCTAssertEqual(try previewPage(head: "<meta property='og:image' content='\(url)'>", body: "<img src='\(url)' alt='Photo'><img src='/b.png'>").images, ["https://example.com/b.png"], url.debugDescription)
        }

    }

    func testOtherMetaTagsWithSingleQuotes() throws {

        for (property, content) in [("'", "'"), ("\"", "'"), ("'", "\"")] {
            let head = [("property", "og:title", "The title"), ("name", "description", "The description"), ("name", "twitter:image", "/a.png"), ("property", "og:video", "/a.mp4")].map {
                "<meta \($0.0)=\(property)\($0.1)\(property) content=\(content)\($0.2)\(content)>"
            }.joined()
            let result = try previewPage(head: head)

            XCTAssertEqual(result.title, "The title", head)
            XCTAssertEqual(result.description, "The description", head)
            XCTAssertEqual(result.image, "https://example.com/a.png", head)
            XCTAssertEqual(result.video, "https://example.com/a.mp4", head)
        }

    }

    func testMetaTagWithOtherQuotesInContent() throws {

        XCTAssertEqual(try previewPage(head: "<meta property=\"og:title\" content=\"It's a 'title'\">").title, "It's a 'title'")
        XCTAssertEqual(try previewPage(head: "<meta property='og:title' content='A \"title\"'>").title, "A \"title\"")

        // An apostrophe that isn't escaped doesn't end the content
        XCTAssertEqual(try previewPage(head: "<meta property='og:title' content='John's Bakery'>").title, "John's Bakery")
        XCTAssertEqual(try previewPage(head: "<meta content='The dogs' home' property='og:title' />").title, "The dogs' home")
        XCTAssertEqual(try previewPage(head: "<meta name='description' content='It's fresh'>").description, "It's fresh")
        XCTAssertEqual(try previewPage(head: "<meta content='Today's special = free shipping' property=\"og:title\">").title, "Today's special = free shipping")

        // An attribute without a value can follow the content
        for property in ["property='og:title'", "property=\"og:title\""] {
            XCTAssertEqual(try previewPage(head: "<meta content='The title' data-next-head \(property) />").title, "The title", property)
        }

    }

    func testImageWithMissingSingleQuote() throws {

        // The text up to the next quote isn't an image
        XCTAssertEqual(try previewPage(head: "<meta property='og:image' content='/broken><meta property='og:title' content='Title'>", body: "<img src=\"/a.png\">").images, ["https://example.com/a.png"])
        XCTAssertEqual(try previewPage(body: "<img src='/broken><img src='/a.png'>").images, ["https://example.com/a.png"])

    }

    func testImageWithApostropheInURL() throws {

        // The text up to the apostrophe isn't an image. crawlMetaTags finds the whole URL
        XCTAssertEqual(try previewPage(head: "<meta property='og:image' content='/uploads/O'Brien.jpg'>", body: "<img src=\"/a.png\">").images, ["https://example.com/uploads/O'Brien.jpg"])
        XCTAssertEqual(try previewPage(body: "<img src='/uploads/O'Brien.jpg'><img src='/a.png'>").images, ["https://example.com/a.png"])

    }

    func testImageInAnAttribute() throws {

        // The image is only shown when the button is clicked
        for content in ["\"<b>Help</b><img src='/help.png'>\"", "'<b>Help</b><img src=\"/help.png\">'"] {
            XCTAssertEqual(try previewPage(body: "<button data-bs-content=\(content)>Help</button><img src='/a.png'>").images, ["https://example.com/a.png"], content)
            XCTAssertEqual(try previewPage(body: "<img src='/a.png' data-bs-content=\(content)>").images, ["https://example.com/a.png"], content)
            XCTAssertEqual(try previewPage(body: "<img :src='product.image' data-bs-content=\(content)><img src='/a.png'>").images, ["https://example.com/a.png"], content)
        }

    }

    func testSingleQuotedSourceThatIsNotAnImage() throws {

        // A placeholder for an image that a script loads
        for url in ["data:image/gif;base64,R0lGODlhAQABAAAAACw=", " data:image/gif;base64,R0lGODlhAQABAAAAACw=", "/blank.gif"] {
            XCTAssertEqual(try previewPage(body: "<img src='\(url)' data-src=\"/a.png\">").images, ["https://example.com/a.png"], url)
        }

        XCTAssertEqual(try previewPage(body: "<img src='/blank.gif' x-show=\"photos.length > 0\" data-src=\"/a.png\">").images, ["https://example.com/a.png"])
        for name in ["data-lazy-src", "data-lazysrc", "data-flickity-lazyload-src", "data-orig-src", "data-wpfc-original-src"] {
            for attributes in ["src='/blank.gif' \(name)=\"/a.png\"", "src='/blank.gif' \(name)='/a.png'", "\(name)='/a.png'"] {
                XCTAssertEqual(try previewPage(body: "<img \(attributes)>").images, ["https://example.com/a.png"], attributes)
            }
        }

        XCTAssertEqual(try previewPage(body: "<img src=' data:image/gif;base64,R0lGODlhAQABAAAAACw='><img src=\"/a.png\">").images, ["https://example.com/a.png"])

        // It's the only image if the data-src isn't one
        for url in ["", "/full/{{product.id}}.png", "/a_{width}x.png", "data:image/gif;base64,R0lGODlhAQABAAAAACw="] {
            XCTAssertEqual(try previewPage(body: "<img src='/a.png' data-src='\(url)'>").images, ["https://example.com/a.png"], url)
        }

        // The other image isn't a replacement for the source
        for name in ["data-thumb-src", "data-hover-src"] {
            for attributes in ["src='/a.png' \(name)='/b.png'", "\(name)='/b.png' src='/a.png'", "\(name)='/b.png' src=\"/a.png\""] {
                XCTAssertEqual(try previewPage(body: "<img \(attributes)>").images, ["https://example.com/a.png"], attributes)
            }
        }

        // A formula isn't a template
        for tag in ["<img src='/render?tex=x_{2}'>", "<img src='/blank.gif' data-src='/render?tex=x_{2}'>"] {
            XCTAssertEqual(try previewPage(body: tag).images, ["https://example.com/render?tex=x_%7B2%7D"], tag)
        }

        // An expression that a script replaces with a URL
        for source in [":src='product.image'", ":src=\"product.image\"", "v-bind:src='product.image'", ":data-src='product.image'", "ng-src='{{product.image}}'", "ng-src='/img/{{product.id}}.png'", "src='/img/{{product.id}}.png'", "data-src='/a_{width}x.png'"] {
            XCTAssertEqual(try previewPage(body: "<img \(source)><img src=\"/a.png\">").images, ["https://example.com/a.png"], source)
            XCTAssertEqual(try previewPage(body: "<img \(source) src=\"/a.png\">").images, ["https://example.com/a.png"], source)
        }

        // In double quotes, the first source is still the image, whatever its name is
        XCTAssertEqual(try previewPage(body: "<img data-thumb-src=\"/b.png\" src='/a.png'>").images, ["https://example.com/b.png"])
        XCTAssertEqual(try previewPage(body: "<img src=\"/blank.gif\" data-src=\"/a.png\">").images, ["https://example.com/blank.gif"])
        XCTAssertEqual(try previewPage(body: "<img data-src=\"/a_{width}x.png\" src=\"/a.png\">").images, ["https://example.com/a_%7Bwidth%7Dx.png"])

    }

    func testLongURLThatIsNotAnOpenGraphImage() {

        // This takes a few milliseconds, or more than a minute if the time grows with the square of the length
        let url = "data:image/png;base64," + String(repeating: "A", count: 100_000)
        let start = ProcessInfo.processInfo.systemUptime

        XCTAssertFalse(url.isOpenGraphImage())
        XCTAssertLessThan(ProcessInfo.processInfo.systemUptime - start, 10)

    }

    func testTextThatLooksLikeAScriptTag() throws {

        // The script tag in the text isn't a tag, so the tags between it and the real script are active
        let texts = ["<title>How the <script> tag works</title>\n", "<title>Where to put <link> and <script> tags</title>\n", "<meta name=\"description\" content=\"How the <script> tag works\">\n", "<meta name='description' content='How the <b> and <script> tags work'>\n"]
        let script = "\n<script>\n" + String(repeating: "var a = 1;\n", count: 20_000) + "var tag = \"<img src='/pixel.gif'>\";\n</script>"

        for text in texts {
            XCTAssertEqual(try previewPage(head: text + openGraphImage("/a.png") + script).images, ["https://example.com/a.png"], text)
            XCTAssertEqual(try previewPage(head: text + script, body: "<img src=\"/a.png\">").images, ["https://example.com/a.png"], text)
        }

    }

    func testTagsThatAreNotActive() throws {

        let image = "<img src=\"/a.png\">"

        for tag in ["<!--\n<img src=\"/old.png\">\n-->", "<script>\nvar tag = '<img src=\"/pixel.gif\">';\n</script>", "<!--\n<img src='/old.png'>\n-->", "<script>\nvar tag = \"<img src='\" + url + \"'>\";\n</script>", "<script>\nvar tag = \"<img src='/pixel.gif'>\";\n</script>", "<script>var tag = '<img src=\"/ad.png\"><script src=\"/ad.js\"><\\/script>';</script>", "<script>var i = html.indexOf(' src=\"');</script>\n<script type=\"text/template\">\n<img src='/pixel.gif'>\n</script>", "<a href=\"/other>The closing quote is missing</a><script>\nvar tag = \"<img src='/pixel.gif'>\";\n</script>"] {
            XCTAssertEqual(try previewPage(body: tag + image).images, ["https://example.com/a.png"], tag)
        }

        // The start of the script has to be found after a broken tag, and after an SVG icon with an empty title
        let script = "<script>\nvar root = \"/images/\";\nvar tag = \"<img src='/pixel.gif'>\";\n</script>"

        for tag in ["<a href=\"/other>The closing quote is missing</a>", "<link href=\"/a.css\"\n", "<svg><title/></svg>"] {
            XCTAssertEqual(try previewPage(body: tag + script + "<svg><title>Star</title></svg>" + image).images, ["https://example.com/a.png"], tag)
        }

        // An image in a noscript is often the only one with the URL of an image that a script loads
        XCTAssertEqual(try previewPage(body: "<noscript>\n<img src='/a.png'>\n</noscript>").images, ["https://example.com/a.png"])

        for tag in ["<!--\n<meta property='og:image' content='/old.png'>\n<meta property='og:title' content='Old'>\n-->", "<script>\nvar tags = \"<meta property='og:image' content='/old.png'><meta property='og:title' content='Old'>\";\n</script>"] {
            let result = try previewPage(head: tag, body: image)

            XCTAssertEqual(result.images, ["https://example.com/a.png"], tag)
            XCTAssertEqual(result.title, "A page with images", tag)
        }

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

    func testImageLinkRedirectedToPage() throws {

        // A server can send XHTML only to a client that accepts it, and the HEAD doesn't say that it does
        for (contentTypeOfHEAD, contentTypeOfGET) in [("text/html", "text/html"), ("text/html", "application/xhtml+xml"), ("application/xhtml+xml", "application/xhtml+xml")] {
            let cache = InMemoryCache()
            let result = try previewPage(at: "https://example.com/photo.jpg", head: openGraphImage("a.png"), redirectsOfGET: ["/photo.jpg": "https://www.example.org/photos/1"], contentTypeOfHEAD: contentTypeOfHEAD, contentTypeOfGET: contentTypeOfGET, cache: cache)
            let types = "HEAD \(contentTypeOfHEAD), GET \(contentTypeOfGET)"

            XCTAssertEqual(result.title, "A page with images", types)
            XCTAssertEqual(result.image, "https://www.example.org/photos/a.png", types)
            XCTAssertEqual(result.url?.absoluteString, "https://example.com/photo.jpg", types)
            XCTAssertEqual(result.finalUrl?.absoluteString, "https://www.example.org/photos/1", types)

            // The page is cached for the link, not for the page that only the GET was redirected to
            XCTAssertNotNil(cache.slp_getCachedResponse(url: "https://example.com/photo.jpg"), types)
            XCTAssertNil(cache.slp_getCachedResponse(url: "https://www.example.org/photos/1"), types)
        }

    }

    func testImageLinkThatIsAPage() throws {

        // Like the page about a file on Wikipedia, or an image link that redirects to a page with such a URL
        for redirects in [[:], ["/photo.jpg": "https://example.com/wiki/File:Photo.jpg"]] {
            let url = redirects.isEmpty ? "https://example.com/wiki/File:Photo.jpg" : "https://example.com/photo.jpg"
            let result = try previewPage(at: url, head: openGraphImage("a.png"), redirectsOfGET: redirects)

            XCTAssertEqual(result.title, "A page with images", url)
            XCTAssertEqual(result.image, "https://example.com/wiki/a.png", url)
            XCTAssertEqual(result.finalUrl?.absoluteString, "https://example.com/wiki/File:Photo.jpg", url)
        }

    }

    func testImageLinkIsNotDownloaded() throws {

        let result = try previewPage(at: "https://example.com/photo.jpg", contentTypeOfHEAD: "image/jpeg", contentTypeOfGET: "image/jpeg")

        XCTAssertEqual(result.title, "")
        XCTAssertEqual(result.image, "https://example.com/photo.jpg")
        XCTAssertEqual(PageStub.userAgentsOfGET.count, 0)

    }

    func testImageLinkWithErrorPageForHEAD() throws {

        // A server that doesn't support HEAD can answer it with an HTML page, but the link is still an image
        let result = try previewPage(at: "https://example.com/photo.jpg", statusOfHEAD: 405, contentTypeOfGET: "image/jpeg")

        XCTAssertEqual(result.title, "")
        XCTAssertEqual(result.image, "https://example.com/photo.jpg")
        // The GET that looked for a refresh got the image, so it isn't loaded again
        XCTAssertEqual(PageStub.userAgentsOfGET.count, 1)

    }

    func testImageLinkThatIsAPageOnlyOnce() throws {

        // Some image hosts show a page first, and the image itself to a visitor that has the cookie of that page
        let result = try previewPage(at: "https://example.com/photo.jpg", contentTypeOfSecondGET: "image/jpeg")

        XCTAssertEqual(result.title, "")
        XCTAssertEqual(result.image, "https://example.com/photo.jpg")
        XCTAssertEqual(result.images, ["https://example.com/photo.jpg"])
        XCTAssertEqual(PageStub.userAgentsOfGET.count, 2)

    }

    func testXHTMLPageIsLoadedOnce() throws {

        // Only an image link needs a GET to find out that it is a page
        let result = try previewPage(contentTypeOfHEAD: "application/xhtml+xml", contentTypeOfGET: "application/xhtml+xml")

        XCTAssertEqual(result.title, "A page with images")
        XCTAssertEqual(PageStub.userAgentsOfGET.count, 1)

    }

    func testPageWithImageLinkInQuery() throws {

        // The link in the query is previewed instead of the page, and that is an image
        let result = try previewPage(at: "https://example.com/view?url=https%3A%2F%2Fcdn.example.org%2Fphoto.jpg", head: openGraphImage("a.png"))

        XCTAssertEqual(result.title, "")
        XCTAssertEqual(result.image, "https://cdn.example.org/photo.jpg")

    }

    func testRedirectToPageWithImageLinkInQuery() throws {

        // The link in the query is the page that the GET was redirected to
        let target = "https://example.org/wiki/File:Photo.jpg"
        let result = try previewPage(at: "https://example.com/view?url=https%3A%2F%2Fexample.org%2Fwiki%2FFile%3APhoto.jpg", head: openGraphImage("a.png"), redirectsOfGET: ["/view": target])

        XCTAssertEqual(result.title, "A page with images")
        XCTAssertEqual(result.image, "https://example.org/wiki/a.png")
        XCTAssertEqual(result.finalUrl?.absoluteString, target)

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

    func testMetaRefreshToURLWithAnotherURLInQuery() throws {

        let result = try previewPage(refreshes: ["/blog/post": "0; url=/login?return_url=%2Fmembers%2Fpost"])

        XCTAssertEqual(result.finalUrl?.absoluteString, "https://example.com/login?return_url=%2Fmembers%2Fpost")

    }

    func testEveryGETHasTheSameUserAgent() throws {

        // A server can send another page to a browser that it doesn't know
        _ = try previewPage()

        XCTAssertEqual(PageStub.userAgentsOfGET.count, 2)
        XCTAssertEqual(Set(PageStub.userAgentsOfGET).count, 1)

    }

    func testPageWithoutCharset() throws {

        let result = try previewPage(head: openGraphImage("a.png"), redirectsOfGET: ["/blog/post": "https://example.com/new/post"], contentTypeOfGET: "text/html")

        XCTAssertEqual(result.title, "A page with images")
        XCTAssertEqual(result.image, "https://example.com/new/a.png")

    }

    func testCachedResponseHasTheRequestedURL() throws {

        let refreshes = ["/old/post": "0; url=/next", "/other/post": "0; url=/next"]

        for contentType in ["text/html", "text/plain"] {
            let cache = InMemoryCache()

            // The second page is cached because the first one refreshes to it, and the third one refreshes to it too
            for (url, paths) in [("https://example.com/old/post", ["/old/post", "/next"]), ("https://example.com/next", []), ("https://example.com/other/post", ["/other/post", "/next"])] {
                let result = try previewPage(at: url, refreshes: refreshes, contentTypeOfHEAD: contentType, cache: cache)

                XCTAssertEqual(result.url?.absoluteString, url, contentType)
                XCTAssertEqual(result.finalUrl?.absoluteString, "https://example.com/next", contentType)
                XCTAssertEqual(PageStub.pathsOfHEAD, paths, contentType)

                for cachedURL in [url, "https://example.com/next"] {
                    XCTAssertEqual(cache.slp_getCachedResponse(url: cachedURL)?.finalUrl?.absoluteString, "https://example.com/next", contentType)
                }
            }

            // The third one uses the cached response for /next. It only downloads /next to look for a refresh, if HEAD is HTML
            XCTAssertEqual(PageStub.userAgentsOfGET.count, contentType == "text/html" ? 2 : 1, contentType)
        }

    }

    func testMetaRefreshWithoutURL() throws {

        for content in ["30", "0; url=", "0; url=''"] {
            XCTAssertEqual(try previewPage(refreshes: ["/blog/post": content]).finalUrl?.absoluteString, "https://example.com/blog/post", content)
        }

    }

    func testMetaRefresh() throws {

        for content in ["0;url=/next/post", "0; url=/next/post", "0; URL='/next/post'", "0; url = /next/post"] {
            let result = try previewPage(at: "https://example.com/old/post", head: openGraphImage("a.png"), refreshes: ["/old/post": content])

            XCTAssertEqual(result.finalUrl?.absoluteString, "https://example.com/next/post", content)
            XCTAssertEqual(result.image, "https://example.com/next/a.png", content)
        }

    }

    func testMetaRefreshWhenHEADIsNotHTML() throws {

        // Some servers answer HEAD without a type or with another one, and GET with the page
        for contentType in [nil, "text/plain", "application/json"] {
            let name = contentType ?? "no type"
            let result = try previewPage(at: "https://example.com/old/post", head: openGraphImage("a.png"), refreshes: ["/old/post": "0; url=/next/post"], contentTypeOfHEAD: contentType)

            XCTAssertEqual(result.url?.absoluteString, "https://example.com/old/post", name)
            XCTAssertEqual(result.finalUrl?.absoluteString, "https://example.com/next/post", name)
            XCTAssertEqual(result.title, "A page with images", name)
            XCTAssertEqual(result.image, "https://example.com/next/a.png", name)
        }

    }

    func testMetaRefreshWhenHEADIsAnHTMLErrorPage() throws {

        // The type is the one of the error page, so it says nothing about the page that GET returns
        let result = try previewPage(at: "https://example.com/old/post", head: openGraphImage("a.png"), refreshes: ["/old/post": "0; url=/next/post"], statusOfHEAD: 405)

        XCTAssertEqual(result.finalUrl?.absoluteString, "https://example.com/next/post")
        XCTAssertEqual(result.image, "https://example.com/next/a.png")

        // Each of the two pages is only downloaded once
        XCTAssertEqual(PageStub.userAgentsOfGET.count, 2)

    }

    func testMetaRefreshOfPageWithAppLinkInQuery() throws {

        // The refresh leads to a page, and the link in the query only to an app
        for status in [200, 405] {
            let result = try previewPage(at: "https://example.com/open?url=myapp%3A%2F%2Fpost%2F1", refreshes: ["/open": "0; url=/web/post/1"], statusOfHEAD: status)

            XCTAssertEqual(result.finalUrl?.absoluteString, "https://example.com/web/post/1", "\(status)")
        }

    }

    func testImageLinkToPageWithErrorPageForHEAD() throws {

        // Only the GET shows that this link leads to a page
        let result = try previewPage(at: "https://example.com/photo.jpg", head: openGraphImage("a.png"), statusOfHEAD: 405)

        XCTAssertEqual(result.title, "A page with images")
        XCTAssertEqual(result.image, "https://example.com/a.png")

    }

    func testMetaRefreshOfXHTMLPage() throws {

        let result = try previewPage(refreshes: ["/blog/post": "0; url=/next"], contentTypeOfHEAD: "application/xhtml+xml", contentTypeOfGET: "application/xhtml+xml; charset=utf-8")

        XCTAssertEqual(result.finalUrl?.absoluteString, "https://example.com/next")

    }

    func testMetaRefreshOfPageInQuery() throws {

        // The page in the query is only requested with GET
        let result = try previewPage(at: "https://example.com/out?url=https%3A%2F%2Fwww.example.org%2Fpost", refreshes: ["/post": "0; url=/next"])

        XCTAssertEqual(result.finalUrl?.absoluteString, "https://www.example.org/next")

    }

    func testMetaRefreshToApp() throws {

        // Only the app can open the link, so the preview describes the page itself
        let head = "<meta http-equiv=\"refresh\" content=\"0; url=myapp://post/1\">" + openGraphImage("a.png")

        for contentType in ["text/html", "text/plain"] {
            let result = try previewPage(head: head, contentTypeOfHEAD: contentType)

            XCTAssertEqual(result.finalUrl?.absoluteString, "https://example.com/blog/post", contentType)
            XCTAssertEqual(result.image, "https://example.com/blog/a.png", contentType)
        }

    }

    func testMetaRefreshToURLWithoutPreview() throws {

        // The link leads to an app, so it has no preview. The page that refreshes to it still has one
        let head = "<meta http-equiv=\"refresh\" content=\"0; url=/open?url=myapp%3A%2F%2Fpost%2F1\">" + openGraphImage("a.png")
        let result = try previewPage(head: head, contentTypeOfHEAD: "text/plain")

        XCTAssertEqual(PageStub.pathsOfHEAD, ["/blog/post", "/open"])
        XCTAssertEqual(result.finalUrl?.absoluteString, "https://example.com/blog/post")
        XCTAssertEqual(result.title, "A page with images")
        XCTAssertEqual(result.image, "https://example.com/blog/a.png")

    }

    func testMetaRefreshInPlainText() throws {

        // A browser shows the source of a page that is served as plain text, so the refresh in it does nothing
        let result = try previewPage(refreshes: ["/blog/post": "0; url=/next"], contentTypeOfHEAD: "text/plain", contentTypeOfGET: "text/plain; charset=utf-8")

        XCTAssertEqual(result.finalUrl?.absoluteString, "https://example.com/blog/post")

    }

    func testMetaRefreshWithOtherQuotes() throws {

        for tag in ["<meta http-equiv='refresh' content='0; url=\"/next\"'>", "<meta content=\"0; url=/next\" http-equiv=\"Refresh\" />", "<meta http-equiv=refresh content=0;url=/next>"] {
            XCTAssertEqual(try previewPage(head: tag).finalUrl?.absoluteString, "https://example.com/next", tag)
        }

    }

    func testMetaRefreshOnSeveralLines() throws {

        for lineBreak in ["\n", "\r\n"] {
            let result = try previewPage(head: "<meta" + lineBreak + "http-equiv=\"refresh\"" + lineBreak + "content=\"0; url=/next\"" + lineBreak + ">")

            XCTAssertEqual(result.finalUrl?.absoluteString, "https://example.com/next", lineBreak.debugDescription)
        }

    }

    func testMetaRefreshToURLWithGreaterThan() throws {

        let result = try previewPage(head: "<meta http-equiv=\"refresh\" content=\"0; url=/next?q=a>b\">")

        XCTAssertEqual(result.finalUrl?.absoluteString, "https://example.com/next?q=a%3Eb")

    }

    func testMetaRefreshToURLWithSpecialCharacters() throws {

        for content in ["0; url=/next;id=1?a=1&amp;b=2&copy=3", "0; url='/next;id=1?a=1&amp;b=2&copy=3'"] {
            let result = try previewPage(refreshes: ["/blog/post": content])

            XCTAssertEqual(result.finalUrl?.absoluteString, "https://example.com/next;id=1?a=1&b=2&copy=3", content)
        }

        XCTAssertEqual(try previewPage(refreshes: ["/blog/post": "0;url=/shop/👕-sale"]).finalUrl?.absoluteString, "https://example.com/shop/%F0%9F%91%95-sale")

    }

    func testMetaRefreshOfPageWithOtherEncoding() throws {

        let head = "<meta charset=\"windows-1252\"><meta name=\"author\" content=\"René\"><meta http-equiv=\"refresh\" content=\"0; url=/next\">"

        for contentType in ["text/html", "text/html; charset=windows-1252"] {
            let result = try previewPage(head: head, contentTypeOfGET: contentType, encoding: .windowsCP1252)

            XCTAssertEqual(result.finalUrl?.absoluteString, "https://example.com/next", contentType)
        }

    }

    func testMetaRefreshRelativeToRedirectedPage() throws {

        for contentType in ["text/html", "text/plain"] {
            let result = try previewPage(at: "https://example.com/start", refreshes: ["/old/post": "0;url=next"], redirectsOfGET: ["/start": "https://example.com/old/post"], contentTypeOfHEAD: contentType)

            XCTAssertEqual(result.finalUrl?.absoluteString, "https://example.com/old/next", contentType)
        }

    }

    func testMetaRefreshWithBaseTag() throws {

        let refresh = "<meta http-equiv=\"refresh\" content=\"0; url=next\">"

        XCTAssertEqual(try previewPage(head: "<base href=\"https://other.example/b/\">" + refresh).finalUrl?.absoluteString, "https://other.example/b/next")
        XCTAssertEqual(try previewPage(head: "<base href=\"/r&amp;d/\">" + refresh).finalUrl?.absoluteString, "https://example.com/r&d/next")

        // The refresh is relative to the page if the base tag is in a comment
        XCTAssertEqual(try previewPage(head: "<!--\n<base href=\"https://staging/\">\n-->" + refresh).finalUrl?.absoluteString, "https://example.com/blog/next")

        // A browser resolves the refresh as soon as it reads it, so a base tag after it is not used
        XCTAssertEqual(try previewPage(head: refresh + "<base href=\"https://other.example/b/\">").finalUrl?.absoluteString, "https://example.com/blog/next")

    }

    func testMetaRefreshWithBaseTagRelativeToRedirectedPage() throws {

        let head = "<base href=\"/resource/\"><meta http-equiv=\"refresh\" content=\"0; url=next\">"
        let result = try previewPage(at: "https://example.com/start", head: head, redirectsOfGET: ["/start": "https://other.example/old/post"])

        XCTAssertEqual(result.finalUrl?.absoluteString, "https://other.example/resource/next")

    }

    func testMetaRefreshWithBaseTagThatRepeats() throws {

        // With its base tag, the page reloads itself. The refresh is ignored, so only the usual two GETs are sent
        let reload = "<base href=\"/\"><meta http-equiv=\"refresh\" content=\"300; url=blog/post\">"
        XCTAssertEqual(try previewPage(head: reload).finalUrl?.absoluteString, "https://example.com/blog/post")
        XCTAssertEqual(PageStub.userAgentsOfGET.count, 2)

        // Every page refreshes to a new URL, because its base tag is relative to the page
        let wait = "<base href=\"wait/\"><meta http-equiv=\"refresh\" content=\"0; url=post\">"
        XCTAssertEqual(try previewPage(head: wait).finalUrl?.absoluteString, "https://example.com/blog/" + String(repeating: "wait/", count: 10) + "post")

    }

    func testMetaRefreshThatRepeats() throws {

        // A page that reloads itself, and two pages that refresh to each other.
        // The final URL alone doesn't show how many refreshes were followed, but the HEAD requests do
        for contentType in ["text/html", "text/plain"] {
            XCTAssertEqual(try previewPage(refreshes: ["/blog/post": "300;url=/blog/post"], contentTypeOfHEAD: contentType).finalUrl?.absoluteString, "https://example.com/blog/post", contentType)
            XCTAssertEqual(PageStub.pathsOfHEAD, ["/blog/post"], contentType)

            XCTAssertEqual(try previewPage(at: "https://example.com/a", refreshes: ["/a": "0;url=/b", "/b": "0;url=/a"], contentTypeOfHEAD: contentType).finalUrl?.absoluteString, "https://example.com/a", contentType)
            XCTAssertEqual(PageStub.pathsOfHEAD, ["/a", "/b", "/a"], contentType)
        }

    }

    func testMetaRefreshThatNeverEnds() throws {

        // Every page refreshes to a new URL: /blog/wait/post, /blog/wait/wait/post, ...
        for contentType in ["text/html", "text/plain"] {
            let result = try previewPage(head: "<meta http-equiv=\"refresh\" content=\"0;url=wait/post\">", contentTypeOfHEAD: contentType)

            XCTAssertEqual(result.finalUrl?.absoluteString, "https://example.com/blog/" + String(repeating: "wait/", count: 10) + "post", contentType)
        }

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
    static var statusOfHEAD = 200
    static var contentTypeOfHEAD: String? = "text/html"
    static var contentTypeOfGET = "text/html; charset=utf-8"
    static var contentTypeOfSecondGET: String?
    static var encoding = String.Encoding.utf8
    static var userAgentsOfGET: [String?] = []
    static var pathsOfHEAD: [String] = []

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

        if isHEAD {
            PageStub.pathsOfHEAD.append(url.path)
        } else {
            PageStub.userAgentsOfGET.append(request.value(forHTTPHeaderField: "User-Agent"))
        }

        let contentTypeOfGET = PageStub.userAgentsOfGET.count == 2 ? PageStub.contentTypeOfSecondGET : nil
        let contentType = isHEAD ? PageStub.contentTypeOfHEAD : contentTypeOfGET ?? PageStub.contentTypeOfGET
        let response = HTTPURLResponse(url: url, statusCode: isHEAD ? PageStub.statusOfHEAD : 200, httpVersion: "HTTP/1.1", headerFields: contentType.map { ["Content-Type": $0] })!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        if !isHEAD {
            let refresh = PageStub.refreshes[url.path].map { "<meta http-equiv=\"refresh\" content=\"\($0)\">" }
            client?.urlProtocol(self, didLoad: (refresh ?? PageStub.html).data(using: PageStub.encoding)!)
        }
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() { }

}
