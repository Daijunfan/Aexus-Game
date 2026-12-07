/*
 * MacTrainerPanel.mm — Non-Activating Floating Cheat & Stage Picker Window (macOS AppKit)
 *
 * Compiled as Objective-C++20 with -fobjc-arc.
 * Intentionally NEVER includes LawnApp.h or SexyAppFramework headers so MacTypes.h
 * `Rect`/`Point` never collide with `Sexy::Rect`/`Sexy::Point`.
 */

#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>

#include "MacTrainerPanel.h"
#include "CheatManager.h"
#include "MacMenuBridge.h"
#include "StageCatalog.h"

#include <algorithm>
#include <cstdio>
#include <filesystem>

#if !__has_feature(objc_arc)
#error "MacTrainerPanel.mm requires -fobjc-arc"
#endif

namespace {

constexpr CGFloat kPanelWidth  = 780.0;
constexpr CGFloat kPanelHeight = 600.0;

NSColor* ColorRGBA(CGFloat r, CGFloat g, CGFloat b, CGFloat a = 1.0) {
    return [NSColor colorWithSRGBRed:r / 255.0 green:g / 255.0 blue:b / 255.0 alpha:a];
}

NSFont* FontMedium(CGFloat size) {
    NSFont* f = [NSFont systemFontOfSize:size weight:NSFontWeightMedium];
    return f ? f : [NSFont systemFontOfSize:size];
}

NSFont* FontBold(CGFloat size) {
    NSFont* f = [NSFont systemFontOfSize:size weight:NSFontWeightSemibold];
    return f ? f : [NSFont boldSystemFontOfSize:size];
}

NSFont* FontMono(CGFloat size) {
    NSFont* f = [NSFont monospacedDigitSystemFontOfSize:size weight:NSFontWeightSemibold];
    return f ? f : FontBold(size);
}

NSString* UTF8Str(const char* s) {
    if (!s || s[0] == '\0') {
        return @"";
    }
    NSString* ns = [NSString stringWithUTF8String:s];
    return ns ? ns : @"";
}

NSTextField* MakeLabel(NSString* text, NSFont* font, NSColor* color, NSTextAlignment align = NSTextAlignmentLeft) {
    NSTextField* lbl = [NSTextField labelWithString:(text ? text : @"")];
    lbl.font = font;
    lbl.textColor = color;
    lbl.alignment = align;
    lbl.lineBreakMode = NSLineBreakByTruncatingTail;
    return lbl;
}

} // namespace

// Flipped top-down coordinate container so layout math is exact and crystal clear
@interface PVZFlippedView : NSView
@property (nonatomic, strong) NSColor* bgColor;
@property (nonatomic, strong) NSColor* borderColor;
@property (nonatomic, assign) CGFloat cornerRadius;
@property (nonatomic, assign) CGFloat borderWidth;
@end

@implementation PVZFlippedView
- (BOOL)isFlipped {
    return YES;
}
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSRect bounds = self.bounds;
    if (self.bgColor != nil) {
        NSBezierPath* path = [NSBezierPath bezierPathWithRoundedRect:bounds
                                                             xRadius:self.cornerRadius
                                                             yRadius:self.cornerRadius];
        [self.bgColor setFill];
        [path fill];
    }
    if (self.borderColor != nil && self.borderWidth > 0.0) {
        NSRect inset = NSInsetRect(bounds, self.borderWidth * 0.5, self.borderWidth * 0.5);
        NSBezierPath* strokePath = [NSBezierPath bezierPathWithRoundedRect:inset
                                                                   xRadius:self.cornerRadius
                                                                   yRadius:self.cornerRadius];
        strokePath.lineWidth = self.borderWidth;
        [self.borderColor setStroke];
        [strokePath stroke];
    }
}
@end

// Custom-drawn crisp tactile button that never clips dark-mode text or steals key focus
@interface PVZActionButton : NSButton
@property (nonatomic, copy) NSString* badgeText;
@property (nonatomic, copy) NSString* mainTitle;
@property (nonatomic, copy) NSString* enTitle;
@property (nonatomic, copy) NSString* subTitle;
@property (nonatomic, strong) NSColor* fillNormal;
@property (nonatomic, strong) NSColor* fillHighlight;
@property (nonatomic, strong) NSColor* strokeColor;
@property (nonatomic, strong) NSColor* titleColor;
@property (nonatomic, strong) NSColor* subColor;
@property (nonatomic, strong) NSColor* badgeBgColor;
@property (nonatomic, assign) BOOL compactMode;
@end

@implementation PVZActionButton

- (BOOL)acceptsFirstResponder {
    return NO;
}

- (void)drawRect:(NSRect)dirtyRect {
    (void)dirtyRect;
    NSRect r = NSInsetRect(self.bounds, 0.5, 0.5);
    const CGFloat radius = self.compactMode ? 6.0 : 8.0;
    NSBezierPath* bgPath = [NSBezierPath bezierPathWithRoundedRect:r xRadius:radius yRadius:radius];

    NSColor* fill = (self.isHighlighted && self.fillHighlight) ? self.fillHighlight : self.fillNormal;
    if (!fill) {
        fill = ColorRGBA(33, 49, 37);
    }
    [fill setFill];
    [bgPath fill];

    if (self.strokeColor) {
        bgPath.lineWidth = 1.0;
        [self.strokeColor setStroke];
        [bgPath stroke];
    }

    NSMutableParagraphStyle* centerStyle = [[NSMutableParagraphStyle alloc] init];
    centerStyle.alignment = NSTextAlignmentCenter;
    centerStyle.lineBreakMode = NSLineBreakByTruncatingTail;

    NSMutableParagraphStyle* leftStyle = [[NSMutableParagraphStyle alloc] init];
    leftStyle.alignment = NSTextAlignmentLeft;
    leftStyle.lineBreakMode = NSLineBreakByTruncatingTail;

    NSColor* tColor = self.titleColor ? self.titleColor : ColorRGBA(242, 247, 240);
    NSColor* sColor = self.subColor ? self.subColor : ColorRGBA(168, 192, 172);

    if (self.compactMode) {
        // Adventure 50 grid cell: crisp code on top, note on bottom
        NSDictionary* topAttrs = @{
            NSFontAttributeName: FontMono(12.5),
            NSForegroundColorAttributeName: tColor,
            NSParagraphStyleAttributeName: centerStyle
        };
        [self.mainTitle drawInRect:NSMakeRect(2, 4, r.size.width - 4, 17) withAttributes:topAttrs];

        if (self.subTitle.length > 0) {
            NSDictionary* botAttrs = @{
                NSFontAttributeName: FontMedium(9.5),
                NSForegroundColorAttributeName: sColor,
                NSParagraphStyleAttributeName: centerStyle
            };
            [self.subTitle drawInRect:NSMakeRect(2, 22, r.size.width - 4, 14) withAttributes:botAttrs];
        }
        return;
    }

    const bool narrowCard = (r.size.width < 155.0);
    CGFloat textLeft = 10.0;
    if (self.badgeText.length > 0) {
        const CGFloat minBadgeW = narrowCard ? 38.0 : 42.0;
        const CGFloat badgeW = std::max<CGFloat>(minBadgeW, static_cast<CGFloat>(self.badgeText.length) * (narrowCard ? 6.8 : 7.5) + (narrowCard ? 8.0 : 10.0));
        NSRect badgeRect = NSMakeRect(narrowCard ? 6.0 : 8.0, (r.size.height - 20.0) * 0.5, badgeW, 20.0);
        if (self.subTitle.length > 0 && r.size.height >= 50.0) {
            badgeRect.origin.y = 9.0;
        }
        NSBezierPath* bPath = [NSBezierPath bezierPathWithRoundedRect:badgeRect xRadius:4.0 yRadius:4.0];
        [(self.badgeBgColor ? self.badgeBgColor : ColorRGBA(52, 82, 58)) setFill];
        [bPath fill];

        NSDictionary* badgeAttrs = @{
            NSFontAttributeName: FontMono(narrowCard ? 10.0 : 10.5),
            NSForegroundColorAttributeName: ColorRGBA(250, 224, 130),
            NSParagraphStyleAttributeName: centerStyle
        };
        [self.badgeText drawInRect:NSMakeRect(badgeRect.origin.x, badgeRect.origin.y + 2.5, badgeRect.size.width, 16.0)
                    withAttributes:badgeAttrs];
        textLeft = NSMaxX(badgeRect) + (narrowCard ? 6.0 : 8.0);
    }

    const CGFloat mainFontPt = narrowCard ? 11.2 : 12.5;
    const CGFloat subFontPt  = narrowCard ? 10.0 : 10.5;

    if (self.subTitle.length > 0 && r.size.height >= 48.0) {
        if (self.badgeText.length > 0) {
            NSDictionary* titleAttrs = @{
                NSFontAttributeName: FontBold(mainFontPt),
                NSForegroundColorAttributeName: tColor,
                NSParagraphStyleAttributeName: leftStyle
            };
            [self.mainTitle drawInRect:NSMakeRect(textLeft, 9.0, r.size.width - textLeft - (narrowCard ? 5.0 : 8.0), 18.0)
                        withAttributes:titleAttrs];

            if (self.enTitle.length > 0 && r.size.height >= 72.0) {
                NSDictionary* enAttrs = @{
                    NSFontAttributeName: FontMedium(9.5),
                    NSForegroundColorAttributeName: ColorRGBA(134, 162, 140),
                    NSParagraphStyleAttributeName: leftStyle
                };
                [self.enTitle drawInRect:NSMakeRect(narrowCard ? 7.0 : 9.0, 33.0, r.size.width - (narrowCard ? 12.0 : 16.0), 14.0)
                          withAttributes:enAttrs];

                NSDictionary* subAttrs = @{
                    NSFontAttributeName: FontMedium(subFontPt),
                    NSForegroundColorAttributeName: sColor,
                    NSParagraphStyleAttributeName: leftStyle
                };
                [self.subTitle drawInRect:NSMakeRect(narrowCard ? 7.0 : 9.0, 50.0, r.size.width - (narrowCard ? 12.0 : 16.0), 16.0)
                           withAttributes:subAttrs];
            } else {
                NSDictionary* subAttrs = @{
                    NSFontAttributeName: FontMedium(subFontPt),
                    NSForegroundColorAttributeName: sColor,
                    NSParagraphStyleAttributeName: leftStyle
                };
                [self.subTitle drawInRect:NSMakeRect(narrowCard ? 7.0 : 10.0, 32.0, r.size.width - (narrowCard ? 12.0 : 18.0), 16.0)
                           withAttributes:subAttrs];
            }
        } else {
            NSDictionary* titleAttrs = @{
                NSFontAttributeName: FontBold(mainFontPt),
                NSForegroundColorAttributeName: tColor,
                NSParagraphStyleAttributeName: centerStyle
            };
            [self.mainTitle drawInRect:NSMakeRect(6.0, 8.0, r.size.width - 12.0, 18.0)
                        withAttributes:titleAttrs];
            NSDictionary* subAttrs = @{
                NSFontAttributeName: FontMedium(subFontPt),
                NSForegroundColorAttributeName: sColor,
                NSParagraphStyleAttributeName: centerStyle
            };
            [self.subTitle drawInRect:NSMakeRect(6.0, 29.0, r.size.width - 12.0, 16.0)
                       withAttributes:subAttrs];
        }
    } else {
        NSDictionary* titleAttrs = @{
            NSFontAttributeName: FontBold(mainFontPt),
            NSForegroundColorAttributeName: tColor,
            NSParagraphStyleAttributeName: (self.badgeText.length > 0 ? leftStyle : centerStyle)
        };
        const CGFloat x = (self.badgeText.length > 0) ? textLeft : 6.0;
        const CGFloat w = (self.badgeText.length > 0) ? (r.size.width - textLeft - 6.0) : (r.size.width - 12.0);
        [self.mainTitle drawInRect:NSMakeRect(x, (r.size.height - 18.0) * 0.5, w, 18.0)
                    withAttributes:titleAttrs];
    }
}

@end

// Non-activating floating NSPanel subclass so gameplay never freezes when interacting
@interface PVZFloatingTrainerPanel : NSPanel
@end

@implementation PVZFloatingTrainerPanel
- (BOOL)canBecomeKeyWindow {
    return YES;
}
- (BOOL)canBecomeMainWindow {
    return NO;
}
@end

@interface PVZTrainerWindowController : NSObject <NSWindowDelegate>
@property (nonatomic, strong) PVZFloatingTrainerPanel* panel;
@property (nonatomic, strong) PVZFlippedView* rootView;
@property (nonatomic, strong) NSTextField* locationLabel;
@property (nonatomic, strong) NSTextField* sunBadgeLabel;
@property (nonatomic, strong) NSTextField* coinsBadgeLabel;
@property (nonatomic, strong) NSTextField* gardenBadgeLabel;
@property (nonatomic, strong) NSTextField* speedBadgeLabel;
@property (nonatomic, strong) NSSegmentedControl* tabControl;
@property (nonatomic, strong) NSArray<PVZFlippedView*>* tabPages;
@property (nonatomic, strong) NSMutableArray<NSSwitch*>* cheatSwitches;
@property (nonatomic, strong) NSSegmentedControl* speedControl;
@property (nonatomic, strong) NSTextField* endlessFlagInput;
@property (nonatomic, strong) NSTextField* endlessLiveHintLabel;
@property (nonatomic, assign) int32_t currentTab;

- (instancetype)initPanel;
- (void)selectTab:(int32_t)index;
- (void)applyTelemetry:(const pvz_macos::LiveTelemetry&)t;
@end

@implementation PVZTrainerWindowController

- (PVZActionButton*)makeButtonWithFrame:(NSRect)frame
                                  badge:(NSString*)badge
                                  title:(NSString*)title
                               subtitle:(NSString*)subtitle
                            highlighted:(BOOL)highlighted
                                 action:(SEL)action
                                    tag:(NSInteger)tag {
    PVZActionButton* btn = [[PVZActionButton alloc] initWithFrame:frame];
    btn.title = @"";
    btn.bordered = NO;
    btn.badgeText = badge;
    btn.mainTitle = title;
    btn.subTitle = subtitle;
    if (highlighted) {
        btn.fillNormal = ColorRGBA(66, 52, 24);
        btn.fillHighlight = ColorRGBA(92, 73, 32);
        btn.strokeColor = ColorRGBA(225, 180, 68);
        btn.titleColor = ColorRGBA(255, 236, 170);
        btn.subColor = ColorRGBA(226, 204, 146);
        btn.badgeBgColor = ColorRGBA(112, 82, 24);
    } else {
        btn.fillNormal = ColorRGBA(30, 45, 34);
        btn.fillHighlight = ColorRGBA(46, 70, 52);
        btn.strokeColor = ColorRGBA(62, 92, 68);
        btn.titleColor = ColorRGBA(238, 246, 238);
        btn.subColor = ColorRGBA(158, 184, 163);
        btn.badgeBgColor = ColorRGBA(44, 68, 50);
    }
    btn.target = self;
    btn.action = action;
    btn.tag = tag;
    return btn;
}

- (instancetype)initPanel {
    self = [super init];
    if (!self) {
        return nil;
    }

    const NSWindowStyleMask mask = NSWindowStyleMaskTitled |
                                   NSWindowStyleMaskClosable |
                                   NSWindowStyleMaskUtilityWindow |
                                   NSWindowStyleMaskNonactivatingPanel;

    NSRect contentRect = NSMakeRect(120.0, 140.0, kPanelWidth, kPanelHeight);
    _panel = [[PVZFloatingTrainerPanel alloc] initWithContentRect:contentRect
                                                        styleMask:mask
                                                          backing:NSBackingStoreBuffered
                                                            defer:NO];
    _panel.title = @"Plants vs. Zombies · 实时作弊与任意选关控制窗";
    _panel.floatingPanel = YES;
    _panel.becomesKeyOnlyIfNeeded = YES;
    _panel.hidesOnDeactivate = YES;
    _panel.releasedWhenClosed = NO;
    _panel.delegate = self;
    _panel.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
    _panel.backgroundColor = ColorRGBA(18, 27, 20);

    _rootView = [[PVZFlippedView alloc] initWithFrame:NSMakeRect(0, 0, kPanelWidth, kPanelHeight)];
    _rootView.bgColor = ColorRGBA(18, 27, 20);
    _panel.contentView = _rootView;

    [self buildHeaderBar];
    [self buildTabBar];

    PVZFlippedView* pageCheats    = [self buildCheatsPage];
    PVZFlippedView* pageAdventure = [self buildAdventurePage];
    PVZFlippedView* pageMiniGames = [self buildMiniGamesPage];
    PVZFlippedView* pagePuzzle    = [self buildPuzzlePage];
    PVZFlippedView* pageSurvival  = [self buildSurvivalAndExtrasPage];

    _tabPages = @[pageCheats, pageAdventure, pageMiniGames, pagePuzzle, pageSurvival];
    for (PVZFlippedView* p in _tabPages) {
        [_rootView addSubview:p];
    }

    [self selectTab:0];
    return self;
}

- (void)buildHeaderBar {
    PVZFlippedView* header = [[PVZFlippedView alloc] initWithFrame:NSMakeRect(14, 12, kPanelWidth - 28, 68)];
    header.bgColor = ColorRGBA(25, 38, 28);
    header.borderColor = ColorRGBA(58, 88, 64);
    header.borderWidth = 1.0;
    header.cornerRadius = 10.0;
    [_rootView addSubview:header];

    NSTextField* titleLbl = MakeLabel(@"植物大战僵尸 · 免重启实时作弊器 & 全模式选关台",
                                      FontBold(15.5),
                                      ColorRGBA(246, 214, 112));
    titleLbl.frame = NSMakeRect(14, 10, 420, 22);
    [header addSubview:titleLbl];

    _locationLabel = MakeLabel(@"当前场景：经典墓碑主菜单",
                               FontMedium(12.0),
                               ColorRGBA(178, 206, 184));
    _locationLabel.frame = NSMakeRect(14, 36, 360, 18);
    [header addSubview:_locationLabel];

    // Live telemetry pills on right side of header
    auto makePill = [&](NSRect frame, NSString* initial, NSColor* textCol) -> NSTextField* {
        PVZFlippedView* pill = [[PVZFlippedView alloc] initWithFrame:frame];
        pill.bgColor = ColorRGBA(16, 25, 19);
        pill.borderColor = ColorRGBA(50, 76, 56);
        pill.borderWidth = 1.0;
        pill.cornerRadius = 6.0;
        [header addSubview:pill];

        NSTextField* lbl = MakeLabel(initial, FontMono(11.5), textCol, NSTextAlignmentCenter);
        lbl.frame = NSMakeRect(4, 5, frame.size.width - 8, 16);
        [pill addSubview:lbl];
        return lbl;
    };

    _sunBadgeLabel    = makePill(NSMakeRect(382, 8,  112, 26), @"阳光 50",          ColorRGBA(255, 224, 102));
    _coinsBadgeLabel  = makePill(NSMakeRect(500, 8,  136, 26), @"金币 $0",          ColorRGBA(146, 236, 166));
    _speedBadgeLabel  = makePill(NSMakeRect(642, 8,  96,  26), @"速度 1x",          ColorRGBA(164, 214, 255));
    _gardenBadgeLabel = makePill(NSMakeRect(382, 37, 254, 24), @"肥 x0 · 虫 x0 · 巧 x0 · 树 x0", ColorRGBA(196, 226, 198));

    PVZActionButton* resetBtn = [self makeButtonWithFrame:NSMakeRect(642, 37, 96, 24)
                                                    badge:nil
                                                    title:@"还原经典"
                                                 subtitle:nil
                                              highlighted:NO
                                                   action:@selector(onRestoreClassic:)
                                                      tag:0];
    resetBtn.fillNormal = ColorRGBA(62, 36, 36);
    resetBtn.fillHighlight = ColorRGBA(88, 48, 48);
    resetBtn.strokeColor = ColorRGBA(136, 76, 76);
    resetBtn.titleColor = ColorRGBA(255, 214, 214);
    [header addSubview:resetBtn];
}

- (void)buildTabBar {
    NSArray<NSString*>* labels = @[
        @"⚡ 实时作弊开关",
        @"🏡 冒险 50 关",
        @"🎮 迷你游戏 20",
        @"🧩 解谜模式 20",
        @"🌊 生存无尽 & 花园商店"
    ];
    _tabControl = [NSSegmentedControl segmentedControlWithLabels:labels
                                                    trackingMode:NSSegmentSwitchTrackingSelectOne
                                                          target:self
                                                          action:@selector(onTabChanged:)];
    _tabControl.frame = NSMakeRect(14, 88, kPanelWidth - 28, 30);
    _tabControl.segmentStyle = NSSegmentStyleRounded;
    _tabControl.selectedSegment = 0;
    [_rootView addSubview:_tabControl];
}

- (PVZFlippedView*)makePageContainer {
    PVZFlippedView* page = [[PVZFlippedView alloc] initWithFrame:NSMakeRect(14, 126, kPanelWidth - 28, kPanelHeight - 140)];
    page.bgColor = ColorRGBA(22, 33, 25);
    page.borderColor = ColorRGBA(48, 72, 54);
    page.borderWidth = 1.0;
    page.cornerRadius = 10.0;
    return page;
}

- (PVZFlippedView*)buildCheatsPage {
    PVZFlippedView* page = [self makePageContainer];
    _cheatSwitches = [NSMutableArray arrayWithCapacity:8];

    struct CheatCardSpec {
        pvz_macos::CheatToggleId id;
        NSString* title;
        NSString* desc;
    };
    const CheatCardSpec specs[8] = {
        {pvz_macos::CheatToggleId::InfiniteCoins,
         @"无限金币 ($999,990 锁定 & 消费免扣)",
         @"戴夫商店全页开放，紫卡、十卡槽、清洁车、金盏花随便买"},
        {pvz_macos::CheatToggleId::InfiniteGardenSupplies,
         @"禅境花园无限补给 + 蜗牛永不休眠",
         @"花肥/杀虫剂/巧克力/树肥锁定 x99，蜗牛双倍速常醒捡币"},
        {pvz_macos::CheatToggleId::InfiniteSun,
         @"无限阳光 (锁定 9990 & 零扣除)",
         @"全场阳光恒定 9990，高费紫卡连种（兼容老虎机防秒退）"},
        {pvz_macos::CheatToggleId::NoCooldown,
         @"全卡片零冷却 (No Cooldown)",
         @"全部植物卡与紫卡开局即点亮，种下瞬间零冷却恢复就绪"},
        {pvz_macos::CheatToggleId::AutoCollect,
         @"自动收集阳光 / 金币 / 钻石 / 礼盒",
         @"自动拾取阳光、钱币、钻石、巧克力与礼盒，不误触奖杯"},
        {pvz_macos::CheatToggleId::PlantInvincible,
         @"植物绝对无敌 (零啃咬 / 免碾压爆炸)",
         @"免疫啃咬、巨人重锤、冰车碾压、小丑爆炸、蹦极与僵王"},
        {pvz_macos::CheatToggleId::ZombieOneHitKill,
         @"僵尸一击必杀 (含巨人 & 僵王博士)",
         @"任意攻击穿透气球/铁门/铁桶秒杀，僵王一击进决胜动画"},
        {pvz_macos::CheatToggleId::PurpleDirectPlant,
         @"紫卡直接免前置种植 (8 大升级植物)",
         @"机枪/忧郁菇/香蒲/冰瓜/地刺王/玉米加农炮免前置直种"}
    };

    const CGFloat cardW = (page.bounds.size.width - 36.0) * 0.5;
    const CGFloat cardH = 68.0;
    for (int i = 0; i < 8; ++i) {
        const int col = i % 2;
        const int row = i / 2;
        const CGFloat x = 12.0 + col * (cardW + 12.0);
        const CGFloat y = 12.0 + row * (cardH + 8.0);

        PVZFlippedView* card = [[PVZFlippedView alloc] initWithFrame:NSMakeRect(x, y, cardW, cardH)];
        card.bgColor = ColorRGBA(29, 44, 33);
        card.borderColor = ColorRGBA(58, 88, 64);
        card.borderWidth = 1.0;
        card.cornerRadius = 8.0;
        [page addSubview:card];

        NSTextField* tLbl = MakeLabel(specs[i].title, FontBold(13.0), ColorRGBA(244, 249, 242));
        tLbl.frame = NSMakeRect(12, 10, cardW - 58, 19);
        [card addSubview:tLbl];

        NSTextField* dLbl = MakeLabel(specs[i].desc, FontMedium(10.5), ColorRGBA(162, 188, 168));
        dLbl.frame = NSMakeRect(12, 33, cardW - 58, 28);
        dLbl.usesSingleLineMode = NO;
        dLbl.cell.wraps = YES;
        [card addSubview:dLbl];

        NSSwitch* sw = [[NSSwitch alloc] initWithFrame:NSMakeRect(cardW - 50, 20, 40, 26)];
        sw.tag = static_cast<NSInteger>(specs[i].id);
        sw.target = self;
        sw.action = @selector(onCheatSwitchToggled:);
        [card addSubview:sw];
        [_cheatSwitches addObject:sw];
    }

    // Speed & Quick Actions bar at bottom of Cheats page
    PVZFlippedView* bottomBar = [[PVZFlippedView alloc] initWithFrame:NSMakeRect(12, 320, page.bounds.size.width - 24, 128)];
    bottomBar.bgColor = ColorRGBA(26, 40, 30);
    bottomBar.borderColor = ColorRGBA(64, 96, 70);
    bottomBar.borderWidth = 1.0;
    bottomBar.cornerRadius = 8.0;
    [page addSubview:bottomBar];

    NSTextField* speedLbl = MakeLabel(@"游戏运行倍速 (实时免重启切换)：", FontBold(12.5), ColorRGBA(236, 244, 236));
    speedLbl.frame = NSMakeRect(14, 14, 210, 20);
    [bottomBar addSubview:speedLbl];

    _speedControl = [NSSegmentedControl segmentedControlWithLabels:@[@"1x 经典原速", @"2x 爽快二倍", @"3x 极速三倍"]
                                                      trackingMode:NSSegmentSwitchTrackingSelectOne
                                                            target:self
                                                            action:@selector(onSpeedSegmentChanged:)];
    _speedControl.frame = NSMakeRect(222, 10, 300, 28);
    _speedControl.selectedSegment = 0;
    [bottomBar addSubview:_speedControl];

    PVZActionButton* allOnBtn = [self makeButtonWithFrame:NSMakeRect(536, 10, 178, 28)
                                                    badge:nil
                                                    title:@"🔥 一键开启全部爽玩开关"
                                                 subtitle:nil
                                              highlighted:YES
                                                   action:@selector(onEnableAllCheats:)
                                                      tag:0];
    [bottomBar addSubview:allOnBtn];

    // Row 2: Diamonds + Unlock All + Direct Garden / Shop / Almanac
    const CGFloat actionY = 50.0;
    const CGFloat actionH = 64.0;
    PVZActionButton* diamondBtn = [self makeButtonWithFrame:NSMakeRect(14, actionY, 226, actionH)
                                                      badge:@"💎 999"
                                                      title:@"一键赠满 999 颗钻石"
                                                   subtitle:@"折算满额 $999,990 金币 + 局内爆钻特效"
                                                highlighted:YES
                                                     action:@selector(onGrantDiamonds:)
                                                        tag:999];
    [bottomBar addSubview:diamondBtn];

    PVZActionButton* unlockBtn = [self makeButtonWithFrame:NSMakeRect(248, actionY, 214, actionH)
                                                     badge:@"全开"
                                                     title:@"一键解锁全模式与植物"
                                                  subtitle:@"全 49 植物 · 10 卡槽 · 全奖杯模式开放"
                                               highlighted:NO
                                                    action:@selector(onUnlockAllModes:)
                                                       tag:0];
    [bottomBar addSubview:unlockBtn];

    const auto* zenEntry  = pvz_macos::StageCatalog::FindByQuery("zen-garden");
    const auto* shopEntry = pvz_macos::StageCatalog::FindByQuery("dave-shop");
    const auto* bookEntry = pvz_macos::StageCatalog::FindByQuery("almanac");

    PVZActionButton* zenBtn = [self makeButtonWithFrame:NSMakeRect(470, actionY, 80, actionH)
                                                  badge:nil
                                                  title:@"禅境花园"
                                               subtitle:@"温室直达"
                                            highlighted:NO
                                                 action:@selector(onJumpStageButton:)
                                                    tag:(zenEntry ? zenEntry->id : 0)];
    [bottomBar addSubview:zenBtn];

    PVZActionButton* shopBtn = [self makeButtonWithFrame:NSMakeRect(556, actionY, 80, actionH)
                                                   badge:nil
                                                   title:@"戴夫商店"
                                                subtitle:@"全商品直购"
                                             highlighted:NO
                                                  action:@selector(onJumpStageButton:)
                                                     tag:(shopEntry ? shopEntry->id : 0)];
    [bottomBar addSubview:shopBtn];

    PVZActionButton* bookBtn = [self makeButtonWithFrame:NSMakeRect(642, actionY, 72, actionH)
                                                   badge:nil
                                                   title:@"郊区图鉴"
                                                subtitle:@"全图鉴"
                                             highlighted:NO
                                                  action:@selector(onJumpStageButton:)
                                                     tag:(bookEntry ? bookEntry->id : 0)];
    [bottomBar addSubview:bookBtn];

    return page;
}

- (PVZFlippedView*)buildAdventurePage {
    PVZFlippedView* page = [self makePageContainer];
    const CGFloat innerW = page.bounds.size.width - 24.0;

    // Top banner with prominent 5-10 Dr. Zomboss jump
    PVZFlippedView* topBar = [[PVZFlippedView alloc] initWithFrame:NSMakeRect(12, 10, innerW, 44)];
    topBar.bgColor = ColorRGBA(34, 46, 36);
    topBar.borderColor = ColorRGBA(72, 104, 78);
    topBar.borderWidth = 1.0;
    topBar.cornerRadius = 8.0;
    [page addSubview:topBar];

    NSTextField* info = MakeLabel(@"冒险模式全部 50 关任意直达（点击关卡号即时无缝切入，含全部传送带特殊关）：",
                                  FontBold(12.5),
                                  ColorRGBA(234, 244, 235));
    info.frame = NSMakeRect(12, 12, 480, 20);
    [topBar addSubview:info];

    const auto* bossEntry = pvz_macos::StageCatalog::FindByQuery("5-10");
    PVZActionButton* bossBtn = [self makeButtonWithFrame:NSMakeRect(innerW - 230, 6, 222, 32)
                                                   badge:@"5-10"
                                                   title:@"一键直达僵王博士 Boss 战"
                                                subtitle:nil
                                             highlighted:YES
                                                  action:@selector(onJumpStageButton:)
                                                     tag:(bossEntry ? bossEntry->id : 49)];
    [topBar addSubview:bossBtn];

    NSArray<NSString*>* areaHeaders = @[
        @"☀ 第一章 · 白天草坪 (1-1 至 1-10)",
        @"🌙 第二章 · 黑夜墓碑 (2-1 至 2-10)",
        @"🏊 第三章 · 六路泳池 (3-1 至 3-10)",
        @"🌫 第四章 · 浓雾水路 (4-1 至 4-10)",
        @"🏠 第五章 · 屋顶决战 (5-1 至 5-10)"
    ];

    auto shortAdvTag = [](int lvl) -> NSString* {
        switch (lvl) {
        case 1:  return @"初战";
        case 4:  return @"铁铲";
        case 5:  return @"保龄球";
        case 10: return @"传送带";
        case 14: return @"图鉴";
        case 15: return @"打僵尸";
        case 20: return @"传送带";
        case 24: return @"车钥匙";
        case 25: return @"小僵尸";
        case 30: return @"传送带";
        case 34: return @"玉米卷";
        case 35: return @"砸罐子";
        case 40: return @"暴风雨";
        case 44: return @"洒水壶";
        case 45: return @"蹦极战";
        case 50: return @"僵王Boss";
        default: return @"选卡关";
        }
    };

    const CGFloat cellGap = 5.0;
    const CGFloat cellW = (innerW - cellGap * 9.0) / 10.0;
    const CGFloat cellH = 40.0;

    for (int area = 0; area < 5; ++area) {
        const CGFloat baseY = 62.0 + area * 78.0;
        NSTextField* hdr = MakeLabel(areaHeaders[area], FontBold(12.0), ColorRGBA(242, 214, 122));
        hdr.frame = NSMakeRect(14, baseY, innerW, 18);
        [page addSubview:hdr];

        for (int sub = 1; sub <= 10; ++sub) {
            const int lvl = area * 10 + sub;
            const auto* entry = pvz_macos::StageCatalog::FindById(lvl - 1);
            const CGFloat x = 12.0 + (sub - 1) * (cellW + cellGap);
            const CGFloat y = baseY + 21.0;

            PVZActionButton* btn = [[PVZActionButton alloc] initWithFrame:NSMakeRect(x, y, cellW, cellH)];
            btn.title = @"";
            btn.bordered = NO;
            btn.compactMode = YES;
            btn.mainTitle = [NSString stringWithFormat:@"%d-%d", area + 1, sub];
            btn.subTitle = shortAdvTag(lvl);

            if (lvl == 50) {
                btn.fillNormal = ColorRGBA(84, 34, 30);
                btn.fillHighlight = ColorRGBA(116, 48, 42);
                btn.strokeColor = ColorRGBA(240, 168, 76);
                btn.titleColor = ColorRGBA(255, 232, 162);
                btn.subColor = ColorRGBA(255, 198, 150);
            } else if (sub == 5 || sub == 10) {
                btn.fillNormal = ColorRGBA(54, 48, 24);
                btn.fillHighlight = ColorRGBA(78, 68, 34);
                btn.strokeColor = ColorRGBA(186, 154, 66);
                btn.titleColor = ColorRGBA(252, 234, 168);
                btn.subColor = ColorRGBA(218, 198, 138);
            } else {
                btn.fillNormal = ColorRGBA(30, 45, 34);
                btn.fillHighlight = ColorRGBA(48, 72, 54);
                btn.strokeColor = ColorRGBA(62, 92, 68);
                btn.titleColor = ColorRGBA(238, 246, 238);
                btn.subColor = ColorRGBA(150, 178, 156);
            }
            btn.target = self;
            btn.action = @selector(onJumpStageButton:);
            btn.tag = entry ? entry->id : (lvl - 1);
            [page addSubview:btn];
        }
    }

    return page;
}

- (PVZFlippedView*)buildMiniGamesPage {
    PVZFlippedView* page = [self makePageContainer];
    const CGFloat innerW = page.bounds.size.width - 24.0;

    NSTextField* hdr = MakeLabel(@"迷你游戏全部 20 关直达（免奖杯前置锁，点击任意模式即时开局）：",
                                 FontBold(13.0),
                                 ColorRGBA(242, 214, 122));
    hdr.frame = NSMakeRect(14, 10, innerW, 20);
    [page addSubview:hdr];

    const auto items = pvz_macos::StageCatalog::GetByCategory(pvz_macos::StageCategory::MiniGames);
    const CGFloat gapX = 8.0;
    const CGFloat gapY = 8.0;
    const CGFloat cardW = (innerW - gapX * 3.0) / 4.0;
    const CGFloat cardH = 74.0;

    for (size_t i = 0; i < items.size() && i < 20; ++i) {
        const auto* e = items[i];
        const int col = static_cast<int>(i % 4);
        const int row = static_cast<int>(i / 4);
        const CGFloat x = 12.0 + col * (cardW + gapX);
        const CGFloat y = 38.0 + row * (cardH + gapY);

        NSString* badge = UTF8Str(e->code);
        NSString* title = UTF8Str(e->titleZh);
        NSString* sub   = UTF8Str(e->subtitleZh);

        PVZActionButton* btn = [self makeButtonWithFrame:NSMakeRect(x, y, cardW, cardH)
                                                   badge:badge
                                                   title:title
                                                subtitle:sub
                                             highlighted:e->highlighted
                                                  action:@selector(onJumpStageButton:)
                                                     tag:e->id];
        btn.enTitle = UTF8Str(e->titleEn);
        [page addSubview:btn];
    }

    return page;
}

- (PVZFlippedView*)buildPuzzlePage {
    PVZFlippedView* page = [self makePageContainer];
    const CGFloat innerW = page.bounds.size.width - 24.0;
    const CGFloat gapX = 7.0;
    const CGFloat gapY = 8.0;
    const CGFloat cardW = (innerW - gapX * 4.0) / 5.0;
    const CGFloat cardH = 82.0;

    auto populateSection = [&](pvz_macos::StageCategory cat, NSString* sectionTitle, CGFloat topY) {
        NSTextField* hdr = MakeLabel(sectionTitle, FontBold(13.0), ColorRGBA(242, 214, 122));
        hdr.frame = NSMakeRect(14, topY, innerW, 20);
        [page addSubview:hdr];

        const auto list = pvz_macos::StageCatalog::GetByCategory(cat);
        for (size_t i = 0; i < list.size() && i < 10; ++i) {
            const auto* e = list[i];
            const int col = static_cast<int>(i % 5);
            const int row = static_cast<int>(i / 5);
            const CGFloat x = 12.0 + col * (cardW + gapX);
            const CGFloat y = topY + 26.0 + row * (cardH + gapY);

            // Clean short title inside 5-col card
            NSString* rawTitle = UTF8Str(e->titleZh);
            NSRange dotRange = [rawTitle rangeOfString:@" · "];
            NSString* cleanTitle = (dotRange.location != NSNotFound)
                ? [rawTitle substringFromIndex:(dotRange.location + dotRange.length)]
                : rawTitle;

            PVZActionButton* btn = [self makeButtonWithFrame:NSMakeRect(x, y, cardW, cardH)
                                                       badge:UTF8Str(e->code)
                                                       title:cleanTitle
                                                    subtitle:UTF8Str(e->subtitleZh)
                                                 highlighted:e->highlighted
                                                      action:@selector(onJumpStageButton:)
                                                         tag:e->id];
            btn.enTitle = UTF8Str(e->titleEn);
            [page addSubview:btn];
        }
    };

    populateSection(pvz_macos::StageCategory::PuzzleVasebreaker,
                    @"🏺 破罐者模式 (Vasebreaker 全部 9 关 + 砸罐子无尽版)：",
                    12.0);
    populateSection(pvz_macos::StageCategory::PuzzleIZombie,
                    @"🧠 我是僵尸模式 (I, Zombie 全部 9 关 + 我是僵尸无尽版)：",
                    234.0);

    return page;
}

- (PVZFlippedView*)buildSurvivalAndExtrasPage {
    PVZFlippedView* page = [self makePageContainer];
    const CGFloat innerW = page.bounds.size.width - 24.0;

    NSTextField* survHdr = MakeLabel(@"🛡 生存模式 10 关直达（5 关普通 + 5 关困难）：",
                                     FontBold(12.5),
                                     ColorRGBA(242, 214, 122));
    survHdr.frame = NSMakeRect(14, 10, innerW, 18);
    [page addSubview:survHdr];

    const auto survList = pvz_macos::StageCatalog::GetByCategory(pvz_macos::StageCategory::Survival);
    const CGFloat gapX = 7.0;
    const CGFloat cardW = (innerW - gapX * 4.0) / 5.0;
    const CGFloat cardH = 54.0;

    NSArray<NSString*>* shortSurvTitles = @[
        @"白天（普通）", @"黑夜（普通）", @"泳池（普通）", @"浓雾（普通）", @"屋顶（普通）",
        @"白天（困难）", @"黑夜（困难）", @"泳池（困难）", @"浓雾（困难）", @"屋顶（困难）"
    ];

    for (size_t i = 0; i < 10 && i < survList.size(); ++i) {
        const auto* e = survList[i];
        const int col = static_cast<int>(i % 5);
        const int row = static_cast<int>(i / 5);
        const CGFloat x = 12.0 + col * (cardW + gapX);
        const CGFloat y = 32.0 + row * (cardH + 6.0);

        PVZActionButton* btn = [self makeButtonWithFrame:NSMakeRect(x, y, cardW, cardH)
                                                   badge:UTF8Str(e->code)
                                                   title:shortSurvTitles[i]
                                                subtitle:UTF8Str(e->subtitleZh)
                                             highlighted:(row == 1)
                                                  action:@selector(onJumpStageButton:)
                                                     tag:e->id];
        [page addSubview:btn];
    }

    // Pool Endless Custom Flag / Wave Testing Console
    PVZFlippedView* endlessBox = [[PVZFlippedView alloc] initWithFrame:NSMakeRect(12, 154, innerW, 142)];
    endlessBox.bgColor = ColorRGBA(32, 46, 38);
    endlessBox.borderColor = ColorRGBA(218, 176, 72);
    endlessBox.borderWidth = 1.2;
    endlessBox.cornerRadius = 9.0;
    [page addSubview:endlessBox];

    NSTextField* endTitle = MakeLabel(@"🌊 泳池无尽生存 (Survival: Pool Endless) · 自定义旗帜/波数布阵测试台",
                                      FontBold(13.5),
                                      ColorRGBA(255, 228, 132));
    endTitle.frame = NSMakeRect(14, 10, 500, 20);
    [endlessBox addSubview:endTitle];

    _endlessLiveHintLabel = MakeLabel(@"支持从任意界面带旗开局，或在无尽局内 100% 保留已种阵型直接跳旗测压（每 2 旗 = 20 波，10 旗起刷红眼巨人）",
                                      FontMedium(11.0),
                                      ColorRGBA(178, 208, 186));
    _endlessLiveHintLabel.frame = NSMakeRect(14, 32, innerW - 28, 18);
    [endlessBox addSubview:_endlessLiveHintLabel];

    NSTextField* inputLbl = MakeLabel(@"目标旗帜数 (Flags)：", FontBold(12.0), ColorRGBA(238, 246, 238));
    inputLbl.frame = NSMakeRect(14, 62, 130, 20);
    [endlessBox addSubview:inputLbl];

    _endlessFlagInput = [[NSTextField alloc] initWithFrame:NSMakeRect(142, 58, 76, 26)];
    _endlessFlagInput.stringValue = @"20";
    _endlessFlagInput.font = FontMono(13.0);
    _endlessFlagInput.alignment = NSTextAlignmentCenter;
    _endlessFlagInput.bezeled = YES;
    _endlessFlagInput.bezelStyle = NSTextFieldSquareBezel;
    [endlessBox addSubview:_endlessFlagInput];

    const int presetFlags[5] = {0, 10, 20, 50, 100};
    NSArray<NSString*>* presetTitles = @[@"0 旗初开", @"10 旗红眼", @"20 旗高压", @"50 旗极限", @"100 旗神阵"];
    for (int i = 0; i < 5; ++i) {
        PVZActionButton* pBtn = [self makeButtonWithFrame:NSMakeRect(228 + i * 96, 57, 90, 28)
                                                    badge:nil
                                                    title:presetTitles[i]
                                                 subtitle:nil
                                              highlighted:(presetFlags[i] >= 20)
                                                   action:@selector(onPresetEndlessFlag:)
                                                      tag:presetFlags[i]];
        [endlessBox addSubview:pBtn];
    }

    const auto* poolEndlessEntry = pvz_macos::StageCatalog::FindByQuery("survival-pool-endless");
    PVZActionButton* startZeroBtn = [self makeButtonWithFrame:NSMakeRect(14, 96, 210, 34)
                                                        badge:@"SV-∞"
                                                        title:@"直达泳池无尽（从 0 旗开局）"
                                                     subtitle:nil
                                                  highlighted:NO
                                                       action:@selector(onJumpStageButton:)
                                                          tag:(poolEndlessEntry ? poolEndlessEntry->id : 0)];
    [endlessBox addSubview:startZeroBtn];

    PVZActionButton* freshFlagBtn = [self makeButtonWithFrame:NSMakeRect(234, 96, 236, 34)
                                                        badge:@"NEW"
                                                        title:@"按上方旗帜数新建泳池无尽"
                                                     subtitle:nil
                                                  highlighted:YES
                                                       action:@selector(onEndlessFreshJump:)
                                                          tag:0];
    [endlessBox addSubview:freshFlagBtn];

    PVZActionButton* keepLawnBtn = [self makeButtonWithFrame:NSMakeRect(480, 96, 234, 34)
                                                       badge:@"LIVE"
                                                       title:@"保留当前草坪阵型跳至该旗"
                                                    subtitle:nil
                                                 highlighted:YES
                                                      action:@selector(onEndlessPreserveJump:)
                                                         tag:1];
    [endlessBox addSubview:keepLawnBtn];

    // Section 3: Zen Gardens, Tree of Wisdom, Dave's Shop, Almanac, Main Menu
    NSTextField* extraHdr = MakeLabel(@"🌿 禅境花园 · 智慧树 · 疯狂戴夫商店 · 郊区图鉴 · 经典主菜单一键直达：",
                                      FontBold(12.5),
                                      ColorRGBA(242, 214, 122));
    extraHdr.frame = NSMakeRect(14, 306, innerW, 18);
    [page addSubview:extraHdr];

    const char* extraSlugs[8] = {
        "zen-garden", "mushroom-garden", "aquarium-garden", "tree-of-wisdom",
        "dave-shop",  "almanac",         "minigames-hub",   "main-menu"
    };
    NSArray<NSString*>* extraShortTitles = @[
        @"禅境主温室", @"夜间蘑菇园", @"海底水族馆", @"智慧树",
        @"疯狂戴夫商店", @"郊区图鉴", @"挑战选关大厅", @"经典墓碑主菜单"
    ];
    const CGFloat exW = (innerW - 7.0 * 3.0) / 4.0;
    const CGFloat exH = 54.0;
    for (int i = 0; i < 8; ++i) {
        const auto* e = pvz_macos::StageCatalog::FindByQuery(extraSlugs[i]);
        if (!e) continue;
        const int col = i % 4;
        const int row = i / 4;
        const CGFloat x = 12.0 + col * (exW + 7.0);
        const CGFloat y = 330.0 + row * (exH + 8.0);
        PVZActionButton* btn = [self makeButtonWithFrame:NSMakeRect(x, y, exW, exH)
                                                   badge:UTF8Str(e->code)
                                                   title:extraShortTitles[i]
                                                subtitle:UTF8Str(e->subtitleZh)
                                             highlighted:e->highlighted
                                                  action:@selector(onJumpStageButton:)
                                                     tag:e->id];
        [page addSubview:btn];
    }

    return page;
}

- (void)selectTab:(int32_t)index {
    const int32_t clamped = std::clamp<int32_t>(index, 0, static_cast<int32_t>(_tabPages.count) - 1);
    _currentTab = clamped;
    _tabControl.selectedSegment = clamped;
    for (NSUInteger i = 0; i < _tabPages.count; ++i) {
        _tabPages[i].hidden = (static_cast<int32_t>(i) != clamped);
    }
}

- (void)onTabChanged:(NSSegmentedControl*)sender {
    [self selectTab:static_cast<int32_t>(sender.selectedSegment)];
}

- (void)onCheatSwitchToggled:(NSSwitch*)sender {
    const auto cid = static_cast<pvz_macos::CheatToggleId>(sender.tag);
    const bool on = (sender.state == NSControlStateValueOn);
    pvz_macos::CheatManager::RequestSetCheat(cid, on);
}

- (void)onSpeedSegmentChanged:(NSSegmentedControl*)sender {
    const int32_t mult = static_cast<int32_t>(sender.selectedSegment) + 1;
    pvz_macos::CheatManager::RequestSetGameSpeed(mult);
}

- (void)onEnableAllCheats:(id)sender {
    (void)sender;
    pvz_macos::CheatManager::RequestEnableAllFunCheats();
}

- (void)onRestoreClassic:(id)sender {
    (void)sender;
    pvz_macos::CheatManager::RequestRestoreClassicBalance();
}

- (void)onGrantDiamonds:(NSButton*)sender {
    const int32_t count = (sender.tag > 0) ? static_cast<int32_t>(sender.tag) : 999;
    pvz_macos::CheatManager::RequestGrantDiamonds(count);
}

- (void)onUnlockAllModes:(id)sender {
    (void)sender;
    pvz_macos::CheatManager::RequestUnlockAllModes();
}

- (void)onJumpStageButton:(NSButton*)sender {
    pvz_macos::CheatManager::RequestStageJump(static_cast<int32_t>(sender.tag), -1);
}

- (int32_t)parsedEndlessFlags {
    if (!_endlessFlagInput) {
        return 20;
    }
    const int val = _endlessFlagInput.intValue;
    const int clamped = std::clamp(val, 0, 9998);
    _endlessFlagInput.stringValue = [NSString stringWithFormat:@"%d", clamped];
    // Relinquish first responder back to panel so game keyboard shortcuts stay responsive
    [_panel makeFirstResponder:nil];
    return clamped;
}

- (void)onPresetEndlessFlag:(NSButton*)sender {
    const int32_t flags = std::clamp<int32_t>(static_cast<int32_t>(sender.tag), 0, 9998);
    _endlessFlagInput.stringValue = [NSString stringWithFormat:@"%d", flags];
    pvz_macos::CheatManager::RequestEndlessFlagsJump(flags, true);
}

- (void)onEndlessFreshJump:(id)sender {
    (void)sender;
    pvz_macos::CheatManager::RequestEndlessFlagsJump([self parsedEndlessFlags], false);
}

- (void)onEndlessPreserveJump:(id)sender {
    (void)sender;
    pvz_macos::CheatManager::RequestEndlessFlagsJump([self parsedEndlessFlags], true);
}

- (void)applyTelemetry:(const pvz_macos::LiveTelemetry&)t {
    _locationLabel.stringValue = [NSString stringWithFormat:@"当前场景：%@", UTF8Str(t.currentLocationZh)];
    _sunBadgeLabel.stringValue = [NSString stringWithFormat:@"阳光 %d", t.sunMoney];

    // Format $ with thousands separator (1 unit = $10)
    const int64_t dollars = static_cast<int64_t>(t.coinsUnits) * 10LL;
    NSNumberFormatter* fmt = [[NSNumberFormatter alloc] init];
    fmt.numberStyle = NSNumberFormatterDecimalStyle;
    NSString* formattedDollars = [fmt stringFromNumber:@(dollars)];
    _coinsBadgeLabel.stringValue = [NSString stringWithFormat:@"金币 $%@", formattedDollars ? formattedDollars : @"0"];

    _speedBadgeLabel.stringValue = [NSString stringWithFormat:@"速度 %dx", t.cheats.speedMultiplier];
    _gardenBadgeLabel.stringValue = [NSString stringWithFormat:@"肥 x%d · 虫 x%d · 巧 x%d · 树 x%d",
                                     t.fertilizerCount, t.bugSprayCount, t.chocolateCount, t.treeFoodCount];

    const bool states[8] = {
        t.cheats.infiniteCoins,
        t.cheats.infiniteGardenSupplies,
        t.cheats.infiniteSun,
        t.cheats.noCooldown,
        t.cheats.autoCollect,
        t.cheats.plantInvincible,
        t.cheats.zombieOneHitKill,
        t.cheats.purpleDirectPlant
    };
    for (NSUInteger i = 0; i < _cheatSwitches.count && i < 8; ++i) {
        const NSControlStateValue desired = states[i] ? NSControlStateValueOn : NSControlStateValueOff;
        if (_cheatSwitches[i].state != desired) {
            _cheatSwitches[i].state = desired;
        }
    }

    const NSInteger desiredSpeedSeg = std::clamp<NSInteger>(t.cheats.speedMultiplier - 1, 0, 2);
    if (_speedControl.selectedSegment != desiredSpeedSeg) {
        _speedControl.selectedSegment = desiredSpeedSeg;
    }

    if (t.inPoolEndless) {
        _endlessLiveHintLabel.stringValue =
            [NSString stringWithFormat:@"当前正在泳池无尽生存：已完成 %d 面旗帜（本轮第 %d/%d 波）— 点击「保留当前草坪阵型跳至该旗」即可原位换波测阵！",
             t.endlessFlags, std::clamp(t.currentWave + 1, 1, 20), std::max(1, t.totalWaves)];
    } else {
        _endlessLiveHintLabel.stringValue =
            @"支持从任意界面带旗开局，或在无尽局内 100% 保留已种阵型直接跳旗测压（每 2 旗 = 20 波，10 旗起刷红眼巨人）";
    }
}

@end

namespace {

PVZTrainerWindowController* gTrainerController = nil;
uint32_t gSyncTickCounter = 0;

void RunOnMainSync(dispatch_block_t block) {
    if ([NSThread isMainThread]) {
        block();
    } else {
        dispatch_sync(dispatch_get_main_queue(), block);
    }
}

PVZTrainerWindowController* EnsureControllerOnMain() {
    if (gTrainerController == nil) {
        gTrainerController = [[PVZTrainerWindowController alloc] initPanel];
    }
    return gTrainerController;
}

} // namespace

namespace pvz_macos {

void MacTrainerPanel::Show(int32_t initialTab) noexcept {
    if (MacMenuBridge::IsHeadlessEnvironment()) {
        return;
    }
    @autoreleasepool {
        RunOnMainSync(^{
            PVZTrainerWindowController* ctrl = EnsureControllerOnMain();
            if (!ctrl || !ctrl.panel) {
                return;
            }
            if (initialTab >= 0) {
                [ctrl selectTab:initialTab];
            }
            [ctrl applyTelemetry:CheatManager::GetTelemetry()];
            // orderFrontRegardless displays the non-activating floating panel without stealing key focus from SDL3!
            [ctrl.panel orderFrontRegardless];
        });
    }
}

void MacTrainerPanel::Hide() noexcept {
    @autoreleasepool {
        RunOnMainSync(^{
            if (gTrainerController && gTrainerController.panel) {
                [gTrainerController.panel orderOut:nil];
            }
        });
    }
}

void MacTrainerPanel::Toggle() noexcept {
    if (IsVisible()) {
        Hide();
    } else {
        Show(-1);
    }
}

bool MacTrainerPanel::IsVisible() noexcept {
    __block bool vis = false;
    @autoreleasepool {
        RunOnMainSync(^{
            vis = (gTrainerController != nil && gTrainerController.panel != nil && gTrainerController.panel.isVisible);
        });
    }
    return vis;
}

void MacTrainerPanel::SelectTab(int32_t tabIndex) noexcept {
    @autoreleasepool {
        RunOnMainSync(^{
            PVZTrainerWindowController* ctrl = EnsureControllerOnMain();
            if (ctrl) {
                [ctrl selectTab:tabIndex];
            }
        });
    }
}

void MacTrainerPanel::SyncWithTelemetry(const LiveTelemetry& telemetry) noexcept {
    if (MacMenuBridge::IsHeadlessEnvironment()) {
        return;
    }
    // Throttle UI sync to ~10 Hz (every 10 ticks at 100 Hz) and only when panel is visible
    if ((++gSyncTickCounter % 10u) != 0u) {
        return;
    }
    @autoreleasepool {
        RunOnMainSync(^{
            if (gTrainerController && gTrainerController.panel && gTrainerController.panel.isVisible) {
                [gTrainerController applyTelemetry:telemetry];
            }
        });
    }
}

void MacTrainerPanel::Shutdown() noexcept {
    @autoreleasepool {
        RunOnMainSync(^{
            if (gTrainerController && gTrainerController.panel) {
                [gTrainerController.panel close];
            }
            gTrainerController = nil;
        });
    }
}

bool MacTrainerPanel::RenderOffscreenSnapshotPNG(int32_t tabIndex,
                                                 const std::string& outPath,
                                                 int32_t scale,
                                                 std::string& outError) noexcept {
    __block bool ok = false;
    __block std::string errStr;

    @autoreleasepool {
        RunOnMainSync(^{
            NSApplication* nsApp = [NSApplication sharedApplication];
            if (nsApp && [nsApp activationPolicy] == NSApplicationActivationPolicyProhibited) {
                // Accessory policy keeps zero Dock icon, zero menu bar, and zero focus steal
                // while permitting offscreen NSView/NSPanel bitmap caching.
                [nsApp setActivationPolicy:NSApplicationActivationPolicyAccessory];
            }

            PVZTrainerWindowController* ctrl = EnsureControllerOnMain();
            if (!ctrl || !ctrl.rootView) {
                errStr = "Failed to initialize PVZTrainerWindowController";
                return;
            }

            [ctrl selectTab:tabIndex];
            [ctrl applyTelemetry:CheatManager::GetTelemetry()];
            [ctrl.rootView layoutSubtreeIfNeeded];
            [ctrl.rootView displayIfNeeded];

            const int clampedScale = std::clamp<int>(scale, 1, 4);
            const NSInteger ptW = static_cast<NSInteger>(kPanelWidth);
            const NSInteger ptH = static_cast<NSInteger>(kPanelHeight);
            const NSInteger pxW = ptW * clampedScale;
            const NSInteger pxH = ptH * clampedScale;

            NSBitmapImageRep* rep = [[NSBitmapImageRep alloc]
                initWithBitmapDataPlanes:NULL
                              pixelsWide:pxW
                              pixelsHigh:pxH
                           bitsPerSample:8
                         samplesPerPixel:4
                                hasAlpha:YES
                                isPlanar:NO
                          colorSpaceName:NSCalibratedRGBColorSpace
                             bytesPerRow:0
                            bitsPerPixel:0];
            if (!rep) {
                errStr = "Failed to allocate NSBitmapImageRep";
                return;
            }
            [rep setSize:NSMakeSize(kPanelWidth, kPanelHeight)];

            NSAppearance* darkApp = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
            if (darkApp) {
                [darkApp performAsCurrentDrawingAppearance:^{
                    [ctrl.rootView cacheDisplayInRect:ctrl.rootView.bounds toBitmapImageRep:rep];
                }];
            } else {
                [ctrl.rootView cacheDisplayInRect:ctrl.rootView.bounds toBitmapImageRep:rep];
            }

            NSData* pngData = [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
            if (!pngData || pngData.length == 0) {
                errStr = "Failed to encode NSBitmapImageRep as PNG";
                return;
            }

            std::error_code ec;
            std::filesystem::path p(outPath);
            if (p.has_parent_path()) {
                std::filesystem::create_directories(p.parent_path(), ec);
            }

            NSString* nsOut = UTF8Str(outPath.c_str());
            if (![pngData writeToFile:nsOut atomically:YES]) {
                errStr = "Failed to write panel PNG to " + outPath;
                return;
            }
            ok = true;
        });
    }

    if (!ok) {
        outError = errStr;
    }
    return ok;
}

} // namespace pvz_macos
