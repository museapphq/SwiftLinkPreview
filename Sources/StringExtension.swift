//
//  StringExtension.swift
//  SwiftLinkPreview
//
//  Created by Leonardo Cardoso on 09/06/2016.
//  Copyright © 2016 leocardz.com. All rights reserved.
//
import Foundation

#if os(iOS) || os(watchOS) || os(tvOS)

    import UIKit

#elseif os(OSX)

    import Cocoa

#endif

extension String {

    // Trim
    var trim: String {

        return self.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines)

    }

    // Remove extra white spaces
    var extendedTrim: String {

        let components = self.components(separatedBy: CharacterSet.whitespacesAndNewlines)
        return components.filter { !$0.isEmpty }.joined(separator: " ").trim

    }

    // Printable ASCII with no "&" or "<" at all, even a literal one as in "AT&T".
    // The HTML importer changes such a string only by collapsing spaces.
    var isPlainText: Bool {

        return self.utf8.allSatisfy { (0x20...0x7E).contains($0) && $0 != UInt8(ascii: "&") && $0 != UInt8(ascii: "<") }

    }

    // Decode HTML entities
    var decoded: String {

        // The HTML importer can take seconds, because it may start WebKit in a helper process
        guard !self.isPlainText else { return self }

        let encodedData = self.data(using: String.Encoding.utf8)!
        let attributedOptions: [NSAttributedString.DocumentReadingOptionKey: Any] =
            [
            .documentType: NSAttributedString.DocumentType.html,
            .characterEncoding: NSNumber(value: String.Encoding.utf8.rawValue)
        ]

        do {

            let attributedString = try NSAttributedString(data: encodedData, options: attributedOptions, documentAttributes: nil)

            return attributedString.string

        } catch _ {

            return self

        }

    }

    private static let decodedEntities = NSCache<NSString, NSString>()

    // The same as `decoded`, for a single entity that can be on a page many times
    private var cachedDecoded: String {

        if let value = String.decodedEntities.object(forKey: self as NSString) { return value as String }

        // `decoded` returns the same string if it fails, and it can work the next time
        let value = self.decoded
        if value != self { String.decodedEntities.setObject(value as NSString, forKey: self as NSString) }
        return value

    }

    // Decode the HTML entities in a URL from an attribute, like "&amp;", "&eacute;" or "&#038;".
    // `decoded` can't be used for a whole URL: it also changes text that only looks like an entity, like "&copy=2"
    var urlEntitiesDecoded: String {

        // `decoded` is slow, so don't use it for the names that are common in a URL
        let named = ["amp": "&", "quot": "\"", "apos": "'", "lt": "<", "gt": ">"]
        let ascii = CharacterSet(charactersIn: "\u{0}"..."\u{7F}")
        var result = ""
        var rest = self[...]

        while let range = rest.range(of: "&([A-Za-z][A-Za-z0-9]*|#[0-9]+|#[xX][0-9A-Fa-f]+);", options: .regularExpression) {
            let entity = String(rest[range])
            let name = String(entity.dropFirst().dropLast())
            var character: String?

            if name.hasPrefix("#") {
                let code = name.lowercased().hasPrefix("#x") ? UInt32(name.dropFirst(2), radix: 16) : UInt32(name.dropFirst())
                character = code.flatMap { Unicode.Scalar($0) }.map { String($0) }
            } else {
                // The ";" is still there if the name is unknown, or if only its start is known: "&copyright;" becomes "©right;"
                let value = named[name] ?? entity.cachedDecoded
                character = value.hasSuffix(";") && name != "semi" ? nil : value
            }

            // An absolute URL isn't encoded later, so a letter like "é" has to be encoded here
            result += rest[..<range.lowerBound] + (character?.addingPercentEncoding(withAllowedCharacters: ascii) ?? entity)
            rest = rest[range.upperBound...]
        }

        return result + rest

    }

    // Strip tags
    var tagsStripped: String {

        return self.deleteTagByPattern(Regex.rawTagPattern)

    }

    // Delete tab by pattern
    func deleteTagByPattern(_ pattern: String) -> String {

        return self.replacingOccurrences(of: pattern, with: "", options: .regularExpression, range: nil)

    }

    // Replace
    func replace(_ search: String, with: String) -> String {

        let replaced: String = self.replacingOccurrences(of: search, with: with)

        return replaced.isEmpty ? self : replaced

    }

    // Substring
    func substring(_ start: Int, end: Int) -> String {

        return self.substring(NSRange(location: start, length: end - start))

    }

    func substring(_ range: NSRange) -> String {

        var end = range.location + range.length
        end = end > self.count ? self.count - 1 : end

        return self.substring(range.location, end: end)

    }

    // Percent-encode the characters that aren't allowed in a relative URL, but keep its valid percent escapes.
    // URL(string:) can't be left to do this. Before iOS 17 it returns nil, and since then it can encode the valid
    // escapes a second time: "my%20photo[1].png" becomes "my%2520photo%5B1%5D.png"
    var invalidURLCharactersEncoded: String {

        // The fragment set has every character that is allowed in a path, query or fragment
        let allowed = CharacterSet.urlFragmentAllowed.union(CharacterSet(charactersIn: "#%"))
        let escaped = self.replacingOccurrences(of: "%(?![0-9A-Fa-f]{2})", with: "%25", options: .regularExpression)
        return escaped.addingPercentEncoding(withAllowedCharacters: allowed) ?? self

    }

    // Check if url is an image
    func isImage() -> Bool {

        let possible = ["gif", "jpg", "jpeg", "png", "bmp"]
        if let url = URL(string: self),
           possible.contains(url.pathExtension) {
            return true
        }

        return false
    }

    func isOpenGraphImage() -> Bool {
        return Regex.test(self, regex: Regex.openGraphImagePattern)
    }
     
    func isVideo() -> Bool {
        let possible = ["mp4", "mov", "mpeg", "avi", "m3u8"]
        if let url = URL(string: self),
           possible.contains(url.pathExtension) {
            return true
        }

        return false
    }

    // Split into substring of equal length
    func split(by length: Int) -> [String] {
        var startIndex = self.startIndex
        var results = [Substring]()

        while startIndex < self.endIndex {
            let endIndex = self.index(startIndex, offsetBy: length, limitedBy: self.endIndex) ?? self.endIndex
            results.append(self[startIndex..<endIndex])
            startIndex = endIndex
        }

        return results.map { String($0) }
    }

}
