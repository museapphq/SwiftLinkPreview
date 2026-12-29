//
//  CacheTests.swift
//  SwiftLinkPreviewTests
//
//  Created by Adam Wulf on 12/29/26.
//  Copyright © 2026 leocardz.com. All rights reserved.
//

import XCTest
@testable import SwiftLinkPreview

// This class tests that cached responses are returned until they expire, and never after
class CacheTests: XCTestCase {

    // MARK: - Vars
    let url = "https://example.com/article"
    let shortTimeout: TimeInterval = 0.1
    let longTimeout: TimeInterval = 300
    var fileURL: URL!

    // MARK: - SetUps
    override func setUp() {
        super.setUp()

        self.fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("CacheTests-\(UUID().uuidString).json")
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: self.fileURL)

        super.tearDown()
    }

    func response(title: String) -> Response {
        var response = Response()
        response.title = title
        return response
    }

    func waitForShortTimeout() {
        Thread.sleep(forTimeInterval: self.shortTimeout * 2)
    }

    // MARK: - OnDiskCache
    func testOnDiskCacheReturnsUnexpiredResponse() {
        let cache = OnDiskCache(fileURL: self.fileURL, invalidationTimeout: self.longTimeout)
        cache.slp_setCachedResponse(url: self.url, response: self.response(title: "Article"))

        XCTAssertEqual(cache.slp_getCachedResponse(url: self.url)?.title, "Article")
    }

    func testOnDiskCacheRemovesExpiredResponseOnLookup() {
        let cache = OnDiskCache(fileURL: self.fileURL, invalidationTimeout: self.shortTimeout)
        cache.slp_setCachedResponse(url: self.url, response: self.response(title: "Article"))
        XCTAssertEqual(self.savedResponse(from: cache)?.title, "Article")
        self.waitForShortTimeout()

        XCTAssertNil(cache.slp_getCachedResponse(url: self.url))
        XCTAssertNil(self.savedResponse(from: cache))
    }

    // Reads the response back from the file, whether or not it has expired in the given cache.
    func savedResponse(from cache: OnDiskCache) -> Response? {
        // The file is saved asynchronously on the cache's serial queue, so looking up another URL waits for that save.
        XCTAssertNil(cache.slp_getCachedResponse(url: "https://example.com/other"))

        return OnDiskCache(fileURL: self.fileURL, invalidationTimeout: self.longTimeout).slp_getCachedResponse(url: self.url)
    }

    // MARK: - InMemoryCache
    // The expiry tests use a long cleanupInterval so that the cleanup timer never fires during a test.

    // Counts the stored entries directly, because a lookup would hide an expired entry that is still stored.
    // This reads outside the cache's queue, so call it only when no cleanup is pending.
    func storedEntryCount(in cache: InMemoryCache) throws -> Int {
        let entries = try XCTUnwrap(Mirror(reflecting: cache).descendant("cache"))
        return Mirror(reflecting: entries).children.count
    }

    func testInMemoryCacheReturnsUnexpiredResponse() {
        let cache = InMemoryCache(invalidationTimeout: self.longTimeout)
        cache.slp_setCachedResponse(url: self.url, response: self.response(title: "Article"))

        XCTAssertEqual(cache.slp_getCachedResponse(url: self.url)?.title, "Article")
    }

    func testInMemoryCacheRemovesExpiredResponseOnLookup() throws {
        let cache = InMemoryCache(invalidationTimeout: self.shortTimeout, cleanupInterval: self.longTimeout)
        cache.slp_setCachedResponse(url: self.url, response: self.response(title: "Article"))
        self.waitForShortTimeout()

        XCTAssertNil(cache.slp_getCachedResponse(url: self.url))
        XCTAssertEqual(try self.storedEntryCount(in: cache), 0)
    }

    func testInMemoryCacheCleanupRemovesExpiredResponse() throws {
        let cache = InMemoryCache(invalidationTimeout: self.shortTimeout, cleanupInterval: self.longTimeout)
        cache.slp_setCachedResponse(url: self.url, response: self.response(title: "Article"))
        XCTAssertEqual(try self.storedEntryCount(in: cache), 1)
        self.waitForShortTimeout()

        cache.cleanup()

        // Cleanup runs asynchronously on the cache's serial queue, so looking up another URL waits for it to finish.
        XCTAssertNil(cache.slp_getCachedResponse(url: "https://example.com/other"))
        XCTAssertEqual(try self.storedEntryCount(in: cache), 0)
    }

    func testInMemoryCacheCleanupKeepsUnexpiredResponse() {
        let cache = InMemoryCache(invalidationTimeout: self.longTimeout)
        cache.slp_setCachedResponse(url: self.url, response: self.response(title: "Article"))

        cache.cleanup()

        XCTAssertEqual(cache.slp_getCachedResponse(url: self.url)?.title, "Article")
    }

}
