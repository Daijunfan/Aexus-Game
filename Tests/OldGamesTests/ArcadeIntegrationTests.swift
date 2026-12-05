import AppKit
import Darwin
import Foundation
import Testing
import OldGamesArcade
import OldGamesCore
import OldGamesDiscovery
import OldGamesStorage
import OldGamesUI

@Suite("Embedded arcade integration", .serialized)
struct ArcadeIntegrationTests {
    @Test @MainActor func librarySearchRoutingAndMemory() throws {
        NSApplication.shared.setActivationPolicy(.prohibited)
        #expect(CartridgeWindows.shared.verifyOffscreenMetal())
        let db = try HubDatabase(databasePath:":memory:")
        let store = HubStoreViewModel(database:db,scanner:GameLibraryScanner(),enableLiveWatchers:false)
        let catalog = ArcadeLibrary.catalog
        #expect(catalog.count == 300)
        #expect(ArcadeLibrary.packs.map(\.count) == Array(repeating:15,count:20))
        let ids = Set(catalog.map(\.id))
        #expect(ids.count == catalog.count)
        #expect(Set(store.games.filter(\.isEmbedded).map(\.id)) == ids)
        let samples = store.games.filter(\.isEmbedded)
        let clock = ContinuousClock()
        var timings = [Double]()
        store.selectedSidebar = .arcadeLibrary
        for game in samples {
            let start = clock.now
            store.searchQuery = game.subtitle
            let found = store.filteredGames.contains { $0.id == game.id }
            let elapsed = start.duration(to:clock.now).components
            timings.append(Double(elapsed.seconds)*1000+Double(elapsed.attoseconds)/1e15)
            #expect(found)
            store.searchQuery = game.title
            #expect(store.filteredGames.contains { $0.id == game.id })
        }
        store.searchQuery = "PVZ"
        #expect(store.filteredGames.contains { $0.id == "pack06-01" })
        store.searchQuery = ""
        for genre in GameCategory.allCases {
            store.selectedSidebar = .category(genre)
            #expect(Set(store.filteredGames.map(\.id)) == Set(store.games.filter { $0.category == genre }.map(\.id)))
        }
        let doubleEdged = try #require(store.games.first { $0.id == "pack20-13" })
        #expect(doubleEdged.category == .fighting && doubleEdged.tags.contains("双人同屏"))
        let badminton = try #require(ArcadeLibrary.game("pack16-01"))
        let solo = badminton.make(1)
        let versus = badminton.make(1)
        solo.step(.init())
        versus.step(.init(held: [.p2Right], pressed: [.p2Up]))
        #expect(solo.stateKey != versus.stateKey)
        for item in ArcadeLibrary.all {
            let ok = autoreleasepool { CartridgeWindows.shared.verifyBackgroundLaunch(item,database:db) }
            #expect(ok, "\(item.id) failed the native window open/close route")
        }
        var usage = rusage()
        let result = getrusage(RUSAGE_SELF,&usage)
        let mb = Double(usage.ru_maxrss)/1_048_576
        try #require(!timings.isEmpty)
        let sorted = timings.sorted()
        print("ARCADE_AUDIT titles=\(samples.count) routes=\(ArcadeLibrary.all.count) peakRSSMiB=\(Int(mb)) searchMedianMs=\(sorted[sorted.count/2]) searchP95Ms=\(sorted[sorted.count*95/100])")
        #expect(result == 0 && mb < 1500)
    }
}
