import Foundation

public enum CombatResources {
    public static func directory() throws -> URL {
        let fm = FileManager.default

        if let override = ProcessInfo.processInfo.environment["MARIO_COMBAT_RESOURCES"], !override.isEmpty {
            let url = URL(fileURLWithPath: override, isDirectory: true).standardizedFileURL
            if hasCatalog(url) { return url }
        }

        if let resourceURL = Bundle.main.resourceURL {
            let bundled = resourceURL.appendingPathComponent("OriginalPlayer", isDirectory: true)
            if hasCatalog(bundled) { return bundled }
            if hasCatalog(resourceURL) { return resourceURL }
        }

        let execURL = (Bundle.main.executableURL
            ?? URL(fileURLWithPath: CommandLine.arguments.first ?? "", isDirectory: false))
            .standardizedFileURL.resolvingSymlinksInPath()
        let execDir = execURL.deletingLastPathComponent()

        let relativeBundle = execDir.appendingPathComponent("../Resources/OriginalPlayer", isDirectory: true).standardizedFileURL
        if hasCatalog(relativeBundle) { return relativeBundle }

        let installedAppBundle = URL(
            fileURLWithPath: "/Applications/Super Mario Bros.app/Contents/Resources/OriginalPlayer",
            isDirectory: true
        )
        if hasCatalog(installedAppBundle) { return installedAppBundle }

        let cwd = URL(fileURLWithPath: fm.currentDirectoryPath, isDirectory: true)
        for root in ancestors(of: cwd) + ancestors(of: execDir) {
            let candidate = root.appendingPathComponent("OriginalPlayer", isDirectory: true)
            if hasCatalog(candidate) { return candidate }
        }

        let repoFallback = URL(
            fileURLWithPath: "/Users/djf/develop/CS/Aexus-Game/super-mario/OriginalPlayer",
            isDirectory: true
        )
        if hasCatalog(repoFallback) { return repoFallback }

        throw GameCatalogError.resourcesNotFound("OriginalPlayer resources directory not found.")
    }

    private static func hasCatalog(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.appendingPathComponent("catalog.json").path)
    }

    private static func ancestors(of url: URL) -> [URL] {
        var list: [URL] = []
        var cur = url.standardizedFileURL
        for _ in 0..<32 {
            list.append(cur)
            if cur.path == "/" || cur.path.isEmpty { break }
            let parent = cur.deletingLastPathComponent().standardizedFileURL
            if parent.path == cur.path { break }
            cur = parent
        }
        return list
    }
}
