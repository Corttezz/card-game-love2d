local Curvature = {}

local DATA
local shader
local V = { dome = { 0, 0, 1, 1 }, k = { 0, 0, 0, 0 }, rim = { 0, 0, 0, 1 }, half = 1 }
Curvature.active = false

Curvature.GLSL = [[
uniform vec4 uCvDome;
uniform vec4 uCvK;
uniform vec4 uCvRim;
uniform float uCvHalf;
vec3 curve(vec3 c, vec2 sc) {
    if (uCvK.x <= 0.0) return c;
    vec2 q = sc - uCvDome.xy;
    float d = uCvDome.z - length(q);
    float t = clamp(d / uCvDome.w, 0.0, 1.0);
    float limb = pow(1.0 - clamp(t / uCvK.y, 0.0, 1.0), 1.7);
    float side = clamp(abs(q.x) / uCvHalf, 0.0, 1.0);
    side = side * side * side;
    float belly = (t - 0.46) / 0.24;
    float k = (1.0 - uCvK.x * limb) * (1.0 - uCvK.z * side) * (1.0 + uCvK.w * exp(-belly * belly) * (1.0 - side));
    float y = dot(c, vec3(0.30, 0.59, 0.11));
    float graze = exp(-max(d, 0.0) / uCvRim.w) * (1.0 - 0.6 * side);
    return c * k + uCvRim.rgb * graze * (0.25 + 1.5 * y);
}
]]

function Curvature.begin(g, w, bid, sky)
    DATA = DATA or require("src.data.curvature")
    Curvature.active = require("engine.BodyLight").on and true or false
    if not Curvature.active then return end
    local D = DATA[bid] or DATA.fields
    local x, y = love.graphics.transformPoint(g.cx, g.crestApexY + g.R)
    local _, y0 = love.graphics.transformPoint(g.cx, g.crestApexY)
    local _, y1 = love.graphics.transformPoint(g.cx, g.bottomY)
    local x1 = love.graphics.transformPoint(g.cx + w * 0.5, 0)
    local d, k, r = V.dome, V.k, V.rim
    d[1], d[2], d[3], d[4] = x, y, y - y0, math.max(1, y1 - y0)
    k[1], k[2], k[3], k[4] = D.dark, D.reach, D.side, D.belly
    r[1], r[2], r[3], r[4] = sky[1] * D.rim, sky[2] * D.rim, sky[3] * D.rim, math.max(1, d[4] * D.thick)
    V.half = math.max(1, x1 - x)
end

function Curvature.send(sh, off)
    if Curvature.active and not off then
        sh:send("uCvDome", V.dome)
        sh:send("uCvRim", V.rim)
        sh:send("uCvHalf", V.half)
        sh:send("uCvK", V.k)
    else
        V.off = V.off or { 0, 1, 0, 0 }
        sh:send("uCvK", V.off)
    end
end

function Curvature.at(t)
    if not Curvature.active then return 1 end
    local k = V.k
    return 1 - k[1] * (1 - math.min(1, math.max(0, t) / k[2])) ^ 1.7
end

function Curvature.isBound(sh) return shader ~= nil and sh == shader end

function Curvature.bind()
    if not Curvature.active then return nil end
    shader = shader or love.graphics.newShader(Curvature.GLSL .. [[
        vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
            vec4 c = Texel(tex, uv) * color;
            c.rgb = curve(c.rgb, sc);
            return c;
        }
    ]])
    Curvature.send(shader)
    love.graphics.setShader(shader)
    return true
end

return Curvature
