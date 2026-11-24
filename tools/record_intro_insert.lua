local M = {}

function M.run(arg)
    local fps = tonumber(os.getenv("INTRO_FPS")) or 30
    local W, H = 1280, 720
    local size = os.getenv("INTRO_SIZE")
    if size then
        local a, b = size:match("(%d+)x(%d+)")
        W, H = tonumber(a), tonumber(b)
    end
    local full = arg == "full"
    require("tools.testkit").bootstrap()
    local I18n = require("src.i18n.I18n")
    I18n.init(); I18n.setLocale(os.getenv("INTRO_LOCALE") or "pt_BR")
    require("src.ui.PixelCanvas").enableNearest()
    require("src.ui.CRTShader").load()
    _G.gameSettings = _G.gameSettings or {}
    _G.gameSettings.reducedMotion = false
    local rw, rh, rd = love.graphics.getWidth, love.graphics.getHeight, love.graphics.getDimensions
    love.graphics.getWidth = function() return W end
    love.graphics.getHeight = function() return H end
    love.graphics.getDimensions = function() return W, H end

    local events, clock = {}, 0
    local fake = { sources = {}, groups = {} }
    setmetatable(fake.sources, { __index = function(t, code)
        local e = { baseVolume = 1, instGain = {} }
        rawset(t, code, e)
        return e
    end })
    function fake:play(code, opts)
        local src = { playing = true }
        function src:isPlaying() return self.playing end
        function src:stop() self.playing = false end
        events[#events + 1] = { t = clock, code = code, vol = (opts and (opts.gain or opts.volume)) or 1, pitch = opts and opts.pitch or 1 }
        return src
    end
    function fake:playSound(code) return self:play(code) ~= nil end
    function fake:setInstanceGain() end
    local realAudio = _G.audioSystem
    _G.audioSystem = fake
    local Narrator = require("src.ui.Narrator")
    local realBlip = Narrator.playBlip
    Narrator.playBlip = function() events[#events + 1] = { t = clock, code = "blip", vol = 0.32, pitch = 0.96 + love.math.random() * 0.1 } end

    local IntroTube = require("src.scenes.IntroTube")
    IntroTube.reloadArt()
    IntroTube.init({})
    local dt = 1 / fps
    if not full then
        for _ = 1, fps * 12 do IntroTube.update(dt); if IntroTube.phase() == "await" then break end end
    end
    local canvas = love.graphics.newCanvas(W, H)
    local dir = "intro_insert_rec"
    love.filesystem.createDirectory(dir .. "/frames")
    for _, f in ipairs(love.filesystem.getDirectoryItems(dir .. "/frames")) do love.filesystem.remove(dir .. "/frames/" .. f) end
    events = {}
    local n, pressAt = 0, full and nil or 0.8
    while IntroTube.phase() ~= "done" and clock < 30 do
        if full and not pressAt and IntroTube.phase() == "await" then pressAt = clock + 1.2 end
        if pressAt and clock >= pressAt and IntroTube.awaitsInsert() then IntroTube.press(); pressAt = math.huge end
        love.graphics.push("all")
        love.graphics.setCanvas(canvas)
        love.graphics.clear(0, 0, 0, 1)
        love.graphics.origin()
        IntroTube.draw()
        love.graphics.pop()
        canvas:newImageData():encode("png", string.format("%s/frames/%05d.png", dir, n))
        n = n + 1
        IntroTube.update(dt)
        clock = clock + dt
    end
    local parts = {}
    for _, e in ipairs(events) do
        parts[#parts + 1] = string.format('{"t":%.4f,"code":"%s","vol":%.5f,"pitch":%.3f}', e.t, e.code, e.vol or 1, e.pitch or 1)
    end
    love.filesystem.write(dir .. "/events.json", string.format('{"fps":%d,"frames":%d,"events":[%s]}', fps, n, table.concat(parts, ",")))
    Narrator.playBlip = realBlip
    _G.audioSystem = realAudio
    love.graphics.getWidth, love.graphics.getHeight, love.graphics.getDimensions = rw, rh, rd
    print(string.format("[record_intro_insert] %d quadros, %d sons em %s/%s", n, #events, love.filesystem.getSaveDirectory(), dir))
    return true
end

return M
