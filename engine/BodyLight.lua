local Debug = require("src.core.Debug")
local SceneGrade = require("engine.SceneGrade")
local ShadowEngine = require("engine.ShadowEngine")

local BodyLight = {}

BodyLight.on = os.getenv("CORPO_LUZ") ~= "0" and os.getenv("CENA_V2") ~= "0"
BodyLight.MAX = 4
BodyLight.CONTACT = { len = 0.14, alpha = 0.70, feet = 0.78 }
BodyLight.CAST = { alpha = 1.12, max = 1.25, min = 0.16, thick = 0.13, fire = 0.55, ambient = 0.20 }
BodyLight.PROP = { from = 120, full = 240, shadow = 32, sun = 0.55, ambient = 0.9 }

local COMMON = [[
extern vec2 size;
float A(Image t, vec2 p) {
    if (p.x < 0.0 || p.y < 0.0 || p.x > size.x || p.y > size.y) return 0.0;
    return step(0.5, Texel(t, p / size).a);
}
float lum(vec3 c) { return dot(c, vec3(0.30, 0.59, 0.11)); }
float glow(vec3 c) {
    float m = max(c.r, max(c.g, c.b));
    return smoothstep(0.74, 0.92, m) * smoothstep(0.45, 0.70, (m - min(c.r, min(c.g, c.b))) / max(m, 0.01));
}
]]

local RELIEF = COMMON .. [[
float Y(Image t, vec2 p, float own) { return A(t, p) > 0.5 ? lum(Texel(t, p / size).rgb) : own; }
vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
    vec2 p = floor(uv * size) + 0.5;
    vec4 c = Texel(tex, p / size);
    if (c.a < 0.5) return vec4(0.5, 0.5, 0.0, 0.0);
    vec2 n = vec2(0.0);
    float full = 0.0;
    for (int i = 0; i < 16; i++) {
        float an = float(i) * 0.392699;
        vec2 d = vec2(cos(an), sin(an));
        for (int k = 1; k <= 7; k++) {
            float r = float(k) * 1.7;
            float o = 1.0 - A(tex, p + d * r);
            n += d * o * (1.25 - float(k) * 0.12);
            full += 1.0 - o;
        }
    }
    n *= 0.040;
    full /= 112.0;
    float y = lum(c.rgb);
    vec2 g1 = vec2(Y(tex, p - vec2(1.0, 0.0), y) - Y(tex, p + vec2(1.0, 0.0), y), Y(tex, p - vec2(0.0, 1.0), y) - Y(tex, p + vec2(0.0, 1.0), y));
    vec2 g2 = vec2(Y(tex, p - vec2(2.5, 0.0), y) - Y(tex, p + vec2(2.5, 0.0), y), Y(tex, p - vec2(0.0, 2.5), y) - Y(tex, p + vec2(0.0, 2.5), y));
    n += g1 * 0.70 + g2 * 0.75;
    float ln = length(n);
    if (ln > 0.96) n *= 0.96 / ln;
    float m = 0.0;
    for (int i = 0; i < 12; i++) {
        float an = float(i) * 2.39996;
        m += Y(tex, p + vec2(cos(an), sin(an)) * (1.2 + float(i) * 0.30), y);
    }
    m /= 12.0;
    float h = clamp(sqrt(clamp((full - 0.30) / 0.70, 0.0, 1.0)) * 0.82 + clamp((y - m) * 0.9, -0.18, 0.18) + 0.10, 0.05, 1.0);
    float cav = clamp((m - y) * 2.6, 0.0, 1.0);
    return vec4(n * 0.5 + 0.5, h, 0.2 + 0.8 * cav);
}
]]

local EMBER = COMMON .. [[
vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
    vec2 p = floor(uv * size) + 0.5;
    vec3 s = vec3(0.0);
    float w = 0.0;
    for (int i = 0; i < 48; i++) {
        float r = sqrt((float(i) + 0.5) / 48.0);
        float an = float(i) * 2.39996;
        vec2 q = p + vec2(cos(an), sin(an)) * r * 17.0;
        float k = 1.0 - r * 0.85;
        w += k;
        if (A(tex, q) > 0.5) { vec3 c = Texel(tex, q / size).rgb; s += c * c * glow(c) * k; }
    }
    return vec4(clamp(s / w * 3.4, 0.0, 1.0), 1.0);
}
]]

local BODY = COMMON .. [[
extern Image relief;
extern Image ember;
extern vec2 rows;
extern vec4 lp[4];
extern vec3 lc[4];
extern float count;
extern vec4 sky;
extern vec2 skyDir;
extern vec3 shadowC;
extern vec3 groundC;
extern vec4 K;
extern vec4 coat;
extern vec4 dirt;
extern float wet;
extern vec3 mat;
float band(float v) { return floor(v * 6.0 + 0.5) / 6.0; }
float hash(float v) { return fract(sin(v * 91.345) * 47453.5453); }
float H(vec2 p) {
    if (p.x < 0.0 || p.y < 0.0 || p.x > size.x || p.y > size.y) return 0.0;
    return Texel(relief, p / size).b;
}
vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
    vec2 p = floor(uv * size) + 0.5;
    vec4 c = Texel(tex, p / size);
    if (c.a < 0.5) return vec4(0.0);
    vec4 R = Texel(relief, p / size);
    vec2 n = R.rg * 2.0 - 1.0;
    vec3 N = vec3(n.x * mat.x, -n.y, sqrt(max(0.05, 1.0 - dot(n, n))));
    float cav = clamp((R.a - 0.2) / 0.8, 0.0, 1.0);
    float hp = R.b * 15.0;
    float y = lum(c.rgb);
    float mx = max(c.r, max(c.g, c.b));
    float sat = (mx - min(c.r, min(c.g, c.b))) / max(mx, 0.01);
    float emis = glow(c.rgb) * mat.z;
    vec3 own = Texel(ember, p / size).rgb;
    vec3 alb = mix(vec3(y), c.rgb * 1.25, 0.65);
    float metal = (1.0 - smoothstep(0.18, 0.42, sat)) * smoothstep(0.20, 0.55, y) * mat.y;
    float gloss = max(metal, wet);

    vec3 add = vec3(0.0);
    float side = 0.0;
    float total = 0.0;
    float hid = 0.0;
    for (int i = 0; i < 4; i++) {
        if (float(i) >= count) break;
        vec3 v = vec3(lp[i].x - sc.x, sc.y - lp[i].y, lp[i].z);
        float d2 = dot(v, v) / (lp[i].w * lp[i].w);
        float win = clamp(1.0 - d2, 0.0, 1.0);
        float att = win * win / (1.0 + 2.4 * d2);
        if (att < 0.004) continue;
        vec3 l = v / max(length(v), 1.0);
        float flatL = max(length(l.xy), 0.05);
        vec2 o = vec2(l.x * mat.x, -l.y) / flatL;
        float rise = max(l.z, 0.12) / flatL;
        float sh = 0.0;
        for (int k = 1; k <= 8; k++) {
            float r = float(k) * 1.9;
            sh = max(sh, smoothstep(0.6, 2.6, H(p + o * r) * 15.0 - hp - rise * r) * (1.0 - float(k) * 0.07));
        }
        float f = dot(N, l);
        side += f * att;
        total += att;
        hid += sh * att;
        float lit = band(clamp(f * 1.15, 0.0, 1.0) * min(1.0, att * 2.8)) * (1.0 - 0.85 * sh);
        float e = (1.0 - A(tex, p + o * 1.5)) * clamp(flatL * 1.4, 0.0, 1.0) * smoothstep(0.25, 0.70, dot(N.xy, l.xy) / flatL);
        vec3 hv = normalize(l + vec3(0.0, 0.0, 1.0));
        float sp = step(0.42, pow(clamp(dot(N, hv), 0.0, 1.0), 22.0)) * gloss * (1.0 - sh) * smoothstep(0.03, 0.25, att);
        add += lc[i] * K.z * (lit * (0.05 + alb) * (1.0 - 0.62 * smoothstep(0.35, 0.85, y)) + e * min(1.0, att * 3.0) * (0.24 + 0.60 * y) + sp * 0.42 * (0.35 + y));
    }

    float t = clamp((p.y - rows.x) / max(rows.y - rows.x, 1.0), 0.0, 1.0);
    vec2 sd = vec2(skyDir.x, -skyDir.y);
    vec2 sk = vec2(skyDir.x * mat.x, skyDir.y);
    float roof = 0.0;
    for (int k = 1; k <= 6; k++) {
        float r = float(k) * 1.8;
        roof = max(roof, smoothstep(0.8, 3.2, H(p + sk * r) * 15.0 - hp - 0.35 * r) * (1.0 - float(k) * 0.09));
    }
    float dark = 0.06 + 0.52 * clamp(-N.y, 0.0, 1.0) + 0.38 * smoothstep(0.50, 1.0, t) + 0.42 * roof + 0.50 * cav;
    dark += (0.18 + 0.80 * min(1.0, total * 2.0)) * clamp(-side / max(total, 0.001), 0.0, 1.0);
    dark += 0.45 * clamp(hid / max(total, 0.05), 0.0, 1.0);
    dark -= 0.40 * lum(own);
    dark = band(clamp(dark, 0.0, 1.0)) * K.y * (0.62 + 0.38 * min(1.0, total * 2.5)) * (1.0 - emis);

    float r1 = 1.0 - A(tex, p + sk * 1.4);
    float r2 = (1.0 - A(tex, p + sk * 2.8)) * (1.0 - r1);
    float up = clamp(dot(N.xy, sd), 0.0, 1.0);
    add += sky.rgb * sky.a * (smoothstep(0.30, 0.80, up) * (r1 * (0.40 + 0.55 * y) + r2 * (0.06 + 0.62 * y)) + band(up) * 0.26 * y) * (1.0 - 0.50 * t) * (1.0 - 0.6 * roof);
    add += groundC * K.w * clamp(-N.y, 0.0, 1.0) * 0.40 * (0.3 + y) * (0.45 + 0.55 * t);
    add += shadowC * y * dark * 0.50;
    add *= 1.0 - 0.9 * max(emis, min(1.0, lum(own) * 1.2));
    add += own * K.x * (0.10 + alb) * (0.45 + 0.55 * clamp(N.z + 0.2, 0.0, 1.0)) * (1.0 - emis);

    float thick = 1.0 + floor(hash(p.x) * 2.6);
    float top = 1.0 - A(tex, p - vec2(0.0, thick));
    float snow = coat.a * top * smoothstep(0.35, 0.65, N.y) * (1.0 - emis) * step(hash(p.x * 1.7 + 3.0), 0.86);
    float mud = dirt.a * smoothstep(0.86, 0.97, t + (hash(p.x + 7.0) - 0.5) * 0.07) * (1.0 - emis);
    vec3 cover = coat.rgb * (0.72 + 0.28 * N.y);
    add = mix(add, cover, snow);
    dark = mix(dark, 1.0, snow);
    add = mix(add, dirt.rgb * (0.35 + 1.1 * y) + add * 0.4, mud);
    dark = mix(dark, max(dark, 0.80), mud);
    return vec4(add * color.a, dark * color.a);
}
]]

local LITE = BODY:gsub("i < 4; i%+%+", "i < 2; i++"):gsub("k <= 8; k%+%+", "k <= 4; k++"):gsub("float%(k%) %* 1%.9", "float(k) * 3.4")
    :gsub("k <= 6; k%+%+", "k <= 3; k++"):gsub("float%(k%) %* 1%.8", "float(k) * 3.4")

local FLAT = COMMON .. [[
extern vec3 tone;
extern float proj;
extern float rough;
extern float air;
extern vec2 rows;
float hash(float v) { return fract(sin(v * 91.345) * 47453.5453); }
vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
    vec2 p = floor(uv * size) + 0.5;
    float t = clamp((p.y - rows.x) / max(rows.y - rows.x, 1.0), 0.0, 1.0);
    if (proj < 0.5) {
        float c = A(tex, p) * color.a * smoothstep(0.35, 0.95, t);
        return vec4(tone * c, c);
    }
    float far = 1.0 - t;
    p.y += (hash(floor(sc.x / 3.0)) - 0.5) * rough * smoothstep(0.02, 0.20, far);
    float r = 0.3 + far * 6.5 + air * 5.0;
    float cov = 0.0;
    for (int i = 0; i < 16; i++) {
        float an = float(i) * 2.39996;
        cov += A(tex, p + vec2(cos(an), sin(an)) * r * sqrt((float(i) + 0.5) / 16.0));
    }
    float a = floor(cov / 16.0 * 6.0 + 0.5) / 6.0 * color.a * mix(1.0, 0.55, far);
    return vec4(tone * a, a);
}
]]

local FEET = COMMON .. [[
extern vec4 at;
extern vec3 tone;
extern float s;
extern float tall;
vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
    vec2 c = floor((sc - at.xy) / s) + at.zw + 0.5;
    float reach = tall * 0.075;
    float hop = max(1.0, tall * 0.145 / 22.0);
    float best = 0.0;
    for (int j = -4; j <= 4; j++) {
        for (int i = 0; i < 22; i++) {
            float up = float(i) * hop;
            if (A(tex, vec2(c.x + float(j) * max(1.0, tall / 110.0), c.y - up)) > 0.5) {
                float gap = max(0.0, at.w - (c.y - up)) / tall;
                float held = 1.0 - smoothstep(0.055, 0.085, gap);
                float fall = max(0.0, 1.0 - max(0.0, c.y - at.w) / reach);
                best += held * fall * mix(1.0, 0.80, clamp(up / (tall * 0.09), 0.0, 1.0));
                break;
            }
        }
    }
    best = smoothstep(0.10, 0.85, best / 9.0);
    float a = floor(best * 6.0 + 0.5) / 6.0 * color.a;
    return vec4(tone * a, a);
}
]]

local CAST = COMMON .. [[
extern Image caster;
extern Image objs;
extern vec2 scr;
extern vec4 at;
extern vec4 way;
extern vec3 tone;
extern float rough;
extern float air;
extern float s;
extern float useObjs;
float hash(float v) { return fract(sin(v * 91.345) * 47453.5453); }
vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
    float tall = way.z;
    float h = (sc.y - at.y) * tall / way.y;
    float h0 = h;
    float k = 1.0;
    vec4 ob = useObjs > 0.5 ? Texel(objs, sc / scr) : vec4(0.0);
    if (ob.a > 0.5) {
        float fy = ob.r * scr.y;
        h0 = (fy - at.y) * tall / way.y;
        if (h0 < 0.0 || h0 > tall) return vec4(0.0);
        h = h0 + max(0.0, fy - sc.y);
        k = 0.85;
    } else {
        h += (hash(floor(sc.x / 3.0)) - 0.5) * rough * s * smoothstep(0.02, 0.20, h / tall);
    }
    float far = clamp(h / tall, 0.0, 1.0);
    vec2 p = vec2((sc.x - at.x - h0 * way.x / tall) / s + at.z, at.w - h / s);
    float r = 0.3 + far * 6.5 + air * 5.0;
    float cov = 0.0;
    for (int i = 0; i < 16; i++) {
        float an = float(i) * 2.39996;
        cov += A(caster, p + vec2(cos(an), sin(an)) * r * sqrt((float(i) + 0.5) / 16.0));
    }
    float a = floor(cov / 16.0 * 6.0 + 0.5) / 6.0 * color.a * mix(1.0, 0.55, far) * k;
    return vec4(tone * a, a);
}
]]

local POOL = [[
vec4 effect(vec4 color, Image tex, vec2 uv, vec2 sc) {
    vec3 c = Texel(tex, uv).rgb;
    float w = smoothstep(0.0, 0.30, uv.x) * smoothstep(1.0, 0.70, uv.x) * smoothstep(0.0, 0.45, uv.y);
    return vec4(c * w * color.a, 1.0);
}
]]

local NONE = { 0, 0, 0, 0 }
local S = { prev = { n = 0 }, hall = { n = 0 }, pick = {}, lp = {}, lc = {}, size = { 1, 1 }, rows = { 0, 1 }, sky = { 0, 0, 0, 0 },
            dir = { 0, -1 }, sh = { 0, 0, 0 }, tone = { 0, 0, 0 }, k = { 1, 0, 0, 0 }, mat = { 1, 1, 1 }, maps = setmetatable({}, { __mode = "k" }), baked = 0 }
for i = 1, BodyLight.MAX do S.lp[i], S.lc[i] = { 0, 0, 0, 1 }, { 0, 0, 0 } end

function BodyLight.remember(L)
    local P = S.prev
    P.n = L.n
    S.frame = (S.frame or 0) + 1
    S.sun = (S.sun or 0) + ((S.lampK or 0) - (S.sun or 0)) * 0.10
    for i = 1, L.n do
        local a, b = L[i], P[i] or { c = {} }
        P[i] = b
        b.x, b.y, b.g, b.r, b.back = a.x, a.y, a.g, a.r, a.back
        b.c[1], b.c[2], b.c[3] = a.c[1], a.c[2], a.c[3]
    end
end

function BodyLight.ready()
    if S.ok == nil then
        local ok, err = pcall(function()
            S.relief = love.graphics.newShader(RELIEF)
            S.ember = love.graphics.newShader(EMBER)
            S.body = love.graphics.newShader(BODY)
            S.lite = love.graphics.newShader(LITE)
            S.flat = love.graphics.newShader(FLAT)
            S.cast = love.graphics.newShader(CAST)
            S.feet = love.graphics.newShader(FEET)
            S.pool = love.graphics.newShader(POOL)
        end)
        S.ok = ok
        if not ok then Debug.warn("[BodyLight] shader falhou: " .. tostring(err)) end
    end
    return S.ok
end

local function maps(img)
    local m = S.maps[img]
    if m then return m end
    local w, h = img:getDimensions()
    m = { relief = love.graphics.newCanvas(w, h, { dpiscale = 1 }), ember = love.graphics.newCanvas(w, h, { dpiscale = 1 }) }
    m.relief:setFilter("nearest", "nearest")
    m.ember:setFilter("nearest", "nearest")
    S.size[1], S.size[2] = w, h
    love.graphics.push("all")
    love.graphics.reset()
    love.graphics.setBlendMode("none")
    for _, k in ipairs({ "relief", "ember" }) do
        love.graphics.setCanvas(m[k])
        love.graphics.clear(0, 0, 0, 0)
        love.graphics.setShader(S[k])
        S[k]:send("size", S.size)
        love.graphics.draw(img)
    end
    love.graphics.pop()
    S.maps[img] = m
    S.baked = S.baked + 1
    return m
end

local function choose(P, cx, cy, foot, h, own, most)
    local pick = S.pick
    local far
    local np = 0
    for i = 1, P.n do
        local l = P[i]
        local r = l.r * 1.45 + h * 0.6
        local dx, dy = l.x - cx, l.y - cy
        local d2 = (dx * dx + dy * dy) / (r * r)
        if d2 < 1 then
            l.w = (1 - d2) * math.max(l.c[1], l.c[2], l.c[3])
            l.reach = r
            l.win = math.min(1, (1 - d2) * 3)
            l.z = l.z0 and l.z0 * h or l.back == 1 and -h * 0.9 or math.max(-h * 0.55, math.min(h * 0.9, (l.g - foot) * 2.2 + h * 0.10))
            l.mine = own and math.abs(dx) < own and math.abs(l.g - foot) < h * 0.12
            if l.mine then
                l.w = l.w * 0.5
                l.z = h * 0.22
            end
            if l.back == 1 then
                l.w = l.w * 0.4
                if not far or l.w > far.w then far = l end
            else
                np = np + 1
                local at = np
                while at > 1 and pick[at - 1].w < l.w do
                    pick[at] = pick[at - 1]
                    at = at - 1
                end
                pick[at] = l
            end
        end
    end
    if far then
        np = np + 1
        local farAt = np
        while farAt > 1 and pick[farAt - 1].w < far.w do
            pick[farAt] = pick[farAt - 1]
            farAt = farAt - 1
        end
        pick[farAt] = far
    end
    local n = math.min(np, most or BodyLight.MAX)
    for i = 1, n do
        local l, a, c = pick[i], S.lp[i], S.lc[i]
        a[1], a[2], a[3], a[4] = l.x, l.y, l.z, l.reach
        local m = math.max(l.c[1], l.c[2], l.c[3], 0.001)
        local k = math.min(1, (m / 2.4) ^ 0.6)
        c[1], c[2], c[3] = l.c[1] / m * k, l.c[2] / m * k, l.c[3] / m * k
    end
    return n
end

local function hallLights(hall, tr)
    local cfg = require("src.ui.InteriorFX").HALLS[hall]
    local D = require("src.data.body_light").halls[hall]
    local H = S.hall
    H.n = 0
    if not cfg or not D or not tr then return H end
    local time = love.timer.getTime()
    local still = _G.gameSettings and _G.gameSettings.reducedMotion
    local function put(q, color, power, z)
        H.n = H.n + 1
        local l = H[H.n] or { c = {} }
        H[H.n] = l
        local k = power * (still and 1 or 0.92 + 0.16 * love.math.noise(time * 3.1, H.n * 9.7))
        l.x, l.y, l.g = tr.ox + (q[1] + q[3] / 2) * tr.scale, tr.oy + (q[2] + q[4] / 2) * tr.scale, 0
        l.r, l.back, l.z0 = tr.dw * D.reach, 0, z
        l.c[1], l.c[2], l.c[3] = color[1] * k, color[2] * k, color[3] * k
    end
    for _, q in ipairs(cfg.flames) do put(q, D.flame, D.power, 0.30) end
    for _, q in ipairs(D.extra or {}) do put(q, D.extraColor or D.flame, D.extraPower or D.power, q[5]) end
    return H
end

local loaded = package.loaded
local function data() return loaded["src.data.body_light"] or require("src.data.body_light") end

local function scene(o)
    local data = data()
    if o.hall then return data.halls[o.hall], hallLights(o.hall, o.hallTr), data.halls.shadow end
    if not SceneGrade.isActive() then return nil end
    S.sh[1], S.sh[2], S.sh[3] = SceneGrade.shadowTint()
    return data[SceneGrade.biome()], S.prev, S.sh
end

function BodyLight.sunK()
    if not BodyLight.on then return 1 end
    return 1 - 0.65 * math.min(1, S.sun or 0)
end

local function project(l, tx, tfoot, tall, hall)
    local C = BodyLight.CAST
    local ground = l.z0 and tfoot - l.z0 * tall * 0.5 or l.g
    local high = math.max(tall * 0.25, ground - l.y)
    local dx, dy = tx - l.x, tfoot - ground
    local dist = math.sqrt(dx * dx + dy * dy * 6)
    local k = high > tall * 1.12 and tall / (high - tall) or 8
    local ox, oy = dx * k, dy * k
    local len = math.sqrt(ox * ox + oy * oy)
    local lim = tall * math.min(C.max, 0.55 + 0.75 * dist / math.max(1, tall))
    if len > lim then ox, oy = ox * lim / len, oy * lim / len end
    if len < tall * C.min then oy = oy + tall * C.min end
    if hall then
        oy = tall * (hall == "air" and -0.13 or math.max(0.24, oy / tall))
    else
        local cx, cy, R = ShadowEngine.getClip()
        local q = R * R - (tx + ox - cx) ^ 2
        if R > 1 and q > 0 then oy = math.max(oy, math.min(0, cy - math.sqrt(q) + 6 - tfoot)) end
    end
    if math.abs(oy) < tall * C.thick then oy = tall * C.thick * (oy < 0 and -1 or 1) end
    local near = math.max(0, 1 - dist / math.max(1, l.reach * 1.15))
    return ox, oy, l.win * math.min(1, near * 1.9) * math.min(1, math.max(l.c[1], l.c[2], l.c[3]) / 1.8)
end

local function gather(n, tx, tfoot, tall, hall, ambient)
    local sum, top = 0, 0
    for i = 1, n do
        local l = S.pick[i]
        l.ox, l.oy, l.a = project(l, tx, tfoot, tall, hall)
        if l.mine then l.a = 0 end
        sum, top = sum + l.a, math.max(top, l.a)
    end
    for i = 1, n do S.pick[i].a = S.pick[i].a / (ambient + sum) end
    return top
end

local function caster(o)
    local M, u = 12, 1 / o.s
    local cw, ch = math.ceil(o.iw * 1.5) + M * 2, math.ceil(o.ih * 1.3) + M * 2
    if not S.caster or S.caster:getWidth() < cw or S.caster:getHeight() < ch then
        if S.caster then S.caster:release() end
        S.caster = love.graphics.newCanvas(cw, ch, { dpiscale = 1 })
        S.caster:setFilter("nearest", "nearest")
    end
    cw, ch = S.caster:getDimensions()
    local mx, my = math.floor((cw - o.iw) / 2), ch - o.ih - M
    love.graphics.push("all")
    love.graphics.reset()
    love.graphics.setCanvas({ S.caster, stencil = false })
    love.graphics.clear(0, 0, 0, 0)
    love.graphics.translate(mx, my)
    love.graphics.scale(u)
    love.graphics.translate(-o.x, -o.y)
    o.fn(1)
    love.graphics.pop()
    return cw, ch, mx, my
end

local function feet(o, floor, touch, cw, ch, mx, my)
    local sh = S.feet
    local rows = o.ih - (o.pad or 0)
    local tall = rows - (o.top or 0)
    local x0, y0 = love.graphics.transformPoint(o.x, floor)
    S.v2 = S.v2 or { 0, 0 }
    S.at = S.at or { 0, 0, 0, 0 }
    S.v2[1], S.v2[2] = cw, ch
    S.at[1], S.at[2], S.at[3], S.at[4] = x0, y0, mx, my + rows
    sh:send("size", S.v2)
    sh:send("at", S.at)
    sh:send("tone", S.tone)
    sh:send("s", o.s)
    sh:send("tall", tall)
    S.block = S.block or love.graphics.newQuad(0, 0, 1, 1, 1, 1)
    love.graphics.setShader(sh)
    love.graphics.push()
    love.graphics.origin()
    love.graphics.setColor(1, 1, 1, BodyLight.CONTACT.feet * touch * (o.alpha or 1))
    local h0, h1 = tall * 0.095 * o.s, tall * 0.08 * o.s
    S.block:setViewport(0, 0, (o.iw + 12) * o.s, h0 + h1, cw, ch)
    love.graphics.draw(S.caster, S.block, x0 - 6 * o.s, y0 - h0)
    love.graphics.pop()
end

local function castShadows(o, L, foot, cw, ch, mx, my)
    local C = BodyLight.CAST
    local floor = o.groundY or foot
    local tall = (o.ih - (o.pad or 0) - (o.top or 0)) * o.s
    local cx = o.x + o.iw * o.s * 0.5
    local tx, ty = love.graphics.transformPoint(cx, foot - tall * 0.5)
    local _, tfoot = love.graphics.transformPoint(cx, floor)
    local n = math.min(3, choose(L, tx, ty, tfoot, o.ih * o.s))
    S.lampK = gather(n, tx, tfoot, tall, o.hall and (o.floating and "air" or true), C.ambient)
    if n == 0 or S.lampK < 0.02 then return end
    local x0, y0 = love.graphics.transformPoint(o.x, floor - o.s)
    local W, H = love.graphics.getDimensions()
    local bx0, by0, bx1, by1 = 1e9, 1e9, -1e9, -1e9
    for i = 1, n do
        local l = S.pick[i]
        l.sx, l.sy = x0 + l.ox * o.height / tall, y0 + (o.hall and 0 or l.oy * o.height / tall)
        local pad = 12 * o.s
        l.x0, l.x1 = l.sx + math.min(0, l.ox) - pad, l.sx + math.max(0, l.ox) + o.iw * o.s + pad
        l.y0, l.y1 = l.sy + math.min(0, l.oy) - pad - (o.hall and 0 or tall * 0.7), l.sy + math.max(0, l.oy) + pad
        if l.a > 0.02 then
            bx0, by0, bx1, by1 = math.min(bx0, l.x0), math.min(by0, l.y0), math.max(bx1, l.x1), math.max(by1, l.y1)
        end
    end
    local objs = not o.hall and require("engine.SceneLight").objects(bx0, by0, bx1, by1) or nil
    local sh = S.cast
    local prev = love.graphics.getShader()
    S.v2 = S.v2 or { 0, 0 }
    S.at, S.way, S.scr = S.at or { 0, 0, 0, 0 }, S.way or { 0, 0, 0, 0 }, S.scr or { 0, 0 }
    S.v2[1], S.v2[2], S.scr[1], S.scr[2] = cw, ch, W, H
    sh:send("size", S.v2)
    sh:send("scr", S.scr)
    sh:send("caster", S.caster)
    sh:send("objs", objs or S.caster)
    sh:send("useObjs", objs and 1 or 0)
    sh:send("tone", S.tone)
    sh:send("rough", o.hall and 0 or 5)
    sh:send("air", o.air)
    sh:send("s", o.s)
    love.graphics.setShader(sh)
    love.graphics.push()
    love.graphics.origin()
    for i = 1, n do
        local l = S.pick[i]
        local a = C.alpha * (o.hall and 0.85 or 1) * l.a * (1 - 0.5 * o.air)
        if a > 0.02 then
            S.at[1], S.at[2], S.at[3], S.at[4] = l.sx, l.sy, mx, my + (foot - o.y) / o.s
            S.way[1], S.way[2], S.way[3] = l.ox, l.oy, tall
            sh:send("at", S.at)
            sh:send("way", S.way)
            love.graphics.setColor(1, 1, 1, math.min(1, a) * (o.alpha or 1))
            love.graphics.rectangle("fill", l.x0, l.y0, l.x1 - l.x0, l.y1 - l.y0)
        end
    end
    love.graphics.pop()
    love.graphics.setShader(prev)
end

function BodyLight.prevCount() return S.prev.n end

function BodyLight.propShadows(x, y, w, tall, ambient)
    if not BodyLight.on or S.prev.n == 0 or tall < BodyLight.PROP.shadow * love.graphics.getHeight() / 1080 then return 0, S.pick, 0 end
    if x + w + tall < 0 or x - w - tall > love.graphics.getWidth() then return 0, S.pick, 0 end
    local n = math.min(2, choose(S.prev, x, y - tall * 0.5, y, tall, w * 0.7, 3))
    return n, S.pick, gather(n, x, y, tall, nil, ambient or 0.32 + (BodyLight.PROP.ambient - 0.32) * math.min(1, tall / (0.22 * love.graphics.getHeight())))
end

local function under(o, floor, k)
    local u = math.max(1, math.floor(o.s))
    local cx = o.x + o.iw * o.s * 0.5
    local base = math.min(o.iw, o.ih) * o.s * (0.30 - 0.08 * o.air)
    local a = 0.27 * k * (1 - 0.45 * o.air) * (o.alpha or 1)
    love.graphics.setShader()
    for ring = 1, 4 do
        local rx = base * (1.25 - ring * 0.20)
        local ry = rx * 0.24
        local rows = math.max(1, math.floor(ry / u + 0.5))
        love.graphics.setColor(S.tone[1] * a, S.tone[2] * a, S.tone[3] * a, a)
        for i = -rows, rows do
            local f = i / (rows + 0.5)
            local half = math.floor(rx * math.sqrt(1 - f * f) / u + 0.5) * u
            if half > 0 then love.graphics.rectangle("fill", math.floor(cx - half), math.floor(floor + i * u), half * 2, u) end
        end
    end
end

function BodyLight.contact(o)
    if not BodyLight.on then return false end
    local D, L, tint = scene(o)
    if not D or not BodyLight.ready() then return false end
    local sh, K = S.flat, BodyLight.CONTACT
    S.rows[1], S.rows[2] = o.top or 0, o.ih - (o.pad or 0)
    for i = 1, 3 do S.tone[i] = tint[i] * 0.10 end
    sh:send("tone", S.tone)
    sh:send("rows", S.rows)
    S.size[1], S.size[2] = o.iw, o.ih
    sh:send("size", S.size)
    sh:send("rough", o.hall and 0 or 5)
    local prev = love.graphics.getShader()
    local bm, am = love.graphics.getBlendMode()
    local foot = o.y + (o.ih - (o.pad or 0)) * o.s
    love.graphics.setShader(sh)
    love.graphics.setBlendMode("alpha", "premultiplied")
    local floor = o.perched and foot or o.groundY or foot
    local tall = math.max(1, (o.ih - (o.pad or 0) - (o.top or 0)) * o.s)
    o.height = math.max(0, floor - foot)
    o.air = math.min(1, o.height / (tall * 0.45))
    local touch = 1 - math.min(1, math.max(0, o.height - o.s) / (tall * 0.05))
    o.touch = touch
    sh:send("proj", 1)
    sh:send("air", o.air)
    local cw, ch, mx, my = caster(o)
    if o.perched then S.lampK = 0 else castShadows(o, L, foot, cw, ch, mx, my) end
    if touch > 0 then feet(o, floor, touch, cw, ch, mx, my) end
    love.graphics.setShader(sh)
    sh:send("proj", 0)
    for k = 1, touch > 0 and 1 or 0 do
        love.graphics.push()
        love.graphics.translate(0, floor - o.s)
        love.graphics.scale(1, -K.len * (k == 1 and 1 or 0.5))
        love.graphics.translate(0, -foot)
        o.fn(K.alpha * 0.6 * touch * (o.alpha or 1))
        love.graphics.pop()
    end
    if touch < 1 and not o.perched then under(o, floor, 1 - touch) end
    if o.img and not o.perched and not data().noGlow[o.id] then
        love.graphics.setShader(S.pool)
        love.graphics.setBlendMode("add", "premultiplied")
        love.graphics.setColor(1, 1, 1, BodyLight.CAST.fire * (D.own or 1) * (1 - 0.7 * o.air) * (o.alpha or 1))
        love.graphics.draw(maps(o.img).ember, o.x, floor + o.ih * o.s * 0.30, 0, o.s, -0.34 * o.s)
    end
    love.graphics.setBlendMode(bm, am)
    love.graphics.setShader(prev)
    love.graphics.setColor(1, 1, 1, 1)
    return true
end

local NOBODY = {}

local sent = {}
local function sendLite(sh, name, v, n)
    local c = sent[name]
    if not c then c = {}; sent[name] = c end
    local same = c.sh == sh
    for i = 1, n do
        if c[i] ~= v[i] then same = false; c[i] = v[i] end
    end
    if same then return end
    c.sh = sh
    sh:send(name, v)
end

local function bind(sh, D, tint, m, n, tx, hall, coat, dirt, wet)
    local W = love.graphics.getWidth()
    local dx = math.max(-0.8, math.min(0.8, (W * D.sunX - tx) / (W * 0.22)))
    local len = math.sqrt(dx * dx + 1)
    S.dir[1], S.dir[2] = dx / len, -1 / len
    local wr = loaded["src.ui.WorldRoad"]
    local day = hall and 0 or math.max(0, math.min(1, 1 - ((wr and wr._timeOfDay) or 1) / 0.6))
    local noon = D.day or D.sky
    for i = 1, 3 do S.sky[i] = D.sky[i] + (noon[i] - D.sky[i]) * day end
    if sh ~= S.lite or S.liteMap ~= m then
        if sh == S.lite then S.liteMap = m end
        sh:send("size", S.size)
        sh:send("relief", m.relief)
        sh:send("ember", m.ember)
    end
    sh:send("count", n)
    if sh == S.lite then
        sendLite(sh, "rows", S.rows, 2)
        sendLite(sh, "sky", S.sky, 4)
        sendLite(sh, "skyDir", S.dir, 2)
        sendLite(sh, "K", S.k, 4)
        sendLite(sh, "mat", S.mat, 3)
        S.wet = S.wet or {}
        if S.wet.sh ~= sh or S.wet.v ~= wet then S.wet.sh, S.wet.v = sh, wet; sh:send("wet", wet) end
        if n > 0 then
            sh:send("lp", unpack(S.lp, 1, n))
            sh:send("lc", unpack(S.lc, 1, n))
        end
    else
        sh:send("rows", S.rows)
        sh:send("lp", unpack(S.lp))
        sh:send("lc", unpack(S.lc))
        sh:send("sky", S.sky)
        sh:send("skyDir", S.dir)
        sh:send("K", S.k)
        sh:send("wet", wet or 0)
        sh:send("mat", S.mat)
    end
    if sh ~= S.lite or S.liteFrame ~= S.frame then
        if sh == S.lite then S.liteFrame = S.frame end
        sh:send("shadowC", tint)
        sh:send("groundC", D.ground)
        sh:send("coat", coat or NONE)
        sh:send("dirt", dirt or NONE)
    end
    local prev = love.graphics.getShader()
    local bm, am = love.graphics.getBlendMode()
    love.graphics.setShader(sh)
    love.graphics.setBlendMode("alpha", "premultiplied")
    return prev, bm, am
end

function BodyLight.draw(o)
    if not BodyLight.on or not o.img then return false end
    local D, L, tint = scene(o)
    if not D or not BodyLight.ready() then return false end
    local tx, ty = love.graphics.transformPoint(o.x + o.iw * o.s * 0.5, o.y + o.ih * o.s * 0.5)
    local _, foot = love.graphics.transformPoint(o.x, o.y + (o.ih - (o.pad or 0)) * o.s)
    local n = choose(L, tx, ty, foot, o.ih * o.s)
    S.size[1], S.size[2] = o.iw, o.ih
    S.rows[1], S.rows[2] = o.top or 0, o.ih - (o.pad or 0)
    S.mat[1], S.mat[2], S.mat[3] = 1, 1, 1
    S.k[1], S.k[2], S.k[3], S.k[4] = (D.own or 1) * (data().noGlow[o.id] and 0 or 1), D.shade, D.lamp, D.bounce
    S.sky[4] = D.rim
    local prev, bm, am = bind(S.body, D, tint, maps(o.img), n, tx, o.hall, D.coat, not o.floating and D.dirt, D.wet)
    o.fn(o.alpha or 1)
    love.graphics.setBlendMode(bm, am)
    love.graphics.setShader(prev)
    love.graphics.setColor(1, 1, 1, 1)
    return true
end

function BodyLight.warm(kind, img)
    if not BodyLight.on or not img or data().props[kind] == false or not BodyLight.ready() then return end
    maps(img)
end

function BodyLight.prop(kind, img, quad, x, y, rot, sx, sy, ox, foot, kx, fimg)
    if not BodyLight.on or not img then return false end
    local P, h = BodyLight.PROP, foot * math.abs(sy)
    local M = data().props[kind]
    if M == nil then M = data().props.default end
    if not M then return false end
    local H = love.graphics.getHeight()
    local k = (h * 1080 / H - (M.from or P.from)) / ((M.full or P.full) - (M.from or P.from))
    if k <= 0 then return false end
    local iw, ih = img:getDimensions()
    local half = iw * math.abs(sx) * 0.5
    local tx, tfoot = love.graphics.transformPoint(x, y)
    local left, top = love.graphics.transformPoint(x, y - h)
    if left + half < 0 or left - half > love.graphics.getWidth() or top > H then return false end
    local D, L, tint = scene(NOBODY)
    if not D or not BodyLight.ready() then return false end
    local r, g, b, a = love.graphics.getColor()
    local n = choose(L, tx, tfoot - h * 0.5, tfoot, h, iw * math.abs(sx) * 0.7, 2)
    S.size[1], S.size[2] = iw, ih
    S.rows[1], S.rows[2] = 0, foot
    S.mat[1], S.mat[2], S.mat[3] = sx < 0 and -1 or 1, M.metal or 0, M.glow or 0
    S.k[1], S.k[2], S.k[3], S.k[4] = M.glow or 0, D.shade * M.shade, D.lamp * M.lamp, D.bounce * 0.6
    S.sky[4] = D.rim * M.rim
    local prev, bm, am = bind(S.lite, D, tint, maps(img), n, tx, nil, nil, nil, (D.wet or 0) * (M.wet or 0))
    love.graphics.setColor(1, 1, 1, a * math.min(1, k))
    if quad then
        love.graphics.draw(fimg or img, quad, x, y, rot or 0, sx, sy, ox, foot, kx or 0, 0)
    else
        love.graphics.draw(fimg or img, x, y, rot or 0, sx, sy, ox, foot, kx or 0, 0)
    end
    love.graphics.setBlendMode(bm, am)
    love.graphics.setShader(prev)
    love.graphics.setColor(r, g, b, a)
    BodyLight.stats.props = BodyLight.stats.props + 1
    return true
end

BodyLight.stats = { props = 0 }
BodyLight._S = S

return BodyLight
