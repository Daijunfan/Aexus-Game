/*
 * MacMenuBridge.h — Native macOS AppKit Menu Bar ("作弊器" + "任意选关") & Focus Helper
 *
 * Pure C++20 header: NEVER imports <Cocoa/Cocoa.h> and NEVER uses `using namespace Sexy;`,
 * completely preventing MacTypes.h `Rect`/`Point` ambiguity with SexyAppFramework.
 */

#ifndef PVZ_MACOS_MACMENUBRIDGE_H
#define PVZ_MACOS_MACMENUBRIDGE_H

#include <cstdint>
#include "CheatManager.h"
#include "MacTrainerPanel.h"

class LawnApp;

namespace pvz_macos {

struct MenuState {
    bool allModesUnlocked = false;
    bool trainerPanelVisible = false;
    bool muted = false;
    CheatState cheats{};

    bool operator==(const MenuState& o) const noexcept {
        return allModesUnlocked == o.allModesUnlocked &&
               trainerPanelVisible == o.trainerPanelVisible &&
               muted == o.muted &&
               cheats.infiniteCoins == o.cheats.infiniteCoins &&
               cheats.infiniteGardenSupplies == o.cheats.infiniteGardenSupplies &&
               cheats.infiniteSun == o.cheats.infiniteSun &&
               cheats.noCooldown == o.cheats.noCooldown &&
               cheats.autoCollect == o.cheats.autoCollect &&
               cheats.plantInvincible == o.cheats.plantInvincible &&
               cheats.zombieOneHitKill == o.cheats.zombieOneHitKill &&
               cheats.purpleDirectPlant == o.cheats.purpleDirectPlant &&
               cheats.speedMultiplier == o.cheats.speedMultiplier;
    }
};

struct PendingMenuCommands {
    bool toggleMute = false;
    bool restoreClassicDefaults = false;
};

using UnlockAllCallback = void (*)(LawnApp* app);

class MacMenuBridge {
public:
    static void EnterHeadlessActivationPolicy() noexcept;
    static bool IsHeadlessEnvironment() noexcept;

    // Returns true when NSApp itself is the active foreground application on macOS
    // (used by Input.cpp so clicking into the non-activating PVZTrainerPanel text field
    // never marks the game inactive or pauses music/updates!).
    static bool IsAppActiveOnMac() noexcept;

    static void SetUnlockAllCallback(UnlockAllCallback callback) noexcept;

    static void InstallNativeMenu(const MenuState& initialState) noexcept;
    static void UninstallNativeMenu() noexcept;
    static void SyncNativeMenuState(const MenuState& state) noexcept;
    static bool ConsumePendingCommands(PendingMenuCommands& outCommands) noexcept;
    static bool IsInstalled() noexcept;

    static void RequestToggleMute() noexcept;
    static MenuState GetState() noexcept;

    template <typename AppT>
    static void Install(AppT* app) noexcept {
        if (!app || IsHeadlessEnvironment() || !app->mWindow) {
            return;
        }
        MenuState initial{};
        initial.allModesUnlocked = DetectAllModesUnlocked(app);
        initial.trainerPanelVisible = MacTrainerPanel::IsVisible();
        initial.muted = IsMenuMuteApplied() || app->IsMuted();
        initial.cheats = CheatManager::GetState();
        InstallNativeMenu(initial);
    }

    static void Uninstall() noexcept {
        MacTrainerPanel::Shutdown();
        UninstallNativeMenu();
    }

    template <typename AppT>
    static void PollAndSync(AppT* app) noexcept {
        if (!app) {
            return;
        }

        PendingMenuCommands cmds{};
        if (ConsumePendingCommands(cmds)) {
            if (cmds.toggleMute) {
                ApplyMenuMuteToggle(app, !IsMenuMuteApplied());
            }
            if (cmds.restoreClassicDefaults) {
                if (IsMenuMuteApplied()) {
                    ApplyMenuMuteToggle(app, false);
                }
            }
        }

        // Apply all queued live cheat toggles, diamond grants, and modal-safe stage jumps
        CheatManager::PollAndApply(app);

        // Sync floating Trainer NSPanel (internally throttled & no-op when hidden/headless)
        MacTrainerPanel::SyncWithTelemetry(CheatManager::GetTelemetry());

        if (IsInstalled()) {
            MenuState current{};
            current.allModesUnlocked = DetectAllModesUnlocked(app);
            current.trainerPanelVisible = MacTrainerPanel::IsVisible();
            current.muted = IsMenuMuteApplied();
            current.cheats = CheatManager::GetState();
            SyncNativeMenuState(current);
        }
    }

private:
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
};

} // namespace pvz_macos

namespace pvz {
namespace macos = ::pvz_macos;
} // namespace pvz

#endif // PVZ_MACOS_MACMENUBRIDGE_H
