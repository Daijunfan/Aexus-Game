import Foundation

/// Locates the original player as a unit so a launch always uses one resource tree.
public enum OriginalResources {
    public static func directory() throws -> URL {
        let bundle = Bundle.main
        let files = FileManager.default
        let installed = URL(
            fileURLWithPath: "/Applications/Hobo Brawl.app/Contents/Resources/OriginalPlayer",
            isDirectory: true
        )
        let directory: URL
        if bundle.bundleURL.pathExtension.lowercased() == "app" {
            let resources = bundle.resourceURL
                ?? bundle.bundleURL.appendingPathComponent("Contents/Resources", isDirectory: true)
            directory = resources.appendingPathComponent("OriginalPlayer", isDirectory: true)
        } else {
            // package_app.sh copies the CLI here. It must use the installed app
            // even on a machine where the checkout used to build it still exists.
            let installedCLI = files.homeDirectoryForCurrentUser
                .appendingPathComponent(".local/bin/hobo-brawl")
                .resolvingSymlinksInPath().standardizedFileURL
            let executable = bundle.executableURL?.resolvingSymlinksInPath().standardizedFileURL
            if executable?.path == installedCLI.path {
                directory = installed
            } else {
                let source = URL(fileURLWithPath: #filePath)
                let checkout = source.deletingLastPathComponent()
                    .deletingLastPathComponent().deletingLastPathComponent()
                if files.fileExists(atPath: source.path) {
                    directory = checkout.appendingPathComponent("OriginalPlayer", isDirectory: true)
                } else {
                    directory = installed
                }
            }
        }

        let required = ["index.html", "original.swf", "player/ruffle.js"]
        let missing = required.filter { name in
            let url = directory.appendingPathComponent(name)
            let properties = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            return properties?.isRegularFile != true
                || (properties?.fileSize ?? 0) == 0
                || !files.isReadableFile(atPath: url.path)
        }
        guard missing.isEmpty else {
            throw NSError(
                domain: "HoboRenderer.OriginalResources",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey:
                    "Missing, empty or unreadable original player files in \(directory.path): \(missing.joined(separator: ", "))."]
            )
        }
        return directory.standardizedFileURL
    }
}
