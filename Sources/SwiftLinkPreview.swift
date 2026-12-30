//
//  SwiftLinkPreview.swift
//  SwiftLinkPreview
//
//  Created by Leonardo Cardoso on 09/06/2016.
//  Copyright © 2016 leocardz.com. All rights reserved.
//
import Foundation
import UniformTypeIdentifiers

public enum SwiftLinkResponseKey: String {
    case url
    case finalUrl
    case canonicalUrl
    case title
    case description
    case image
    case images
    case icon
    case video
    case price
}

open class Cancellable: NSObject {
    public private(set) var isCancelled: Bool = false

    @objc open func cancel() {
        isCancelled = true
    }
}

open class SwiftLinkPreview: NSObject {

    // MARK: - Vars
    static let titleMinimumRelevant: Int = 15
    static let decriptionMinimumRelevant: Int = 100
    static let maximumRefreshes: Int = 10

    public private(set) var session: URLSession!
    public let workQueue: DispatchQueue
    public let responseQueue: DispatchQueue
    public let cache: Cache

    public static let defaultWorkQueue = DispatchQueue.global(qos: .userInitiated)
    private static let delegateQueue = OperationQueue()

    // MARK: - Constructor

    //Swift-only init with default parameters
    @nonobjc public init(sessionConfig: URLSessionConfiguration = URLSession.shared.configuration, workQueue: DispatchQueue = SwiftLinkPreview.defaultWorkQueue, responseQueue: DispatchQueue = DispatchQueue.main, cache: Cache = DisabledCache.instance) {
        self.workQueue = workQueue
        self.responseQueue = responseQueue
        self.cache = cache
        super.init()
        self.session = URLSession(configuration: sessionConfig, delegate: self, delegateQueue: Self.delegateQueue)
    }

    //Objective-C init with default parameters
    @objc public override init() {
        let _sessionConfig = URLSession.shared.configuration
        let _workQueue: DispatchQueue = SwiftLinkPreview.defaultWorkQueue
        let _responseQueue: DispatchQueue = DispatchQueue.main
        let _cache: Cache  = DisabledCache.instance

        self.workQueue = _workQueue
        self.responseQueue = _responseQueue
        self.cache = _cache
        super.init()
        self.session = URLSession(configuration: _sessionConfig, delegate: self, delegateQueue: Self.delegateQueue)
    }

    //Objective-C init with paramaters.  nil objects will default.  Timeout values are ignored if InMemoryCache is disabled.
    @objc public init(sessionConfig: URLSessionConfiguration?, workQueue: DispatchQueue?, responseQueue: DispatchQueue?, disableInMemoryCache: Bool, cacheInvalidationTimeout: TimeInterval, cacheCleanupInterval: TimeInterval) {
        let _sessionConfig = sessionConfig ?? URLSession.shared.configuration
        let _workQueue = workQueue ?? SwiftLinkPreview.defaultWorkQueue
        let _responseQueue = responseQueue ?? DispatchQueue.main
        let _cache: Cache  = disableInMemoryCache ? DisabledCache.instance : InMemoryCache(invalidationTimeout: cacheInvalidationTimeout, cleanupInterval: cacheCleanupInterval)

        self.workQueue = _workQueue
        self.responseQueue = _responseQueue
        self.cache = _cache
        super.init()
        self.session = URLSession(configuration: _sessionConfig, delegate: self, delegateQueue: Self.delegateQueue)
    }

    // MARK: - Functions
    // Make preview
    //Swift-only preview function using Swift specific closure types
    @nonobjc @discardableResult open func preview(_ text: String, onSuccess: @escaping (Response) -> Void, onError: @escaping (PreviewError) -> Void) -> Cancellable {

        let cancellable = Cancellable()

        let successResponseQueue = { (response: Response) in
            if !cancellable.isCancelled {
                self.responseQueue.async {
                    if !cancellable.isCancelled {
                        onSuccess(response)
                    }
                }
            }
        }

        let errorResponseQueue = { (error: PreviewError) in
            if !cancellable.isCancelled {
                self.responseQueue.async {
                    if !cancellable.isCancelled {
                        onError(error)
                    }
                }
            }
        }

        if let url = self.extractURL(text: text) {
            workQueue.async {
                if cancellable.isCancelled {return}

                // If extractInfo finds a refresh, this starts again with the URL that the page refreshes to
                func previewPage(at link: URL, refreshed: Set<URL>, onError: @escaping (PreviewError) -> Void) {

                    self.unshortenURL(link, refreshed: refreshed, cancellable: cancellable, completion: { unshortened, pageURL, refreshed in
                        if var result = self.cache.slp_getCachedResponse(url: unshortened.absoluteString) {
                            result.url = url
                            self.cache.slp_setCachedResponse(url: url.absoluteString, response: result)
                            successResponseQueue(result)
                        } else {
                            
                            var result = Response()
                            result.url = url
                            result.finalUrl = self.extractInURLRedirectionIfNeeded(unshortened)
                            result.canonicalUrl = self.extractCanonicalURL(unshortened)

                            // The final URL can come from the query, and then it isn't known to be a page, unless the page has that URL
                            let isPage = pageURL != nil && [unshortened, pageURL].contains(result.finalUrl)

                            self.extractInfo(response: result, isPage: isPage, refreshed: refreshed, cancellable: cancellable, onRefresh: { redirectURL, previewWithoutRefresh in
                                previewPage(at: redirectURL, refreshed: refreshed.union([redirectURL]), onError: { _ in previewWithoutRefresh() })
                            }, completion: {
                                result.finalUrl = $0.finalUrl
                                result.canonicalUrl = $0.canonicalUrl
                                // Only the host: the links on the page are already resolved against its own base
                                result.baseURL = result.baseURL ?? (result.canonicalUrl?.starts(with: "http") == false ? "https://\(result.canonicalUrl!)" : result.canonicalUrl)
                                result.title = $0.title
                                result.description = $0.description

                                result.image = self.formatImageURL($0.image, base: $0.baseURL)
                                result.images = self.formatImageURLs($0.images, base: $0.baseURL)
                                result.icon = self.formatImageURL($0.icon, base: $0.baseURL)
                                result.video = self.formatImageURL($0.video, base: $0.baseURL)
                                result.price = $0.price

                                self.cache.slp_setCachedResponse(url: unshortened.absoluteString, response: result)
                                self.cache.slp_setCachedResponse(url: url.absoluteString, response: result)

                                successResponseQueue(result)
                            }, onError: onError)
                        }
                    }, onError: onError)
                }

                // Another URL can lead to the same page, so a cached response can have that URL
                if var result = self.cache.slp_getCachedResponse(url: url.absoluteString) {
                    result.url = url
                    successResponseQueue(result)
                } else {
                    previewPage(at: url, refreshed: [], onError: errorResponseQueue)
                }
            }
        } else {
            onError(.noURLHasBeenFound(text))
        }

        return cancellable
    }

    private func formatImageURL(_ url: String?, base: String?) -> String? {
        guard let url = url else { return nil }

        return self.resolveURL(url, base: base.flatMap { URL(string: $0) })
    }

    func formatImageURLs(_ array: [String]?, base: String?) -> [String]? {
        guard let array = array else { return nil }

        // Remove duplicates, but keep the images in page order
        var seen = Set<String>()
        return array
            .compactMap { formatImageURL($0, base: base) }
            .filter { seen.insert($0).inserted }
    }

    /*
     Extract url redirection inside the GET query.
     Like https://www.dji.com/404?url=http%3A%2F%2Fwww.dji.com%2Fmatrice600-pro%2Finfo#specs -> http://www.dji.com/matrice600-pro/info#specs
     Google (imgurl) and Bing (mediaurl) link to an image that way. Other longer names, like return_url, aren't a redirection.
     */
    private func extractInURLRedirectionIfNeeded(_ url: URL) -> URL {
        var url = url
        var absoluteString = url.absoluteString + "&id=12"

        // The first of these parameters in the query, not in the path or the fragment
        if let range = absoluteString.range(of: "^[^?#]*[?]([^&#]*&)*?(img|media)?url=", options: .regularExpression),
            let lastChar = absoluteString.last,
            let lastCharIndex = absoluteString.range(of: String(lastChar), options: .backwards, range: nil, locale: nil) {
            absoluteString = String(absoluteString[range.upperBound ..< lastCharIndex.upperBound])

            if let range = absoluteString.range(of: "&"),
                let firstChar = absoluteString.first,
                let firstCharIndex = absoluteString.firstIndex(of: firstChar) {
                absoluteString = String(absoluteString[firstCharIndex ..< absoluteString.index(before: range.upperBound)])

                if let decoded = absoluteString.removingPercentEncoding, !decoded.isEmpty, let newURL = URL(string: addHTTPSIfNeeded(decoded), relativeTo: url) {
                    // A path is usually the page to go back to after a login, so only use the path of an image
                    let isPath = decoded.hasPrefix("/") && !decoded.hasPrefix("//")
                    if !isPath || decoded.isImage() { url = newURL.absoluteURL }
                }
            }

        }

        return url
    }

    // A redirection target without a scheme gets https, like a typed link. A path, such as /page, is not changed.
    private func addHTTPSIfNeeded(_ target: String) -> String {
        if target.hasPrefix("//") { return "https:\(target)" }

        // URL.scheme can't be used here, because it takes the host in host:8080 for a scheme.
        // Up to five digits after the colon are a port. Anything else, as in mailto: or tel:, follows a scheme.
        let hasScheme = target.range(of: "^[a-z][a-z0-9+.-]*:(?![0-9]{1,5}([/?#]|$))", options: [.regularExpression, .caseInsensitive]) != nil

        return hasScheme || target.hasPrefix("/") ? target : "https://\(target)"
    }

    //Objective-C wrapper for preview method.  Core incompataility is use of Swift specific enum types in closures.
    //Returns a dictionary of rsults rather than enum for success, and an NSError object on error that encodes the local error description on error
    /*
     Keys for the dictionary are derived from the enum names above.  That enum def is canonical, below is a convenience comment
     url
     finalUrl
     canonicalUrl
     title
     description
     image
     images
     icon
     
     */
    @objc @discardableResult open func previewLink(_ text: String, onSuccess: @escaping (Dictionary<String, Any>) -> Void, onError: @escaping (NSError) -> Void) -> Cancellable {

        func success (_ result: Response) {
            onSuccess(result.dictionary)
        }

        func failure (_ theError: PreviewError) {
            var errorCode: Int
            errorCode = 1

            switch theError {
            case .noURLHasBeenFound:
                errorCode = 1
            case .invalidURL:
                errorCode = 2
//            case .cannotBeOpened:
//                errorCode = 3
            case .parseError:
                errorCode = 4
            case .failedDownload:
                errorCode = 5
            case .unsupportedContentType:
                errorCode = 6
            case .nonHttpResponse:
                errorCode = 7
            }

            onError(NSError(domain: "SwiftLinkPreviewDomain",
                            code: errorCode,
                            userInfo: [NSLocalizedDescriptionKey: theError.description]))
        }

        return self.preview(text, onSuccess: success, onError: failure)
    }
}

// Extraction functions
extension SwiftLinkPreview {

    // Extract first URL from text. A web link typed without a scheme gets https.
    open func extractURL(text: String) -> URL? {
        do {
            let detector = try NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
            let range = NSRange(location: 0, length: text.utf16.count)
            let matches = detector.matches(in: text, options: [], range: range)

            guard let match = matches.first(where: { $0.url != nil }), let url = match.url else { return nil }

            // For a web link without a scheme, NSDataDetector fills in http or https, depending on the OS version.
            // Change http to https, unless http:// was typed.
            let typedLink = (text as NSString).substring(with: match.range).lowercased()
            if url.scheme == "http", !typedLink.hasPrefix("http://") {
                var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
                components?.scheme = "https"
                return components?.url
            }

            return url
        } catch {
            return nil
        }
    }

    // The request for a page. Every GET has the same headers, because a server can send another page if they differ
    private func pageRequest(_ url: URL) -> URLRequest {
        var request = URLRequest( url: url )
        request.addValue("text/html,application/xhtml+xml,application/xml", forHTTPHeaderField: "Accept")
        request.addValue("Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/51.0.2704.103 Safari/537.36", forHTTPHeaderField: "user-Agent")
        return request
    }

    // Decode a page with the charset of its response. Without a usable one, detect the encoding of the data
    private func decodePage(_ data: Data?, response: URLResponse?) -> String? {
        guard let data = data else { return nil }

        if let charset = response?.textEncodingName,
            let source = NSString( data: data, encoding:
                CFStringConvertEncodingToNSStringEncoding( CFStringConvertIANACharSetNameToEncoding( charset as CFString ) ) ) {
            return source as String
        }

        var source: NSString? = nil
        NSString.stringEncoding(for: data, encodingOptions: nil, convertedString: &source, usedLossyConversion: nil)
        return source as String?
    }

    // The URL that a page refreshes to. A page can refresh to itself, to a page that refreshes back to it, or to a
    // new URL every time, so each of the refreshed URLs is only followed once, up to a maximum
    private func refreshURL(in source: String?, pageURL: URL, refreshed: Set<URL>) -> URL? {

        // A browser ignores a refresh in a comment or script, and in a noscript tag if it runs scripts
        guard refreshed.count < Self.maximumRefreshes, let html = source?.deleteTagByPattern( Regex.inactivePattern ) else { return nil }

        var page = Response()
        page.finalUrl = pageURL

        for meta in Regex.pregMatchAll( html, regex: Regex.metaTagPattern, index: 1 ) {
            if Regex.pregMatchFirst( meta, regex: Regex.attributePattern( "http-equiv" ), index: 1 )?.lowercased() == "refresh",
               let value = Regex.pregMatchFirst( meta, regex: Regex.attributePattern( "content" ), index: 1 )?.entitiesDecoded,
               let redirectString = Regex.pregMatchFirst( value, regex: Regex.refreshURLPattern, index: 1 ),
               // The refresh is relative to the base tag before it. A browser hasn't read a later one yet
               let start = html.range( of: meta )?.lowerBound,
               let redirectURL = URL( string: self.addImagePrefixIfNeeded( redirectString, result: self.crawlMetaBase( String( html[..<start] ), result: page ) ) ),
               // A refresh can also open an app, and then the page itself is the only one to preview
               ["http", "https"].contains( redirectURL.scheme?.lowercased() ),
               redirectURL != pageURL, !refreshed.contains( redirectURL ) {
                return redirectURL
            }
        }

        return nil
    }

    // Unshorten URL by following redirections and refreshes.
    // The completion also gets the URL of the web page that it leads to, if it is known to, and the refreshed URLs.
    // Even a link to a .jpg can lead to a page
    fileprivate func unshortenURL(_ url: URL, refreshed: Set<URL>, cancellable: Cancellable, completion: @escaping (URL, URL?, Set<URL>) -> Void, onError: @escaping (PreviewError) -> Void) {

        if cancellable.isCancelled {return}

        var strongTask: URLSessionDataTask?
        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"

        let task = session.dataTask(with: request, completionHandler: { data, response, error in
            guard !cancellable.isCancelled
            else { return }

            if let error = error {
                self.workQueue.async {
                    if !cancellable.isCancelled {
                        onError(.failedDownload(error))
                    }
                }
                strongTask = nil
            } else {
                if let finalResult = response?.url {
                    if (finalResult.absoluteString == url.absoluteString) {
                        let isImageLink = url.absoluteString.isImage()

                        // If HEAD is an error, its type says nothing about the link, which can be a large file. So don't load it twice:
                        // extractInfo loads it and looks for a refresh too, unless it is an image link or has another link in its query
                        let isErrorOfHEAD = (response as? HTTPURLResponse).map { $0.statusCode >= 400 } ?? false
                        let isLoadedLater = !isImageLink && self.extractInURLRedirectionIfNeeded( url ) == url

                        // extractInfo only loads a final URL with an image extension if this GET shows that it is a page, so XHTML
                        // needs this GET too. It loads any other final URL without it
                        let mimeType = response?.mimeType ?? ""
                        if !( isErrorOfHEAD && isLoadedLater ), mimeType.contains( "/html" ) || ( mimeType.contains( "html" ) && isImageLink ) {
                            self.session.dataTask( with: self.pageRequest( url ), completionHandler: { data, response, error in
                                guard !cancellable.isCancelled
                                else { return }

                                if let error = error {
                                    self.workQueue.async {
                                        if !cancellable.isCancelled {
                                            onError( .failedDownload(error) )
                                        }
                                    }
                                    return
                                }

                                // The GET can be redirected even if the HEAD wasn't
                                let pageURL = response?.url ?? url

                                if let redirectURL = self.refreshURL( in: self.decodePage( data, response: response ), pageURL: pageURL, refreshed: refreshed ) {
                                    self.unshortenURL( redirectURL, refreshed: refreshed.union( [redirectURL] ), cancellable: cancellable, completion: completion, onError: onError )
                                    return
                                }

                                // Not the type of the HEAD: a server that doesn't support HEAD can answer it with an error page
                                let isPage = response?.mimeType?.contains( "html" ) ?? false

                                // Not pageURL: extractInfo follows the redirect itself, and the page is cached for this URL
                                self.workQueue.async {
                                    if !cancellable.isCancelled {
                                        completion( url, isPage ? pageURL : nil, refreshed )
                                    }
                                }
                            } ).resume()
                        }
                        else {
                            self.workQueue.async {
                                if !cancellable.isCancelled {
                                    completion( url, nil, refreshed )
                                }
                            }
                            strongTask = nil
                        }
                    } else {
                        strongTask?.cancel()
                        strongTask = nil
                        self.unshortenURL(finalResult, refreshed: refreshed, cancellable: cancellable, completion: completion, onError: onError)
                    }
                } else {
                    self.workQueue.async {
                        if !cancellable.isCancelled {
                            completion(url, nil, refreshed)
                        }
                    }
                    strongTask = nil
                }
            }
        })
        strongTask = task
        task.resume()
    }

    // Extract HTML code and the information contained on it, unless the page refreshes to another one.
    // Then onRefresh gets that URL, and a closure that extracts the information anyway if the URL has no preview.
    // A URL with an image extension is an image, unless it is known to be a page
    fileprivate func extractInfo(response: Response, isPage: Bool, refreshed: Set<URL>, cancellable: Cancellable, onRefresh: @escaping (URL, @escaping () -> Void) -> Void, completion: @escaping (Response) -> Void, onError: @escaping (PreviewError) -> Void) {

        guard !cancellable.isCancelled, let url = response.finalUrl else { return }

        func requestSync(sourceUrl: URL, request: URLRequest) -> (Bool, Data?, URLResponse?) {
            let (data, urlResponse, error) = session.synchronousDataTask(with: request )
            if let error = error {
                if !cancellable.isCancelled {
                    onError( .failedDownload(error) )
                    return (false, data, urlResponse)
                }
            }
            return (true, data, urlResponse)
        }

        func completeWithImage() {
            var result = response

            result.title = ""
            result.description = ""
            result.images = [url.absoluteString]
            result.image = url.absoluteString

            completion(result)
        }

        let isImageLink = url.absoluteString.isImage()

        if isImageLink, !isPage {
            completeWithImage()
        } else {

            guard ["http", "https"].contains(url.scheme?.lowercased()) else {
                if !cancellable.isCancelled { onError(.invalidURL(url.absoluteString)) }
                return
            }
            let (data, urlResponse, error) = session.synchronousDataTask(with: self.pageRequest(url))
            if let error = error {
                if !cancellable.isCancelled {
                    onError( .failedDownload(error) )
                    return
                }
            }
            guard let httpResponse = urlResponse as? HTTPURLResponse else {
                onError(.nonHttpResponse)
                return
            }

            // Some image hosts show a page first, and the image itself to a visitor that has the cookie of that page
            if isImageLink, httpResponse.mimeType?.hasPrefix("image/") ?? false {
                completeWithImage()
                return
            }

            // The links on the page are relative to the URL it was served from, which is another one if the GET was redirected
            var response = response
            if let pageURL = httpResponse.url, pageURL != url {
                response.finalUrl = pageURL
                response.canonicalUrl = self.extractCanonicalURL(pageURL)
            }

            let contentType = httpResponse.value(forHTTPHeaderField: "content-type") ?? "text/plain"

            guard let parsedType = Regex.pregMatchFirst(contentType, regex: "([^/\\s;]*/[^/\\s;]*)") else {
                onError(.unsupportedContentType(contentType))
                return
            }

            guard let utType = UTType(mimeType: parsedType), utType.conforms(to: .text) else {
                onError(.unsupportedContentType(contentType))
                return
            }

            if !cancellable.isCancelled {
                if let source = self.decodePage(data, response: httpResponse) {
                    // unshortenURL can skip the search for a refresh, for example if HEAD isn't HTML, so look for one here too.
                    // The type can also be application/xhtml+xml
                    if httpResponse.mimeType?.contains("html") ?? false,
                        let redirectURL = self.refreshURL(in: source, pageURL: httpResponse.url ?? url, refreshed: refreshed) {
                        onRefresh(redirectURL) {
                            self.parseHtmlString(source, response: response, completion: completion)
                        }
                        return
                    }

                    self.parseHtmlString(source, response: response, completion: completion)
                } else {
                    onError(.parseError(url.absoluteString))
                }
            }

        }
    }

    private func parseHtmlString(_ htmlString: String, response: Response, completion: @escaping (Response) -> Void) {
        completion(self.performPageCrawling(htmlString, response: response))
    }

    // Removing unnecessary data from the source
    private func cleanSource(_ source: String) -> String {

        var source = source

        source = source.deleteTagByPattern(Regex.inlineStylePattern)
        source = source.deleteTagByPattern(Regex.inlineScriptPattern)
        source = source.deleteTagByPattern(Regex.scriptPattern)
        source = source.deleteTagByPattern(Regex.commentPattern)

        return source

    }

    // Perform the page crawiling
    private func performPageCrawling(_ source: String, response: Response) -> Response {
        let htmlCode = self.cleanSource(source)
        let sanitizedHtmlCode = htmlCode.deleteTagByPattern(Regex.linkPattern).extendedTrim

        // The other links on the page are relative to its base tag, so find that first.
        // cleanSource leaves comments that span several lines, so remove those too
        var result = self.crawlMetaBase(sanitizedHtmlCode.deleteTagByPattern(Regex.commentPattern), result: response)

        // cleanSource also leaves scripts that span several lines, and an icon in one isn't an icon of the page.
        // Remove those first, because cleanSource removes the opening tags that mark them
        result = self.crawIcon(self.cleanSource(source.deleteTagByPattern(Regex.inactivePattern)), result: result)

        // The same goes for meta tags and images. Keep the images in a noscript, because they are often the only
        // ones with the URL of an image that a script loads
        let activeSource = source.replacingOccurrences(of: Regex.commentOrScriptPattern, with: "$1", options: .regularExpression)
        let activeHtmlCode = self.cleanSource(activeSource).deleteTagByPattern(Regex.linkPattern).extendedTrim

        result = self.crawlMetaTags(activeHtmlCode, result: result)

        var otherResponse = self.crawlTitle(sanitizedHtmlCode, result: result)

        otherResponse = self.crawlDescription(otherResponse.htmlCode, result: otherResponse.result)
        
        otherResponse = self.crawlPrice(otherResponse.htmlCode, result: otherResponse.result)

        return self.crawlImages(activeHtmlCode, result: otherResponse.result)
    }

    // Extract canonical URL
    internal func extractCanonicalURL(_ finalUrl: URL) -> String {

        let preUrl: String = finalUrl.absoluteString
        let url = preUrl
            .replace("http://", with: "")
            .replace("https://", with: "")
            .replace("file://", with: "")
            .replace("ftp://", with: "")

        if preUrl != url {

            if let canonicalUrl = Regex.pregMatchFirst(url, regex: Regex.cannonicalUrlPattern, index: 1) {

                if !canonicalUrl.isEmpty {

                    return self.extractBaseUrl(canonicalUrl)

                } else {

                    return self.extractBaseUrl(url)

                }

            } else {

                return self.extractBaseUrl(url)

            }

        } else {

            return self.extractBaseUrl(preUrl)

        }

    }

    // Extract base URL
    fileprivate func extractBaseUrl(_ url: String) -> String {

        return String(url.split(separator: "/", maxSplits: 1, omittingEmptySubsequences: true)[0])

    }

}

// Tag functions
extension SwiftLinkPreview {

    // searc for favicn
    internal func crawIcon(_ htmlCode: String, result: Response) -> Response {
        var result = result

        let links = Regex.pregMatchAll(htmlCode, regex: Regex.linkPattern, index: 1).compactMap { link -> (rel: String, href: String)? in
            guard let rel = Regex.pregMatchFirst(link, regex: Regex.attributePattern("rel"), index: 1)?.lowercased(),
                let href = Regex.pregMatchFirst(link, regex: Regex.attributePattern("href"), index: 1)?.trim, !href.isEmpty
                else { return nil }
            return (rel, href)
        }

        for type in ["apple-touch-icon", "shortcut", "icon"] {
            if let link = links.first(where: { $0.rel.contains(type) }) {
                result.icon = self.addImagePrefixIfNeeded(link.href.entitiesDecoded, result: result)
                return result
            }
        }

        return result
    }

    // Search for meta tags
    internal func crawlMetaTags(_ htmlCode: String, result: Response) -> Response {

        var result = result

        let possibleTags: [String] = [
            Response.Key.title.rawValue,
            Response.Key.description.rawValue,
            Response.Key.image.rawValue,
            Response.Key.video.rawValue
        ]

        let metatags = Regex.pregMatchAll(htmlCode, regex: Regex.metaTagPattern, index: 1)

        for metatag in metatags {
            for tag in possibleTags {
                if (metatag.range(of: "property=\"og:\(tag)") != nil ||
                    metatag.range(of: "property='og:\(tag)") != nil ||
                    metatag.range(of: "name=\"twitter:\(tag)") != nil ||
                    metatag.range(of: "name='twitter:\(tag)") != nil ||
                    metatag.range(of: "name=\"\(tag)") != nil ||
                    metatag.range(of: "name='\(tag)") != nil ||
                    metatag.range(of: "itemprop=\"\(tag)") != nil ||
                    metatag.range(of: "itemprop='\(tag)") != nil) {

                    if let key = Response.Key(rawValue: tag),
                        result.value(for: key) == nil {
                        if let value = Regex.pregMatchFirst(metatag, regex: Regex.metaTagContentPattern, index: 2) {
                            // A URL has no tags to remove, and a no-break space in it isn't a normal space
                            let isURL = tag == "image" || tag == "video"
                            let value = isURL ? value.entitiesDecoded : value.decoded.extendedTrim
                            if tag == "image" {
                                let value = addImagePrefixIfNeeded(value, result: result)
                                if value.isOpenGraphImage(){ result.set(value, for: key) }
                            } else if tag == "video" {
                                let value = addImagePrefixIfNeeded(value, result: result)
                                if value.isVideo() { result.set(value, for: key) }
                            } else {
                                result.set(value, for: key)
                            }
                        }
                    }
                }
            }
        }

        return result
    }

    internal func crawlMetaBase(_ htmlCode: String, result: Response) -> Response {

        var result = result

        if let base = Regex.pregMatchAll(htmlCode, regex: Regex.baseTagPattern, index: 1).first {
            result.set(base.entitiesDecoded, for: .baseURL)
        }

        return result
    }

    // Crawl for title if needed
    internal func crawlTitle(_ htmlCode: String, result: Response) -> (htmlCode: String, result: Response) {
        var result = result
        let title = result.title

        if title == nil || title?.isEmpty ?? true {
            if let value = Regex.pregMatchFirst(htmlCode, regex: Regex.titlePattern, index: 2) {
                if value.isEmpty {
                    let fromBody: String = self.crawlCode(htmlCode, minimum: SwiftLinkPreview.titleMinimumRelevant)
                    if !fromBody.isEmpty {
                        result.title = fromBody.decoded.extendedTrim
                        return (htmlCode.replace(fromBody, with: ""), result)
                    }
                } else {
                    result.title = value.decoded.extendedTrim
                }
            }
        }

        return (htmlCode, result)
    }

    // Crawl for description if needed
    internal func crawlDescription(_ htmlCode: String, result: Response) -> (htmlCode: String, result: Response) {
        var result = result
        let description = result.description

        if description == nil || description?.isEmpty ?? true {
            let value: String = self.crawlCode(htmlCode, minimum: SwiftLinkPreview.decriptionMinimumRelevant)
            if !value.isEmpty {
                result.description = value.decoded.extendedTrim
            }
        }

        return (htmlCode, result)
    }

    // Crawl for images
    internal func crawlImages(_ htmlCode: String, result: Response) -> Response {

        var result = result

        let mainImage = result.image

        if mainImage == nil || mainImage?.isEmpty == true {

            let images = result.images

            if images == nil || images?.isEmpty ?? true {

                // Should look for <meta property="og:image" content=""/> first instead of <img/> tag.
                let values = Regex.pregMatchAll(htmlCode, regex: Regex.secondaryImageTagPattern, index: 2)
                if !values.isEmpty {
                    let imgs = values.map { self.addImagePrefixIfNeeded($0.entitiesDecoded, result: result) }
                    result.images = imgs
                    result.image = imgs.first
                } else {
                    // If no OpenGraph image found pick any from <img/> tag to show.
                    let values = Regex.pregMatchAll(htmlCode, regex: Regex.imageTagPattern, index: 2).filter { !$0.isEmpty }
                    if !values.isEmpty {
                        let imgs = values.map { self.addImagePrefixIfNeeded($0.entitiesDecoded, result: result) }
                        result.images = imgs
                        result.image = imgs.first
                    }
                }

            }
        } else {
                let values = Regex.pregMatchAll(htmlCode, regex: Regex.secondaryImageTagPattern, index: 2)
                if !values.isEmpty {
                    let imgs = values.map { self.addImagePrefixIfNeeded($0.entitiesDecoded, result: result) }
                    result.images = imgs
                    result.image = imgs.first
                }
                else{
                    result.images = [self.addImagePrefixIfNeeded(mainImage ?? String(), result: result)]
                }
        }
        return result
    }
    
    // Crawl for price
    internal func crawlPrice(_ htmlCode: String, result: Response) -> (htmlCode: String, result: Response) {
        var result = result
        
        let mainPrice = result.price
        
        if mainPrice == nil || mainPrice?.isEmpty ?? true {
            let values = Regex.pregMatchAll(htmlCode, regex: Regex.pricePattern, index: 1)
            if !values.isEmpty {
                result.price = values.first?.entitiesDecoded
            }
        }
        
        return (htmlCode, result)
    }

    // Resolve a link on the page against the page's base tag, or against the page itself if it has none
    fileprivate func addImagePrefixIfNeeded(_ image: String, result: Response) -> String {

        let base = result.baseURL.flatMap { URL(string: $0.trim.invalidURLCharactersEncoded, relativeTo: result.finalUrl) } ?? result.finalUrl

        return self.resolveURL(image, base: base?.absoluteURL)

    }

    // Make a relative URL absolute. An absolute URL is only trimmed, unless it has a letter like "é", which isn't
    // valid in a URL. One that can't be parsed is only trimmed too
    fileprivate func resolveURL(_ string: String, base: URL?) -> String {

        let string = string.trim
        guard let base = base else { return string }

        let encoded = string.invalidURLCharactersEncoded
        guard URL(string: encoded)?.scheme == nil else {
            // Encode every invalid character after the host, not only the letter. If one is left, URL(string:) can
            // encode the valid escapes a second time. A host isn't percent-encoded
            guard string.utf8.contains(where: { $0 > 0x7F }),
                let host = string.range(of: "^[^:/?#]+:(//[^/?#]*)?", options: .regularExpression)
                else { return string }
            return string[host] + String(string[host.upperBound...]).invalidURLCharactersEncoded
        }

        // A colon in the first part of a path, like "12:30.jpg", is only allowed after "./"
        let url = URL(string: encoded, relativeTo: base) ?? URL(string: "./" + encoded, relativeTo: base)
        return url?.absoluteString ?? string

    }

    // Crawl the entire code
    internal func crawlCode(_ content: String, minimum: Int) -> String {

        let resultFirstSearch = self.getTagContent("p", content: content, minimum: minimum)

        if !resultFirstSearch.isEmpty {

            return resultFirstSearch

        } else {

            let resultSecondSearch = self.getTagContent("div", content: content, minimum: minimum)

            if !resultSecondSearch.isEmpty {

                return resultSecondSearch

            } else {

                let resultThirdSearch = self.getTagContent("span", content: content, minimum: minimum)

                if !resultThirdSearch.isEmpty {

                    return resultThirdSearch

                } else {

                    if resultThirdSearch.count >= resultFirstSearch.count {

                        if resultThirdSearch.count >= resultThirdSearch.count {

                            return resultThirdSearch

                        } else {

                            return resultThirdSearch

                        }

                    } else {

                        return resultFirstSearch

                    }

                }

            }

        }

    }

    // Get tag content
    private func getTagContent(_ tag: String, content: String, minimum: Int) -> String {

        let pattern = Regex.tagPattern(tag)

        let index = 2
        let rawMatches = Regex.pregMatchAll(content, regex: pattern, index: index)

        let matches = rawMatches.filter({ $0.extendedTrim.tagsStripped.count >= minimum })
        var result = matches.count > 0 ? matches[0] : ""

        if result.isEmpty {

            if let match = Regex.pregMatchFirst(content, regex: pattern, index: 2) {

                result = match.extendedTrim.tagsStripped

            }

        }

        return result

    }

}

extension SwiftLinkPreview: URLSessionDataDelegate {

    public func urlSession(_ session: URLSession,
                           task: URLSessionTask,
                           willPerformHTTPRedirection response: HTTPURLResponse,
                           newRequest request: URLRequest,
                           completionHandler: @escaping (URLRequest?) -> Void) {
        var request = request
        request.httpMethod = "GET"
        completionHandler(request)
    }

}
