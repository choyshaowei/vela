import AppKit

/// Finds and caches process icons, because looking one up on every update is slow.
@MainActor
enum ProcessIcon {
    private static let cache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 64
        return cache
    }()

    /// Returns nil for background processes, whose system icon is a black box that says nothing.
    static func image(for path: String?) -> NSImage? {
        guard let path, let bundlePath = applicationPath(containing: path) else { return nil }
        if let icon = cache.object(forKey: bundlePath as NSString) { return icon }
        let icon = NSWorkspace.shared.icon(forFile: bundlePath)
        cache.setObject(icon, forKey: bundlePath as NSString)
        return icon
    }

    /// Uses the outermost app, so helper processes show the icon of the app they belong to.
    static func applicationPath(containing path: String) -> String? {
        let components = (path as NSString).pathComponents
        guard let index = components.firstIndex(where: { $0.hasSuffix(".app") }) else { return nil }
        return NSString.path(withComponents: Array(components[...index]))
    }
}
