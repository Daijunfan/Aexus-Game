import CryptoKit
import Foundation
import XCTest
@testable import TankCore

final class TankCatalogTests: XCTestCase {
    private func makeTempDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("tank-classics-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: dir)
        }
        return dir
    }

    private func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    func testCategoryMetadataAndSortOrder() {
        XCTAssertEqual(TankCategory.allCases, [.fc, .campaign, .maze, .ballistics])
        XCTAssertEqual(TankCategory.allCases.map(\.sortOrder), [0, 1, 2, 3])
        for category in TankCategory.allCases {
            XCTAssertFalse(category.displayName.isEmpty)
            XCTAssertFalse(category.shortName.isEmpty)
            XCTAssertFalse(category.englishName.isEmpty)
            XCTAssertTrue(category.accentHex.hasPrefix("#"))
            XCTAssertEqual(category.accentHex.count, 7)
        }
    }

    func testNESCheatAddressParsing() {
        let hexLower = TankNESCheat(address: "0x0051", value: 9, label: "P1 无限生命")
        let hexUpper = TankNESCheat(address: "0X0090", value: 1, label: "老家钢板")
        let decAddr = TankNESCheat(address: "81", value: 9, label: "Decimal")
        let invalid = TankNESCheat(address: "not-an-address", value: 1, label: "Invalid")

        XCTAssertEqual(hexLower.numericAddress, 0x0051)
        XCTAssertEqual(hexUpper.numericAddress, 0x0090)
        XCTAssertEqual(decAddr.numericAddress, 81)
        XCTAssertNil(invalid.numericAddress)
    }

    func testLoadCatalogArrayAndWrappedFormats() throws {
        let dir = try makeTempDirectory()
        let arrayJSON = """
        [
          {
            "id": "battle-city-1985",
            "title": "坦克大战 1985",
            "englishTitle": "Battle City",
            "category": "fc",
            "runtime": "nes",
            "year": 1985,
            "developer": "Namco",
            "playersBadge": "1–2P 合作",
            "summary": "红白机经典坦克大战。",
            "aspectRatio": [4, 3],
            "stageSize": [256, 240],
            "originalFile": "editions/battle-city-1985/original.nes",
            "godFile": null,
            "originalSHA256": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
            "godSHA256": null,
            "sourceNote": "Original iNES ROM",
            "godModeDescription": "无限生命 + 钢板老家",
            "nesCheats": [
              { "address": "0x0051", "value": 9, "label": "P1 无限生命" }
            ],
            "controls": [
              { "player": "1P", "move": "WASD", "fire": "J / 空格", "extra": "Enter 开始" }
            ],
            "tips": "吃铁锹加固老家。"
          }
        ]
        """
        let arrayURL = dir.appendingPathComponent("array.json")
        try arrayJSON.write(to: arrayURL, atomically: true, encoding: .utf8)

        let wrappedURL = dir.appendingPathComponent("wrapped.json")
        try "{\"games\": \(arrayJSON)}".write(to: wrappedURL, atomically: true, encoding: .utf8)

        let fromArray = try TankCatalog.load(fromFile: arrayURL)
        let fromWrapped = try TankCatalog.load(fromFile: wrappedURL)

        XCTAssertEqual(fromArray, fromWrapped)
        XCTAssertEqual(fromArray.games.count, 1)
        XCTAssertEqual(fromArray.categoriesPresent, [.fc])
        let game = try XCTUnwrap(fromArray.game(id: "battle-city-1985"))
        XCTAssertEqual(game.fullName, "坦克大战 1985 · Battle City")
        XCTAssertEqual(game.stageWidth, 256)
        XCTAssertEqual(game.stageHeight, 240)
        XCTAssertEqual(game.normalizedAspectRatio, 4.0 / 3.0, accuracy: 0.0001)
        XCTAssertEqual(game.mediaFile(for: .original), "editions/battle-city-1985/original.nes")
        XCTAssertEqual(game.mediaFile(for: .god), "editions/battle-city-1985/original.nes")
        XCTAssertTrue(game.formattedControls.contains("RAM 金手指"))
        XCTAssertTrue(game.formattedControls.contains("吃铁锹加固老家"))
    }

    func testVerifyFilesDetectsValidAndInvalidSWFAndNES() throws {
        let root = try makeTempDirectory()
        let swfDir = root.appendingPathComponent("editions/demo-swf", isDirectory: true)
        let nesDir = root.appendingPathComponent("editions/demo-nes", isDirectory: true)
        try FileManager.default.createDirectory(at: swfDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: nesDir, withIntermediateDirectories: true)

        let origSWF = Data("CWS\u{08}original-swf-bytes".utf8)
        let godSWF = Data("CWS\u{08}god-mode-swf-bytes".utf8)
        let origNES = Data([0x4E, 0x45, 0x53, 0x1A, 0x01, 0x01, 0x00, 0x00])

        try origSWF.write(to: swfDir.appendingPathComponent("original.swf"))
        try godSWF.write(to: swfDir.appendingPathComponent("god.swf"))
        try origNES.write(to: nesDir.appendingPathComponent("original.nes"))

        let validCatalog = TankCatalog(games: [
            TankGame(
                id: "demo-swf",
                title: "演示 SWF",
                englishTitle: "Demo SWF",
                category: .ballistics,
                runtime: .swf,
                year: 2008,
                developer: "Armor Games",
                playersBadge: "1P",
                summary: "Demo",
                originalFile: "editions/demo-swf/original.swf",
                godFile: "editions/demo-swf/god.swf",
                originalSHA256: sha256Hex(origSWF),
                godSHA256: sha256Hex(godSWF)
            ),
            TankGame(
                id: "demo-nes",
                title: "演示 NES",
                englishTitle: "Demo NES",
                category: .fc,
                runtime: .nes,
                year: 1985,
                developer: "Namco",
                playersBadge: "1–2P",
                summary: "Demo",
                stageSize: [256, 240],
                originalFile: "editions/demo-nes/original.nes",
                originalSHA256: sha256Hex(origNES),
                nesCheats: [TankNESCheat(address: "0x0051", value: 9, label: "P1 无限命")]
            )
        ])

        let report = validCatalog.verifyFiles(in: root)
        XCTAssertTrue(report.ok)
        XCTAssertEqual(report.totalGames, 2)
        XCTAssertEqual(report.passedGames, 2)
        XCTAssertEqual(report.failedGames, 0)
        XCTAssertEqual(report.results[0].godDiffersFromOriginal, true)
        XCTAssertEqual(report.results[1].validNESHeader, true)

        // Identical original/god SWF and invalid NES header must fail verification.
        let badCatalog = TankCatalog(games: [
            TankGame(
                id: "demo-swf",
                title: "重复字节 SWF",
                englishTitle: "Identical SWF",
                category: .ballistics,
                runtime: .swf,
                year: 2008,
                developer: "Test",
                playersBadge: "1P",
                summary: "Bad",
                originalFile: "editions/demo-swf/original.swf",
                godFile: "editions/demo-swf/original.swf",
                originalSHA256: sha256Hex(origSWF),
                godSHA256: sha256Hex(origSWF)
            )
        ])
        let badReport = badCatalog.verifyFiles(in: root)
        XCTAssertFalse(badReport.ok)
        XCTAssertEqual(badReport.failedGames, 1)
        XCTAssertFalse(badReport.results[0].godDiffersFromOriginal)
    }

    func testLaunchOptionsCLIAndURLSchemeParsing() throws {
        let cliOpts = try TankLaunchOptions([
            "TankClassicsApp",
            "--game", "battle-city-1985",
            "--god-mode",
            "--mute",
            "--self-test"
        ])
        XCTAssertEqual(cliOpts.gameID, "battle-city-1985")
        XCTAssertTrue(cliOpts.godMode)
        XCTAssertTrue(cliOpts.modeExplicitlySet)
        XCTAssertEqual(cliOpts.playMode, .god)
        XCTAssertTrue(cliOpts.muted)
        XCTAssertTrue(cliOpts.selfTest)

        let urlOpts = try TankLaunchOptions([
            "tank-classics://play?game=tank-trouble&mode=god&mute=true"
        ])
        XCTAssertEqual(urlOpts.gameID, "tank-trouble")
        XCTAssertTrue(urlOpts.godMode)
        XCTAssertTrue(urlOpts.muted)

        XCTAssertThrowsError(try TankLaunchOptions(["--mode", "invalid"]))
        XCTAssertThrowsError(try TankLaunchOptions(["--game"]))

        let catalog = TankCatalog(games: [
            TankGame(
                id: "tank-trouble",
                title: "坦克动荡",
                englishTitle: "Tank Trouble",
                category: .maze,
                runtime: .swf,
                year: 2008,
                developer: "Subterranean",
                playersBadge: "1–3P",
                summary: "Maze duel",
                originalFile: "editions/tank-trouble/original.swf",
                godFile: "editions/tank-trouble/god.swf",
                originalSHA256: "a",
                godSHA256: "b"
            )
        ])
        XCTAssertEqual(try urlOpts.resolveGame(in: catalog)?.id, "tank-trouble")
        let missingOpts = TankLaunchOptions(gameID: "non-existent")
        XCTAssertThrowsError(try missingOpts.resolveGame(in: catalog))
    }

    func testResourcesDirectoryValidationAndInvalidNESHeader() throws {
        let dir = try makeTempDirectory()
        XCTAssertFalse(TankResources.isValidResourcesDirectory(dir))
        try Data("<html></html>".utf8).write(to: dir.appendingPathComponent("index.html"))
        XCTAssertFalse(TankResources.isValidResourcesDirectory(dir))
        try Data("[]".utf8).write(to: dir.appendingPathComponent("catalog.json"))
        XCTAssertTrue(TankResources.isValidResourcesDirectory(dir))

        let badNesDir = dir.appendingPathComponent("editions/bad-nes", isDirectory: true)
        try FileManager.default.createDirectory(at: badNesDir, withIntermediateDirectories: true)
        let badBytes = Data("NOT_A_NES_ROM".utf8)
        try badBytes.write(to: badNesDir.appendingPathComponent("original.nes"))

        let catalog = TankCatalog(games: [
            TankGame(
                id: "bad-nes",
                title: "损坏 NES",
                englishTitle: "Bad NES",
                category: .fc,
                runtime: .nes,
                year: 1985,
                developer: "Test",
                playersBadge: "1P",
                summary: "Invalid header",
                originalFile: "editions/bad-nes/original.nes",
                originalSHA256: sha256Hex(badBytes),
                nesCheats: []
            )
        ])
        let report = catalog.verifyFiles(in: dir)
        XCTAssertFalse(report.ok)
        XCTAssertEqual(report.results[0].validNESHeader, false)
        XCTAssertTrue(report.results[0].issues.contains(where: { $0.contains("invalid iNES header") }))
        XCTAssertTrue(report.results[0].issues.contains(where: { $0.contains("no nesCheats") }))
    }

    func testRealRepositoryCatalogIfPresent() throws {
        // Locate repository root relative to this test file so `swift test` validates real catalog when assembled.
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let resources = repoRoot.appendingPathComponent("OriginalPlayer", isDirectory: true)
        let catalogURL = resources.appendingPathComponent("catalog.json")
        guard FileManager.default.fileExists(atPath: catalogURL.path) else {
            return
        }
        let catalog = try TankCatalog.load(from: resources)
        XCTAssertFalse(catalog.games.isEmpty, "catalog.json should not be empty")
        let report = catalog.verifyFiles(in: resources)
        XCTAssertTrue(report.ok, "Catalog verification failed: \(report.results.filter { !$0.ok })")
    }
}
