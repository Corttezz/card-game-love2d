local Debug = require("src.core.Debug")
local LightEngine = require("engine.LightEngine")

local SceneLight = {}

SceneLight.on = true
SceneLight.SCALE = 2
SceneLight.MEAN = 4
SceneLight.MAX = 32
SceneLight.GAIN = 2.6
SceneLight.HALO = 1.0
SceneLight.DEEP = 1.45
SceneLight.CORE = 0.85
SceneLight.FLAT = 0.36
SceneLight.SHADE = 0.80
SceneLight.stats = { lights = 0, sprites = 0 }

local L, S = { n = 0 }, { n = 0 }
local F = { active = false, clip = { 0, 0, 1 }, v4 = { 0, 0, 0, 0 }, v2 = { 0, 0 } }
local R = { ok = nil }

local DEPTH_SRC = [[
extern vec3 dome;
extern float px;
vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
    if (Texel(tex, uv).a < 0.5) discard;
    if (color.a < 0.75 && length(sc * px - dome.xy) < dome.z) discard;
    float foot = (color.r * 255.0 * 256.0 + color.g * 255.0) / 65535.0;
    float side = color.b > 0.5 ? 1.0 : -1.0;
    return vec4(foot, (uv.x * 2.0 - 1.0) * side, 1.0 - uv.y * 1.6, 1.0);
}
]]

local GEO_SRC = [[
extern Image scene;
extern vec3 dome;
extern vec2 size;
extern float px;
float lum(vec2 p) { return dot(Texel(scene, p / size).rgb, vec3(0.30, 0.59, 0.11)); }
vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
    vec4 d = Texel(tex, uv);
    vec2 p = sc * px;
    vec2 b = vec2(lum(p - vec2(px, 0.0)) - lum(p + vec2(px, 0.0)), lum(p + vec2(0.0, px)) - lum(p - vec2(0.0, px)));
    if (d.a > 0.5) {
        vec2 n = clamp(d.yz * 0.62 + b * 2.4, vec2(-0.95), vec2(0.95));
        return vec4(d.r * size.y, n, 1.0);
    }
    vec2 q = p - dome.xy;
    if (dot(q, q) > dome.z * dome.z) return vec4(0.0, 0.0, 0.0, 0.0);
    return vec4(p.y, clamp(b * 2.0, vec2(-0.6), vec2(0.6)), 0.5);
}
]]

local LIGHT_SRC = [[
extern Image geo;
extern vec2 size;
extern vec4 lp;
extern vec4 lc;
extern float flatK;
extern float floorK;
extern float back;
extern float shade;
extern float px;
float blocked(vec2 p) {
    vec2 to = vec2(lp.x, lp.z) - p;
    float hl = lp.z - lp.y;
    float own = 3.0 + lp.w * 0.035;
    float tol = max(max(3.0, lp.w * 0.022), abs(to.y) / 20.0 * 0.75);
    float j = fract(52.9829189 * fract(dot(floor(p / px), vec2(0.06711056, 0.00583715))));
    float hit = 0.0;
    for (int i = 0; i < 20; i++) {
        float u = (float(i) + 0.25 + j * 0.75) / 20.0;
        u = u * u * 0.6 + u * 0.4;
        vec2 q = p + to * u;
        vec4 o = Texel(geo, vec2(q.x, q.y - hl * u) / size);
        if (o.a > 0.75 && abs(o.r - q.y) < tol && (abs(o.r - lp.z) > own || abs(q.x - lp.x) > lp.w * 0.13)) hit = max(hit, 1.0 - 0.75 * u);
    }
    return hit;
}
vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
    vec2 p = sc * px;
    vec4 g = Texel(geo, p / size);
    if (g.a < 0.25) discard;
    float up = g.r - p.y;
    vec3 v = vec3(lp.x - p.x, (lp.z - lp.y) - up, (lp.z - g.r) / flatK);
    if (g.a > 0.75) v.z = back > 0.5 ? -lp.w * 0.40 : v.z * 0.50 + lp.w * 0.10;
    float d2 = dot(v, v) / (lp.w * lp.w);
    if (d2 >= 1.0) discard;
    float win = 1.0 - d2;
    float att = win * win / (1.0 + 7.0 * d2);
    vec3 l = v / max(length(v), 1.0);
    float k;
    if (g.a > 0.75) {
        vec3 n = vec3(g.gb, 0.0);
        n.z = sqrt(max(0.04, 1.0 - dot(n.xy, n.xy)));
        l.z = back > 0.5 ? l.z : max(l.z, -0.08);
        k = clamp((dot(n, l) + 0.34) / 1.34, 0.0, 1.0);
        vec2 dir = normalize(vec2(v.x, -v.y) + vec2(0.001));
        vec4 o = Texel(geo, (p + dir * px * 2.0) / size);
        float edge = (o.a < 0.75 || o.r < g.r - 6.0) ? 1.0 : 0.0;
        k += edge * 1.25 * smoothstep(0.0, 0.55, dot(n.xy, l.xy)) * clamp(k * 1.6, 0.0, 1.0);
        if (abs(g.r - lp.z) < 3.0 + lp.w * 0.035) k = min(k, 1.0) * lc.a;
    } else {
        vec3 n = normalize(vec3(g.g, 1.0, g.b));
        k = clamp((dot(n, l) + 0.45) / 1.45, 0.0, 1.0);
        if (shade > 0.0 && back < 0.5 && att * k > 0.004) k *= 1.0 - shade * blocked(p);
    }
    float hid = g.a > 0.75 && back < 0.5 && g.r <= lp.z + 6.0 ? 1.0 : floorK;
    return vec4(lc.rgb * att * k * hid, 1.0);
}
]]

local MEAN_SRC = [[
extern Image light;
extern vec2 texel;
vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
    vec3 li = Texel(light, uv).rgb;
    if (max(li.r, max(li.g, li.b)) < 0.0002) return vec4(0.0, 0.0, 0.0, 1.0);
    float m = 0.0;
    for (int i = 0; i < 12; i++) {
        float an = float(i) * 2.39996;
        m += dot(Texel(tex, uv + vec2(cos(an), sin(an)) * texel * (4.0 + float(i) * 1.6)).rgb, vec3(0.30, 0.59, 0.11));
    }
    return vec4(m / 12.0, 0.0, 0.0, 1.0);
}
]]

local COMP_SRC = [[
extern Image light;
extern Image geo;
extern Image mean;
extern float gain;
extern vec2 cell;
vec3 owned(vec2 uv, vec3 li) {
    vec4 g = Texel(geo, uv);
    if (g.a > 0.75) li = min(li, Texel(light, (floor(uv / cell) + 0.5) * cell).rgb);
    for (int i = 0; i < 8; i++) {
        float an = float(i) * 0.7853982;
        vec2 q = uv + vec2(cos(an), sin(an)) * cell * 1.25;
        vec4 o = Texel(geo, q);
        if (o.a > 0.75 && (g.a < 0.75 || o.r > g.r + 6.0)) li = min(li, Texel(light, (floor(q / cell) + 0.5) * cell).rgb);
    }
    return li;
}
vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
    vec3 li = Texel(light, uv).rgb * gain;
    float m = max(li.r, max(li.g, li.b));
    if (m < 0.002) discard;
    li = owned(uv, li / gain) * gain;
    m = max(li.r, max(li.g, li.b));
    li /= 1.0 + m / 5.0;
    vec3 a = Texel(tex, uv).rgb;
    float y = dot(a, vec3(0.30, 0.59, 0.11));
    vec3 alb = mix(a, vec3(y) * 1.15, 0.22 + 0.50 * smoothstep(0.0, 0.14, abs(a.b - a.r) * step(0.0, (a.b - a.r) * (li.r - li.b)))) + vec3(0.060, 0.062, 0.040) * smoothstep(0.015, 0.10, y) * (1.0 - smoothstep(0.20, 0.40, y));
    float leaf = 0.60 + 1.00 * smoothstep(0.04, 0.30, y) - 1.45 * smoothstep(0.34, 0.66, y);
    float gnd = 1.0 - smoothstep(0.55, 0.70, Texel(geo, uv).a);
    if (gnd > 0.0) {
        float m0 = max((y + 12.0 * Texel(mean, uv).r) / 13.0, 0.03);
        float dt = clamp(y / m0, 0.25, 2.2);
        leaf = mix(leaf, 0.30 + 0.92 * dt, gnd);
        alb *= mix(1.0, clamp(pow(0.17 / m0, 0.50), 0.60, 1.7), gnd);
    }
    vec3 r = alb * li * leaf;
    float t = max(r.r, max(r.g, r.b)) + 0.0001;
    return vec4(r * (1.0 - exp(-t)) / t, 1.0);
}
]]

local HALO_SRC = [[
extern Image geo;
extern Image scene;
extern vec2 size;
extern vec4 lp;
extern float core;
extern float back;
extern float floorK;
extern vec3 dome;
vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
    vec2 p = uv * 2.0 - 1.0;
    float d = length(p);
    if (d >= 1.0) discard;
    vec4 g = Texel(geo, sc / size);
    float front = g.a > 0.75 ? (1.0 - back) * (1.0 - smoothstep(lp.w * 0.04, lp.w * 0.04 + 4.0, g.r - lp.z)) : 1.0;
    if (length(sc - dome.xy) < dome.z + 2.5) front *= floorK;
    float w = 1.0 - d;
    float n = fract(sin(dot(sc, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
    float f = w * w * (0.45 + 0.55 * w) * 0.62 * front;
    vec3 a = Texel(scene, sc / size).rgb;
    float hot = max(a.r, max(a.g, a.b));
    float same = dot(normalize(a + 0.001), normalize(color.rgb + 0.001));
    float e = smoothstep(0.52, 0.82, hot) * smoothstep(0.80, 0.93, same) * smoothstep(0.0, 0.45, w) * front;
    vec3 o = color.rgb * f * (1.0 - 0.7 * e) + a * a * e * core;
    return vec4(max(o + n / 255.0 * step(0.004, f), vec3(0.0)), 1.0);
}
]]

local SKY_SRC = [[
extern Image geo;
extern vec2 size;
extern vec4 sun;
extern vec4 sky;
extern float disc;
vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
    vec4 g = Texel(geo, uv);
    if (g.a > 0.25) discard;
    vec3 a = Texel(tex, uv).rgb;
    float y = dot(a, vec3(0.30, 0.59, 0.11));
    vec2 v = (uv * size - sun.xy) / sun.z;
    v.y *= v.y > 0.0 ? 1.5 : 1.0;
    float d = length(v);
    float w = clamp(1.0 - d, 0.0, 1.0);
    float bright = smoothstep(0.22, 0.75, y);
    float hot = disc > 0.0 ? smoothstep(disc * 1.12, disc * 0.92, d) * smoothstep(0.55, 0.80, y) : 0.0;
    float n = fract(sin(dot(uv * size, vec2(12.9898, 78.233))) * 43758.5453) - 0.5;
    vec3 o = sky.rgb * sky.a * (w * w * (0.25 + 0.75 * bright)) * (0.35 + 0.65 * a) + a * a * hot * sun.w;
    return vec4(max(o + n / 255.0 * step(0.004, w), vec3(0.0)), 1.0);
}
]]

local function shaders()
    if R.ok == nil then
        local ok, err = pcall(function()
            R.depth = love.graphics.newShader(DEPTH_SRC)
            R.geo = love.graphics.newShader(GEO_SRC)
            R.light = love.graphics.newShader(LIGHT_SRC)
            R.comp = love.graphics.newShader(COMP_SRC)
            R.mean = love.graphics.newShader(MEAN_SRC)
            R.halo = love.graphics.newShader(HALO_SRC)
            R.sky = love.graphics.newShader(SKY_SRC)
            local d = love.image.newImageData(1, 1)
            d:setPixel(0, 0, 1, 1, 1, 1)
            R.white = love.graphics.newImage(d)
        end)
        R.ok = ok
        if not ok then Debug.warn("[SceneLight] shader falhou: " .. tostring(err)) end
    end
    return R.ok
end

local function canvases(W, H)
    if R.W == W and R.H == H then return end
    for _, k in ipairs({ "cScene", "cDepth", "cGeo", "cLight", "cWorld", "cMean" }) do
        if R[k] then R[k]:release() end
        R[k] = nil
    end
    local s = SceneLight.SCALE
    local w, h = math.ceil(W / s), math.ceil(H / s)
    R.W, R.H = W, H
    R.cScene = love.graphics.newCanvas(W, H)
    R.cDepth = love.graphics.newCanvas(w, h, { format = "rgba16f" })
    R.cGeo = love.graphics.newCanvas(w, h, { format = "rgba16f" })
    R.cLight = love.graphics.newCanvas(w, h, { format = "rgba16f" })
    R.cMean = love.graphics.newCanvas(math.ceil(W / SceneLight.MEAN), math.ceil(H / SceneLight.MEAN), { format = "r16f" })
    R.cMean:setFilter("linear", "linear")
    R.cDepth:setFilter("nearest", "nearest")
    R.cGeo:setFilter("nearest", "nearest")
    R.cLight:setFilter("linear", "linear")
end

function SceneLight.isActive()
    return SceneLight.on and LightEngine.isEnabled() and shaders()
end

function SceneLight.begin()
    require("engine.BodyLight").remember(L)
    L.n, S.n = 0, 0
    F.active = SceneLight.isActive() and true or false
    F.base, F.captured = nil, false
    if F.sky then F.sky.on = false end
    if not F.active then return end
    canvases(love.graphics.getDimensions())
    F.redirect = love.graphics.getCanvas() == nil
    if F.redirect then
        R.cWorld = R.cWorld or love.graphics.newCanvas(R.W, R.H)
        love.graphics.setCanvas(R.cWorld)
        love.graphics.clear(0, 0, 0, 0)
    end
end

function SceneLight.setDome(cx, cy, r)
    F.clip[1], F.clip[2], F.clip[3] = cx, cy, r
end

function SceneLight.setSky(x, y, radius, color, power, disc, core, crest)
    if not F.active then return end
    F.sky = F.sky or { sun = { 0, 0, 1, 0 }, c = { 0, 0, 0, 0 } }
    local k = F.sky
    k.on = true
    k.sun[1], k.sun[2], k.sun[3], k.sun[4] = x, y, radius, core or 0
    k.c[1], k.c[2], k.c[3], k.c[4] = color[1], color[2], color[3], power
    k.disc, k.crest = disc or 0, crest
end

function SceneLight.add(x, y, ground, radius, color, power, halo, name, own, floorK, back)
    if not F.active or radius < 3 or power <= 0.01 or L.n >= SceneLight.MAX then return end
    L.n = L.n + 1
    local e = L[L.n] or { c = {} }
    L[L.n] = e
    e.x, e.y, e.g, e.r = x, y, math.max(ground, y), radius
    local d = SceneLight.DEEP
    e.c[1], e.c[2], e.c[3] = color[1] ^ d * power, color[2] ^ d * power, color[3] ^ d * power
    e.c[4] = own or 1
    e.h, e.name, e.fk = halo or 0, name, floorK or 1
    e.back = back and 1 or 0
end

local function slot()
    S.n = S.n + 1
    local e = S[S.n] or {}
    S[S.n] = e
    return e
end

local function setBase()
    if not F.base then
        local x0, y0 = love.graphics.transformPoint(0, 0)
        local x1, y1 = love.graphics.transformPoint(1, 0)
        local x2, y2 = love.graphics.transformPoint(0, 1)
        F.base = R.base or love.math.newTransform()
        R.base = F.base
        F.base:setMatrix(x1 - x0, x2 - x0, 0, x0, y1 - y0, y2 - y0, 0, y0, 0, 0, 1, 0, 0, 0, 0, 1)
    end
end

function SceneLight.sprite(img, quad, x, y, rot, sx, sy, ox, oy, kx)
    if not F.active or not img then return end
    setBase()
    local tx, ty = love.graphics.transformPoint(x, y)
    local hw = img:getWidth() * math.abs(sx) * 0.6 + 4
    local e = slot()
    e.fn, e.img, e.quad, e.abs, e.a = nil, img, quad, false, 1
    e.x, e.y, e.rot, e.sx, e.sy, e.ox, e.oy, e.kx = x, y, rot or 0, sx, sy, ox or 0, oy or 0, kx or 0
    e.foot, e.side = ty, sx >= 0 and 1 or 0
    e.x0, e.x1, e.y0, e.y1 = tx - hw, tx + hw, ty - img:getHeight() * math.abs(sy) - 6, ty + 6
end

function SceneLight.body(o)
    if not F.active then return end
    local e = slot()
    e.fn, e.img, e.quad, e.abs, e.a = o.fn, o.img, nil, true, 1
    e.x, e.y, e.rot, e.sx, e.sy, e.ox, e.oy, e.kx = o.x, o.y, o.rot or 0, o.sx or 1, o.sy or o.sx or 1, o.ox or 0, o.oy or 0, 0
    e.foot, e.side = o.by + o.h, 1
    e.x0, e.x1, e.y0, e.y1 = o.bx, o.bx + o.w, o.by, o.by + o.h
end

function SceneLight.behind(img, quad, x, y, sx, sy, ox, oy, foot, fn, w, h)
    if not F.active then return end
    setBase()
    local e = slot()
    e.fn, e.img, e.quad, e.abs, e.a = fn, img, quad, false, 0.5
    e.x, e.y, e.rot, e.sx, e.sy, e.ox, e.oy, e.kx = x, y, 0, sx, sy, ox, oy, 0
    w, h = w or img:getWidth(), h or img:getHeight()
    local tx, ty = love.graphics.transformPoint(x - ox * math.abs(sx), y - oy * sy)
    local _, f = love.graphics.transformPoint(x, foot)
    e.foot, e.side = f, sx >= 0 and 1 or 0
    e.x0, e.x1, e.y0, e.y1 = tx - 4, tx + w * math.abs(sx) + 4, ty - 4, ty + h * sy + 4
end

local function near(e)
    local k = F.sky
    if k and k.on and e.y0 < k.crest and e.x1 > k.sun[1] - k.sun[3] and e.x0 < k.sun[1] + k.sun[3] then return true end
    for i = 1, L.n do
        local l = L[i]
        if e.x1 > l.x - l.r and e.x0 < l.x + l.r and e.y1 > l.y - l.r and e.y0 < l.g + l.r then return true end
    end
    return false
end

local function reach(e)
    local x0, x1, y0, y1 = e.x0, e.x1, e.y0, e.y1
    if e.img and not e.fn then
        local iw, ih = e.img:getDimensions()
        local w, h = iw * math.abs(e.sx), ih * math.abs(e.sy)
        local pad = 2 + math.abs(e.rot) * (w + h) + math.abs(e.kx) * w / iw * ih
        x0, x1, y0, y1 = x0 - pad, x1 + pad, y0 - pad, y1 + pad
        if not e.quad then y1 = y1 + math.max(0, ih - e.oy) * math.abs(e.sy) end
    end
    e.rx0, e.rx1, e.ry0, e.ry1 = x0, x1, y0, y1
end

local B = { n = 0 }
function SceneLight._batches(list, n, keep)
    for i = B.n, 1, -1 do B[i].head, B[i].tail = nil, nil end
    B.n = 0
    for i = 1, n do
        local e = list[i]
        if keep(e) then
            reach(e)
            e.nextInBatch = nil
            local into
            if SceneLight.BATCH and e.img and not e.fn then
                for b = B.n, 1, -1 do
                    local g = B[b]
                    if g.img == e.img then into = g break end
                    local o, hit = g.head, false
                    while o and not hit do
                        hit = e.rx0 < o.rx1 and e.rx1 > o.rx0 and e.ry0 < o.ry1 and e.ry1 > o.ry0
                        o = o.nextInBatch
                    end
                    if hit then break end
                end
            end
            if into then
                into.tail.nextInBatch, into.tail = e, e
            else
                B.n = B.n + 1
                local g = B[B.n] or {}
                B[B.n] = g
                g.img, g.head, g.tail = not e.fn and e.img or nil, e, e
            end
        end
    end
    return B
end
SceneLight.BATCH = true

local function drawDepth()
    local s = SceneLight.SCALE
    love.graphics.setCanvas(R.cDepth)
    love.graphics.clear(0, 0, 0, 0)
    love.graphics.setShader(R.depth)
    R.depth:send("dome", F.clip)
    R.depth:send("px", s)
    love.graphics.setBlendMode("none")
    local count = 0
    local groups = SceneLight._batches(S, S.n, near)
    for b = 1, groups.n do
        local e = groups[b].head
        while e do
            count = count + 1
            local f = math.floor(math.max(0, math.min(1, e.foot / R.H)) * 65535 + 0.5)
            love.graphics.setColor(math.floor(f / 256) / 255, (f % 256) / 255, e.side, e.a)
            love.graphics.origin()
            love.graphics.scale(1 / s)
            if not e.abs then love.graphics.applyTransform(F.base) end
            if e.fn then
                e.fn()
            else
                if e.quad then
                    love.graphics.draw(e.img, e.quad, e.x, e.y, e.rot, e.sx, e.sy, e.ox, e.oy, e.kx, 0)
                else
                    love.graphics.draw(e.img, e.x, e.y, e.rot, e.sx, e.sy, e.ox, e.oy, e.kx, 0)
                end
            end
            e = e.nextInBatch
        end
    end
    SceneLight.stats.sprites, SceneLight.stats.batches = count, groups.n
    love.graphics.origin()
end

local function putDepth(img, quad, x, y, rot, sx, sy, ox, oy, kx, foot, side, a, abs, fn)
    local f = math.floor(math.max(0, math.min(1, foot / R.H)) * 65535 + 0.5)
    love.graphics.setColor(math.floor(f / 256) / 255, (f % 256) / 255, side, a)
    love.graphics.origin()
    love.graphics.scale(1 / SceneLight.SCALE)
    if not abs then love.graphics.applyTransform(F.base) end
    if fn then
        fn()
    elseif quad then
        love.graphics.draw(img, quad, x, y, rot, sx, sy, ox, oy, kx, 0)
    else
        love.graphics.draw(img, x, y, rot, sx, sy, ox, oy, kx, 0)
    end
end

function SceneLight.objects(x0, y0, x1, y1)
    if not F.active or x1 <= x0 then return nil end
    setBase()
    local w, h = R.cDepth:getDimensions()
    if not R.cObj or R.cObj:getWidth() ~= w or R.cObj:getHeight() ~= h then
        if R.cObj then R.cObj:release() end
        R.cObj = love.graphics.newCanvas(w, h, { format = "rgba16f" })
        R.cObj:setFilter("nearest", "nearest")
    end
    local count = 0
    love.graphics.push("all")
    love.graphics.reset()
    love.graphics.setCanvas(R.cObj)
    love.graphics.clear(0, 0, 0, 0)
    love.graphics.setShader(R.depth)
    R.depth:send("dome", F.clip)
    R.depth:send("px", SceneLight.SCALE)
    love.graphics.setBlendMode("none")
    for i = 1, S.n do
        local e = S[i]
        if not e.fn and e.x1 > x0 and e.x0 < x1 and e.y1 > y0 and e.y0 < y1 and e.foot > y0 then
            count = count + 1
            putDepth(e.img, e.quad, e.x, e.y, e.rot, e.sx, e.sy, e.ox, e.oy, e.kx, e.foot, e.side, e.a, e.abs)
        end
    end
    require("src.ui.EnemyEntrance").eachPending(function(e, foot)
        count = count + 1
        putDepth(e.img, e.quad, e.x, e.y, e.r or 0, e.sx, e.sy, e.ox, e.oy, 0, foot, 1, 1, false)
    end)
    love.graphics.pop()
    SceneLight.stats.objects = count
    return count > 0 and R.cObj or nil
end

local function v4(a, b, c, d)
    local t = F.v4
    t[1], t[2], t[3], t[4] = a, b, c, d
    return t
end

function SceneLight.capture()
    if not F.active or L.n == 0 then return end
    local target = love.graphics.getCanvas()
    if not target then return end
    love.graphics.push("all")
    love.graphics.reset()
    love.graphics.setCanvas(R.cScene)
    love.graphics.setBlendMode("none")
    love.graphics.draw(target)
    love.graphics.pop()
    F.captured = true
end

local function relight(target, x, y, w, h)
    local s = SceneLight.SCALE
    local size = F.v2
    size[1], size[2] = R.W, R.H
    drawDepth()
    love.graphics.setCanvas(R.cGeo)
    love.graphics.setShader(R.geo)
    love.graphics.setColor(1, 1, 1, 1)
    R.geo:send("scene", R.cScene)
    R.geo:send("dome", F.clip)
    R.geo:send("size", size)
    R.geo:send("px", s)
    love.graphics.draw(R.cDepth)
    love.graphics.setCanvas(R.cLight)
    love.graphics.clear(0, 0, 0, 0)
    love.graphics.setBlendMode("add", "premultiplied")
    love.graphics.setShader(R.light)
    R.light:send("geo", R.cGeo)
    R.light:send("size", size)
    R.light:send("flatK", SceneLight.FLAT)
    R.light:send("px", s)
    R.light:send("shade", SceneLight.SHADE)
    for i = 1, L.n do
        local l = L[i]
        R.light:send("lp", v4(l.x, l.y, l.g, l.r))
        R.light:send("lc", l.c)
        R.light:send("floorK", l.fk)
        R.light:send("back", l.back)
        local y1 = l.g + l.r * SceneLight.FLAT
        love.graphics.draw(R.white, (l.x - l.r) / s, (l.y - l.r) / s, 0, l.r * 2 / s, (y1 - l.y + l.r) / s)
    end
    F.tx = F.tx or { 0, 0 }
    F.tx[1], F.tx[2] = 1 / R.W, 1 / R.H
    love.graphics.setCanvas(R.cMean)
    love.graphics.setBlendMode("none")
    love.graphics.setShader(R.mean)
    R.mean:send("light", R.cLight)
    R.mean:send("texel", F.tx)
    love.graphics.draw(R.cScene, 0, 0, 0, R.cMean:getWidth() / R.W, R.cMean:getHeight() / R.H)
    love.graphics.setCanvas(target)
    love.graphics.setScissor(x, y, w, h)
    love.graphics.setBlendMode("screen", "premultiplied")
    love.graphics.setShader(R.comp)
    R.comp:send("light", R.cLight)
    R.comp:send("geo", R.cGeo)
    R.comp:send("mean", R.cMean)
    R.comp:send("gain", SceneLight.GAIN)
    F.cell = F.cell or { 0, 0 }
    F.cell[1], F.cell[2] = 1 / R.cGeo:getWidth(), 1 / R.cGeo:getHeight()
    R.comp:send("cell", F.cell)
    love.graphics.draw(R.cScene)
    local sky = F.sky
    if sky and sky.on then
        love.graphics.setShader(R.sky)
        R.sky:send("geo", R.cGeo)
        R.sky:send("size", size)
        R.sky:send("sun", sky.sun)
        R.sky:send("sky", sky.c)
        R.sky:send("disc", sky.disc)
        love.graphics.draw(R.cScene)
    end
    love.graphics.setShader(R.halo)
    R.halo:send("geo", R.cGeo)
    R.halo:send("size", size)
    R.halo:send("dome", F.clip)
    R.halo:send("scene", R.cScene)
    R.halo:send("core", SceneLight.CORE)
    local k = 0.20 * SceneLight.HALO
    for i = 1, L.n do
        local l = L[i]
        local r = l.r * l.h
        if r > 2 then
            R.halo:send("lp", v4(l.x, l.y, l.g, l.r))
            R.halo:send("floorK", l.fk)
            R.halo:send("back", l.back)
            love.graphics.setColor(math.min(1, l.c[1] * k), math.min(1, l.c[2] * k), math.min(1, l.c[3] * k), 1)
            love.graphics.draw(R.white, l.x - r, l.y - r, 0, r * 2, r * 2)
        end
    end
end

function SceneLight.finish(x, y, w, h)
    if not F.active then return end
    F.active = false
    SceneLight.stats.lights = L.n
    if F.captured then
        local target = love.graphics.getCanvas()
        love.graphics.push("all")
        love.graphics.reset()
        relight(target, x, y, w, h)
        love.graphics.pop()
    end
    if F.redirect then
        F.redirect = false
        love.graphics.setCanvas()
        love.graphics.push("all")
        love.graphics.reset()
        love.graphics.setBlendMode("alpha", "premultiplied")
        love.graphics.draw(R.cWorld)
        love.graphics.pop()
    end
end

function SceneLight.count() return L.n end
function SceneLight.at(i) return L[i] end
function SceneLight.lightCanvas() return R.cLight end
SceneLight._R = R

return SceneLight
