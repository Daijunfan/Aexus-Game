/*
 * MacMenuBridge.h — Native macOS AppKit Menu Bar Enhancement for Plants vs. Zombies
 *
 * Pure C++20 header: NEVER imports <Cocoa/Cocoa.h> and NEVER uses `using namespace Sexy;`,
 * completely preventing MacTypes.h `Rect`/`Point` ambiguity with SexyAppFramework.
 *
 * All AppKit NSMenu actions enqueue atomic commands that are safely drained on the
 * main game loop frame boundary via MacMenuBridge::PollAndSync(gLawnApp).
 */

#ifndef PVZ_MACOS_MACMENUBRIDGE_H
#define PVZ_MACOS_MACMENUBRIDGE_H

#include <cstdint>

class LawnApp;

namespace pvz_macos {

struct MenuState {
	bool allModesUnlocked = false;
	bool unlimitedSunNoCooldown = false;
	bool doubleSpeed = false;
	bool muted = false;
};

struct PendingMenuCommands {
	bool unlockAll = false;
	bool toggleUnlimitedSunNoCooldown = false;
	bool toggleDoubleSpeed = false;
	bool toggleMute = false;
	bool restoreClassicDefaults = false;
};

// Optional hook allowing FullUnlockHelper (T03) to own the authoritative full-unlock routine.
using UnlockAllCallback = void (*)(LawnApp* app);

class MacMenuBridge {
public:
	// Call BEFORE SDL_Init / MakeWindow in headless CLI modes (--self-test, --snapshot, etc.)
	// to suppress Dock icon and prevent stealing macOS foreground focus.
	static void EnterHeadlessActivationPolicy() noexcept;

	// Returns true if running in a headless/offscreen environment (PVZ_HEADLESS=1 or dummy video driver).
	static bool IsHeadlessEnvironment() noexcept;

	// Registers an external full-unlock handler (e.g. from T03 FullUnlockHelper).
	// If unset, MacMenuBridge falls back to its built-in PlayerInfo unlock routine.
	static void SetUnlockAllCallback(UnlockAllCallback callback) noexcept;

	// Low-level AppKit menu lifecycle (implemented in MacMenuBridge.mm without Sexy headers).
	static void InstallNativeMenu(const MenuState& initialState) noexcept;
	static void UninstallNativeMenu() noexcept;
	static void SyncNativeMenuState(const MenuState& state) noexcept;
	static bool ConsumePendingCommands(PendingMenuCommands& outCommands) noexcept;
	static bool IsInstalled() noexcept;

	// Programmatic triggers (thread-safe; applied on next PollAndSync tick).
	static void RequestUnlockAll() noexcept;
	static void RequestToggleUnlimitedSunNoCooldown() noexcept;
	static void RequestToggleDoubleSpeed() noexcept;
	static void RequestToggleMute() noexcept;
	static void RequestRestoreClassicDefaults() noexcept;

	// Read-only snapshot of the last synchronized menu state.
	static MenuState GetState() noexcept;

	// High-level engine integration helpers (header-only templates instantiated strictly
	// in pure C++ translation units such as LawnApp.cpp / main.cpp — never in .mm files).
	template <typename AppT>
	static void Install(AppT* app) noexcept {
		if (!app || IsHeadlessEnvironment()) {
			return;
		}
		if (!app->mWindow) {
			return;
		}

		MenuState initial{};
		initial.allModesUnlocked = DetectAllModesUnlocked(app);
		initial.unlimitedSunNoCooldown = app->mEasyPlantingCheat;
		initial.doubleSpeed = (app->mUpdateMultiplier >= 1.5);
		initial.muted = IsMenuMuteApplied() || app->IsMuted();

		InstallNativeMenu(initial);
	}

	static void Uninstall() noexcept {
		UninstallNativeMenu();
	}

	template <typename AppT>
	static void PollAndSync(AppT* app) noexcept {
		if (!app) {
			return;
		}

		PendingMenuCommands cmds{};
		if (ConsumePendingCommands(cmds)) {
			if (cmds.unlockAll) {
				PerformUnlockAll(app);
			}
			if (cmds.toggleUnlimitedSunNoCooldown) {
				const bool nextVal = !GetUnlimitedSunFlag();
				SetUnlimitedSunFlag(nextVal);
				app->mEasyPlantingCheat = nextVal;
				if (nextVal && app->mBoard != nullptr && app->mBoard->mSunMoney < 9990) {
					app->mBoard->mSunMoney = 9990;
				}
			}
			if (cmds.toggleDoubleSpeed) {
				const bool nextVal = !GetDoubleSpeedFlag();
				SetDoubleSpeedFlag(nextVal);
				app->mUpdateMultiplier = nextVal ? 2.0 : 1.0;
				app->ClearUpdateBacklog(false);
			}
			if (cmds.toggleMute) {
				ApplyMenuMuteToggle(app, !IsMenuMuteApplied());
			}
			if (cmds.restoreClassicDefaults) {
				SetUnlimitedSunFlag(false);
				app->mEasyPlantingCheat = false;

				SetDoubleSpeedFlag(false);
				app->mUpdateMultiplier = 1.0;
				app->ClearUpdateBacklog(false);

				if (IsMenuMuteApplied()) {
					ApplyMenuMuteToggle(app, false);
				}
			}
		}

		// Continuously enforce Unlimited Sun & No Cooldown when enabled so newly entered
		// boards immediately start with 9990 sun and stay topped up.
		if (GetUnlimitedSunFlag()) {
			if (!app->mEasyPlantingCheat) {
				app->mEasyPlantingCheat = true;
			}
			if (app->mBoard != nullptr && app->mBoard->mSunMoney < 9990) {
				app->mBoard->mSunMoney = 9990;
			}
		}

		// Sync menu checkmarks only when state changes (zero per-frame ObjC overhead).
		if (IsInstalled()) {
			MenuState current{};
			current.allModesUnlocked = DetectAllModesUnlocked(app);
			current.unlimitedSunNoCooldown = GetUnlimitedSunFlag();
			current.doubleSpeed = (app->mUpdateMultiplier >= 1.5);
			current.muted = IsMenuMuteApplied();
			SyncNativeMenuState(current);
		}
	}

private:
	static UnlockAllCallback GetUnlockAllCallback() noexcept;
	static bool GetUnlimitedSunFlag() noexcept;
	static void SetUnlimitedSunFlag(bool enabled) noexcept;
	static bool GetDoubleSpeedFlag() noexcept;
	static void SetDoubleSpeedFlag(bool enabled) noexcept;
	static bool IsMenuMuteApplied() noexcept;
	static void SetMenuMuteApplied(bool applied) noexcept;

	template <typename AppT>
	static void ApplyMenuMuteToggle(AppT* app, bool wantMuted) noexcept {
		if (!app) {
			return;
		}
		if (wantMuted && !IsMenuMuteApplied()) {
			app->Mute(false);
			SetMenuMuteApplied(true);
		} else if (!wantMuted && IsMenuMuteApplied()) {
			app->Unmute(false);
			SetMenuMuteApplied(false);
		}
	}

	template <typename AppT>
	static bool DetectAllModesUnlocked(AppT* app) noexcept {
		if (!app || !app->mPlayerInfo) {
			return false;
		}
		const auto* info = app->mPlayerInfo;
		return info->mFinishedAdventure >= 1 &&
			info->mHasUnlockedMinigames != 0 &&
			info->mHasUnlockedPuzzleMode != 0 &&
			info->mHasUnlockedSurvivalMode != 0;
	}

	template <typename AppT>
	static void PerformUnlockAll(AppT* app) noexcept {
		if (!app) {
			return;
		}
		if (auto cb = GetUnlockAllCallback()) {
			cb(app);
			return;
		}
		FallbackUnlockAll(app);
	}

	// Self-contained fallback unlock routine grounded in PvZ-Portable PlayerInfo.h & ConstEnums.h.
	// Used if T03 FullUnlockHelper has not registered a custom callback.
	template <typename AppT>
	static void FallbackUnlockAll(AppT* app) noexcept {
		if (!app || !app->mPlayerInfo) {
			return;
		}
		auto* info = app->mPlayerInfo;

		// Unlock Adventure (all 50 levels / Adventure 2), Minigames, Puzzle, Survival, Almanac, Store, Zen Garden.
		if (info->mFinishedAdventure < 1) {
			info->mFinishedAdventure = 1;
		}
		if (info->mLevel < 50) {
			info->mLevel = 50;
		}
		info->mHasUnlockedMinigames = 1;
		info->mHasUnlockedPuzzleMode = 1;
		info->mHasUnlockedSurvivalMode = 1;
		info->mHasNewMiniGame = 0;
		info->mHasNewScaryPotter = 0;
		info->mHasNewIZombie = 0;
		info->mHasNewSurvival = 0;

		// Ensure generous coin balance for Crazy Dave's shop (stored in units of $10).
		if (info->mCoins < 50000) {
			info->mCoins = 50000;
		}

		// Unlock all 8 upgrade plants + Imitater + key shop items & gardens.
		constexpr int kStoreUnlocks[] = {
			0,  // STORE_ITEM_PLANT_GATLINGPEA
			1,  // STORE_ITEM_PLANT_TWINSUNFLOWER
			2,  // STORE_ITEM_PLANT_GLOOMSHROOM
			3,  // STORE_ITEM_PLANT_CATTAIL
			4,  // STORE_ITEM_PLANT_WINTERMELON
			5,  // STORE_ITEM_PLANT_GOLD_MAGNET
			6,  // STORE_ITEM_PLANT_SPIKEROCK
			7,  // STORE_ITEM_PLANT_COBCANNON
			8,  // STORE_ITEM_PLANT_IMITATER
			13, // STORE_ITEM_GOLD_WATERINGCAN
			16, // STORE_ITEM_PHONOGRAPH
			17, // STORE_ITEM_GARDENING_GLOVE
			18, // STORE_ITEM_MUSHROOM_GARDEN
			19, // STORE_ITEM_WHEEL_BARROW
			20, // STORE_ITEM_STINKY_THE_SNAIL
			22, // STORE_ITEM_POOL_CLEANER
			23, // STORE_ITEM_ROOF_CLEANER
			25, // STORE_ITEM_AQUARIUM_GARDEN
			27, // STORE_ITEM_TREE_OF_WISDOM
			29, // STORE_ITEM_FIRSTAID
		};
		for (int idx : kStoreUnlocks) {
			if (idx >= 0 && idx < 80 && info->mPurchases[idx] == 0) {
				info->mPurchases[idx] = 1;
			}
		}
		// 10 seed slots (4 packet upgrades: 6 -> 10).
		if (info->mPurchases[21] < 4) {
			info->mPurchases[21] = 4; // STORE_ITEM_PACKET_UPGRADE
		}

		// Mark Minigames (1..20), Puzzle Vasebreaker/I,Zombie (51..69), Survival (1..10) accessible.
		for (int i = 0; i < 69; ++i) {
			if (info->mChallengeRecords[i] == 0) {
				info->mChallengeRecords[i] = 1;
			}
		}

		info->SaveDetails();

		// Refresh classic tombstone main menu without recreating or altering its native UI.
		if (app->mGameSelector) {
			app->mGameSelector->SyncProfile(false);
		}
	}
};

} // namespace pvz_macos

namespace pvz {
namespace macos = ::pvz_macos;
} // namespace pvz

#endif // PVZ_MACOS_MACMENUBRIDGE_H
