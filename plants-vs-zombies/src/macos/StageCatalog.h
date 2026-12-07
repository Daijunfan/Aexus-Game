/*
 * StageCatalog.h — Authoritative Full Stage & Mode Catalog for Plants vs. Zombies (macOS)
 *
 * Pure C++20 header: NEVER imports <Cocoa/Cocoa.h>, NEVER includes Sexy/Lawn headers,
 * and NEVER uses `using namespace Sexy;`, so both Objective-C++ AppKit UI (.mm) and
 * C++20 engine translation units (.cpp) can include this header without MacTypes.h
 * `Rect`/`Point` collisions.
 */

#ifndef PVZ_MACOS_STAGECATALOG_H
#define PVZ_MACOS_STAGECATALOG_H

#include <cstdint>
#include <string>
#include <string_view>
#include <vector>

class LawnApp;

namespace pvz_macos {

enum class StageCategory : int32_t {
    AdventureDay = 0,       // 1-1 .. 1-10 (10 levels)
    AdventureNight = 1,     // 2-1 .. 2-10 (10 levels)
    AdventurePool = 2,      // 3-1 .. 3-10 (10 levels)
    AdventureFog = 3,       // 4-1 .. 4-10 (10 levels)
    AdventureRoof = 4,      // 5-1 .. 5-10 (10 levels, incl. 5-10 Zomboss)
    MiniGames = 5,          // All 20 Mini-Games
    PuzzleVasebreaker = 6,  // Vasebreaker 1..9 + Vasebreaker Endless (10 stages)
    PuzzleIZombie = 7,      // I, Zombie 1..9 + I, Zombie Endless (10 stages)
    Survival = 8,           // Survival Normal 5 + Hard 5 + Pool Endless (11 stages)
    Extras = 9              // Zen Gardens, Tree of Wisdom, Dave's Shop, Almanac, Hubs
};

enum class StageSubKind : int32_t {
    AdventureLevel = 0,
    DirectGameMode = 1,
    ZenGardenMain = 2,
    ZenGardenMushroom = 3,
    ZenGardenAquarium = 4,
    TreeOfWisdom = 5,
    DaveShop = 6,
    SuburbanAlmanac = 7,
    MiniGamesHub = 8,
    PuzzleHub = 9,
    SurvivalHub = 10,
    ClassicMainMenu = 11
};

struct StageEntry {
    int32_t id = -1;                 // Stable 0..N-1 index used by AppKit button/menu tags
    StageCategory category = StageCategory::AdventureDay;
    StageSubKind subKind = StageSubKind::AdventureLevel;
    const char* slug = "";           // Canonical CLI token (e.g. "1-1", "3-5", "5-10", "izombie-endless")
    const char* code = "";           // Compact badge (e.g. "1-1", "5-10", "MG-01", "VB-∞", "SV-∞")
    const char* titleZh = "";        // Clean Chinese display name
    const char* titleEn = "";        // Original 2009 GOTY English display name
    const char* subtitleZh = "";     // Mechanic tag (e.g. "传送带特殊关", "终极 Boss 战")
    int32_t rawGameMode = 0;         // Cast of GameMode enum (or -1 for non-board screens)
    int32_t adventureLevel = 0;      // 1..50 for Adventure, 0 otherwise
    bool highlighted = false;        // Prominent accent styling (e.g. 5-10 Boss, Endless)
};

class StageCatalog {
public:
    static const std::vector<StageEntry>& GetAll();
    static std::vector<const StageEntry*> GetByCategory(StageCategory category);
    static const StageEntry* FindById(int32_t id) noexcept;
    static const StageEntry* FindByQuery(std::string_view query) noexcept;

    static const char* GetCategoryTitleZh(StageCategory category) noexcept;
    static const char* GetCategoryTitleEn(StageCategory category) noexcept;

    // Safely tears down any current screen/dialog and jumps directly to `stageId`.
    // Must only be called on the main game thread when `mUpdateAppDepth <= 1`
    // (CheatManager::PollAndApply guarantees modal unwind safety automatically).
    // If `endlessFlags >= 0` and the target is Survival: Pool Endless (or Vasebreaker/I,Zombie Endless),
    // applies the requested starting flag/streak count immediately.
    static bool ExecuteJumpOnMainLoop(LawnApp* app, int32_t stageId, int32_t endlessFlags = -1);

    // Live in-place retargeting or fresh launch of Survival: Pool Endless at `targetFlags` flags
    // (`0..9998`, where 2 flags = 1 survival stage of 20 waves). If `preserveLawnIfInEndless` is true
    // and the player is already inside Survival: Pool Endless, keeps all planted defenses, sun, and
    // lawn mowers intact while recalculating waves and jumping to `targetFlags`.
    static bool ApplySurvivalEndlessFlags(LawnApp* app, int32_t targetFlags, bool preserveLawnIfInEndless);

    // Human-readable description of the active scene/stage in `app` for HUD/panel telemetry.
    static std::string DescribeCurrentLocationZh(LawnApp* app);
};

} // namespace pvz_macos

#endif // PVZ_MACOS_STAGECATALOG_H
