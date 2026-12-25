local TK = require("tools.testkit")

local M = {}

M.DT = 1 / 60
M.W, M.H = 1280, 720
M.JUMP_K = 0.010
M.SAME_GAP = 9
M.OPP_GAP = 4
M.FRAMES = 460
M.PLANS = {
    { { "rest", "battle", "shop" }, 1 },
    { { "rest", "battle", "shop" }, 2 },
    { { "rest", "battle", "shop" }, 3 },
    { { "shop", "battle" }, 1 },
}

local function api() return _G.__cheatApi end
local function state() return api() and api().state() end

function M.run()
    local t = TK.new("post_fixed")
    local Flow = require("tools.estrada_fluxo")
    local ok, err = Flow.boot(M.W, M.H)
    if not ok then t:truthy("boot " .. tostring(err), false) return t:done() end
    local WorldRoad = require("src.ui.WorldRoad")
    local LE = require("engine.LuminaireEngine")
    local CheatMode = require("src.systems.CheatMode")
    local MapManager = require("src.systems.MapManager")
    local cv = love.graphics.newCanvas(M.W, M.H)
    local bad = { move = {}, jump = {}, road = {}, pair = {} }
    local seen, cur, frame, label = {}, {}, 0, ""
    local tracked = 0
    local function note(kind, key, msg)
        local b = bad[kind]
        if not b[key] then b[key] = label .. " q" .. frame .. " " .. msg; b[#b + 1] = b[key] end
    end
    WorldRoad._seq = function(tag, p, ci, x, y, w, h, a)
        if tag ~= "prop" or p.ghost or (a or 0) < 0.05 then return end
        local d = LE.def(p.bid, p.kind)
        if d and d.roadside then cur[#cur + 1] = { p = p, uid = p.uid, z = p.z, side = p.side, x = x, a = a } end
    end
    local function observe()
        for i = #cur, 1, -1 do cur[i] = nil end
        love.graphics.setCanvas(cv)
        love.graphics.origin()
        love.draw()
        love.graphics.setCanvas()
        frame = frame + 1
        local cam = WorldRoad._camZ
        for i, c in ipairs(cur) do
            local s = seen[c.uid]
            if s and s.frame == frame - 1 then
                tracked = tracked + 1
                local rel = c.z - cam
                if math.abs(s.z - c.z) > 0.001 then
                    note("move", c.uid, ("z %.2f para %.2f"):format(s.z, c.z))
                elseif rel > 4 and math.abs(cam - s.cam) < 0.5
                    and math.abs(c.x - s.x) > M.W * M.JUMP_K * (1 + 12 * math.abs(cam - s.cam)) then
                    note("jump", c.uid, ("rel %.1f x %.0f para %.0f"):format(rel, s.x, c.x))
                end
            end
            if c.a > 0.35 then
                local on, arm = WorldRoad._postBaseOnRoad(c.p)
                if on and c.z - cam < (arm == 0 and 20 or 25) then
                    note("road", c.uid, ("rel %.1f lado %d no caminho %d a %.2f"):format(c.z - cam, c.side, arm or 0, c.a))
                end
            end
            for j = 1, i - 1 do
                local o = cur[j]
                local gap = math.abs(o.z - c.z)
                if o.uid ~= c.uid and gap < (o.side == c.side and M.SAME_GAP or M.OPP_GAP) then
                    note("pair", o.uid .. "|" .. c.uid, ("dz %.1f lados %d %d"):format(gap, o.side, c.side))
                end
            end
            seen[c.uid] = { frame = frame, z = c.z, x = c.x, cam = cam }
        end
    end
    local function settle(max)
        for _ = 1, max do
            love.update(M.DT)
            if state() == "mapSelection" then
                CheatMode.rush = false
                CheatMode.pending().forkPick = nil
                local f = WorldRoad._fork
                if f and (f.animIn or 0) >= 1 then return true end
            end
        end
    end
    local acts = {}
    for v in (os.getenv("POST_ACTS") or "1,4"):gmatch("%d+") do acts[#acts + 1] = tonumber(v) end
    local okRun, errRun = pcall(function()
        for _, act in ipairs(acts) do
            for pi, plan in ipairs(M.PLANS) do
                local seed = 617 + act * 31 + pi
                CheatMode.rush = false
                local Rng = require("src.systems.Rng")
                Rng.setActive(Rng.new(seed))
                love.math.setRandomSeed(seed)
                math.randomseed(seed)
                WorldRoad._rng:setSeed(seed)
                api().game().runManager.currentRun.actMap = nil
                CheatMode.goToAct(act, false)
                settle(900)
                local r = api().game().runManager.currentRun
                local nodes = {}
                for i, ty in ipairs(plan[1]) do nodes[i] = MapManager._makeNode(ty, 3, act) end
                require("src.systems.EnemyRoster").assignNodes(r, nodes)
                r.pendingNodes = nodes
                r.floorInAct, r.currentFloor = 3, 3
                WorldRoad._fork, WorldRoad._landmark = nil, nil
                api().showMapSelection()
                settle(300)
                for _ = 1, 30 do love.update(M.DT) end
                label = ("ato %d opcoes %d escolha %d"):format(act, #plan[1], plan[2])
                frame = frame + 10
                observe()
                t:truthy(label .. " escolheu", WorldRoad.forkChoose(plan[2]))
                for i = 1, M.FRAMES do
                    love.update(M.DT)
                    if i % 2 == 0 then observe() end
                end
            end
        end
    end)
    WorldRoad._seq = nil
    cv:release()
    Flow.shutdown()
    t:truthy("fluxo rodou " .. tostring(errRun), okRun)
    t:truthy("seguiu postes (" .. tracked .. ")", tracked > 200)
    for _, k in ipairs({ "move", "jump", "road", "pair" }) do
        t:truthy(k .. ": " .. #bad[k] .. " " .. table.concat(bad[k], " ; "), #bad[k] == 0)
    end
    return t:done()
end

return M
