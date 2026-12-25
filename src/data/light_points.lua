local FIRE = { 1.00, 0.56, 0.20 }
local WARM = { 1.00, 0.68, 0.28 }
local CYAN = { 0.40, 0.95, 0.90 }
local PALE = { 0.62, 0.78, 1.00 }
local VIOLET = { 0.66, 0.32, 1.00 }
local GREEN = { 0.50, 1.00, 0.20 }
local LAVA = { 1.00, 0.42, 0.12 }
local ICE = { 0.35, 0.80, 1.00 }
local GOLD = { 1.00, 0.78, 0.38 }
local ROSE = { 1.00, 0.30, 0.55 }

return {
    landmark_rest = { { 0.47, 0.56, 4.4, 2.6, FIRE, 0.26, 0.12 } },
    highlands_landmark_rest = { { 0.49, 0.36, 4.4, 2.6, FIRE, 0.42, 0.38 } },
    abyss_landmark_rest = { { 0.47, 0.50, 4.4, 2.6, LAVA, 0.42, 0.38 } },
    frost_landmark_rest = { { 0.475, 0.52, 4.4, 2.6, FIRE, 0.42, 0.38 } },
    marsh_landmark_rest = { { 0.49, 0.45, 4.4, 2.6, FIRE, 0.42, 0.38 } },
    dusk_landmark_rest = { { 0.48, 0.45, 4.4, 2.6, FIRE, 0.42, 0.38 } },
    landmark_shop = { { 0.62, 0.72, 1.7, 2.6, WARM, 0.22 }, { 0.24, 0.63, 0.9, 1.6, WARM, 0.22 }, { 0.888, 0.625, 1.0, 1.7, WARM, 0.24 } },
    highlands_landmark_shop = { { 0.58, 0.62, 1.7, 2.6, WARM, 0.22 }, { 0.305, 0.62, 0.9, 1.6, WARM, 0.20 }, { 0.70, 0.33, 0.5, 1.0, WARM, 0.25 } },
    abyss_landmark_shop = { { 0.838, 0.78, 1.6, 2.6, FIRE, 0.22 }, { 0.265, 0.674, 0.9, 1.6, FIRE, 0.20 }, { 0.69, 0.687, 0.9, 1.6, FIRE, 0.20 } },
    frost_landmark_shop = { { 0.553, 0.70, 1.6, 2.2, WARM, 0.20 }, { 0.30, 0.68, 0.9, 1.4, WARM, 0.18 }, { 0.80, 0.75, 1.0, 1.5, WARM, 0.18 }, { 0.684, 0.41, 0.5, 1.0, WARM, 0.25 } },
    marsh_landmark_shop = { { 0.57, 0.62, 1.6, 2.4, WARM, 0.20 }, { 0.336, 0.467, 0.9, 1.6, GOLD, 0.20 }, { 0.434, 0.214, 0.5, 1.0, GOLD, 0.25 } },
    dusk_landmark_shop = { { 0.66, 0.84, 1.7, 2.4, WARM, 0.18 }, { 0.61, 0.36, 0.8, 1.5, GOLD, 0.24 } },
    landmark_event = { { 0.53, 0.53, 1.6, 2.4, CYAN, 0.22 }, { 0.36, 0.52, 0.6, 1.0, WARM, 0.20 } },
    highlands_landmark_event = { { 0.55, 0.60, 1.5, 2.2, PALE, 0.20 }, { 0.285, 0.58, 0.9, 1.4, PALE, 0.18 }, { 0.815, 0.58, 0.9, 1.4, PALE, 0.18 } },
    abyss_landmark_event = { { 0.302, 0.48, 1.5, 2.5, LAVA, 0.22 }, { 0.70, 0.60, 0.9, 1.5, WARM, 0.18 }, { 0.043, 0.495, 0.7, 1.3, WARM, 0.18 } },
    frost_landmark_event = { { 0.312, 0.462, 1.4, 2.0, WARM, 0.20 }, { 0.78, 0.46, 1.1, 1.6, PALE, 0.20 } },
    marsh_landmark_event = { { 0.225, 0.412, 1.6, 2.4, GREEN, 0.20 } },
    dusk_landmark_event = { { 0.51, 0.36, 1.5, 2.3, WARM, 0.20 }, { 0.07, 0.42, 0.8, 1.4, GOLD, 0.18 }, { 0.92, 0.41, 0.8, 1.4, GOLD, 0.18 } },
    landmark_elite = { { 0.49, 0.36, 1.2, 1.8, VIOLET, 0.24 }, { 0.44, 0.88, 1.2, 2.2, ROSE, 0.16 } },
    highlands_landmark_elite = { { 0.49, 0.41, 1.5, 2.2, VIOLET, 0.24 }, { 0.49, 0.13, 0.7, 1.2, VIOLET, 0.22 } },
    abyss_landmark_elite = { { 0.61, 0.90, 1.6, 2.6, LAVA, 0.18 }, { 0.56, 0.40, 0.9, 1.6, FIRE, 0.22 } },
    frost_landmark_elite = { { 0.42, 0.60, 1.7, 1.8, ICE, 0.26 } },
    marsh_landmark_elite = { { 0.50, 0.53, 1.8, 2.4, GREEN, 0.24 } },
    dusk_landmark_elite = { { 0.44, 0.50, 1.8, 2.2, GOLD, 0.24 } },
    landmark_miniboss = { { 0.68, 0.88, 3.0, 2.4, FIRE, 0.24 } },
    biome = { frost = 0.62, marsh = 0.85 },
    haloBiome = { frost = 0.45, dusk = 0.75 },
    castleFloor = { fields = 0.30, highlands = 0.17, abyss = 0.125, frost = 0.40, marsh = 0.26, dusk = 0.12, door = 0.7 },
    castleBiome = { frost = 0.35, marsh = 0.45 },
    castle = { radius = 0.60, power = 3.4, halo = 0.40, gate = { radius = 1.10, power = 3.4, halo = 0.26 } },
    sky = {
        fields = { x = 0.56, fy = 0.62, radius = 0.62, color = { 1.00, 0.62, 0.34 }, power = 0.30 },
        highlands = { x = 0.50, fy = 0.62, radius = 0.62, color = { 0.86, 0.60, 0.95 }, power = 0.26 },
        abyss = { fy = 0.50, radius = 0.60, color = { 1.00, 0.46, 0.20 }, power = 0.42, disc = 0.115, core = 0.75 },
        frost = { x = 0.50, fy = 0.55, radius = 0.70, color = { 0.80, 0.90, 1.00 }, power = 0.16 },
        marsh = { x = 0.50, fy = 0.72, radius = 0.72, color = { 0.80, 1.00, 0.55 }, power = 0.36 },
        dusk = { fy = 0.41, radius = 0.78, color = { 1.00, 0.60, 0.24 }, power = 0.46, disc = 0.235, core = 0.52 },
    },
    post = { radius = 2.2, minRadius = 110, power = 4.4, halo = 0.30, floor = 0.90, drop = 0.35, own = 0.62 },
}
