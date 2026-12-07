/*
 * MacTrainerPanel.h — Non-Activating Floating Cheat & Stage Picker Window (macOS AppKit)
 *
 * Pure C++20 header: NEVER imports <Cocoa/Cocoa.h>, NEVER includes Sexy/Lawn headers,
 * and NEVER uses `using namespace Sexy;`.
 *
 * The floating NSPanel uses `NSWindowStyleMaskNonActivatingPanel` + `becomesKeyOnlyIfNeeded`
 * so clicking any toggle, speed button, or stage button NEVER steals focus from or freezes
 * the running 2009 Plants vs. Zombies canvas.
 */

#ifndef PVZ_MACOS_MACTRAINERPANEL_H
#define PVZ_MACOS_MACTRAINERPANEL_H

#include <cstdint>
#include <string>

namespace pvz_macos {

struct LiveTelemetry;

class MacTrainerPanel {
public:
    // Show, hide, or toggle the floating non-activating Trainer & Stage Picker NSPanel (GUI mode only).
    static void Show(int32_t initialTab = -1) noexcept;
    static void Hide() noexcept;
    static void Toggle() noexcept;
    static bool IsVisible() noexcept;
    static void SelectTab(int32_t tabIndex) noexcept;

    // Periodic lightweight UI sync from main game loop (throttled internally so zero frame overhead).
    static void SyncWithTelemetry(const LiveTelemetry& telemetry) noexcept;

    // Clean teardown on app shutdown.
    static void Shutdown() noexcept;

    // Silent offscreen @2x PNG export of any panel tab (0..4) without ordering any window on screen.
    static bool RenderOffscreenSnapshotPNG(int32_t tabIndex,
                                           const std::string& outPath,
                                           int32_t scale,
                                           std::string& outError) noexcept;
};

} // namespace pvz_macos

#endif // PVZ_MACOS_MACTRAINERPANEL_H
