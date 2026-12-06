import Foundation

public enum GameResources {
    /// Resolves bundled resources first. Source-tree lookup is available only to
    /// debug builds; installed release binaries never depend on a checkout.
    public static func directory() throws -> URL {
        if let override = ProcessInfo.processInfo.environment["MARIO_COMBAT_RESOURCES"],
           !override.isEmpty {
            guard ProcessInfo.processInfo.environment["MARIO_COMBAT_DIAGNOSTIC"] == "1" else {
                throw GameCatalogError.invalidResourceRoot(
                    "MARIO_COMBAT_RESOURCES is accepted only with MARIO_COMBAT_DIAGNOSTIC=1."
                )
            }
            let url = URL(fileURLWithPath: override, isDirectory: true).standardizedFileURL
            guard FileManager.default.fileExists(atPath: url.appendingPathComponent("catalog.json").path) else {
                throw GameCatalogError.invalidResourceRoot("No catalog.json at \(url.path)")
            }
            return url
        }

        let bundle = Bundle.main
        if let resourceURL = bundle.resourceURL {
            let candidate = resourceURL.appendingPathComponent("OriginalPlayer", isDirectory: true)
            if hasCatalog(candidate) { return candidate }
            if hasCatalog(resourceURL) { return resourceURL }
        }

        let executable = (bundle.executableURL
            ?? URL(fileURLWithPath: CommandLine.arguments.first ?? "", isDirectory: false))
            .standardizedFileURL.resolvingSymlinksInPath()
        let executableDirectory = executable.deletingLastPathComponent()
        let installedCandidate = executableDirectory
            .appendingPathComponent("../Resources/OriginalPlayer", isDirectory: true)
            .standardizedFileURL
        if hasCatalog(installedCandidate) { return installedCandidate }

        #if DEBUG
        let current = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
        for candidate in ancestors(of: current) {
            let resources = candidate.appendingPathComponent("OriginalPlayer", isDirectory: true)
            if hasCatalog(resources) { return resources }
        }
        for candidate in ancestors(of: executableDirectory) {
            let resources = candidate.appendingPathComponent("OriginalPlayer", isDirectory: true)
            if hasCatalog(resources) { return resources }
        }
        #endif

        throw GameCatalogError.resourcesNotFound(
            "Bundled OriginalPlayer resources were not found. Reinstall Mario Combat or use the explicit diagnostic override."
        )
    }

    private static func hasCatalog(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.appendingPathComponent("catalog.json").path)
    }

    #if DEBUG
    private static func ancestors(of url: URL) -> [URL] {
        var result: [URL] = []
        var current = url.standardizedFileURL
        while true {
            result.append(current)
            let parent = current.deletingLastPathComponent()
            if parent.path == current.path { break }
            current = parent
        }
        return result
    }
    #endif
}
