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
    LaunchMode,      // Normal GUI launch jumping straight into a mode (--mode <name>)
    SelfTest,        // Silent background health check (--self-test)
    Snapshot,        // Silent offscreen @1x/@2x PNG capture (--snapshot)
    VerifyModes,     // Silent full-mode traversal (61 modes/screens) (--verify-modes)
    Simulate,        // Silent gameplay & combat simulation (--simulate)
    AudioCheck,      // Silent mainmusic.mo3 / OGG / SFX decode check (--audio-check)
    Bench,           // Silent logic + offscreen render benchmark (--bench)
    Help             // Print CLI usage and exit 0 (--help / -h)
};

struct HeadlessConfig
{
    CliCommand command = CliCommand::None;
    std::string scene = "title";       // For Snapshot (--scene)
    std::string outPath;               // For Snapshot (--out)
    int scale = 2;                     // For Snapshot (--scale, clamped to [1, 4])
    std::string launchMode;            // For LaunchMode (--mode)
    int adventureLevel = 1;            // Optional --level <1..50>
    int benchFrames = 300;             // Optional --frames <N> for Bench / Simulate
    bool unlockAll = false;            // Optional --unlock-all for GUI launch
    bool hasCustomSaveDir = false;     // Whether caller passed -savedir / --savedir
    std::string autoTempSaveDir;       // Isolated temp save dir for headless runs
    std::vector<std::string> engineArgStrings;
    std::vector<char*> engineArgv;
};

class HeadlessDriver
{
public:
    // Parse process CLI arguments before LawnApp is created.
    // Returns false only if arguments are syntactically invalid (error printed to stderr).
    static bool ParseArgs(int argc, char** argv);

    // Access parsed configuration.
    static const HeadlessConfig& GetConfig();

    // True when running a non-interactive background command
    // (SelfTest, Snapshot, VerifyModes, Simulate, AudioCheck, Bench).
    static bool IsHeadless();

    // True when CLI should handle execution instead of entering normal GUI Start().
    static bool ShouldInterceptMain();

    // Filtered argc/argv suitable for LawnApp::SetArgs() (custom CLI flags stripped,
    // standard engine flags like -resdir / -savedir preserved).
    static int GetEngineArgc();
    static char** GetEngineArgv();

    // Configure silent background environment BEFORE SDL_Init / LawnApp::Init().
    // Sets SDL_AUDIODRIVER=dummy, SDL_HINT_MAC_BACKGROUND_APP=1, and temp save dir.
    static void PrepareEnvironment();

    // Execute the requested CLI command after LawnApp::Init().
    // Returns process exit code (0 = success, non-zero = failure).
    static int Run(LawnApp* app);

    // For normal GUI launches with `--mode <name>` or `--unlock-all`:
    // call inside LawnApp::LoadingCompleted() after ShowGameSelector().
    static void ApplyPendingLaunchMode(LawnApp* app);

    // Cleanup any temporary isolated save directory created for headless runs.
    static void Cleanup();

    // Print CLI help to stdout.
    static void PrintUsage(const char* progName);

    // Offscreen FBO PNG capture helper (800*scale x 600*scale, zero swap/popup).
    static bool CaptureOffscreenPNG(LawnApp* app, const std::string& outPath, int scale, std::string& outError);
};

} // namespace pvz_macos

#endif // PVZ_MACOS_HEADLESS_DRIVER_H
