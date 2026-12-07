/*
 * Copyright (C) 2026 Old Games Studio (Plants vs. Zombies macOS arm64 Edition)
 *
 * SPDX-License-Identifier: LGPL-3.0-or-later
 *
 * Headless offscreen driver, CLI router, and automated verification harness
 * for PvZ-Portable on macOS Apple Silicon (arm64).
 */

#include "HeadlessDriver.h"
#include "CheatManager.h"
#include "FullUnlockHelper.h"
#include "MacTrainerPanel.h"
#include "StageCatalog.h"

#include "ConstEnums.h"
#include "GameConstants.h"
#include "LawnApp.h"
#include "Resources.h"

#include "Lawn/Board.h"
#include "Lawn/Challenge.h"
#include "Lawn/Coin.h"
#include "Lawn/Cutscene.h"
#include "Lawn/ZenGarden.h"
#include "Lawn/Plant.h"
#include "Lawn/Projectile.h"
#include "Lawn/SeedPacket.h"
#include "Lawn/Zombie.h"
#include "Lawn/System/Music.h"
#include "Lawn/System/PlayerInfo.h"
#include "Lawn/System/ProfileMgr.h"
#include "Lawn/Widget/AlmanacDialog.h"
#include "Lawn/Widget/ChallengeScreen.h"
#include "Lawn/Widget/GameSelector.h"
#include "Lawn/Widget/SeedChooserScreen.h"
#include "Lawn/Widget/StoreScreen.h"
#include "Lawn/Widget/TitleScreen.h"

#include "SexyAppFramework/graphics/GLInterface.h"
#include "SexyAppFramework/graphics/GLPlatform.h"
#include "SexyAppFramework/imagelib/ImageLib.h"
#include "SexyAppFramework/paklib/PakInterface.h"
#include "SexyAppFramework/sound/MusicInterface.h"
#include "SexyAppFramework/sound/SoundManager.h"
#include "SexyAppFramework/widget/WidgetManager.h"

#include <SDL3/SDL.h>
#include <libopenmpt/libopenmpt.h>

#include <algorithm>
#include <array>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <filesystem>
#include <iostream>
#include <sstream>
#include <string>
#include <string_view>
#include <thread>
#include <unistd.h>
#include <vector>

namespace pvz_macos
{

namespace
{

HeadlessConfig gConfig;
bool gEnvPrepared = false;

std::string ToLowerAscii(std::string_view sv)
{
    std::string out(sv);
    for (char& ch : out)
    {
        if (ch >= 'A' && ch <= 'Z')
            ch = static_cast<char>(ch - 'A' + 'a');
    }
    return out;
}

std::string JsonEscape(std::string_view sv)
{
    std::string out;
    out.reserve(sv.size() + 8);
    for (char ch : sv)
    {
        switch (ch)
        {
        case '\\': out += "\\\\"; break;
        case '"':  out += "\\\""; break;
        case '\n': out += "\\n";  break;
        case '\r': out += "\\r";  break;
        case '\t': out += "\\t";  break;
        default:   out.push_back(ch); break;
        }
    }
    return out;
}

void RebuildEngineArgv()
{
    gConfig.engineArgv.clear();
    gConfig.engineArgv.reserve(gConfig.engineArgStrings.size() + 1);
    for (std::string& s : gConfig.engineArgStrings)
    {
        gConfig.engineArgv.push_back(s.data());
    }
    gConfig.engineArgv.push_back(nullptr);
}

bool IsDirectModeToken(std::string_view tok)
{
    return tok == "adventure" || tok == "minigames" || tok == "minigame" ||
           tok == "puzzle" || tok == "survival" || tok == "endless" ||
           tok == "zengarden" || tok == "zen" || tok == "almanac" ||
           tok == "shop" || tok == "store" || tok == "tree";
}

void StepTicks(LawnApp* app, int ticks)
{
    if (!app)
        return;
    for (int i = 0; i < ticks; ++i)
    {
        app->UpdateFrames();
        if (app->mShutdown)
            break;
    }
}

void CloseActiveScreens(LawnApp* app)
{
    if (!app)
        return;

    app->KillAlmanacDialog();
    app->KillStoreScreen();
    app->KillBoard();
    app->KillChallengeScreen();
    app->KillSeedChooserScreen();
    app->KillGameSelector();

    // Ensure no modal dialogs remain from previous screens
    for (int id = 0; id < static_cast<int>(Dialogs::NUM_DIALOGS); ++id)
    {
        if (app->GetDialog(id) != nullptr)
        {
            app->KillDialog(id);
        }
    }
}

void EnsureUnlockedTesterProfile(LawnApp* app)
{
    if (!app)
        return;

    if (!app->mPlayerInfo && app->mProfileMgr)
    {
        app->mPlayerInfo = app->mProfileMgr->GetAnyProfile();
        if (!app->mPlayerInfo)
        {
            app->mPlayerInfo = app->mProfileMgr->AddProfile("HeadlessTester");
        }
    }

    PlayerInfo* info = app->mPlayerInfo;
    if (!info)
        return;

    info->mLevel = 50;
    info->mFinishedAdventure = std::max<uint32_t>(info->mFinishedAdventure, 1u);
    info->mCoins = std::max<int32_t>(info->mCoins, 99990);
    info->mHasUnlockedMinigames = 1;
    info->mHasUnlockedPuzzleMode = 1;
    info->mHasUnlockedSurvivalMode = 1;
    info->mHasNewMiniGame = 0;
    info->mHasNewScaryPotter = 0;
    info->mHasNewIZombie = 0;
    info->mHasNewSurvival = 0;
    info->mNeedsMessageOnGameSelector = 0;
    info->mNeedsMagicTacoReward = 0;

    // Unlock all store items & upgrades for full mode/almanac/garden coverage
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_PLANT_GATLINGPEA)] = 1;
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_PLANT_TWINSUNFLOWER)] = 1;
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_PLANT_GLOOMSHROOM)] = 1;
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_PLANT_CATTAIL)] = 1;
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_PLANT_WINTERMELON)] = 1;
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_PLANT_GOLD_MAGNET)] = 1;
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_PLANT_SPIKEROCK)] = 1;
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_PLANT_COBCANNON)] = 1;
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_PLANT_IMITATER)] = 1;
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_PACKET_UPGRADE)] = 4;
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_POOL_CLEANER)] = 1;
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_ROOF_CLEANER)] = 1;
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_GOLD_WATERINGCAN)] = 1;
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_FERTILIZER)] = PURCHASE_COUNT_OFFSET + 10;
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_BUG_SPRAY)] = PURCHASE_COUNT_OFFSET + 10;
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_PHONOGRAPH)] = 1;
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_GARDENING_GLOVE)] = 1;
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_MUSHROOM_GARDEN)] = 1;
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_WHEEL_BARROW)] = 1;
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_STINKY_THE_SNAIL)] = 1;
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_AQUARIUM_GARDEN)] = 1;
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_TREE_OF_WISDOM)] = 1;
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_TREE_FOOD)] = PURCHASE_COUNT_OFFSET + 20;
    info->mPurchases[static_cast<int>(StoreItem::STORE_ITEM_FIRSTAID)] = 1;

    // Unlock all challenge/puzzle/survival trophies & levels
    for (int i = 0; i < 100; ++i)
    {
        if (info->mChallengeRecords[i] == 0)
            info->mChallengeRecords[i] = 1;
    }

    // Populate a few iconic potted plants if Zen Garden is empty
    if (info->mNumPottedPlants == 0)
    {
        const SeedType starterSeeds[5] = {
            SeedType::SEED_SUNFLOWER,
            SeedType::SEED_PEASHOOTER,
            SeedType::SEED_WALLNUT,
            SeedType::SEED_CHOMPER,
            SeedType::SEED_MARIGOLD
        };
        for (int i = 0; i < 5; ++i)
        {
            PottedPlant& p = info->mPottedPlant[i];
            p.InitializePottedPlant(starterSeeds[i]);
            p.mWhichZenGarden = GardenType::GARDEN_MAIN;
            p.mX = i + 1;
            p.mY = (i % 2) + 1;
            p.mPlantAge = PottedPlantAge::PLANTAGE_FULL;
        }
        info->mNumPottedPlants = 5;
    }

    // Mark all 26 Almanac zombies as seen so Almanac zombie tab displays cleanly
    for (int z = 0; z < static_cast<int>(ZombieType::NUM_ZOMBIE_TYPES); ++z)
    {
        gZombieDefeated[z] = true;
    }
}

bool EnsureResourcesLoaded(LawnApp* app, std::string& outError)
{
    if (!app)
    {
        outError = "LawnApp pointer is null";
        return false;
    }
    if (app->mShutdown || app->mLoadingFailed)
    {
        outError = "LawnApp failed during Init() (missing resources or GL context)";
        return false;
    }

    // Force complete silence in headless mode
    app->SetMasterVolume(0.0);
    app->SetMusicVolume(0.0);
    app->SetSfxVolume(0.0);

    if (!app->mLoadingThreadStarted.load())
    {
        app->StartLoadingThread();
    }

    const auto deadline = std::chrono::steady_clock::now() + std::chrono::seconds(30);
    while (!app->mLoadingThreadCompleted.load())
    {
        if (app->mLoadingFailed.load() || app->mShutdown.load())
        {
            outError = "Resource loading thread failed";
            return false;
        }
        if (std::chrono::steady_clock::now() > deadline)
        {
            outError = "Timed out waiting for resource loading thread (30s)";
            return false;
        }
        SDL_PumpEvents();
        std::this_thread::sleep_for(std::chrono::milliseconds(5));
    }

    // Transition off TitleScreen into GameSelector
    if (app->mTitleScreen != nullptr)
    {
        app->LoadingCompleted();
    }

    EnsureUnlockedTesterProfile(app);

    // Refresh GameSelector to reflect unlocked buttons
    if (app->mGameSelector != nullptr)
    {
        app->KillGameSelector();
        app->ShowGameSelector();
    }

    StepTicks(app, 10);
    return !app->mShutdown;
}

void FillSeedBankDefaults(Board* board, const std::vector<SeedType>& seeds)
{
    if (!board || !board->mSeedBank)
        return;

    int count = std::min<int>(board->mSeedBank->mNumPackets, static_cast<int>(seeds.size()));
    for (int i = 0; i < count; ++i)
    {
        board->mSeedBank->mSeedPackets[i].SetPacketType(seeds[i], SeedType::SEED_NONE);
        board->mSeedBank->mSeedPackets[i].mActive = true;
        board->mSeedBank->mSeedPackets[i].mRefreshing = false;
    }
}

void FastForwardIntoPlaying(LawnApp* app, const std::vector<SeedType>& defaultSeeds, int maxIntroTicks = 900)
{
    if (!app || !app->mBoard)
        return;

    // First cancel any initial camera pan / Crazy Dave intro
    app->CrazyDaveDie();
    if (app->mBoard->mCutScene && app->mGameScene == GameScenes::SCENE_LEVEL_INTRO)
    {
        app->mBoard->mCutScene->CancelIntro();
    }

    for (int i = 0; i < maxIntroTicks; ++i)
    {
        if (app->mShutdown || !app->mBoard)
            break;

        if (app->mGameScene == GameScenes::SCENE_PLAYING)
            break;

        // If seed chooser is active, populate bank and end seed chooser cleanly without modal warnings
        if (app->mSeedChooserScreen != nullptr && app->mBoard->mCutScene && app->mBoard->mCutScene->mSeedChoosing)
        {
            FillSeedBankDefaults(app->mBoard, defaultSeeds);
            app->mBoard->mCutScene->EndSeedChooser();
        }

        // Advance Crazy Dave if still talking
        if (app->mCrazyDaveMessageIndex != -1)
        {
            app->AdvanceCrazyDaveText();
        }

        app->UpdateFrames();
    }
}

void PopulateRepresentativeScene(LawnApp* app, std::string_view canonicalScene)
{
    if (!app || !app->mBoard)
        return;

    Board* b = app->mBoard;

    if (canonicalScene == "day")
    {
        b->AddSunMoney(350);
        b->AddPlant(0, 0, SeedType::SEED_SUNFLOWER);
        b->AddPlant(0, 1, SeedType::SEED_SUNFLOWER);
        b->AddPlant(0, 2, SeedType::SEED_SUNFLOWER);
        b->AddPlant(0, 3, SeedType::SEED_SUNFLOWER);
        b->AddPlant(0, 4, SeedType::SEED_SUNFLOWER);
        b->AddPlant(1, 0, SeedType::SEED_PEASHOOTER);
        b->AddPlant(1, 1, SeedType::SEED_REPEATER);
        b->AddPlant(1, 2, SeedType::SEED_SNOWPEA);
        b->AddPlant(1, 3, SeedType::SEED_PEASHOOTER);
        b->AddPlant(1, 4, SeedType::SEED_REPEATER);
        b->AddPlant(3, 1, SeedType::SEED_WALLNUT);
        b->AddPlant(3, 2, SeedType::SEED_WALLNUT);
        b->AddPlant(3, 3, SeedType::SEED_WALLNUT);
        b->AddZombieInRow(ZombieType::ZOMBIE_NORMAL, 0, 1);
        b->AddZombieInRow(ZombieType::ZOMBIE_TRAFFIC_CONE, 1, 1);
        b->AddZombieInRow(ZombieType::ZOMBIE_PAIL, 2, 1);
        b->AddZombieInRow(ZombieType::ZOMBIE_NORMAL, 3, 1);
        b->AddZombieInRow(ZombieType::ZOMBIE_TRAFFIC_CONE, 4, 1);
        StepTicks(app, 180);
    }
    else if (canonicalScene == "night")
    {
        b->AddSunMoney(275);
        b->AddPlant(0, 0, SeedType::SEED_SUNSHROOM);
        b->AddPlant(0, 1, SeedType::SEED_SUNSHROOM);
        b->AddPlant(0, 2, SeedType::SEED_SUNSHROOM);
        b->AddPlant(0, 3, SeedType::SEED_SUNSHROOM);
        b->AddPlant(0, 4, SeedType::SEED_SUNSHROOM);
        b->AddPlant(1, 1, SeedType::SEED_FUMESHROOM);
        b->AddPlant(1, 2, SeedType::SEED_SCAREDYSHROOM);
        b->AddPlant(1, 3, SeedType::SEED_FUMESHROOM);
        b->AddPlant(2, 0, SeedType::SEED_PUFFSHROOM);
        b->AddPlant(2, 4, SeedType::SEED_PUFFSHROOM);
        b->AddZombieInRow(ZombieType::ZOMBIE_NORMAL, 1, 1);
        b->AddZombieInRow(ZombieType::ZOMBIE_NEWSPAPER, 2, 1);
        b->AddZombieInRow(ZombieType::ZOMBIE_DOOR, 3, 1);
        StepTicks(app, 160);
    }
    else if (canonicalScene == "pool")
    {
        b->AddSunMoney(450);
        for (int r : {0, 1, 4, 5})
        {
            b->AddPlant(0, r, SeedType::SEED_SUNFLOWER);
            b->AddPlant(1, r, SeedType::SEED_REPEATER);
        }
        for (int r : {2, 3})
        {
            b->AddPlant(0, r, SeedType::SEED_LILYPAD);
            b->AddPlant(0, r, SeedType::SEED_SUNFLOWER);
            b->AddPlant(1, r, SeedType::SEED_LILYPAD);
            b->AddPlant(1, r, SeedType::SEED_THREEPEATER);
            b->AddPlant(2, r, SeedType::SEED_LILYPAD);
            b->AddPlant(2, r, SeedType::SEED_TALLNUT);
        }
        b->AddZombieInRow(ZombieType::ZOMBIE_TRAFFIC_CONE, 1, 1);
        b->AddZombieInRow(ZombieType::ZOMBIE_DUCKY_TUBE, 2, 1);
        b->AddZombieInRow(ZombieType::ZOMBIE_SNORKEL, 3, 1);
        b->AddZombieInRow(ZombieType::ZOMBIE_PAIL, 4, 1);
        StepTicks(app, 180);
    }
    else if (canonicalScene == "fog")
    {
        b->AddSunMoney(325);
        for (int r : {0, 1, 4, 5})
        {
            b->AddPlant(0, r, SeedType::SEED_SUNSHROOM);
            b->AddPlant(1, r, SeedType::SEED_SPLITPEA);
        }
        b->AddPlant(3, 2, SeedType::SEED_LILYPAD);
        b->AddPlant(3, 2, SeedType::SEED_PLANTERN);
        b->AddPlant(2, 3, SeedType::SEED_SEASHROOM);
        b->AddPlant(2, 1, SeedType::SEED_MAGNETSHROOM);
        b->AddPlant(2, 4, SeedType::SEED_STARFRUIT);
        b->AddZombieInRow(ZombieType::ZOMBIE_JACK_IN_THE_BOX, 1, 1);
        b->AddZombieInRow(ZombieType::ZOMBIE_DUCKY_TUBE, 2, 1);
        b->AddZombieInRow(ZombieType::ZOMBIE_BALLOON, 3, 1);
        StepTicks(app, 160);
    }
    else if (canonicalScene == "roof")
    {
        b->AddSunMoney(400);
        for (int r = 0; r < 5; ++r)
        {
            b->AddPlant(0, r, SeedType::SEED_FLOWERPOT);
            b->AddPlant(0, r, SeedType::SEED_SUNFLOWER);
            b->AddPlant(1, r, SeedType::SEED_FLOWERPOT);
            b->AddPlant(1, r, (r % 2 == 0) ? SeedType::SEED_CABBAGEPULT : SeedType::SEED_KERNELPULT);
            b->AddPlant(2, r, SeedType::SEED_FLOWERPOT);
            b->AddPlant(2, r, SeedType::SEED_MELONPULT);
        }
        b->AddZombieInRow(ZombieType::ZOMBIE_TRAFFIC_CONE, 0, 1);
        b->AddZombieInRow(ZombieType::ZOMBIE_LADDER, 2, 1);
        b->AddZombieInRow(ZombieType::ZOMBIE_CATAPULT, 3, 1);
        StepTicks(app, 180);
    }
    else if (canonicalScene == "boss")
    {
        for (int r = 0; r < 5; ++r)
        {
            b->AddPlant(0, r, SeedType::SEED_FLOWERPOT);
            b->AddPlant(0, r, SeedType::SEED_MELONPULT);
            b->AddPlant(1, r, SeedType::SEED_FLOWERPOT);
            b->AddPlant(1, r, SeedType::SEED_KERNELPULT);
            b->AddPlant(2, r, SeedType::SEED_FLOWERPOT);
            b->AddPlant(2, r, SeedType::SEED_CABBAGEPULT);
        }
        // Advance enough ticks so Dr. Zomboss Zombot descends onto the roof
        StepTicks(app, 360);
    }
    else if (canonicalScene == "survival_endless")
    {
        b->AddSunMoney(2500);
        for (int r : {0, 1, 4, 5})
        {
            b->AddPlant(0, r, SeedType::SEED_TWINSUNFLOWER);
            b->AddPlant(1, r, SeedType::SEED_WINTERMELON);
            b->AddPlant(2, r, SeedType::SEED_GATLINGPEA);
            b->AddPlant(3, r, SeedType::SEED_TORCHWOOD);
            b->AddPlant(4, r, SeedType::SEED_TALLNUT);
        }
        for (int r : {2, 3})
        {
            b->AddPlant(0, r, SeedType::SEED_LILYPAD);
            b->AddPlant(0, r, SeedType::SEED_CATTAIL);
            b->AddPlant(1, r, SeedType::SEED_LILYPAD);
            b->AddPlant(1, r, SeedType::SEED_TWINSUNFLOWER);
            b->AddPlant(2, r, SeedType::SEED_LILYPAD);
            b->AddPlant(2, r, SeedType::SEED_GLOOMSHROOM);
            b->AddPlant(3, r, SeedType::SEED_LILYPAD);
            b->AddPlant(3, r, SeedType::SEED_WINTERMELON);
            b->AddPlant(4, r, SeedType::SEED_LILYPAD);
            b->AddPlant(4, r, SeedType::SEED_TALLNUT);
        }
        b->AddZombieInRow(ZombieType::ZOMBIE_GARGANTUAR, 0, 1);
        b->AddZombieInRow(ZombieType::ZOMBIE_FOOTBALL, 1, 1);
        b->AddZombieInRow(ZombieType::ZOMBIE_DOLPHIN_RIDER, 2, 1);
        b->AddZombieInRow(ZombieType::ZOMBIE_ZAMBONI, 4, 1);
        b->AddZombieInRow(ZombieType::ZOMBIE_PAIL, 5, 1);
        StepTicks(app, 180);
    }
    else
    {
        StepTicks(app, 90);
    }
}

bool EnterSceneForSnapshot(LawnApp* app, std::string_view rawScene, std::string& canonicalOut, std::string& outError)
{
    const std::string s = ToLowerAscii(rawScene);
    CloseActiveScreens(app);

    const std::vector<SeedType> daySeeds = {
        SeedType::SEED_SUNFLOWER, SeedType::SEED_PEASHOOTER, SeedType::SEED_WALLNUT,
        SeedType::SEED_REPEATER, SeedType::SEED_SNOWPEA, SeedType::SEED_CHERRYBOMB,
        SeedType::SEED_POTATOMINE, SeedType::SEED_CHOMPER
    };
    const std::vector<SeedType> nightSeeds = {
        SeedType::SEED_SUNSHROOM, SeedType::SEED_PUFFSHROOM, SeedType::SEED_FUMESHROOM,
        SeedType::SEED_SCAREDYSHROOM, SeedType::SEED_GRAVEBUSTER, SeedType::SEED_HYPNOSHROOM,
        SeedType::SEED_ICESHROOM, SeedType::SEED_DOOMSHROOM
    };
    const std::vector<SeedType> poolSeeds = {
        SeedType::SEED_SUNFLOWER, SeedType::SEED_LILYPAD, SeedType::SEED_REPEATER,
        SeedType::SEED_THREEPEATER, SeedType::SEED_TALLNUT, SeedType::SEED_SQUASH,
        SeedType::SEED_JALAPENO, SeedType::SEED_TORCHWOOD
    };
    const std::vector<SeedType> fogSeeds = {
        SeedType::SEED_SUNSHROOM, SeedType::SEED_LILYPAD, SeedType::SEED_PLANTERN,
        SeedType::SEED_SEASHROOM, SeedType::SEED_SPLITPEA, SeedType::SEED_STARFRUIT,
        SeedType::SEED_MAGNETSHROOM, SeedType::SEED_BLOVER
    };
    const std::vector<SeedType> roofSeeds = {
        SeedType::SEED_FLOWERPOT, SeedType::SEED_SUNFLOWER, SeedType::SEED_CABBAGEPULT,
        SeedType::SEED_KERNELPULT, SeedType::SEED_MELONPULT, SeedType::SEED_UMBRELLA,
        SeedType::SEED_JALAPENO, SeedType::SEED_SQUASH
    };
    const std::vector<SeedType> endlessSeeds = {
        SeedType::SEED_TWINSUNFLOWER, SeedType::SEED_LILYPAD, SeedType::SEED_WINTERMELON,
        SeedType::SEED_GLOOMSHROOM, SeedType::SEED_CATTAIL, SeedType::SEED_GATLINGPEA,
        SeedType::SEED_TORCHWOOD, SeedType::SEED_TALLNUT
    };

    if (s == "title" || s == "menu" || s == "main_menu")
    {
        canonicalOut = "title";
        app->ShowGameSelector();
        StepTicks(app, 60);
        return true;
    }

    if (s == "day" || s == "adventure_day" || s == "1-1")
    {
        canonicalOut = "day";
        if (app->mPlayerInfo) app->mPlayerInfo->SetLevel(8); // 1-8: full 5-lane lawn + classic zombies
        app->PreNewGame(GameMode::GAMEMODE_ADVENTURE, false);
        FastForwardIntoPlaying(app, daySeeds);
        PopulateRepresentativeScene(app, canonicalOut);
        return true;
    }

    if (s == "night" || s == "adventure_night" || s == "2-1")
    {
        canonicalOut = "night";
        if (app->mPlayerInfo) app->mPlayerInfo->SetLevel(14); // 2-4 night lawn
        app->PreNewGame(GameMode::GAMEMODE_ADVENTURE, false);
        FastForwardIntoPlaying(app, nightSeeds);
        PopulateRepresentativeScene(app, canonicalOut);
        return true;
    }

    if (s == "pool" || s == "adventure_pool" || s == "3-1")
    {
        canonicalOut = "pool";
        if (app->mPlayerInfo) app->mPlayerInfo->SetLevel(23); // 3-3 daytime pool
        app->PreNewGame(GameMode::GAMEMODE_ADVENTURE, false);
        FastForwardIntoPlaying(app, poolSeeds);
        PopulateRepresentativeScene(app, canonicalOut);
        return true;
    }

    if (s == "fog" || s == "adventure_fog" || s == "4-1")
    {
        canonicalOut = "fog";
        if (app->mPlayerInfo) app->mPlayerInfo->SetLevel(33); // 4-3 night fog pool
        app->PreNewGame(GameMode::GAMEMODE_ADVENTURE, false);
        FastForwardIntoPlaying(app, fogSeeds);
        PopulateRepresentativeScene(app, canonicalOut);
        return true;
    }

    if (s == "roof" || s == "adventure_roof" || s == "5-1")
    {
        canonicalOut = "roof";
        if (app->mPlayerInfo) app->mPlayerInfo->SetLevel(43); // 5-3 daytime roof
        app->PreNewGame(GameMode::GAMEMODE_ADVENTURE, false);
        FastForwardIntoPlaying(app, roofSeeds);
        PopulateRepresentativeScene(app, canonicalOut);
        return true;
    }

    if (s == "boss" || s == "zomboss" || s == "adventure_boss" || s == "5-10")
    {
        canonicalOut = "boss";
        if (app->mPlayerInfo) app->mPlayerInfo->SetLevel(50); // 5-10 Dr. Zomboss
        app->PreNewGame(GameMode::GAMEMODE_ADVENTURE, false);
        FastForwardIntoPlaying(app, roofSeeds);
        PopulateRepresentativeScene(app, canonicalOut);
        return true;
    }

    if (s == "minigames" || s == "minigame_select")
    {
        canonicalOut = "minigames";
        app->ShowChallengeScreen(ChallengePage::CHALLENGE_PAGE_CHALLENGE);
        StepTicks(app, 30);
        return true;
    }

    if (s == "minigame_bowling" || s == "bowling")
    {
        canonicalOut = "minigame_bowling";
        app->PreNewGame(GameMode::GAMEMODE_CHALLENGE_WALLNUT_BOWLING, false);
        FastForwardIntoPlaying(app, daySeeds);
        StepTicks(app, 180);
        return true;
    }

    if (s == "vasebreaker" || s == "scary_potter")
    {
        canonicalOut = "vasebreaker";
        app->PreNewGame(GameMode::GAMEMODE_SCARY_POTTER_1, false);
        FastForwardIntoPlaying(app, daySeeds);
        StepTicks(app, 120);
        return true;
    }

    if (s == "izombie" || s == "i_zombie")
    {
        canonicalOut = "izombie";
        app->PreNewGame(GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_1, false);
        FastForwardIntoPlaying(app, daySeeds);
        StepTicks(app, 120);
        return true;
    }

    if (s == "survival_endless" || s == "endless" || s == "pool_endless")
    {
        canonicalOut = "survival_endless";
        app->PreNewGame(GameMode::GAMEMODE_SURVIVAL_ENDLESS_STAGE_3, false);
        FastForwardIntoPlaying(app, endlessSeeds);
        PopulateRepresentativeScene(app, canonicalOut);
        return true;
    }

    if (s == "zengarden" || s == "zen_garden")
    {
        canonicalOut = "zengarden";
        app->PreNewGame(GameMode::GAMEMODE_CHALLENGE_ZEN_GARDEN, false);
        FastForwardIntoPlaying(app, daySeeds);
        StepTicks(app, 120);
        return true;
    }

    if (s == "tree" || s == "tree_of_wisdom")
    {
        canonicalOut = "tree";
        app->PreNewGame(GameMode::GAMEMODE_TREE_OF_WISDOM, false);
        FastForwardIntoPlaying(app, daySeeds);
        StepTicks(app, 120);
        return true;
    }

    if (s == "almanac" || s == "almanac_plants")
    {
        canonicalOut = "almanac";
        app->ShowGameSelector();
        StepTicks(app, 10);
        AlmanacDialog* dlg = app->DoAlmanacDialog(SeedType::SEED_PEASHOOTER, ZombieType::ZOMBIE_INVALID);
        if (dlg)
        {
            dlg->SetPage(AlmanacPage::ALMANAC_PAGE_PLANTS);
            dlg->ShowPlant(SeedType::SEED_SUNFLOWER);
        }
        StepTicks(app, 45);
        return true;
    }

    if (s == "almanac_zombies")
    {
        canonicalOut = "almanac_zombies";
        app->ShowGameSelector();
        StepTicks(app, 10);
        AlmanacDialog* dlg = app->DoAlmanacDialog(SeedType::SEED_NONE, ZombieType::ZOMBIE_NORMAL);
        if (dlg)
        {
            dlg->SetPage(AlmanacPage::ALMANAC_PAGE_ZOMBIES);
            dlg->ShowZombie(ZombieType::ZOMBIE_NORMAL);
        }
        StepTicks(app, 45);
        return true;
    }

    if (s == "shop" || s == "store")
    {
        canonicalOut = "shop";
        app->ShowGameSelector();
        StepTicks(app, 10);
        StoreScreen* store = app->ShowStoreScreen();
        if (store)
        {
            store->mHatchOpen = true;
            store->mHatchTimer = 0;
        }
        StepTicks(app, 90);
        return true;
    }

    if (s == "puzzle_select")
    {
        canonicalOut = "puzzle_select";
        app->ShowChallengeScreen(ChallengePage::CHALLENGE_PAGE_PUZZLE);
        StepTicks(app, 30);
        return true;
    }

    if (s == "survival_select")
    {
        canonicalOut = "survival_select";
        app->ShowChallengeScreen(ChallengePage::CHALLENGE_PAGE_SURVIVAL);
        StepTicks(app, 30);
        return true;
    }

    if (const StageEntry* stage = StageCatalog::FindByQuery(s))
    {
        canonicalOut = stage->slug;
        if (!StageCatalog::ExecuteJumpOnMainLoop(app, stage->id, gConfig.endlessFlags))
        {
            outError = "Failed to jump to stage: " + std::string(stage->slug);
            return false;
        }
        if (app->mBoard != nullptr &&
            stage->subKind != StageSubKind::ZenGardenMain &&
            stage->subKind != StageSubKind::ZenGardenMushroom &&
            stage->subKind != StageSubKind::ZenGardenAquarium &&
            stage->subKind != StageSubKind::TreeOfWisdom)
        {
            const std::vector<SeedType>& seedSet =
                (stage->category == StageCategory::AdventureRoof) ? roofSeeds :
                (stage->category == StageCategory::AdventurePool || stage->category == StageCategory::Survival) ? endlessSeeds :
                daySeeds;
            FastForwardIntoPlaying(app, seedSet);
            if (gConfig.endlessFlags >= 0 && app->mGameMode == GameMode::GAMEMODE_SURVIVAL_ENDLESS_STAGE_3)
            {
                StageCatalog::ApplySurvivalEndlessFlags(app, gConfig.endlessFlags, true);
            }
            StepTicks(app, 180);
        }
        else
        {
            StepTicks(app, 90);
        }
        return true;
    }

    outError = "Unknown snapshot scene: " + std::string(rawScene);
    return false;
}

int RunSelfTest(LawnApp* app)
{
    const auto t0 = std::chrono::steady_clock::now();
    std::string err;
    if (!EnsureResourcesLoaded(app, err))
    {
        std::cout << "{\"command\":\"self-test\",\"status\":\"FAIL\",\"error\":\""
                  << JsonEscape(err) << "\"}\n";
        return 1;
    }

    // Verify GL interface, widget manager, and main.pak access
    bool glOk = (app->mGLInterface != nullptr);
    bool wmOk = (app->mWidgetManager != nullptr);
    bool pakOk = false;
    if (auto f = OpenPakFile("sounds/mainmusic.mo3", "rb"))
    {
        pakOk = true;
    }

    StepTicks(app, 15);
    bool drawn = false;
    if (wmOk)
    {
        app->mWidgetManager->MarkAllDirty();
        drawn = app->mWidgetManager->DrawScreen();
    }

    const auto elapsedMs = std::chrono::duration_cast<std::chrono::milliseconds>(
        std::chrono::steady_clock::now() - t0).count();

    const bool ok = glOk && wmOk && pakOk && !app->mShutdown;
    std::cout << "{"
              << "\"command\":\"self-test\","
              << "\"status\":\"" << (ok ? "PASS" : "FAIL") << "\","
              << "\"gl_ready\":" << (glOk ? "true" : "false") << ","
              << "\"widget_manager_ready\":" << (wmOk ? "true" : "false") << ","
              << "\"pak_accessible\":" << (pakOk ? "true" : "false") << ","
              << "\"drawn\":" << (drawn ? "true" : "false") << ","
              << "\"elapsed_ms\":" << elapsedMs
              << "}\n";
    return ok ? 0 : 1;
}

int RunSnapshot(LawnApp* app)
{
    if (gConfig.outPath.empty())
    {
        std::cerr << "Error: --snapshot requires an output path (--out <path.png>)\n";
        return 2;
    }

    std::string err;
    if (!EnsureResourcesLoaded(app, err))
    {
        std::cout << "{\"command\":\"snapshot\",\"status\":\"FAIL\",\"error\":\""
                  << JsonEscape(err) << "\"}\n";
        return 1;
    }

    if (!gConfig.cheatCsv.empty())
    {
        CheatManager::ApplyCheatCsvSpec(app, gConfig.cheatCsv);
    }

    std::string canonical;
    if (!EnterSceneForSnapshot(app, gConfig.scene, canonical, err))
    {
        std::cout << "{\"command\":\"snapshot\",\"status\":\"FAIL\",\"scene\":\""
                  << JsonEscape(gConfig.scene) << "\",\"error\":\""
                  << JsonEscape(err) << "\"}\n";
        return 2;
    }

    if (!gConfig.cheatCsv.empty())
    {
        CheatManager::ApplyCheatCsvSpec(app, gConfig.cheatCsv);
        StepTicks(app, 20);
    }
    if (gConfig.endlessFlags >= 0 && app->mBoard && app->mGameMode == GameMode::GAMEMODE_SURVIVAL_ENDLESS_STAGE_3)
    {
        StageCatalog::ApplySurvivalEndlessFlags(app, gConfig.endlessFlags, true);
        StepTicks(app, 20);
    }

    const int clampedScale = std::clamp(gConfig.scale, 1, 4);
    if (!HeadlessDriver::CaptureOffscreenPNG(app, gConfig.outPath, clampedScale, err))
    {
        std::cout << "{\"command\":\"snapshot\",\"status\":\"FAIL\",\"scene\":\""
                  << JsonEscape(canonical) << "\",\"out\":\""
                  << JsonEscape(gConfig.outPath) << "\",\"error\":\""
                  << JsonEscape(err) << "\"}\n";
        return 1;
    }

    std::cout << "{"
              << "\"command\":\"snapshot\","
              << "\"status\":\"PASS\","
              << "\"scene\":\"" << JsonEscape(canonical) << "\","
              << "\"out\":\"" << JsonEscape(gConfig.outPath) << "\","
              << "\"width\":" << (800 * clampedScale) << ","
              << "\"height\":" << (600 * clampedScale) << ","
              << "\"scale\":" << clampedScale
              << "}\n";
    return 0;
}

int RunVerifyModes(LawnApp* app)
{
    const auto t0 = std::chrono::steady_clock::now();
    std::string err;
    if (!EnsureResourcesLoaded(app, err))
    {
        std::cout << "{\"command\":\"verify-modes\",\"status\":\"FAIL\",\"error\":\""
                  << JsonEscape(err) << "\"}\n";
        return 1;
    }

    struct ModeCheck
    {
        std::string name;
        GameMode mode;
        int adventureLevel; // >0 only for adventure
    };

    std::vector<ModeCheck> checks;
    // 1. All 50 Adventure Levels (1-1 through 5-10)
    for (int lvl = 1; lvl <= 50; ++lvl)
    {
        const int area = (lvl - 1) / 10 + 1;
        const int sub = (lvl - 1) % 10 + 1;
        checks.push_back({"adventure_" + std::to_string(area) + "_" + std::to_string(sub),
                          GameMode::GAMEMODE_ADVENTURE, lvl});
    }

    // 2. All 20 Mini-Games
    const std::pair<const char*, GameMode> minigames[20] = {
        {"minigame_01_zombotany", GameMode::GAMEMODE_CHALLENGE_WAR_AND_PEAS},
        {"minigame_02_wallnut_bowling", GameMode::GAMEMODE_CHALLENGE_WALLNUT_BOWLING},
        {"minigame_03_slot_machine", GameMode::GAMEMODE_CHALLENGE_SLOT_MACHINE},
        {"minigame_04_raining_seeds", GameMode::GAMEMODE_CHALLENGE_RAINING_SEEDS},
        {"minigame_05_beghouled", GameMode::GAMEMODE_CHALLENGE_BEGHOULED},
        {"minigame_06_invisighoul", GameMode::GAMEMODE_CHALLENGE_INVISIGHOUL},
        {"minigame_07_seeing_stars", GameMode::GAMEMODE_CHALLENGE_SEEING_STARS},
        {"minigame_08_zombiquarium", GameMode::GAMEMODE_CHALLENGE_ZOMBIQUARIUM},
        {"minigame_09_beghouled_twist", GameMode::GAMEMODE_CHALLENGE_BEGHOULED_TWIST},
        {"minigame_10_little_trouble", GameMode::GAMEMODE_CHALLENGE_LITTLE_TROUBLE},
        {"minigame_11_portal_combat", GameMode::GAMEMODE_CHALLENGE_PORTAL_COMBAT},
        {"minigame_12_column", GameMode::GAMEMODE_CHALLENGE_COLUMN},
        {"minigame_13_bobsled_bonanza", GameMode::GAMEMODE_CHALLENGE_BOBSLED_BONANZA},
        {"minigame_14_speed", GameMode::GAMEMODE_CHALLENGE_SPEED},
        {"minigame_15_whack_a_zombie", GameMode::GAMEMODE_CHALLENGE_WHACK_A_ZOMBIE},
        {"minigame_16_last_stand", GameMode::GAMEMODE_CHALLENGE_LAST_STAND},
        {"minigame_17_zombotany_2", GameMode::GAMEMODE_CHALLENGE_WAR_AND_PEAS_2},
        {"minigame_18_wallnut_bowling_2", GameMode::GAMEMODE_CHALLENGE_WALLNUT_BOWLING_2},
        {"minigame_19_pogo_party", GameMode::GAMEMODE_CHALLENGE_POGO_PARTY},
        {"minigame_20_final_boss", GameMode::GAMEMODE_CHALLENGE_FINAL_BOSS}
    };
    for (const auto& [name, mode] : minigames)
        checks.push_back({name, mode, 0});

    // 3. All 20 Puzzle Modes (10 Vasebreaker + 10 I, Zombie)
    const GameMode vaseModes[10] = {
        GameMode::GAMEMODE_SCARY_POTTER_1, GameMode::GAMEMODE_SCARY_POTTER_2,
        GameMode::GAMEMODE_SCARY_POTTER_3, GameMode::GAMEMODE_SCARY_POTTER_4,
        GameMode::GAMEMODE_SCARY_POTTER_5, GameMode::GAMEMODE_SCARY_POTTER_6,
        GameMode::GAMEMODE_SCARY_POTTER_7, GameMode::GAMEMODE_SCARY_POTTER_8,
        GameMode::GAMEMODE_SCARY_POTTER_9, GameMode::GAMEMODE_SCARY_POTTER_ENDLESS
    };
    for (int i = 0; i < 10; ++i)
    {
        std::string n = (i < 9) ? ("puzzle_vasebreaker_" + std::to_string(i + 1)) : "puzzle_vasebreaker_endless";
        checks.push_back({n, vaseModes[i], 0});
    }

    const GameMode izModes[10] = {
        GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_1, GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_2,
        GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_3, GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_4,
        GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_5, GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_6,
        GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_7, GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_8,
        GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_9, GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_ENDLESS
    };
    for (int i = 0; i < 10; ++i)
    {
        std::string n = (i < 9) ? ("puzzle_izombie_" + std::to_string(i + 1)) : "puzzle_izombie_endless";
        checks.push_back({n, izModes[i], 0});
    }

    // 4. All 11 Survival Modes (5 Normal + 5 Hard + Pool Endless)
    const std::pair<const char*, GameMode> survivals[11] = {
        {"survival_normal_1_day", GameMode::GAMEMODE_SURVIVAL_NORMAL_STAGE_1},
        {"survival_normal_2_night", GameMode::GAMEMODE_SURVIVAL_NORMAL_STAGE_2},
        {"survival_normal_3_pool", GameMode::GAMEMODE_SURVIVAL_NORMAL_STAGE_3},
        {"survival_normal_4_fog", GameMode::GAMEMODE_SURVIVAL_NORMAL_STAGE_4},
        {"survival_normal_5_roof", GameMode::GAMEMODE_SURVIVAL_NORMAL_STAGE_5},
        {"survival_hard_1_day", GameMode::GAMEMODE_SURVIVAL_HARD_STAGE_1},
        {"survival_hard_2_night", GameMode::GAMEMODE_SURVIVAL_HARD_STAGE_2},
        {"survival_hard_3_pool", GameMode::GAMEMODE_SURVIVAL_HARD_STAGE_3},
        {"survival_hard_4_fog", GameMode::GAMEMODE_SURVIVAL_HARD_STAGE_4},
        {"survival_hard_5_roof", GameMode::GAMEMODE_SURVIVAL_HARD_STAGE_5},
        {"survival_endless_pool", GameMode::GAMEMODE_SURVIVAL_ENDLESS_STAGE_3}
    };
    for (const auto& [name, mode] : survivals)
        checks.push_back({name, mode, 0});

    // 5. Zen Garden & Tree of Wisdom
    checks.push_back({"zen_garden", GameMode::GAMEMODE_CHALLENGE_ZEN_GARDEN, 0});
    checks.push_back({"tree_of_wisdom", GameMode::GAMEMODE_TREE_OF_WISDOM, 0});

    int passed = 0;
    int failed = 0;
    std::vector<std::string> failedNames;

    for (const ModeCheck& mc : checks)
    {
        CloseActiveScreens(app);
        if (mc.adventureLevel > 0 && app->mPlayerInfo)
        {
            app->mPlayerInfo->SetLevel(mc.adventureLevel);
        }

        app->PreNewGame(mc.mode, false);
        StepTicks(app, 8);
        if (app->mWidgetManager)
        {
            app->mWidgetManager->MarkAllDirty();
            app->mWidgetManager->DrawScreen();
        }

        if (app->mBoard != nullptr && !app->mShutdown)
        {
            ++passed;
        }
        else
        {
            ++failed;
            failedNames.push_back(mc.name);
        }
    }

    // 5b. Verify Mushroom Garden & Aquarium Garden via StageCatalog::ExecuteJumpOnMainLoop
    for (const char* gSlug : {"mushroom-garden", "aquarium-garden"})
    {
        const StageEntry* ge = StageCatalog::FindByQuery(gSlug);
        if (ge && StageCatalog::ExecuteJumpOnMainLoop(app, ge->id, -1) && app->mBoard != nullptr && !app->mShutdown)
        {
            StepTicks(app, 8);
            ++passed;
        }
        else
        {
            ++failed;
            failedNames.push_back(gSlug);
        }
    }

    // 6. Verify Almanac (Plants + Zombies) and Crazy Dave's Shop
    {
        CloseActiveScreens(app);
        app->ShowGameSelector();
        AlmanacDialog* almanac = app->DoAlmanacDialog(SeedType::SEED_PEASHOOTER, ZombieType::ZOMBIE_INVALID);
        StepTicks(app, 10);
        if (almanac)
        {
            almanac->SetPage(AlmanacPage::ALMANAC_PAGE_ZOMBIES);
            StepTicks(app, 10);
            ++passed;
        }
        else
        {
            ++failed;
            failedNames.push_back("almanac_dialog");
        }
    }
    {
        CloseActiveScreens(app);
        app->ShowGameSelector();
        StoreScreen* store = app->ShowStoreScreen();
        StepTicks(app, 15);
        if (store)
        {
            ++passed;
        }
        else
        {
            ++failed;
            failedNames.push_back("dave_shop");
        }
    }

    CloseActiveScreens(app);
    const auto elapsedMs = std::chrono::duration_cast<std::chrono::milliseconds>(
        std::chrono::steady_clock::now() - t0).count();

    std::cout << "{"
              << "\"command\":\"verify-modes\","
              << "\"status\":\"" << (failed == 0 ? "PASS" : "FAIL") << "\","
              << "\"total\":" << (passed + failed) << ","
              << "\"passed\":" << passed << ","
              << "\"failed\":" << failed << ","
              << "\"elapsed_ms\":" << elapsedMs << ","
              << "\"failed_modes\":[";
    for (size_t i = 0; i < failedNames.size(); ++i)
    {
        if (i > 0) std::cout << ",";
        std::cout << "\"" << JsonEscape(failedNames[i]) << "\"";
    }
    std::cout << "]}\n";
    return failed == 0 ? 0 : 1;
}

int RunSimulate(LawnApp* app)
{
    const auto t0 = std::chrono::steady_clock::now();
    std::string err;
    if (!EnsureResourcesLoaded(app, err))
    {
        std::cout << "{\"command\":\"simulate\",\"status\":\"FAIL\",\"error\":\""
                  << JsonEscape(err) << "\"}\n";
        return 1;
    }

    CloseActiveScreens(app);
    if (app->mPlayerInfo)
        app->mPlayerInfo->SetLevel(8); // 1-8 full 5-lane day lawn

    app->PreNewGame(GameMode::GAMEMODE_ADVENTURE, false);
    const std::vector<SeedType> seeds = {
        SeedType::SEED_SUNFLOWER, SeedType::SEED_PEASHOOTER, SeedType::SEED_WALLNUT,
        SeedType::SEED_REPEATER, SeedType::SEED_SNOWPEA, SeedType::SEED_CHERRYBOMB
    };
    FastForwardIntoPlaying(app, seeds);

    Board* board = app->mBoard;
    if (!board)
    {
        std::cout << "{\"command\":\"simulate\",\"status\":\"FAIL\",\"error\":\"Board null after PreNewGame\"}\n";
        return 1;
    }

    const int sunBefore = board->mSunMoney;
    board->AddSunMoney(500);
    const bool sunOk = (board->mSunMoney >= sunBefore + 500);

    // Plant sunflowers, shooters, and wall-nuts
    Plant* p1 = board->AddPlant(0, 2, SeedType::SEED_SUNFLOWER);
    Plant* p2 = board->AddPlant(1, 2, SeedType::SEED_REPEATER);
    Plant* p3 = board->AddPlant(2, 2, SeedType::SEED_PEASHOOTER);
    Plant* p4 = board->AddPlant(4, 2, SeedType::SEED_WALLNUT);
    const bool plantsOk = (p1 && p2 && p3 && p4 && board->mPlants.mSize >= 4);

    // Spawn zombies in row 2 inside the active firing range and simulate combat ticks
    Zombie* z1 = board->AddZombieInRow(ZombieType::ZOMBIE_NORMAL, 2, 1);
    Zombie* z2 = board->AddZombieInRow(ZombieType::ZOMBIE_TRAFFIC_CONE, 2, 1);
    if (z1) z1->mPosX = 620.0f;
    if (z2) z2->mPosX = 680.0f;
    const bool zombiesSpawned = (z1 != nullptr && z2 != nullptr);

    unsigned int maxProjectilesSeen = 0;
    const int simTicks = std::max(400, gConfig.benchFrames);
    for (int t = 0; t < simTicks; ++t)
    {
        app->UpdateFrames();
        if (board->mProjectiles.mSize > maxProjectilesSeen)
            maxProjectilesSeen = board->mProjectiles.mSize;
        if (app->mShutdown)
            break;
    }
    const bool combatFired = (maxProjectilesSeen > 0);

    // Also smoke-simulate Vasebreaker and I, Zombie
    CloseActiveScreens(app);
    app->PreNewGame(GameMode::GAMEMODE_SCARY_POTTER_1, false);
    FastForwardIntoPlaying(app, seeds);
    StepTicks(app, 60);
    const bool vaseOk = (app->mBoard != nullptr && app->mBoard->mGridItems.mSize > 0);

    CloseActiveScreens(app);
    app->PreNewGame(GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_1, false);
    FastForwardIntoPlaying(app, seeds);
    StepTicks(app, 60);
    const bool izombieOk = (app->mBoard != nullptr && app->mBoard->mPlants.mSize > 0);

    CloseActiveScreens(app);
    const auto elapsedMs = std::chrono::duration_cast<std::chrono::milliseconds>(
        std::chrono::steady_clock::now() - t0).count();

    const bool ok = sunOk && plantsOk && zombiesSpawned && combatFired && vaseOk && izombieOk && !app->mShutdown;
    std::cout << "{"
              << "\"command\":\"simulate\","
              << "\"status\":\"" << (ok ? "PASS" : "FAIL") << "\","
              << "\"sun_ok\":" << (sunOk ? "true" : "false") << ","
              << "\"plants_ok\":" << (plantsOk ? "true" : "false") << ","
              << "\"zombies_spawned\":" << (zombiesSpawned ? "true" : "false") << ","
              << "\"combat_fired\":" << (combatFired ? "true" : "false") << ","
              << "\"max_projectiles\":" << maxProjectilesSeen << ","
              << "\"vasebreaker_ok\":" << (vaseOk ? "true" : "false") << ","
              << "\"izombie_ok\":" << (izombieOk ? "true" : "false") << ","
              << "\"ticks\":" << simTicks << ","
              << "\"elapsed_ms\":" << elapsedMs
              << "}\n";
    return ok ? 0 : 1;
}

int RunAudioCheck(LawnApp* app)
{
    const auto t0 = std::chrono::steady_clock::now();
    std::string err;
    if (!EnsureResourcesLoaded(app, err))
    {
        std::cout << "{\"command\":\"audio-check\",\"status\":\"FAIL\",\"error\":\""
                  << JsonEscape(err) << "\"}\n";
        return 1;
    }

    // 1. Read & offline-decode sounds/mainmusic.mo3 with libopenmpt
    bool mo3Loaded = false;
    int numOrders = 0;
    int numChannels = 0;
    int nonSilentOrders = 0;
    bool pcmFinite = true;

    if (auto pakFile = OpenPakFile("sounds/mainmusic.mo3", "rb"))
    {
        p_fseek(pakFile.get(), 0, SEEK_END);
        const int sz = p_ftell(pakFile.get());
        p_fseek(pakFile.get(), 0, SEEK_SET);
        if (sz > 0)
        {
            std::vector<uint8_t> buf(static_cast<size_t>(sz));
            if (p_fread(buf.data(), 1, sz, pakFile.get()) == static_cast<size_t>(sz))
            {
                openmpt_module* mod = openmpt_module_create_from_memory2(
                    buf.data(), buf.size(),
                    nullptr, nullptr, nullptr, nullptr,
                    nullptr, nullptr, nullptr);
                if (mod)
                {
                    mo3Loaded = true;
                    numOrders = openmpt_module_get_num_orders(mod);
                    numChannels = openmpt_module_get_num_channels(mod);

                    // Sample key order offsets across Laura Shigihara's soundtrack
                    const int sampleOrders[] = {0, 29, 55, 86, 118, 122, 152, 158, 178, 220};
                    std::array<float, 2048 * 2> pcm{};
                    for (int ord : sampleOrders)
                    {
                        if (ord >= numOrders)
                            continue;
                        openmpt_module_set_position_order_row(mod, ord, 0);
                        size_t frames = openmpt_module_read_interleaved_float_stereo(mod, 44100, 2048, pcm.data());
                        double peak = 0.0;
                        for (size_t i = 0; i < frames * 2; ++i)
                        {
                            if (!std::isfinite(pcm[i]))
                            {
                                pcmFinite = false;
                                break;
                            }
                            peak = std::max(peak, std::abs(static_cast<double>(pcm[i])));
                        }
                        if (peak > 1e-4)
                            ++nonSilentOrders;
                    }
                    openmpt_module_destroy(mod);
                }
            }
        }
    }

    // 2. Verify credits OGG (ZombiesOnYourLawn.ogg) header magic
    bool creditsOggOk = false;
    if (auto oggFile = OpenPakFile("sounds/ZombiesOnYourLawn.ogg", "rb"))
    {
        char magic[4] = {};
        if (p_fread(magic, 1, 4, oggFile.get()) == 4)
        {
            creditsOggOk = (std::memcmp(magic, "OggS", 4) == 0);
        }
    }

    // 3. Verify representative SFX files inside main.pak
    const char* requiredSfx[] = {
        "sounds/buttonclick.ogg",
        "sounds/plant.ogg",
        "sounds/splat.ogg",
        "sounds/points.ogg",
        "sounds/chomp.ogg",
        "sounds/awooga.ogg",
        "sounds/groan.ogg"
    };
    int sfxFound = 0;
    const int sfxTotal = static_cast<int>(sizeof(requiredSfx) / sizeof(requiredSfx[0]));
    for (const char* path : requiredSfx)
    {
        if (auto f = OpenPakFile(path, "rb"))
            ++sfxFound;
    }

    const auto elapsedMs = std::chrono::duration_cast<std::chrono::milliseconds>(
        std::chrono::steady_clock::now() - t0).count();

    const bool ok = mo3Loaded && numOrders > 100 && nonSilentOrders >= 5 && pcmFinite && creditsOggOk && (sfxFound == sfxTotal);
    std::cout << "{"
              << "\"command\":\"audio-check\","
              << "\"status\":\"" << (ok ? "PASS" : "FAIL") << "\","
              << "\"mo3_loaded\":" << (mo3Loaded ? "true" : "false") << ","
              << "\"mo3_orders\":" << numOrders << ","
              << "\"mo3_channels\":" << numChannels << ","
              << "\"mo3_non_silent_samples\":" << nonSilentOrders << ","
              << "\"pcm_finite\":" << (pcmFinite ? "true" : "false") << ","
              << "\"credits_ogg_ok\":" << (creditsOggOk ? "true" : "false") << ","
              << "\"sfx_found\":" << sfxFound << ","
              << "\"sfx_total\":" << sfxTotal << ","
              << "\"elapsed_ms\":" << elapsedMs
              << "}\n";
    return ok ? 0 : 1;
}

int RunBench(LawnApp* app)
{
    std::string err;
    if (!EnsureResourcesLoaded(app, err))
    {
        std::cout << "{\"command\":\"bench\",\"status\":\"FAIL\",\"error\":\""
                  << JsonEscape(err) << "\"}\n";
        return 1;
    }

    std::string canonical;
    if (!EnterSceneForSnapshot(app, "survival_endless", canonical, err))
    {
        std::cout << "{\"command\":\"bench\",\"status\":\"FAIL\",\"error\":\""
                  << JsonEscape(err) << "\"}\n";
        return 1;
    }

    const int logicFrames = std::max(60, gConfig.benchFrames);
    const auto tLogic0 = std::chrono::steady_clock::now();
    StepTicks(app, logicFrames);
    const auto tLogic1 = std::chrono::steady_clock::now();
    const double logicMs = std::chrono::duration<double, std::milli>(tLogic1 - tLogic0).count();
    const double logicFps = (logicMs > 0.0) ? (logicFrames * 1000.0 / logicMs) : 0.0;

    // Benchmark offscreen FBO draw throughput at 1x (800x600)
    const int renderFrames = 60;
    double renderMs = 0.0;
    if (app->mGLInterface && app->mWidgetManager)
    {
        GLint prevFbo = 0;
        GLint prevViewport[4] = {0, 0, 800, 600};
        glGetIntegerv(GL_FRAMEBUFFER_BINDING, &prevFbo);
        glGetIntegerv(GL_VIEWPORT, prevViewport);

        GLuint fbo = 0, tex = 0;
        glGenFramebuffers(1, &fbo);
        glGenTextures(1, &tex);
        glBindTexture(GL_TEXTURE_2D, tex);
        glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, 800, 600, 0, GL_RGBA, GL_UNSIGNED_BYTE, nullptr);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
        glBindFramebuffer(GL_FRAMEBUFFER, fbo);
        glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, tex, 0);

        if (glCheckFramebufferStatus(GL_FRAMEBUFFER) == GL_FRAMEBUFFER_COMPLETE)
        {
            const auto tRend0 = std::chrono::steady_clock::now();
            for (int i = 0; i < renderFrames; ++i)
            {
                glViewport(0, 0, 800, 600);
                glClearColor(0.f, 0.f, 0.f, 1.f);
                glClear(GL_COLOR_BUFFER_BIT);
                app->mWidgetManager->MarkAllDirty();
                app->mWidgetManager->DrawScreen();
                app->mGLInterface->UpdateViewport();
                app->UpdateFrames();
            }
            glFinish();
            const auto tRend1 = std::chrono::steady_clock::now();
            renderMs = std::chrono::duration<double, std::milli>(tRend1 - tRend0).count();
        }

        glBindFramebuffer(GL_FRAMEBUFFER, static_cast<GLuint>(prevFbo));
        glDeleteFramebuffers(1, &fbo);
        glDeleteTextures(1, &tex);
        glViewport(prevViewport[0], prevViewport[1], prevViewport[2], prevViewport[3]);
        app->mGLInterface->UpdateViewport();
    }

    const double renderFps = (renderMs > 0.0) ? (renderFrames * 1000.0 / renderMs) : 0.0;
    const bool ok = !app->mShutdown && logicFps > 0.0;

    std::cout << "{"
              << "\"command\":\"bench\","
              << "\"status\":\"" << (ok ? "PASS" : "FAIL") << "\","
              << "\"scene\":\"" << JsonEscape(canonical) << "\","
              << "\"logic_frames\":" << logicFrames << ","
              << "\"logic_ms\":" << logicMs << ","
              << "\"logic_fps\":" << logicFps << ","
              << "\"render_frames\":" << renderFrames << ","
              << "\"render_ms\":" << renderMs << ","
              << "\"render_fps\":" << renderFps
              << "}\n";
    return ok ? 0 : 1;
}

int RunSnapshotPanel(LawnApp* app)
{
    if (gConfig.outPath.empty())
    {
        std::cerr << "Error: --snapshot-panel requires --out <path.png_or_dir>\n";
        return 2;
    }

    std::string err;
    if (!EnsureResourcesLoaded(app, err))
    {
        std::cout << "{\"command\":\"snapshot-panel\",\"status\":\"FAIL\",\"error\":\""
                  << JsonEscape(err) << "\"}\n";
        return 1;
    }

    if (!gConfig.cheatCsv.empty())
    {
        CheatManager::ApplyCheatCsvSpec(app, gConfig.cheatCsv);
    }
    if (!gConfig.launchMode.empty())
    {
        if (const auto* entry = StageCatalog::FindByQuery(gConfig.launchMode))
        {
            StageCatalog::ExecuteJumpOnMainLoop(app, entry->id, gConfig.endlessFlags);
            for (int f = 0; f < 6; ++f)
            {
                app->UpdateFrames();
            }
        }
    }
    else if (!gConfig.scene.empty() && gConfig.scene != "title")
    {
        std::string canonical;
        EnterSceneForSnapshot(app, gConfig.scene, canonical, err);
    }
    CheatManager::PollAndApply(app);

    const int clampedScale = std::clamp(gConfig.scale, 1, 4);
    std::filesystem::path outTarget(gConfig.outPath);
    const bool isSingleFile = (outTarget.extension() == ".png" && gConfig.panelTab >= 0);

    std::vector<std::string> writtenFiles;
    if (isSingleFile || (outTarget.extension() == ".png" && gConfig.panelTab == -1))
    {
        const int tab = (gConfig.panelTab >= 0) ? std::clamp(gConfig.panelTab, 0, 4) : 0;
        if (!MacTrainerPanel::RenderOffscreenSnapshotPNG(tab, gConfig.outPath, clampedScale, err))
        {
            std::cout << "{\"command\":\"snapshot-panel\",\"status\":\"FAIL\",\"error\":\""
                      << JsonEscape(err) << "\"}\n";
            return 1;
        }
        writtenFiles.push_back(gConfig.outPath);
    }
    else
    {
        const char* tabNames[5] = {
            "panel_tab0_cheats.png",
            "panel_tab1_adventure50.png",
            "panel_tab2_minigames20.png",
            "panel_tab3_puzzle20.png",
            "panel_tab4_survival_endless.png"
        };
        for (int tab = 0; tab < 5; ++tab)
        {
            if (gConfig.panelTab >= 0 && gConfig.panelTab != tab)
                continue;
            const std::string fileOut = (outTarget / tabNames[tab]).string();
            if (!MacTrainerPanel::RenderOffscreenSnapshotPNG(tab, fileOut, clampedScale, err))
            {
                std::cout << "{\"command\":\"snapshot-panel\",\"status\":\"FAIL\",\"tab\":" << tab
                          << ",\"error\":\"" << JsonEscape(err) << "\"}\n";
                return 1;
            }
            writtenFiles.push_back(fileOut);
        }
    }

    std::cout << "{\"command\":\"snapshot-panel\",\"status\":\"PASS\",\"scale\":" << clampedScale
              << ",\"files\":[";
    for (size_t i = 0; i < writtenFiles.size(); ++i)
    {
        if (i > 0) std::cout << ",";
        std::cout << "\"" << JsonEscape(writtenFiles[i]) << "\"";
    }
    std::cout << "]}\n";
    return 0;
}

int RunVerifyCheats(LawnApp* app)
{
    const auto t0 = std::chrono::steady_clock::now();
    std::string err;
    if (!EnsureResourcesLoaded(app, err))
    {
        std::cout << "{\"command\":\"verify-cheats\",\"status\":\"FAIL\",\"error\":\""
                  << JsonEscape(err) << "\"}\n";
        return 1;
    }

    std::vector<std::string> failedChecks;
    auto recordCheck = [&](const char* name, bool ok) {
        if (!ok)
        {
            failedChecks.emplace_back(name);
        }
    };

    // Always start from clean Classic Balance
    CheatManager::RestoreClassicBalanceImmediate(app);
    recordCheck("cold_start_classic_balance", !CheatManager::GetState().AnyActive());

    const std::vector<SeedType> poolSeeds = {
        SeedType::SEED_SUNFLOWER, SeedType::SEED_LILYPAD, SeedType::SEED_PEASHOOTER,
        SeedType::SEED_CHERRYBOMB, SeedType::SEED_GATLINGPEA, SeedType::SEED_CATTAIL,
        SeedType::SEED_COBCANNON, SeedType::SEED_SPIKEROCK
    };

    // -------------------------------------------------------------------------
    // 1. Infinite Coins & Crazy Dave's Shop Full Access + Hot-Off Restore
    // -------------------------------------------------------------------------
    {
        PlayerInfo* p = app->mPlayerInfo;
        p->mCoins = 120; // $1,200
        CheatManager::SetCheatImmediate(app, CheatToggleId::InfiniteCoins, true);
        const bool lockedMax = (p->mCoins == 99999);
        p->AddCoins(-5000);
        const bool zeroDeduction = (p->mCoins == 99999);

        const StageEntry* shopStage = StageCatalog::FindByQuery("dave-shop");
        const bool jumpedShop = shopStage && StageCatalog::ExecuteJumpOnMainLoop(app, shopStage->id, -1);
        StoreScreen* store = static_cast<StoreScreen*>(app->GetDialog(Dialogs::DIALOG_STORE));
        const bool shopPagesOk = store &&
            store->IsPageShown(StorePages::STORE_PAGE_SLOT_UPGRADES) &&
            store->IsPageShown(StorePages::STORE_PAGE_PLANT_UPGRADES) &&
            store->IsPageShown(StorePages::STORE_PAGE_ZEN1) &&
            store->IsPageShown(StorePages::STORE_PAGE_ZEN2) &&
            store->CanAffordItem(StoreItem::STORE_ITEM_PLANT_COBCANNON) &&
            !store->IsItemUnavailable(StoreItem::STORE_ITEM_PLANT_COBCANNON) &&
            !store->IsComingSoon(StoreItem::STORE_ITEM_TREE_FOOD);

        CheatManager::SetCheatImmediate(app, CheatToggleId::InfiniteCoins, false);
        p->AddCoins(-500);
        const bool hotOffDeductionWorks = (p->mCoins == 99499);

        recordCheck("infinite_coins_and_shop",
                    lockedMax && zeroDeduction && jumpedShop && shopPagesOk && hotOffDeductionWorks);
    }

    // -------------------------------------------------------------------------
    // 2. Grant 999 Diamonds & Infinite Zen Garden Supplies + Awake Stinky
    // -------------------------------------------------------------------------
    {
        PlayerInfo* p = app->mPlayerInfo;
        const StageEntry* s11 = StageCatalog::FindByQuery("1-8");
        StageCatalog::ExecuteJumpOnMainLoop(app, s11->id, -1);
        FastForwardIntoPlaying(app, poolSeeds);

        p->mCoins = 0;
        CheatManager::GrantDiamondsImmediate(app, 999);
        const bool diamondWalletOk = (p->mCoins == 99999 && app->mBoard && app->mBoard->mDiamondsCollected >= 999);
        const bool diamondGemSpawned = (app->mBoard && app->mBoard->CountCoinByType(CoinType::COIN_DIAMOND) >= 1);

        // Jump to Zen Garden & test Stinky + x99 supplies
        const StageEntry* zenStage = StageCatalog::FindByQuery("zen-garden");
        StageCatalog::ExecuteJumpOnMainLoop(app, zenStage->id, -1);
        StepTicks(app, 20);

        // Force Stinky asleep in past before enabling cheat
        p->mPurchases[StoreItem::STORE_ITEM_STINKY_THE_SNAIL] = 1;
        p->mLastStinkyChocolateTime = 0;
        p->mPurchases[StoreItem::STORE_ITEM_FERTILIZER] = PURCHASE_COUNT_OFFSET + 6;

        CheatManager::SetCheatImmediate(app, CheatToggleId::InfiniteGardenSupplies, true);
        StepTicks(app, 10);

        const uint32_t k99 = static_cast<uint32_t>(PURCHASE_COUNT_OFFSET + 99);
        const bool supplies99 =
            p->mPurchases[StoreItem::STORE_ITEM_FERTILIZER] == k99 &&
            p->mPurchases[StoreItem::STORE_ITEM_BUG_SPRAY] == k99 &&
            p->mPurchases[StoreItem::STORE_ITEM_CHOCOLATE] == k99 &&
            p->mPurchases[StoreItem::STORE_ITEM_TREE_FOOD] == k99;

        const bool stinkyAwake = app->mZenGarden &&
            app->mZenGarden->GetStinky() != nullptr &&
            app->mZenGarden->ShouldStinkyBeAwake() &&
            app->mZenGarden->IsStinkyHighOnChocolate() &&
            app->mZenGarden->CanDropChocolate();

        // Jump to Tree of Wisdom and feed tree without losing Tree Food!
        const StageEntry* treeStage = StageCatalog::FindByQuery("tree-of-wisdom");
        StageCatalog::ExecuteJumpOnMainLoop(app, treeStage->id, -1);
        StepTicks(app, 10);
        if (app->mBoard && app->mBoard->mChallenge)
        {
            app->mBoard->mChallenge->TreeOfWisdomFertilize();
        }
        const bool treeFoodInfinite = (p->mPurchases[StoreItem::STORE_ITEM_TREE_FOOD] == k99);

        // Hot-off restores finite count
        CheatManager::SetCheatImmediate(app, CheatToggleId::InfiniteGardenSupplies, false);
        const bool finiteRestored = (p->mPurchases[StoreItem::STORE_ITEM_FERTILIZER] == static_cast<uint32_t>(PURCHASE_COUNT_OFFSET + 6));

        recordCheck("infinite_diamonds_and_garden_supplies",
                    diamondWalletOk && diamondGemSpawned && supplies99 && stinkyAwake && treeFoodInfinite && finiteRestored);
    }

    // -------------------------------------------------------------------------
    // 3. Infinite Sun (9990 + Slot Machine Guard) & No Seed Cooldown
    // -------------------------------------------------------------------------
    {
        const StageEntry* s33 = StageCatalog::FindByQuery("3-3");
        StageCatalog::ExecuteJumpOnMainLoop(app, s33->id, -1);
        FastForwardIntoPlaying(app, poolSeeds);

        CheatManager::SetCheatImmediate(app, CheatToggleId::InfiniteSun, true);
        CheatManager::SetCheatImmediate(app, CheatToggleId::NoCooldown, true);
        StepTicks(app, 5);

        Board* b = app->mBoard;
        const bool sunLocked9990 = b && (b->mSunMoney == 9990) && b->TakeSunMoney(500) && (b->mSunMoney == 9990);

        SeedPacket& pkt = b->mSeedBank->mSeedPackets[3]; // Cherry Bomb (5000cs slow recharge)
        pkt.SetPacketType(SeedType::SEED_CHERRYBOMB, SeedType::SEED_NONE);
        pkt.WasPlanted();
        StepTicks(app, 2);
        const bool instantReady = pkt.mActive && !pkt.mRefreshing && pkt.mRefreshCounter == 0;

        // Verify Slot Machine does NOT auto-win on frame 1 when InfiniteSun is ON
        const StageEntry* slotStage = StageCatalog::FindByQuery("slot-machine");
        StageCatalog::ExecuteJumpOnMainLoop(app, slotStage->id, -1);
        FastForwardIntoPlaying(app, poolSeeds);
        StepTicks(app, 15);
        const bool slotSafe = app->mBoard && !app->mBoard->mLevelAwardSpawned &&
                              app->mBoard->mSunMoney == 1950 && app->mBoard->TakeSunMoney(25);

        CheatManager::SetCheatImmediate(app, CheatToggleId::InfiniteSun, false);
        CheatManager::SetCheatImmediate(app, CheatToggleId::NoCooldown, false);

        recordCheck("infinite_sun_and_no_cooldown", sunLocked9990 && instantReady && slotSafe);
    }

    // -------------------------------------------------------------------------
    // 4. Auto-Collect Whitelist & Level-Award Anti-Softlock Guard
    // -------------------------------------------------------------------------
    {
        const StageEntry* s18 = StageCatalog::FindByQuery("1-8");
        StageCatalog::ExecuteJumpOnMainLoop(app, s18->id, -1);
        FastForwardIntoPlaying(app, poolSeeds);
        Board* b = app->mBoard;

        Coin* cSun = b->AddCoin(200, 200, CoinType::COIN_SUN, CoinMotion::COIN_MOTION_COIN);
        Coin* cGold = b->AddCoin(260, 200, CoinType::COIN_GOLD, CoinMotion::COIN_MOTION_COIN);
        Coin* cDiam = b->AddCoin(320, 200, CoinType::COIN_DIAMOND, CoinMotion::COIN_MOTION_COIN);
        Coin* cTrophy = b->AddCoin(400, 200, CoinType::COIN_TROPHY, CoinMotion::COIN_MOTION_COIN);
        Coin* cUsable = b->AddCoin(450, 200, CoinType::COIN_USABLE_SEED_PACKET, CoinMotion::COIN_MOTION_COIN);

        CheatManager::SetCheatImmediate(app, CheatToggleId::AutoCollect, true);
        StepTicks(app, 20);

        const bool collectedGood = cSun && cGold && cDiam &&
                                   (cSun->mIsBeingCollected || cSun->mDead) &&
                                   (cGold->mIsBeingCollected || cGold->mDead) &&
                                   (cDiam->mIsBeingCollected || cDiam->mDead);
        const bool sparedAwards = cTrophy && cUsable &&
                                  !cTrophy->mIsBeingCollected && !cUsable->mIsBeingCollected;

        CheatManager::SetCheatImmediate(app, CheatToggleId::AutoCollect, false);
        recordCheck("auto_collect_whitelist_safety", collectedGood && sparedAwards);
    }

    // -------------------------------------------------------------------------
    // 5. Plant Invincibility (All Damage Paths + I, Zombie Cardboard Bypass)
    // -------------------------------------------------------------------------
    {
        const StageEntry* s18 = StageCatalog::FindByQuery("1-8");
        StageCatalog::ExecuteJumpOnMainLoop(app, s18->id, -1);
        FastForwardIntoPlaying(app, poolSeeds);
        Board* b = app->mBoard;

        CheatManager::SetCheatImmediate(app, CheatToggleId::PlantInvincible, true);
        Plant* pea = b->AddPlant(2, 2, SeedType::SEED_PEASHOOTER);
        Plant* rock = b->AddPlant(3, 2, SeedType::SEED_SPIKEROCK);
        Zombie* eater = b->AddZombieInRow(ZombieType::ZOMBIE_NORMAL, 2, 1);
        Zombie* bungee = b->AddZombieInRow(ZombieType::ZOMBIE_BUNGEE, 2, 1);
        if (bungee)
        {
            bungee->mTargetCol = 2;
            bungee->mRow = 2;
            bungee->BungeeStealTarget();
        }
        if (eater && pea)
        {
            for (int k = 0; k < 30; ++k) eater->EatPlant(pea);
        }
        if (pea) pea->Squish();
        if (rock) rock->SpikeRockTakeDamage();
        b->KillAllPlantsInRadius(pea ? pea->mX : 200, pea ? pea->mY : 200, 250);

        const bool lawnInvincibleOk =
            pea && !pea->mDead && !pea->mSquished &&
            pea->mPlantHealth == pea->mPlantMaxHealth &&
            pea->mOnBungeeState == PlantOnBungeeState::NOT_ON_BUNGEE &&
            rock && !rock->mDead && rock->mPlantHealth == rock->mPlantMaxHealth;

        // Verify I, Zombie cardboard plants remain vulnerable even when PlantInvincible is ON!
        const StageEntry* iz1 = StageCatalog::FindByQuery("izombie-1");
        StageCatalog::ExecuteJumpOnMainLoop(app, iz1->id, -1);
        StepTicks(app, 20);
        Plant* cardboard = nullptr;
        for (Plant* pl : app->mBoard->mPlants)
        {
            if (!pl->mDead) { cardboard = pl; break; }
        }
        Zombie* izEater = app->mBoard->AddZombieInRow(ZombieType::ZOMBIE_NORMAL, cardboard ? cardboard->mRow : 0, 0);
        const int hpBefore = cardboard ? cardboard->mPlantHealth : 0;
        if (izEater && cardboard) izEater->EatPlant(cardboard);
        const bool izombiePlayable = cardboard && (cardboard->mPlantHealth < hpBefore);

        CheatManager::SetCheatImmediate(app, CheatToggleId::PlantInvincible, false);
        recordCheck("plant_invincibility_and_izombie_guard", lawnInvincibleOk && izombiePlayable);
    }

    // -------------------------------------------------------------------------
    // 6. Zombie One-Hit Kill (Balloon, Shield, Bucket, Gargantuar & 5-10 Zomboss!)
    // -------------------------------------------------------------------------
    {
        const StageEntry* s33 = StageCatalog::FindByQuery("3-3");
        StageCatalog::ExecuteJumpOnMainLoop(app, s33->id, -1);
        FastForwardIntoPlaying(app, poolSeeds);
        Board* b = app->mBoard;

        CheatManager::SetCheatImmediate(app, CheatToggleId::ZombieOneHitKill, true);
        Zombie* zBalloon = b->AddZombieInRow(ZombieType::ZOMBIE_BALLOON, 1, 1);
        Zombie* zDoor    = b->AddZombieInRow(ZombieType::ZOMBIE_DOOR, 1, 1);
        Zombie* zBucket  = b->AddZombieInRow(ZombieType::ZOMBIE_PAIL, 1, 1);
        Zombie* zGarg    = b->AddZombieInRow(ZombieType::ZOMBIE_GARGANTUAR, 1, 1);

        if (zBalloon) zBalloon->TakeDamage(20, 0U);
        if (zDoor)    zDoor->TakeDamage(20, 0U);
        if (zBucket)  zBucket->TakeDamage(20, 0U);
        if (zGarg)    zGarg->TakeDamage(20, 0U);

        const bool regularOhkOk =
            zBalloon && zBalloon->IsDeadOrDying() &&
            zDoor && zDoor->IsDeadOrDying() &&
            zBucket && zBucket->IsDeadOrDying() &&
            zGarg && zGarg->IsDeadOrDying();

        // Jump straight to 5-10 Dr. Zomboss Boss and test 1-hit Boss defeat without soft-lock!
        const StageEntry* bossStage = StageCatalog::FindByQuery("5-10");
        StageCatalog::ExecuteJumpOnMainLoop(app, bossStage->id, -1);
        FastForwardIntoPlaying(app, poolSeeds);
        StepTicks(app, 200);

        Zombie* zomboss = nullptr;
        for (Zombie* z : app->mBoard->mZombies)
        {
            if (!z->mDead && z->mZombieType == ZombieType::ZOMBIE_BOSS)
            {
                zomboss = z;
                break;
            }
        }
        bool bossOhkOk = false;
        if (zomboss)
        {
            zomboss->TakeDamage(20, 0U);
            StepTicks(app, 10);
            bossOhkOk = (zomboss->mBodyHealth <= 1 || zomboss->IsDeadOrDying());
        }

        CheatManager::SetCheatImmediate(app, CheatToggleId::ZombieOneHitKill, false);
        recordCheck("zombie_one_hit_kill_incl_zomboss", regularOhkOk && bossOhkOk);
    }

    // -------------------------------------------------------------------------
    // 7. Purple Upgrade Cards Direct Planting (All 8 Upgrades Without Base Plants)
    // -------------------------------------------------------------------------
    {
        const StageEntry* s33 = StageCatalog::FindByQuery("3-3");
        StageCatalog::ExecuteJumpOnMainLoop(app, s33->id, -1);
        FastForwardIntoPlaying(app, poolSeeds);
        Board* b = app->mBoard;

        // Before enabling: Gatling Pea, Cattail, Cob Cannon must require upgrade on bare tiles
        const bool blockedWhenOff =
            b->CanPlantAt(0, 0, SeedType::SEED_GATLINGPEA) == PlantingReason::PLANTING_NEEDS_UPGRADE &&
            b->CanPlantAt(0, 2, SeedType::SEED_CATTAIL) == PlantingReason::PLANTING_NEEDS_UPGRADE &&
            b->CanPlantAt(1, 0, SeedType::SEED_COBCANNON) == PlantingReason::PLANTING_NEEDS_UPGRADE;

        CheatManager::SetCheatImmediate(app, CheatToggleId::PurpleDirectPlant, true);
        const bool allRequirementsMet =
            b->PlantingRequirementsMet(SeedType::SEED_GATLINGPEA) &&
            b->PlantingRequirementsMet(SeedType::SEED_TWINSUNFLOWER) &&
            b->PlantingRequirementsMet(SeedType::SEED_GLOOMSHROOM) &&
            b->PlantingRequirementsMet(SeedType::SEED_CATTAIL) &&
            b->PlantingRequirementsMet(SeedType::SEED_WINTERMELON) &&
            b->PlantingRequirementsMet(SeedType::SEED_GOLD_MAGNET) &&
            b->PlantingRequirementsMet(SeedType::SEED_SPIKEROCK) &&
            b->PlantingRequirementsMet(SeedType::SEED_COBCANNON);

        const bool canPlantDirect =
            b->CanPlantAt(0, 0, SeedType::SEED_GATLINGPEA) == PlantingReason::PLANTING_OK &&
            b->CanPlantAt(0, 1, SeedType::SEED_TWINSUNFLOWER) == PlantingReason::PLANTING_OK &&
            b->CanPlantAt(0, 4, SeedType::SEED_GLOOMSHROOM) == PlantingReason::PLANTING_OK &&
            b->CanPlantAt(0, 5, SeedType::SEED_WINTERMELON) == PlantingReason::PLANTING_OK &&
            b->CanPlantAt(1, 4, SeedType::SEED_GOLD_MAGNET) == PlantingReason::PLANTING_OK &&
            b->CanPlantAt(1, 5, SeedType::SEED_SPIKEROCK) == PlantingReason::PLANTING_OK &&
            b->CanPlantAt(0, 2, SeedType::SEED_CATTAIL) == PlantingReason::PLANTING_OK &&
            b->CanPlantAt(2, 0, SeedType::SEED_COBCANNON) == PlantingReason::PLANTING_OK;

        Plant* pGat = b->AddPlant(0, 0, SeedType::SEED_GATLINGPEA);
        Plant* pCat = b->AddPlant(0, 2, SeedType::SEED_CATTAIL);
        Plant* pCob = b->AddPlant(2, 0, SeedType::SEED_COBCANNON);
        StepTicks(app, 10);
        const bool plantedAlive = pGat && !pGat->mDead && pCat && !pCat->mDead && pCob && !pCob->mDead;

        CheatManager::SetCheatImmediate(app, CheatToggleId::PurpleDirectPlant, false);
        const bool restoredUpgradeRule =
            b->CanPlantAt(5, 0, SeedType::SEED_GATLINGPEA) == PlantingReason::PLANTING_NEEDS_UPGRADE;

        recordCheck("purple_direct_planting_all_8",
                    blockedWhenOff && allRequirementsMet && canPlantDirect && plantedAlive && restoredUpgradeRule);
    }

    // -------------------------------------------------------------------------
    // 8. Live 1x/2x/3x Game Speed & Cross-Mode Stage Jumps + Pool Endless Flag Retargeting
    // -------------------------------------------------------------------------
    {
        const StageEntry* s11 = StageCatalog::FindByQuery("1-1");
        StageCatalog::ExecuteJumpOnMainLoop(app, s11->id, -1);
        FastForwardIntoPlaying(app, poolSeeds);

        auto measureCounterDelta = [&](int speed) -> int {
            CheatManager::SetGameSpeedImmediate(app, speed);
            const int before = app->mBoard->mMainCounter;
            StepTicks(app, 10);
            return app->mBoard->mMainCounter - before;
        };
        const int d1 = measureCounterDelta(1);
        const int d2 = measureCounterDelta(2);
        const int d3 = measureCounterDelta(3);
        CheatManager::SetGameSpeedImmediate(app, 1);
        const bool speedOk = (d1 == 10 && d2 == 20 && d3 == 30);

        // Cross-scene stage jump sequence: 1-1 -> 3-5 -> 5-10 -> izombie -> vasebreaker-endless -> survival-pool-endless @ 20 flags -> live retarget @ 50 flags preserving lawn!
        const char* jumpChain[] = {"1-1", "3-5", "5-10", "izombie-1", "izombie-endless", "vasebreaker-endless"};
        bool chainOk = true;
        for (const char* slug : jumpChain)
        {
            const StageEntry* st = StageCatalog::FindByQuery(slug);
            if (!st || !StageCatalog::ExecuteJumpOnMainLoop(app, st->id, -1) || !app->mBoard || app->mShutdown)
            {
                chainOk = false;
                break;
            }
            StepTicks(app, 10);
        }

        // Pool Endless @ 20 flags fresh jump + live retarget to 50 flags preserving planted Cob Cannon!
        const StageEntry* pe = StageCatalog::FindByQuery("survival-pool-endless");
        bool endlessFlagJumpOk = false;
        if (pe && StageCatalog::ExecuteJumpOnMainLoop(app, pe->id, 20))
        {
            FastForwardIntoPlaying(app, poolSeeds);
            StageCatalog::ApplySurvivalEndlessFlags(app, 20, true);
            const int flagsAt20 = app->mBoard->GetSurvivalFlagsCompleted();
            Plant* cob = app->mBoard->AddPlant(0, 0, SeedType::SEED_COBCANNON);
            Plant* twin = app->mBoard->AddPlant(2, 0, SeedType::SEED_TWINSUNFLOWER);
            StepTicks(app, 10);

            // Retarget live in-place to 51 flags (odd flag => stage 25 + wave 10) while keeping cob & twin!
            StageCatalog::ApplySurvivalEndlessFlags(app, 51, true);
            StepTicks(app, 5);
            const int flagsAt51 = app->mBoard->GetSurvivalFlagsCompleted();
            endlessFlagJumpOk = (flagsAt20 == 20) && (flagsAt51 == 51) &&
                                cob && !cob->mDead && twin && !twin->mDead;
        }

        // Modal-depth safety check: simulate queued stage jump while mUpdateAppDepth == 2
        bool modalDeferSafe = false;
        if (const StageEntry* s25 = StageCatalog::FindByQuery("2-5"))
        {
            CheatManager::RequestStageJump(s25->id, -1);
            app->mUpdateAppDepth = 2;
            CheatManager::PollAndApply(app); // Must NOT tear down while depth == 2!
            const bool deferredWhileModal = (app->mGameMode == GameMode::GAMEMODE_SURVIVAL_ENDLESS_STAGE_3);
            app->mUpdateAppDepth = 1;
            CheatManager::PollAndApply(app); // Now at depth == 1, executes jump to 2-5!
            modalDeferSafe = deferredWhileModal &&
                             (app->mGameMode == GameMode::GAMEMODE_ADVENTURE && app->mBoard && app->mBoard->mLevel == 15);
        }

        CheatManager::RestoreClassicBalanceImmediate(app);
        const bool finalRestoreOk = !CheatManager::GetState().AnyActive();

        recordCheck("speed_and_stage_picker_endless_flags",
                    speedOk && chainOk && endlessFlagJumpOk && modalDeferSafe && finalRestoreOk);
    }

    CloseActiveScreens(app);
    const auto elapsedMs = std::chrono::duration_cast<std::chrono::milliseconds>(
        std::chrono::steady_clock::now() - t0).count();

    const bool allPass = failedChecks.empty() && !app->mShutdown;
    std::cout << "{"
              << "\"command\":\"verify-cheats\","
              << "\"status\":\"" << (allPass ? "PASS" : "FAIL") << "\","
              << "\"checks_total\":8,"
              << "\"checks_passed\":" << (8 - static_cast<int>(failedChecks.size())) << ","
              << "\"checks_failed\":" << failedChecks.size() << ","
              << "\"catalog_stages\":" << StageCatalog::GetAll().size() << ","
              << "\"elapsed_ms\":" << elapsedMs << ","
              << "\"failed_checks\":[";
    for (size_t i = 0; i < failedChecks.size(); ++i)
    {
        if (i > 0) std::cout << ",";
        std::cout << "\"" << JsonEscape(failedChecks[i]) << "\"";
    }
    std::cout << "]}\n";
    return allPass ? 0 : 1;
}

} // namespace

int HeadlessDriver::RunListStages()
{
    const auto& all = StageCatalog::GetAll();
    if (gConfig.jsonOutput)
    {
        std::cout << "{\"command\":\"list-stages\",\"total\":" << all.size() << ",\"stages\":[";
        for (size_t i = 0; i < all.size(); ++i)
        {
            const StageEntry& e = all[i];
            if (i > 0) std::cout << ",";
            std::cout << "{"
                      << "\"id\":" << e.id << ","
                      << "\"slug\":\"" << JsonEscape(e.slug) << "\","
                      << "\"code\":\"" << JsonEscape(e.code) << "\","
                      << "\"title_zh\":\"" << JsonEscape(e.titleZh) << "\","
                      << "\"title_en\":\"" << JsonEscape(e.titleEn) << "\","
                      << "\"subtitle_zh\":\"" << JsonEscape(e.subtitleZh) << "\""
                      << "}";
        }
        std::cout << "]}\n";
        return 0;
    }

    std::cout << "Plants vs. Zombies — Arbitrary Stage Picker Catalog (" << all.size() << " targets)\n";
    int lastCat = -1;
    for (const StageEntry& e : all)
    {
        const int catInt = static_cast<int>(e.category);
        if (catInt != lastCat)
        {
            lastCat = catInt;
            std::cout << "\n[" << StageCatalog::GetCategoryTitleZh(e.category) << "]\n";
        }
        char line[256];
        std::snprintf(line, sizeof(line), "  %-22s  %-6s  %s (%s)",
                      e.slug, e.code, e.titleZh, e.subtitleZh);
        std::cout << line << "\n";
    }
    return 0;
}

bool HeadlessDriver::ParseArgs(int argc, char** argv)
{
    gConfig = HeadlessConfig{};
    if (argc > 0 && argv && argv[0])
    {
        gConfig.engineArgStrings.emplace_back(argv[0]);
    }
    else
    {
        gConfig.engineArgStrings.emplace_back("pvz-portable");
    }

    for (int i = 1; i < argc; ++i)
    {
        std::string_view arg = argv[i] ? std::string_view(argv[i]) : std::string_view{};
        if (arg.empty())
            continue;

        if (arg == "--help" || arg == "-h" || arg == "help")
        {
            gConfig.command = CliCommand::Help;
            continue;
        }
        if (arg == "--list-stages" || arg == "list-stages")
        {
            gConfig.command = CliCommand::ListStages;
            continue;
        }
        if (arg == "--json")
        {
            gConfig.jsonOutput = true;
            continue;
        }
        if (arg == "--self-test" || arg == "self-test")
        {
            gConfig.command = CliCommand::SelfTest;
            continue;
        }
        if (arg == "--verify-modes" || arg == "verify-modes")
        {
            gConfig.command = CliCommand::VerifyModes;
            continue;
        }
        if (arg == "--verify-cheats" || arg == "verify-cheats")
        {
            gConfig.command = CliCommand::VerifyCheats;
            continue;
        }
        if (arg == "--simulate" || arg == "simulate")
        {
            gConfig.command = CliCommand::Simulate;
            continue;
        }
        if (arg == "--audio-check" || arg == "audio-check")
        {
            gConfig.command = CliCommand::AudioCheck;
            continue;
        }
        if (arg == "--bench" || arg == "bench")
        {
            gConfig.command = CliCommand::Bench;
            continue;
        }
        if (arg == "--unlock-all")
        {
            gConfig.unlockAll = true;
            continue;
        }
        if (arg == "--trainer" || arg == "--show-trainer")
        {
            gConfig.showTrainer = true;
            continue;
        }
        if (arg == "--cheats" && i + 1 < argc)
        {
            gConfig.cheatCsv = argv[++i];
            continue;
        }
        if (arg == "--endless-flags" && i + 1 < argc)
        {
            gConfig.endlessFlags = std::clamp(std::atoi(argv[++i]), 0, 9998);
            continue;
        }
        if (arg == "--snapshot-panel" || arg == "snapshot-panel")
        {
            gConfig.command = CliCommand::SnapshotPanel;
            continue;
        }
        if (arg == "--tab" && i + 1 < argc)
        {
            std::string t = ToLowerAscii(argv[++i]);
            if (t == "all")
                gConfig.panelTab = -1;
            else if (t == "cheats" || t == "cheat")
                gConfig.panelTab = 0;
            else if (t == "adventure" || t == "adv")
                gConfig.panelTab = 1;
            else if (t == "minigames" || t == "mini-games" || t == "minigame")
                gConfig.panelTab = 2;
            else if (t == "puzzle" || t == "puzzles")
                gConfig.panelTab = 3;
            else if (t == "survival" || t == "endless" || t == "extras")
                gConfig.panelTab = 4;
            else
                gConfig.panelTab = std::clamp(std::atoi(t.c_str()), 0, 4);
            continue;
        }
        if (arg == "--snapshot" || arg == "snapshot")
        {
            gConfig.command = CliCommand::Snapshot;
            // Support positional form: --snapshot <scene> <out> [scale]
            if (i + 2 < argc && argv[i + 1][0] != '-' && argv[i + 2][0] != '-')
            {
                gConfig.scene = argv[++i];
                gConfig.outPath = argv[++i];
                if (i + 1 < argc && argv[i + 1][0] != '-')
                {
                    gConfig.scale = std::atoi(argv[++i]);
                }
            }
            continue;
        }
        if (arg == "--scene" && i + 1 < argc)
        {
            gConfig.scene = argv[++i];
            continue;
        }
        if (arg == "--out" && i + 1 < argc)
        {
            gConfig.outPath = argv[++i];
            continue;
        }
        if (arg == "--scale" && i + 1 < argc)
        {
            gConfig.scale = std::atoi(argv[++i]);
            continue;
        }
        if (arg == "--frames" && i + 1 < argc)
        {
            gConfig.benchFrames = std::atoi(argv[++i]);
            continue;
        }
        if (arg == "--level" && i + 1 < argc)
        {
            gConfig.adventureLevel = std::clamp(std::atoi(argv[++i]), 1, 50);
            continue;
        }
        if ((arg == "--mode" || arg == "--stage") && i + 1 < argc)
        {
            if (gConfig.command == CliCommand::None)
            {
                gConfig.command = CliCommand::LaunchMode;
            }
            gConfig.launchMode = ToLowerAscii(argv[++i]);
            continue;
        }
        if (i == 1 && (IsDirectModeToken(ToLowerAscii(arg)) || StageCatalog::FindByQuery(arg) != nullptr))
        {
            gConfig.command = CliCommand::LaunchMode;
            gConfig.launchMode = ToLowerAscii(arg);
            continue;
        }

        // Normalize --savedir / --resdir to engine's -savedir / -resdir
        if ((arg == "--savedir" || arg == "-savedir") && i + 1 < argc)
        {
            gConfig.hasCustomSaveDir = true;
            gConfig.engineArgStrings.emplace_back("-savedir");
            gConfig.engineArgStrings.emplace_back(argv[++i]);
            continue;
        }
        if ((arg == "--resdir" || arg == "-resdir") && i + 1 < argc)
        {
            gConfig.engineArgStrings.emplace_back("-resdir");
            gConfig.engineArgStrings.emplace_back(argv[++i]);
            continue;
        }

        // Pass remaining flags through to PvZ-Portable engine
        gConfig.engineArgStrings.emplace_back(arg);
    }

    // Auto-resolve original GOTY assets when invoked directly as a standalone dev binary without -resdir
    bool hasExplicitResDir = false;
    for (const auto& s : gConfig.engineArgStrings)
    {
        if (s == "-resdir")
        {
            hasExplicitResDir = true;
            break;
        }
    }
    if (!hasExplicitResDir)
    {
        std::error_code ec;
        const std::filesystem::path exePath = (argc > 0 && argv[0])
            ? std::filesystem::weakly_canonical(std::filesystem::path(argv[0]), ec)
            : std::filesystem::path{};
        const std::filesystem::path exeDir = exePath.has_parent_path() ? exePath.parent_path() : std::filesystem::current_path(ec);
        const auto hasPak = [](const std::filesystem::path& dir) {
            std::error_code e1, e2;
            return !dir.empty() &&
                   std::filesystem::is_regular_file(dir / "main.pak", e1) &&
                   std::filesystem::is_directory(dir / "properties", e2);
        };
        if (!hasPak(exeDir) && !hasPak(exeDir / ".." / "Resources"))
        {
            const std::filesystem::path fallbacks[] = {
                exeDir / ".." / ".." / "assets_orig",
                exeDir / ".." / "assets_orig",
                std::filesystem::path("/Applications/Plants vs. Zombies.app/Contents/Resources")
            };
            for (const auto& cand : fallbacks)
            {
                if (hasPak(cand))
                {
                    gConfig.engineArgStrings.emplace_back("-resdir");
                    gConfig.engineArgStrings.emplace_back(std::filesystem::weakly_canonical(cand, ec).string());
                    break;
                }
            }
        }
    }

    if ((gConfig.command == CliCommand::Snapshot || gConfig.command == CliCommand::SnapshotPanel) && gConfig.outPath.empty())
    {
        std::cerr << "Error: snapshot / snapshot-panel requires --out <path>\n";
        RebuildEngineArgv();
        return false;
    }

    RebuildEngineArgv();
    return true;
}

const HeadlessConfig& HeadlessDriver::GetConfig()
{
    return gConfig;
}

bool HeadlessDriver::IsHeadless()
{
    switch (gConfig.command)
    {
    case CliCommand::SelfTest:
    case CliCommand::Snapshot:
    case CliCommand::SnapshotPanel:
    case CliCommand::VerifyModes:
    case CliCommand::VerifyCheats:
    case CliCommand::Simulate:
    case CliCommand::AudioCheck:
    case CliCommand::Bench:
        return true;
    default:
        return false;
    }
}

bool HeadlessDriver::ShouldInterceptMain()
{
    return IsHeadless() || gConfig.command == CliCommand::Help || gConfig.command == CliCommand::ListStages;
}

int HeadlessDriver::GetEngineArgc()
{
    return static_cast<int>(gConfig.engineArgStrings.size());
}

char** HeadlessDriver::GetEngineArgv()
{
    return gConfig.engineArgv.data();
}

void HeadlessDriver::PrepareEnvironment()
{
    if (gEnvPrepared)
        return;
    gEnvPrepared = true;

    if (!IsHeadless())
        return;

    // 100% silent audio: never emit sound on host speakers
    setenv("SDL_AUDIODRIVER", "dummy", 1);
    SDL_SetHint(SDL_HINT_AUDIO_DRIVER, "dummy");

    // Prevent macOS Dock bounce, menu bar hijack, or foreground activation
    SDL_SetHint(SDL_HINT_MAC_BACKGROUND_APP, "1");
    setenv("PVZ_HEADLESS", "1", 1);

#ifdef __APPLE__
    const char* vid = std::getenv("SDL_VIDEODRIVER");
    if (vid != nullptr && (std::strcmp(vid, "offscreen") == 0 || std::strcmp(vid, "dummy") == 0))
    {
        unsetenv("SDL_VIDEODRIVER");
    }
#endif

    // Isolate headless save data so user's real saves are never modified
    if (!gConfig.hasCustomSaveDir)
    {
        std::error_code ec;
        std::filesystem::path tmpDir = std::filesystem::temp_directory_path(ec) /
            ("pvz-headless-" + std::to_string(static_cast<long>(getpid())));
        if (!ec)
        {
            std::filesystem::create_directories(tmpDir, ec);
            if (!ec)
            {
                gConfig.autoTempSaveDir = tmpDir.string();
                gConfig.engineArgStrings.emplace_back("-savedir");
                gConfig.engineArgStrings.emplace_back(gConfig.autoTempSaveDir);
                RebuildEngineArgv();
            }
        }
    }
}

bool HeadlessDriver::CaptureOffscreenPNG(LawnApp* app, const std::string& outPath, int scale, std::string& outError)
{
    if (!app || !app->mGLInterface || !app->mWidgetManager)
    {
        outError = "GLInterface or WidgetManager is not initialized";
        return false;
    }

    const int s = std::clamp(scale, 1, 4);
    const int outW = app->mWidth * s;
    const int outH = app->mHeight * s;
    if (outW <= 0 || outH <= 0)
    {
        outError = "Invalid logical viewport dimensions";
        return false;
    }

    // Ensure parent directory exists
    std::error_code ec;
    std::filesystem::path p(outPath);
    if (p.has_parent_path())
    {
        std::filesystem::create_directories(p.parent_path(), ec);
    }

    GLint prevFbo = 0;
    GLint prevTex = 0;
    GLint prevViewport[4] = {0, 0, app->mWidth, app->mHeight};
    glGetIntegerv(GL_FRAMEBUFFER_BINDING, &prevFbo);
    glGetIntegerv(GL_TEXTURE_BINDING_2D, &prevTex);
    glGetIntegerv(GL_VIEWPORT, prevViewport);

    GLuint fbo = 0;
    GLuint colorTex = 0;
    glGenFramebuffers(1, &fbo);
    glGenTextures(1, &colorTex);

    glBindTexture(GL_TEXTURE_2D, colorTex);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, outW, outH, 0, GL_RGBA, GL_UNSIGNED_BYTE, nullptr);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);

    glBindFramebuffer(GL_FRAMEBUFFER, fbo);
    glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, colorTex, 0);

    const GLenum fbStatus = glCheckFramebufferStatus(GL_FRAMEBUFFER);
    if (fbStatus != GL_FRAMEBUFFER_COMPLETE)
    {
        glBindFramebuffer(GL_FRAMEBUFFER, static_cast<GLuint>(prevFbo));
        glBindTexture(GL_TEXTURE_2D, static_cast<GLuint>(prevTex));
        glDeleteFramebuffers(1, &fbo);
        glDeleteTextures(1, &colorTex);
        outError = "Offscreen FBO incomplete (status=" + std::to_string(static_cast<unsigned>(fbStatus)) + ")";
        return false;
    }

    glViewport(0, 0, outW, outH);
    glClearColor(0.0f, 0.0f, 0.0f, 1.0f);
    glClear(GL_COLOR_BUFFER_BIT);

    app->mWidgetManager->MarkAllDirty();
    app->mWidgetManager->DrawScreen();

    app->mGLInterface->UpdateViewport();
    glFinish();

    std::vector<uint8_t> rgba(static_cast<size_t>(outW) * static_cast<size_t>(outH) * 4u, 0);
    glPixelStorei(GL_PACK_ALIGNMENT, 1);
    glReadPixels(0, 0, outW, outH, GL_RGBA, GL_UNSIGNED_BYTE, rgba.data());

    glBindFramebuffer(GL_FRAMEBUFFER, static_cast<GLuint>(prevFbo));
    glBindTexture(GL_TEXTURE_2D, static_cast<GLuint>(prevTex));
    glDeleteFramebuffers(1, &fbo);
    glDeleteTextures(1, &colorTex);
    glViewport(prevViewport[0], prevViewport[1], prevViewport[2], prevViewport[3]);
    app->mGLInterface->UpdateViewport();

    ImageLib::Image img;
    img.mWidth = outW;
    img.mHeight = outH;
    img.mBits = std::make_unique<uint32_t[]>(static_cast<size_t>(outW) * static_cast<size_t>(outH));

    uint8_t minR = 255, maxR = 0, minG = 255, maxG = 0, minB = 255, maxB = 0;
    for (int y = 0; y < outH; ++y)
    {
        const int srcY = outH - 1 - y;
        const uint8_t* srcRow = rgba.data() + static_cast<size_t>(srcY) * static_cast<size_t>(outW) * 4u;
        uint32_t* dstRow = img.mBits.get() + static_cast<size_t>(y) * static_cast<size_t>(outW);
        for (int x = 0; x < outW; ++x)
        {
            const uint8_t r = srcRow[x * 4 + 0];
            const uint8_t g = srcRow[x * 4 + 1];
            const uint8_t b = srcRow[x * 4 + 2];
            dstRow[x] = 0xFF000000u | (static_cast<uint32_t>(r) << 16) |
                        (static_cast<uint32_t>(g) << 8) | static_cast<uint32_t>(b);
            minR = std::min(minR, r); maxR = std::max(maxR, r);
            minG = std::min(minG, g); maxG = std::max(maxG, g);
            minB = std::min(minB, b); maxB = std::max(maxB, b);
        }
    }

    if (minR == maxR && minG == maxG && minB == maxB)
    {
        outError = "Captured offscreen framebuffer is uniform solid color (possible blank/black render)";
        return false;
    }

    if (!ImageLib::WritePNGImage(outPath, &img))
    {
        outError = "ImageLib::WritePNGImage failed for path: " + outPath;
        return false;
    }

    return true;
}

int HeadlessDriver::Run(LawnApp* app)
{
    if (gConfig.command == CliCommand::Help)
    {
        PrintUsage(gConfig.engineArgStrings.empty() ? "plants-vs-zombies" : gConfig.engineArgStrings[0].c_str());
        return 0;
    }
    if (gConfig.command == CliCommand::ListStages)
    {
        return RunListStages();
    }

    int rc = 0;
    switch (gConfig.command)
    {
    case CliCommand::SelfTest:
        rc = RunSelfTest(app);
        break;
    case CliCommand::Snapshot:
        rc = RunSnapshot(app);
        break;
    case CliCommand::SnapshotPanel:
        rc = RunSnapshotPanel(app);
        break;
    case CliCommand::VerifyModes:
        rc = RunVerifyModes(app);
        break;
    case CliCommand::VerifyCheats:
        rc = RunVerifyCheats(app);
        break;
    case CliCommand::Simulate:
        rc = RunSimulate(app);
        break;
    case CliCommand::AudioCheck:
        rc = RunAudioCheck(app);
        break;
    case CliCommand::Bench:
        rc = RunBench(app);
        break;
    default:
        rc = 0;
        break;
    }

    return rc;
}

void HeadlessDriver::ApplyPendingLaunchMode(LawnApp* app)
{
    if (!app || IsHeadless())
        return;

    if (gConfig.unlockAll)
    {
        EnsureUnlockedTesterProfile(app);
    }

    if (!gConfig.cheatCsv.empty())
    {
        CheatManager::ApplyCheatCsvSpec(app, gConfig.cheatCsv);
    }

    if (gConfig.showTrainer)
    {
        MacTrainerPanel::Show(0);
    }

    if (gConfig.command != CliCommand::LaunchMode || gConfig.launchMode.empty())
        return;

    const std::string& m = gConfig.launchMode;
    if (m == "adventure")
    {
        EnsureUnlockedTesterProfile(app);
        CloseActiveScreens(app);
        if (gConfig.adventureLevel >= 1 && gConfig.adventureLevel <= 50 && app->mPlayerInfo)
            app->mPlayerInfo->SetLevel(gConfig.adventureLevel);
        app->PreNewGame(GameMode::GAMEMODE_ADVENTURE, false);
        return;
    }

    if (const StageEntry* entry = StageCatalog::FindByQuery(m))
    {
        StageCatalog::ExecuteJumpOnMainLoop(app, entry->id, gConfig.endlessFlags);
        return;
    }

    EnsureUnlockedTesterProfile(app);
    CloseActiveScreens(app);
    app->ShowGameSelector();
}

void HeadlessDriver::Cleanup()
{
    if (!gConfig.autoTempSaveDir.empty())
    {
        std::error_code ec;
        std::filesystem::remove_all(gConfig.autoTempSaveDir, ec);
        gConfig.autoTempSaveDir.clear();
    }
}

void HeadlessDriver::PrintUsage(const char* progName)
{
    const char* name = (progName && progName[0]) ? progName : "plants-vs-zombies";
    std::cout
        << "Plants vs. Zombies (2009 GOTY macOS arm64) — Live Cheats, Stage Picker & Headless CLI\n\n"
        << "Usage:\n"
        << "  " << name << " [stage_or_mode] [options]\n\n"
        << "Direct Stage Picker & Live Cheats (GUI):\n"
        << "  --stage <slug>                     Jump directly to any stage (e.g. 1-1..5-10, zombotany,\n"
        << "                                     izombie-endless, survival-pool-endless, zen-garden, dave-shop)\n"
        << "  --mode adventure [--level 1..50]   Jump into Adventure Mode stage 1..50\n"
        << "  --endless-flags <N>                Start / retarget Survival: Pool Endless at N flags\n"
        << "  --cheats <csv>                     Enable live cheats on launch: all | coins,garden,sun,\n"
        << "                                     no-cooldown,auto-collect,invincible,ohk,purple,2x,3x,diamonds\n"
        << "  --trainer / --show-trainer         Open non-activating floating Cheat & Stage Picker panel\n"
        << "  --unlock-all                       Unlock all modes, 49 plants & 10 seed slots\n\n"
        << "Headless Background Verification (Zero Window, Zero Audio):\n"
        << "  --self-test                        Silent health check (exit 0 on PASS)\n"
        << "  --verify-cheats                    Assert Infinite Coins, 999 Diamonds, Garden x99 + Awake Stinky,\n"
        << "                                     Infinite Sun, No Cooldown, Auto-Collect, Plant Invincibility,\n"
        << "                                     One-Hit Kill (incl. 5-10 Zomboss), Purple Direct Plant, 1x/2x/3x\n"
        << "                                     speed & cross-scene Stage Picker + Endless Flag retargeting\n"
        << "  --verify-modes                     Verify all 107 stages/modes/screens without crash\n"
        << "  --list-stages [--json]             List all 111 stage slugs in StageCatalog\n"
        << "  --snapshot --scene <name> --out <file.png> [--scale 2] [--cheats <csv>] [--endless-flags <N>]\n"
        << "  --snapshot-panel [--tab 0..4|all] --out <file.png_or_dir> [--scale 2]\n"
        << "  --simulate [--frames 600]          Run automated combat & puzzle simulation\n"
        << "  --audio-check                      Silent mainmusic.mo3 / OGG / SFX decode check\n"
        << "  --bench [--frames 300]             Run logic + offscreen render benchmark\n";
}

} // namespace pvz_macos
