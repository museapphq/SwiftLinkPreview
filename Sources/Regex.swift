//
//  Regex.swift
//  SwiftLinkPreview
//
//  Created by Leonardo Cardoso on 09/06/2016.
//  Copyright © 2016 leocardz.com. All rights reserved.
//
import Foundation

// MARK: - Regular expressions
class Regex {

    static let imagePattern = "(.+?)\\.(gif|jpg|jpeg|png|bmp)$"
    static let openGraphImagePattern = "^(.+?)\\.(gif||jpg|jpeg|png|bmp)$"
    static let videoTagPattern = "<video[^>]+src=\"([^\"]+)"
    static let secondaryVideoTagPattern = "og:video\"(.+?)content=\"([^\"](.+?))\"(.+?)[/]?>"
    // The attributes and the end of any tag. This is like openingTagPattern, but allows any tag in the value of an attribute
    static let endOfTagPattern = "(?>(?:(?>[^<>=]+)|=(?>(?:\\s*(?:\"[^\"]*\"|'[^']*')(?=\\s|/?>))?)|<(?![a-z/!]))*)(?:>|(?=<))"
    // A single-quoted URL can't have a "<" in it, so that one without a closing quote doesn't run into the next tag. Its
    // closing quote can't be an apostrophe either, see metaTagContentPattern
    static let quotedImageURLPattern = "[\"']((?<=\")\\s*[^\"\\s][^\"]*(?=\")|(?<=')\\s*[^'\\s<][^'<]*(?='[^\"'>]*(?:=\\s*[\"']|>)))[\"']"
    // An image that a script loads later: a data-src, or a data- name that has "lazy" or "orig" in it and ends in "src"
    static let lazyImageSourcePattern = "(?<=[\\s\"'])data-(?:[\\w\\-]*(?:lazy|orig)[\\w\\-]*)?src="
    // After the opening quote of a source: it's blank, an inline image, or a template with "{{" or "{width}" in it.
    // Other braces can be part of a URL, like that of a formula
    static let unusableImageURLPattern = "\\s*(?:[\"']|data:)|[^\"']*\\{(?:\\{|width\\})"
    // After the opening single quote of a source: it's a placeholder, because an image to load later follows in the same tag
    static let placeholderImagePattern = "[^']*'(?:[^<>\"']|\"[^\"]*\"|'[^']*')*?" + lazyImageSourcePattern + "[\"'](?!" + unusableImageURLPattern + ")"
    // In double quotes, any name that ends in "src" is a source, as it always was. But it has to follow a space or a quote,
    // to skip a binding like :src="product.image". In single quotes, only the src and an image to load later are sources
    static let imageSourcePattern = "(?<=[\\s\"'])[\\w\\-]*src=(?=\")|(?:(?<=[\\s\"'])src=|" + lazyImageSourcePattern + ")(?='(?!" + unusableImageURLPattern + "|" + placeholderImagePattern + "))"
    // Matches any other tag as a whole, with an empty group 2, to skip an image in the value of an attribute
    static let imageTagPattern = "<img((?:[^>\"']|\"[^\"]*\"|'[^']*')+?(?:" + imageSourcePattern + "))" + quotedImageURLPattern + endOfTagPattern + "|<[a-z]" + endOfTagPattern
    // Finds the content after og:image and a quote, or anywhere in a meta tag with og:image as its property or name
    static let secondaryImageTagPattern = "(og:image[\"'][^>]+?|<meta(?=[^>]*?\\s(?:property|name)\\s*=\\s*[\"']og:image[\"'])[^>]*?\\s)content=" + quotedImageURLPattern + "(.*?)[/]?>"
    static let titlePattern = "<title(.*?)>(.*?)</title>"
    static let metaTagPattern = Regex.openingTagPattern("meta")
    static let baseTagPattern = "<base\\s(?:[^>]*?\\s)?href\\s*=\\s*[\"']?((?<=\")[^\"]*|(?<=')[^']*|[^\\s\"'>]+)"
    // A single quote is an apostrophe, and doesn't end the content, if another quote follows that doesn't start a value
    static let metaTagContentPattern = "content=([\"'])(.*?)\\1(?:(?<=\")|(?=[^\"']*(?:=\\s*[\"']|$)))"
    static let cannonicalUrlPattern = "([^\\+&#@%\\?=~_\\|!:,;]+)"
    static let rawTagPattern = "<[^>]+>"
    // The attributes and the end of a tag in text. Unlike endOfTagPattern, it needs the ">": "a<b<c" is text, not a tag
    static let endOfTextTagPattern = "(?>(?:(?>[^>=]+)|=(?>(?:\\s*(?:\"[^\"]*\"|'[^']*')(?=\\s|/?>))?))*)>"
    // Markup in text: a comment, a whole script or style, or any other tag. Another "<" is part of the text
    static let textMarkupPattern = "(?is)<!--.*?-->|<(script|style)\\b.*?</\\1\\s*>|</?[a-z]" + endOfTextTagPattern
    // The tags that separate words: a line break, or the start or end of a block in the HTML standard
    static let separatingTagPattern = "(?i)</?(?:address|article|aside|blockquote|br|caption|center|d[dlt]|details|dialog|dir|div|fieldset|figcaption|figure|footer|form|h[1-6r]|header|hgroup|legend|li|main|menu|nav|ol|p|pre|search|section|summary|table|t[dhr]|ul)\\b" + endOfTextTagPattern
    // A name needs a ";" if a "=" follows, as in "?a=1&copy=2"
    static let entityPattern = "&(?:#[0-9]+;?|#[xX][0-9A-Fa-f]+;?|[A-Za-z][A-Za-z0-9]*+(?:;|(?!=)))"
    static let inlineStylePattern = "<style(.*?)>(.*?)</style>"
    static let inlineScriptPattern = "<script(.*?)>(.*?)</script>"
    static let linkPattern = Regex.openingTagPattern("link")
    static let scriptPattern = "<script(.*?)>"
    static let commentPattern = "<!--(.*?)-->"
    // Replace the matches with "$1" to remove comments and scripts. Group 1 has a whole title or any other tag, to keep it:
    // a "<script>" in a title or in the value of an attribute is text, not the start of a script. An SVG icon can have an
    // empty "<title/>", which has no end tag
    static let commentOrScriptPattern = "(?is)<!--.*?-->|<script\\b.*?</script\\s*>|(<title(?:\\s[^>]*)?(?<!/)>.*?</title\\s*>|<[a-z]" + endOfTagPattern + ")"
    static let inactivePattern = "(?is)<!--.*?-->|<(noscript|script)\\b.*?</\\1\\s*>"
    static let refreshURLPattern = "(?:^|;)\\s*url\\s*=\\s*[\"']?((?<=\")[^\"]+|(?<=')[^']+|(?<![\"'])[^\"'\\s].*)"
    static let pricePattern = "itemprop=\"price\" content=\"([^\"]*)\""

    // Test regular expression
    static func test(_ string: String, regex: String) -> Bool {

        return Regex.pregMatchFirst(string, regex: regex) != nil

    }

    // Match first occurrency
    static func pregMatchFirst(_ string: String, regex: String, index: Int = 0) -> String? {

        do {

            let rx = try NSRegularExpression(pattern: regex, options: [.caseInsensitive])

            if let match = rx.firstMatch(in: string, options: [], range:NSRange(string.startIndex..., in: string)) {

                let result: [String] = Regex.stringMatches([match], text: string, index: index)
                return result.count == 0 ? nil : result[0]

            } else {

                return nil

            }

        } catch {

            return nil

        }

    }

    // Match all occurrencies
    static func pregMatchAll(_ string: String, regex: String, index: Int = 0) -> [String] {

        do {

            let rx = try NSRegularExpression(pattern: regex, options: [.caseInsensitive])

            var matches: [NSTextCheckingResult] = []

            let limit = 300000

            if string.count > limit {
                string.split(by: limit).first.map {
                    matches.append(contentsOf: rx.matches(in: string, options: [], range: NSRange($0.startIndex..., in: $0)))
                }
            } else {
                matches.append(contentsOf: rx.matches(in: string, options: [], range: NSRange(string.startIndex..., in: string)))
            }

            return !matches.isEmpty ? Regex.stringMatches(matches, text: string, index: index) : []

        } catch {

            return []

        }

    }

    // Extract matches from string
    static func stringMatches(_ results: [NSTextCheckingResult], text: String, index: Int = 0) -> [String] {

        // The ranges count UTF-16 code units, like NSString does
        let text = text as NSString

        return results.map {
            let range = $0.range(at: index)
            if text.length >= range.location + range.length {
                return text.substring(with: range)
            } else {
                return ""
            }
        }

    }

    // Return tag pattern
    static func tagPattern(_ tag: String) -> String {

        return "<" + tag + "([^>]*?)>([^<>]*?)</" + tag + ">"

    }

    // Return opening tag pattern. The tag can span several lines, and a quoted value in it can contain "<" or ">".
    // If a closing quote is missing, the next quote on the page can be far away, in a later tag or in text. So a value with
    // "<" or ">" in it only counts if its closing quote ends the attribute, and if it has no other tag of the page's head
    // in it. If it doesn't count, or if the tag has no ">", the tag ends at the first ">" or before the next tag.
    // Use atomic groups, "(?>[^<]*)", and not "[^<]*+", which saves a state for every character. In a large data URL the
    // regex engine runs out of memory for those, and NSRegularExpression hides that error and returns fewer matches
    static func openingTagPattern(_ tag: String) -> String {

        // Any case, because deleteTagByPattern is case-sensitive
        let headTag = "(?i:</?(?:head|body|title|base|link|meta|script|style)\\b)"
        let value = ["\"", "'"].map {
            "\($0)(?>[^\($0)<>]*)\($0)|\($0)(?![^\($0)]*\(headTag))(?>[^\($0)]*)\($0)(?=\\s|/?>)"
        }.joined(separator: "|")

        return "<\(tag)\\b((?>(?:(?>[^<>=]+)|=(?>(?:\\s*(?:\(value)))?)|<(?![a-zA-Z/!]))*))(?:>|(?=<))"

    }

    // Return attribute pattern. The value can have double quotes, single quotes or no quotes.
    // A value without its closing quote doesn't match, because it isn't known where the value ends
    static func attributePattern(_ attribute: String) -> String {

        return "\\s" + attribute + "\\s*=\\s*[\"']?((?<=\")[^\"]*(?=\")|(?<=')[^']*(?=')|(?<![\"'])[^\\s\"'>]+)"

    }

}
