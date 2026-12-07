#ifndef PVZ_MACOS_FULL_UNLOCK_HELPER_H
#define PVZ_MACOS_FULL_UNLOCK_HELPER_H

#include "ConstEnums.h"
#include "Lawn/System/PlayerInfo.h"

#include <cstdint>
#include <optional>
#include <string>
#include <string_view>

class LawnApp;

namespace pvz_macos
{

enum class DirectTargetKind : int32_t
{
	Invalid = 0,
	MainMenu,
	Adventure,
	MiniGamesScreen,
	PuzzleScreen,
	SurvivalScreen,
	LimboScreen,
	SpecificGameMode,
	ZenGarden,
	TreeOfWisdom,
	AlmanacIndex,
	AlmanacPlants,
	AlmanacZombies,
	Shop
};

struct DirectTarget
{
	DirectTargetKind kind = DirectTargetKind::Invalid;
	GameMode gameMode = GameMode::GAMEMODE_ADVENTURE;
	int adventureLevel = 1; // 1..50 (used when kind == Adventure)
	GardenType zenGardenType = GardenType::GARDEN_MAIN;
};

struct UnlockOptions
{
	// Minimum coin count in PlayerInfo::mCoins units (1 unit = $10; 50000 = $500,000, max 99999).
	int32_t minCoins = 50000;
	// If > 0, sets PlayerInfo::mLevel to clamp(adventureLevel, 1, 50). If 0, keeps current valid level.
	int32_t adventureLevel = 0;
	// Populate 3 starter adult plants (Main / Mushroom / Aquarium) when Zen Garden is completely empty.
	bool seedZenGardenIfEmpty = true;
	// Persist mutated PlayerInfo to userdata/user<id>.dat (set false for ephemeral headless runs).
	bool persistToDisk = true;
	// Unlock Limbo Page button if ChallengeScreen is open.
	bool unlockLimboPage = false;
};

struct UnlockAuditSummary
{
	bool hasProfile = false;
	bool adventureFinished = false;
	int32_t adventureLevel = 0;
	int32_t unlockedSeedsCount = 0;       // expected 49 when fully unlocked
	int32_t miniGamesUnlocked = 0;        // expected 20
	int32_t vasebreakerLevelsCleared = 0; // expected 9 (unlocks Endless)
	int32_t iZombieLevelsCleared = 0;     // expected 9 (unlocks Endless)
	int32_t survivalTrophies = 0;         // expected 10 (5 normal + 5 hard -> unlocks Pool Endless)
	bool almanacAvailable = false;
	bool storeAvailable = false;
	bool zenGardenAvailable = false;
	bool treeOfWisdomAvailable = false;
	int32_t seedSlots = 6;                // expected 10 (6 + 4 upgrades)
	int32_t coins = 0;
};

class FullUnlockHelper
{
public:
	static FullUnlockHelper& Instance();

	// Ensures app->mPlayerInfo is non-null by selecting an existing profile or creating a default one.
	// Returns the active PlayerInfo pointer (nullptr only if app or mProfileMgr is null).
	static PlayerInfo* EnsureActiveProfile(LawnApp* app, std::string_view defaultName = "Player");

	// Unlocks Adventure (50 levels), 20 Mini-Games, 18 Puzzle levels + 2 Endless,
	// 10 Survival stages + Pool Endless, Zen Garden + Tree of Wisdom, Almanac (49 plants / 26 zombies),
	// and Crazy Dave's Shop (all 9 shop plants, 10 seed slots, cleaners, tools).
	// Saves an in-memory backup of the pre-unlock PlayerInfo on first activation so RestoreOriginalProfile()
	// can cleanly revert to the player's original progression.
	bool UnlockAll(LawnApp* app, const UnlockOptions& options = {});

	// Reverts PlayerInfo to the pre-unlock snapshot captured by UnlockAll() (if any) and syncs UI.
	bool RestoreOriginalProfile(LawnApp* app, bool persistToDisk = true);

	// Convenience toggle for macOS menu bar switch (T01): enable -> UnlockAll, disable -> RestoreOriginalProfile.
	bool SetFullUnlockEnabled(LawnApp* app, bool enable, const UnlockOptions& options = {});

	// Direct callback entry point compatible with pvz::macos::MacMenuBridge::SetUnlockAllCallback (T01).
	static void UnlockAllCallbackEntry(LawnApp* app) noexcept;

	bool IsFullUnlockActive() const noexcept { return mFullUnlockActive; }
	bool HasBackupSnapshot() const noexcept { return mBackupProfile.has_value(); }
	void ClearBackupSnapshot() noexcept { mBackupProfile.reset(); mFullUnlockActive = false; }

	// Refreshes currently mounted UI widgets (GameSelector, ChallengeScreen, SeedChooserScreen, Board SeedBank, Almanac).
	static void SyncActiveScreens(LawnApp* app, bool unlockLimboPage = false);

	// Inspects current unlock coverage for diagnostics / --verify-modes / --self-test.
	static UnlockAuditSummary AuditCurrentProfile(LawnApp* app);

	// Direct scene & mode jump API (safe teardown of current TitleScreen/Board/Selector/Dialogs).
	// Used by both CLI (`--mode <name>`, `--snapshot <scene>`) and macOS menu quick-jump actions.
	static bool JumpToTarget(LawnApp* app, const DirectTarget& target, bool ensureUnlocked = true);
	static bool JumpToModeString(LawnApp* app, std::string_view modeSpec, bool ensureUnlocked = true);
	static bool JumpToAdventureLevel(LawnApp* app, int level1To50, bool ensureUnlocked = false);
	static bool JumpToGameMode(LawnApp* app, GameMode mode, bool ensureUnlocked = true);

	// Parsing helpers (case-insensitive, accepts '-', '_', ' ' separators).
	// Examples:
	//   "adventure", "adventure:1-1", "adventure:5-10", "adventure:35", "5-10"
	//   "minigames", "puzzle", "survival", "endless", "pool-endless", "zengarden", "tree", "almanac", "shop"
	//   "vasebreaker", "vasebreaker-endless", "izombie", "izombie-endless", "zomboss", "wallnut-bowling", ...
	static DirectTarget ParseTarget(std::string_view modeSpec);
	static std::optional<int> ParseAdventureLevel(std::string_view levelSpec);
	static std::optional<GameMode> ParseGameModeName(std::string_view name);
	static std::string FormatAdventureStage(int level1To50);

private:
	FullUnlockHelper() = default;

	static void TeardownActiveScreens(LawnApp* app);
	static void PopulateStarterZenGarden(LawnApp* app, PlayerInfo* player);
	static void ApplyUnlockMutations(LawnApp* app, PlayerInfo* player, const UnlockOptions& options);

	bool mFullUnlockActive = false;
	std::optional<PlayerInfo> mBackupProfile;
};

} // namespace pvz_macos

#endif // PVZ_MACOS_FULL_UNLOCK_HELPER_H
