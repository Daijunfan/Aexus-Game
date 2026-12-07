/*
 * StageCatalog.cpp — Authoritative Full Stage & Mode Catalog & Safe Transition Executor
 */

#include "StageCatalog.h"
#include "FullUnlockHelper.h"

#include "ConstEnums.h"
#include "GameConstants.h"
#include "LawnApp.h"
#include "Lawn/Board.h"
#include "Lawn/Challenge.h"
#include "Lawn/Cutscene.h"
#include "Lawn/SeedPacket.h"
#include "Lawn/ZenGarden.h"
#include "Lawn/System/Music.h"
#include "Lawn/System/PlayerInfo.h"
#include "Lawn/Widget/AlmanacDialog.h"
#include "Lawn/Widget/ChallengeScreen.h"
#include "Lawn/Widget/GameSelector.h"
#include "Lawn/Widget/SeedChooserScreen.h"
#include "Lawn/Widget/StoreScreen.h"
#include "Lawn/Widget/TitleScreen.h"
#include "PvzpLib/EffectSystem.h"
#include "SexyAppFramework/sound/SoundManager.h"
#include "SexyAppFramework/widget/Dialog.h"
#include "SexyAppFramework/widget/WidgetManager.h"

#include <algorithm>
#include <cctype>
#include <charconv>
#include <cstdio>

namespace pvz_macos {

namespace {

std::string NormalizeQueryKey(std::string_view input) {
    std::string out;
    out.reserve(input.size());
    for (unsigned char ch : input) {
        if (ch == ' ' || ch == '_' || ch == '-' || ch == ':') {
            if (!out.empty() && out.back() != '-') {
                out.push_back('-');
            }
        } else {
            out.push_back(static_cast<char>(std::tolower(ch)));
        }
    }
    while (!out.empty() && out.back() == '-') {
        out.pop_back();
    }
    return out;
}

const char* AdventureSpecialNoteZh(int lvl) noexcept {
    switch (lvl) {
    case 1:  return "草坪初战 · 单行教学";
    case 4:  return "解锁铁铲 · 五行草坪";
    case 5:  return "特殊关 · 坚果保龄球";
    case 10: return "章节决战 · 传送带大乱斗";
    case 11: return "黑夜初战 · 墓碑夜幕";
    case 14: return "掉落郊区图鉴";
    case 15: return "特殊关 · 木槌打僵尸";
    case 20: return "章节决战 · 黑夜传送带";
    case 21: return "泳池初战 · 六路水陆";
    case 24: return "掉落疯狂戴夫车钥匙";
    case 25: return "特殊关 · 小僵尸大麻烦";
    case 30: return "章节决战 · 泳池传送带";
    case 31: return "浓雾初战 · 迷雾水路";
    case 34: return "掉落魔法玉米卷";
    case 35: return "特殊关 · 砸罐子教学";
    case 40: return "章节决战 · 暴风雨黑夜";
    case 41: return "屋顶初战 · 斜坡花盆战";
    case 44: return "掉落洒水壶 · 解锁花园";
    case 45: return "特殊关 · 蹦极闪电战";
    case 50: return "终极 Boss · 僵王博士决战";
    default: return "经典选卡关卡";
    }
}

const char* AdventureStageTitleZh(int lvl) noexcept {
    static std::string sTitles[51];
    static bool sInitialized = false;
    if (!sInitialized) {
        const char* areaNames[5] = {"白天", "黑夜", "泳池", "浓雾", "屋顶"};
        for (int i = 1; i <= 50; ++i) {
            const int area = (i - 1) / 10;
            const int sub = (i - 1) % 10 + 1;
            char buf[64];
            if (i == 5) {
                std::snprintf(buf, sizeof(buf), "%s %d-%d · 坚果保龄球", areaNames[area], area + 1, sub);
            } else if (i == 10 || i == 20 || i == 30) {
                std::snprintf(buf, sizeof(buf), "%s %d-%d · 传送带决战", areaNames[area], area + 1, sub);
            } else if (i == 15) {
                std::snprintf(buf, sizeof(buf), "%s %d-%d · 打僵尸", areaNames[area], area + 1, sub);
            } else if (i == 25) {
                std::snprintf(buf, sizeof(buf), "%s %d-%d · 小僵尸大麻烦", areaNames[area], area + 1, sub);
            } else if (i == 35) {
                std::snprintf(buf, sizeof(buf), "%s %d-%d · 破罐者", areaNames[area], area + 1, sub);
            } else if (i == 40) {
                std::snprintf(buf, sizeof(buf), "%s %d-%d · 暴风雨之夜", areaNames[area], area + 1, sub);
            } else if (i == 45) {
                std::snprintf(buf, sizeof(buf), "%s %d-%d · 蹦极闪电战", areaNames[area], area + 1, sub);
            } else if (i == 50) {
                std::snprintf(buf, sizeof(buf), "%s %d-%d · 僵王博士 Boss 战", areaNames[area], area + 1, sub);
            } else {
                std::snprintf(buf, sizeof(buf), "%s %d-%d", areaNames[area], area + 1, sub);
            }
            sTitles[i] = buf;
        }
        sInitialized = true;
    }
    return sTitles[std::clamp(lvl, 1, 50)].c_str();
}

const char* AdventureStageSlug(int lvl) noexcept {
    static std::string sSlugs[51];
    static bool sInitialized = false;
    if (!sInitialized) {
        for (int i = 1; i <= 50; ++i) {
            const int area = (i - 1) / 10 + 1;
            const int sub = (i - 1) % 10 + 1;
            sSlugs[i] = std::to_string(area) + "-" + std::to_string(sub);
        }
        sInitialized = true;
    }
    return sSlugs[std::clamp(lvl, 1, 50)].c_str();
}

const char* AdventureStageTitleEn(int lvl) noexcept {
    static std::string sEn[51];
    static bool sInitialized = false;
    if (!sInitialized) {
        const char* areaEn[5] = {"Day", "Night", "Pool", "Fog", "Roof"};
        for (int i = 1; i <= 50; ++i) {
            const int area = (i - 1) / 10;
            const int sub = (i - 1) % 10 + 1;
            char buf[64];
            if (i == 50) {
                std::snprintf(buf, sizeof(buf), "Adventure %d-%d (Dr. Zomboss)", area + 1, sub);
            } else {
                std::snprintf(buf, sizeof(buf), "Adventure %s %d-%d", areaEn[area], area + 1, sub);
            }
            sEn[i] = buf;
        }
        sInitialized = true;
    }
    return sEn[std::clamp(lvl, 1, 50)].c_str();
}

std::vector<StageEntry> BuildCatalog() {
    std::vector<StageEntry> list;
    list.reserve(112);

    auto push = [&](StageEntry e) {
        e.id = static_cast<int32_t>(list.size());
        list.push_back(e);
    };

    // 1. All 50 Adventure Levels (1-1 .. 5-10)
    const StageCategory advCats[5] = {
        StageCategory::AdventureDay,
        StageCategory::AdventureNight,
        StageCategory::AdventurePool,
        StageCategory::AdventureFog,
        StageCategory::AdventureRoof
    };
    for (int lvl = 1; lvl <= 50; ++lvl) {
        const int areaIdx = (lvl - 1) / 10;
        const bool special = (lvl % 5 == 0);
        push(StageEntry{
            .category = advCats[areaIdx],
            .subKind = StageSubKind::AdventureLevel,
            .slug = AdventureStageSlug(lvl),
            .code = AdventureStageSlug(lvl),
            .titleZh = AdventureStageTitleZh(lvl),
            .titleEn = AdventureStageTitleEn(lvl),
            .subtitleZh = AdventureSpecialNoteZh(lvl),
            .rawGameMode = static_cast<int32_t>(GameMode::GAMEMODE_ADVENTURE),
            .adventureLevel = lvl,
            .highlighted = (lvl == 50 || special)
        });
    }

    // 2. All 20 Mini-Games (GameMode 16 .. 35)
    struct ModeRow {
        const char* slug;
        const char* code;
        const char* zh;
        const char* en;
        const char* sub;
        GameMode mode;
        bool hi;
    };
    const ModeRow miniGames[20] = {
        {"zombotany",         "MG-01", "植物僵尸",         "ZomBotany",                  "豌豆/坚果头混合僵尸", GameMode::GAMEMODE_CHALLENGE_WAR_AND_PEAS, false},
        {"wallnut-bowling",   "MG-02", "坚果保龄球",       "Wall-nut Bowling",           "滚动坚果弹射清场",    GameMode::GAMEMODE_CHALLENGE_WALLNUT_BOWLING, false},
        {"slot-machine",      "MG-03", "老虎机",           "Slot Machine",               "摇奖攒满 2000 阳光",  GameMode::GAMEMODE_CHALLENGE_SLOT_MACHINE, false},
        {"raining-seeds",     "MG-04", "雨中种植物",       "It's Raining Seeds",         "浓雾雨夜天降植物卡",  GameMode::GAMEMODE_CHALLENGE_RAINING_SEEDS, false},
        {"beghouled",         "MG-05", "宝石迷阵",         "Beghouled",                  "三消植物积攒 75 次",  GameMode::GAMEMODE_CHALLENGE_BEGHOULED, false},
        {"invisighoul",       "MG-06", "隐形食脑者",       "Invisi-ghoul",               "全隐身僵尸听声辨位",  GameMode::GAMEMODE_CHALLENGE_INVISIGHOUL, false},
        {"seeing-stars",      "MG-07", "看星星",           "Seeing Stars",               "种满星形杨桃阵",      GameMode::GAMEMODE_CHALLENGE_SEEING_STARS, false},
        {"zombiquarium",      "MG-08", "僵尸水族馆",       "Zombiquarium",               "喂养潜水僵尸产阳光",  GameMode::GAMEMODE_CHALLENGE_ZOMBIQUARIUM, false},
        {"beghouled-twist",   "MG-09", "宝石迷阵转转看",   "Beghouled Twist",            "2x2 顺时针旋转消除",  GameMode::GAMEMODE_CHALLENGE_BEGHOULED_TWIST, false},
        {"little-trouble",    "MG-10", "小僵尸大麻烦",     "Big Trouble Little Zombie",  "迷你高速僵尸潮",      GameMode::GAMEMODE_CHALLENGE_LITTLE_TROUBLE, false},
        {"portal-combat",     "MG-11", "传送门",           "Portal Combat",              "时空裂隙折跃子弹",    GameMode::GAMEMODE_CHALLENGE_PORTAL_COMBAT, false},
        {"column",            "MG-12", "看他们像柱子一样", "Column Like You See 'Em",    "屋顶整列同步种植",    GameMode::GAMEMODE_CHALLENGE_COLUMN, false},
        {"bobsled-bonanza",   "MG-13", "雪橇区",           "Bobsled Bonanza",            "四路冰道雪橇车海",    GameMode::GAMEMODE_CHALLENGE_BOBSLED_BONANZA, false},
        {"speed",             "MG-14", "僵尸快跑",         "Zombie Nimble Zombie Quick", "全员二倍速冲锋",      GameMode::GAMEMODE_CHALLENGE_SPEED, false},
        {"whack-a-zombie",    "MG-15", "打僵尸",           "Whack a Zombie",             "墓碑狂钻木槌暴击",    GameMode::GAMEMODE_CHALLENGE_WHACK_A_ZOMBIE, false},
        {"last-stand",        "MG-16", "谁笑到最后",       "Last Stand",                 "5000 阳光五波坚防",   GameMode::GAMEMODE_CHALLENGE_LAST_STAND, true},
        {"zombotany-2",       "MG-17", "植物僵尸 2",       "ZomBotany 2",                "六路泳池机枪/高坚果僵", GameMode::GAMEMODE_CHALLENGE_WAR_AND_PEAS_2, false},
        {"wallnut-bowling-2", "MG-18", "坚果保龄球 2",     "Wall-nut Bowling 2",         "巨型坚果+爆炸坚果",   GameMode::GAMEMODE_CHALLENGE_WALLNUT_BOWLING_2, false},
        {"pogo-party",        "MG-19", "跳跳舞会",         "Pogo Party",                 "屋顶满屏跳跳僵尸",    GameMode::GAMEMODE_CHALLENGE_POGO_PARTY, false},
        {"final-boss",        "MG-20", "僵王博士的复仇",   "Dr. Zomboss's Revenge",      "二周目高血量僵王决战", GameMode::GAMEMODE_CHALLENGE_FINAL_BOSS, true}
    };
    for (const auto& m : miniGames) {
        push(StageEntry{
            .category = StageCategory::MiniGames,
            .subKind = StageSubKind::DirectGameMode,
            .slug = m.slug,
            .code = m.code,
            .titleZh = m.zh,
            .titleEn = m.en,
            .subtitleZh = m.sub,
            .rawGameMode = static_cast<int32_t>(m.mode),
            .adventureLevel = 0,
            .highlighted = m.hi
        });
    }

    // 3. Puzzle: Vasebreaker 1..9 + Endless (10 stages)
    const ModeRow vaseStages[10] = {
        {"vasebreaker-1",       "VB-01", "破罐者 1 · 破罐者",       "Vasebreaker",            "入门砸罐解谜",     GameMode::GAMEMODE_SCARY_POTTER_1, false},
        {"vasebreaker-2",       "VB-02", "破罐者 2 · 一路向左",     "To the Left",            "反向射手布阵",     GameMode::GAMEMODE_SCARY_POTTER_2, false},
        {"vasebreaker-3",       "VB-03", "破罐者 3 · 第三个罐子",   "Third Vase",             "透视绿罐节奏控场", GameMode::GAMEMODE_SCARY_POTTER_3, false},
        {"vasebreaker-4",       "VB-04", "破罐者 4 · 连锁反应",     "Chain Reaction",         "樱桃炸弹连锁引爆", GameMode::GAMEMODE_SCARY_POTTER_4, false},
        {"vasebreaker-5",       "VB-05", "破罐者 5 · M 代表金属",   "M is for Metal",         "磁力菇克制铁桶群", GameMode::GAMEMODE_SCARY_POTTER_5, false},
        {"vasebreaker-6",       "VB-06", "破罐者 6 · 胆怯制陶工",   "Scary Potter",           "胆小菇远程火力网", GameMode::GAMEMODE_SCARY_POTTER_6, false},
        {"vasebreaker-7",       "VB-07", "破罐者 7 · 变戏法",       "Hokey Pokey",            "地刺控住舞王小丑", GameMode::GAMEMODE_SCARY_POTTER_7, false},
        {"vasebreaker-8",       "VB-08", "破罐者 8 · 双重连锁",     "Another Chain Reaction", "高密度双炸弹排布", GameMode::GAMEMODE_SCARY_POTTER_8, false},
        {"vasebreaker-9",       "VB-09", "破罐者 9 · 罐子王牌",     "Ace of Vase",            "巨人僵尸终极罐阵", GameMode::GAMEMODE_SCARY_POTTER_9, false},
        {"vasebreaker-endless", "VB-∞",  "砸罐子无尽版",             "Vasebreaker Endless",    "无限连胜挑战极限", GameMode::GAMEMODE_SCARY_POTTER_ENDLESS, true}
    };
    for (const auto& v : vaseStages) {
        push(StageEntry{
            .category = StageCategory::PuzzleVasebreaker,
            .subKind = StageSubKind::DirectGameMode,
            .slug = v.slug,
            .code = v.code,
            .titleZh = v.zh,
            .titleEn = v.en,
            .subtitleZh = v.sub,
            .rawGameMode = static_cast<int32_t>(v.mode),
            .adventureLevel = 0,
            .highlighted = v.hi
        });
    }

    // 4. Puzzle: I, Zombie 1..9 + Endless (10 stages)
    const ModeRow izStages[10] = {
        {"izombie-1",       "IZ-01", "我是僵尸 1 · 我是僵尸",       "I, Zombie",                     "扮演僵尸攻破纸板防线", GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_1, false},
        {"izombie-2",       "IZ-02", "我是僵尸 2 · 我也是僵尸",     "I, Zombie Too",                 "铁门僵尸抗穿透",       GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_2, false},
        {"izombie-3",       "IZ-03", "我是僵尸 3 · 挖地道绕后",     "Can You Dig It?",               "矿工僵尸绕后偷袭",     GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_3, false},
        {"izombie-4",       "IZ-04", "我是僵尸 4 · 完全傻了",       "Totally Nuts",                  "扶梯僵尸翻越高坚果墙", GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_4, false},
        {"izombie-5",       "IZ-05", "我是僵尸 5 · 死亡飞艇",       "Dead Zeppelin",                 "气球僵尸空袭无防空路", GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_5, false},
        {"izombie-6",       "IZ-06", "我是僵尸 6 · 我烂了！",       "Me Smash!",                     "巨人僵尸重锤开道",     GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_6, false},
        {"izombie-7",       "IZ-07", "我是僵尸 7 · 僵尸摇摆",       "ZomBoogie",                     "舞王召唤伴舞分担火力", GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_7, false},
        {"izombie-8",       "IZ-08", "我是僵尸 8 · 三连击",         "Three Hit Wonder",              "极限阳光精算破阵",     GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_8, false},
        {"izombie-9",       "IZ-09", "我是僵尸 9 · 大脑全归我",     "All your brainz r belong to us", "全兵种协同总攻",      GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_9, false},
        {"izombie-endless", "IZ-∞",  "我是僵尸无尽版",               "I, Zombie Endless",             "无限轮次脑力博弈",     GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_ENDLESS, true}
    };
    for (const auto& z : izStages) {
        push(StageEntry{
            .category = StageCategory::PuzzleIZombie,
            .subKind = StageSubKind::DirectGameMode,
            .slug = z.slug,
            .code = z.code,
            .titleZh = z.zh,
            .titleEn = z.en,
            .subtitleZh = z.sub,
            .rawGameMode = static_cast<int32_t>(z.mode),
            .adventureLevel = 0,
            .highlighted = z.hi
        });
    }

    // 5. Survival: 5 Normal + 5 Hard + Survival: Pool Endless (11 stages)
    const ModeRow survStages[11] = {
        {"survival-day",          "SV-01", "生存模式：白天（普通）",   "Survival: Day",          "5 面旗帜 · 白天草坪", GameMode::GAMEMODE_SURVIVAL_NORMAL_STAGE_1, false},
        {"survival-night",        "SV-02", "生存模式：黑夜（普通）",   "Survival: Night",        "5 面旗帜 · 夜晚墓碑", GameMode::GAMEMODE_SURVIVAL_NORMAL_STAGE_2, false},
        {"survival-pool",         "SV-03", "生存模式：泳池（普通）",   "Survival: Pool",         "5 面旗帜 · 六路泳池", GameMode::GAMEMODE_SURVIVAL_NORMAL_STAGE_3, false},
        {"survival-fog",          "SV-04", "生存模式：浓雾（普通）",   "Survival: Fog",          "5 面旗帜 · 迷雾水路", GameMode::GAMEMODE_SURVIVAL_NORMAL_STAGE_4, false},
        {"survival-roof",         "SV-05", "生存模式：屋顶（普通）",   "Survival: Roof",         "5 面旗帜 · 屋顶斜坡", GameMode::GAMEMODE_SURVIVAL_NORMAL_STAGE_5, false},
        {"survival-day-hard",     "SV-06", "生存模式：白天（困难）",   "Survival: Day (Hard)",   "10 面旗帜 · 高压持久战", GameMode::GAMEMODE_SURVIVAL_HARD_STAGE_1, false},
        {"survival-night-hard",   "SV-07", "生存模式：黑夜（困难）",   "Survival: Night (Hard)", "10 面旗帜 · 高压持久战", GameMode::GAMEMODE_SURVIVAL_HARD_STAGE_2, false},
        {"survival-pool-hard",    "SV-08", "生存模式：泳池（困难）",   "Survival: Pool (Hard)",  "10 面旗帜 · 高压持久战", GameMode::GAMEMODE_SURVIVAL_HARD_STAGE_3, false},
        {"survival-fog-hard",     "SV-09", "生存模式：浓雾（困难）",   "Survival: Fog (Hard)",   "10 面旗帜 · 高压持久战", GameMode::GAMEMODE_SURVIVAL_HARD_STAGE_4, false},
        {"survival-roof-hard",    "SV-10", "生存模式：屋顶（困难）",   "Survival: Roof (Hard)",  "10 面旗帜 · 高压持久战", GameMode::GAMEMODE_SURVIVAL_HARD_STAGE_5, false},
        {"survival-pool-endless", "SV-∞",  "泳池无尽生存（支持跳旗）", "Survival: Endless",      "八炮/十炮阵型压力测试", GameMode::GAMEMODE_SURVIVAL_ENDLESS_STAGE_3, true}
    };
    for (const auto& s : survStages) {
        push(StageEntry{
            .category = StageCategory::Survival,
            .subKind = StageSubKind::DirectGameMode,
            .slug = s.slug,
            .code = s.code,
            .titleZh = s.zh,
            .titleEn = s.en,
            .subtitleZh = s.sub,
            .rawGameMode = static_cast<int32_t>(s.mode),
            .adventureLevel = 0,
            .highlighted = s.hi
        });
    }

    // 6. Extras: Zen Gardens, Tree of Wisdom, Dave's Shop, Almanac, Mode Hubs, Main Menu (10 entries)
    struct ExtraRow {
        StageSubKind kind;
        const char* slug;
        const char* code;
        const char* zh;
        const char* en;
        const char* sub;
        int32_t rawMode;
        bool hi;
    };
    const ExtraRow extras[10] = {
        {StageSubKind::ZenGardenMain,     "zen-garden",      "ZEN-1", "禅境花园（主温室）",   "Zen Garden (Greenhouse)", "32 盆花房 · 蜗牛 Stinky 捡币", static_cast<int32_t>(GameMode::GAMEMODE_CHALLENGE_ZEN_GARDEN), true},
        {StageSubKind::ZenGardenMushroom, "mushroom-garden", "ZEN-2", "禅境花园（夜间蘑菇园）", "Mushroom Garden",       "夜生蘑菇专属静谧树洞",       static_cast<int32_t>(GameMode::GAMEMODE_CHALLENGE_ZEN_GARDEN), false},
        {StageSubKind::ZenGardenAquarium, "aquarium-garden", "ZEN-3", "禅境花园（海底水族馆）", "Aquarium Garden",       "水生植物海底景观缸",         static_cast<int32_t>(GameMode::GAMEMODE_CHALLENGE_ZEN_GARDEN), false},
        {StageSubKind::TreeOfWisdom,      "tree-of-wisdom",  "TREE",  "智慧树（Tree of Wisdom）", "Tree of Wisdom",     "施肥长高解锁彩蛋密令",       static_cast<int32_t>(GameMode::GAMEMODE_TREE_OF_WISDOM), true},
        {StageSubKind::DaveShop,          "dave-shop",       "SHOP",  "疯狂戴夫后备箱商店",   "Crazy Dave's Shop",      "购买紫卡、十卡槽与花园道具", -1, true},
        {StageSubKind::SuburbanAlmanac,   "almanac",         "BOOK",  "郊区植物与僵尸图鉴",   "Suburban Almanac",       "全 49 植物 + 26 僵尸百科",   -1, true},
        {StageSubKind::MiniGamesHub,      "minigames-hub",   "HUB-M", "迷你游戏选关大厅",     "Mini-Games Screen",      "原版 20 迷你游戏奖杯墙",     -1, false},
        {StageSubKind::PuzzleHub,         "puzzle-hub",      "HUB-P", "解谜模式选关大厅",     "Puzzle Screen",          "砸罐子 + 我是僵尸大厅",      -1, false},
        {StageSubKind::SurvivalHub,       "survival-hub",    "HUB-S", "生存模式选关大厅",     "Survival Screen",        "普通 / 困难 / 无尽选关页",   -1, false},
        {StageSubKind::ClassicMainMenu,   "main-menu",       "MENU",  "返回经典墓碑主菜单",   "Classic Main Menu",      "2009 原版主界面",            -1, false}
    };
    for (const auto& ex : extras) {
        push(StageEntry{
            .category = StageCategory::Extras,
            .subKind = ex.kind,
            .slug = ex.slug,
            .code = ex.code,
            .titleZh = ex.zh,
            .titleEn = ex.en,
            .subtitleZh = ex.sub,
            .rawGameMode = ex.rawMode,
            .adventureLevel = 0,
            .highlighted = ex.hi
        });
    }

    return list;
}

void CompleteCleanTeardown(LawnApp* app) {
    if (!app) {
        return;
    }

    app->CrazyDaveDie();
    if (app->mMusic) {
        app->mMusic->StopAllMusic();
    }
    if (app->mSoundSystem) {
        app->mSoundSystem->CancelPausedFoley();
    }

    app->KillStoreScreen();
    app->KillAlmanacDialog();
    app->KillNewOptionsDialog();

    for (int id = 0; id < static_cast<int>(Dialogs::NUM_DIALOGS); ++id) {
        if (Sexy::Dialog* dlg = app->GetDialog(id)) {
            dlg->mResult = Sexy::Dialog::ID_CANCEL;
            app->KillDialog(id);
        }
    }
    app->FinishModelessDialogs();

    if (app->mTitleScreen && app->mWidgetManager) {
        app->mWidgetManager->RemoveWidget(app->mTitleScreen.get());
        app->SafeDeleteWidget(app->mTitleScreen.release());
    }

    app->KillSeedChooserScreen();
    app->KillBoard();
    app->KillChallengeScreen();
    app->KillAwardScreen();
    app->KillCreditScreen();
    app->KillGameSelector();

    if (app->mEffectSystem) {
        app->mEffectSystem->EffectSystemFreeAll();
    }
    app->ClearUpdateBacklog(false);
}

void EnsureNonAdventurePrereqs(LawnApp* app) {
    if (!app) {
        return;
    }
    PlayerInfo* player = FullUnlockHelper::Instance().EnsureActiveProfile(app);
    if (!player) {
        return;
    }
    if (!app->HasFinishedAdventure() || app->GetNumTrophies(ChallengePage::CHALLENGE_PAGE_SURVIVAL) < 10) {
        UnlockOptions opts;
        opts.persistToDisk = false;
        opts.minCoins = std::max<int32_t>(player->mCoins, 0); // Preserve player's current coin balance
        FullUnlockHelper::Instance().UnlockAll(app, opts);
    } else {
        if (player->mPurchases[StoreItem::STORE_ITEM_MUSHROOM_GARDEN] == 0) {
            player->mPurchases[StoreItem::STORE_ITEM_MUSHROOM_GARDEN] = 1;
        }
        if (player->mPurchases[StoreItem::STORE_ITEM_AQUARIUM_GARDEN] == 0) {
            player->mPurchases[StoreItem::STORE_ITEM_AQUARIUM_GARDEN] = 1;
        }
        if (player->mPurchases[StoreItem::STORE_ITEM_WHEEL_BARROW] == 0) {
            player->mPurchases[StoreItem::STORE_ITEM_WHEEL_BARROW] = 1;
        }
        if (player->mPurchases[StoreItem::STORE_ITEM_TREE_OF_WISDOM] == 0) {
            player->mPurchases[StoreItem::STORE_ITEM_TREE_OF_WISDOM] = 1;
        }
        if (player->mPurchases[StoreItem::STORE_ITEM_TREE_FOOD] < static_cast<uint32_t>(PURCHASE_COUNT_OFFSET)) {
            player->mPurchases[StoreItem::STORE_ITEM_TREE_FOOD] = static_cast<uint32_t>(PURCHASE_COUNT_OFFSET + 5);
        }
    }
}

} // namespace

const std::vector<StageEntry>& StageCatalog::GetAll() {
    static const std::vector<StageEntry> sCatalog = BuildCatalog();
    return sCatalog;
}

std::vector<const StageEntry*> StageCatalog::GetByCategory(StageCategory category) {
    std::vector<const StageEntry*> out;
    for (const StageEntry& e : GetAll()) {
        if (e.category == category) {
            out.push_back(&e);
        }
    }
    return out;
}

const StageEntry* StageCatalog::FindById(int32_t id) noexcept {
    const auto& all = GetAll();
    if (id < 0 || static_cast<size_t>(id) >= all.size()) {
        return nullptr;
    }
    return &all[static_cast<size_t>(id)];
}

const StageEntry* StageCatalog::FindByQuery(std::string_view query) noexcept {
    if (query.empty()) {
        return nullptr;
    }
    const std::string key = NormalizeQueryKey(query);
    if (key.empty()) {
        return nullptr;
    }

    // Common shorthand aliases
    std::string canonical = key;
    if (key.starts_with("adventure-")) {
        canonical = key.substr(10);
    } else if (key.starts_with("stage-")) {
        canonical = key.substr(6);
    } else if (key.starts_with("level-")) {
        canonical = key.substr(6);
    }

    if (canonical == "boss" || canonical == "zomboss" || canonical == "dr-zomboss") {
        canonical = "5-10";
    } else if (canonical == "endless" || canonical == "pool-endless" || canonical == "survival-endless") {
        canonical = "survival-pool-endless";
    } else if (canonical == "izombie" || canonical == "i-zombie") {
        canonical = "izombie-1";
    } else if (canonical == "i-zombie-endless") {
        canonical = "izombie-endless";
    } else if (canonical == "vasebreaker" || canonical == "scary-potter") {
        canonical = "vasebreaker-1";
    } else if (canonical == "scary-potter-endless") {
        canonical = "vasebreaker-endless";
    } else if (canonical == "zengarden" || canonical == "zen") {
        canonical = "zen-garden";
    } else if (canonical == "tree") {
        canonical = "tree-of-wisdom";
    } else if (canonical == "shop" || canonical == "store") {
        canonical = "dave-shop";
    } else if (canonical == "menu" || canonical == "main" || canonical == "title") {
        canonical = "main-menu";
    } else if (canonical == "minigames" || canonical == "minigame") {
        canonical = "minigames-hub";
    } else if (canonical == "puzzle" || canonical == "puzzles") {
        canonical = "puzzle-hub";
    } else if (canonical == "survival") {
        canonical = "survival-hub";
    }

    // Match by slug or code
    const auto& all = GetAll();
    for (const StageEntry& e : all) {
        if (NormalizeQueryKey(e.slug) == canonical || NormalizeQueryKey(e.code) == canonical) {
            return &e;
        }
    }

    // Match 1..50 bare adventure level integer if prefixed with adventure/level/stage
    if (key.starts_with("adventure-") || key.starts_with("level-") || key.starts_with("stage-")) {
        int lvl = 0;
        auto [ptr, ec] = std::from_chars(canonical.data(), canonical.data() + canonical.size(), lvl);
        if (ec == std::errc{} && ptr == canonical.data() + canonical.size() && lvl >= 1 && lvl <= 50) {
            return &all[static_cast<size_t>(lvl - 1)];
        }
    }

    // Match by English or Chinese title substring
    for (const StageEntry& e : all) {
        if (NormalizeQueryKey(e.titleEn) == canonical || std::string_view(e.titleZh) == query) {
            return &e;
        }
    }

    return nullptr;
}

const char* StageCatalog::GetCategoryTitleZh(StageCategory category) noexcept {
    switch (category) {
    case StageCategory::AdventureDay:      return "冒险模式 · 第一章 白天草坪 (1-1 ~ 1-10)";
    case StageCategory::AdventureNight:    return "冒险模式 · 第二章 黑夜墓碑 (2-1 ~ 2-10)";
    case StageCategory::AdventurePool:     return "冒险模式 · 第三章 六路泳池 (3-1 ~ 3-10)";
    case StageCategory::AdventureFog:      return "冒险模式 · 第四章 浓雾水路 (4-1 ~ 4-10)";
    case StageCategory::AdventureRoof:     return "冒险模式 · 第五章 屋顶与僵王决战 (5-1 ~ 5-10)";
    case StageCategory::MiniGames:         return "迷你游戏 · 全部 20 关直达";
    case StageCategory::PuzzleVasebreaker: return "解谜模式 · 破罐者 9 关 + 砸罐子无尽";
    case StageCategory::PuzzleIZombie:     return "解谜模式 · 我是僵尸 9 关 + 我是僵尸无尽";
    case StageCategory::Survival:          return "生存模式 · 10 关 + 泳池无尽生存";
    case StageCategory::Extras:            return "禅境花园 · 戴夫商店 · 图鉴 · 快捷大厅";
    }
    return "";
}

const char* StageCatalog::GetCategoryTitleEn(StageCategory category) noexcept {
    switch (category) {
    case StageCategory::AdventureDay:      return "Adventure 1: Day (1-1 .. 1-10)";
    case StageCategory::AdventureNight:    return "Adventure 2: Night (2-1 .. 2-10)";
    case StageCategory::AdventurePool:     return "Adventure 3: Pool (3-1 .. 3-10)";
    case StageCategory::AdventureFog:      return "Adventure 4: Fog (4-1 .. 4-10)";
    case StageCategory::AdventureRoof:     return "Adventure 5: Roof & Zomboss (5-1 .. 5-10)";
    case StageCategory::MiniGames:         return "Mini-Games (All 20)";
    case StageCategory::PuzzleVasebreaker: return "Puzzle: Vasebreaker (9 + Endless)";
    case StageCategory::PuzzleIZombie:     return "Puzzle: I, Zombie (9 + Endless)";
    case StageCategory::Survival:          return "Survival (10 + Pool Endless)";
    case StageCategory::Extras:            return "Zen Garden, Shop & Almanac";
    }
    return "";
}

bool StageCatalog::ExecuteJumpOnMainLoop(LawnApp* app, int32_t stageId, int32_t endlessFlags) {
    const StageEntry* entry = FindById(stageId);
    if (!app || !entry) {
        return false;
    }

    PlayerInfo* player = FullUnlockHelper::Instance().EnsureActiveProfile(app);
    if (!player) {
        return false;
    }

    if (entry->subKind != StageSubKind::AdventureLevel && entry->subKind != StageSubKind::ClassicMainMenu) {
        EnsureNonAdventurePrereqs(app);
    }

    CompleteCleanTeardown(app);

    switch (entry->subKind) {
    case StageSubKind::AdventureLevel: {
        const int lvl = std::clamp(entry->adventureLevel, 1, NUM_LEVELS);
        player->SetLevel(lvl);
        app->PreNewGame(GameMode::GAMEMODE_ADVENTURE, false);
        return app->mBoard != nullptr;
    }

    case StageSubKind::DirectGameMode: {
        const GameMode gm = static_cast<GameMode>(entry->rawGameMode);
        app->PreNewGame(gm, false);
        if (!app->mBoard) {
            return false;
        }
        if (endlessFlags >= 0) {
            if (gm == GameMode::GAMEMODE_SURVIVAL_ENDLESS_STAGE_3) {
                ApplySurvivalEndlessFlags(app, endlessFlags, true);
            } else if ((gm == GameMode::GAMEMODE_SCARY_POTTER_ENDLESS || gm == GameMode::GAMEMODE_PUZZLE_I_ZOMBIE_ENDLESS) &&
                       app->mBoard->mChallenge) {
                app->mBoard->mChallenge->mSurvivalStage = std::clamp(endlessFlags, 0, 9999);
                app->mBoard->RemoveAllZombies();
                app->mBoard->mPlants.DataArrayFreeAll();
                app->mBoard->mGridItems.DataArrayFreeAll();
                if (gm == GameMode::GAMEMODE_SCARY_POTTER_ENDLESS) {
                    app->mBoard->mChallenge->ScaryPotterPopulate();
                } else {
                    app->mBoard->mChallenge->IZombieInitLevel();
                }
            }
        }
        return true;
    }

    case StageSubKind::ZenGardenMain:
    case StageSubKind::ZenGardenMushroom:
    case StageSubKind::ZenGardenAquarium: {
        app->PreNewGame(GameMode::GAMEMODE_CHALLENGE_ZEN_GARDEN, false);
        if (!app->mBoard || !app->mZenGarden) {
            return false;
        }
        // Challenge::InitLevel() initializes Zen Garden to GARDEN_MAIN; use native GotoNextGarden()
        // so resource groups ("DelayLoad_MushroomGarden" / "DelayLoad_Zombiquarium") load cleanly.
        const GardenType desired = (entry->subKind == StageSubKind::ZenGardenMushroom)
            ? GardenType::GARDEN_MUSHROOM
            : (entry->subKind == StageSubKind::ZenGardenAquarium ? GardenType::GARDEN_AQUARIUM : GardenType::GARDEN_MAIN);
        int guard = 0;
        while (app->mZenGarden->mGardenType != desired && guard < 4) {
            app->mZenGarden->GotoNextGarden();
            ++guard;
            if (!app->mBoard || app->mGameMode != GameMode::GAMEMODE_CHALLENGE_ZEN_GARDEN) {
                break;
            }
        }
        return app->mBoard != nullptr;
    }

    case StageSubKind::TreeOfWisdom:
        app->PreNewGame(GameMode::GAMEMODE_TREE_OF_WISDOM, false);
        return app->mBoard != nullptr;

    case StageSubKind::DaveShop: {
        app->ShowGameSelector();
        StoreScreen* store = app->ShowStoreScreen();
        return store != nullptr;
    }

    case StageSubKind::SuburbanAlmanac: {
        app->ShowGameSelector();
        for (int z = 0; z < static_cast<int>(ZombieType::NUM_ZOMBIE_TYPES); ++z) {
            gZombieDefeated[z] = true;
        }
        AlmanacDialog* dlg = app->DoAlmanacDialog(SeedType::SEED_NONE, ZombieType::ZOMBIE_INVALID);
        return dlg != nullptr;
    }

    case StageSubKind::MiniGamesHub:
        app->ShowChallengeScreen(ChallengePage::CHALLENGE_PAGE_CHALLENGE);
        return app->mChallengeScreen != nullptr;

    case StageSubKind::PuzzleHub:
        app->ShowChallengeScreen(ChallengePage::CHALLENGE_PAGE_PUZZLE);
        return app->mChallengeScreen != nullptr;

    case StageSubKind::SurvivalHub:
        app->ShowChallengeScreen(ChallengePage::CHALLENGE_PAGE_SURVIVAL);
        return app->mChallengeScreen != nullptr;

    case StageSubKind::ClassicMainMenu:
        app->ShowGameSelector();
        return app->mGameSelector != nullptr;
    }

    return false;
}

bool StageCatalog::ApplySurvivalEndlessFlags(LawnApp* app, int32_t targetFlags, bool preserveLawnIfInEndless) {
    if (!app) {
        return false;
    }

    const int clampedFlags = std::clamp(targetFlags, 0, 9998);
    const int targetStage = clampedFlags / 2;          // 2 flags (20 waves) per mSurvivalStage
    const int waveOffset = (clampedFlags % 2) * 11;    // 0 for even flag; 11 for odd flag (past Flag Wave index 9 in GetSurvivalFlagsCompleted)

    const bool alreadyInPoolEndless =
        (app->mBoard != nullptr &&
         app->mBoard->mChallenge != nullptr &&
         app->mGameMode == GameMode::GAMEMODE_SURVIVAL_ENDLESS_STAGE_3);

    if (!preserveLawnIfInEndless || !alreadyInPoolEndless) {
        // Fresh jump into Survival: Pool Endless
        const StageEntry* endlessEntry = FindByQuery("survival-pool-endless");
        if (!endlessEntry) {
            return false;
        }
        EnsureNonAdventurePrereqs(app);
        CompleteCleanTeardown(app);
        app->PreNewGame(GameMode::GAMEMODE_SURVIVAL_ENDLESS_STAGE_3, false);
    }

    Board* board = app->mBoard;
    if (!board || !board->mChallenge) {
        return false;
    }

    board->RemoveAllZombies();
    board->mRiseFromGraveCounter = 0;
    board->mHugeWaveCountDown = 0;
    board->mNextSurvivalStageCounter = 0;
    board->mBoardFadeOutCounter = -1;
    board->mLevelAwardSpawned = false;
    board->ClearCursor();
    board->ClearAdviceImmediately();

    board->mChallenge->mSurvivalStage = targetStage;
    board->mNumWaves = board->GetNumWavesPerSurvivalStage(); // Always 20 in Survival Endless

    if (app->mGameScene == GameScenes::SCENE_PLAYING) {
        // Live in-place wave retargeting while keeping planted defenses & current seed bank intact!
        board->InitZombieWaves();
        board->mCurrentWave = std::clamp(waveOffset, 0, board->mNumWaves - 1);
        board->mTotalSpawnedWaves = targetStage * 20 + board->mCurrentWave;
        board->mZombieCountDown = 120;
        board->mZombieCountDownStart = 120;
        return true;
    }

    // In SCENE_LEVEL_INTRO (seed choosing phase): refresh preview street zombies & wave table
    board->InitZombieWaves();
    board->mCurrentWave = std::clamp(waveOffset, 0, board->mNumWaves - 1);
    board->mTotalSpawnedWaves = targetStage * 20 + board->mCurrentWave;
    if (board->mCutScene) {
        board->RemoveCutsceneZombies();
        board->mCutScene->PlaceStreetZombies();
    }
    return true;
}

std::string StageCatalog::DescribeCurrentLocationZh(LawnApp* app) {
    if (!app) {
        return "未初始化";
    }
    if (app->GetDialog(Dialogs::DIALOG_STORE) != nullptr) {
        return "疯狂戴夫后备箱商店";
    }
    if (app->GetDialog(Dialogs::DIALOG_ALMANAC) != nullptr) {
        return "郊区植物与僵尸图鉴";
    }
    if (app->mGameSelector != nullptr && app->mBoard == nullptr) {
        return "经典墓碑主菜单";
    }
    if (app->mChallengeScreen != nullptr && app->mBoard == nullptr) {
        switch (app->mChallengeScreen->mPageIndex) {
        case ChallengePage::CHALLENGE_PAGE_SURVIVAL:  return "生存模式选关大厅";
        case ChallengePage::CHALLENGE_PAGE_CHALLENGE: return "迷你游戏选关大厅";
        case ChallengePage::CHALLENGE_PAGE_PUZZLE:    return "解谜模式选关大厅";
        case ChallengePage::CHALLENGE_PAGE_LIMBO:     return "隐藏关卡大厅";
        default:                                      return "挑战选关大厅";
        }
    }
    if (app->mBoard != nullptr) {
        if (app->mGameMode == GameMode::GAMEMODE_ADVENTURE) {
            const int lvl = std::clamp(app->mBoard->mLevel > 0 ? app->mBoard->mLevel : (app->mPlayerInfo ? app->mPlayerInfo->GetLevel() : 1), 1, 50);
            return std::string("冒险模式 · ") + AdventureStageTitleZh(lvl);
        }
        if (app->mGameMode == GameMode::GAMEMODE_CHALLENGE_ZEN_GARDEN && app->mZenGarden) {
            switch (app->mZenGarden->mGardenType) {
            case GardenType::GARDEN_MUSHROOM: return "禅境花园 · 夜间蘑菇园";
            case GardenType::GARDEN_AQUARIUM: return "禅境花园 · 海底水族馆";
            default:                          return "禅境花园 · 主温室";
            }
        }
        if (app->mGameMode == GameMode::GAMEMODE_SURVIVAL_ENDLESS_STAGE_3) {
            const int flags = app->mBoard->GetSurvivalFlagsCompleted();
            const int wave = app->mBoard->mCurrentWave + 1;
            char buf[96];
            std::snprintf(buf, sizeof(buf), "泳池无尽生存 · 第 %d 旗 (本轮第 %d/%d 波)",
                          flags, std::clamp(wave, 1, 20), std::max(1, app->mBoard->mNumWaves));
            return buf;
        }
        const int32_t raw = static_cast<int32_t>(app->mGameMode);
        for (const StageEntry& e : GetAll()) {
            if (e.subKind == StageSubKind::DirectGameMode && e.rawGameMode == raw) {
                return e.titleZh;
            }
            if (e.subKind == StageSubKind::TreeOfWisdom && e.rawGameMode == raw) {
                return e.titleZh;
            }
        }
        return "关卡进行中";
    }
    return "标题加载画面";
}

} // namespace pvz_macos
