/*
 * Copyright (C) 2026 Old Games Studio (Plants vs. Zombies macOS arm64 Edition)
 *
 * SPDX-License-Identifier: LGPL-3.0-or-later
 *
 * Headless offscreen driver, CLI router, and automated verification harness
 * for PvZ-Portable on macOS Apple Silicon (arm64).
 *
 * NOTE: Keep this header strictly pure C++20 — NEVER #import <Cocoa/Cocoa.h>
 * and NEVER write `using namespace Sexy;` here to avoid MacTypes.h Rect/Point
 * symbol collisions with SexyAppFramework.
 */

#ifndef PVZ_MACOS_HEADLESS_DRIVER_H
#define PVZ_MACOS_HEADLESS_DRIVER_H

#include <cstdint>
#include <string>
#include <vector>

class LawnApp;

namespace pvz_macos
{

enum class CliCommand : int32_t
{
    None = 0,        // Normal interactive GUI launch
    LaunchMode,      // Normal GUI launch jumping straight into a mode/stage (--mode / --stage)
    SelfTest,        // Silent background health check (--self-test)
    Snapshot,        // Silent offscreen @1x/@2x PNG capture (--snapshot)
    SnapshotPanel,   // Silent offscreen @2x PNG capture of floating Trainer NSPanel (--snapshot-panel)
    VerifyModes,     // Silent full-mode traversal across all 107 stages & screens (--verify-modes)
    VerifyCheats,    // Silent live cheat & arbitrary stage-jump assertion suite (--verify-cheats)
    ListStages,      // Print full 111-entry StageCatalog (JSON or table) and exit 0 (--list-stages)
    Simulate,        // Silent gameplay & combat simulation (--simulate)
    AudioCheck,      // Silent mainmusic.mo3 / OGG / SFX decode check (--audio-check)
    Bench,           // Silent logic + offscreen render benchmark (--bench)
    Help             // Print CLI usage and exit 0 (--help / -h)
};

struct HeadlessConfig
{
    CliCommand command = CliCommand::None;
    std::string scene = "title";       // For Snapshot (--scene)
    std::string outPath;               // For Snapshot / SnapshotPanel (--out)
    int scale = 2;                     // For Snapshot / SnapshotPanel (--scale, clamped to [1, 4])
    int panelTab = -1;                 // For SnapshotPanel (--tab 0..4, or -1 for auto/all)
    std::string launchMode;            // For LaunchMode (--mode / --stage)
    int adventureLevel = 1;            // Optional --level <1..50>
    int endlessFlags = -1;             // Optional --endless-flags <N>
    std::string cheatCsv;              // Optional --cheats <csv> (e.g. "all" or "coins,sun,ohk")
    int benchFrames = 300;             // Optional --frames <N> for Bench / Simulate
    bool unlockAll = false;            // Optional --unlock-all for GUI launch
    bool showTrainer = false;          // Optional --trainer / --show-trainer for GUI launch
    bool jsonOutput = false;           // Optional --json for --list-stages
    bool hasCustomSaveDir = false;     // Whether caller passed -savedir / --savedir
    std::string autoTempSaveDir;       // Isolated temp save dir for headless runs
    std::vector<std::string> engineArgStrings;
    std::vector<char*> engineArgv;
};

class HeadlessDriver
{
public:
    static bool ParseArgs(int argc, char** argv);
    static const HeadlessConfig& GetConfig();
    static bool IsHeadless();
    static bool ShouldInterceptMain();
    static int GetEngineArgc();
    static char** GetEngineArgv();
    static void PrepareEnvironment();
    static int Run(LawnApp* app);
    static int RunListStages();
    static void ApplyPendingLaunchMode(LawnApp* app);
    static void Cleanup();
    static void PrintUsage(const char* progName);
    static bool CaptureOffscreenPNG(LawnApp* app, const std::string& outPath, int scale, std::string& outError);
};

} // namespace pvz_macos

#endif // PVZ_MACOS_HEADLESS_DRIVER_H
