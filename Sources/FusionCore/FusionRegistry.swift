import Foundation

// MARK: - Dynamic Lawn Stacking Fusion Recipe Registry (111 Recipes · 73 Unique Fusion & Ultimate Plants)

public enum FusionRegistry {
    public static let allRecipes: [FusionRecipe] = [
        // --- 4 Classic PopCap Upgrade / Shortcut Fusions (tier == .base outputs) ---
        FusionRecipe(firstPlantId: "wall_nut", secondPlantId: "wall_nut", resultPlantId: "tall_nut"),
        FusionRecipe(firstPlantId: "peashooter", secondPlantId: "ice_shroom", resultPlantId: "snow_pea", cooldownRefundRatio: 0.3, onFusionBurst: .iceFreezeScreen),
        FusionRecipe(firstPlantId: "lily_pad", secondPlantId: "cactus", resultPlantId: "cattail"),
        FusionRecipe(firstPlantId: "lily_pad", secondPlantId: "cattail", resultPlantId: "cattail", bidirectional: false),

        // --- Economy & Pea / Cherry Gatling Family ---
        FusionRecipe(firstPlantId: "peashooter", secondPlantId: "sunflower", resultPlantId: "pea_sunflower"),
        FusionRecipe(firstPlantId: "sunflower", secondPlantId: "sunflower", resultPlantId: "twin_sunflower"),
        FusionRecipe(firstPlantId: "sun_shroom", secondPlantId: "sunflower", resultPlantId: "twin_sunflower"),
        FusionRecipe(firstPlantId: "peashooter", secondPlantId: "peashooter", resultPlantId: "repeater"),
        FusionRecipe(firstPlantId: "repeater", secondPlantId: "peashooter", resultPlantId: "gatling_pea"),
        FusionRecipe(firstPlantId: "repeater", secondPlantId: "repeater", resultPlantId: "gatling_pea"),

        FusionRecipe(firstPlantId: "peashooter", secondPlantId: "cherry_bomb", resultPlantId: "cherry_shooter", cooldownRefundRatio: 0.35, onFusionBurst: .cherryBlast3x3),
        FusionRecipe(firstPlantId: "cherry_shooter", secondPlantId: "cherry_bomb", resultPlantId: "super_cherry_shooter", cooldownRefundRatio: 0.35, onFusionBurst: .cherryBlast3x3),
        FusionRecipe(firstPlantId: "gatling_pea", secondPlantId: "cherry_bomb", resultPlantId: "cherry_gatling", cooldownRefundRatio: 0.35, onFusionBurst: .cherryBlast3x3),
        FusionRecipe(firstPlantId: "cherry_shooter", secondPlantId: "repeater", resultPlantId: "cherry_gatling"),
        FusionRecipe(firstPlantId: "super_cherry_shooter", secondPlantId: "cherry_gatling", resultPlantId: "ultimate_cherry_gatling", requiresUltimateUnlock: true, onFusionBurst: .cherryBlast3x3),
        FusionRecipe(firstPlantId: "cherry_gatling", secondPlantId: "cherry_bomb", resultPlantId: "ultimate_cherry_gatling", bidirectional: false, requiresUltimateUnlock: true, cooldownRefundRatio: 0.35, onFusionBurst: .cherryBlast3x3),

        // --- Wall-nut, Tall-nut & Ultimate Obsidian Wall Family ---
        FusionRecipe(firstPlantId: "wall_nut", secondPlantId: "sunflower", resultPlantId: "sun_nut"),
        FusionRecipe(firstPlantId: "wall_nut", secondPlantId: "cherry_bomb", resultPlantId: "cherry_nut", cooldownRefundRatio: 0.35, onFusionBurst: .cherryBlast3x3),
        FusionRecipe(firstPlantId: "wall_nut", secondPlantId: "potato_mine", resultPlantId: "potato_nut"),
        FusionRecipe(firstPlantId: "wall_nut", secondPlantId: "ice_shroom", resultPlantId: "ice_nut", cooldownRefundRatio: 0.35, onFusionBurst: .iceFreezeScreen),
        FusionRecipe(firstPlantId: "wall_nut", secondPlantId: "snow_pea", resultPlantId: "ice_nut"),
        FusionRecipe(firstPlantId: "wall_nut", secondPlantId: "chomper", resultPlantId: "chomp_nut"),
        FusionRecipe(firstPlantId: "wall_nut", secondPlantId: "hypno_shroom", resultPlantId: "hypno_nut"),

        FusionRecipe(firstPlantId: "tall_nut", secondPlantId: "ice_shroom", resultPlantId: "glacier_tall_nut", cooldownRefundRatio: 0.35, onFusionBurst: .iceFreezeScreen),
        FusionRecipe(firstPlantId: "ice_nut", secondPlantId: "tall_nut", resultPlantId: "glacier_tall_nut"),
        FusionRecipe(firstPlantId: "tall_nut", secondPlantId: "jalapeno", resultPlantId: "flame_tall_nut", cooldownRefundRatio: 0.35, onFusionBurst: .jalapenoLaneFire),
        FusionRecipe(firstPlantId: "glacier_tall_nut", secondPlantId: "flame_tall_nut", resultPlantId: "ultimate_obsidian_tall_nut", requiresUltimateUnlock: true, onFusionBurst: .iceFreezeScreen),
        FusionRecipe(firstPlantId: "glacier_tall_nut", secondPlantId: "jalapeno", resultPlantId: "ultimate_obsidian_tall_nut", bidirectional: false, requiresUltimateUnlock: true, cooldownRefundRatio: 0.35, onFusionBurst: .jalapenoLaneFire),
        FusionRecipe(firstPlantId: "flame_tall_nut", secondPlantId: "ice_shroom", resultPlantId: "ultimate_obsidian_tall_nut", bidirectional: false, requiresUltimateUnlock: true, cooldownRefundRatio: 0.35, onFusionBurst: .iceFreezeScreen),
        FusionRecipe(firstPlantId: "ultimate_obsidian_tall_nut", secondPlantId: "potato_mine", resultPlantId: "ultimate_obsidian_mine_nut", bidirectional: false, requiresUltimateUnlock: true),


        // --- Solar Explosives ---
        FusionRecipe(firstPlantId: "sunflower", secondPlantId: "cherry_bomb", resultPlantId: "sun_bomb", onFusionBurst: .sunShower),
        FusionRecipe(firstPlantId: "sunflower", secondPlantId: "potato_mine", resultPlantId: "sun_mine", onFusionBurst: .sunShower),
        FusionRecipe(firstPlantId: "sun_shroom", secondPlantId: "potato_mine", resultPlantId: "sun_mine"),

        // --- Chomper & Ultimate Cherrizilla / Garzilla Family ---
        FusionRecipe(firstPlantId: "chomper", secondPlantId: "cherry_bomb", resultPlantId: "cherry_chomper", cooldownRefundRatio: 0.35, onFusionBurst: .cherryBlast3x3),
        FusionRecipe(firstPlantId: "chomper", secondPlantId: "sunflower", resultPlantId: "sun_chomper"),
        FusionRecipe(firstPlantId: "chomp_nut", secondPlantId: "chomper", resultPlantId: "chompzilla"),
        FusionRecipe(firstPlantId: "chomp_nut", secondPlantId: "peashooter", resultPlantId: "chompzilla"),
        FusionRecipe(firstPlantId: "chompzilla", secondPlantId: "cherry_chomper", resultPlantId: "ultimate_cherrizilla", requiresUltimateUnlock: true, onFusionBurst: .cherryBlast3x3),
        FusionRecipe(firstPlantId: "chomp_nut", secondPlantId: "cherry_chomper", resultPlantId: "ultimate_cherrizilla", requiresUltimateUnlock: true, onFusionBurst: .cherryBlast3x3),
        FusionRecipe(firstPlantId: "chompzilla", secondPlantId: "cherry_bomb", resultPlantId: "ultimate_cherrizilla", bidirectional: false, requiresUltimateUnlock: true, cooldownRefundRatio: 0.35, onFusionBurst: .cherryBlast3x3),
        FusionRecipe(firstPlantId: "ultimate_cherrizilla", secondPlantId: "garlic", resultPlantId: "ultimate_garzilla", bidirectional: false, requiresUltimateUnlock: true),
        FusionRecipe(firstPlantId: "ultimate_garzilla", secondPlantId: "cherry_bomb", resultPlantId: "ultimate_cherrizilla", bidirectional: false, requiresUltimateUnlock: true, cooldownRefundRatio: 0.35, onFusionBurst: .cherryBlast3x3),

        // --- Mushroom, Fume, Puff & 3-Stack Ultimate Gatling Family ---
        FusionRecipe(firstPlantId: "fume_shroom", secondPlantId: "ice_shroom", resultPlantId: "ice_fume_shroom", cooldownRefundRatio: 0.35, onFusionBurst: .iceFreezeScreen),
        FusionRecipe(firstPlantId: "fume_shroom", secondPlantId: "snow_pea", resultPlantId: "ice_fume_shroom"),
        FusionRecipe(firstPlantId: "fume_shroom", secondPlantId: "jalapeno", resultPlantId: "flame_fume_shroom", cooldownRefundRatio: 0.35, onFusionBurst: .jalapenoLaneFire),
        FusionRecipe(firstPlantId: "fume_shroom", secondPlantId: "torchwood", resultPlantId: "flame_fume_shroom"),
        FusionRecipe(firstPlantId: "fume_shroom", secondPlantId: "hypno_shroom", resultPlantId: "hypno_fume_shroom"),
        FusionRecipe(firstPlantId: "fume_shroom", secondPlantId: "doom_shroom", resultPlantId: "doom_fume_shroom", cooldownRefundRatio: 0.35, onFusionBurst: .doomBlast5x5),
        FusionRecipe(firstPlantId: "ice_fume_shroom", secondPlantId: "doom_fume_shroom", resultPlantId: "ultimate_oblivion_shroom", requiresUltimateUnlock: true, onFusionBurst: .doomBlast5x5),
        FusionRecipe(firstPlantId: "ice_fume_shroom", secondPlantId: "doom_shroom", resultPlantId: "ultimate_oblivion_shroom", bidirectional: false, requiresUltimateUnlock: true, cooldownRefundRatio: 0.35, onFusionBurst: .doomBlast5x5),
        FusionRecipe(firstPlantId: "hypno_shroom", secondPlantId: "hypno_shroom", resultPlantId: "empress_hypno"),

        FusionRecipe(firstPlantId: "puff_shroom", secondPlantId: "gatling_pea", resultPlantId: "gatling_puff"),
        FusionRecipe(firstPlantId: "puff_shroom", secondPlantId: "ice_shroom", resultPlantId: "icicle_puff", cooldownRefundRatio: 0.35, onFusionBurst: .iceFreezeScreen),
        FusionRecipe(firstPlantId: "gatling_pea", secondPlantId: "snow_pea", resultPlantId: "snow_gatling"),
        FusionRecipe(firstPlantId: "gatling_pea", secondPlantId: "ice_shroom", resultPlantId: "snow_gatling", cooldownRefundRatio: 0.35, onFusionBurst: .iceFreezeScreen),
        FusionRecipe(firstPlantId: "gatling_puff", secondPlantId: "ice_shroom", resultPlantId: "ultimate_icicle_gatling", requiresUltimateUnlock: true, cooldownRefundRatio: 0.35, onFusionBurst: .iceFreezeScreen),
        FusionRecipe(firstPlantId: "icicle_puff", secondPlantId: "gatling_pea", resultPlantId: "ultimate_icicle_gatling", requiresUltimateUnlock: true),
        FusionRecipe(firstPlantId: "snow_gatling", secondPlantId: "puff_shroom", resultPlantId: "ultimate_icicle_gatling", requiresUltimateUnlock: true),
        FusionRecipe(firstPlantId: "ultimate_icicle_gatling", secondPlantId: "sunflower", resultPlantId: "ultimate_solar_gatling", bidirectional: false, requiresUltimateUnlock: true, onFusionBurst: .sunShower),
        FusionRecipe(firstPlantId: "ultimate_icicle_gatling", secondPlantId: "helios_cabbage", resultPlantId: "ultimate_solar_gatling", requiresUltimateUnlock: true, onFusionBurst: .sunShower),
        FusionRecipe(firstPlantId: "ultimate_solar_gatling", secondPlantId: "ice_shroom", resultPlantId: "ultimate_icicle_gatling", bidirectional: false, requiresUltimateUnlock: true, onFusionBurst: .iceFreezeScreen),
        FusionRecipe(firstPlantId: "gatling_pea", secondPlantId: "doom_shroom", resultPlantId: "ultimate_doom_gatling", requiresUltimateUnlock: true, cooldownRefundRatio: 0.35, onFusionBurst: .doomBlast5x5),

        // --- Iron Bucket & Football Helmet Metal Fusion Family ---
        FusionRecipe(firstPlantId: "wall_nut", secondPlantId: "iron_bucket", resultPlantId: "bucket_nut"),
        FusionRecipe(firstPlantId: "peashooter", secondPlantId: "iron_bucket", resultPlantId: "bucket_pea"),
        FusionRecipe(firstPlantId: "fume_shroom", secondPlantId: "iron_bucket", resultPlantId: "bucket_fume"),
        FusionRecipe(firstPlantId: "doom_shroom", secondPlantId: "iron_bucket", resultPlantId: "iron_doom_shroom", onFusionBurst: .doomBlast5x5),
        FusionRecipe(firstPlantId: "bucket_fume", secondPlantId: "doom_shroom", resultPlantId: "iron_doom_shroom", onFusionBurst: .doomBlast5x5),
        FusionRecipe(firstPlantId: "tall_nut", secondPlantId: "football_helmet", resultPlantId: "football_tall_nut"),
        FusionRecipe(firstPlantId: "bucket_nut", secondPlantId: "football_helmet", resultPlantId: "football_tall_nut"),
        FusionRecipe(firstPlantId: "gatling_pea", secondPlantId: "football_helmet", resultPlantId: "football_gatling"),
        FusionRecipe(firstPlantId: "bucket_pea", secondPlantId: "football_helmet", resultPlantId: "football_gatling"),

        // --- Protective Pumpkin Shell Family ---
        FusionRecipe(firstPlantId: "pumpkin", secondPlantId: "iron_bucket", resultPlantId: "steel_pumpkin", bidirectional: false),
        FusionRecipe(firstPlantId: "pumpkin", secondPlantId: "plantern", resultPlantId: "laser_pumpkin", bidirectional: false),
        FusionRecipe(firstPlantId: "pumpkin", secondPlantId: "magnet_shroom", resultPlantId: "laser_pumpkin", bidirectional: false),
        FusionRecipe(firstPlantId: "laser_pumpkin", secondPlantId: "steel_pumpkin", resultPlantId: "ultimate_mecha_pumpkin", requiresUltimateUnlock: true),


        // --- Aquatic Cattail Family ---
        FusionRecipe(firstPlantId: "cattail", secondPlantId: "tangle_kelp", resultPlantId: "kelp_cattail"),
        FusionRecipe(firstPlantId: "cattail", secondPlantId: "ice_shroom", resultPlantId: "ice_cattail", cooldownRefundRatio: 0.35, onFusionBurst: .iceFreezeScreen),
        FusionRecipe(firstPlantId: "cattail", secondPlantId: "jalapeno", resultPlantId: "fire_cattail", cooldownRefundRatio: 0.35, onFusionBurst: .jalapenoLaneFire),

        // --- Torchwood Amplifier Family ---
        FusionRecipe(firstPlantId: "torchwood", secondPlantId: "jalapeno", resultPlantId: "blazing_torchwood", cooldownRefundRatio: 0.35, onFusionBurst: .jalapenoLaneFire),
        FusionRecipe(firstPlantId: "torchwood", secondPlantId: "cherry_bomb", resultPlantId: "cherry_torchwood", cooldownRefundRatio: 0.35, onFusionBurst: .cherryBlast3x3),
        FusionRecipe(firstPlantId: "torchwood", secondPlantId: "squash", resultPlantId: "squash_torchwood"),
        FusionRecipe(firstPlantId: "blazing_torchwood", secondPlantId: "squash", resultPlantId: "squash_torchwood"),

        // --- Spikeweed, Spikerock & Ultimate Spikesidian Family ---
        FusionRecipe(firstPlantId: "spikeweed", secondPlantId: "spikeweed", resultPlantId: "spikerock"),
        FusionRecipe(firstPlantId: "spikerock", secondPlantId: "ice_shroom", resultPlantId: "ice_spikerock", cooldownRefundRatio: 0.35, onFusionBurst: .iceFreezeScreen),
        FusionRecipe(firstPlantId: "spikerock", secondPlantId: "jalapeno", resultPlantId: "flame_spikerock", cooldownRefundRatio: 0.35, onFusionBurst: .jalapenoLaneFire),
        FusionRecipe(firstPlantId: "spikerock", secondPlantId: "iron_bucket", resultPlantId: "steel_spikerock"),
        FusionRecipe(firstPlantId: "ice_spikerock", secondPlantId: "flame_spikerock", resultPlantId: "ultimate_spikesidian", requiresUltimateUnlock: true, onFusionBurst: .jalapenoLaneFire),
        FusionRecipe(firstPlantId: "ice_spikerock", secondPlantId: "jalapeno", resultPlantId: "ultimate_spikesidian", bidirectional: false, requiresUltimateUnlock: true, cooldownRefundRatio: 0.35, onFusionBurst: .jalapenoLaneFire),
        FusionRecipe(firstPlantId: "flame_spikerock", secondPlantId: "ice_shroom", resultPlantId: "ultimate_spikesidian", bidirectional: false, requiresUltimateUnlock: true, cooldownRefundRatio: 0.35, onFusionBurst: .iceFreezeScreen),
        FusionRecipe(firstPlantId: "steel_spikerock", secondPlantId: "doom_shroom", resultPlantId: "ultimate_spikesidian", bidirectional: false, requiresUltimateUnlock: true, cooldownRefundRatio: 0.35, onFusionBurst: .doomBlast5x5),

        // --- Roof Lobbed, Cob-livion Cannon & Selene Cabbage Family ---
        FusionRecipe(firstPlantId: "cabbage_pult", secondPlantId: "sunflower", resultPlantId: "solar_cabbage"),
        FusionRecipe(firstPlantId: "cabbage_pult", secondPlantId: "marigold", resultPlantId: "gold_cabbage"),
        FusionRecipe(firstPlantId: "solar_cabbage", secondPlantId: "gold_cabbage", resultPlantId: "helios_cabbage", onFusionBurst: .sunShower),

        FusionRecipe(firstPlantId: "helios_cabbage", secondPlantId: "plantern", resultPlantId: "ultimate_selene_cabbage", requiresUltimateUnlock: true, onFusionBurst: .sunShower),

        FusionRecipe(firstPlantId: "melon_pult", secondPlantId: "ice_shroom", resultPlantId: "winter_melon", cooldownRefundRatio: 0.35, onFusionBurst: .iceFreezeScreen),
        FusionRecipe(firstPlantId: "melon_pult", secondPlantId: "jalapeno", resultPlantId: "fire_melon", cooldownRefundRatio: 0.35, onFusionBurst: .jalapenoLaneFire),
        FusionRecipe(firstPlantId: "kernel_pult", secondPlantId: "kernel_pult", resultPlantId: "cob_cannon"),
        FusionRecipe(firstPlantId: "cob_cannon", secondPlantId: "ice_shroom", resultPlantId: "cryo_cob_cannon", cooldownRefundRatio: 0.35, onFusionBurst: .iceFreezeScreen),
        FusionRecipe(firstPlantId: "cob_cannon", secondPlantId: "doom_shroom", resultPlantId: "doom_cob_cannon", cooldownRefundRatio: 0.35, onFusionBurst: .doomBlast5x5),
        FusionRecipe(firstPlantId: "cryo_cob_cannon", secondPlantId: "doom_cob_cannon", resultPlantId: "ultimate_coblivion_cannon", requiresUltimateUnlock: true, onFusionBurst: .doomBlast5x5),
        FusionRecipe(firstPlantId: "cryo_cob_cannon", secondPlantId: "doom_shroom", resultPlantId: "ultimate_coblivion_cannon", bidirectional: false, requiresUltimateUnlock: true, cooldownRefundRatio: 0.35, onFusionBurst: .doomBlast5x5),
        FusionRecipe(firstPlantId: "doom_cob_cannon", secondPlantId: "ice_shroom", resultPlantId: "ultimate_coblivion_cannon", bidirectional: false, requiresUltimateUnlock: true, cooldownRefundRatio: 0.35, onFusionBurst: .iceFreezeScreen),

        // --- Emerald / Ruby Leaf & Magnetar Starfruit Family ---
        FusionRecipe(firstPlantId: "umbrella_leaf", secondPlantId: "marigold", resultPlantId: "gold_leaf"),
        FusionRecipe(firstPlantId: "gold_leaf", secondPlantId: "blover", resultPlantId: "ultimate_emerald_leaf", requiresUltimateUnlock: true),
        FusionRecipe(firstPlantId: "gold_leaf", secondPlantId: "cherry_bomb", resultPlantId: "ultimate_ruby_leaf", requiresUltimateUnlock: true, cooldownRefundRatio: 0.35, onFusionBurst: .cherryBlast3x3),
        FusionRecipe(firstPlantId: "ultimate_emerald_leaf", secondPlantId: "cherry_bomb", resultPlantId: "ultimate_ruby_leaf", bidirectional: false, requiresUltimateUnlock: true, onFusionBurst: .cherryBlast3x3),
        FusionRecipe(firstPlantId: "ultimate_ruby_leaf", secondPlantId: "blover", resultPlantId: "ultimate_emerald_leaf", bidirectional: false, requiresUltimateUnlock: true),

        FusionRecipe(firstPlantId: "starfruit", secondPlantId: "magnet_shroom", resultPlantId: "magnet_starfruit"),
        FusionRecipe(firstPlantId: "starfruit", secondPlantId: "plantern", resultPlantId: "lumos_starfruit"),
        FusionRecipe(firstPlantId: "magnet_starfruit", secondPlantId: "lumos_starfruit", resultPlantId: "ultimate_magnetar", requiresUltimateUnlock: true),
        FusionRecipe(firstPlantId: "magnet_starfruit", secondPlantId: "plantern", resultPlantId: "ultimate_magnetar", bidirectional: false, requiresUltimateUnlock: true)
    ]

    public static let uniqueFusionResultIds: Set<String> = {
        var set = Set<String>()
        for r in allRecipes {
            if let sp = PlantCatalog.spec(r.resultPlantId), sp.tier != .base {
                set.insert(r.resultPlantId)
            }
        }
        return set
    }()

    public static func resolvePair(existingPlantId: String, incomingPlantId: String, allowUltimates: Bool) -> FusionResolution? {
        for r in allRecipes {
            if r.requiresUltimateUnlock && !allowUltimates {
                continue
            }
            let direct = (r.firstPlantId == existingPlantId && r.secondPlantId == incomingPlantId)
            let reverse = r.bidirectional && (r.secondPlantId == existingPlantId && r.firstPlantId == incomingPlantId)
            if direct || reverse, let resSpec = PlantCatalog.spec(r.resultPlantId) {
                return FusionResolution(recipe: r, resultSpec: resSpec)
            }
        }
        return nil
    }

    public static func parentRecipes(for plantId: String) -> [FusionRecipe] {
        allRecipes.filter { $0.resultPlantId == plantId && $0.firstPlantId != plantId && $0.secondPlantId != plantId }
    }

    public static func childRecipes(for plantId: String) -> [FusionRecipe] {
        allRecipes.filter { ($0.firstPlantId == plantId || $0.secondPlantId == plantId) && $0.resultPlantId != plantId }
    }
}
