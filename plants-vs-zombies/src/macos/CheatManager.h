/*
 * CheatManager.h — Zero-Restart Live Cheat Engine & Modal-Safe Stage Dispatcher
 *
 * Pure C++20 header: NEVER imports <Cocoa/Cocoa.h>, NEVER includes Sexy/Lawn headers,
 * and NEVER uses `using namespace Sexy;`. Safe to include from both Objective-C++ (.mm)
 * and C++20 engine files (.cpp).
 */

#ifndef PVZ_MACOS_CHEATMANAGER_H
#define PVZ_MACOS_CHEATMANAGER_H

#include <cstdint>
#include <string>
#include <string_view>

class LawnApp;

namespace pvz_macos {

struct CheatState {
    bool infiniteCoins = false;          // Lock $999,990 + zero store deduction + full shop pages
    bool infiniteGardenSupplies = false; // x99 Fertilizer/BugSpray/Chocolate/TreeFood + Awake Stinky
    bool infiniteSun = false;            // Lock 9990 Sun + zero sun deduction
    bool noCooldown = false;             // Instant seed packet refresh
    bool autoCollect = false;            // Auto-collect field Sun, Coins, Diamonds, Chocolates & Sprouts
    bool plantInvincible = false;        // Zero bite/squish/explosion/bungee/projectile damage
    bool zombieOneHitKill = false;       // 1-hit kill through flying/shield/helm/Gargantuar/Zomboss
    bool purpleDirectPlant = false;      // Plant all 8 purple upgrade cards without base plants
    int32_t speedMultiplier = 1;         // 1, 2, or 3 (1x / 2x / 3x live tick rate)

    bool AnyActive() const noexcept {
        return infiniteCoins || infiniteGardenSupplies || infiniteSun || noCooldown ||
               autoCollect || plantInvincible || zombieOneHitKill || purpleDirectPlant ||
               speedMultiplier > 1;
    }
};

struct LiveTelemetry {
    CheatState cheats{};
    bool allModesUnlocked = false;
    bool muted = false;
    int32_t coinsUnits = 0;        // 1 unit = $10 (99999 = $999,990)
    int32_t sunMoney = 0;
    int32_t fertilizerCount = 0;
    int32_t bugSprayCount = 0;
    int32_t chocolateCount = 0;
    int32_t treeFoodCount = 0;
    int32_t treeHeight = 0;
    int32_t diamondsGranted = 0;
    bool inPoolEndless = false;
    int32_t endlessFlags = 0;
    int32_t currentWave = 0;
    int32_t totalWaves = 0;
    char currentLocationZh[128] = "标题加载画面";
};

enum class CheatToggleId : int32_t {
    InfiniteCoins = 0,
    InfiniteGardenSupplies = 1,
    InfiniteSun = 2,
    NoCooldown = 3,
    AutoCollect = 4,
    PlantInvincible = 5,
    ZombieOneHitKill = 6,
    PurpleDirectPlant = 7
};

class CheatManager {
public:
    // Fast lock-free queries called inside hot engine hooks (Plant/Zombie/Board/Coin/SeedPacket/Store/ZenGarden)
    static bool IsInfiniteCoins() noexcept;
    static bool IsInfiniteGardenSupplies() noexcept;
    static bool IsInfiniteSun() noexcept;
    static bool IsNoCooldown() noexcept;
    static bool IsAutoCollect() noexcept;
    static bool IsPlantInvincible() noexcept;
    static bool IsZombieOneHitKill() noexcept;
    static bool IsPurpleDirectPlant() noexcept;
    static int32_t GetGameSpeedMultiplier() noexcept;

    static CheatState GetState() noexcept;
    static LiveTelemetry GetTelemetry() noexcept;

    // Thread-safe UI/Menu/Panel requests (drained cleanly at the start of LawnApp::UpdateFrames)
    static void RequestToggle(CheatToggleId id) noexcept;
    static void RequestSetCheat(CheatToggleId id, bool enabled) noexcept;
    static void RequestEnableAllFunCheats() noexcept;
    static void RequestRestoreClassicBalance() noexcept;
    static void RequestSetGameSpeed(int32_t multiplier1To3) noexcept;
    static void RequestGrantDiamonds(int32_t count = 999) noexcept;
    static void RequestUnlockAllModes() noexcept;
    static void RequestStageJump(int32_t stageId, int32_t endlessFlags = -1) noexcept;
    static void RequestEndlessFlagsJump(int32_t targetFlags, bool preserveLawnIfInEndless = true) noexcept;

    // Synchronous main-thread mutators (used by PollAndApply and headless CLI tests)
    static void SetCheatImmediate(LawnApp* app, CheatToggleId id, bool enabled);
    static void SetGameSpeedImmediate(LawnApp* app, int32_t multiplier1To3);
    static void GrantDiamondsImmediate(LawnApp* app, int32_t count = 999);
    static void EnableAllFunCheatsImmediate(LawnApp* app);
    static void RestoreClassicBalanceImmediate(LawnApp* app);
    static bool ApplyCheatCsvSpec(LawnApp* app, std::string_view csvSpec);

    // Called once per frame at the top of LawnApp::UpdateFrames()
    static void PollAndApply(LawnApp* app);
};

} // namespace pvz_macos

#endif // PVZ_MACOS_CHEATMANAGER_H
