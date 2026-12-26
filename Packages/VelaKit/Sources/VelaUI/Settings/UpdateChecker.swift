import Foundation
import Observation

/// Looks for a newer release on GitHub, only when the user asks. Vela makes no other request to the internet.
@MainActor
@Observable
public final class UpdateChecker {
    public enum State: Equatable, Sendable {
        case idle, checking, upToDate
        case available(version: String, url: URL)
        /// GitHub shows no release to the public, so nothing is known about newer versions.
        case noReleases
        case failed
    }

    public typealias Fetch = @Sendable (URLRequest) async throws -> (Data, URLResponse)

    public private(set) var state = State.idle
    public let currentVersion: String

    @ObservationIgnored private let fetch: Fetch

    public init(currentVersion: String = UpdateChecker.bundleVersion, fetch: @escaping Fetch = UpdateChecker.download) {
        self.currentVersion = currentVersion
        self.fetch = fetch
    }

    public func check() async {
        guard state != .checking else { return }
        state = .checking
        state = await latestState()
    }

    private func latestState() async -> State {
        guard let request = Self.request, let (data, response) = try? await fetch(request) else { return .failed }
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200: return state(for: data)
        case 404: return .noReleases
        default: return .failed
        }
    }

    private func state(for data: Data) -> State {
        guard let release = try? JSONDecoder().decode(Release.self, from: data),
              let latest = SemanticVersion(release.tag), let current = SemanticVersion(currentVersion)
        else { return .failed }
        guard latest > current else { return .upToDate }
        guard let url = [release.page, ProjectLink.releases].compactMap(\.self).first(where: ProjectLink.isTrusted)
        else { return .failed }
        return .available(version: latest.description, url: url)
    }

    /// Replaces the headers that URLSession would fill with the macOS version and the user's languages.
    private static var request: URLRequest? {
        guard let url = URL(string: "https://api.github.com/repos/choyshaowei/vela/releases/latest") else { return nil }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("en", forHTTPHeaderField: "Accept-Language")
        request.setValue("Vela", forHTTPHeaderField: "User-Agent")
        request.httpShouldHandleCookies = false
        return request
    }

    public nonisolated static var bundleVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    /// Uses a private session, so no cookies, cache or saved logins are involved.
    public nonisolated static let download: Fetch = { request in
        try await session.data(for: request)
    }

    private nonisolated static let session = URLSession(configuration: .ephemeral)
}

private struct Release: Decodable {
    var tag: String
    var page: URL?

    enum CodingKeys: String, CodingKey {
        case tag = "tag_name", page = "html_url"
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        tag = try container.decode(String.self, forKey: .tag)
        page = try? container.decode(URL.self, forKey: .page)
    }
}

/// The web pages that Vela links to.
enum ProjectLink {
    static let source = URL(string: "https://github.com/choyshaowei/vela")
    static let releases = URL(string: "https://github.com/choyshaowei/vela/releases/latest")
    static let issues = URL(string: "https://github.com/choyshaowei/vela/issues/new/choose")
    static let license = URL(string: "https://github.com/choyshaowei/vela/blob/main/LICENSE")
    static let notices = URL(string: "https://github.com/choyshaowei/vela/blob/main/THIRD_PARTY_NOTICES.md")

    /// Update links come from the network, so only HTTPS pages of the Vela repository are allowed.
    static func isTrusted(_ url: URL) -> Bool {
        let path = url.pathComponents.map { $0.lowercased() }
        return url.scheme?.lowercased() == "https" && url.host()?.lowercased() == "github.com"
            && url.port == nil && url.user() == nil
            && path.starts(with: ["/", "choyshaowei", "vela"]) && !path.contains("..")
    }
}
