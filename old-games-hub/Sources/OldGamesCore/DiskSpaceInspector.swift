import Foundation

public struct HubDiskOverview: Codable, Sendable, Equatable {
    public var volumeTotalBytes: Int64
    public var volumeAvailableBytes: Int64
    public var installedGamesTotalBytes: Int64
    public var hubAppSizeBytes: Int64?
    public var measuredAt: Date

    public init(
        volumeTotalBytes: Int64 = 0,
        volumeAvailableBytes: Int64 = 0,
        installedGamesTotalBytes: Int64 = 0,
        hubAppSizeBytes: Int64? = nil,
        measuredAt: Date = Date()
    ) {
        self.volumeTotalBytes = max(0, volumeTotalBytes)
        self.volumeAvailableBytes = max(0, volumeAvailableBytes)
        self.installedGamesTotalBytes = max(0, installedGamesTotalBytes)
        self.hubAppSizeBytes = hubAppSizeBytes
        self.measuredAt = measuredAt
    }

    public var formattedAvailableSpace: String {
        guard volumeAvailableBytes > 0 else { return "—" }
        return DiskSpaceInspector.formatByteCount(volumeAvailableBytes)
    }

    public var formattedTotalVolumeSpace: String {
        guard volumeTotalBytes > 0 else { return "—" }
        return DiskSpaceInspector.formatByteCount(volumeTotalBytes)
    }

    public var formattedInstalledGamesTotal: String {
        DiskSpaceInspector.formatByteCount(installedGamesTotalBytes)
    }

    public var formattedHubAppSize: String {
        guard let hubAppSizeBytes, hubAppSizeBytes > 0 else { return "未安装" }
        return DiskSpaceInspector.formatByteCount(hubAppSizeBytes)
    }

    public var usedFraction: Double {
        guard volumeTotalBytes > 0 else { return 0 }
        let used = max(0, volumeTotalBytes - volumeAvailableBytes)
        return min(1.0, max(0.0, Double(used) / Double(volumeTotalBytes)))
    }
}

public enum DiskSpaceInspector {

    private final class DirectorySizeCache: @unchecked Sendable {
        private struct Entry {
            let modTime: TimeInterval
            let bytes: Int64
        }
        private let lock = NSLock()
        private var entries: [String: Entry] = [:]

        func lookup(path: String, modTime: TimeInterval) -> Int64? {
            lock.lock()
            defer { lock.unlock() }
            guard let hit = entries[path], abs(hit.modTime - modTime) < 0.001 else {
                return nil
            }
            return hit.bytes
        }

        func store(path: String, modTime: TimeInterval, bytes: Int64) {
            lock.lock()
            entries[path] = Entry(modTime: modTime, bytes: bytes)
            lock.unlock()
        }

        func clear() {
            lock.lock()
            entries.removeAll()
            lock.unlock()
        }
    }

    private static let cache = DirectorySizeCache()

    public static func invalidateCache() {
        cache.clear()
    }

    /// Computes actual APFS allocated bytes (with logical file-size fallback) for a `.app` bundle or directory,
    /// skipping symbolic links and transient `.build` / `.git` folders when `skipBuildAndVCS` is enabled.
    public static func directorySizeBytes(
        at path: String,
        useCache: Bool = true,
        skipBuildAndVCS: Bool = false
    ) -> Int64? {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let fm = FileManager.default
        let rootURL = URL(fileURLWithPath: trimmed).standardizedFileURL

        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: rootURL.path, isDirectory: &isDir) else {
            return nil
        }

        if !isDir.boolValue {
            let vals = try? rootURL.resourceValues(forKeys: [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .fileSizeKey])
            let b = vals?.totalFileAllocatedSize ?? vals?.fileAllocatedSize ?? vals?.fileSize ?? 0
            return Int64(max(0, b))
        }

        // Composite modification stamp using bundle root + Contents/MacOS so binary updates bust cache automatically
        let rootMod = (try? fm.attributesOfItem(atPath: rootURL.path)[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
        let macOSMod = (try? fm.attributesOfItem(atPath: rootURL.appendingPathComponent("Contents/MacOS").path)[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
        let stamp = rootMod + macOSMod + (skipBuildAndVCS ? 0.5 : 0.0)

        if useCache, let cached = cache.lookup(path: rootURL.path, modTime: stamp) {
            return cached
        }

        let keys: Set<URLResourceKey> = [
            .isRegularFileKey,
            .isDirectoryKey,
            .isSymbolicLinkKey,
            .totalFileAllocatedSizeKey,
            .fileAllocatedSizeKey,
            .fileSizeKey
        ]

        guard let enumerator = fm.enumerator(
            at: rootURL,
            includingPropertiesForKeys: Array(keys),
            options: [],
            errorHandler: { _, _ in true }
        ) else {
            return nil
        }

        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            guard let values = try? fileURL.resourceValues(forKeys: keys) else { continue }
            if values.isSymbolicLink == true {
                continue
            }
            if values.isDirectory == true {
                if skipBuildAndVCS {
                    let name = fileURL.lastPathComponent.lowercased()
                    if name == ".git" || name == ".build" || name == "node_modules" || name == "dist" || name == "target" {
                        enumerator.skipDescendants()
                    }
                }
                continue
            }
            guard values.isRegularFile == true else { continue }
            let allocated = values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? values.fileSize ?? 0
            if allocated > 0 {
                total += Int64(allocated)
            }
        }

        cache.store(path: rootURL.path, modTime: stamp, bytes: total)
        return total
    }

    /// Queries macOS APFS volume total & opportunistic/available free space matching Finder & System Settings.
    public static func measureDiskOverview(
        for games: [DiscoveredGame],
        probePath: String = HubConstants.applicationsPath,
        hubAppPath: String = "/Applications/\(HubConstants.appBundleName)"
    ) -> HubDiskOverview {
        let probeURL = URL(fileURLWithPath: FileManager.default.fileExists(atPath: probePath) ? probePath : "/")
        let keys: Set<URLResourceKey> = [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ]
        let values = try? probeURL.resourceValues(forKeys: keys)
        let totalCap = Int64(values?.volumeTotalCapacity ?? 0)
        let availImportant = values?.volumeAvailableCapacityForImportantUsage ?? 0
        let availStandard = Int64(values?.volumeAvailableCapacity ?? 0)
        let resolvedAvailable = availImportant > 0 ? availImportant : availStandard

        let installedSum = games.reduce(Int64(0)) { acc, game in
            guard game.installState.isInstalled else { return acc }
            return acc + max(0, game.installedAppSizeBytes ?? 0)
        }
        let hubBytes = directorySizeBytes(at: hubAppPath, useCache: true, skipBuildAndVCS: false)

        return HubDiskOverview(
            volumeTotalBytes: totalCap,
            volumeAvailableBytes: resolvedAvailable,
            installedGamesTotalBytes: installedSum,
            hubAppSizeBytes: hubBytes,
            measuredAt: Date()
        )
    }

    public static func formatByteCount(_ bytes: Int64) -> String {
        let clamped = max(0, bytes)
        let kb = 1024.0
        let mb = kb * 1024.0
        let gb = mb * 1024.0
        let val = Double(clamped)

        if val >= gb {
            return String(format: "%.1f GB", val / gb)
        }
        if val >= mb {
            let megabytes = val / mb
            return megabytes >= 100 ? String(format: "%.0f MB", megabytes) : String(format: "%.1f MB", megabytes)
        }
        if val >= kb {
            return String(format: "%.0f KB", val / kb)
        }
        return "\(clamped) B"
    }
}
