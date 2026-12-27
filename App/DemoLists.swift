#if DEBUG
import Foundation

/// QT_DEMO=<folder>: every list is answered with invented videos from that folder (made by Design/store/shots/demo.cjs),
/// for pictures of the real app that show nobody else's work. Only in test builds.
final class DemoLists: URLProtocol {
    nonisolated(unsafe) private static var folder = URL(fileURLWithPath: "/")
    static func start(_ path: String) {
        folder = URL(fileURLWithPath: path)
        URLProtocol.registerClass(DemoLists.self)
    }
    private static let hosts: Set = ["m.youtube.com", "demo.utube", "sponsor.ajay.app"]
    override class func canInit(with request: URLRequest) -> Bool { hosts.contains(request.url?.host() ?? "") }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url else { return }
        let name = url.host() == "demo.utube" ? url.lastPathComponent : url.host() == "m.youtube.com" ? list(url.lastPathComponent) + ".json" : ""
        let data = (try? Data(contentsOf: Self.folder.appending(path: name))) ?? Data("{}".utf8)
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
    /// "home", "search", "next", or the id of a channel.
    private func list(_ what: String) -> String {
        var data = request.httpBody ?? Data()
        if let stream = request.httpBodyStream {
            stream.open()
            var part = [UInt8](repeating: 0, count: 4096)
            while case let count = stream.read(&part, maxLength: part.count), count > 0 { data.append(contentsOf: part[..<count]) }
        }
        let place = (try? JSON(data: data))?["browseId"].string ?? ""
        return what == "browse" ? (place.hasPrefix("UC") ? place : "home") : what
    }
}
#endif
