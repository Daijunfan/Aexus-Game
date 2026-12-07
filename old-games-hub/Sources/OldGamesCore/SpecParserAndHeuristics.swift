import Foundation

// MARK: - Spec Validation Models (T01 Contract)

public struct SpecValidationIssue: Codable, Sendable, Equatable {
    public enum Severity: String, Codable, Sendable {
        case info
        case warning
        case error
    }

    public var severity: Severity
    public var code: String
    public var message: String

    public init(severity: Severity, code: String, message: String) {
        self.severity = severity
        self.code = code
        self.message = message
    }
}

public struct SpecValidationReport: Codable, Sendable, Equatable {
    public var gameID: String
    public var directoryPath: String
    public var tier: String // "manifest+convention" | "zero-config-convention"
    public var isValidGameDirectory: Bool
    public var issues: [SpecValidationIssue]

    public init(
        gameID: String,
        directoryPath: String,
        tier: String,
        isValidGameDirectory: Bool,
        issues: [SpecValidationIssue]
    ) {
        self.gameID = gameID
        self.directoryPath = directoryPath
        self.tier = tier
        self.isValidGameDirectory = isValidGameDirectory
        self.issues = issues
    }
}

// MARK: - Game Directory Inspector & Zero-Config Heuristics (OLD_GAMES_SPEC.md v1.0)

public enum GameDirectoryInspector {

    private static let excludedExactNames: Set<String> = [
        HubConstants.hubDirectoryName.lowercased(),
        "build",
        "dist",
        "deriveddata",
        "node_modules",
        "target",
        "tmp",
        "temp",
        "scripts",
        "assets",
        "docs"
    ]

    /// Inspects a single candidate subdirectory (e.g. `/Users/djf/develop/CS/Aexus-Game/super-mario`).
    /// Returns `nil` for non-game directories (hidden dirs, `"old-games-hub"`, `"Discussion*"`, or dirs lacking
    /// `old-game.json`, `Package.swift`, and `scripts/package_app.sh`).
    public static func inspectGameDirectory(
        at directoryURL: URL,
        applicationsDirectories: [URL] = [
            URL(fileURLWithPath: "/Applications"),
            URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Applications")
        ],
        cliBinDirectory: URL = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".local/bin")
    ) -> DiscoveredGame? {
        let stdURL = directoryURL.standardizedFileURL
        let fm = FileManager.default

        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: stdURL.path, isDirectory: &isDir), isDir.boolValue else {
            return nil
        }

        let rawFolderName = stdURL.lastPathComponent
        if isExcludedDirectoryName(rawFolderName) {
            return nil
        }

        let manifestLoad = loadManifestIfPresent(in: stdURL)
        if manifestLoad.fileExists && manifestLoad.decodeError != nil {
            // If old-game.json is explicitly present but corrupt, only proceed if conventional files exist;
            // if neither Package.swift nor scripts/package_app.sh exists, reject.
            let hasFallbackConvention = fm.fileExists(atPath: stdURL.appendingPathComponent("Package.swift").path)
                || fm.fileExists(atPath: stdURL.appendingPathComponent("scripts/package_app.sh").path)
            if !hasFallbackConvention {
                return nil
            }
        }

        let manifest = manifestLoad.manifest
        let packageSwiftURL = stdURL.appendingPathComponent("Package.swift")
        let hasPackageSwift = fm.fileExists(atPath: packageSwiftURL.path)

        let relScriptPath = nonEmpty(manifest?.packageScript) ?? "scripts/package_app.sh"
        let candidateScriptURL = resolveRelativePath(relScriptPath, base: stdURL)
        let hasPackageScript = fm.fileExists(atPath: candidateScriptURL.path)

        guard manifest != nil || hasPackageSwift || hasPackageScript else {
            return nil
        }

        let folderSlug = sanitizeGameID(rawFolderName)
        let gameID = sanitizeGameID(nonEmpty(manifest?.id) ?? folderSlug)
        let curated = curatedProfile(for: gameID, folderSlug: folderSlug)

        // Parse conventional files in read-only mode
        let scriptMetadata = hasPackageScript ? parsePackageScript(at: candidateScriptURL) : ParsedScriptMetadata()
        let swiftMetadata = hasPackageSwift ? parsePackageSwift(at: packageSwiftURL) : ParsedPackageSwiftMetadata()
        let readmeURL = findReadmeURL(in: stdURL)
        let readmeMetadata = readmeURL.map { parseReadme(at: $0) } ?? ParsedReadmeMetadata()

        // Resolve App Bundle Name
        let resolvedAppBundleName = ensureAppSuffix(
            nonEmpty(manifest?.appBundleName)
                ?? nonEmpty(scriptMetadata.appBundleName)
                ?? nonEmpty(curated?.appBundleName)
                ?? nonEmpty(swiftMetadata.inferredAppDisplayName)
                ?? "\(humanizeSlug(gameID)).app"
        )

        // Resolve Bundle Identifier (prior to checking installed Info.plist)
        let preliminaryBundleID = nonEmpty(manifest?.bundleIdentifier)
            ?? nonEmpty(scriptMetadata.bundleIdentifier)
            ?? nonEmpty(curated?.bundleIdentifier)

        // Locate installed .app in /Applications or ~/Applications
        let installedBundle = locateInstalledAppBundle(
            appBundleName: resolvedAppBundleName,
            expectedBundleID: preliminaryBundleID,
            applicationsDirectories: applicationsDirectories
        )

        let resolvedBundleID = nonEmpty(manifest?.bundleIdentifier)
            ?? nonEmpty(installedBundle?.bundleIdentifier)
            ?? nonEmpty(scriptMetadata.bundleIdentifier)
            ?? nonEmpty(curated?.bundleIdentifier)
            ?? "com.oldgames.\(gameID.replacingOccurrences(of: "-", with: ""))"

        let resolvedVersion = nonEmpty(manifest?.version)
            ?? nonEmpty(installedBundle?.shortVersion)
            ?? nonEmpty(scriptMetadata.shortVersion)
            ?? nonEmpty(curated?.version)
            ?? "1.0.0"

        let resolvedReleaseYear = manifest?.releaseYear
            ?? curated?.releaseYear
            ?? scriptMetadata.inferredReleaseYear
            ?? readmeMetadata.inferredReleaseYear
            ?? 1985

        // Resolve CLI executable name & installed binary path
        let resolvedCLIName = nonEmpty(manifest?.cliExecutableName)
            ?? nonEmpty(scriptMetadata.cliExecutableName)
            ?? nonEmpty(swiftMetadata.cliExecutableName)
            ?? nonEmpty(curated?.cliExecutableName)

        let installedCLIPath: String? = {
            guard let cliName = resolvedCLIName else { return nil }
            let candidate = cliBinDirectory.appendingPathComponent(cliName).standardizedFileURL.path
            return fm.isExecutableFile(atPath: candidate) ? candidate : nil
        }()

        // Install State
        let resolvedScriptPath: String? = hasPackageScript ? candidateScriptURL.path : nil
        let installState: GameInstallState
        if let installedBundle {
            installState = .installed(
                appPath: installedBundle.appPath,
                bundleID: resolvedBundleID,
                version: resolvedVersion
            )
        } else {
            installState = .sourceOnly(scriptPath: resolvedScriptPath)
        }

        // Resolve Editorial & Presentation Metadata
        let resolvedTitle = nonEmpty(manifest?.title)
            ?? nonEmpty(curated?.title)
            ?? nonEmpty(installedBundle?.displayName)
            ?? nonEmpty(scriptMetadata.displayName)
            ?? nonEmpty(readmeMetadata.title)
            ?? nonEmpty(swiftMetadata.packageTitle)
            ?? humanizeSlug(gameID)

        let seriesCategoryFallback: GameCategory? = {
            guard let explicitSeries = manifest?.series else { return nil }
            switch explicitSeries {
            case .tankAndStrategy, .pvzSeries:
                return .strategy
            case .classicBrawlers:
                return .fighting
            case .marioSeries, .templeAndPlatformer:
                return .platformer
            case .coopClassics:
                return .cooperativePuzzle
            }
        }()

        let resolvedCategory = manifest?.category
            ?? seriesCategoryFallback
            ?? curated?.category
            ?? scriptMetadata.inferredCategory
            ?? readmeMetadata.inferredCategory
            ?? swiftMetadata.inferredCategory
            ?? .retroClassics

        let resolvedSubtitle = nonEmpty(manifest?.subtitle)
            ?? nonEmpty(curated?.subtitle)
            ?? nonEmpty(readmeMetadata.subtitle)
            ?? "\(resolvedReleaseYear) Native macOS \(resolvedCategory.displayTitle)"

        let resolvedEditorialSummary = nonEmpty(manifest?.editorialSummary)
            ?? nonEmpty(readmeMetadata.leadSummary)
            ?? nonEmpty(curated?.editorialSummary)
            ?? "Native macOS remake discovered automatically in \(rawFolderName), ready for instant local play with zero account or cloud overhead."

        let resolvedTagline = nonEmpty(manifest?.tagline)
            ?? nonEmpty(curated?.tagline)
            ?? summarizeToTagline(resolvedEditorialSummary, fallback: "Pure native macOS \(resolvedCategory.displayTitle.lowercased()) experience.")

        let resolvedDeveloper = nonEmpty(manifest?.developer)
            ?? nonEmpty(curated?.developer)
            ?? "Old Games Studio"

        let resolvedFrameRate = nonEmpty(manifest?.frameRateBadge)
            ?? nonEmpty(curated?.frameRateBadge)
            ?? nonEmpty(readmeMetadata.frameRateBadge)
            ?? "60 Hz"

        let resolvedControllerSupport = manifest?.controllerSupport
            ?? curated?.controllerSupport
            ?? (swiftMetadata.linksGameController || readmeMetadata.mentionsController)

        let resolvedEngineBadge = nonEmpty(manifest?.engineBadge)
            ?? nonEmpty(curated?.engineBadge)
            ?? synthesizeEngineBadge(swift: swiftMetadata, readme: readmeMetadata, hasPackageSwift: hasPackageSwift)

        let resolvedPlayersBadge = nonEmpty(manifest?.playersBadge)
            ?? nonEmpty(curated?.playersBadge)
            ?? nonEmpty(readmeMetadata.playersBadge)
            ?? "1 Player"

        // Deterministic vibrant Apple Arcade palette for future unknown games
        let deterministicPalette = deterministicColorPalette(for: gameID, category: resolvedCategory)
        let resolvedAccentHex = normalizeHex(manifest?.accentHex)
            ?? curated?.accentHex
            ?? deterministicPalette.accentHex

        let resolvedSecondaryHex = normalizeHex(manifest?.secondaryAccentHex)
            ?? curated?.secondaryAccentHex
            ?? deterministicPalette.secondaryHex

        let resolvedHeroPalette: [String] = {
            if let custom = manifest?.heroPaletteHexes, !custom.isEmpty {
                let normalized = custom.compactMap { normalizeHex($0) }
                if normalized.count >= 2 { return normalized }
            }
            if let curatedPalette = curated?.heroPaletteHexes, !curatedPalette.isEmpty {
                return curatedPalette
            }
            return deterministicPalette.heroHexes
        }()

        // Architecture highlights
        let resolvedHighlights: [String] = {
            if let custom = manifest?.architectureHighlights, !custom.isEmpty {
                return custom
            }
            if !readmeMetadata.architectureHighlights.isEmpty {
                return readmeMetadata.architectureHighlights
            }
            if let curatedHighlights = curated?.architectureHighlights, !curatedHighlights.isEmpty {
                return curatedHighlights
            }
            return synthesizeDefaultHighlights(
                engineBadge: resolvedEngineBadge,
                frameRate: resolvedFrameRate,
                controllerSupport: resolvedControllerSupport,
                hasScript: hasPackageScript
            )
        }()

        // Controls
        let resolvedControls: [GameControlBinding] = {
            if let custom = manifest?.controls, !custom.isEmpty {
                return custom
            }
            if let curatedControls = curated?.controls, !curatedControls.isEmpty {
                return curatedControls
            }
            if !readmeMetadata.controls.isEmpty {
                return readmeMetadata.controls
            }
            return defaultControlBindings(controllerSupport: resolvedControllerSupport)
        }()

        // CLI Examples
        let resolvedCLIExamples: [String] = {
            if let custom = manifest?.cliExamples, !custom.isEmpty {
                return custom
            }
            if !readmeMetadata.cliExamples.isEmpty {
                return readmeMetadata.cliExamples
            }
            if let curatedCLI = curated?.cliExamples, !curatedCLI.isEmpty {
                return curatedCLI
            }
            if let cliName = resolvedCLIName {
                return [
                    "\(cliName) --help",
                    "\(cliName) render-icon --out /tmp/\(gameID)_icon.png --size 1024"
                ]
            }
            return []
        }()

        // Tags
        let resolvedTags: [String] = {
            if let customTags = manifest?.tags, !customTags.isEmpty {
                return customTags
            }
            if let curatedTags = curated?.tags, !curatedTags.isEmpty {
                return curatedTags
            }
            var built: [String] = [resolvedCategory.displayTitle, resolvedFrameRate]
            if swiftMetadata.linksMetal { built.append("Metal") }
            if resolvedControllerSupport { built.append("Gamepad") }
            if swiftMetadata.linksSQLite { built.append("SQLite WAL") }
            var seen: Set<String> = []
            return built.filter { seen.insert($0).inserted }
        }()

        let seriesInference = GameSeriesClassifier.inferSeries(
            id: gameID,
            title: resolvedTitle,
            subtitle: resolvedSubtitle,
            category: resolvedCategory,
            playersBadge: resolvedPlayersBadge,
            tags: resolvedTags,
            explicitSeries: manifest?.series ?? curated?.series
        )

        // Artwork & Icon Paths on Disk (only set if file actually exists)
        let resolvedIconPath: String? = {
            if let installedIcon = installedBundle?.iconFilePath, fm.fileExists(atPath: installedIcon) {
                return installedIcon
            }
            let iconCandidates = [
                "assets/icon.png",
                "assets/icon_1024.png",
                "assets/icon-master.png",
                "assets/AppIcon-1024.png",
                "assets/AppIcon.png",
                "assets/AppIcon.icns",
                "AppIcon.icns"
            ]
            for candidateRel in iconCandidates {
                let candidateURL = resolveRelativePath(candidateRel, base: stdURL)
                if fm.fileExists(atPath: candidateURL.path) {
                    return candidateURL.path
                }
            }
            return nil
        }()

        let resolvedCoverArtworkPath: String? = {
            if let coverRel = nonEmpty(manifest?.coverImage) {
                let url = resolveRelativePath(coverRel, base: stdURL)
                if fm.fileExists(atPath: url.path) { return url.path }
            }
            for candidateRel in ["assets/cover.png", "assets/title.png", "assets/hero.png"] {
                let url = resolveRelativePath(candidateRel, base: stdURL)
                if fm.fileExists(atPath: url.path) { return url.path }
            }
            return nil
        }()

        let resolvedHeroArtworkPath: String? = {
            if let heroRel = nonEmpty(manifest?.heroImage) {
                let url = resolveRelativePath(heroRel, base: stdURL)
                if fm.fileExists(atPath: url.path) { return url.path }
            }
            if let coverRel = nonEmpty(manifest?.coverImage) {
                let url = resolveRelativePath(coverRel, base: stdURL)
                if fm.fileExists(atPath: url.path) { return url.path }
            }
            for candidateRel in ["assets/hero.png", "assets/cover.png"] {
                let url = resolveRelativePath(candidateRel, base: stdURL)
                if fm.fileExists(atPath: url.path) { return url.path }
            }
            return nil
        }()

        let resolvedScreenshots: [String] = {
            if let shots = manifest?.screenshots, !shots.isEmpty {
                let existing = shots
                    .map { resolveRelativePath($0, base: stdURL).path }
                    .filter { fm.fileExists(atPath: $0) }
                if !existing.isEmpty { return existing }
            }
            var autoShots: [String] = []
            for idx in 1...4 {
                let candidate = stdURL.appendingPathComponent("assets/shot\(idx).png").path
                if fm.fileExists(atPath: candidate) {
                    autoShots.append(candidate)
                }
            }
            if autoShots.isEmpty {
                let subDir = stdURL.appendingPathComponent("assets/screenshots", isDirectory: true)
                if let items = try? fm.contentsOfDirectory(at: subDir, includingPropertiesForKeys: nil) {
                    let pngs = items
                        .filter { $0.pathExtension.lowercased() == "png" }
                        .sorted { $0.lastPathComponent < $1.lastPathComponent }
                        .prefix(4)
                        .map(\.path)
                    autoShots.append(contentsOf: pngs)
                }
            }
            return autoShots
        }()

        let installedAppBytes = installedBundle.flatMap {
            DiskSpaceInspector.directorySizeBytes(at: $0.appPath, useCache: true, skipBuildAndVCS: false)
        }
        let sourceDirBytes = DiskSpaceInspector.directorySizeBytes(
            at: stdURL.path,
            useCache: true,
            skipBuildAndVCS: true
        )

        let isFeatured = curated?.isFeaturedHero ?? true

        return DiscoveredGame(
            id: gameID,
            title: resolvedTitle,
            subtitle: resolvedSubtitle,
            tagline: resolvedTagline,
            editorialSummary: resolvedEditorialSummary,
            architectureHighlights: resolvedHighlights,
            releaseYear: resolvedReleaseYear,
            version: resolvedVersion,
            developer: resolvedDeveloper,
            engineBadge: resolvedEngineBadge,
            category: resolvedCategory,
            primarySeries: seriesInference.primary,
            matchedSeries: seriesInference.all,
            tags: resolvedTags,
            playersBadge: resolvedPlayersBadge,
            controllerSupport: resolvedControllerSupport,
            frameRateBadge: resolvedFrameRate,
            accentHex: resolvedAccentHex,
            secondaryAccentHex: resolvedSecondaryHex,
            heroPaletteHexes: resolvedHeroPalette,
            sourceDirectoryPath: stdURL.path,
            packageScriptPath: resolvedScriptPath,
            readmePath: readmeURL?.path,
            cliExecutableName: resolvedCLIName,
            installedCLIBinaryPath: installedCLIPath,
            appBundleName: resolvedAppBundleName,
            installedAppPath: installedBundle?.appPath,
            bundleIdentifier: resolvedBundleID,
            installState: installState,
            installedAppSizeBytes: installedAppBytes,
            sourceDirectorySizeBytes: sourceDirBytes,
            iconImagePath: resolvedIconPath,
            coverArtworkPath: resolvedCoverArtworkPath,
            heroArtworkPath: resolvedHeroArtworkPath,
            screenshotPaths: resolvedScreenshots,
            controls: resolvedControls,
            cliExamples: resolvedCLIExamples,
            isFavorite: false,
            totalPlaySeconds: 0,
            launchCount: 0,
            lastPlayedAt: nil,
            externalStats: nil,
            isFeaturedHero: isFeatured
        )
    }

    /// Validates a candidate game directory against `OLD_GAMES_SPEC.md`.
    public static func validateDirectory(at directoryURL: URL) -> SpecValidationReport {
        let stdURL = directoryURL.standardizedFileURL
        let fm = FileManager.default
        let rawName = stdURL.lastPathComponent
        let fallbackID = sanitizeGameID(rawName)

        var issues: [SpecValidationIssue] = []

        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: stdURL.path, isDirectory: &isDir), isDir.boolValue else {
            issues.append(
                SpecValidationIssue(
                    severity: .error,
                    code: "DIRECTORY_NOT_FOUND",
                    message: "Candidate path '\(stdURL.path)' does not exist or is not a directory."
                )
            )
            return SpecValidationReport(
                gameID: fallbackID,
                directoryPath: stdURL.path,
                tier: "zero-config-convention",
                isValidGameDirectory: false,
                issues: issues
            )
        }

        if isExcludedDirectoryName(rawName) {
            issues.append(
                SpecValidationIssue(
                    severity: .error,
                    code: "EXCLUDED_DIRECTORY",
                    message: "Directory '\(rawName)' is reserved or hidden and excluded from game discovery."
                )
            )
            return SpecValidationReport(
                gameID: fallbackID,
                directoryPath: stdURL.path,
                tier: "zero-config-convention",
                isValidGameDirectory: false,
                issues: issues
            )
        }

        let manifestLoad = loadManifestIfPresent(in: stdURL)
        let tier = manifestLoad.fileExists ? "manifest+convention" : "zero-config-convention"
        let hasPackageSwift = fm.fileExists(atPath: stdURL.appendingPathComponent("Package.swift").path)

        let relScript = nonEmpty(manifestLoad.manifest?.packageScript) ?? "scripts/package_app.sh"
        let scriptURL = resolveRelativePath(relScript, base: stdURL)
        let hasPackageScript = fm.fileExists(atPath: scriptURL.path)

        if let decodeErr = manifestLoad.decodeError {
            issues.append(
                SpecValidationIssue(
                    severity: .error,
                    code: "INVALID_MANIFEST_JSON",
                    message: "Failed to parse old-game.json: \(decodeErr)"
                )
            )
        }

        let resolvedID = sanitizeGameID(nonEmpty(manifestLoad.manifest?.id) ?? fallbackID)

        if manifestLoad.manifest == nil && !hasPackageSwift && !hasPackageScript {
            issues.append(
                SpecValidationIssue(
                    severity: .error,
                    code: "MISSING_GAME_SIGNATURES",
                    message: "Directory lacks old-game.json, Package.swift, and scripts/package_app.sh."
                )
            )
            return SpecValidationReport(
                gameID: resolvedID,
                directoryPath: stdURL.path,
                tier: tier,
                isValidGameDirectory: false,
                issues: issues
            )
        }

        if !hasPackageScript {
            issues.append(
                SpecValidationIssue(
                    severity: .warning,
                    code: "MISSING_PACKAGE_SCRIPT",
                    message: "No packaging script found at '\(relScript)'; one-click background build requires scripts/package_app.sh."
                )
            )
        } else if !fm.isExecutableFile(atPath: scriptURL.path) {
            issues.append(
                SpecValidationIssue(
                    severity: .info,
                    code: "SCRIPT_NOT_EXECUTABLE_BIT",
                    message: "Packaging script '\(relScript)' exists and can be invoked via /bin/zsh."
                )
            )
        }

        if findReadmeURL(in: stdURL) == nil && manifestLoad.manifest == nil {
            issues.append(
                SpecValidationIssue(
                    severity: .warning,
                    code: "MISSING_README",
                    message: "README.md not found; using zero-config fallback summary and controls."
                )
            )
        }

        if let manifest = manifestLoad.manifest {
            if let cover = nonEmpty(manifest.coverImage),
               !fm.fileExists(atPath: resolveRelativePath(cover, base: stdURL).path) {
                issues.append(
                    SpecValidationIssue(
                        severity: .warning,
                        code: "MISSING_COVER_ASSET",
                        message: "Manifest coverImage '\(cover)' does not exist on disk; procedural cover will be rendered."
                    )
                )
            }
            if let hero = nonEmpty(manifest.heroImage),
               !fm.fileExists(atPath: resolveRelativePath(hero, base: stdURL).path) {
                issues.append(
                    SpecValidationIssue(
                        severity: .warning,
                        code: "MISSING_HERO_ASSET",
                        message: "Manifest heroImage '\(hero)' does not exist on disk; procedural hero banner will be rendered."
                    )
                )
            }
            issues.append(
                SpecValidationIssue(
                    severity: .info,
                    code: "MANIFEST_LOADED",
                    message: "Loaded explicit old-game.json manifest for '\(resolvedID)'."
                )
            )
        } else {
            issues.append(
                SpecValidationIssue(
                    severity: .info,
                    code: "ZERO_CONFIG_DISCOVERED",
                    message: "Recognized '\(resolvedID)' via Tier A zero-configuration conventions."
                )
            )
        }

        let hasBlockingError = issues.contains { $0.severity == .error }
        return SpecValidationReport(
            gameID: resolvedID,
            directoryPath: stdURL.path,
            tier: tier,
            isValidGameDirectory: !hasBlockingError,
            issues: issues
        )
    }

    // MARK: - Directory Exclusion & String Normalization Helpers

    private static func isExcludedDirectoryName(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return true }
        if trimmed.hasPrefix(".") { return true }
        let lower = trimmed.lowercased()
        if excludedExactNames.contains(lower) { return true }
        if lower.hasPrefix("discussion") { return true }
        return false
    }

    private static func sanitizeGameID(_ raw: String) -> String {
        let lower = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var scalars: [Character] = []
        var lastWasDash = false
        for ch in lower {
            if ch.isLetter || ch.isNumber {
                scalars.append(ch)
                lastWasDash = false
            } else if !lastWasDash && !scalars.isEmpty {
                scalars.append("-")
                lastWasDash = true
            }
        }
        while scalars.last == "-" {
            scalars.removeLast()
        }
        return scalars.isEmpty ? "unknown-game" : String(scalars)
    }

    private static func humanizeSlug(_ slug: String) -> String {
        let minorWords: Set<String> = ["and", "of", "the", "in", "to", "for"]
        let parts = slug
            .replacingOccurrences(of: "_", with: "-")
            .split(separator: "-")
            .map(String.init)
        guard !parts.isEmpty else { return "Retro Classic" }
        return parts.enumerated().map { idx, word in
            if idx > 0 && minorWords.contains(word.lowercased()) {
                return word.lowercased()
            }
            return word.prefix(1).uppercased() + word.dropFirst()
        }.joined(separator: " ")
    }

    private static func ensureAppSuffix(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.lowercased().hasSuffix(".app") {
            return trimmed
        }
        return "\(trimmed).app"
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }

    private static func normalizeHex(_ raw: String?) -> String? {
        guard var trimmed = nonEmpty(raw) else { return nil }
        if trimmed.hasPrefix("#") {
            trimmed.removeFirst()
        }
        let valid = trimmed.allSatisfy { $0.isHexDigit }
        guard valid && (trimmed.count == 6 || trimmed.count == 8) else { return nil }
        return "#" + trimmed.prefix(6).uppercased()
    }

    private static func resolveRelativePath(_ relativeOrAbsolute: String, base: URL) -> URL {
        let expanded = (relativeOrAbsolute as NSString).expandingTildeInPath
        if expanded.hasPrefix("/") {
            return URL(fileURLWithPath: expanded).standardizedFileURL
        }
        return base.appendingPathComponent(expanded).standardizedFileURL
    }

    private static func summarizeToTagline(_ summary: String, fallback: String) -> String {
        let cleaned = summary
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return fallback }
        if cleaned.count <= 130 {
            return cleaned
        }
        if let dotIdx = cleaned.firstIndex(of: "."),
           cleaned.distance(from: cleaned.startIndex, to: dotIdx) <= 140 {
            return String(cleaned[...dotIdx])
        }
        let prefix = cleaned.prefix(126)
        if let lastSpace = prefix.lastIndex(of: " ") {
            return String(prefix[..<lastSpace]) + "…"
        }
        return String(prefix) + "…"
    }

    // MARK: - Manifest Loading (`old-game.json` + `game.json` fallback)

    private struct ManifestLoadResult {
        var fileExists: Bool
        var manifest: GameManifest?
        var decodeError: String?
    }

    private static func loadManifestIfPresent(in directoryURL: URL) -> ManifestLoadResult {
        let fm = FileManager.default
        let primaryURL = directoryURL.appendingPathComponent("old-game.json")
        let fallbackURL = directoryURL.appendingPathComponent("game.json")

        let targetURL: URL
        if fm.fileExists(atPath: primaryURL.path) {
            targetURL = primaryURL
        } else if fm.fileExists(atPath: fallbackURL.path) {
            targetURL = fallbackURL
        } else {
            return ManifestLoadResult(fileExists: false, manifest: nil, decodeError: nil)
        }

        do {
            let data = try Data(contentsOf: targetURL)
            let decoder = JSONDecoder()
            let decoded = try decoder.decode(GameManifest.self, from: data)
            return ManifestLoadResult(fileExists: true, manifest: decoded, decodeError: nil)
        } catch {
            return ManifestLoadResult(
                fileExists: true,
                manifest: nil,
                decodeError: error.localizedDescription
            )
        }
    }

    // MARK: - `scripts/package_app.sh` Parser

    private struct ParsedScriptMetadata {
        var appBundleName: String?
        var displayName: String?
        var executableName: String?
        var bundleIdentifier: String?
        var shortVersion: String?
        var buildVersion: String?
        var cliExecutableName: String?
        var inferredReleaseYear: Int?
        var inferredCategory: GameCategory?
    }

    private static func parsePackageScript(at scriptURL: URL) -> ParsedScriptMetadata {
        guard let text = try? String(contentsOf: scriptURL, encoding: .utf8) else {
            return ParsedScriptMetadata()
        }

        var meta = ParsedScriptMetadata()
        var shellVars: [String: String] = [:]

        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("#") else { continue }
            if let eqIndex = line.firstIndex(of: "=") {
                let lhs = String(line[..<eqIndex]).trimmingCharacters(in: .whitespaces)
                guard !lhs.isEmpty, lhs.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" }) else {
                    continue
                }
                var rhs = String(line[line.index(after: eqIndex)...]).trimmingCharacters(in: .whitespaces)
                if (rhs.hasPrefix("\"") && rhs.hasSuffix("\"") && rhs.count >= 2)
                    || (rhs.hasPrefix("'") && rhs.hasSuffix("'") && rhs.count >= 2) {
                    rhs = String(rhs.dropFirst().dropLast())
                }
                // Expand previously seen shell variables (longest key first to prevent prefix collisions)
                for k in shellVars.keys.sorted(by: { $0.count > $1.count }) {
                    if let v = shellVars[k] {
                        rhs = rhs.replacingOccurrences(of: "${\(k)}", with: v)
                        rhs = rhs.replacingOccurrences(of: "$\(k)", with: v)
                    }
                }
                shellVars[lhs] = rhs
            }
        }

        if let name = shellVars["APP_BUNDLE_NAME"] ?? shellVars["APP_NAME"], !name.contains("$") {
            meta.appBundleName = ensureAppSuffix(name)
        } else if let destApp = shellVars["DEST_APP"], !destApp.contains("$") {
            let last = URL(fileURLWithPath: destApp).lastPathComponent
            if !last.isEmpty {
                meta.appBundleName = ensureAppSuffix(last)
            }
        }

        if let cliDest = shellVars["CLI_DEST"] ?? shellVars["REL_CLI_BIN"] {
            let last = URL(fileURLWithPath: cliDest).lastPathComponent
            if !last.isEmpty && !last.contains("$") {
                meta.cliExecutableName = last
            }
        }

        // Parse embedded Info.plist heredoc if present
        if let plistStart = text.range(of: "<?xml") ?? text.range(of: "<plist"),
           let plistEnd = text.range(of: "</plist>", range: plistStart.lowerBound..<text.endIndex) {
            let xmlSlice = String(text[plistStart.lowerBound..<plistEnd.upperBound])
            if let xmlData = xmlSlice.data(using: .utf8),
               let plistObj = try? PropertyListSerialization.propertyList(from: xmlData, options: [], format: nil),
               let dict = plistObj as? [String: Any] {
                applyPlistDictionary(dict, into: &meta)
            }
        }

        return meta
    }

    private static func applyPlistDictionary(_ dict: [String: Any], into meta: inout ParsedScriptMetadata) {
        if let display = dict["CFBundleDisplayName"] as? String ?? dict["CFBundleName"] as? String,
           !display.contains("$") {
            meta.displayName = display
        }
        if let exec = dict["CFBundleExecutable"] as? String, !exec.contains("$") {
            meta.executableName = exec
        }
        if let bundleID = dict["CFBundleIdentifier"] as? String, !bundleID.contains("$") {
            meta.bundleIdentifier = bundleID
        }
        if let shortVer = dict["CFBundleShortVersionString"] as? String, !shortVer.contains("$") {
            meta.shortVersion = shortVer
        }
        if let buildVer = dict["CFBundleVersion"] as? String, !buildVer.contains("$") {
            meta.buildVersion = buildVer
            let prefixYear = String(buildVer.prefix(4))
            if let year = Int(prefixYear), (1970...2035).contains(year) {
                meta.inferredReleaseYear = year
            }
        }
        if let lsCat = (dict["LSApplicationCategoryType"] as? String)?.lowercased() {
            if lsCat.contains("puzzle") {
                meta.inferredCategory = .cooperativePuzzle
            } else if lsCat.contains("action") {
                meta.inferredCategory = .arcadeAction
            } else if lsCat.contains("arcade") {
                meta.inferredCategory = .retroClassics
            }
        }
    }

    // MARK: - Installed `.app` Bundle Inspector

    private struct InstalledAppInfo {
        var appPath: String
        var displayName: String?
        var executablePath: String
        var bundleIdentifier: String?
        var shortVersion: String?
        var iconFilePath: String?
    }

    private static func locateInstalledAppBundle(
        appBundleName: String,
        expectedBundleID: String?,
        applicationsDirectories: [URL]
    ) -> InstalledAppInfo? {
        let fm = FileManager.default
        let normalizedBundleName = ensureAppSuffix(appBundleName)

        // 1. Direct exact bundle filename match in applicationsDirectories
        for dirURL in applicationsDirectories {
            let candidateURL = dirURL.appendingPathComponent(normalizedBundleName).standardizedFileURL
            if let info = inspectAppBundle(at: candidateURL) {
                return info
            }
        }

        // 2. Fallback scan by CFBundleIdentifier if app was renamed in /Applications
        if let expectedID = nonEmpty(expectedBundleID)?.lowercased() {
            for dirURL in applicationsDirectories {
                guard let items = try? fm.contentsOfDirectory(
                    at: dirURL,
                    includingPropertiesForKeys: nil,
                    options: [.skipsHiddenFiles]
                ) else {
                    continue
                }
                for item in items where item.pathExtension.lowercased() == "app" {
                    if let info = inspectAppBundle(at: item),
                       info.bundleIdentifier?.lowercased() == expectedID {
                        return info
                    }
                }
            }
        }

        return nil
    }

    private static func inspectAppBundle(at appURL: URL) -> InstalledAppInfo? {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: appURL.path, isDirectory: &isDir), isDir.boolValue else {
            return nil
        }

        let plistURL = appURL.appendingPathComponent("Contents/Info.plist")
        var plistDict: [String: Any] = [:]
        if let data = try? Data(contentsOf: plistURL),
           let obj = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
           let dict = obj as? [String: Any] {
            plistDict = dict
        }

        let macOSDir = appURL.appendingPathComponent("Contents/MacOS")
        let execName: String? = {
            if let explicit = nonEmpty(plistDict["CFBundleExecutable"] as? String) {
                return explicit
            }
            let stem = appURL.deletingPathExtension().lastPathComponent
            if fm.isExecutableFile(atPath: macOSDir.appendingPathComponent(stem).path) {
                return stem
            }
            if let files = try? fm.contentsOfDirectory(atPath: macOSDir.path) {
                return files.first { fm.isExecutableFile(atPath: macOSDir.appendingPathComponent($0).path) }
            }
            return nil
        }()

        guard let validExecName = execName else { return nil }
        let execPath = macOSDir.appendingPathComponent(validExecName).path
        guard fm.isExecutableFile(atPath: execPath) else { return nil }

        let resourcesDir = appURL.appendingPathComponent("Contents/Resources")
        let iconNameRaw = nonEmpty(plistDict["CFBundleIconFile"] as? String) ?? "AppIcon"
        let iconFileName = iconNameRaw.lowercased().hasSuffix(".icns") ? iconNameRaw : "\(iconNameRaw).icns"
        let candidateIconPath = resourcesDir.appendingPathComponent(iconFileName).path
        let resolvedIconPath = fm.fileExists(atPath: candidateIconPath) ? candidateIconPath : nil

        return InstalledAppInfo(
            appPath: appURL.path,
            displayName: nonEmpty(plistDict["CFBundleDisplayName"] as? String)
                ?? nonEmpty(plistDict["CFBundleName"] as? String),
            executablePath: execPath,
            bundleIdentifier: nonEmpty(plistDict["CFBundleIdentifier"] as? String),
            shortVersion: nonEmpty(plistDict["CFBundleShortVersionString"] as? String),
            iconFilePath: resolvedIconPath
        )
    }

    // MARK: - `Package.swift` Parser

    private struct ParsedPackageSwiftMetadata {
        var packageName: String?
        var packageTitle: String?
        var appExecutableName: String?
        var inferredAppDisplayName: String?
        var cliExecutableName: String?
        var linksMetal: Bool = false
        var linksGameController: Bool = false
        var linksAVFoundation: Bool = false
        var linksSQLite: Bool = false
        var inferredCategory: GameCategory?
    }

    private static func parsePackageSwift(at url: URL) -> ParsedPackageSwiftMetadata {
        guard let content = try? String(contentsOf: url, encoding: .utf8) else {
            return ParsedPackageSwiftMetadata()
        }

        var meta = ParsedPackageSwiftMetadata()
        meta.linksMetal = content.contains("\"Metal\"")
        meta.linksGameController = content.contains("\"GameController\"")
        meta.linksAVFoundation = content.contains("\"AVFoundation\"") || content.contains("\"AudioToolbox\"")
        meta.linksSQLite = content.contains("\"sqlite3\"")

        if let pkgName = firstRegexCapture(pattern: #"Package\s*\(\s*name:\s*"([^"]+)""#, in: content) {
            meta.packageName = pkgName
            meta.packageTitle = splitCamelCase(pkgName)
        }

        let execNames = allRegexCaptures(pattern: #"\.executable\s*\(\s*name:\s*"([^"]+)""#, in: content)
        for exec in execNames {
            if exec.contains("-") || exec == exec.lowercased() {
                if meta.cliExecutableName == nil {
                    meta.cliExecutableName = exec
                }
            } else {
                if meta.appExecutableName == nil {
                    meta.appExecutableName = exec
                    let stripped = exec.hasSuffix("App") ? String(exec.dropLast(3)) : exec
                    meta.inferredAppDisplayName = splitCamelCase(stripped)
                }
            }
        }

        return meta
    }

    // MARK: - `README.md` Parser

    private struct ParsedReadmeMetadata {
        var title: String?
        var subtitle: String?
        var leadSummary: String?
        var architectureHighlights: [String] = []
        var controls: [GameControlBinding] = []
        var cliExamples: [String] = []
        var frameRateBadge: String?
        var playersBadge: String?
        var mentionsController: Bool = false
        var inferredReleaseYear: Int?
        var inferredCategory: GameCategory?
    }

    private static func findReadmeURL(in directoryURL: URL) -> URL? {
        let fm = FileManager.default
        for candidate in ["README.md", "readme.md", "Readme.md"] {
            let url = directoryURL.appendingPathComponent(candidate)
            if fm.fileExists(atPath: url.path) {
                return url
            }
        }
        return nil
    }

    private static func parseReadme(at url: URL) -> ParsedReadmeMetadata {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else {
            return ParsedReadmeMetadata()
        }

        var meta = ParsedReadmeMetadata()
        let lines = text.components(separatedBy: .newlines)

        meta.mentionsController = text.localizedCaseInsensitiveContains("GCController")
            || text.localizedCaseInsensitiveContains("Gamepad")

        if text.contains("120Hz") || text.contains("120 Hz") {
            meta.frameRateBadge = "120 Hz"
        } else if text.contains("60.0988Hz") || text.contains("60.0988 Hz") {
            meta.frameRateBadge = "60.10 Hz"
        } else if text.contains("60Hz") || text.contains("60 Hz") {
            meta.frameRateBadge = "60 Hz"
        }

        if let yearStr = firstRegexCapture(pattern: #"\b(19[789]\d|20[012]\d)\b"#, in: text),
           let year = Int(yearStr) {
            meta.inferredReleaseYear = year
        }

        let lowerText = text.lowercased()
        if lowerText.contains("dual-character") || lowerText.contains("co-op") || lowerText.contains("cooperative") {
            meta.playersBadge = "1–2 Local Co-Op"
            meta.inferredCategory = .cooperativePuzzle
        } else if lowerText.contains("platformer") || lowerText.contains("flagpole") || lowerText.contains("jump physics") {
            meta.inferredCategory = .platformer
        }

        enum Section {
            case header
            case architecture
            case controls
            case cli
            case other
        }

        var currentSection: Section = .header
        var inCodeFence = false
        var leadParagraphLines: [String] = []

        for rawLine in lines {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)

            if trimmed.hasPrefix("```") {
                inCodeFence.toggle()
                continue
            }

            if !inCodeFence && trimmed.hasPrefix("# ") && meta.title == nil {
                let rawHeading = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                let cleanedHeading = stripRemakeParenthetical(from: rawHeading)
                if let colonRange = cleanedHeading.range(of: ":") {
                    meta.title = String(cleanedHeading[..<colonRange.lowerBound]).trimmingCharacters(in: .whitespaces)
                    let sub = String(cleanedHeading[colonRange.upperBound...]).trimmingCharacters(in: .whitespaces)
                    if !sub.isEmpty {
                        meta.subtitle = sub
                    }
                } else {
                    meta.title = cleanedHeading
                }
                continue
            }

            if !inCodeFence && trimmed.hasPrefix("## ") {
                let secName = String(trimmed.dropFirst(3)).lowercased()
                if secName.contains("architecture") || secName.contains("feature") {
                    currentSection = .architecture
                } else if secName.contains("control") {
                    currentSection = .controls
                } else if secName.contains("cli") {
                    currentSection = .cli
                } else {
                    currentSection = .other
                }
                continue
            }

            switch currentSection {
            case .header:
                if !trimmed.isEmpty && !trimmed.hasPrefix("#") {
                    leadParagraphLines.append(stripInlineMarkdown(trimmed))
                } else if !leadParagraphLines.isEmpty && meta.leadSummary == nil {
                    meta.leadSummary = leadParagraphLines.joined(separator: " ")
                }

            case .architecture:
                if (trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ")) && meta.architectureHighlights.count < 8 {
                    let bullet = stripInlineMarkdown(String(trimmed.dropFirst(2)))
                    if !bullet.isEmpty {
                        meta.architectureHighlights.append(bullet)
                    }
                }

            case .controls:
                if trimmed.hasPrefix("|") && trimmed.hasSuffix("|") {
                    let cols = trimmed
                        .split(separator: "|", omittingEmptySubsequences: false)
                        .dropFirst()
                        .dropLast()
                        .map { stripInlineMarkdown(String($0).trimmingCharacters(in: .whitespaces)) }
                    if cols.count >= 2 {
                        let firstLower = cols[0].lowercased()
                        let isSeparator = cols[0].allSatisfy { $0 == "-" || $0 == ":" || $0 == " " }
                        if !isSeparator && firstLower != "action" && !cols[0].isEmpty {
                            let controllerCol = cols.count >= 3 ? cols[2] : "Gamepad Supported"
                            meta.controls.append(
                                GameControlBinding(
                                    action: cols[0],
                                    keyboard: cols[1],
                                    controller: controllerCol
                                )
                            )
                        }
                    }
                } else if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
                    let item = stripInlineMarkdown(String(trimmed.dropFirst(2)))
                    if let colonIdx = item.firstIndex(of: ":") {
                        let action = String(item[..<colonIdx]).trimmingCharacters(in: .whitespaces)
                        let rhs = String(item[item.index(after: colonIdx)...]).trimmingCharacters(in: .whitespaces)
                        if !action.isEmpty && !rhs.isEmpty {
                            meta.controls.append(
                                GameControlBinding(
                                    action: action,
                                    keyboard: rhs,
                                    controller: meta.mentionsController ? "GCController Auto" : "—"
                                )
                            )
                        }
                    }
                }

            case .cli:
                if inCodeFence && !trimmed.isEmpty && !trimmed.hasPrefix("#") && meta.cliExamples.count < 8 {
                    meta.cliExamples.append(trimmed)
                }

            case .other:
                break
            }
        }

        if meta.leadSummary == nil && !leadParagraphLines.isEmpty {
            meta.leadSummary = leadParagraphLines.joined(separator: " ")
        }

        return meta
    }

    private static func stripRemakeParenthetical(from heading: String) -> String {
        guard let openIdx = heading.lastIndex(of: "("), heading.hasSuffix(")") else {
            return heading
        }
        let inside = heading[openIdx...].lowercased()
        if inside.contains("macos") || inside.contains("swift") || inside.contains("remake") {
            return String(heading[..<openIdx]).trimmingCharacters(in: .whitespaces)
        }
        return heading
    }

    private static func stripInlineMarkdown(_ text: String) -> String {
        text
            .replacingOccurrences(of: "**", with: "")
            .replacingOccurrences(of: "`", with: "")
            .replacingOccurrences(of: "*", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func splitCamelCase(_ text: String) -> String {
        guard !text.isEmpty else { return text }
        var result = ""
        let chars = Array(text)
        for i in chars.indices {
            let ch = chars[i]
            if i > 0 && ch.isUppercase {
                let prev = chars[i - 1]
                let nextIsLower = (i + 1 < chars.count) && chars[i + 1].isLowercase
                if prev.isLowercase || nextIsLower {
                    result.append(" ")
                }
            }
            result.append(ch)
        }
        return result
    }

    private static func firstRegexCapture(pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, range: nsRange),
              match.numberOfRanges >= 2,
              let range = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[range])
    }

    private static func allRegexCaptures(pattern: String, in text: String) -> [String] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.matches(in: text, range: nsRange).compactMap { match in
            guard match.numberOfRanges >= 2,
                  let range = Range(match.range(at: 1), in: text) else {
                return nil
            }
            return String(text[range])
        }
    }

    // MARK: - Synthesis & Curated Classic Profiles

    private static func synthesizeEngineBadge(
        swift: ParsedPackageSwiftMetadata,
        readme: ParsedReadmeMetadata,
        hasPackageSwift: Bool
    ) -> String {
        var parts: [String] = []
        if hasPackageSwift { parts.append("Swift 6") }
        if swift.linksMetal { parts.append("Metal") }
        if swift.linksAVFoundation { parts.append("Real-Time DSP") }
        if parts.isEmpty {
            return "Native macOS · Metal"
        }
        return parts.joined(separator: " · ")
    }

    private static func synthesizeDefaultHighlights(
        engineBadge: String,
        frameRate: String,
        controllerSupport: Bool,
        hasScript: Bool
    ) -> [String] {
        var items: [String] = [
            "\(engineBadge) native macOS hardware-accelerated pipeline running at \(frameRate).",
            "100% local execution with zero accounts, telemetry, or cloud dependencies."
        ]
        if controllerSupport {
            items.append("Plug-and-play Apple GameController (DualSense, Xbox, MFi) and low-latency keyboard input.")
        }
        if hasScript {
            items.append("Automated one-click background release build and .app bundle packaging.")
        }
        return items
    }

    private static func defaultControlBindings(controllerSupport: Bool) -> [GameControlBinding] {
        let padMove = controllerSupport ? "D-Pad / Left Stick" : "—"
        let padAction = controllerSupport ? "South / West Buttons" : "—"
        let padPause = controllerSupport ? "Menu Button" : "—"
        return [
            GameControlBinding(action: "Move", keyboard: "Arrow Keys / WASD", controller: padMove),
            GameControlBinding(action: "Primary Action", keyboard: "Space / Return", controller: padAction),
            GameControlBinding(action: "Pause / Menu", keyboard: "Esc", controller: padPause)
        ]
    }

    private struct DeterministicPalette {
        var accentHex: String
        var secondaryHex: String
        var heroHexes: [String]
    }

    private static func deterministicColorPalette(for gameID: String, category: GameCategory) -> DeterministicPalette {
        let presets: [DeterministicPalette] = [
            DeterministicPalette(accentHex: "#FF9F0A", secondaryHex: "#32D74B", heroHexes: ["#121626", "#1F2947", "#FF9F0A"]),
            DeterministicPalette(accentHex: "#BF5AF2", secondaryHex: "#64D2FF", heroHexes: ["#161129", "#2B1D4A", "#BF5AF2"]),
            DeterministicPalette(accentHex: "#FFD60A", secondaryHex: "#00E5FF", heroHexes: ["#141923", "#1F3044", "#FFD60A"]),
            DeterministicPalette(accentHex: "#30D158", secondaryHex: "#0A84FF", heroHexes: ["#0E1D18", "#17362B", "#30D158"]),
            DeterministicPalette(accentHex: "#FF375F", secondaryHex: "#5E5CE6", heroHexes: ["#1D101B", "#381B33", "#FF375F"])
        ]
        var hash: UInt64 = 5381
        for byte in gameID.utf8 {
            hash = ((hash << 5) &+ hash) &+ UInt64(byte)
        }
        return presets[Int(hash % UInt64(presets.count))]
    }

    private struct CuratedClassicProfile {
        var title: String
        var subtitle: String
        var tagline: String
        var editorialSummary: String
        var releaseYear: Int
        var version: String
        var developer: String
        var engineBadge: String
        var category: GameCategory
        var series: GameSeries? = nil
        var tags: [String]
        var playersBadge: String
        var controllerSupport: Bool
        var frameRateBadge: String
        var accentHex: String
        var secondaryAccentHex: String
        var heroPaletteHexes: [String]
        var appBundleName: String
        var bundleIdentifier: String
        var cliExecutableName: String
        var architectureHighlights: [String]
        var controls: [GameControlBinding]
        var cliExamples: [String]
        var isFeaturedHero: Bool
    }

    private static func curatedProfile(for gameID: String, folderSlug: String) -> CuratedClassicProfile? {
        let key = gameID.lowercased()
        if key == "super-mario" || folderSlug == "super-mario" || key == "supermariobros" {
            return CuratedClassicProfile(
                title: "Super Mario Bros.",
                subtitle: "1985 NES Flagship Platformer · All 32 Worlds",
                tagline: "60.0988Hz fixed-step physics, real-time Ricoh 2A03 APU chiptune synth, and razor-sharp Metal pixel CRT rendering.",
                editorialSummary: "Experience World 1-1 through World 8-4 in a pure Swift 6 + Metal native remake. Features authentic NES 2C02 palette rendering, three-tier variable jump physics, Warp Zones, real-time 4-channel 2A03 synthesis, and SQLite Ghost speedrun racing.",
                releaseYear: 1985,
                version: "1.0.0",
                developer: "Nintendo R&D4 · Swift 6 Native Remake",
                engineBadge: "Swift 6 · Metal · 2A03 APU",
                category: .platformer,
                tags: ["32 Worlds", "NES 2C02 Pixel", "2A03 Synth", "Ghost Speedrun", "CRT Scanlines", "Gamepad"],
                playersBadge: "1 Player + Ghost",
                controllerSupport: true,
                frameRateBadge: "60.10 Hz",
                accentHex: "#E52521",
                secondaryAccentHex: "#5C94FC",
                heroPaletteHexes: ["#0B132B", "#1C356E", "#E52521"],
                appBundleName: "Super Mario Bros.app",
                bundleIdentifier: "com.oldgames.supermariobros",
                cliExecutableName: "super-mario",
                architectureHighlights: [
                    "MarioCore: 60.0988Hz deterministic fixed-step physics, 3-tier jump curve, corner correction & 21 enemy AI types.",
                    "MarioSprites: Hardware-exact NES 2C02 palette, 256×240 pixel framebuffer, sharp fwidth AA & optional CRT scanlines.",
                    "MarioAudio: Zero-allocation real-time AVAudioEngine Ricoh 2A03 APU (Dual Pulse, Triangle, 15-bit LFSR Noise).",
                    "MarioStorage: SQLite3 WAL high-score leaderboard, instant F5/F8 save states, and RLE Ghost speedrun replays."
                ],
                controls: [
                    GameControlBinding(action: "Move / Crouch / Pipe", keyboard: "Arrow Keys / WASD", controller: "D-Pad / Left Stick"),
                    GameControlBinding(action: "Jump / Swim", keyboard: "Space / Z / K / Up", controller: "A (South Button)"),
                    GameControlBinding(action: "Dash / Fireball", keyboard: "Shift / X / J", controller: "B / X (West / East)"),
                    GameControlBinding(action: "Quick Save / Load", keyboard: "F5 / F8", controller: "Via Esc Pause Menu"),
                    GameControlBinding(action: "CRT Scanlines / Mute", keyboard: "⌘T / ⌘M", controller: "Via Esc Pause Menu")
                ],
                cliExamples: [
                    "super-mario list-levels --json",
                    "super-mario verify-levels",
                    "super-mario snapshot --scene title --out /tmp/mario_title_2x.png --scale 2",
                    "super-mario leaderboard --json"
                ],
                isFeaturedHero: true
            )
        }

        if key == "fireboy-watergirl" || folderSlug == "fireboy-watergirl" || key == "fireboyandwatergirl" {
            return CuratedClassicProfile(
                title: "Fireboy & Watergirl",
                subtitle: "The Forest Temple · 32 Cooperative Sanctuary Chambers",
                tagline: "120Hz ProMotion dual-character cooperative physics, glowing elemental basins, and marimba/flute real-time DSP.",
                editorialSummary: "Guide Fireboy and Watergirl simultaneously across all 32 branching Forest Temple chambers—Hexagon cooperative puzzles, Triangle mirrored trials, and Diamond emerald vaults—built natively in Swift 6 with 2560×1800 @2x Retina procedural stone & elemental shaders.",
                releaseYear: 2009,
                version: "1.0.0",
                developer: "Oslo Albet · Swift 6 Native Remake",
                engineBadge: "Swift 6 · Metal · 120Hz",
                category: .cooperativePuzzle,
                tags: ["2-Player Co-Op", "32 Chambers", "120Hz ProMotion", "Dual Gamepad", "Temple DAG", "Real-Time DSP"],
                playersBadge: "1–2 Local Co-Op",
                controllerSupport: true,
                frameRateBadge: "120 Hz",
                accentHex: "#FF5E1E",
                secondaryAccentHex: "#1EC8FF",
                heroPaletteHexes: ["#09130D", "#15291C", "#2ECC71"],
                appBundleName: "Fireboy and Watergirl.app",
                bundleIdentifier: "com.oldgames.fireboywatergirl",
                cliExecutableName: "fireboy-watergirl",
                architectureHighlights: [
                    "TempleCore: 120Hz deterministic dual-character physics, 45° & 26.57° mossy slopes, crates, levers & moving gates.",
                    "TempleLevels: Complete 32-chamber branching Temple Map DAG across Standard, Simultaneous & Green Diamond vaults.",
                    "TempleRenderer: 2560×1800 @2x Retina procedural temple masonry, flickering torches, lava/water/goo waves & character rigs.",
                    "TempleAudio & Storage: Real-time wooden marimba/flute DSP synthesizer + SQLite3 WAL A/B/C rank & Ghost replay DB."
                ],
                controls: [
                    GameControlBinding(action: "Fireboy Move & Jump", keyboard: "← → Move · ↑ Jump", controller: "Gamepad 1 Stick / A"),
                    GameControlBinding(action: "Watergirl Move & Jump", keyboard: "A D Move · W Jump", controller: "Gamepad 2 Stick / A"),
                    GameControlBinding(action: "Instant Chamber Restart", keyboard: "R", controller: "Y / North Button"),
                    GameControlBinding(action: "Pause / Temple Map", keyboard: "Esc", controller: "Menu Button"),
                    GameControlBinding(action: "Mute Audio / Ghost Race", keyboard: "⌘M / ⌘G", controller: "Options")
                ],
                cliExamples: [
                    "fireboy-watergirl list-levels --json",
                    "fireboy-watergirl verify-levels",
                    "fireboy-watergirl snapshot --scene map --out /tmp/temple_map_2x.png",
                    "fireboy-watergirl stats --json"
                ],
                isFeaturedHero: true
            )
        }

        if key == "duo-zombie-heroes" || folderSlug == "duo-zombie-heroes" {
            return CuratedClassicProfile(
                title: "Duo Zombie Heroes",
                subtitle: "双人打僵尸典藏 · Boxhead & Co-Op Survival",
                tagline: "离线原版双人同屏合作生存射击，支持原版与无敌畅玩模式一键切换。",
                editorialSummary: "收录 Boxhead 等经典双人合作打僵尸代表作，基于 Swift 6 与离线运行时构建，零联网、支持双人同屏键盘与双蓝牙手柄协作守御尸潮。",
                releaseYear: 2007,
                version: "1.0.0",
                developer: "Sean Cooper · Native macOS Edition",
                engineBadge: "Swift 6 · Ruffle · WebKit",
                category: .shooting,
                series: .coopClassics,
                tags: ["双人合作", "Boxhead", "僵尸生存", "Gamepad"],
                playersBadge: "1–2 Players Co-Op",
                controllerSupport: true,
                frameRateBadge: "60 Hz",
                accentHex: "#FF453A",
                secondaryAccentHex: "#00C7BE",
                heroPaletteHexes: ["#1A0F12", "#34171D", "#FF453A"],
                appBundleName: "Duo Zombie Heroes.app",
                bundleIdentifier: "com.oldgames.duozombieheroes",
                cliExecutableName: "duo-zombie-heroes",
                architectureHighlights: [],
                controls: [],
                cliExamples: [],
                isFeaturedHero: false
            )
        }

        if key == "double-edged-game" || folderSlug == "double-edged-game" {
            return CuratedClassicProfile(
                title: "Double Edged",
                subtitle: "双刃战士 · 2009 Nitrome Mythic Co-Op Brawler",
                tagline: "古希腊神话双人同屏横版劈砍闯关，携手迎战米诺陶与美杜莎。",
                editorialSummary: "Nitrome 经典古希腊像素风双人横版动作闯关原作离线复刻，保留全部武器拾取、坐骑与神话 Boss 战。",
                releaseYear: 2009,
                version: "1.0.0",
                developer: "Nitrome · Native macOS Edition",
                engineBadge: "Swift 6 · Ruffle · WebKit",
                category: .fighting,
                series: .classicBrawlers,
                tags: ["双人合作", "横版打斗", "Nitrome", "Gamepad"],
                playersBadge: "1–2 Players Co-Op",
                controllerSupport: true,
                frameRateBadge: "60 Hz",
                accentHex: "#FF9F0A",
                secondaryAccentHex: "#FF375F",
                heroPaletteHexes: ["#24160B", "#472A12", "#FF9F0A"],
                appBundleName: "Double Edged.app",
                bundleIdentifier: "com.oldgames.doubleedged",
                cliExecutableName: "double-edged-game",
                architectureHighlights: [],
                controls: [],
                cliExamples: [],
                isFeaturedHero: false
            )
        }

        if key == "flash-brawlers" || folderSlug == "flash-brawlers" {
            return CuratedClassicProfile(
                title: "Flash Brawlers",
                subtitle: "经典 Flash 横版动作打斗合集",
                tagline: "集结黄金年代高口碑街头格斗与动作闯关原版典藏。",
                editorialSummary: "原生 macOS 离线运行的经典 Flash 横版动作格斗精选合集，支持原版与畅玩模式即时切换。",
                releaseYear: 2008,
                version: "1.0.0",
                developer: "Classic Flash Anthology",
                engineBadge: "Swift 6 · Ruffle · WebKit",
                category: .fighting,
                series: .classicBrawlers,
                tags: ["横版打斗", "动作格斗", "离线原版", "Gamepad"],
                playersBadge: "1–2 Players",
                controllerSupport: true,
                frameRateBadge: "60 Hz",
                accentHex: "#FF6B2C",
                secondaryAccentHex: "#FFD60A",
                heroPaletteHexes: ["#1F120E", "#3D2118", "#FF6B2C"],
                appBundleName: "Flash Brawlers.app",
                bundleIdentifier: "com.oldgames.flashbrawlers",
                cliExecutableName: "flash-brawlers",
                architectureHighlights: [],
                controls: [],
                cliExamples: [],
                isFeaturedHero: false
            )
        }

        if key == "run-and-gun-classics" || folderSlug == "run-and-gun-classics" {
            return CuratedClassicProfile(
                title: "Run & Gun Classics",
                subtitle: "经典横版射击闯关典藏合集",
                tagline: "硬核横版弹幕突击与双人并肩火力闯关，离线零延迟畅玩。",
                editorialSummary: "收录经典 FC 与街机/Flash 横版射击闯关名作，提供原版难度与无敌火力模式切换及双柄支持。",
                releaseYear: 1987,
                version: "1.0.0",
                developer: "Retro Arcade Anthology",
                engineBadge: "Swift 6 · JSNES · Ruffle",
                category: .shooting,
                series: .templeAndPlatformer,
                tags: ["横版射击", "双人合作", "FC 经典", "Gamepad"],
                playersBadge: "1–2 Players Co-Op",
                controllerSupport: true,
                frameRateBadge: "60 Hz",
                accentHex: "#0A84FF",
                secondaryAccentHex: "#FF453A",
                heroPaletteHexes: ["#0D1829", "#182F4F", "#0A84FF"],
                appBundleName: "Run and Gun Classics.app",
                bundleIdentifier: "com.oldgames.runandgunclassics",
                cliExecutableName: "run-and-gun-classics",
                architectureHighlights: [],
                controls: [],
                cliExamples: [],
                isFeaturedHero: false
            )
        }

        if key == "pvz-hybrid" || folderSlug == "pvz-hybrid" {
            return CuratedClassicProfile(
                title: "Plants vs. Zombies: Hybrid",
                subtitle: "植物大战僵尸杂交版 · 创意融合塔防",
                tagline: "双亲植物技能融合、高密度僵尸波次与爽快阵容构筑。",
                editorialSummary: "植物大战僵尸高人气杂交改版原生 macOS 移植，支持豌豆向日葵、汉堡射手等标志性杂交植物与挑战关卡。",
                releaseYear: 2024,
                version: "1.0.0",
                developer: "PvZ Hybrid Edition · Native macOS",
                engineBadge: "Swift 6 · Metal · CoreAudio",
                category: .strategy,
                series: .pvzSeries,
                tags: ["植物大战僵尸", "杂交版", "策略塔防"],
                playersBadge: "1 Player",
                controllerSupport: false,
                frameRateBadge: "120 Hz",
                accentHex: "#30D158",
                secondaryAccentHex: "#FFD60A",
                heroPaletteHexes: ["#0E2114", "#1C3F26", "#30D158"],
                appBundleName: "PvZ Hybrid.app",
                bundleIdentifier: "com.oldgames.pvzhybrid",
                cliExecutableName: "pvz-hybrid",
                architectureHighlights: [],
                controls: [],
                cliExamples: [],
                isFeaturedHero: false
            )
        }

        if key == "pvz-fusion" || folderSlug == "pvz-fusion" {
            return CuratedClassicProfile(
                title: "Plants vs. Zombies: Fusion",
                subtitle: "植物大战僵尸融合版 · 实时叠种进化",
                tagline: "格内自由叠种实时合成高阶融合植物，迎战高阶融合僵尸军团。",
                editorialSummary: "支持草坪同格叠种合成进化的植物大战僵尸融合版原生 macOS 实现，兼具策略深度与视觉表现。",
                releaseYear: 2024,
                version: "1.0.0",
                developer: "PvZ Fusion Edition · Native macOS",
                engineBadge: "Swift 6 · Metal · CoreAudio",
                category: .strategy,
                series: .pvzSeries,
                tags: ["植物大战僵尸", "融合版", "策略塔防"],
                playersBadge: "1 Player",
                controllerSupport: false,
                frameRateBadge: "120 Hz",
                accentHex: "#34C759",
                secondaryAccentHex: "#00C7BE",
                heroPaletteHexes: ["#0B1F1B", "#163D34", "#34C759"],
                appBundleName: "PvZ Fusion.app",
                bundleIdentifier: "com.oldgames.pvzfusion",
                cliExecutableName: "pvz-fusion",
                architectureHighlights: [],
                controls: [],
                cliExamples: [],
                isFeaturedHero: false
            )
        }

        if key == "pvz-2" || folderSlug == "pvz-2" {
            return CuratedClassicProfile(
                title: "Plants vs. Zombies 2",
                subtitle: "植物大战僵尸 2 · 奇妙时空之旅单机纯净版",
                tagline: "穿越古埃及、海盗港湾与狂野西部，畅享能量豆大招与零内购单机塔防。",
                editorialSummary: "零内购、零联网的植物大战僵尸 2 原生 macOS 单机纯净重制版，完整呈现多时空地图与能量豆战术系统。",
                releaseYear: 2013,
                version: "1.0.0",
                developer: "PopCap · Native macOS Edition",
                engineBadge: "Swift 6 · Metal · CoreAudio",
                category: .strategy,
                series: .pvzSeries,
                tags: ["植物大战僵尸2", "能量豆", "时空塔防"],
                playersBadge: "1 Player",
                controllerSupport: false,
                frameRateBadge: "120 Hz",
                accentHex: "#28CD41",
                secondaryAccentHex: "#5AC8FA",
                heroPaletteHexes: ["#0E2219", "#19402E", "#28CD41"],
                appBundleName: "Plants vs. Zombies 2.app",
                bundleIdentifier: "com.oldgames.pvz2",
                cliExecutableName: "pvz-2",
                architectureHighlights: [],
                controls: [],
                cliExamples: [],
                isFeaturedHero: false
            )
        }

        return nil
    }
}
