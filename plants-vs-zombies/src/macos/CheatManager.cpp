/*
 * CheatManager.cpp — Zero-Restart Live Cheat Engine & Modal-Safe Stage Dispatcher
 */

#include "CheatManager.h"
#include "FullUnlockHelper.h"
#include "MacMenuBridge.h"
#include "StageCatalog.h"

#include "ConstEnums.h"
#include "GameConstants.h"
#include "LawnApp.h"
#include "Resources.h"
#include "Lawn/Board.h"
#include "Lawn/Coin.h"
#include "Lawn/SeedPacket.h"
#include "Lawn/ZenGarden.h"
#include "Lawn/System/PlayerInfo.h"
#include "Lawn/Widget/SeedChooserScreen.h"
#include "Lawn/Widget/StoreScreen.h"
#include "SexyAppFramework/widget/Dialog.h"

#include <algorithm>
#include <atomic>
#include <cctype>
#include <cstring>
#include <mutex>

namespace pvz_macos {

namespace {

std::atomic<bool> gInfiniteCoins{false};
std::atomic<bool> gInfiniteGardenSupplies{false};
std::atomic<bool> gInfiniteSun{false};
std::atomic<bool> gNoCooldown{false};
std::atomic<bool> gAutoCollect{false};
std::atomic<bool> gPlantInvincible{false};
std::atomic<bool> gZombieOneHitKill{false};
std::atomic<bool> gPurpleDirectPlant{false};
std::atomic<int32_t> gSpeedMultiplier{1};
std::atomic<int32_t> gDiamondsGrantedTotal{0};

struct SavedGardenCounts {
    bool active = false;
    uint32_t fertilizer = 0;
    uint32_t bugSpray = 0;
    uint32_t chocolate = 0;
    uint32_t treeFood = 0;
};

SavedGardenCounts gSavedGardenCounts{};

struct QueuedCommands {
    bool hasCheatMask = false;
    uint32_t setMask = 0;
    uint32_t setValues = 0;
    uint32_t toggleMask = 0;
    bool enableAllFun = false;
    bool restoreClassic = false;
    int32_t requestedSpeed = 0;         // 0 = unchanged, 1..3 = set
    int32_t pendingDiamondGrant = 0;    // >0 = grant N diamonds
    bool unlockAll = false;

    bool hasStageJump = false;
    int32_t stageId = -1;
    int32_t stageEndlessFlags = -1;

    bool hasEndlessFlagsJump = false;
    int32_t endlessTargetFlags = 0;
    bool endlessPreserveLawn = true;
};

std::mutex gQueueMutex;
QueuedCommands gQueue{};
LiveTelemetry gLastTelemetry{};
std::mutex gTelemetryMutex;

std::string NormalizeTokenAscii(std::string_view sv) {
    std::string out;
    out.reserve(sv.size());
    for (unsigned char ch : sv) {
        if (ch == ' ' || ch == '_' || ch == '-') {
            if (!out.empty() && out.back() != '-') {
                out.push_back('-');
            }
        } else {
            out.push_back(static_cast<char>(std::tolower(ch)));
        }
    }
    while (!out.empty() && out.back() == '-') {
        out.pop_back();
    }
    return out;
}

void EnforceGardenSuppliesNow(LawnApp* app, PlayerInfo* player) {
    if (!app || !player) {
        return;
    }
    // Unlock essential Zen Garden & Tree of Wisdom tools so the player can use every item right away
    const StoreItem tools[] = {
        StoreItem::STORE_ITEM_GOLD_WATERINGCAN,
        StoreItem::STORE_ITEM_PHONOGRAPH,
        StoreItem::STORE_ITEM_GARDENING_GLOVE,
        StoreItem::STORE_ITEM_MUSHROOM_GARDEN,
        StoreItem::STORE_ITEM_WHEEL_BARROW,
        StoreItem::STORE_ITEM_AQUARIUM_GARDEN,
        StoreItem::STORE_ITEM_TREE_OF_WISDOM
    };
    for (StoreItem item : tools) {
        if (player->mPurchases[item] == 0) {
            player->mPurchases[item] = 1;
        }
    }

    const int treeIdx = static_cast<int>(GameMode::GAMEMODE_TREE_OF_WISDOM) -
                        static_cast<int>(GameMode::GAMEMODE_SURVIVAL_NORMAL_STAGE_1);
    if (treeIdx >= 0 && treeIdx < 100 && player->mChallengeRecords[treeIdx] == 0) {
        player->mChallengeRecords[treeIdx] = 1;
    }

    const uint32_t nowSec = std::max<uint32_t>(1u, static_cast<uint32_t>(app->GetNowTime()));
    player->mPurchases[StoreItem::STORE_ITEM_STINKY_THE_SNAIL] = nowSec;
    player->mLastStinkyChocolateTime = nowSec;

    constexpr uint32_t kInfiniteConsumableVal = static_cast<uint32_t>(PURCHASE_COUNT_OFFSET + 99);
    player->mPurchases[StoreItem::STORE_ITEM_FERTILIZER] = kInfiniteConsumableVal;
    player->mPurchases[StoreItem::STORE_ITEM_BUG_SPRAY] = kInfiniteConsumableVal;
    player->mPurchases[StoreItem::STORE_ITEM_CHOCOLATE] = kInfiniteConsumableVal;
    player->mPurchases[StoreItem::STORE_ITEM_TREE_FOOD] = kInfiniteConsumableVal;

    // If currently inside Zen Garden Greenhouse and Stinky wasn't spawned yet, spawn him live!
    if (app->mBoard != nullptr &&
        app->mGameMode == GameMode::GAMEMODE_CHALLENGE_ZEN_GARDEN &&
        app->mZenGarden != nullptr &&
        app->mZenGarden->mGardenType == GardenType::GARDEN_MAIN &&
        app->mZenGarden->GetStinky() == nullptr) {
        app->mZenGarden->AddStinky();
    }
}

void RestoreGardenSuppliesOnDisable(PlayerInfo* player) {
    if (!player || !gSavedGardenCounts.active) {
        return;
    }
    auto restoreSlot = [](uint32_t saved, uint32_t fallbackCount, uint32_t maxCount) -> uint32_t {
        if (saved >= static_cast<uint32_t>(PURCHASE_COUNT_OFFSET)) {
            return std::clamp(saved,
                              static_cast<uint32_t>(PURCHASE_COUNT_OFFSET),
                              static_cast<uint32_t>(PURCHASE_COUNT_OFFSET) + maxCount);
        }
        return static_cast<uint32_t>(PURCHASE_COUNT_OFFSET) + fallbackCount;
    };
    player->mPurchases[StoreItem::STORE_ITEM_FERTILIZER] = restoreSlot(gSavedGardenCounts.fertilizer, 10u, 20u);
    player->mPurchases[StoreItem::STORE_ITEM_BUG_SPRAY]  = restoreSlot(gSavedGardenCounts.bugSpray, 10u, 20u);
    player->mPurchases[StoreItem::STORE_ITEM_CHOCOLATE]  = restoreSlot(gSavedGardenCounts.chocolate, 5u, 10u);
    player->mPurchases[StoreItem::STORE_ITEM_TREE_FOOD]  = restoreSlot(gSavedGardenCounts.treeFood, 5u, 10u);
    gSavedGardenCounts.active = false;
}

void UpdateTelemetrySnapshot(LawnApp* app) {
    LiveTelemetry snap{};
    snap.cheats = CheatManager::GetState();
    snap.diamondsGranted = gDiamondsGrantedTotal.load(std::memory_order_relaxed);
    snap.muted = MacMenuBridge::GetState().muted || (app && app->IsMuted());

    if (app) {
        if (PlayerInfo* p = app->mPlayerInfo) {
            snap.allModesUnlocked = app->HasFinishedAdventure() &&
                                    app->GetNumTrophies(ChallengePage::CHALLENGE_PAGE_SURVIVAL) >= 10;
            snap.coinsUnits = p->mCoins;
            const auto decodeSupply = [](uint32_t raw) -> int32_t {
                return raw >= static_cast<uint32_t>(PURCHASE_COUNT_OFFSET)
                    ? static_cast<int32_t>(raw - static_cast<uint32_t>(PURCHASE_COUNT_OFFSET))
                    : 0;
            };
            snap.fertilizerCount = decodeSupply(p->mPurchases[StoreItem::STORE_ITEM_FERTILIZER]);
            snap.bugSprayCount   = decodeSupply(p->mPurchases[StoreItem::STORE_ITEM_BUG_SPRAY]);
            snap.chocolateCount  = decodeSupply(p->mPurchases[StoreItem::STORE_ITEM_CHOCOLATE]);
            snap.treeFoodCount   = decodeSupply(p->mPurchases[StoreItem::STORE_ITEM_TREE_FOOD]);
            const int treeIdx = static_cast<int>(GameMode::GAMEMODE_TREE_OF_WISDOM) -
                                static_cast<int>(GameMode::GAMEMODE_SURVIVAL_NORMAL_STAGE_1);
            if (treeIdx >= 0 && treeIdx < 100) {
                snap.treeHeight = static_cast<int32_t>(p->mChallengeRecords[treeIdx]);
            }
        }
        if (Board* b = app->mBoard) {
            snap.sunMoney = b->mSunMoney;
            snap.currentWave = b->mCurrentWave;
            snap.totalWaves = b->mNumWaves;
            if (app->mGameMode == GameMode::GAMEMODE_SURVIVAL_ENDLESS_STAGE_3) {
                snap.inPoolEndless = true;
                snap.endlessFlags = b->GetSurvivalFlagsCompleted();
            }
        }
        const std::string loc = StageCatalog::DescribeCurrentLocationZh(app);
        std::snprintf(snap.currentLocationZh, sizeof(snap.currentLocationZh), "%s", loc.c_str());
    }

    std::lock_guard<std::mutex> lk(gTelemetryMutex);
    gLastTelemetry = snap;
}

} // namespace

bool CheatManager::IsInfiniteCoins() noexcept {
    return gInfiniteCoins.load(std::memory_order_relaxed);
}

bool CheatManager::IsInfiniteGardenSupplies() noexcept {
    return gInfiniteGardenSupplies.load(std::memory_order_relaxed);
}

bool CheatManager::IsInfiniteSun() noexcept {
    return gInfiniteSun.load(std::memory_order_relaxed);
}

bool CheatManager::IsNoCooldown() noexcept {
    return gNoCooldown.load(std::memory_order_relaxed);
}

bool CheatManager::IsAutoCollect() noexcept {
    return gAutoCollect.load(std::memory_order_relaxed);
}

bool CheatManager::IsPlantInvincible() noexcept {
    return gPlantInvincible.load(std::memory_order_relaxed);
}

bool CheatManager::IsZombieOneHitKill() noexcept {
    return gZombieOneHitKill.load(std::memory_order_relaxed);
}

bool CheatManager::IsPurpleDirectPlant() noexcept {
    return gPurpleDirectPlant.load(std::memory_order_relaxed);
}

int32_t CheatManager::GetGameSpeedMultiplier() noexcept {
    return std::clamp(gSpeedMultiplier.load(std::memory_order_relaxed), 1, 3);
}

CheatState CheatManager::GetState() noexcept {
    CheatState s{};
    s.infiniteCoins          = IsInfiniteCoins();
    s.infiniteGardenSupplies = IsInfiniteGardenSupplies();
    s.infiniteSun            = IsInfiniteSun();
    s.noCooldown             = IsNoCooldown();
    s.autoCollect            = IsAutoCollect();
    s.plantInvincible        = IsPlantInvincible();
    s.zombieOneHitKill       = IsZombieOneHitKill();
    s.purpleDirectPlant      = IsPurpleDirectPlant();
    s.speedMultiplier        = GetGameSpeedMultiplier();
    return s;
}

LiveTelemetry CheatManager::GetTelemetry() noexcept {
    std::lock_guard<std::mutex> lk(gTelemetryMutex);
    return gLastTelemetry;
}

void CheatManager::RequestToggle(CheatToggleId id) noexcept {
    std::lock_guard<std::mutex> lk(gQueueMutex);
    gQueue.hasCheatMask = true;
    gQueue.toggleMask |= (1u << static_cast<uint32_t>(id));
}

void CheatManager::RequestSetCheat(CheatToggleId id, bool enabled) noexcept {
    std::lock_guard<std::mutex> lk(gQueueMutex);
    const uint32_t bit = (1u << static_cast<uint32_t>(id));
    gQueue.hasCheatMask = true;
    gQueue.toggleMask &= ~bit;
    gQueue.setMask |= bit;
    if (enabled) {
        gQueue.setValues |= bit;
    } else {
        gQueue.setValues &= ~bit;
    }
}

void CheatManager::RequestEnableAllFunCheats() noexcept {
    std::lock_guard<std::mutex> lk(gQueueMutex);
    gQueue.enableAllFun = true;
    gQueue.restoreClassic = false;
}

void CheatManager::RequestRestoreClassicBalance() noexcept {
    std::lock_guard<std::mutex> lk(gQueueMutex);
    gQueue.restoreClassic = true;
    gQueue.enableAllFun = false;
    gQueue.setMask = 0;
    gQueue.toggleMask = 0;
}

void CheatManager::RequestSetGameSpeed(int32_t multiplier1To3) noexcept {
    std::lock_guard<std::mutex> lk(gQueueMutex);
    gQueue.requestedSpeed = std::clamp(multiplier1To3, 1, 3);
}

void CheatManager::RequestGrantDiamonds(int32_t count) noexcept {
    std::lock_guard<std::mutex> lk(gQueueMutex);
    gQueue.pendingDiamondGrant += std::clamp(count, 1, 9999);
}

void CheatManager::RequestUnlockAllModes() noexcept {
    std::lock_guard<std::mutex> lk(gQueueMutex);
    gQueue.unlockAll = true;
}

void CheatManager::RequestStageJump(int32_t stageId, int32_t endlessFlags) noexcept {
    std::lock_guard<std::mutex> lk(gQueueMutex);
    gQueue.hasStageJump = true;
    gQueue.stageId = stageId;
    gQueue.stageEndlessFlags = endlessFlags;
}

void CheatManager::RequestEndlessFlagsJump(int32_t targetFlags, bool preserveLawnIfInEndless) noexcept {
    std::lock_guard<std::mutex> lk(gQueueMutex);
    gQueue.hasEndlessFlagsJump = true;
    gQueue.endlessTargetFlags = std::clamp(targetFlags, 0, 9998);
    gQueue.endlessPreserveLawn = preserveLawnIfInEndless;
}

void CheatManager::SetCheatImmediate(LawnApp* app, CheatToggleId id, bool enabled) {
    PlayerInfo* player = app ? FullUnlockHelper::Instance().EnsureActiveProfile(app) : nullptr;

    switch (id) {
    case CheatToggleId::InfiniteCoins:
        gInfiniteCoins.store(enabled, std::memory_order_release);
        if (enabled && player) {
            player->mCoins = 99999; // $999,990
        }
        if (app) {
            if (StoreScreen* store = static_cast<StoreScreen*>(app->GetDialog(Dialogs::DIALOG_STORE))) {
                store->mEasyBuyingCheat = enabled;
            }
        }
        break;

    case CheatToggleId::InfiniteGardenSupplies:
        if (enabled && !gInfiniteGardenSupplies.load(std::memory_order_relaxed) && player && !gSavedGardenCounts.active) {
            gSavedGardenCounts.active     = true;
            gSavedGardenCounts.fertilizer = player->mPurchases[StoreItem::STORE_ITEM_FERTILIZER];
            gSavedGardenCounts.bugSpray   = player->mPurchases[StoreItem::STORE_ITEM_BUG_SPRAY];
            gSavedGardenCounts.chocolate  = player->mPurchases[StoreItem::STORE_ITEM_CHOCOLATE];
            gSavedGardenCounts.treeFood   = player->mPurchases[StoreItem::STORE_ITEM_TREE_FOOD];
        }
        gInfiniteGardenSupplies.store(enabled, std::memory_order_release);
        if (enabled) {
            EnforceGardenSuppliesNow(app, player);
        } else {
            RestoreGardenSuppliesOnDisable(player);
        }
        break;

    case CheatToggleId::InfiniteSun:
        gInfiniteSun.store(enabled, std::memory_order_release);
        if (enabled && app && app->mBoard) {
            const int targetSun = app->IsSlotMachineLevel() ? 1950 : 9990;
            app->mBoard->mSunMoney = std::max(app->mBoard->mSunMoney, targetSun);
        }
        break;

    case CheatToggleId::NoCooldown:
        gNoCooldown.store(enabled, std::memory_order_release);
        if (enabled && app && app->mBoard && app->mBoard->mSeedBank) {
            app->mBoard->mSeedBank->RefreshAllPackets();
        }
        break;

    case CheatToggleId::AutoCollect:
        gAutoCollect.store(enabled, std::memory_order_release);
        break;

    case CheatToggleId::PlantInvincible:
        gPlantInvincible.store(enabled, std::memory_order_release);
        break;

    case CheatToggleId::ZombieOneHitKill:
        gZombieOneHitKill.store(enabled, std::memory_order_release);
        break;

    case CheatToggleId::PurpleDirectPlant:
        gPurpleDirectPlant.store(enabled, std::memory_order_release);
        if (app && app->mSeedChooserScreen) {
            app->mSeedChooserScreen->UpdateAfterPurchase();
        }
        break;
    }

    if (app) {
        // Always keep engine's conflated mEasyPlantingCheat off so sun, cooldown, and purple-plant toggles stay independent!
        app->mEasyPlantingCheat = false;
        UpdateTelemetrySnapshot(app);
    }
}

void CheatManager::SetGameSpeedImmediate(LawnApp* app, int32_t multiplier1To3) {
    const int32_t clamped = std::clamp(multiplier1To3, 1, 3);
    gSpeedMultiplier.store(clamped, std::memory_order_release);
    if (app) {
        app->mUpdateMultiplier = 1.0;
        app->ClearUpdateBacklog(false);
        UpdateTelemetrySnapshot(app);
    }
}

void CheatManager::GrantDiamondsImmediate(LawnApp* app, int32_t count) {
    if (!app || count <= 0) {
        return;
    }
    const int32_t clampedCount = std::clamp(count, 1, 9999);
    PlayerInfo* player = FullUnlockHelper::Instance().EnsureActiveProfile(app);
    if (player) {
        // 1 Diamond = 100 coin units ($1,000); 999 Diamonds tops wallet straight to max $999,990 (99,999 units)
        const int64_t bonusUnits = (clampedCount >= 999) ? 99999LL : (static_cast<int64_t>(clampedCount) * 100LL);
        const int64_t nextCoins = static_cast<int64_t>(player->mCoins) + bonusUnits;
        player->mCoins = static_cast<int32_t>(std::clamp<int64_t>(nextCoins, 0, 99999));
        app->WriteCurrentUserConfig();
    }

    gDiamondsGrantedTotal.fetch_add(clampedCount, std::memory_order_relaxed);

    if (Board* board = app->mBoard) {
        board->mDiamondsCollected += clampedCount;
        board->mCoinsCollected += clampedCount * 100;

        // Spawn celebratory sparkling Reanim diamonds on active playfields without obstructing UI
        if (app->mGameScene == GameScenes::SCENE_PLAYING) {
            const int visualGems = std::min<int>(clampedCount, 8);
            for (int i = 0; i < visualGems; ++i) {
                const int px = 180 + (i * 64) % 480;
                const int py = 140 + ((i % 4) * 75);
                Coin* gem = board->AddCoin(px, py, CoinType::COIN_DIAMOND, CoinMotion::COIN_MOTION_COIN);
                if (gem && IsAutoCollect()) {
                    gem->Collect();
                }
            }
            app->PlaySample(Sexy::SOUND_DIAMOND);
        }
    }

    UpdateTelemetrySnapshot(app);
}

void CheatManager::EnableAllFunCheatsImmediate(LawnApp* app) {
    SetCheatImmediate(app, CheatToggleId::InfiniteCoins, true);
    SetCheatImmediate(app, CheatToggleId::InfiniteGardenSupplies, true);
    SetCheatImmediate(app, CheatToggleId::InfiniteSun, true);
    SetCheatImmediate(app, CheatToggleId::NoCooldown, true);
    SetCheatImmediate(app, CheatToggleId::AutoCollect, true);
    SetCheatImmediate(app, CheatToggleId::PlantInvincible, true);
    SetCheatImmediate(app, CheatToggleId::ZombieOneHitKill, true);
    SetCheatImmediate(app, CheatToggleId::PurpleDirectPlant, true);
}

void CheatManager::RestoreClassicBalanceImmediate(LawnApp* app) {
    SetCheatImmediate(app, CheatToggleId::InfiniteCoins, false);
    SetCheatImmediate(app, CheatToggleId::InfiniteGardenSupplies, false);
    SetCheatImmediate(app, CheatToggleId::InfiniteSun, false);
    SetCheatImmediate(app, CheatToggleId::NoCooldown, false);
    SetCheatImmediate(app, CheatToggleId::AutoCollect, false);
    SetCheatImmediate(app, CheatToggleId::PlantInvincible, false);
    SetCheatImmediate(app, CheatToggleId::ZombieOneHitKill, false);
    SetCheatImmediate(app, CheatToggleId::PurpleDirectPlant, false);
    SetGameSpeedImmediate(app, 1);
}

bool CheatManager::ApplyCheatCsvSpec(LawnApp* app, std::string_view csvSpec) {
    if (csvSpec.empty()) {
        return true;
    }

    size_t start = 0;
    bool allRecognized = true;
    while (start <= csvSpec.size()) {
        const size_t comma = csvSpec.find(',', start);
        const std::string_view raw = (comma == std::string_view::npos)
            ? csvSpec.substr(start)
            : csvSpec.substr(start, comma - start);
        const std::string tok = NormalizeTokenAscii(raw);

        if (!tok.empty()) {
            if (tok == "all") {
                EnableAllFunCheatsImmediate(app);
            } else if (tok == "none" || tok == "off" || tok == "classic" || tok == "reset") {
                RestoreClassicBalanceImmediate(app);
            } else if (tok == "coins" || tok == "infinite-coins") {
                SetCheatImmediate(app, CheatToggleId::InfiniteCoins, true);
            } else if (tok == "diamonds" || tok == "999-diamonds") {
                GrantDiamondsImmediate(app, 999);
            } else if (tok == "garden" || tok == "garden-supplies" || tok == "infinite-garden") {
                SetCheatImmediate(app, CheatToggleId::InfiniteGardenSupplies, true);
            } else if (tok == "sun" || tok == "infinite-sun") {
                SetCheatImmediate(app, CheatToggleId::InfiniteSun, true);
            } else if (tok == "no-cooldown" || tok == "nocooldown" || tok == "cooldown") {
                SetCheatImmediate(app, CheatToggleId::NoCooldown, true);
            } else if (tok == "auto-collect" || tok == "autocollect") {
                SetCheatImmediate(app, CheatToggleId::AutoCollect, true);
            } else if (tok == "invincible" || tok == "plant-invincible" || tok == "god") {
                SetCheatImmediate(app, CheatToggleId::PlantInvincible, true);
            } else if (tok == "one-hit-kill" || tok == "ohk" || tok == "instakill") {
                SetCheatImmediate(app, CheatToggleId::ZombieOneHitKill, true);
            } else if (tok == "purple" || tok == "purple-direct" || tok == "upgrade-direct") {
                SetCheatImmediate(app, CheatToggleId::PurpleDirectPlant, true);
            } else if (tok == "1x" || tok == "speed-1x") {
                SetGameSpeedImmediate(app, 1);
            } else if (tok == "2x" || tok == "speed-2x") {
                SetGameSpeedImmediate(app, 2);
            } else if (tok == "3x" || tok == "speed-3x") {
                SetGameSpeedImmediate(app, 3);
            } else {
                allRecognized = false;
            }
        }

        if (comma == std::string_view::npos) {
            break;
        }
        start = comma + 1;
    }

    return allRecognized;
}

void CheatManager::PollAndApply(LawnApp* app) {
    if (!app) {
        return;
    }

    QueuedCommands local{};
    bool deferStageNavigation = false;
    {
        std::lock_guard<std::mutex> lk(gQueueMutex);
        local = gQueue;

        // Clear non-navigation commands immediately
        gQueue.hasCheatMask = false;
        gQueue.setMask = 0;
        gQueue.setValues = 0;
        gQueue.toggleMask = 0;
        gQueue.enableAllFun = false;
        gQueue.restoreClassic = false;
        gQueue.requestedSpeed = 0;
        gQueue.pendingDiamondGrant = 0;
        gQueue.unlockAll = false;

        // Loading & modal stack safety: never tear down screens while LoadingThreadProc is still running
        // or while inside a nested Dialog::WaitForResult loop (mUpdateAppDepth > 1)!
        if ((local.hasStageJump || local.hasEndlessFlagsJump) &&
            (!app->mLoadingThreadCompleted || app->mUpdateAppDepth > 1)) {
            deferStageNavigation = app->mLoadingThreadCompleted && (app->mUpdateAppDepth > 1);
            local.hasStageJump = false;
            local.hasEndlessFlagsJump = false;
        } else {
            gQueue.hasStageJump = false;
            gQueue.stageId = -1;
            gQueue.stageEndlessFlags = -1;
            gQueue.hasEndlessFlagsJump = false;
        }
    }

    if (deferStageNavigation) {
        // Cancel open modal dialogs so WaitForResult unwinds on this tick cleanly
        for (int id = 0; id < static_cast<int>(Dialogs::NUM_DIALOGS); ++id) {
            if (Sexy::Dialog* dlg = app->GetDialog(id)) {
                dlg->mResult = Sexy::Dialog::ID_CANCEL;
                app->KillDialog(id);
            }
        }
    }

    if (local.unlockAll) {
        UnlockOptions opts;
        opts.persistToDisk = true;
        FullUnlockHelper::Instance().UnlockAll(app, opts);
    }

    if (local.restoreClassic) {
        RestoreClassicBalanceImmediate(app);
    } else if (local.enableAllFun) {
        EnableAllFunCheatsImmediate(app);
    }

    if (local.hasCheatMask) {
        for (int i = 0; i <= static_cast<int>(CheatToggleId::PurpleDirectPlant); ++i) {
            const uint32_t bit = (1u << static_cast<uint32_t>(i));
            const auto cid = static_cast<CheatToggleId>(i);
            if (local.setMask & bit) {
                SetCheatImmediate(app, cid, (local.setValues & bit) != 0);
            } else if (local.toggleMask & bit) {
                bool cur = false;
                switch (cid) {
                case CheatToggleId::InfiniteCoins:          cur = IsInfiniteCoins(); break;
                case CheatToggleId::InfiniteGardenSupplies: cur = IsInfiniteGardenSupplies(); break;
                case CheatToggleId::InfiniteSun:            cur = IsInfiniteSun(); break;
                case CheatToggleId::NoCooldown:             cur = IsNoCooldown(); break;
                case CheatToggleId::AutoCollect:            cur = IsAutoCollect(); break;
                case CheatToggleId::PlantInvincible:        cur = IsPlantInvincible(); break;
                case CheatToggleId::ZombieOneHitKill:       cur = IsZombieOneHitKill(); break;
                case CheatToggleId::PurpleDirectPlant:      cur = IsPurpleDirectPlant(); break;
                }
                SetCheatImmediate(app, cid, !cur);
            }
        }
    }

    if (local.requestedSpeed >= 1 && local.requestedSpeed <= 3) {
        SetGameSpeedImmediate(app, local.requestedSpeed);
    }

    if (local.pendingDiamondGrant > 0) {
        GrantDiamondsImmediate(app, local.pendingDiamondGrant);
    }

    if (local.hasStageJump && local.stageId >= 0) {
        StageCatalog::ExecuteJumpOnMainLoop(app, local.stageId, local.stageEndlessFlags);
    }

    if (local.hasEndlessFlagsJump) {
        StageCatalog::ApplySurvivalEndlessFlags(app, local.endlessTargetFlags, local.endlessPreserveLawn);
    }

    // Continuous per-frame live enforcement (zero restart required!)
    app->mEasyPlantingCheat = false;

    if (PlayerInfo* player = app->mPlayerInfo) {
        if (IsInfiniteCoins()) {
            player->mCoins = 99999; // $999,990
        }
        if (IsInfiniteGardenSupplies()) {
            EnforceGardenSuppliesNow(app, player);
        }
    }

    if (StoreScreen* store = static_cast<StoreScreen*>(app->GetDialog(Dialogs::DIALOG_STORE))) {
        store->mEasyBuyingCheat = IsInfiniteCoins();
        if (app->mUpdateAppDepth <= 1 && store->mResult != 0x7FFFFFFF) {
            const bool goToTree = store->mGoToTreeNow;
            app->KillStoreScreen();
            if (goToTree) {
                app->KillGameSelector();
                app->PreNewGame(GameMode::GAMEMODE_TREE_OF_WISDOM, false);
            } else if (app->mGameSelector != nullptr && app->mMusic != nullptr) {
                app->mMusic->MakeSureMusicIsPlaying(MusicTune::MUSIC_TUNE_TITLE_CRAZY_DAVE_MAIN_THEME);
            }
        }
    }

    if (Board* board = app->mBoard) {
        if (IsInfiniteSun()) {
            if (app->IsSlotMachineLevel()) {
                if (board->mSunMoney < 1950) {
                    board->mSunMoney = 1950;
                }
            } else {
                board->mSunMoney = 9990;
            }
        }
        if (IsNoCooldown() && board->mSeedBank) {
            board->mSeedBank->RefreshAllPackets();
        }
    }

    UpdateTelemetrySnapshot(app);
}

} // namespace pvz_macos
