-- gfx.lua: the picture tube. everything is drawn into 8192 numbers and sent to the screen in one piece
local G = {}
local fb = {}
for i = 1, 8192 do fb[i] = 0 end
G.fb = fb
local blank = {}
for i = 1, 8192 do blank[i] = 0 end
local floor, min, max = math.floor, math.min, math.max
G.frame = 0

function G.clear() table.move(blank, 1, 8192, 1, fb) end
function G.px(x, y, l) if x >= 0 and x < 128 and y >= 0 and y < 64 then fb[floor(y) * 128 + floor(x) + 1] = l end end
function G.lift(x, y, l) if x >= 0 and x < 128 and y >= 0 and y < 64 then local k = floor(y) * 128 + floor(x) + 1 if fb[k] < l then fb[k] = l end end end
function G.h(x0, x1, y, l) if y < 0 or y > 63 then return end x0 = max(0, floor(x0)) x1 = min(127, floor(x1)) local k = floor(y) * 128 + 1 for x = x0, x1 do fb[k + x] = l end end
function G.v(x, y0, y1, l) if x < 0 or x > 127 then return end y0 = max(0, floor(y0)) y1 = min(63, floor(y1)) x = floor(x) + 1 for y = y0, y1 do fb[y * 128 + x] = l end end
function G.fill(x, y, w, h, l) for j = floor(y), floor(y + h - 1) do G.h(x, x + w - 1, j, l) end end
function G.box(x, y, w, h, l) G.h(x, x + w - 1, y, l) G.h(x, x + w - 1, y + h - 1, l) G.v(x, y, y + h - 1, l) G.v(x + w - 1, y, y + h - 1, l) end
function G.brackets(x, y, w, h, n, l)
  G.h(x, x + n, y, l) G.v(x, y, y + n, l) G.h(x + w - n, x + w, y, l) G.v(x + w, y, y + n, l)
  G.h(x, x + n, y + h, l) G.v(x, y + h - n, y + h, l) G.h(x + w - n, x + w, y + h, l) G.v(x + w, y + h - n, y + h, l)
end
function G.line(x0, y0, x1, y1, l, dash)
  x0, y0, x1, y1 = floor(x0 + .5), floor(y0 + .5), floor(x1 + .5), floor(y1 + .5)
  local dx, dy = math.abs(x1 - x0), -math.abs(y1 - y0)
  local sx, sy, e, n = x0 < x1 and 1 or -1, y0 < y1 and 1 or -1, dx + dy, 0
  while true do
    if not dash or n % (dash * 2) < dash then if x0 >= 0 and x0 < 128 and y0 >= 0 and y0 < 64 then local k = y0 * 128 + x0 + 1 if fb[k] < l then fb[k] = l end end end
    n = n + 1
    if x0 == x1 and y0 == y1 then break end
    local e2 = 2 * e
    if e2 >= dy then e = e + dy x0 = x0 + sx end
    if e2 <= dx then e = e + dx y0 = y0 + sy end
  end
end
function G.ring(cx, cy, rx, ry, l, n, from, to)
  n = n or 40
  for i = floor((from or 0) * n), floor((to or 1) * n) - 1 do local a = i / n * 6.2832 G.lift(cx + math.cos(a) * rx + .5, cy + math.sin(a) * ry + .5, l) end
end
local BAYER = { 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5 }
-- fill a convex polygon with a fractional level
function G.poly(p, l)
  local y0, y1 = 99, -99
  for i = 2, #p, 2 do y0 = min(y0, p[i]) y1 = max(y1, p[i]) end
  local n = #p // 2
  for y = max(0, floor(y0)), min(63, floor(y1)) do
    local a, b = 999, -999
    local yy = y + .5
    for i = 0, n - 1 do
      local x1, ya, x2, yb = p[i * 2 + 1], p[i * 2 + 2], p[(i + 1) % n * 2 + 1], p[(i + 1) % n * 2 + 2]
      if (ya <= yy and yb > yy) or (yb <= yy and ya > yy) then local x = x1 + (yy - ya) / (yb - ya) * (x2 - x1) a = min(a, x) b = max(b, x) end
    end
    for x = max(0, floor(a + .5)), min(127, floor(b - .5)) do
      local v = floor(l + BAYER[(y % 4) * 4 + x % 4 + 1] / 16)
      local k = y * 128 + x + 1
      if v > fb[k] then fb[k] = v end
    end
  end
end
function G.dim(x, y, w, h, k) for j = max(0, y), min(63, y + h - 1) do local b = j * 128 + 1 for i = b + max(0, x), b + min(127, x + w - 1) do fb[i] = floor(fb[i] * k) end end end
function G.invert(x, y, w, h) for j = max(0, y), min(63, y + h - 1) do local b = j * 128 + 1 for i = b + max(0, x), b + min(127, x + w - 1) do fb[i] = 15 - fb[i] end end end

-- type ---------------------------------------------------------------------
local S3 = { A = "25755", B = "65656", C = "34443", D = "65556", E = "74647", F = "74644", G = "34553", H = "55755", I = "72227", J = "11152", K = "55655", L = "44447", O = "25552", P = "65644", Q = "25563", R = "65655", S = "34216", T = "72222", U = "55557", V = "55552", X = "55255", Y = "55222", Z = "71247",
  ["0"] = "75557", ["1"] = "26227", ["2"] = "61247", ["3"] = "61216", ["4"] = "55711", ["5"] = "74616", ["6"] = "34657", ["7"] = "71122", ["8"] = "75757", ["9"] = "75716",
  ["."] = "00002", [","] = "00024", [":"] = "02020", ["-"] = "00700", ["+"] = "02720", ["/"] = "11244", ["'"] = "22000", ["?"] = "61202", ["!"] = "22202", ["("] = "12221", [")"] = "42224", ["%"] = "51245", ["="] = "07070", ["<"] = "12421", [">"] = "42124", ["*"] = "05250", ["_"] = "00007", ["#"] = "57575", ["^"] = "25000", ["\""] = "55000", ["|"] = "22222", [" "] = "00000" }
local S5 = { M = { 17, 27, 21, 17, 17, 5 }, W = { 17, 17, 21, 27, 17, 5 }, N = { 9, 13, 11, 9, 9, 4 } }
local small, big = {}, {}
for c, s in pairs(S3) do local o = {} for r = 0, 4 do local v = math.tointeger(tonumber(s:sub(r + 1, r + 1))) for b = 0, 2 do if v & (4 >> b) ~= 0 then o[#o + 1] = { b, r } end end end small[c] = { o, 3 } end
for c, s in pairs(S5) do local o, w = {}, s[6] for r = 0, 4 do for b = 0, w - 1 do if s[r + 1] & (1 << (w - 1 - b)) ~= 0 then o[#o + 1] = { b, r } end end end small[c] = { o, w } end
small[" "][2] = 2 small["."][2] = 2 small[":"][2] = 3
local F57 = "0000000000 00005F0000 0007000700 147F147F14 242A7F2A12 2313086462 3649562050 0008070300 001C224100 0041221C00 2A1C7F1C2A 08083E0808 0080703000 0808080808 0000606000 2010080402 3E5149453E 00427F4000 7249494946 2141494D33 1814127F10 2745454539 3C4A494931 4121110907 3649494936 464949291E 0000140000 0040340000 0008142241 1414141414 0041221408 0201590906 3E415D594E 7C1211127C 7F49494936 3E41414122 7F4141413E 7F49494941 7F09090901 3E41415173 7F0808087F 00417F4100 2040413F01 7F08142241 7F40404040 7F021C027F 7F0408107F 3E4141413E 7F09090906 3E4151215E 7F09192946 2649494932 03017F0103 3F4040403F 1F2040201F 3F4038403F 6314081463 0304780403 6159494D43"
do local c = 32 for g in F57:gmatch("%x+") do local o = {} for b = 0, 4 do local v = tonumber(g:sub(b * 2 + 1, b * 2 + 2), 16) for r = 0, 7 do if v & (1 << r) ~= 0 then o[#o + 1] = { b, r } end end end big[string.char(c)] = { o, 5 } c = c + 1 end end
for _, f in ipairs{ small, big } do for _, g in pairs(f) do g.k = {} for i, p in ipairs(g[1]) do g.k[i] = p[2] * 128 + p[1] end end end
local function put(f, x, y, s, l, track)
  x, y = floor(x), floor(y)
  for i = 1, #s do
    local g = f[s:sub(i, i)] or f["?"]
    if x >= 0 and x + g[2] <= 128 and y >= 0 and y <= 56 then
      local b = y * 128 + x + 1
      local k = g.k
      for j = 1, #k do fb[b + k[j]] = l end
    else for _, p in ipairs(g[1]) do G.px(x + p[1], y + p[2], l) end end
    x = x + g[2] + track
  end
  return x
end
function G.w(s) local w = 0 for i = 1, #s do w = w + (small[s:sub(i, i)] or small["?"])[2] + 1 end return w - 1 end
function G.t(x, y, s, l) return put(small, x, y, s, l, 1) end
function G.tr(x, y, s, l) return put(small, x - G.w(s), y, s, l, 1) end
function G.tc(x, y, s, l) return put(small, x - G.w(s) // 2, y, s, l, 1) end
function G.T(x, y, s, l) return put(big, x, y, s, l, 1) end
function G.TW(s) return #s * 6 - 1 end
function G.T2(x, y, s, l)              -- double size
  for i = 1, #s do
    local g = big[s:sub(i, i)] or big["?"]
    for _, p in ipairs(g[1]) do local a, b = x + p[1] * 2, y + p[2] * 2 G.px(a, b, l) G.px(a + 1, b, l) G.px(a, b + 1, l) G.px(a + 1, b + 1, l) end
    x = x + 12
  end
  return x
end
-- a burnt-in caption: black edge, so that it reads over any picture
function G.tag(x, y, s, l) G.fill(x - 1, y - 1, G.w(s) + 2, 7, 0) G.t(x, y, s, l) end
function G.cap(x, y, s, l)
  for dy = -1, 1 do for dx = -1, 1 do if dx ~= 0 or dy ~= 0 then put(big, x + dx, y + dy, s, 0, 1) end end end
  put(big, x, y, s, l, 1)
end
function G.sh(x, y, s, l) put(small, x + 1, y, s, 0, 1) put(small, x, y + 1, s, 0, 1) put(small, x + 1, y + 1, s, 0, 1) put(small, x - 1, y, s, 0, 1) put(small, x, y - 1, s, 0, 1) put(small, x, y, s, l, 1) end

-- pictures -----------------------------------------------------------------
-- three layers of light, eight bits each, composed on the spot
local dir = ""
local cache, order = {}, {}
local function read_pgm(name)
  local f = io.open(dir .. name .. ".pgm", "rb")
  if not f then return nil end
  local s = f:read("*a") f:close()
  local w, h, at = s:match("^P5%s+(%d+)%s+(%d+)%s+%d+%s()")
  if not w then return nil end
  w, h = math.tointeger(tonumber(w)), math.tointeger(tonumber(h))
  local t, n = {}, w * h
  for i = 0, n - 1, 64 do table.move({ s:byte(at + i, at + min(i + 63, n - 1)) }, 1, 64, i + 1, t) end
  return t, w, h
end
G.read_pgm = read_pgm
local function layers(key, names)
  local c = cache[key]
  if c then return c end
  local a, w, h = read_pgm(names[1])
  if not a then a, w, h = {}, 192, 64 for i = 1, w * h do a[i] = 0 end end
  c = { a = a, b = read_pgm(names[2]) or a, c = read_pgm(names[3]) or a, w = w, h = h }
  cache[key] = c
  if #names[1] > 7 then                 -- only a few large pictures stay decoded
    order[#order + 1] = key
    if #order > 5 then cache[table.remove(order, 1)] = nil end
  end
  return c
end
function G.room_layers(r, alt)
  local n = string.format("room_%02d_%d", r, alt and 1 or 0)
  return layers(n, { n .. "a", n .. "b", n .. "c" })
end
function G.quad_layers() return layers("quad", { "quad_a", "quad_b", "quad_c" }) end
function G.wall_layers() return layers("wall", { "wall_a", "wall_b", "wall_c" }) end
function G.init(d) dir = d end
local ENC, OUT, NZ = {}, {}, {}
for i = 0, 3400 do local v = min(1, i / 1023) v = v ^ .56 v = v * (.55 + .45 * v) * 1.0 + .04 * v ENC[i] = floor(min(1, v) * 236) end
for i = -90, 420 do OUT[i] = max(0, min(15, i // 16)) end
for i = 0, 4095 do NZ[i] = floor((math.random() + math.random() - 1) * 18) end
local DI = {}
for y = 0, 3 do DI[y] = {} for x = 0, 3 do DI[y][x] = BAYER[y * 4 + x + 1] end end
local LA, LB, LC = {}, {}, {}
local ka, kb, kc = -1, -1, -1
local function lut(t, k) for v = 0, 255 do t[v] = floor((v / 255) ^ 2 * k * 1023) end end
-- m: layers, sx sy: corner in the picture, x y w h: where on screen, a b c: lamps, infrared, other light
-- shift(row) may displace a line sideways, as a tired horizontal hold does
function G.scene(m, sx, sy, x, y, w, h, a, b, c, grain, shift)
  a, b, c = floor(a * 40) / 40, floor(b * 40) / 40, floor(c * 40) / 40
  if a ~= ka then lut(LA, a) ka = a end
  if b ~= kb then lut(LB, b) kb = b end
  if c ~= kc then lut(LC, c) kc = c end
  local A, Bq, C, sw = m.a, m.b, m.c, m.w
  local n = math.random(0, 4095)
  local g = grain ~= 0
  for r = 0, h - 1 do
    local di = (y + r) * 128 + x
    local s = shift and shift(r) or 0
    local row = r + sy
    local si = row * sw + sx + s
    local d = DI[r & 3]
    n = (n + 977) & 4095
    if s == 0 then
      if g then
        for i = 1, w do local k = si + i fb[di + i] = OUT[ENC[LA[A[k]] + LB[Bq[k]] + LC[C[k]]] + d[i & 3] + NZ[(n + i) & 4095]] end
      else
        for i = 1, w do local k = si + i fb[di + i] = OUT[ENC[LA[A[k]] + LB[Bq[k]] + LC[C[k]]] + d[i & 3]] end
      end
    else
      local lo, hi = row * sw + 1, (row + 1) * sw
      for i = 1, w do local k = si + i
        if k < lo or k > hi then fb[di + i] = 0 else fb[di + i] = OUT[ENC[LA[A[k]] + LB[Bq[k]] + LC[C[k]]] + d[i & 3] + NZ[(n + i) & 4095]] end end
    end
  end
end
function G.static(x, y, w, h, lo, hi, keep)
  local n = math.random(0, 4095)
  local span = hi - lo
  for r = 0, h - 1 do
    local k = (y + r) * 128 + x
    n = (n + 1597) & 4095
    for i = 1, w do local v = NZ[(n + i * 3) & 4095] + 18 if not keep or v > keep then fb[k + i] = lo + v * span // 36 end end
  end
end
-- scan lines, and the bar that climbs slowly when the mains and the camera disagree
function G.tube(x, y, w, h, t)
  local bar = (t * 11) % (h + 40)
  for r = 0, h - 1 do
    local d = bar - r
    local k = (y + r) * 128 + x
    if d > 0 and d < 12 then for i = k + 1, k + w do if fb[i] < 15 and fb[i] > 0 then fb[i] = fb[i] + 1 end end
    elseif r % 2 == 1 then for i = k + 1, k + w do if fb[i] > 1 then fb[i] = fb[i] - 1 end end end
  end
end
-- the glass is curved: the corners are dark
local edge = {}
for y = 0, 63 do for x = 0, 127 do
  local dx, dy = math.abs(x - 63.5) / 64, math.abs(y - 31.5) / 32
  local d = dx ^ 4 * .75 + dy ^ 4 * .6 + dx * dx * dy * dy * .7
  local v = floor(max(0, d - .28) * 7.5 + BAYER[(y % 4) * 4 + x % 4 + 1] / 16)
  if v > 0 then edge[#edge + 1] = y * 128 + x + 1 edge[#edge + 1] = v end
end end
function G.glass() for i = 1, #edge, 2 do local k = edge[i] local v = fb[k] - edge[i + 1] fb[k] = v > 0 and v or 0 end end
function G.band(x, w, y, h, l) for j = y, y + h - 1 do local b = j * 128 + 1 for i = b + max(0, x), b + min(127, x + w - 1) do if fb[i] > l then fb[i] = fb[i] - l else fb[i] = 0 end end end end

-- out ----------------------------------------------------------------------
local rows = {}
local char, unp = string.char, table.unpack
function G.flush()
  G.frame = G.frame + 1
  for y = 0, 63 do rows[y + 1] = char(unp(fb, y * 128 + 1, y * 128 + 128)) end
  screen.poke(0, 0, 128, 64, table.concat(rows))
  screen.update()
end
return G
