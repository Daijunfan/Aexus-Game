#include "FullUnlockHelper.h"

#include "GameConstants.h"
#include "LawnApp.h"
#include "Lawn/Board.h"
#include "Lawn/LawnCommon.h"
#include "Lawn/SeedPacket.h"
#include "Lawn/ZenGarden.h"
#include "Lawn/System/Music.h"
#include "Lawn/System/ProfileMgr.h"
#include "Lawn/Widget/AlmanacDialog.h"
#include "Lawn/Widget/ChallengeScreen.h"
#include "Lawn/Widget/GameSelector.h"
#include "Lawn/Widget/SeedChooserScreen.h"
#include "Lawn/Widget/StoreScreen.h"
#include "Lawn/Widget/TitleScreen.h"
#include "widget/ButtonWidget.h"
#include "widget/WidgetManager.h"

#include <algorithm>
#include <cctype>
#include <charconv>

namespace pvz_macos
{

namespace
{

constexpr int ChallengeIndexOf(GameMode mode) noexcept
{
	return static_cast<int>(mode) - static_cast<int>(GameMode::GAMEMODE_SURVIVAL_NORMAL_STAGE_1);
}

std::string NormalizeToken(std::string_view input)
{
	std::string out;
	out.reserve(input.size());
	for (unsigned char ch : input)
	{
		if (ch == ' ' || ch == '_' || ch == '-')
		{
			if (!out.empty() && out.back() != '-')
			{
				out.push_back('-');
			}
		}
		else
		{
			out.push_back(static_cast<char>(std::tolower(ch)));
		}
	}
	while (!out.empty() && out.back() == '-')
	{
		out.pop_back();
	}
	return out;
}

std::optional<int> ParseStrictInt(std::string_view s)
{
	if (s.empty())
	{
		return std::nullopt;
	}
	int value = 0;
	const char* begin = s.data();
	const char* end = s.data() + s.size();
	auto [ptr, ec] = std::from_chars(begin, end, value);
	if (ec != std::errc{} || ptr != end)
	{
		return std::nullopt;
	}
	return value;
}

void EnsureAtLeast(uint32_t& field, uint32_t minValue) noexcept
{
	if (field < minValue)
	{
		field = minValue;
	}
}

void MarkAllAlmanacZombiesDefeated() noexcept
{
	for (int i = 0; i < static_cast<int>(ZombieType::NUM_ZOMBIE_TYPES); ++i)
	{
		gZombieDefeated[i] = true;
	}
}

} // namespace

FullUnlockHelper& FullUnlockHelper::Instance()
{
	static FullUnlockHelper sInstance;
	return sInstance;
}

PlayerInfo* FullUnlockHelper::EnsureActiveProfile(LawnApp* app, std::string_view defaultName)
{
	if (app == nullptr || !app->mProfileMgr)
	{
		return nullptr;
	}

	if (app->mPlayerInfo != nullptr)
	{
		return app->mPlayerInfo;
	}

	PlayerInfo* profile = app->mProfileMgr->GetAnyProfile();
	if (profile == nullptr)
	{
		std::string name = defaultName.empty() ? std::string("Player") : std::string(defaultName);
		profile = app->mProfileMgr->AddProfile(name);
		if (profile != nullptr)
		{
			profile->SaveDetails();
			app->mProfileMgr->Save();
		}
	}

	if (profile != nullptr)
	{
		app->mPlayerInfo = profile;
		app->RegistryWriteString("CurUser", profile->mName);
	}
	return app->mPlayerInfo;
}

void FullUnlockHelper::PopulateStarterZenGarden(LawnApp* app, PlayerInfo* player)
{
	if (app == nullptr || player == nullptr || player->mNumPottedPlants > 0)
	{
		return;
	}

	const int64_t nowTs = static_cast<int64_t>(app->GetNowTime());

	auto addStarter = [&](SeedType seed, GardenType garden, int gridX, int gridY, DrawVariation variation) {
		if (player->mNumPottedPlants >= MAX_POTTED_PLANTS)
		{
			return;
		}
		PottedPlant& p = player->mPottedPlant[player->mNumPottedPlants];
		p.InitializePottedPlant(seed);
		p.mWhichZenGarden = garden;
		p.mX = gridX;
		p.mY = gridY;
		p.mDrawVariation = variation;
		p.mPlantAge = PottedPlantAge::PLANTAGE_FULL;
		p.mTimesFed = p.mFeedingsPerGrow;
		p.mPlantNeed = PottedPlantNeed::PLANTNEED_NONE;
		p.mLastWateredTime = nowTs;
		p.mLastNeedFulfilledTime = nowTs;
		player->mNumPottedPlants++;
	};

	addStarter(SeedType::SEED_SUNFLOWER, GardenType::GARDEN_MAIN, 1, 1, DrawVariation::VARIATION_NORMAL);
	addStarter(SeedType::SEED_PEASHOOTER, GardenType::GARDEN_MAIN, 3, 1, DrawVariation::VARIATION_NORMAL);
	addStarter(SeedType::SEED_MARIGOLD, GardenType::GARDEN_MAIN, 5, 1, DrawVariation::VARIATION_MARIGOLD_YELLOW);
	addStarter(SeedType::SEED_PUFFSHROOM, GardenType::GARDEN_MUSHROOM, 1, 0, DrawVariation::VARIATION_NORMAL);
	addStarter(SeedType::SEED_TANGLEKELP, GardenType::GARDEN_AQUARIUM, 1, 0, DrawVariation::VARIATION_AQUARIUM);
}

void FullUnlockHelper::ApplyUnlockMutations(LawnApp* app, PlayerInfo* player, const UnlockOptions& options)
{
	if (app == nullptr || player == nullptr)
	{
		return;
	}

	// 1. Adventure completion (>= 2 also unlocks Yeti Almanac description natively in AlmanacDialog::ZombieHasDescription).
	EnsureAtLeast(player->mFinishedAdventure, 2u);
	if (options.adventureLevel > 0)
	{
		player->mLevel = std::clamp(options.adventureLevel, 1, NUM_LEVELS);
	}
	else if (player->mLevel < 1 || player->mLevel > NUM_LEVELS)
	{
		player->mLevel = 1;
	}

	// 2. Coins (clamped to PvZ-Portable's PlayerInfo::AddCoins ceiling of 99999).
	const int32_t clampedCoins = std::clamp(options.minCoins, 0, 99999);
	if (player->mCoins < clampedCoins)
	{
		player->mCoins = clampedCoins;
	}

	// 3. Mode unlock flags on GameSelector.
	player->mHasUnlockedMinigames = 1;
	player->mHasUnlockedPuzzleMode = 1;
	player->mHasUnlockedSurvivalMode = 1;
	player->mHasNewMiniGame = 0;
	player->mHasNewScaryPotter = 0;
	player->mHasNewIZombie = 0;
	player->mHasNewSurvival = 0;
	player->mNeedsMessageOnGameSelector = 0;

	// 4. Survival Normal (5 flags each) & Survival Hard (10 flags each).
	// Completing all 10 yields GetNumTrophies(CHALLENGE_PAGE_SURVIVAL) == 10, natively unlocking Pool Endless.
	for (int m = static_cast<int>(GameMode::GAMEMODE_SURVIVAL_NORMAL_STAGE_1);
	     m <= static_cast<int>(GameMode::GAMEMODE_SURVIVAL_NORMAL_STAGE_5); ++m)
	{
		const int idx = ChallengeIndexOf(static_cast<GameMode>(m));
		if (idx >= 0 && idx < 100)
		{
			EnsureAtLeast(player->mChallengeRecords[idx], static_cast<uint32_t>(SURVIVAL_NORMAL_FLAGS));
		}
	}
	for (int m = static_cast<int>(GameMode::GAMEMODE_SURVIVAL_HARD_STAGE_1);
	     m <= static_cast<int>(GameMode::GAMEMODE_SURVIVAL_HARD_STAGE_5); ++m)
	{
		const int idx = ChallengeIndexOf(static_cast<GameMode>(m));
		if (idx >= 0 && idx < 100)
		{
			EnsureAtLeast(player->mChallengeRecords[idx], static_cast<uint32_t>(SURVIVAL_HARD_FLAGS));
		}
	}

	// 5. All 20 Mini-Games (War and Peas .. Dr. Zomboss's Revenge).
	for (int m = static_cast<int>(GameMode::GAMEMODE_CHALLENGE_WAR_AND_PEAS);
	     m <= static_cast<int>(GameMode::GAMEMODE_CHALLENGE_FINAL_BOSS); ++m)
	{
		const int idx = ChallengeIndexOf(static_cast<GameMode>(m));
		if (idx >= 0 && idx < 100)
		{
			EnsureAtLeast(player->mChallengeRecords[idx], 1u);
		}
	}

	// 6. Puzzle Mode: Vasebreaker 1..9 (unlocks Vasebreaker Endless) & I, Zombie 1..9 (unlocks I, Zombie Endless).
	// Note: Endless records (SCARY_POTTER_ENDLESS, PUZZLE_I_ZOMBIE_ENDLESS, SURVIVAL_ENDLESS_STAGE_3) are preserved untouched.
	for (int m = static_cast<int>(GameMode::GAMEMODE_SCARY_POTTER_1);
	     m <= static_cast<int>(GameMode::GAMEMODE_SCARY_POTTER_9); ++m)
	{
		const int idx = ChallengeIndexOf(static_cast<GameMode>(m));
		if (idx >= 0 && idx < 100)
		{
			EnsureAtLeast(player->mChallengeRecords[idx], 1u);
		}
	}
	for (int m = static_cast<int>(GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_1);
	     m <= static_cast<int>(GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_9); ++m)
	{
		const int idx = ChallengeIndexOf(static_cast<GameMode>(m));
		if (idx >= 0 && idx < 100)
		{
			EnsureAtLeast(player->mChallengeRecords[idx], 1u);
		}
	}

	// 7. Crazy Dave's Twiddydinkies Shop: all 9 shop plants (8 upgrades + Imitater -> all 49 plants available).
	for (int item = static_cast<int>(StoreItem::STORE_ITEM_PLANT_GATLINGPEA);
	     item <= static_cast<int>(StoreItem::STORE_ITEM_PLANT_IMITATER); ++item)
	{
		EnsureAtLeast(player->mPurchases[item], 1u);
	}

	// 8. Seed slot upgrades (4 upgrades => 6 + 4 = 10 slots), cleaners, Wall-nut First Aid, Rake.
	EnsureAtLeast(player->mPurchases[StoreItem::STORE_ITEM_PACKET_UPGRADE], 4u);
	EnsureAtLeast(player->mPurchases[StoreItem::STORE_ITEM_POOL_CLEANER], 1u);
	EnsureAtLeast(player->mPurchases[StoreItem::STORE_ITEM_ROOF_CLEANER], 1u);
	EnsureAtLeast(player->mPurchases[StoreItem::STORE_ITEM_FIRSTAID], 1u);
	EnsureAtLeast(player->mPurchases[StoreItem::STORE_ITEM_RAKE], 3u);

	// 9. Zen Garden & Tree of Wisdom items.
	EnsureAtLeast(player->mPurchases[StoreItem::STORE_ITEM_GOLD_WATERINGCAN], 1u);
	EnsureAtLeast(player->mPurchases[StoreItem::STORE_ITEM_PHONOGRAPH], 1u);
	EnsureAtLeast(player->mPurchases[StoreItem::STORE_ITEM_GARDENING_GLOVE], 1u);
	EnsureAtLeast(player->mPurchases[StoreItem::STORE_ITEM_MUSHROOM_GARDEN], 1u);
	EnsureAtLeast(player->mPurchases[StoreItem::STORE_ITEM_WHEEL_BARROW], 1u);
	EnsureAtLeast(player->mPurchases[StoreItem::STORE_ITEM_AQUARIUM_GARDEN], 1u);
	EnsureAtLeast(player->mPurchases[StoreItem::STORE_ITEM_TREE_OF_WISDOM], 1u);

	if (player->mPurchases[StoreItem::STORE_ITEM_STINKY_THE_SNAIL] == 0)
	{
		uint32_t nowSec = static_cast<uint32_t>(app->GetNowTime());
		if (nowSec == 0)
		{
			nowSec = 1;
		}
		player->mPurchases[StoreItem::STORE_ITEM_STINKY_THE_SNAIL] = nowSec;
	}

	// Consumables use PURCHASE_COUNT_OFFSET (1000) encoding.
	EnsureAtLeast(player->mPurchases[StoreItem::STORE_ITEM_FERTILIZER], static_cast<uint32_t>(PURCHASE_COUNT_OFFSET + 20));
	EnsureAtLeast(player->mPurchases[StoreItem::STORE_ITEM_BUG_SPRAY], static_cast<uint32_t>(PURCHASE_COUNT_OFFSET + 20));
	EnsureAtLeast(player->mPurchases[StoreItem::STORE_ITEM_CHOCOLATE], static_cast<uint32_t>(PURCHASE_COUNT_OFFSET + 10));
	EnsureAtLeast(player->mPurchases[StoreItem::STORE_ITEM_TREE_FOOD], static_cast<uint32_t>(PURCHASE_COUNT_OFFSET + 10));

	// Tree of Wisdom height (in feet) stored in mChallengeRecords for GAMEMODE_TREE_OF_WISDOM.
	const int treeIdx = ChallengeIndexOf(GameMode::GAMEMODE_TREE_OF_WISDOM);
	if (treeIdx >= 0 && treeIdx < 100)
	{
		EnsureAtLeast(player->mChallengeRecords[treeIdx], 100u);
	}

	if (options.seedZenGardenIfEmpty)
	{
		PopulateStarterZenGarden(app, player);
	}
}

bool FullUnlockHelper::UnlockAll(LawnApp* app, const UnlockOptions& options)
{
	PlayerInfo* player = EnsureActiveProfile(app);
	if (player == nullptr)
	{
		return false;
	}

	if (!mBackupProfile.has_value())
	{
		mBackupProfile = *player;
	}

	ApplyUnlockMutations(app, player, options);
	mFullUnlockActive = true;

	if (options.persistToDisk)
	{
		app->WriteCurrentUserConfig();
	}

	SyncActiveScreens(app, options.unlockLimboPage);
	MarkAllAlmanacZombiesDefeated();
	return true;
}

bool FullUnlockHelper::RestoreOriginalProfile(LawnApp* app, bool persistToDisk)
{
	if (app == nullptr || app->mPlayerInfo == nullptr || !mBackupProfile.has_value())
	{
		mFullUnlockActive = false;
		return false;
	}

	// Preserve profile identity fields (mName, mId, mUseSeq) in case user renamed profile.
	const std::string currentName = app->mPlayerInfo->mName;
	const uint32_t currentId = app->mPlayerInfo->mId;
	const uint32_t currentUseSeq = app->mPlayerInfo->mUseSeq;

	*app->mPlayerInfo = *mBackupProfile;
	app->mPlayerInfo->mName = currentName;
	app->mPlayerInfo->mId = currentId;
	app->mPlayerInfo->mUseSeq = currentUseSeq;

	mBackupProfile.reset();
	mFullUnlockActive = false;

	if (persistToDisk)
	{
		app->WriteCurrentUserConfig();
	}

	SyncActiveScreens(app, false);
	return true;
}

bool FullUnlockHelper::SetFullUnlockEnabled(LawnApp* app, bool enable, const UnlockOptions& options)
{
	if (enable)
	{
		return UnlockAll(app, options);
	}
	return RestoreOriginalProfile(app, options.persistToDisk);
}

void FullUnlockHelper::UnlockAllCallbackEntry(LawnApp* app) noexcept
{
	try
	{
		Instance().UnlockAll(app);
	}
	catch (...)
	{
	}
}

void FullUnlockHelper::SyncActiveScreens(LawnApp* app, bool unlockLimboPage)
{
	if (app == nullptr)
	{
		return;
	}

	if (app->mGameSelector)
	{
		app->mGameSelector->SyncProfile(false);
	}

	if (app->mChallengeScreen)
	{
		if (unlockLimboPage)
		{
			app->mChallengeScreen->mLimboPageUnlocked = true;
		}
		for (int i = 0; i < NUM_CHALLENGE_MODES; ++i)
		{
			Sexy::ButtonWidget* btn = app->mChallengeScreen->mChallengeButtons[i].get();
			if (btn != nullptr)
			{
				const bool locked = app->mChallengeScreen->AccomplishmentsNeeded(i) > 0;
				btn->mDisabled = locked;
				btn->mDoFinger = !locked;
			}
		}
		app->mChallengeScreen->UpdateButtons();
	}

	if (app->mSeedChooserScreen)
	{
		app->mSeedChooserScreen->UpdateAfterPurchase();
	}

	if (app->mBoard && app->mBoard->mSeedBank)
	{
		app->mBoard->mSeedBank->UpdateWidth();
	}

	AlmanacInitForPlayer();
}

UnlockAuditSummary FullUnlockHelper::AuditCurrentProfile(LawnApp* app)
{
	UnlockAuditSummary s;
	if (app == nullptr || app->mPlayerInfo == nullptr)
	{
		return s;
	}

	PlayerInfo* p = app->mPlayerInfo;
	s.hasProfile = true;
	s.adventureFinished = app->HasFinishedAdventure();
	s.adventureLevel = p->GetLevel();
	s.coins = p->mCoins;
	s.almanacAvailable = app->CanShowAlmanac();
	s.storeAvailable = app->CanShowStore();
	s.zenGardenAvailable = app->CanShowZenGarden();
	s.treeOfWisdomAvailable = p->mPurchases[StoreItem::STORE_ITEM_TREE_OF_WISDOM] > 0;
	s.seedSlots = 6 + static_cast<int32_t>(std::min<uint32_t>(p->mPurchases[StoreItem::STORE_ITEM_PACKET_UPGRADE], 4u));

	for (int seed = 0; seed < NUM_SEEDS_IN_CHOOSER; ++seed)
	{
		if (app->HasSeedType(static_cast<SeedType>(seed)))
		{
			s.unlockedSeedsCount++;
		}
	}

	for (int m = static_cast<int>(GameMode::GAMEMODE_CHALLENGE_WAR_AND_PEAS);
	     m <= static_cast<int>(GameMode::GAMEMODE_CHALLENGE_FINAL_BOSS); ++m)
	{
		if (app->HasBeatenChallenge(static_cast<GameMode>(m)))
		{
			s.miniGamesUnlocked++;
		}
	}

	for (int m = static_cast<int>(GameMode::GAMEMODE_SCARY_POTTER_1);
	     m <= static_cast<int>(GameMode::GAMEMODE_SCARY_POTTER_9); ++m)
	{
		if (app->HasBeatenChallenge(static_cast<GameMode>(m)))
		{
			s.vasebreakerLevelsCleared++;
		}
	}

	for (int m = static_cast<int>(GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_1);
	     m <= static_cast<int>(GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_9); ++m)
	{
		if (app->HasBeatenChallenge(static_cast<GameMode>(m)))
		{
			s.iZombieLevelsCleared++;
		}
	}

	s.survivalTrophies = app->GetNumTrophies(ChallengePage::CHALLENGE_PAGE_SURVIVAL);
	return s;
}

void FullUnlockHelper::TeardownActiveScreens(LawnApp* app)
{
	if (app == nullptr)
	{
		return;
	}

	if (app->mMusic)
	{
		app->mMusic->StopAllMusic();
	}
	if (app->mSoundSystem)
	{
		app->mSoundSystem->CancelPausedFoley();
	}

	app->KillStoreScreen();
	app->KillAlmanacDialog();
	app->KillNewOptionsDialog();
	app->KillDialog(static_cast<int>(Dialogs::DIALOG_CONTINUE));
	app->KillDialog(static_cast<int>(Dialogs::DIALOG_CREATEUSER));
	app->KillDialog(static_cast<int>(Dialogs::DIALOG_USERDIALOG));
	app->KillDialog(static_cast<int>(Dialogs::DIALOG_MESSAGE));
	app->FinishModelessDialogs();

	if (app->mTitleScreen && app->mWidgetManager)
	{
		app->mWidgetManager->RemoveWidget(app->mTitleScreen.get());
		app->SafeDeleteWidget(app->mTitleScreen.release());
	}

	app->KillBoard();
	app->KillChallengeScreen();
	app->KillAwardScreen();
	app->KillCreditScreen();
	app->KillGameSelector();
}

bool FullUnlockHelper::JumpToTarget(LawnApp* app, const DirectTarget& target, bool ensureUnlocked)
{
	if (app == nullptr || target.kind == DirectTargetKind::Invalid)
	{
		return false;
	}

	PlayerInfo* player = EnsureActiveProfile(app);
	if (player == nullptr)
	{
		return false;
	}

	if (ensureUnlocked)
	{
		UnlockOptions opts;
		opts.persistToDisk = false;
		Instance().UnlockAll(app, opts);
	}

	TeardownActiveScreens(app);

	switch (target.kind)
	{
	case DirectTargetKind::MainMenu:
		app->ShowGameSelector();
		return app->mGameSelector != nullptr;

	case DirectTargetKind::Adventure:
	{
		const int lvl = std::clamp(target.adventureLevel, 1, NUM_LEVELS);
		player->SetLevel(lvl);
		app->PreNewGame(GameMode::GAMEMODE_ADVENTURE, false);
		return app->mBoard != nullptr;
	}

	case DirectTargetKind::MiniGamesScreen:
		app->ShowChallengeScreen(ChallengePage::CHALLENGE_PAGE_CHALLENGE);
		return app->mChallengeScreen != nullptr;

	case DirectTargetKind::PuzzleScreen:
		app->ShowChallengeScreen(ChallengePage::CHALLENGE_PAGE_PUZZLE);
		return app->mChallengeScreen != nullptr;

	case DirectTargetKind::SurvivalScreen:
		app->ShowChallengeScreen(ChallengePage::CHALLENGE_PAGE_SURVIVAL);
		return app->mChallengeScreen != nullptr;

	case DirectTargetKind::LimboScreen:
		app->ShowChallengeScreen(ChallengePage::CHALLENGE_PAGE_LIMBO);
		if (app->mChallengeScreen)
		{
			app->mChallengeScreen->mLimboPageUnlocked = true;
			app->mChallengeScreen->UpdateButtons();
		}
		return app->mChallengeScreen != nullptr;

	case DirectTargetKind::SpecificGameMode:
		app->PreNewGame(target.gameMode, false);
		return app->mBoard != nullptr;

	case DirectTargetKind::ZenGarden:
		app->PreNewGame(GameMode::GAMEMODE_CHALLENGE_ZEN_GARDEN, false);
		if (app->mBoard && app->mZenGarden && target.zenGardenType != GardenType::GARDEN_MAIN)
		{
			int guard = 0;
			while (app->mZenGarden->mGardenType != target.zenGardenType && guard < 4)
			{
				app->mZenGarden->GotoNextGarden();
				++guard;
				if (!app->mBoard || app->mGameMode != GameMode::GAMEMODE_CHALLENGE_ZEN_GARDEN)
					break;
			}
		}
		return app->mBoard != nullptr;

	case DirectTargetKind::TreeOfWisdom:
		app->PreNewGame(GameMode::GAMEMODE_TREE_OF_WISDOM, false);
		return app->mBoard != nullptr;

	case DirectTargetKind::AlmanacIndex:
		app->ShowGameSelector();
		return app->DoAlmanacDialog(SeedType::SEED_NONE, ZombieType::ZOMBIE_INVALID) != nullptr;

	case DirectTargetKind::AlmanacPlants:
		app->ShowGameSelector();
		return app->DoAlmanacDialog(SeedType::SEED_PEASHOOTER, ZombieType::ZOMBIE_INVALID) != nullptr;

	case DirectTargetKind::AlmanacZombies:
		app->ShowGameSelector();
		return app->DoAlmanacDialog(SeedType::SEED_NONE, ZombieType::ZOMBIE_NORMAL) != nullptr;

	case DirectTargetKind::Shop:
		app->ShowGameSelector();
		return app->ShowStoreScreen() != nullptr;

	case DirectTargetKind::Invalid:
	default:
		return false;
	}
}

bool FullUnlockHelper::JumpToModeString(LawnApp* app, std::string_view modeSpec, bool ensureUnlocked)
{
	const DirectTarget target = ParseTarget(modeSpec);
	if (target.kind == DirectTargetKind::Invalid)
	{
		return false;
	}
	return JumpToTarget(app, target, ensureUnlocked);
}

bool FullUnlockHelper::JumpToAdventureLevel(LawnApp* app, int level1To50, bool ensureUnlocked)
{
	DirectTarget t;
	t.kind = DirectTargetKind::Adventure;
	t.gameMode = GameMode::GAMEMODE_ADVENTURE;
	t.adventureLevel = std::clamp(level1To50, 1, NUM_LEVELS);
	return JumpToTarget(app, t, ensureUnlocked);
}

bool FullUnlockHelper::JumpToGameMode(LawnApp* app, GameMode mode, bool ensureUnlocked)
{
	if (mode < GameMode::GAMEMODE_ADVENTURE || mode >= GameMode::NUM_GAME_MODES)
	{
		return false;
	}
	DirectTarget t;
	if (mode == GameMode::GAMEMODE_ADVENTURE)
	{
		t.kind = DirectTargetKind::Adventure;
		t.gameMode = mode;
		t.adventureLevel = (app && app->mPlayerInfo) ? std::clamp(app->mPlayerInfo->GetLevel(), 1, NUM_LEVELS) : 1;
	}
	else if (mode == GameMode::GAMEMODE_CHALLENGE_ZEN_GARDEN)
	{
		t.kind = DirectTargetKind::ZenGarden;
		t.gameMode = mode;
	}
	else if (mode == GameMode::GAMEMODE_TREE_OF_WISDOM)
	{
		t.kind = DirectTargetKind::TreeOfWisdom;
		t.gameMode = mode;
	}
	else
	{
		t.kind = DirectTargetKind::SpecificGameMode;
		t.gameMode = mode;
	}
	return JumpToTarget(app, t, ensureUnlocked);
}

std::optional<int> FullUnlockHelper::ParseAdventureLevel(std::string_view levelSpec)
{
	if (levelSpec.empty())
	{
		return std::nullopt;
	}

	const size_t dash = levelSpec.find('-');
	if (dash != std::string_view::npos)
	{
		auto area = ParseStrictInt(levelSpec.substr(0, dash));
		auto sub = ParseStrictInt(levelSpec.substr(dash + 1));
		if (area.has_value() && sub.has_value() && *area >= 1 && *area <= ADVENTURE_AREAS && *sub >= 1 && *sub <= LEVELS_PER_AREA)
		{
			return (*area - 1) * LEVELS_PER_AREA + *sub;
		}
		return std::nullopt;
	}

	auto numeric = ParseStrictInt(levelSpec);
	if (numeric.has_value() && *numeric >= 1 && *numeric <= NUM_LEVELS)
	{
		return *numeric;
	}
	return std::nullopt;
}

std::string FullUnlockHelper::FormatAdventureStage(int level1To50)
{
	const int lvl = std::clamp(level1To50, 1, NUM_LEVELS);
	const int area = (lvl - 1) / LEVELS_PER_AREA + 1;
	const int sub = (lvl - 1) % LEVELS_PER_AREA + 1;
	return std::to_string(area) + "-" + std::to_string(sub);
}

std::optional<GameMode> FullUnlockHelper::ParseGameModeName(std::string_view name)
{
	const std::string key = NormalizeToken(name);
	if (key.empty())
	{
		return std::nullopt;
	}

	// Survival modes
	if (key == "survival-day" || key == "survival-day-normal") return GameMode::GAMEMODE_SURVIVAL_NORMAL_STAGE_1;
	if (key == "survival-night" || key == "survival-night-normal") return GameMode::GAMEMODE_SURVIVAL_NORMAL_STAGE_2;
	if (key == "survival-pool" || key == "survival-pool-normal") return GameMode::GAMEMODE_SURVIVAL_NORMAL_STAGE_3;
	if (key == "survival-fog" || key == "survival-fog-normal") return GameMode::GAMEMODE_SURVIVAL_NORMAL_STAGE_4;
	if (key == "survival-roof" || key == "survival-roof-normal") return GameMode::GAMEMODE_SURVIVAL_NORMAL_STAGE_5;
	if (key == "survival-day-hard") return GameMode::GAMEMODE_SURVIVAL_HARD_STAGE_1;
	if (key == "survival-night-hard") return GameMode::GAMEMODE_SURVIVAL_HARD_STAGE_2;
	if (key == "survival-pool-hard") return GameMode::GAMEMODE_SURVIVAL_HARD_STAGE_3;
	if (key == "survival-fog-hard") return GameMode::GAMEMODE_SURVIVAL_HARD_STAGE_4;
	if (key == "survival-roof-hard") return GameMode::GAMEMODE_SURVIVAL_HARD_STAGE_5;
	if (key == "endless" || key == "pool-endless" || key == "survival-endless" || key == "survival-pool-endless")
		return GameMode::GAMEMODE_SURVIVAL_ENDLESS_STAGE_3;
	if (key == "survival-day-endless") return GameMode::GAMEMODE_SURVIVAL_ENDLESS_STAGE_1;
	if (key == "survival-night-endless") return GameMode::GAMEMODE_SURVIVAL_ENDLESS_STAGE_2;
	if (key == "survival-fog-endless") return GameMode::GAMEMODE_SURVIVAL_ENDLESS_STAGE_4;
	if (key == "survival-roof-endless") return GameMode::GAMEMODE_SURVIVAL_ENDLESS_STAGE_5;

	// 20 Mini-Games
	if (key == "zombotany" || key == "war-and-peas") return GameMode::GAMEMODE_CHALLENGE_WAR_AND_PEAS;
	if (key == "wallnut-bowling" || key == "wall-nut-bowling") return GameMode::GAMEMODE_CHALLENGE_WALLNUT_BOWLING;
	if (key == "slot-machine") return GameMode::GAMEMODE_CHALLENGE_SLOT_MACHINE;
	if (key == "raining-seeds" || key == "its-raining-seeds") return GameMode::GAMEMODE_CHALLENGE_RAINING_SEEDS;
	if (key == "beghouled") return GameMode::GAMEMODE_CHALLENGE_BEGHOULED;
	if (key == "invisighoul" || key == "invisi-ghoul") return GameMode::GAMEMODE_CHALLENGE_INVISIGHOUL;
	if (key == "seeing-stars") return GameMode::GAMEMODE_CHALLENGE_SEEING_STARS;
	if (key == "zombiquarium") return GameMode::GAMEMODE_CHALLENGE_ZOMBIQUARIUM;
	if (key == "beghouled-twist") return GameMode::GAMEMODE_CHALLENGE_BEGHOULED_TWIST;
	if (key == "little-trouble" || key == "big-trouble-little-zombie") return GameMode::GAMEMODE_CHALLENGE_LITTLE_TROUBLE;
	if (key == "portal-combat") return GameMode::GAMEMODE_CHALLENGE_PORTAL_COMBAT;
	if (key == "column" || key == "column-like-you-see-em") return GameMode::GAMEMODE_CHALLENGE_COLUMN;
	if (key == "bobsled-bonanza") return GameMode::GAMEMODE_CHALLENGE_BOBSLED_BONANZA;
	if (key == "speed" || key == "zombie-nimble-zombie-quick") return GameMode::GAMEMODE_CHALLENGE_SPEED;
	if (key == "whack-a-zombie") return GameMode::GAMEMODE_CHALLENGE_WHACK_A_ZOMBIE;
	if (key == "last-stand") return GameMode::GAMEMODE_CHALLENGE_LAST_STAND;
	if (key == "zombotany-2" || key == "war-and-peas-2") return GameMode::GAMEMODE_CHALLENGE_WAR_AND_PEAS_2;
	if (key == "wallnut-bowling-2" || key == "wall-nut-bowling-2") return GameMode::GAMEMODE_CHALLENGE_WALLNUT_BOWLING_2;
	if (key == "pogo-party") return GameMode::GAMEMODE_CHALLENGE_POGO_PARTY;
	if (key == "final-boss" || key == "zomboss" || key == "dr-zomboss-revenge") return GameMode::GAMEMODE_CHALLENGE_FINAL_BOSS;

	// Puzzle: Vasebreaker (Scary Potter) 1..9 + Endless
	if (key == "vasebreaker" || key == "vasebreaker-1" || key == "scary-potter-1") return GameMode::GAMEMODE_SCARY_POTTER_1;
	if (key == "vasebreaker-2" || key == "scary-potter-2") return GameMode::GAMEMODE_SCARY_POTTER_2;
	if (key == "vasebreaker-3" || key == "scary-potter-3") return GameMode::GAMEMODE_SCARY_POTTER_3;
	if (key == "vasebreaker-4" || key == "scary-potter-4") return GameMode::GAMEMODE_SCARY_POTTER_4;
	if (key == "vasebreaker-5" || key == "scary-potter-5") return GameMode::GAMEMODE_SCARY_POTTER_5;
	if (key == "vasebreaker-6" || key == "scary-potter-6") return GameMode::GAMEMODE_SCARY_POTTER_6;
	if (key == "vasebreaker-7" || key == "scary-potter-7") return GameMode::GAMEMODE_SCARY_POTTER_7;
	if (key == "vasebreaker-8" || key == "scary-potter-8") return GameMode::GAMEMODE_SCARY_POTTER_8;
	if (key == "vasebreaker-9" || key == "scary-potter-9") return GameMode::GAMEMODE_SCARY_POTTER_9;
	if (key == "vasebreaker-endless" || key == "scary-potter-endless") return GameMode::GAMEMODE_SCARY_POTTER_ENDLESS;

	// Puzzle: I, Zombie 1..9 + Endless
	if (key == "izombie" || key == "i-zombie" || key == "izombie-1" || key == "i-zombie-1") return GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_1;
	if (key == "izombie-2" || key == "i-zombie-2") return GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_2;
	if (key == "izombie-3" || key == "i-zombie-3") return GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_3;
	if (key == "izombie-4" || key == "i-zombie-4") return GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_4;
	if (key == "izombie-5" || key == "i-zombie-5") return GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_5;
	if (key == "izombie-6" || key == "i-zombie-6") return GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_6;
	if (key == "izombie-7" || key == "i-zombie-7") return GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_7;
	if (key == "izombie-8" || key == "i-zombie-8") return GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_8;
	if (key == "izombie-9" || key == "i-zombie-9") return GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_9;
	if (key == "izombie-endless" || key == "i-zombie-endless") return GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_ENDLESS;

	// Zen Garden & Tree of Wisdom
	if (key == "zengarden" || key == "zen-garden") return GameMode::GAMEMODE_CHALLENGE_ZEN_GARDEN;
	if (key == "tree" || key == "tree-of-wisdom") return GameMode::GAMEMODE_TREE_OF_WISDOM;

	return std::nullopt;
}

DirectTarget FullUnlockHelper::ParseTarget(std::string_view modeSpec)
{
	DirectTarget t;
	if (modeSpec.empty())
	{
		return t;
	}

	// Support "adventure:X-Y" or "adventure:N"
	const size_t colon = modeSpec.find(':');
	if (colon != std::string_view::npos)
	{
		const std::string prefix = NormalizeToken(modeSpec.substr(0, colon));
		const std::string_view arg = modeSpec.substr(colon + 1);
		if (prefix == "adventure" || prefix == "level" || prefix == "stage")
		{
			if (auto lvl = ParseAdventureLevel(arg))
			{
				t.kind = DirectTargetKind::Adventure;
				t.gameMode = GameMode::GAMEMODE_ADVENTURE;
				t.adventureLevel = *lvl;
				return t;
			}
			return t;
		}
		if (prefix == "mode" || prefix == "gamemode")
		{
			if (auto num = ParseStrictInt(arg))
			{
				if (*num >= 0 && *num < static_cast<int>(GameMode::NUM_GAME_MODES))
				{
					t.kind = DirectTargetKind::SpecificGameMode;
					t.gameMode = static_cast<GameMode>(*num);
					return t;
				}
			}
			if (auto gm = ParseGameModeName(arg))
			{
				t.kind = DirectTargetKind::SpecificGameMode;
				t.gameMode = *gm;
				return t;
			}
			return t;
		}
	}

	const std::string key = NormalizeToken(modeSpec);

	// Top-level screens matching CLI contract (00_COLLABORATION_SPEC.md)
	if (key == "menu" || key == "main" || key == "mainmenu" || key == "selector")
	{
		t.kind = DirectTargetKind::MainMenu;
		return t;
	}
	if (key == "adventure" || key == "day")
	{
		t.kind = DirectTargetKind::Adventure;
		t.gameMode = GameMode::GAMEMODE_ADVENTURE;
		t.adventureLevel = 1;
		return t;
	}
	if (key == "night")
	{
		t.kind = DirectTargetKind::Adventure;
		t.gameMode = GameMode::GAMEMODE_ADVENTURE;
		t.adventureLevel = 11; // 2-1
		return t;
	}
	if (key == "pool")
	{
		t.kind = DirectTargetKind::Adventure;
		t.gameMode = GameMode::GAMEMODE_ADVENTURE;
		t.adventureLevel = 21; // 3-1
		return t;
	}
	if (key == "fog")
	{
		t.kind = DirectTargetKind::Adventure;
		t.gameMode = GameMode::GAMEMODE_ADVENTURE;
		t.adventureLevel = 31; // 4-1
		return t;
	}
	if (key == "roof")
	{
		t.kind = DirectTargetKind::Adventure;
		t.gameMode = GameMode::GAMEMODE_ADVENTURE;
		t.adventureLevel = 41; // 5-1
		return t;
	}
	if (key == "boss" || key == "5-10" || key == "adventure-boss")
	{
		t.kind = DirectTargetKind::Adventure;
		t.gameMode = GameMode::GAMEMODE_ADVENTURE;
		t.adventureLevel = 50; // 5-10 Dr. Zomboss
		return t;
	}
	if (key == "minigames" || key == "minigame" || key == "mini-games")
	{
		t.kind = DirectTargetKind::MiniGamesScreen;
		return t;
	}
	if (key == "puzzle" || key == "puzzles")
	{
		t.kind = DirectTargetKind::PuzzleScreen;
		return t;
	}
	if (key == "survival")
	{
		t.kind = DirectTargetKind::SurvivalScreen;
		return t;
	}
	if (key == "limbo")
	{
		t.kind = DirectTargetKind::LimboScreen;
		return t;
	}
	if (key == "zengarden" || key == "zen-garden")
	{
		t.kind = DirectTargetKind::ZenGarden;
		t.gameMode = GameMode::GAMEMODE_CHALLENGE_ZEN_GARDEN;
		t.zenGardenType = GardenType::GARDEN_MAIN;
		return t;
	}
	if (key == "mushroom-garden")
	{
		t.kind = DirectTargetKind::ZenGarden;
		t.gameMode = GameMode::GAMEMODE_CHALLENGE_ZEN_GARDEN;
		t.zenGardenType = GardenType::GARDEN_MUSHROOM;
		return t;
	}
	if (key == "aquarium-garden")
	{
		t.kind = DirectTargetKind::ZenGarden;
		t.gameMode = GameMode::GAMEMODE_CHALLENGE_ZEN_GARDEN;
		t.zenGardenType = GardenType::GARDEN_AQUARIUM;
		return t;
	}
	if (key == "tree" || key == "tree-of-wisdom")
	{
		t.kind = DirectTargetKind::TreeOfWisdom;
		t.gameMode = GameMode::GAMEMODE_TREE_OF_WISDOM;
		return t;
	}
	if (key == "almanac")
	{
		t.kind = DirectTargetKind::AlmanacIndex;
		return t;
	}
	if (key == "almanac-plants")
	{
		t.kind = DirectTargetKind::AlmanacPlants;
		return t;
	}
	if (key == "almanac-zombies")
	{
		t.kind = DirectTargetKind::AlmanacZombies;
		return t;
	}
	if (key == "shop" || key == "store" || key == "dave-shop")
	{
		t.kind = DirectTargetKind::Shop;
		return t;
	}

	// Bare "X-Y" stage notation (e.g., "1-1", "3-5", "5-10")
	if (auto lvl = ParseAdventureLevel(key))
	{
		t.kind = DirectTargetKind::Adventure;
		t.gameMode = GameMode::GAMEMODE_ADVENTURE;
		t.adventureLevel = *lvl;
		return t;
	}

	// Named specific GameMode (e.g., "endless", "vasebreaker", "izombie", "wallnut-bowling", "zomboss")
	if (auto gm = ParseGameModeName(key))
	{
		t.kind = DirectTargetKind::SpecificGameMode;
		t.gameMode = *gm;
		return t;
	}

	return t;
}

} // namespace pvz_macos
