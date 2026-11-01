local M = {}

local function readFile(p)
    local f = io.open(p, "rb")
    if not f then return nil end
    local d = f:read("*a")
    f:close()
    return d
end

function M.run()
    local inDir = os.getenv("CRT_IN")
    local out = os.getenv("CRT_OUT")
    if not inDir or not out then
        print("[FAIL] trailer_crt_post: defina CRT_IN e CRT_OUT")
        return false
    end
    local fps = tonumber(os.getenv("CRT_FPS") or "") or 60
    local w, h = 1920, 1080
    local HW = require("tools.headless_window")
    love.window.setMode(w, h, {
        borderless = true, resizable = false, vsync = false,
        x = HW.active() and -32000 or nil, y = HW.active() and -32000 or nil,
    })
    HW._hidden = false
    HW.hide()
    local t = 0
    love.timer.getTime = function() return t end
    love.math.setRandomSeed(tonumber(os.getenv("CRT_SEED") or "") or 7)
    local CRT = require("src.ui.CRTShader")
    if not CRT.load() then
        print("[FAIL] trailer_crt_post: crt.glsl nao carregou")
        return false
    end
    CRT.setEnabled(true)
    local strength = tonumber(os.getenv("CRT_STRENGTH") or "")
    if strength then CRT.setStrength(strength) end
    local pon = tonumber(os.getenv("CRT_POWERON") or "")
    if pon then
        CRT.setPower(0, 1)
        CRT.powerOn(pon)
    end
    local skip = tonumber(os.getenv("CRT_SKIP") or "") or 0
    for _ = 1, skip do
        CRT.update(1 / fps)
        t = t + 1 / fps
    end
    local target = love.graphics.newCanvas(w, h)
    local cmd = ('ffmpeg -y -v error -f rawvideo -pix_fmt rgba -s %dx%d -r %d -i - '
        .. '-c:v libx264 -preset veryfast -crf 8 -pix_fmt yuv444p "%s"'):format(w, h, fps, out)
    local pipe = io.popen(cmd, "wb")
    local first = tonumber(os.getenv("CRT_FIRST") or "") or 1
    local i = first
    while true do
        local data = readFile(("%s/%05d.png"):format(inDir, i))
        if not data then break end
        local id0 = love.image.newImageData(love.filesystem.newFileData(data, "q.png"))
        local img = love.graphics.newImage(id0)
        img:setFilter("nearest", "nearest")
        CRT.beginScene()
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(img, 0, 0, 0, w / img:getWidth(), h / img:getHeight())
        CRT.endScene(target)
        love.graphics.setCanvas()
        local id = target:newImageData()
        pipe:write(id:getString())
        id:release()
        img:release()
        id0:release()
        CRT.update(1 / fps)
        t = t + 1 / fps
        i = i + 1
    end
    pipe:close()
    print(("[ok] trailer_crt_post %d quadros em %s"):format(i - first, out))
    return true
end

return M
