local M = {}

M.BIOME = {
    lightDay = { 1.00, 0.97, 0.94 },
    lightNight = { 0.84, 0.72, 0.82 },
    fog = { 0.62, 0.36, 0.42, 0.55 },
    grassA = { 0.17, 0.29, 0.12 },
    grassB = { 0.13, 0.235, 0.11 },
    cloud = { 1.00, 0.96, 0.96, 0.60 },
}
M.GRADE = {
    fog = { 0.50, 0.38, 0.52 }, fogDusk = { 0.56, 0.36, 0.34 },
    fogFar = 0.10, satFar = 0.95, contrastFar = 0.90, contrastFarDay = 0.98, groundFar = 0.90,
}

M.FOOT = { innerW = 1.6, innerExtra = 12, innerH = 1.15, outerW = 3.0, outerExtra = 10, outerH = 0.85 }
M.OCCLUSION = { baseCover = 0.13, tuftsMin = 4, tuftsMax = 7, tuftScale = { 0.85, 1.3 } }

M.POSTS = { highlands_brazier_0 = 0.741, abyss_brazier_0 = 0.711, abyss_torch_0 = 0.80, frost_lantern_0 = 0.723,
    marsh_lantern_0 = 0.735, dusk_lantern_0 = 0.67 }
M.ROAD_FAR = 0.18
M.ANIM_STATIC = {}
for i = 0, 5 do
    M.ANIM_STATIC["fields_tree_" .. i] = "arte nova sem quadros de folha; balanca so pelo vento ate gerar no PixelLab"
end
M.ARRIVE = { from = 0.80, to = 1.0, dome = 14, road = 0.62, posts = {} }
M.GRASS_VOL = {
    fields = { tip = { 1.22, 1.12, 0.84, 1.0 }, base = 0.32 },
    highlands = { tip = { 1.00, 1.08, 1.18, 1.0 }, base = 0.30 },
    abyss = { tip = { 1.25, 0.92, 0.76, 1.0 }, base = 0.34 },
    frost = { tip = { 1.04, 1.08, 1.16, 1.0 }, base = 0.26 },
    marsh = { tip = { 1.06, 1.14, 0.94, 1.0 }, base = 0.32 },
    dusk = { tip = { 1.16, 0.98, 1.10, 1.0 }, base = 0.32 },
}
M.FORK_RETURN_K = 0.15
M.CLOUD = { 1.00, 0.98, 0.97, 0.60 }
M.MIP_COVER = 0.34
M.POST_MIN_PX = 6
M.LAMP = {
    fields = { "lantern", 1.7, 1.00 }, highlands = { "brazier", 2.1, 0.95 }, abyss = { "torch", 1.5, 0.95 },
    frost = { "lantern", 3.4, 0.95 }, marsh = { "lantern", 1.5, 1.00 }, dusk = { "lantern", 2.3, 1.20 },
}
M.LEAF = { 9.0, 0.55, 0.22, 2.6 }
M.EMIT = { radiusK = 1.15, upK = 1.25, groundK = 0.45 }
M.FAR = {
    highlands = { fogFar = 0.14, satFar = 0.90, contrastFar = 0.88, contrastFarDay = 0.96, groundFar = 0.86 },
    abyss = { fogFar = 0.12, satFar = 0.95, contrastFar = 0.88, contrastFarDay = 0.96, groundFar = 0.86 },
    frost = { fogFar = 0.26, satFar = 0.80, contrastFar = 0.86, contrastFarDay = 0.95, groundFar = 0.86 },
    marsh = { fogFar = 0.18, satFar = 0.90, contrastFar = 0.86, contrastFarDay = 0.95, groundFar = 0.84 },
    dusk = { fogFar = 0.13, satFar = 0.95, contrastFar = 0.88, contrastFarDay = 0.96, groundFar = 0.86 },
}

M.SMOKE = {
    fields = { 0.74, 0.66, 0.74 }, highlands = { 0.66, 0.66, 0.86 }, abyss = { 0.60, 0.46, 0.45 },
    frost = { 0.50, 0.54, 0.68 }, marsh = { 0.70, 0.78, 0.64 }, dusk = { 0.78, 0.62, 0.64 },
}
function M.smoke(key, mx, my, hh, s, alpha, thin)
    local gs = _G.gameSettings
    local time = (gs and gs.reducedMotion) and 0 or require("src.ui.WorldRoad")._time
    local c = M.SMOKE[key:match("^(%a+)_landmark")] or M.SMOKE.fields
    local n = thin and 6 or 13
    local rise = hh * (thin and 0.62 or 0.78)
    local px = math.max(1, math.floor(s + 0.5))
    local r0, r1 = hh * (thin and 0.012 or 0.030), hh * (thin and 0.045 or 0.125)
    local top = (thin and 0.18 or 0.62) * alpha
    local lg = love.graphics
    for k = 0, n - 1 do
        local u = time * (thin and 0.16 or 0.11) + k / n
        local p = u % 1
        local id = math.floor(u) * 7 + k
        local h = (math.sin(id * 12.9898) * 43758.5453) % 1
        local a = top * math.min(1, p * 9) * (1 - p) ^ 1.25
        if a > 0.012 then
            local bend = p * p * hh * 0.30 + math.sin(time * 0.7 + p * 5.2) * hh * 0.022 * p
            local x = mx + bend + (h - 0.5) * hh * 0.05 * p
            local y = my - rise * p
            local r = r0 + (r1 - r0) * p ^ 0.7 * (0.75 + 0.5 * h)
            local warm = (1 - p) * (1 - p) * 0.22
            for j = 0, 1 do
                local o = j == 0 and 1 or 0.62
                local l = j == 0 and 0.88 or 1.10
                lg.setColor(math.min(1, c[1] * l + warm), math.min(1, c[2] * l + warm * 0.55), math.min(1, c[3] * l), a * (j == 0 and 1 or 0.6))
                local rr = r * o
                local ox, oy = x - j * r * 0.22, y - j * r * 0.22
                local rows = math.max(1, math.floor(rr * 2 / px + 0.5))
                for q = 0, rows - 1 do
                    local v = ((q + 0.5) / rows) * 2 - 1
                    local w = math.max(px, math.floor(math.sqrt(1 - v * v) * rr * 2 / px + 0.5) * px)
                    lg.rectangle("fill", math.floor((ox - w / 2) / px) * px, math.floor((oy - rr) / px) * px + q * px, w, px)
                end
            end
        end
    end
    lg.setColor(1, 1, 1, 1)
end

function M.solidMips(data)
    local ffi = require("ffi")
    local w, h = data:getDimensions()
    local src = data
    local chain = { data }
    while w > 1 or h > 1 do
        local nw, nh = math.max(1, math.floor(w / 2)), math.max(1, math.floor(h / 2))
        local dst = love.image.newImageData(nw, nh)
        local a = ffi.cast("uint8_t*", src:getFFIPointer())
        local b = ffi.cast("uint8_t*", dst:getFFIPointer())
        for y = 0, nh - 1 do
            for x = 0, nw - 1 do
                local r, g, bl, al = 0, 0, 0, 0
                for oy = 0, 1 do
                    for ox = 0, 1 do
                        local i = (math.min(h - 1, y * 2 + oy) * w + math.min(w - 1, x * 2 + ox)) * 4
                        local k = a[i + 3]
                        r, g, bl, al = r + a[i] * k, g + a[i + 1] * k, bl + a[i + 2] * k, al + k
                    end
                end
                local j = (y * nw + x) * 4
                if al > 0 then
                    b[j], b[j + 1], b[j + 2] = r / al, g / al, bl / al
                    b[j + 3] = al / 1020 >= M.MIP_COVER and 255 or 0
                end
            end
        end
        chain[#chain + 1] = dst
        src, w, h = dst, nw, nh
    end
    local img = love.graphics.newImage(chain)
    for i = 2, #chain do chain[i]:release() end
    return img
end

function M.flicker(seed, calm)
    if _G.gameSettings and _G.gameSettings.reducedMotion then return 1 end
    local time = require("src.ui.WorldRoad")._time or 0
    local n = love.math.noise(time * 1.6, seed % 1000) * 0.7 + love.math.noise(time * 5.0, seed % 1000 + 37.2) * 0.3
    return 1 + (n - 0.5) * (calm and 0.10 or 0.26)
end

function M.lights(WorldRoad)
    local SL = require("engine.SceneLight")
    local LE = require("engine.LightEngine")
    local Lum = require("engine.LuminaireEngine")
    local Shadow = require("engine.ShadowEngine")
    local P = require("src.data.light_points")
    local biome = {}
    for _, b in ipairs(require("src.data.biomes")) do biome[b.id] = b end
    Lum.EMIT.on = false
    local mask = Shadow.mask
    Shadow.mask = function(img, quad, x, y, r, sx, sy, ox, oy, kx, t)
        SL.sprite(img, quad, x, y, r, sx, sy, ox, oy, kx)
        return mask(img, quad, x, y, r, sx, sy, ox, oy, kx, t)
    end
    local clip = Shadow.setClip
    Shadow.setClip = function(cx, cy, r, d)
        if r then SL.setDome(cx, cy, r) end
        return clip(cx, cy, r, d)
    end
    local occluder = LE.submitOccluder
    LE.submitOccluder = function(o)
        if o.cover then SL.body(o) end
        return occluder(o)
    end
    WorldRoad.markBehind = SL.behind
    WorldRoad.hideFromCastle = function(e, x, y, s)
        local tx, ty = love.graphics.transformPoint(0, 0)
        local ux, uy = love.graphics.transformPoint(1, 1)
        local bx, by = love.graphics.transformPoint(x, y)
        ux, uy = ux - tx, uy - ty
        occluder({
            z = (WorldRoad.HORIZON_Z + WorldRoad.CASTLE_LIGHT_Z) / 2, cover = true,
            bx = bx, by = by, w = e.iw * s, h = e.ih * s,
            fn = function()
                local r, g, b, a = love.graphics.getColor()
                love.graphics.push()
                love.graphics.translate(tx, ty)
                love.graphics.scale(ux, uy)
                if e.anim then
                    e.anim:draw(x, y, s, { r, g, b, a })
                else
                    love.graphics.draw(e.img, x, y, 0, s, s)
                end
                love.graphics.pop()
            end,
        })
    end
    local GC = require("engine.GroundClutter")
    local back = GC.drawBehind
    GC.drawBehind = function(p, env)
        back(p, env)
        if (p.fk or 1) < 0.5 then return end
        local crest = env.g.crestYAt(p.px)
        local iw, ih = p.img:getDimensions()
        SL.behind(p.img, nil, math.floor(p.px), math.floor(crest + ((p.e.sink or 0) + (1 - p.em) * ih) * p.s),
            p.s * p.flip, p.s, iw / 2, ih, crest)
    end
    local submit = Lum.submit
    Lum.submit = function(bid, kind, a)
        submit(bid, kind, a)
        local def = Lum.def(bid, kind)
        if not def then return end
        local K = P.post
        local size = math.max(8, (a.gy or a.fy) - a.fy)
        local ground = math.min(a.gy or a.fy, math.max(a.fy + size * K.drop, love.graphics.getHeight() * K.floor))
        SL.add(a.fx, a.fy, ground,
            math.max(K.minRadius * love.graphics.getHeight() / 1080, size * K.radius), def.light.color,
            K.power * (P.biome[bid] or 1) * (0.55 + 0.45 * math.min(1, size / (love.graphics.getHeight() * 0.22))) * M.flicker(a.seed or 0, kind == "lantern") * (a.alphaK or 1) * Lum.dayK(a.tod), K.halo * (P.haloBiome[bid] or 1), "poste", K.own,
            math.max(0, math.min(1, (WorldRoad.CREST_REL - (a.rel or 0)) / 2.5)))
    end
    WorldRoad.landmarkGlow = function(key, px, py, iw, ih, s, seed, alpha)
        alpha = alpha < 1 and alpha * alpha * alpha or 1 + (alpha - 1) * 0.35
        for i, q in ipairs(P[key] or {}) do
            local x, y = love.graphics.transformPoint(px + (q[1] - 0.5) * iw * s, py - ih * s * (1 - q[2]))
            local _, g = love.graphics.transformPoint(px, py - ih * s * 0.05)
            SL.add(x, y, g, iw * s * q[3], q[5], q[4] * (P.biome[key:match("^(%a+)_landmark")] or 1) * alpha * M.flicker((seed or 0) + i * 17), q[6], key, q[7])
        end
    end
    local draw = WorldRoad.draw
    WorldRoad.draw = function(...)
        SL.begin()
        draw(...)
        local r = WorldRoad._lastRect
        local bid = WorldRoad.biomeId and WorldRoad.biomeId()
        local K = r and bid and P.sky[bid]
        if K then
            local g = WorldRoad.domeGeom(r.x, r.y, r.w, r.h)
            local iw, ih = WorldRoad.stripSize(bid)
            local sx, yTop = WorldRoad.stripTransform(g, r.x, r.w, WorldRoad._camZ, iw, ih, bid)
            local bl = WorldRoad._blend
            local fade = bl and math.min(1, bl.t / bl.duration) or 1
            SL.setSky(r.x + r.w * (K.x or WorldRoad.sunXr(bid)), yTop + ih * sx * K.fy, r.h * K.radius,
                K.color, K.power * fade, K.disc, (K.core or 0) * fade, g.crestApexY + 4)
        end
        local c = WorldRoad._castleTop
        local b = c and WorldRoad.castleLights ~= false and biome[c.bid]
        local en = WorldRoad._entry
        local floorK = c and WorldRoad.castleSpillK(c.progress) * (P.castleFloor[c.bid] or 0.2)
            * (1 + P.castleFloor.door * (en and en.doorK or 0))
        for i, a in ipairs(b and b.lightWindows or {}) do
            local K = a[2] >= 0.8 and P.castle.gate or P.castle
            SL.add(c.drawX + a[1] * c.w, c.drawY + a[2] * c.h, c.baseY, c.w * K.radius,
                b.lightWindowColor or { 1.00, 0.70, 0.32 }, K.power * (P.castleBiome[c.bid] or 1) * M.flicker(i * 41, true), K.halo, "castelo", 1,
                floorK, true)
        end
    end
    local composite = LE.composite
    LE.composite = function(x, y, w, h)
        SL.capture()
        composite(x, y, w, h)
        SL.finish(x, y, w, h)
    end
end

function M.apply(WorldRoad)
    WorldRoad.ART_V2 = true
    WorldRoad.solidMips = M.solidMips
    require("engine.LightSpill").LEAF = M.LEAF
    for bid, l in pairs(M.LAMP) do
        local light = require("engine.LuminaireEngine").def(bid, l[1]).light
        light.pool.emit, light.intensity = l[2], l[3]
    end
    for k, v in pairs(M.EMIT) do require("engine.LuminaireEngine").EMIT[k] = v end
    local lateral = WorldRoad.postLateral
    WorldRoad.postLateral = function(halfR, bid)
        return math.max(lateral(halfR, bid), halfR + M.POST_MIN_PX)
    end
    for i, biome in ipairs(require("src.data.biomes")) do
        if i >= 2 and i <= 6 then biome.cloud = M.CLOUD end
    end
    local wp = require("src.data.world_props")
    wp.sizeK.fields_lantern_0 = 0.70
    wp.sink.fields_lantern_0 = 0
    for name, k in pairs(M.POSTS) do
        wp.sizeK[name] = k
        wp.sink[name] = 0
    end
    for i = 0, 5 do wp.sink["fields_tree_" .. i] = 8 end
    local b = require("src.data.biomes")[1]
    for k, v in pairs(M.BIOME) do b[k] = v end
    WorldRoad.CASTLE_HAZE.k = 0.10
    WorldRoad.ROAD_FAR = M.ROAD_FAR
    require("engine.RoadTiles").SNOW2 = true
    WorldRoad.EDGE_INK = { frost = 0 }
    require("src.ui.LandmarkBase").SOFT = true
    require("src.ui.LandmarkBase").OUTER = true
    WorldRoad.CROSSFADE = true
    WorldRoad.smokeV2 = M.smoke
    require("engine.WeatherEngine").FF_DUSK = { 0.86, 0.80, 0.85 }
    require("engine.WeatherEngine").FF_K = 4
    require("engine.WeatherEngine").HAZE_DEPTH = { sky = 0.35, far = 0.80, near = 0.05 }
    require("engine.WeatherEngine").FF_NEAR = 0.30
    require("engine.WeatherEngine").FF_LIFT = 0.10
    require("engine.LuminaireEngine").EMBER_MAX = 5
    require("engine.GrassField").PRESETS.frost.fringe = false
    for _, k in ipairs({ "", "highlands_", "abyss_", "frost_", "marsh_", "dusk_" }) do
        WorldRoad.SHADOW_PROFILE[k .. "landmark_battle"] = { lenK = 0.42, baseK = 0.05, alphaK = 0.80 }
    end
    WorldRoad.ARRIVE = M.ARRIVE
    WorldRoad.FORK_RETURN.k = M.FORK_RETURN_K
    for _, bid in ipairs({ "fields", "highlands", "abyss", "frost", "marsh", "dusk" }) do
        require("engine.RoadTiles").FAR_DETAIL[bid] = 0.75
        require("engine.RoadTiles").FAR_SQUASH[bid] = 2
    end
    require("engine.RoadTiles").style("fields").farT0 = 0.30
    require("engine.RoadTiles").style("fields").farT1 = 0.55
    require("engine.GrassField").ROW_SPREAD = 16
    require("engine.GrassField").SPLIT = 4
    require("engine.GrassField").VOL = M.GRASS_VOL
    local foot = {}
    local Contact = require("engine.ContactShadow")
    local GF = require("engine.GrassField")
    local K = M.FOOT
    WorldRoad.footTufts = function(img, rel, x, sx, n, hpx, seed, fallbackW)
        local f = foot[img]
        if f == nil then
            local fp = Contact.footprint(img)
            f = false
            if fp and fp.low then
                local sum, cnt = 0, 0
                for c = 0, fp.w - 1 do
                    if fp.low[c] >= fp.bottom - 3 then sum, cnt = sum + c, cnt + 1 end
                end
                if cnt > 0 then f = { cx = sum / cnt - fp.w / 2, w = cnt } end
            end
            foot[img] = f
        end
        if not f then
            GF.requireTufts(rel - 0.05, x, fallbackW, n, hpx / GF.CELL_H, seed)
            return
        end
        local fx = x + f.cx * sx
        local fw = math.abs(f.w * sx)
        local cell = GF.CELL_H
        GF.requireTufts(rel - 0.03, fx, fw * K.innerW + 4, math.max(4, n + K.innerExtra),
            hpx * K.innerH / cell, seed)
        GF.requireTufts(rel - 0.05, fx, fw * K.outerW + 10, math.max(5, n + K.outerExtra),
            hpx * K.outerH / cell, seed + 17)
    end
    local grade = require("src.data.scene_integration").fields.grade
    for k, v in pairs(M.GRADE) do grade[k] = v end
    for bid, far in pairs(M.FAR) do
        local g = require("src.data.scene_integration")[bid].grade
        for k, v in pairs(far) do g[k] = v end
    end
    local occ = require("src.data.scene_integration").fields.occlusion
    for k, v in pairs(M.OCCLUSION) do occ[k] = v end
    if os.getenv("CENA_LUZ") ~= "0" then M.lights(WorldRoad) end
end

return M
