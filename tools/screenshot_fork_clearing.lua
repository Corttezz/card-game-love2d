local M = {}

M.DT = 1 / 60
M.PLAN = {
    { act = 1, floors = 3 },
    { act = 3, floors = 1 },
}
M.ARRIVE_K = 0.9

local function api() return _G.__cheatApi end
local function state() return api() and api().state() end

local function typesOf(list)
    local o = {}
    for i, n in ipairs(list or {}) do o[i] = n.type end
    return table.concat(o, ",")
end

local function mapNextOf(map, node)
    local row = map and node.mapFloor and map.floors[node.mapFloor + 1]
    local o = {}
    for _, j in ipairs(node.mapNext or {}) do o[#o + 1] = row and row[j] and row[j].type or "?" end
    return table.concat(o, ",")
end

local function pickOf(nodes)
    for i, n in ipairs(nodes) do if n.type == "rest" then return i end end
    for i, n in ipairs(nodes) do if n.type == "shop" or n.type == "event" then return i end end
    return 1
end

function M.run()
    local Flow = require("tools.estrada_fluxo")
    local W, H = 1920, 1080
    local ok, err = Flow.boot(W, H)
    if not ok then print("[FAIL] boot: " .. tostring(err)) return false end
    local WorldRoad = require("src.ui.WorldRoad")
    local CheatMode = require("src.systems.CheatMode")
    local WE = require("engine.WeatherEngine")
    WE.disabled = true
    local dir = os.getenv("SHOT_DIR") or "fork_clearing"
    love.filesystem.createDirectory(dir)
    local cv = love.graphics.newCanvas(W, H)

    local function tick(n, stop)
        for _ = 1, n do
            love.update(M.DT)
            love.graphics.present()
            if stop and stop() then return true end
        end
        return false
    end

    local function settle()
        tick(900, function()
            if state() == "mapSelection" then
                CheatMode.rush = false
                CheatMode.pending().forkPick = nil
            end
            local f = WorldRoad._fork
            return state() == "mapSelection" and f and (f.animIn or 0) >= 1
        end)
        tick(30)
    end

    local function shoot(name)
        love.graphics.setCanvas(cv)
        love.graphics.clear(0, 0, 0, 1)
        love.graphics.origin()
        love.draw()
        love.graphics.setCanvas()
        love.graphics.present()
        local d = cv:newImageData()
        d:encode("png", dir .. "/" .. name .. ".png")
        d:release()
    end

    local pass = true
    local okRun, errRun = pcall(function()
        for _, p in ipairs(M.PLAN) do
            CheatMode.rush = false
            local Rng = require("src.systems.Rng")
            Rng.setActive(Rng.new(617 + p.act))
            love.math.setRandomSeed(617 + p.act)
            math.randomseed(617 + p.act)
            api().game().runManager.currentRun.actMap = nil
            CheatMode.goToAct(p.act, false)
            settle()
            for fl = 1, p.floors do
                local r = api().game().runManager.currentRun
                local f = WorldRoad._fork
                if not f then print("[FAIL] sem encruzilhada no ato " .. p.act) pass = false break end
                local tag = ("ato%d_andar%d"):format(p.act, r.floorInAct or fl)
                shoot(tag .. "_1_escolha")
                local line = {}
                for i = 1, f.n do
                    local sg = f._signs and f._signs[i]
                    line[i] = ("%s -> mapa[%s] placa[%s]"):format(f.nodes[i].type, mapNextOf(r.actMap, f.nodes[i]),
                        sg and table.concat(sg.types, ",") or "-")
                end
                print(("%s: %s"):format(tag, table.concat(line, " | ")))
                local pick = pickOf(f.nodes)
                local b = f.markBoxes[pick]
                WorldRoad.forkMousePressed((b.x1 + b.x2) / 2, (b.y1 + b.y2) / 2)
                tick(600, function()
                    return WorldRoad._fork ~= f or (f.converge and (f.converge.k or 0) >= M.ARRIVE_K)
                end)
                shoot(tag .. "_2_" .. tostring(f.nodes[pick].type))
                tick(600, function() return WorldRoad._fork ~= f end)
                CheatMode.advanceFloor()
                settle()
            end
        end
        print("escolhas: " .. typesOf(WorldRoad._fork and WorldRoad._fork.nodes))
    end)
    if not okRun then print("[FAIL] " .. tostring(errRun)) pass = false end
    cv:release()
    Flow.shutdown()
    print((pass and "[ok] " or "[FAIL] ") .. love.filesystem.getSaveDirectory() .. "/" .. dir)
    return pass
end

return M
