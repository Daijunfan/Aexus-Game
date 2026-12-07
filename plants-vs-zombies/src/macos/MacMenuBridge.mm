/*
 * MacMenuBridge.mm — Native macOS AppKit Menu Bar ("作弊器" & "任意选关")
 *
 * Compiled as Objective-C++20 with -fobjc-arc.
 * Intentionally NEVER includes LawnApp.h or SexyAppFramework headers so MacTypes.h
 * `Rect`/`Point` never collide with `Sexy::Rect`/`Sexy::Point`.
 */

#import <Cocoa/Cocoa.h>

#include "MacMenuBridge.h"
#include "CheatManager.h"
#include "MacTrainerPanel.h"
#include "StageCatalog.h"

#include <atomic>
#include <cstdlib>
#include <cstring>

#if !__has_feature(objc_arc)
#error "MacMenuBridge.mm requires -fobjc-arc"
#endif

namespace {

std::atomic<bool> gPendingToggleMute{false};
std::atomic<bool> gPendingRestoreAudio{false};
std::atomic<bool> gMenuMuteApplied{false};
std::atomic<pvz_macos::UnlockAllCallback> gUnlockCallback{nullptr};

bool gMenuInstalled = false;
pvz_macos::MenuState gLastSyncedState{};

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

@interface PVZMacMenuTarget : NSObject
@property (nonatomic, strong) NSMenuItem* topCheatsMenuItem;
@property (nonatomic, strong) NSMenuItem* topStagePickerMenuItem;

@property (nonatomic, strong) NSMenuItem* showPanelItem;
@property (nonatomic, strong) NSMenuItem* unlockAllItem;
@property (nonatomic, strong) NSMenuItem* infiniteCoinsItem;
@property (nonatomic, strong) NSMenuItem* infiniteGardenItem;
@property (nonatomic, strong) NSMenuItem* infiniteSunItem;
@property (nonatomic, strong) NSMenuItem* noCooldownItem;
@property (nonatomic, strong) NSMenuItem* autoCollectItem;
@property (nonatomic, strong) NSMenuItem* plantInvincibleItem;
@property (nonatomic, strong) NSMenuItem* zombieOneHitKillItem;
@property (nonatomic, strong) NSMenuItem* purpleDirectPlantItem;
@property (nonatomic, strong) NSMenuItem* speed1xItem;
@property (nonatomic, strong) NSMenuItem* speed2xItem;
@property (nonatomic, strong) NSMenuItem* speed3xItem;
@property (nonatomic, strong) NSMenuItem* muteAudioItem;

- (void)applyStateToMenuItems:(const pvz_macos::MenuState&)state;
@end

@implementation PVZMacMenuTarget

- (void)onToggleTrainerPanel:(id)sender {
    (void)sender;
    pvz_macos::MacTrainerPanel::Toggle();
}

- (void)onOpenStagePickerTab:(NSMenuItem*)sender {
    pvz_macos::MacTrainerPanel::Show(static_cast<int32_t>(sender.tag));
}

- (void)onUnlockAllModes:(id)sender {
    (void)sender;
    pvz_macos::CheatManager::RequestUnlockAllModes();
}

- (void)onGrant999Diamonds:(id)sender {
    (void)sender;
    pvz_macos::CheatManager::RequestGrantDiamonds(999);
}

- (void)onEnableAllCheats:(id)sender {
    (void)sender;
    pvz_macos::CheatManager::RequestEnableAllFunCheats();
}

- (void)onToggleCheatItem:(NSMenuItem*)sender {
    const auto cid = static_cast<pvz_macos::CheatToggleId>(sender.tag);
    pvz_macos::CheatManager::RequestToggle(cid);
}

- (void)onSelectGameSpeed:(NSMenuItem*)sender {
    pvz_macos::CheatManager::RequestSetGameSpeed(static_cast<int32_t>(sender.tag));
}

- (void)onToggleMuteAudio:(id)sender {
    (void)sender;
    gPendingToggleMute.store(true, std::memory_order_release);
}

- (void)onRestoreClassicDefaults:(id)sender {
    (void)sender;
    pvz_macos::CheatManager::RequestRestoreClassicBalance();
    gPendingRestoreAudio.store(true, std::memory_order_release);
}

- (void)onJumpToStage:(NSMenuItem*)sender {
    pvz_macos::CheatManager::RequestStageJump(static_cast<int32_t>(sender.tag), -1);
}

- (void)onJumpPoolEndlessPreset:(NSMenuItem*)sender {
    pvz_macos::CheatManager::RequestEndlessFlagsJump(static_cast<int32_t>(sender.tag), true);
}

- (void)applyStateToMenuItems:(const pvz_macos::MenuState&)state {
    auto setCheck = [](NSMenuItem* item, bool on) {
        if (item != nil) {
            item.state = on ? NSControlStateValueOn : NSControlStateValueOff;
        }
    };
    setCheck(self.showPanelItem,        state.trainerPanelVisible);
    setCheck(self.unlockAllItem,        state.allModesUnlocked);
    setCheck(self.infiniteCoinsItem,    state.cheats.infiniteCoins);
    setCheck(self.infiniteGardenItem,   state.cheats.infiniteGardenSupplies);
    setCheck(self.infiniteSunItem,      state.cheats.infiniteSun);
    setCheck(self.noCooldownItem,       state.cheats.noCooldown);
    setCheck(self.autoCollectItem,      state.cheats.autoCollect);
    setCheck(self.plantInvincibleItem,  state.cheats.plantInvincible);
    setCheck(self.zombieOneHitKillItem, state.cheats.zombieOneHitKill);
    setCheck(self.purpleDirectPlantItem, state.cheats.purpleDirectPlant);
    setCheck(self.speed1xItem,          state.cheats.speedMultiplier == 1);
    setCheck(self.speed2xItem,          state.cheats.speedMultiplier == 2);
    setCheck(self.speed3xItem,          state.cheats.speedMultiplier == 3);
    setCheck(self.muteAudioItem,        state.muted);
}

@end

namespace {

PVZMacMenuTarget* gMenuTarget = nil;

NSMenuItem* MakeItem(NSString* title, SEL action, NSString* keyEq, NSEventModifierFlags mods, id target, NSInteger tag = 0) {
    NSMenuItem* item = [[NSMenuItem alloc] initWithTitle:title action:action keyEquivalent:(keyEq ? keyEq : @"")];
    if (keyEq && keyEq.length > 0) {
        [item setKeyEquivalentModifierMask:mods];
    }
    [item setTarget:target];
    [item setTag:tag];
    return item;
}

void AppendCategorySubmenu(NSMenu* parentMenu,
                           NSString* submenuTitle,
                           pvz_macos::StageCategory category,
                           PVZMacMenuTarget* target) {
    NSMenu* sub = [[NSMenu alloc] initWithTitle:submenuTitle];
    [sub setAutoenablesItems:NO];
    const auto list = pvz_macos::StageCatalog::GetByCategory(category);
    for (const auto* e : list) {
        NSString* tZh = e->titleZh ? ([NSString stringWithUTF8String:e->titleZh] ?: @"") : @"";
        NSString* sZh = e->subtitleZh ? ([NSString stringWithUTF8String:e->subtitleZh] ?: @"") : @"";
        NSString* itemTitle = [NSString stringWithFormat:@"%@  (%@)", tZh, sZh];
        NSMenuItem* item = MakeItem(itemTitle, @selector(onJumpToStage:), @"", 0, target, e->id);
        [sub addItem:item];
    }
    NSMenuItem* holder = [[NSMenuItem alloc] initWithTitle:submenuTitle action:nil keyEquivalent:@""];
    [holder setSubmenu:sub];
    [parentMenu addItem:holder];
}

} // namespace

namespace pvz_macos {

void MacMenuBridge::EnterHeadlessActivationPolicy() noexcept {
    @autoreleasepool {
        RunOnMainThreadSyncIfNeeded(^{
            NSApplication* app = [NSApplication sharedApplication];
            if (app != nil) {
                // Accessory policy suppresses Dock icon, menu bar, and foreground focus steal,
                // while still allowing offscreen NSBitmapImageRep rendering for panel snapshots.
                [app setActivationPolicy:NSApplicationActivationPolicyAccessory];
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

bool MacMenuBridge::IsAppActiveOnMac() noexcept {
    if (IsHeadlessEnvironment()) {
        return true;
    }
    __block bool active = false;
    @autoreleasepool {
        if ([NSThread isMainThread]) {
            active = (NSApp != nil && [NSApp isActive]);
        } else {
            dispatch_sync(dispatch_get_main_queue(), ^{
                active = (NSApp != nil && [NSApp isActive]);
            });
        }
    }
    return active;
}

void MacMenuBridge::SetUnlockAllCallback(UnlockAllCallback callback) noexcept {
    gUnlockCallback.store(callback, std::memory_order_release);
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

    gLastSyncedState = initialState;

    @autoreleasepool {
        RunOnMainThreadSyncIfNeeded(^{
            if (gMenuInstalled) {
                if (gMenuTarget != nil) {
                    [gMenuTarget applyStateToMenuItems:initialState];
                }
                return;
            }

            NSApplication* nsApp = NSApp ? NSApp : [NSApplication sharedApplication];
            if (nsApp == nil || [nsApp activationPolicy] != NSApplicationActivationPolicyRegular) {
                return;
            }

            NSMenu* mainMenu = [nsApp mainMenu];
            if (mainMenu == nil) {
                mainMenu = [[NSMenu alloc] initWithTitle:@""];
                [nsApp setMainMenu:mainMenu];
            }

            PVZMacMenuTarget* target = [[PVZMacMenuTarget alloc] init];
            const NSEventModifierFlags kMods = NSEventModifierFlagCommand | NSEventModifierFlagOption;

            // =========================================================================
            // Menu 1: 作弊器 (Cheats)
            // =========================================================================
            NSMenu* cheatsMenu = [[NSMenu alloc] initWithTitle:@"作弊器"];
            [cheatsMenu setAutoenablesItems:NO];

            target.showPanelItem = MakeItem(@"显示作弊与选关控制浮窗...", @selector(onToggleTrainerPanel:), @"t", kMods, target);
            [cheatsMenu addItem:target.showPanelItem];

            [cheatsMenu addItem:[NSMenuItem separatorItem]];

            target.unlockAllItem = MakeItem(@"一键解锁全模式与全植物", @selector(onUnlockAllModes:), @"u", kMods, target);
            [cheatsMenu addItem:target.unlockAllItem];

            [cheatsMenu addItem:MakeItem(@"一键赠满 999 颗钻石 (+$999,990)", @selector(onGrant999Diamonds:), @"d", kMods, target)];
            [cheatsMenu addItem:MakeItem(@"一键开启全部爽玩开关", @selector(onEnableAllCheats:), @"a", kMods, target)];

            [cheatsMenu addItem:[NSMenuItem separatorItem]];

            target.infiniteCoinsItem = MakeItem(@"无限金币 ($999,990 & 商店免扣费)",
                                                @selector(onToggleCheatItem:), @"c", kMods, target,
                                                static_cast<NSInteger>(CheatToggleId::InfiniteCoins));
            [cheatsMenu addItem:target.infiniteCoinsItem];

            target.infiniteGardenItem = MakeItem(@"无限花园补给 + 蜗牛永不休眠",
                                                 @selector(onToggleCheatItem:), @"g", kMods, target,
                                                 static_cast<NSInteger>(CheatToggleId::InfiniteGardenSupplies));
            [cheatsMenu addItem:target.infiniteGardenItem];

            target.infiniteSunItem = MakeItem(@"无限阳光 (锁定 9990)",
                                              @selector(onToggleCheatItem:), @"s", kMods, target,
                                              static_cast<NSInteger>(CheatToggleId::InfiniteSun));
            [cheatsMenu addItem:target.infiniteSunItem];

            target.noCooldownItem = MakeItem(@"全卡片零冷却 (No Cooldown)",
                                             @selector(onToggleCheatItem:), @"n", kMods, target,
                                             static_cast<NSInteger>(CheatToggleId::NoCooldown));
            [cheatsMenu addItem:target.noCooldownItem];

            target.autoCollectItem = MakeItem(@"自动收集阳光 / 金币 / 钻石 / 礼盒",
                                              @selector(onToggleCheatItem:), @"e", kMods, target,
                                              static_cast<NSInteger>(CheatToggleId::AutoCollect));
            [cheatsMenu addItem:target.autoCollectItem];

            target.plantInvincibleItem = MakeItem(@"植物绝对无敌 (零啃咬 / 免碾压爆炸)",
                                                  @selector(onToggleCheatItem:), @"i", kMods, target,
                                                  static_cast<NSInteger>(CheatToggleId::PlantInvincible));
            [cheatsMenu addItem:target.plantInvincibleItem];

            target.zombieOneHitKillItem = MakeItem(@"僵尸一击必杀 (含巨人 & 僵王)",
                                                   @selector(onToggleCheatItem:), @"k", kMods, target,
                                                   static_cast<NSInteger>(CheatToggleId::ZombieOneHitKill));
            [cheatsMenu addItem:target.zombieOneHitKillItem];

            target.purpleDirectPlantItem = MakeItem(@"紫卡直接免前置种植",
                                                    @selector(onToggleCheatItem:), @"p", kMods, target,
                                                    static_cast<NSInteger>(CheatToggleId::PurpleDirectPlant));
            [cheatsMenu addItem:target.purpleDirectPlantItem];

            [cheatsMenu addItem:[NSMenuItem separatorItem]];

            target.speed1xItem = MakeItem(@"游戏速度：1x 经典原速", @selector(onSelectGameSpeed:), @"1", kMods, target, 1);
            target.speed2xItem = MakeItem(@"游戏速度：2x 爽快倍速", @selector(onSelectGameSpeed:), @"2", kMods, target, 2);
            target.speed3xItem = MakeItem(@"游戏速度：3x 极速推关", @selector(onSelectGameSpeed:), @"3", kMods, target, 3);
            [cheatsMenu addItem:target.speed1xItem];
            [cheatsMenu addItem:target.speed2xItem];
            [cheatsMenu addItem:target.speed3xItem];

            [cheatsMenu addItem:[NSMenuItem separatorItem]];

            target.muteAudioItem = MakeItem(@"静音音频 (Mute Audio)", @selector(onToggleMuteAudio:), @"m", kMods, target);
            [cheatsMenu addItem:target.muteAudioItem];

            [cheatsMenu addItem:MakeItem(@"还原经典原版平衡", @selector(onRestoreClassicDefaults:), @"r", kMods, target)];

            NSMenuItem* topCheats = [[NSMenuItem alloc] initWithTitle:@"作弊器" action:nil keyEquivalent:@""];
            [topCheats setSubmenu:cheatsMenu];
            target.topCheatsMenuItem = topCheats;

            // =========================================================================
            // Menu 2: 任意选关 (Stage Picker)
            // =========================================================================
            NSMenu* stageMenu = [[NSMenu alloc] initWithTitle:@"任意选关"];
            [stageMenu setAutoenablesItems:NO];

            [stageMenu addItem:MakeItem(@"打开选关控制窗（冒险 50 关面板）...", @selector(onOpenStagePickerTab:), @"", 0, target, 1)];

            if (const auto* boss = StageCatalog::FindByQuery("5-10")) {
                [stageMenu addItem:MakeItem(@"⚡ 一键直达 5-10 僵王博士 Boss 战", @selector(onJumpToStage:), @"b", kMods, target, boss->id)];
            }
            if (const auto* endless = StageCatalog::FindByQuery("survival-pool-endless")) {
                [stageMenu addItem:MakeItem(@"🌊 一键直达 泳池无尽生存", @selector(onJumpToStage:), @"", 0, target, endless->id)];
            }

            [stageMenu addItem:[NSMenuItem separatorItem]];

            AppendCategorySubmenu(stageMenu, @"冒险模式 · 白天 (1-1 至 1-10)", StageCategory::AdventureDay, target);
            AppendCategorySubmenu(stageMenu, @"冒险模式 · 黑夜 (2-1 至 2-10)", StageCategory::AdventureNight, target);
            AppendCategorySubmenu(stageMenu, @"冒险模式 · 泳池 (3-1 至 3-10)", StageCategory::AdventurePool, target);
            AppendCategorySubmenu(stageMenu, @"冒险模式 · 浓雾 (4-1 至 4-10)", StageCategory::AdventureFog, target);
            AppendCategorySubmenu(stageMenu, @"冒险模式 · 屋顶 (5-1 至 5-10)", StageCategory::AdventureRoof, target);

            [stageMenu addItem:[NSMenuItem separatorItem]];

            AppendCategorySubmenu(stageMenu, @"迷你游戏 · 全部 20 关", StageCategory::MiniGames, target);
            AppendCategorySubmenu(stageMenu, @"解谜模式 · 破罐者 (9 关 + 无尽)", StageCategory::PuzzleVasebreaker, target);
            AppendCategorySubmenu(stageMenu, @"解谜模式 · 我是僵尸 (9 关 + 无尽)", StageCategory::PuzzleIZombie, target);
            AppendCategorySubmenu(stageMenu, @"生存模式 · 10 关 + 泳池无尽", StageCategory::Survival, target);

            // Custom Pool Endless Flag Jump submenu
            NSMenu* endlessWaveMenu = [[NSMenu alloc] initWithTitle:@"泳池无尽 · 自定义旗帜直达"];
            [endlessWaveMenu setAutoenablesItems:NO];
            const int flagPresets[] = {0, 4, 10, 20, 40, 50, 100, 200};
            for (int fl : flagPresets) {
                NSString* flTitle = (fl == 10)
                    ? @"跳至第 10 面旗帜（红眼巨人正式登场）"
                    : [NSString stringWithFormat:@"跳至第 %d 面旗帜（保留当前草坪阵型）", fl];
                [endlessWaveMenu addItem:MakeItem(flTitle, @selector(onJumpPoolEndlessPreset:), @"", 0, target, fl)];
            }
            [endlessWaveMenu addItem:[NSMenuItem separatorItem]];
            [endlessWaveMenu addItem:MakeItem(@"打开输入任意自定义旗帜数...", @selector(onOpenStagePickerTab:), @"", 0, target, 4)];
            NSMenuItem* endlessHolder = [[NSMenuItem alloc] initWithTitle:@"泳池无尽 · 自定义旗帜/波数测试" action:nil keyEquivalent:@""];
            [endlessHolder setSubmenu:endlessWaveMenu];
            [stageMenu addItem:endlessHolder];

            [stageMenu addItem:[NSMenuItem separatorItem]];

            const auto extras = StageCatalog::GetByCategory(StageCategory::Extras);
            for (const auto* ex : extras) {
                NSString* exTitle = [NSString stringWithUTF8String:ex->titleZh];
                [stageMenu addItem:MakeItem(exTitle, @selector(onJumpToStage:), @"", 0, target, ex->id)];
            }

            NSMenuItem* topStages = [[NSMenuItem alloc] initWithTitle:@"任意选关" action:nil keyEquivalent:@""];
            [topStages setSubmenu:stageMenu];
            target.topStagePickerMenuItem = topStages;

            const NSInteger insertIdx = ([mainMenu numberOfItems] >= 1) ? 1 : 0;
            [mainMenu insertItem:topCheats atIndex:insertIdx];
            [mainMenu insertItem:topStages atIndex:(insertIdx + 1)];

            [target applyStateToMenuItems:initialState];
            gMenuTarget = target;
            gMenuInstalled = true;
        });
    }
}

void MacMenuBridge::UninstallNativeMenu() noexcept {
    gPendingToggleMute.store(false, std::memory_order_release);
    gPendingRestoreAudio.store(false, std::memory_order_release);
    gMenuMuteApplied.store(false, std::memory_order_release);

    @autoreleasepool {
        RunOnMainThreadSyncIfNeeded(^{
            if (gMenuInstalled && gMenuTarget != nil) {
                NSMenu* mainMenu = [NSApp mainMenu];
                if (mainMenu != nil) {
                    if (gMenuTarget.topStagePickerMenuItem != nil &&
                        [mainMenu indexOfItem:gMenuTarget.topStagePickerMenuItem] != -1) {
                        [mainMenu removeItem:gMenuTarget.topStagePickerMenuItem];
                    }
                    if (gMenuTarget.topCheatsMenuItem != nil &&
                        [mainMenu indexOfItem:gMenuTarget.topCheatsMenuItem] != -1) {
                        [mainMenu removeItem:gMenuTarget.topCheatsMenuItem];
                    }
                }
            }
            gMenuTarget = nil;
            gMenuInstalled = false;
        });
    }
}

void MacMenuBridge::SyncNativeMenuState(const MenuState& state) noexcept {
    if (!gMenuInstalled || IsHeadlessEnvironment()) {
        return;
    }
    if (state == gLastSyncedState) {
        return;
    }
    gLastSyncedState = state;

    @autoreleasepool {
        RunOnMainThreadSyncIfNeeded(^{
            if (gMenuTarget != nil) {
                [gMenuTarget applyStateToMenuItems:state];
            }
        });
    }
}

bool MacMenuBridge::ConsumePendingCommands(PendingMenuCommands& outCommands) noexcept {
    outCommands.toggleMute = gPendingToggleMute.exchange(false, std::memory_order_acq_rel);
    outCommands.restoreClassicDefaults = gPendingRestoreAudio.exchange(false, std::memory_order_acq_rel);
    return outCommands.toggleMute || outCommands.restoreClassicDefaults;
}

bool MacMenuBridge::IsInstalled() noexcept {
    return gMenuInstalled;
}

void MacMenuBridge::RequestToggleMute() noexcept {
    gPendingToggleMute.store(true, std::memory_order_release);
}

MenuState MacMenuBridge::GetState() noexcept {
    return gLastSyncedState;
}

} // namespace pvz_macos
