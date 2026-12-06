import Foundation

public struct RecipeTreeNode: Identifiable, Codable, Sendable {
    public let id: String
    public let plantId: String
    public let nameCN: String
    public let tier: FusionTier
    public let formulaLabel: String?
    public let parents: [RecipeTreeNode]

    public init(plantId: String, nameCN: String, tier: FusionTier, formulaLabel: String? = nil, parents: [RecipeTreeNode] = []) {
        self.id = "\(plantId)-\(formulaLabel ?? "root")"
        self.plantId = plantId
        self.nameCN = nameCN
        self.tier = tier
        self.formulaLabel = formulaLabel
        self.parents = parents
    }
}

public struct PlantEvolutionSummary: Codable, Sendable {
    public let targetPlant: PlantSpec
    public let upstreamTree: RecipeTreeNode
    public let directRecipesIntoTarget: [FusionRecipe]
    public let downstreamRecipesFromTarget: [FusionRecipe]
}

public enum FusionRegistry {
    public static let allRecipes: [FusionRecipe] = [
        FusionRecipe(firstId: "peashooter", secondId: "sunflower", resultId: "pea_sunflower", bidirectional: true),
        FusionRecipe(firstId: "sunflower", secondId: "sunflower", resultId: "twin_sunflower", bidirectional: true),
        FusionRecipe(firstId: "sun_shroom", secondId: "sunflower", resultId: "twin_sunflower", bidirectional: true),
        FusionRecipe(firstId: "peashooter", secondId: "peashooter", resultId: "repeater", bidirectional: true),
        FusionRecipe(firstId: "repeater", secondId: "peashooter", resultId: "gatling_pea", bidirectional: true),
        FusionRecipe(firstId: "repeater", secondId: "repeater", resultId: "gatling_pea", bidirectional: true),
        FusionRecipe(firstId: "peashooter", secondId: "ice_shroom", resultId: "snow_pea", bidirectional: true, onFusionBurst: .iceScreenFreeze),

        FusionRecipe(firstId: "peashooter", secondId: "cherry_bomb", resultId: "cherry_shooter", bidirectional: true, onFusionBurst: .cherryBlast3x3),
        FusionRecipe(firstId: "cherry_shooter", secondId: "cherry_bomb", resultId: "super_cherry_shooter", bidirectional: true, onFusionBurst: .cherryBlast3x3),
        FusionRecipe(firstId: "gatling_pea", secondId: "cherry_bomb", resultId: "cherry_gatling", bidirectional: true, onFusionBurst: .cherryBlast3x3),
        FusionRecipe(firstId: "cherry_shooter", secondId: "repeater", resultId: "cherry_gatling", bidirectional: true),
        FusionRecipe(firstId: "super_cherry_shooter", secondId: "cherry_gatling", resultId: "ultimate_cherry_gatling", bidirectional: true, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "cherry_gatling", secondId: "cherry_bomb", resultId: "ultimate_cherry_gatling", bidirectional: false, onFusionBurst: .ultimateAscension, requiresOdyssey: true),

        FusionRecipe(firstId: "wall_nut", secondId: "wall_nut", resultId: "tall_nut", bidirectional: true),
        FusionRecipe(firstId: "wall_nut", secondId: "sunflower", resultId: "sun_nut", bidirectional: true),
        FusionRecipe(firstId: "wall_nut", secondId: "cherry_bomb", resultId: "cherry_nut", bidirectional: true, onFusionBurst: .cherryBlast3x3),
        FusionRecipe(firstId: "wall_nut", secondId: "potato_mine", resultId: "potato_nut", bidirectional: true),
        FusionRecipe(firstId: "wall_nut", secondId: "ice_shroom", resultId: "ice_nut", bidirectional: true, onFusionBurst: .iceScreenFreeze),
        FusionRecipe(firstId: "wall_nut", secondId: "snow_pea", resultId: "ice_nut", bidirectional: true),
        FusionRecipe(firstId: "wall_nut", secondId: "chomper", resultId: "chomp_nut", bidirectional: true),
        FusionRecipe(firstId: "wall_nut", secondId: "hypno_shroom", resultId: "hypno_nut", bidirectional: true),
        FusionRecipe(firstId: "tall_nut", secondId: "ice_shroom", resultId: "glacier_tall_nut", bidirectional: true, onFusionBurst: .iceScreenFreeze),
        FusionRecipe(firstId: "ice_nut", secondId: "tall_nut", resultId: "glacier_tall_nut", bidirectional: true),
        FusionRecipe(firstId: "tall_nut", secondId: "jalapeno", resultId: "flame_tall_nut", bidirectional: true, onFusionBurst: .jalapenoRowFire),
        FusionRecipe(firstId: "glacier_tall_nut", secondId: "flame_tall_nut", resultId: "ultimate_obsidian_tall_nut", bidirectional: true, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "glacier_tall_nut", secondId: "jalapeno", resultId: "ultimate_obsidian_tall_nut", bidirectional: false, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "flame_tall_nut", secondId: "ice_shroom", resultId: "ultimate_obsidian_tall_nut", bidirectional: false, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "ultimate_obsidian_tall_nut", secondId: "potato_mine", resultId: "ultimate_obsidian_mine_nut", bidirectional: false, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "ultimate_obsidian_mine_nut", secondId: "tall_nut", resultId: "ultimate_obsidian_tall_nut", bidirectional: false, onFusionBurst: .ultimateAscension, requiresOdyssey: true),

        FusionRecipe(firstId: "sunflower", secondId: "cherry_bomb", resultId: "sun_bomb", bidirectional: true, onFusionBurst: .sunShower),
        FusionRecipe(firstId: "sunflower", secondId: "potato_mine", resultId: "sun_mine", bidirectional: true, onFusionBurst: .sunShower),
        FusionRecipe(firstId: "sun_shroom", secondId: "potato_mine", resultId: "sun_mine", bidirectional: true),

        FusionRecipe(firstId: "chomper", secondId: "cherry_bomb", resultId: "cherry_chomper", bidirectional: true, onFusionBurst: .cherryBlast3x3),
        FusionRecipe(firstId: "chomper", secondId: "sunflower", resultId: "sun_chomper", bidirectional: true),
        FusionRecipe(firstId: "chomp_nut", secondId: "chomper", resultId: "chompzilla", bidirectional: true),
        FusionRecipe(firstId: "chomp_nut", secondId: "peashooter", resultId: "chompzilla", bidirectional: true),
        FusionRecipe(firstId: "chompzilla", secondId: "cherry_chomper", resultId: "ultimate_cherrizilla", bidirectional: true, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "chomp_nut", secondId: "cherry_chomper", resultId: "ultimate_cherrizilla", bidirectional: true, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "chompzilla", secondId: "cherry_bomb", resultId: "ultimate_cherrizilla", bidirectional: false, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "ultimate_cherrizilla", secondId: "garlic", resultId: "ultimate_garzilla", bidirectional: false, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "ultimate_garzilla", secondId: "cherry_bomb", resultId: "ultimate_cherrizilla", bidirectional: false, onFusionBurst: .cherryBlast3x3, requiresOdyssey: true),

        FusionRecipe(firstId: "fume_shroom", secondId: "ice_shroom", resultId: "ice_fume_shroom", bidirectional: true, onFusionBurst: .iceScreenFreeze),
        FusionRecipe(firstId: "fume_shroom", secondId: "snow_pea", resultId: "ice_fume_shroom", bidirectional: true),
        FusionRecipe(firstId: "fume_shroom", secondId: "jalapeno", resultId: "flame_fume_shroom", bidirectional: true, onFusionBurst: .jalapenoRowFire),
        FusionRecipe(firstId: "fume_shroom", secondId: "torchwood", resultId: "flame_fume_shroom", bidirectional: true),
        FusionRecipe(firstId: "fume_shroom", secondId: "hypno_shroom", resultId: "hypno_fume_shroom", bidirectional: true),
        FusionRecipe(firstId: "fume_shroom", secondId: "doom_shroom", resultId: "doom_fume_shroom", bidirectional: true, onFusionBurst: .doomBlast5x5),
        FusionRecipe(firstId: "ice_fume_shroom", secondId: "doom_fume_shroom", resultId: "ultimate_oblivion_shroom", bidirectional: true, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "ice_fume_shroom", secondId: "doom_shroom", resultId: "ultimate_oblivion_shroom", bidirectional: false, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "hypno_shroom", secondId: "hypno_shroom", resultId: "empress_hypno", bidirectional: true),
        FusionRecipe(firstId: "puff_shroom", secondId: "gatling_pea", resultId: "gatling_puff", bidirectional: true),
        FusionRecipe(firstId: "puff_shroom", secondId: "ice_shroom", resultId: "icicle_puff", bidirectional: true, onFusionBurst: .iceScreenFreeze),
        FusionRecipe(firstId: "gatling_pea", secondId: "snow_pea", resultId: "snow_gatling", bidirectional: true),
        FusionRecipe(firstId: "gatling_pea", secondId: "ice_shroom", resultId: "snow_gatling", bidirectional: true, onFusionBurst: .iceScreenFreeze),
        FusionRecipe(firstId: "gatling_puff", secondId: "ice_shroom", resultId: "ultimate_icicle_gatling", bidirectional: true, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "icicle_puff", secondId: "gatling_pea", resultId: "ultimate_icicle_gatling", bidirectional: true, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "snow_gatling", secondId: "puff_shroom", resultId: "ultimate_icicle_gatling", bidirectional: true, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "ultimate_icicle_gatling", secondId: "sunflower", resultId: "ultimate_solar_gatling", bidirectional: false, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "ultimate_icicle_gatling", secondId: "helios_cabbage", resultId: "ultimate_solar_gatling", bidirectional: true, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "ultimate_solar_gatling", secondId: "ice_shroom", resultId: "ultimate_icicle_gatling", bidirectional: false, onFusionBurst: .iceScreenFreeze, requiresOdyssey: true),
        FusionRecipe(firstId: "gatling_pea", secondId: "doom_shroom", resultId: "ultimate_doom_gatling", bidirectional: true, onFusionBurst: .doomBlast5x5, requiresOdyssey: true),

        FusionRecipe(firstId: "wall_nut", secondId: "iron_bucket", resultId: "bucket_nut", bidirectional: true),
        FusionRecipe(firstId: "peashooter", secondId: "iron_bucket", resultId: "bucket_pea", bidirectional: true),
        FusionRecipe(firstId: "fume_shroom", secondId: "iron_bucket", resultId: "bucket_fume", bidirectional: true),
        FusionRecipe(firstId: "iron_bucket", secondId: "doom_shroom", resultId: "iron_doom_shroom", bidirectional: true, onFusionBurst: .doomBlast5x5),
        FusionRecipe(firstId: "bucket_fume", secondId: "doom_shroom", resultId: "iron_doom_shroom", bidirectional: true, onFusionBurst: .doomBlast5x5),
        FusionRecipe(firstId: "tall_nut", secondId: "football_helmet", resultId: "football_tall_nut", bidirectional: true),
        FusionRecipe(firstId: "bucket_nut", secondId: "football_helmet", resultId: "football_tall_nut", bidirectional: true),
        FusionRecipe(firstId: "gatling_pea", secondId: "football_helmet", resultId: "football_gatling", bidirectional: true),
        FusionRecipe(firstId: "bucket_pea", secondId: "football_helmet", resultId: "football_gatling", bidirectional: true),

        FusionRecipe(firstId: "pumpkin", secondId: "iron_bucket", resultId: "steel_pumpkin", bidirectional: false, targetLayer: .pumpkinShell),
        FusionRecipe(firstId: "pumpkin", secondId: "plantern", resultId: "laser_pumpkin", bidirectional: false, targetLayer: .pumpkinShell),
        FusionRecipe(firstId: "pumpkin", secondId: "magnet_shroom", resultId: "laser_pumpkin", bidirectional: false, targetLayer: .pumpkinShell),
        FusionRecipe(firstId: "laser_pumpkin", secondId: "steel_pumpkin", resultId: "ultimate_mecha_pumpkin", bidirectional: true, targetLayer: .pumpkinShell, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "laser_pumpkin", secondId: "iron_bucket", resultId: "ultimate_mecha_pumpkin", bidirectional: false, targetLayer: .pumpkinShell, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "steel_pumpkin", secondId: "plantern", resultId: "ultimate_mecha_pumpkin", bidirectional: false, targetLayer: .pumpkinShell, onFusionBurst: .ultimateAscension, requiresOdyssey: true),

        FusionRecipe(firstId: "lily_pad", secondId: "cattail", resultId: "cattail", bidirectional: false, targetLayer: .carrierUpgrade),
        FusionRecipe(firstId: "cattail", secondId: "tangle_kelp", resultId: "kelp_cattail", bidirectional: true),
        FusionRecipe(firstId: "cattail", secondId: "ice_shroom", resultId: "ice_cattail", bidirectional: true, onFusionBurst: .iceScreenFreeze),
        FusionRecipe(firstId: "cattail", secondId: "jalapeno", resultId: "fire_cattail", bidirectional: true, onFusionBurst: .jalapenoRowFire),

        FusionRecipe(firstId: "torchwood", secondId: "jalapeno", resultId: "blazing_torchwood", bidirectional: true, onFusionBurst: .jalapenoRowFire),
        FusionRecipe(firstId: "torchwood", secondId: "cherry_bomb", resultId: "cherry_torchwood", bidirectional: true, onFusionBurst: .cherryBlast3x3),
        FusionRecipe(firstId: "torchwood", secondId: "squash", resultId: "squash_torchwood", bidirectional: true),
        FusionRecipe(firstId: "blazing_torchwood", secondId: "squash", resultId: "squash_torchwood", bidirectional: true),

        FusionRecipe(firstId: "spikeweed", secondId: "spikeweed", resultId: "spikerock", bidirectional: true),
        FusionRecipe(firstId: "spikerock", secondId: "ice_shroom", resultId: "ice_spikerock", bidirectional: true, onFusionBurst: .iceScreenFreeze),
        FusionRecipe(firstId: "spikerock", secondId: "jalapeno", resultId: "flame_spikerock", bidirectional: true, onFusionBurst: .jalapenoRowFire),
        FusionRecipe(firstId: "spikerock", secondId: "iron_bucket", resultId: "steel_spikerock", bidirectional: true),
        FusionRecipe(firstId: "ice_spikerock", secondId: "flame_spikerock", resultId: "ultimate_spikesidian", bidirectional: true, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "ice_spikerock", secondId: "jalapeno", resultId: "ultimate_spikesidian", bidirectional: false, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "flame_spikerock", secondId: "ice_shroom", resultId: "ultimate_spikesidian", bidirectional: false, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "steel_spikerock", secondId: "doom_shroom", resultId: "ultimate_spikesidian", bidirectional: false, onFusionBurst: .ultimateAscension, requiresOdyssey: true),

        FusionRecipe(firstId: "cabbage_pult", secondId: "sunflower", resultId: "solar_cabbage", bidirectional: true),
        FusionRecipe(firstId: "cabbage_pult", secondId: "marigold", resultId: "gold_cabbage", bidirectional: true),
        FusionRecipe(firstId: "solar_cabbage", secondId: "gold_cabbage", resultId: "helios_cabbage", bidirectional: true, onFusionBurst: .sunShower),
        FusionRecipe(firstId: "solar_cabbage", secondId: "marigold", resultId: "helios_cabbage", bidirectional: false, onFusionBurst: .sunShower),
        FusionRecipe(firstId: "gold_cabbage", secondId: "sunflower", resultId: "helios_cabbage", bidirectional: false, onFusionBurst: .sunShower),
        FusionRecipe(firstId: "helios_cabbage", secondId: "plantern", resultId: "ultimate_selene_cabbage", bidirectional: true, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "melon_pult", secondId: "ice_shroom", resultId: "winter_melon", bidirectional: true, onFusionBurst: .iceScreenFreeze),
        FusionRecipe(firstId: "melon_pult", secondId: "jalapeno", resultId: "fire_melon", bidirectional: true, onFusionBurst: .jalapenoRowFire),
        FusionRecipe(firstId: "kernel_pult", secondId: "kernel_pult", resultId: "cob_cannon", bidirectional: true),
        FusionRecipe(firstId: "cob_cannon", secondId: "ice_shroom", resultId: "cryo_cob_cannon", bidirectional: true, onFusionBurst: .iceScreenFreeze),
        FusionRecipe(firstId: "cob_cannon", secondId: "doom_shroom", resultId: "doom_cob_cannon", bidirectional: true, onFusionBurst: .doomBlast5x5),
        FusionRecipe(firstId: "cryo_cob_cannon", secondId: "doom_cob_cannon", resultId: "ultimate_coblivion_cannon", bidirectional: true, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "cryo_cob_cannon", secondId: "doom_shroom", resultId: "ultimate_coblivion_cannon", bidirectional: false, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "doom_cob_cannon", secondId: "ice_shroom", resultId: "ultimate_coblivion_cannon", bidirectional: false, onFusionBurst: .ultimateAscension, requiresOdyssey: true),

        FusionRecipe(firstId: "umbrella_leaf", secondId: "marigold", resultId: "gold_leaf", bidirectional: true),
        FusionRecipe(firstId: "gold_leaf", secondId: "blover", resultId: "ultimate_emerald_leaf", bidirectional: true, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "gold_leaf", secondId: "cherry_bomb", resultId: "ultimate_ruby_leaf", bidirectional: true, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "ultimate_emerald_leaf", secondId: "cherry_bomb", resultId: "ultimate_ruby_leaf", bidirectional: false, onFusionBurst: .cherryBlast3x3, requiresOdyssey: true),
        FusionRecipe(firstId: "ultimate_ruby_leaf", secondId: "blover", resultId: "ultimate_emerald_leaf", bidirectional: false, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "starfruit", secondId: "magnet_shroom", resultId: "magnet_starfruit", bidirectional: true),
        FusionRecipe(firstId: "starfruit", secondId: "plantern", resultId: "lumos_starfruit", bidirectional: true),
        FusionRecipe(firstId: "magnet_starfruit", secondId: "lumos_starfruit", resultId: "ultimate_magnetar", bidirectional: true, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "magnet_starfruit", secondId: "plantern", resultId: "ultimate_magnetar", bidirectional: false, onFusionBurst: .ultimateAscension, requiresOdyssey: true),
        FusionRecipe(firstId: "lumos_starfruit", secondId: "magnet_shroom", resultId: "ultimate_magnetar", bidirectional: false, onFusionBurst: .ultimateAscension, requiresOdyssey: true)
    ]

    public static func findRecipe(
        existingId: String,
        catalystId: String,
        allowOdysseyRecipes: Bool
    ) -> FusionRecipe? {
        for r in allRecipes {
            if r.requiresOdyssey && !allowOdysseyRecipes {
                continue
            }
            let directMatch = (r.firstId == existingId && r.secondId == catalystId)
            let reverseMatch = r.bidirectional && (r.secondId == existingId && r.firstId == catalystId)
            if directMatch || reverseMatch {
                return r
            }
        }
        return nil
    }

    public static func recipesProducing(_ plantId: String) -> [FusionRecipe] {
        allRecipes.filter { $0.resultId == plantId }
    }

    public static func recipesUsing(_ plantId: String) -> [FusionRecipe] {
        allRecipes.filter { ($0.firstId == plantId || $0.secondId == plantId) && $0.resultId != plantId }
    }

    public static func buildEvolutionSummary(for plantId: String, depthLimit: Int = 4) -> PlantEvolutionSummary? {
        guard let spec = PlantCatalog.byId[plantId] else { return nil }
        var visited = Set<String>()

        func makeNode(_ pid: String, depth: Int) -> RecipeTreeNode {
            let pSpec = PlantCatalog.byId[pid]
            let pName = pSpec?.nameCN ?? pid
            let pTier = pSpec?.tier ?? .base
            if depth >= depthLimit || visited.contains(pid) {
                return RecipeTreeNode(plantId: pid, nameCN: pName, tier: pTier)
            }
            let incoming = recipesProducing(pid).filter { $0.firstId != pid && $0.secondId != pid }
            guard let primary = incoming.first else {
                return RecipeTreeNode(plantId: pid, nameCN: pName, tier: pTier)
            }
            visited.insert(pid)
            let left = makeNode(primary.firstId, depth: depth + 1)
            let right = makeNode(primary.secondId, depth: depth + 1)
            visited.remove(pid)
            let f1 = PlantCatalog.byId[primary.firstId]?.nameCN ?? primary.firstId
            let f2 = PlantCatalog.byId[primary.secondId]?.nameCN ?? primary.secondId
            return RecipeTreeNode(
                plantId: pid,
                nameCN: pName,
                tier: pTier,
                formulaLabel: "\(f1) + \(f2)",
                parents: [left, right]
            )
        }

        return PlantEvolutionSummary(
            targetPlant: spec,
            upstreamTree: makeNode(plantId, depth: 0),
            directRecipesIntoTarget: recipesProducing(plantId),
            downstreamRecipesFromTarget: recipesUsing(plantId)
        )
    }
}
