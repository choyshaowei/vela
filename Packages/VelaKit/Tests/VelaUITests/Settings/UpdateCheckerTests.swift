import Foundation
import Synchronization
import Testing
@testable import VelaUI

@MainActor
struct UpdateCheckerTests {
    private static let page = "https://github.com/choyshaowei/vela/releases/tag/v2.1.0"

    @Test func doesNothingUntilAsked() {
        let checker = UpdateChecker(currentVersion: "2.0.0") { _ in
            Issue.record("An update check started on its own")
            throw URLError(.cancelled)
        }
        #expect(checker.state == .idle)
    }

    @Test(arguments: [("2.0.9", true), ("2.1.0-beta.2", true), ("2.1.0", false), ("2.2", false), ("10.0.0", false)])
    func comparesWithTheLatestRelease(current: String, isOutdated: Bool) async throws {
        let checker = checker(current: current, body: #"{"tag_name":"v2.1.0","html_url":"\#(Self.page)"}"#)
        await checker.check()
        let url = try #require(URL(string: Self.page))
        #expect(checker.state == (isOutdated ? .available(version: "2.1.0", url: url) : .upToDate))
    }

    @Test func aHiddenReleaseIsNotReportedAsUpToDate() async {
        let checker = checker(status: 404, body: #"{"message":"Not Found"}"#)
        await checker.check()
        #expect(checker.state == .noReleases)
    }

    @Test(arguments: [(403, "{}"), (500, ""), (200, "<html>"), (200, "{}"), (200, #"{"tag_name":"nightly"}"#)])
    func unusableResponsesFail(status: Int, body: String) async {
        let checker = checker(status: status, body: body)
        await checker.check()
        #expect(checker.state == .failed)
    }

    @Test func offlineFailsAndCanBeTriedAgain() async {
        let isOnline = Mutex(false)
        let checker = UpdateChecker(currentVersion: "2.0.0") { request in
            guard isOnline.withLock(\.self) else { throw URLError(.notConnectedToInternet) }
            return (Data(), try response(to: request, status: 404))
        }
        await checker.check()
        #expect(checker.state == .failed)
        isOnline.withLock { $0 = true }
        await checker.check()
        #expect(checker.state == .noReleases)
    }

    @Test func requestIsAnonymous() async throws {
        let sent = Mutex<URLRequest?>(nil)
        let checker = UpdateChecker(currentVersion: "2.0.0") { request in
            sent.withLock { $0 = request }
            return (Data(), try response(to: request, status: 404))
        }
        await checker.check()
        let last = sent.withLock(\.self)
        let request = try #require(last)
        #expect(request.url?.absoluteString == "https://api.github.com/repos/choyshaowei/vela/releases/latest")
        #expect(request.httpMethod == "GET")
        #expect(request.httpBody == nil)
        #expect(!request.httpShouldHandleCookies)
        #expect(request.allHTTPHeaderFields == [
            "Accept": "application/vnd.github+json", "Accept-Language": "en", "User-Agent": "Vela",
        ])
    }

    @Test(arguments: [
        "http://github.com/choyshaowei/vela/releases", "https://example.com/choyshaowei/vela",
        "https://github.com.example.com/choyshaowei/vela", "https://github.com@example.com/choyshaowei/vela",
        "https://user@github.com/choyshaowei/vela", "https://github.com:8443/choyshaowei/vela",
        "https://github.com/someone/vela", "https://github.com/choyshaowei/vela-tools",
        "https://github.com/choyshaowei/vela/../../someone/vela", "https://github.com/choyshaowei/vela/%2E%2E/other",
        "file:///choyshaowei/vela",
    ])
    func untrustedLinksAreReplacedByTheReleasesPage(link: String) async throws {
        let url = try #require(URL(string: link))
        #expect(!ProjectLink.isTrusted(url))
        let checker = checker(body: #"{"tag_name":"v2.1.0","html_url":"\#(link)"}"#)
        await checker.check()
        let releases = try #require(ProjectLink.releases)
        #expect(checker.state == .available(version: "2.1.0", url: releases))
    }

    private func checker(current: String = "2.0.0", status: Int = 200, body: String) -> UpdateChecker {
        UpdateChecker(currentVersion: current) { (Data(body.utf8), try response(to: $0, status: status)) }
    }
}

struct SemanticVersionTests {
    @Test func ordersReleasesAndPrereleases() throws {
        let ordered = ["1.9.9", "2.0.0-alpha", "2.0.0-alpha.1", "2.0.0-beta.2", "2.0.0-beta.11", "2.0.0", "v2.0.1", "2.10"]
        let versions = try ordered.map { try #require(SemanticVersion($0)) }
        #expect(versions.shuffled().sorted() == versions)
        #expect(SemanticVersion("2.0") == SemanticVersion("v2.0.0+build.7"))
    }

    @Test(arguments: ["", "v", "two", "2..0", "2.x", "1.2.3.4", "-1.0", "2.0.0.", "99999999999999999999.0"])
    func rejectsOtherText(text: String) {
        #expect(SemanticVersion(text) == nil)
    }
}

private func response(to request: URLRequest, status: Int) throws -> HTTPURLResponse {
    let url = try #require(request.url)
    return try #require(HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil))
}
