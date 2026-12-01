local M = {}

-- #1093: nada pequeno do chão (pedra, toco, moita, tufo de clutter) pode ser desenhado
-- por cima do poste de luz da beira da estrada. Viaja por cada ato em 1920x1080 e, a cada
-- quadro, cruza a caixa de cada poste com o que foi desenhado depois dele.
local W, H, TOP = 1920, 1080, 52
M.FRAMES = tonumber(os.getenv("POST_FRAMES") or "") or 420
M.BASE_Y = 0.35     -- pé do poste: a parte de baixo do sprite, onde pedra e toco encostam
M.SMALL_X = 0.36    -- miolo da pedra/toco
M.MIN_A = 0.05
M.CREST_REL = 25    -- além disso o pé do poste ainda está escondido atrás da crista
M.SEEDS = { 42, 1093 }
M.SMALL = { rock = true, stump = true, bush = true, flowers = true, tuft = true, stones = true }

local function patchDims(w, h)
    local o = { love.graphics.getWidth, love.graphics.getHeight, love.graphics.getDimensions }
    love.graphics.getWidth = function() return w end
    love.graphics.getHeight = function() return h end
    love.graphics.getDimensions = function() return w, h end
    return function()
        love.graphics.getWidth, love.graphics.getHeight, love.graphics.getDimensions = o[1], o[2], o[3]
    end
end

-- largura opaca do pé do poste, em fração da largura do sprite, a partir do centro
-- (vale para os dois lados, o poste pode estar espelhado)
local baseCache = {}
local function baseHalf(img)
    local c = baseCache[img]
    if c then return c end
    local iw, ih = img:getWidth(), img:getHeight()
    local cv = love.graphics.newCanvas(iw, ih)
    love.graphics.setCanvas(cv)
    love.graphics.clear(0, 0, 0, 0)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(img, 0, 0)
    love.graphics.setCanvas()
    local d = cv:newImageData()
    local m = 0
    for y = math.floor(ih * (1 - M.BASE_Y)), ih - 1 do
        for x = 0, iw - 1 do
            local _, _, _, a = d:getPixel(x, y)
            if a > 0.5 then m = math.max(m, math.abs(x + 0.5 - iw / 2)) end
        end
    end
    d:release()
    cv:release()
    c = m / iw
    baseCache[img] = c
    return c
end

function M.scan(act, frames, seed)
    local WorldRoad = require("src.ui.WorldRoad")
    local LE = require("engine.LuminaireEngine")
    local cv = love.graphics.newCanvas(W, H)
    love.math.setRandomSeed(seed or 42)
    math.randomseed(seed or 42)
    WorldRoad.clearCache()
    WorldRoad.resetRun()
    WorldRoad._rng:setSeed(seed or 42)
    WorldRoad._birdTimer = 1e9
    WorldRoad.restoreProgress(act, 1)
    WorldRoad._blend, WorldRoad._prevBiomeIndex = nil, nil
    for _ = 1, 4000 do
        if WorldRoad.isPrewarmed(act) then break end
        WorldRoad.prewarmTick(0.05)
    end
    local rec = {}
    WorldRoad._seq = function(kind, ref, sub, x, y, w, h, a)
        if type(ref) ~= "table" or (a or 1) < M.MIN_A or not w or not h then return end
        rec[#rec + 1] = { kind = kind, ref = ref, x = x, y = y, w = w, h = h, a = a or 1 }
    end
    local res = { posts = 0, hits = 0, seen = {}, worst = nil, near = {} }
    WorldRoad.travel({ distance = 400, duration = frames / 60 * 1.05 })
    for f = 1, frames do
        WorldRoad.update(1 / 60)
        for i = #rec, 1, -1 do rec[i] = nil end
        love.graphics.setCanvas(cv)
        love.graphics.clear(0, 0, 0, 1)
        WorldRoad.draw(0, TOP, W, H - TOP, act)
        love.graphics.setCanvas()
        for i, r in ipairs(rec) do
            local d = r.kind == "prop" and LE.def(r.ref.bid, r.ref.kind)
            if d and d.roadside and r.ref.z - WorldRoad._camZ < M.CREST_REL then
                res.posts = res.posts + 1
                local img = WorldRoad._getSprite(r.ref.kind, r.ref.variant, r.ref.bid)
                local bh = img and baseHalf(img) or 0.1
                local px0, px1 = r.x - r.w * bh, r.x + r.w * bh
                local py0, py1 = r.y - r.h * M.BASE_Y, r.y
                for j = i + 1, #rec do
                    local q = rec[j]
                    local small = (q.kind == "clutter") or (q.kind == "prop" and M.SMALL[q.ref.kind])
                    if small and q.ref.side == r.ref.side then
                        local qx0, qx1 = q.x - q.w * M.SMALL_X, q.x + q.w * M.SMALL_X
                        local qy0, qy1 = q.y - q.h * 0.85, q.y
                        local ox = math.min(px1, qx1) - math.max(px0, qx0)
                        local oy = math.min(py1, qy1) - math.max(py0, qy0)
                        if ox > 3 and oy > 3 then
                            local ck = q.kind == "clutter" and q.ref.e and q.ref.e.kind or q.ref.kind
                            local key = string.format("%s@%.2f/%d", ck, q.ref.z or 0, q.ref.side or 0)
                            res.hits = res.hits + 1
                            if not res.seen[key] then
                                res.seen[key] = { f = f, dz = (q.ref.z or 0) - (r.ref.z or 0), ox = ox, oy = oy,
                                    u = q.ref.u, kind = ck, src = q.kind,
                                    dbg = string.format("post x%.0f y%.0f w%.0f h%.0f t%.2f #%d | q x%.0f y%.0f w%.0f h%.0f #%d",
                                        r.x, r.y, r.w, r.h, r.ref.z - WorldRoad._camZ, i, q.x, q.y, q.w, q.h, j) }
                            end
                        end
                    end
                end
            end
        end
    end
    WorldRoad._seq = nil
    WorldRoad._travel = nil
    cv:release()
    return res
end

function M.run()
    require("src.ui.PixelCanvas").enableNearest()
    _G.EventManager = _G.EventManager or require("engine.EventManager")
    _G.Event = _G.Event or require("engine.Event")
    local restore = patchDims(W, H)
    local only = os.getenv("POST_ACTS")
    local fails = 0
    print("---- poste: nada pequeno do chão desenhado por cima do poste da beira da estrada ----")
    for act = 1, 6 do
        if not only or only:find(tostring(act), 1, true) then
          for _, seed in ipairs(M.SEEDS) do
            local r = M.scan(act, M.FRAMES, seed)
            local keys = {}
            for k in pairs(r.seen) do keys[#keys + 1] = k end
            table.sort(keys)
            for i = 1, math.min(12, #keys) do
                local s = r.seen[keys[i]]
                print(string.format("    ato %d %s (%s) f%d dz=%.2f u=%s sobrepõe %.0fx%.0f px",
                    act, keys[i], s.src, s.f, s.dz, s.u and string.format("%.2f", s.u) or "-", s.ox, s.oy) .. "  " .. (s.dbg or ""))
            end
            local ok = r.posts > 0 and #keys == 0
            if not ok then fails = fails + 1 end
            print(string.format("  [%s] ato %d semente %d: %d postes-quadro, %d coisas por cima do pé do poste (%d quadros)",
                ok and "ok" or "FAIL", act, seed, r.posts, #keys, r.hits))
          end
        end
    end
    restore()
    print(fails == 0 and "PASS test_post_clear" or ("FAIL test_post_clear (" .. fails .. " atos)"))
    return fails == 0
end

return M
