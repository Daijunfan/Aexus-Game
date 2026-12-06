/*
 * MacMenuBridge.mm — Native macOS AppKit Menu Bar Implementation for Plants vs. Zombies
 *
 * Compiled as Objective-C++20 with -fobjc-arc (also ARC/MRC guarded for safety).
 * Intentionally NEVER includes LawnApp.h or SexyAppFramework headers so MacTypes.h
 * `Rect`/`Point` never collide with `Sexy::Rect`/`Sexy::Point`.
 */

#import <Cocoa/Cocoa.h>

#include "MacMenuBridge.h"

#include <atomic>
#include <cstdlib>
#include <cstring>

#if !__has_feature(objc_arc)
#error "MacMenuBridge.mm expects -fobjc-arc (see T09_cmake_integration.md)."
#endif

namespace {

std::atomic<bool> gPendingUnlockAll{false};
std::atomic<bool> gPendingToggleUnlimited{false};
std::atomic<bool> gPendingToggleDoubleSpeed{false};
std::atomic<bool> gPendingToggleMute{false};
std::atomic<bool> gPendingRestoreDefaults{false};

std::atomic<bool> gUnlimitedSunFlag{false};
std::atomic<bool> gDoubleSpeedFlag{false};
std::atomic<bool> gMenuMuteApplied{false};
std::atomic<pvz_macos::UnlockAllCallback> gUnlockCallback{nullptr};

bool gMenuInstalled = false;
pvz_macos::MenuState gLastSyncedState{};

} // namespace

@interface PVZMacMenuTarget : NSObject
@property (nonatomic, strong) NSMenuItem* topLevelGameMenuItem;
@property (nonatomic, strong) NSMenuItem* unlockAllItem;
@property (nonatomic, strong) NSMenuItem* unlimitedSunItem;
@property (nonatomic, strong) NSMenuItem* doubleSpeedItem;
@property (nonatomic, strong) NSMenuItem* muteAudioItem;
@property (nonatomic, strong) NSMenuItem* restoreDefaultsItem;

- (void)onUnlockAllModes:(id)sender;
- (void)onToggleUnlimitedSun:(id)sender;
- (void)onToggleDoubleSpeed:(id)sender;
- (void)onToggleMuteAudio:(id)sender;
- (void)onRestoreClassicDefaults:(id)sender;
- (void)applyStateToMenuItems:(const pvz_macos::MenuState&)state;
@end

@implementation PVZMacMenuTarget

- (void)onUnlockAllModes:(id)sender {
	(void)sender;
	gPendingUnlockAll.store(true, std::memory_order_release);
}

- (void)onToggleUnlimitedSun:(id)sender {
	(void)sender;
	gPendingToggleUnlimited.store(true, std::memory_order_release);
}

- (void)onToggleDoubleSpeed:(id)sender {
	(void)sender;
	gPendingToggleDoubleSpeed.store(true, std::memory_order_release);
}

- (void)onToggleMuteAudio:(id)sender {
	(void)sender;
	gPendingToggleMute.store(true, std::memory_order_release);
}

- (void)onRestoreClassicDefaults:(id)sender {
	(void)sender;
	gPendingRestoreDefaults.store(true, std::memory_order_release);
}

- (void)applyStateToMenuItems:(const pvz_macos::MenuState&)state {
	if (self.unlockAllItem != nil) {
		self.unlockAllItem.state = state.allModesUnlocked ? NSControlStateValueOn : NSControlStateValueOff;
	}
	if (self.unlimitedSunItem != nil) {
		self.unlimitedSunItem.state = state.unlimitedSunNoCooldown ? NSControlStateValueOn : NSControlStateValueOff;
	}
	if (self.doubleSpeedItem != nil) {
		self.doubleSpeedItem.state = state.doubleSpeed ? NSControlStateValueOn : NSControlStateValueOff;
	}
	if (self.muteAudioItem != nil) {
		self.muteAudioItem.state = state.muted ? NSControlStateValueOn : NSControlStateValueOff;
	}
}

@end

namespace {

PVZMacMenuTarget* gMenuTarget = nil;

void RunOnMainThreadSyncIfNeeded(dispatch_block_t block) {
	if ([NSThread isMainThread]) {
		block();
	} else {
		dispatch_sync(dispatch_get_main_queue(), block);
	}
}

bool EnvFlagTruthy(const char* name) noexcept {
	const char* val = std::getenv(name);
	if (!val || val[0] == '\0') {
		return false;
	}
	return std::strcmp(val, "0") != 0 && std::strcmp(val, "false") != 0 && std::strcmp(val, "FALSE") != 0;
}

} // namespace

namespace pvz_macos {

void MacMenuBridge::EnterHeadlessActivationPolicy() noexcept {
	@autoreleasepool {
		RunOnMainThreadSyncIfNeeded(^{
			NSApplication* app = [NSApplication sharedApplication];
			if (app != nil) {
				[app setActivationPolicy:NSApplicationActivationPolicyProhibited];
			}
		});
	}
}

bool MacMenuBridge::IsHeadlessEnvironment() noexcept {
	if (EnvFlagTruthy("PVZ_HEADLESS") || EnvFlagTruthy("SDL_MAC_BACKGROUND_APP")) {
		return true;
	}
	const char* videoDriver = std::getenv("SDL_VIDEO_DRIVER");
	if (videoDriver != nullptr) {
		if (std::strcmp(videoDriver, "dummy") == 0 || std::strcmp(videoDriver, "offscreen") == 0) {
			return true;
		}
	}
	return false;
}

void MacMenuBridge::SetUnlockAllCallback(UnlockAllCallback callback) noexcept {
	gUnlockCallback.store(callback, std::memory_order_release);
}

UnlockAllCallback MacMenuBridge::GetUnlockAllCallback() noexcept {
	return gUnlockCallback.load(std::memory_order_acquire);
}

bool MacMenuBridge::GetUnlimitedSunFlag() noexcept {
	return gUnlimitedSunFlag.load(std::memory_order_acquire);
}

void MacMenuBridge::SetUnlimitedSunFlag(bool enabled) noexcept {
	gUnlimitedSunFlag.store(enabled, std::memory_order_release);
}

bool MacMenuBridge::GetDoubleSpeedFlag() noexcept {
	return gDoubleSpeedFlag.load(std::memory_order_acquire);
}

void MacMenuBridge::SetDoubleSpeedFlag(bool enabled) noexcept {
	gDoubleSpeedFlag.store(enabled, std::memory_order_release);
}

bool MacMenuBridge::IsMenuMuteApplied() noexcept {
	return gMenuMuteApplied.load(std::memory_order_acquire);
}

void MacMenuBridge::SetMenuMuteApplied(bool applied) noexcept {
	gMenuMuteApplied.store(applied, std::memory_order_release);
}

void MacMenuBridge::InstallNativeMenu(const MenuState& initialState) noexcept {
	if (IsHeadlessEnvironment()) {
		return;
	}

	gUnlimitedSunFlag.store(initialState.unlimitedSunNoCooldown, std::memory_order_release);
	gDoubleSpeedFlag.store(initialState.doubleSpeed, std::memory_order_release);
	gLastSyncedState = initialState;

	@autoreleasepool {
		RunOnMainThreadSyncIfNeeded(^{
			if (gMenuInstalled) {
				if (gMenuTarget != nil) {
					[gMenuTarget applyStateToMenuItems:initialState];
				}
				return;
			}

			NSApplication* nsApp = NSApp;
			if (nsApp == nil) {
				nsApp = [NSApplication sharedApplication];
			}
			if (nsApp == nil) {
				return;
			}

			// Do not create a GUI menu bar if running under Prohibited activation policy.
			if ([nsApp activationPolicy] == NSApplicationActivationPolicyProhibited) {
				return;
			}

			NSMenu* mainMenu = [nsApp mainMenu];
			if (mainMenu == nil) {
				mainMenu = [[NSMenu alloc] initWithTitle:@""];
				[nsApp setMainMenu:mainMenu];
			}

			PVZMacMenuTarget* target = [[PVZMacMenuTarget alloc] init];

			NSMenu* gameSubmenu = [[NSMenu alloc] initWithTitle:@"Game"];
			[gameSubmenu setAutoenablesItems:NO];

			const NSEventModifierFlags kShortcutMods = NSEventModifierFlagCommand | NSEventModifierFlagOption;

			// 1. Unlock All Modes & Levels
			NSMenuItem* unlockItem = [[NSMenuItem alloc]
				initWithTitle:@"Unlock All Modes & Levels"
				       action:@selector(onUnlockAllModes:)
				keyEquivalent:@"u"];
			[unlockItem setKeyEquivalentModifierMask:kShortcutMods];
			[unlockItem setTarget:target];
			[gameSubmenu addItem:unlockItem];
			target.unlockAllItem = unlockItem;

			[gameSubmenu addItem:[NSMenuItem separatorItem]];

			// 2. Unlimited Sun & No Cooldown (Original vs. Fun Toggle)
			NSMenuItem* unlimitedItem = [[NSMenuItem alloc]
				initWithTitle:@"Unlimited Sun & No Cooldown"
				       action:@selector(onToggleUnlimitedSun:)
				keyEquivalent:@"s"];
			[unlimitedItem setKeyEquivalentModifierMask:kShortcutMods];
			[unlimitedItem setTarget:target];
			[gameSubmenu addItem:unlimitedItem];
			target.unlimitedSunItem = unlimitedItem;

			// 3. 2x Game Speed (1x vs. 2x Toggle)
			NSMenuItem* speedItem = [[NSMenuItem alloc]
				initWithTitle:@"2x Game Speed"
				       action:@selector(onToggleDoubleSpeed:)
				keyEquivalent:@"f"];
			[speedItem setKeyEquivalentModifierMask:kShortcutMods];
			[speedItem setTarget:target];
			[gameSubmenu addItem:speedItem];
			target.doubleSpeedItem = speedItem;

			// 4. Mute Audio
			NSMenuItem* muteItem = [[NSMenuItem alloc]
				initWithTitle:@"Mute Audio"
				       action:@selector(onToggleMuteAudio:)
				keyEquivalent:@"m"];
			[muteItem setKeyEquivalentModifierMask:kShortcutMods];
			[muteItem setTarget:target];
			[gameSubmenu addItem:muteItem];
			target.muteAudioItem = muteItem;

			[gameSubmenu addItem:[NSMenuItem separatorItem]];

			// 5. Restore Classic Defaults (turns off fun toggles without erasing profile progress)
			NSMenuItem* restoreItem = [[NSMenuItem alloc]
				initWithTitle:@"Restore Classic Defaults"
				       action:@selector(onRestoreClassicDefaults:)
				keyEquivalent:@"r"];
			[restoreItem setKeyEquivalentModifierMask:kShortcutMods];
			[restoreItem setTarget:target];
			[gameSubmenu addItem:restoreItem];
			target.restoreDefaultsItem = restoreItem;

			NSMenuItem* topItem = [[NSMenuItem alloc] initWithTitle:@"Game" action:nil keyEquivalent:@""];
			[topItem setSubmenu:gameSubmenu];
			target.topLevelGameMenuItem = topItem;

			// Insert right after the Application menu (index 1) so SDL3's App & Window menus stay intact.
			const NSInteger insertIdx = ([mainMenu numberOfItems] >= 1) ? 1 : 0;
			[mainMenu insertItem:topItem atIndex:insertIdx];

			[target applyStateToMenuItems:initialState];

			gMenuTarget = target;
			gMenuInstalled = true;
		});
	}
}

void MacMenuBridge::UninstallNativeMenu() noexcept {
	gPendingUnlockAll.store(false, std::memory_order_release);
	gPendingToggleUnlimited.store(false, std::memory_order_release);
	gPendingToggleDoubleSpeed.store(false, std::memory_order_release);
	gPendingToggleMute.store(false, std::memory_order_release);
	gPendingRestoreDefaults.store(false, std::memory_order_release);
	gMenuMuteApplied.store(false, std::memory_order_release);

	@autoreleasepool {
		RunOnMainThreadSyncIfNeeded(^{
			if (!gMenuInstalled) {
				return;
			}
			if (gMenuTarget != nil && gMenuTarget.topLevelGameMenuItem != nil) {
				NSMenu* mainMenu = [NSApp mainMenu];
				if (mainMenu != nil && [mainMenu indexOfItem:gMenuTarget.topLevelGameMenuItem] != NSNotFound) {
					[mainMenu removeItem:gMenuTarget.topLevelGameMenuItem];
				}
			}
			gMenuTarget = nil;
			gMenuInstalled = false;
		});
	}
}

void MacMenuBridge::SyncNativeMenuState(const MenuState& state) noexcept {
	if (!gMenuInstalled || gMenuTarget == nil) {
		return;
	}
	if (state.allModesUnlocked == gLastSyncedState.allModesUnlocked &&
	    state.unlimitedSunNoCooldown == gLastSyncedState.unlimitedSunNoCooldown &&
	    state.doubleSpeed == gLastSyncedState.doubleSpeed &&
	    state.muted == gLastSyncedState.muted) {
		return;
	}

	gLastSyncedState = state;
	@autoreleasepool {
		const MenuState copy = state;
		RunOnMainThreadSyncIfNeeded(^{
			if (gMenuInstalled && gMenuTarget != nil) {
				[gMenuTarget applyStateToMenuItems:copy];
			}
		});
	}
}

bool MacMenuBridge::ConsumePendingCommands(PendingMenuCommands& outCommands) noexcept {
	outCommands.unlockAll = gPendingUnlockAll.exchange(false, std::memory_order_acq_rel);
	outCommands.toggleUnlimitedSunNoCooldown = gPendingToggleUnlimited.exchange(false, std::memory_order_acq_rel);
	outCommands.toggleDoubleSpeed = gPendingToggleDoubleSpeed.exchange(false, std::memory_order_acq_rel);
	outCommands.toggleMute = gPendingToggleMute.exchange(false, std::memory_order_acq_rel);
	outCommands.restoreClassicDefaults = gPendingRestoreDefaults.exchange(false, std::memory_order_acq_rel);

	return outCommands.unlockAll ||
	       outCommands.toggleUnlimitedSunNoCooldown ||
	       outCommands.toggleDoubleSpeed ||
	       outCommands.toggleMute ||
	       outCommands.restoreClassicDefaults;
}

bool MacMenuBridge::IsInstalled() noexcept {
	return gMenuInstalled;
}

void MacMenuBridge::RequestUnlockAll() noexcept {
	gPendingUnlockAll.store(true, std::memory_order_release);
}

void MacMenuBridge::RequestToggleUnlimitedSunNoCooldown() noexcept {
	gPendingToggleUnlimited.store(true, std::memory_order_release);
}

void MacMenuBridge::RequestToggleDoubleSpeed() noexcept {
	gPendingToggleDoubleSpeed.store(true, std::memory_order_release);
}

void MacMenuBridge::RequestToggleMute() noexcept {
	gPendingToggleMute.store(true, std::memory_order_release);
}

void MacMenuBridge::RequestRestoreClassicDefaults() noexcept {
	gPendingRestoreDefaults.store(true, std::memory_order_release);
}

MenuState MacMenuBridge::GetState() noexcept {
	return gLastSyncedState;
}

} // namespace pvz_macos
