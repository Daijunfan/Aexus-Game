import DoubleEdgedArt
import DoubleEdgedCore
import Foundation
import XCTest

final class DoubleEdgedTests: XCTestCase {
    func testOriginalPlayerSWFIntegrityAndRuffleBundle() throws {
        let report = try OriginalResources.verifyIntegrity()
        XCTAssertTrue(report.isHealthy, "OriginalPlayer bundle must be healthy: \(report)")
        XCTAssertEqual(report.swfSHA256, DoubleEdgedMetadata.controllableSWFSHA256)
        XCTAssertEqual(report.swfSizeBytes, DoubleEdgedMetadata.controllableSWFSize)
        XCTAssertGreaterThanOrEqual(report.wasmFilesCount, 2)
        XCTAssertGreaterThanOrEqual(report.capturedFramesCount, 7)
    }

    func testTwelveStageAndSixBossGroundTruth() {
        XCTAssertEqual(StageCatalog.stages.count, 12)
        let bosses = StageCatalog.stages.compactMap(\.bossName)
        XCTAssertEqual(bosses, ["Midas", "Talos", "Minotaur", "Hercules", "Medusa", "Behemoth"])
        XCTAssertEqual(StageCatalog.resolveStageNumber("1-1"), 1)
        XCTAssertEqual(StageCatalog.resolveStageNumber("3-4"), 12)
        XCTAssertEqual(StageCatalog.resolveStageNumber("10"), 10)
        XCTAssertNil(StageCatalog.resolveStageNumber("4-1"))
    }

    func testOrthogonalZeroOverlapControls() {
        let p1Specific = StageCatalog.controls.filter { $0.id != "global" }.flatMap(\.p1Keys)
        let p2Specific = StageCatalog.controls.filter { $0.id != "global" }.flatMap(\.p2Keys)
        let overlap = Set(p1Specific).intersection(Set(p2Specific))
        XCTAssertTrue(overlap.isEmpty, "P1 and P2 action/movement keys must never overlap: \(overlap)")
    }

    func testMasterIconRendersCrispNonUniformSquircle() throws {
        let icon = try MasterIconRenderer.renderIconCGImage(size: 512)
        XCTAssertEqual(icon.width, 512)
        XCTAssertEqual(icon.height, 512)
        guard let data = icon.dataProvider?.data,
              let ptr = CFDataGetBytePtr(data) else {
            XCTFail("Expected accessible icon pixel buffer")
            return
        }
        // Corner (2,2) must be transparent outside macOS squircle, center (256,256) must be opaque
        let cornerAlpha = ptr[(2 * 512 + 2) * 4 + 3]
        let centerAlpha = ptr[(256 * 512 + 256) * 4 + 3]
        XCTAssertEqual(cornerAlpha, 0)
        XCTAssertEqual(centerAlpha, 255)
    }

    func testSilentOfflineAudioPipeline() throws {
        let report = try AudioPipelineVerifier.runSilentOfflineCheck()
        XCTAssertTrue(report.passed)
        XCTAssertEqual(report.channels, 2)
        XCTAssertEqual(report.sampleRate, 48_000)
        XCTAssertGreaterThan(report.peakAmplitude, 0.1)
    }

    func testManifestCompliesWithOldGamesHubSchema() throws {
        guard let repoRoot = OriginalResources.locateRepositoryRoot() else {
            XCTFail("Expected repository root")
            return
        }
        let manifestURL = repoRoot.appendingPathComponent("old-game.json")
        let data = try Data(contentsOf: manifestURL)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(json["id"] as? String, "double-edged")
        XCTAssertEqual(json["appBundleName"] as? String, "Double Edged.app")
        XCTAssertEqual(json["bundleIdentifier"] as? String, "com.oldgames.doubleedged")
        XCTAssertEqual(json["cliExecutableName"] as? String, "double-edged")
        XCTAssertEqual(json["series"] as? String, "classicBrawlers")
        XCTAssertEqual(json["releaseYear"] as? Int, 2009)
        let shots = try XCTUnwrap(json["screenshots"] as? [String])
        XCTAssertGreaterThanOrEqual(shots.count, 4)
        let controls = try XCTUnwrap(json["controls"] as? [[String: String]])
        XCTAssertGreaterThanOrEqual(controls.count, 8)
        for binding in controls {
            XCTAssertNotNil(binding["action"])
            XCTAssertNotNil(binding["keyboard"])
            XCTAssertNotNil(binding["controller"])
        }
    }
}
