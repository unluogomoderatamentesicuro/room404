-- building map: the whole building in axonometry, or one floor as a plan
local P = { view = 1, over = 1 }
local X, G, S, A, B, T, U
local floor, min, max = math.floor, math.min, math.max
local OV = { "ACTIVITY", "SENSORS", "PATHS" }
local VW = { "BUILDING", "UPPER", "GROUND", "BASEMENT" }
local function iso(x, y, f) return 2 + x * 4.75 + (6 - y) * 2.45, 45.5 + y * 2.55 - f * 17.2 end
local function rect404() local h = B.rooms[B.host()] return { h.cx - 1.2, h.cy - .8, h.cx + 1.2, h.cy + .8 }, h.floor end
local function roomlevel(r)
  local R = S.room[r]
  if P.over == 1 then return min(9, R.level * 13) end
  if P.over == 2 then return max(0, min(9, R.motion * 9)) end
  return A.gain[r] and max(0, min(9, 9.5 + 20 * math.log(max(A.gain[r], .001), 10) / 6)) or 0
end
local function draw_iso()
  local scan = (S.t * 2.2) % 22 - 3
  local names = {}
  for f = 0, 2 do
    -- the slab
    local x0, y0 = iso(0, 0, f) local x1, y1 = iso(14, 0, f) local x2, y2 = iso(14, 6, f) local x3, y3 = iso(0, 6, f)
    G.line(x0, y0, x1, y1, 2, 2) G.line(x1, y1, x2, y2, 2, 2) G.line(x2, y2, x3, y3, 2, 2) G.line(x3, y3, x0, y0, 2, 2)
    if f > 0 then local a, b = iso(14, 6, f) local c, d = iso(14, 6, f - 1) G.line(a, b, c, d, 1, 1) a, b = iso(0, 6, f) c, d = iso(0, 6, f - 1) G.line(a, b, c, d, 1, 1) a, b = iso(14, 0, f) c, d = iso(14, 0, f - 1) G.line(a, b, c, d, 1, 1) end
    for r = 1, 15 do
      local b = B.rooms[r]
      if b.floor == f or r == 13 then
        local q = b.rect
        local ax, ay = iso(q[1] + .12, q[2] + .12, f) local bx, by = iso(q[3] - .12, q[2] + .12, f) local cx, cy = iso(q[3] - .12, q[4] - .12, f) local dx, dy = iso(q[1] + .12, q[4] - .12, f)
        local l = roomlevel(r)
        if l > .4 then G.poly({ ax, ay, bx, by, cx, cy, dx, dy }, l) end
        local e = r == U.room and 15 or (S.room[r].anom and S.t - S.room[r].anom < 30 and G.frame % 8 < 4) and 13 or (S.room[r].motion > .2 and 10) or 4
        G.line(ax, ay, bx, by, e) G.line(bx, by, cx, cy, e) G.line(cx, cy, dx, dy, e) G.line(dx, dy, ax, ay, e)
        if r == U.room and r ~= 13 then local h = 3 + (G.frame % 20) / 10 G.line(ax, ay, ax, ay - h, 8) G.line(bx, by, bx, by - h, 8) G.line(cx, cy, cx, cy - h, 8) G.line(dx, dy, dx, dy - h, 8) end
        local mx, my = iso(b.cx, b.cy, f)
        if r ~= 13 or f == 1 then names[#names + 1] = { floor(mx - 3), floor(my - 2), r, l } end
        if S.room[r].motion > .05 then local k = S.room[r].motion G.ring(mx, my, 6 * (1 - k) + 2, 2 * (1 - k) + 1, floor(k * 15), 16) end
      end
    end
    -- the plane that searches
    if scan > 0 and scan < 14 then local a, b = iso(scan, 0, f) local c, d = iso(scan, 6, f) G.line(a, b, c, d, 6) G.line(a, b, a, b - 3, 3) end
  end
  for _, n in ipairs(names) do local s = n[3] == U.room G.fill(n[1] - 1, n[2], 9, 5, s and 15 or (n[4] > 5 and floor(n[4]) or 0)) G.t(n[1], n[2], U.two(n[3]), (s or n[4] > 5) and 0 or 8) end
  for _, q in ipairs(S.trace) do
    local k = S.t - q.t
    local b = B.rooms[q.r == 16 and B.host() or q.r]
    local x, y = iso(b.cx, b.cy, b.floor)
    local l = floor((1 - k / 2.6) * 13 * q.a)
    if l > 0 then G.ring(x, y, k * 24, k * 9, l, 64) if k > .25 then G.ring(x, y, (k - .25) * 24, (k - .25) * 9, l // 2, 40) end end
  end
  local lit = S.room[16].level > .2 or U.room == 16
  if lit or (floor(S.t * 2) % 23 == 0) then
    local q, f = rect404()
    local l = U.room == 16 and 15 or floor(4 + S.room[16].level * 9)
    local j = (G.frame % 7 == 0) and math.random(-2, 2) or 0
    local h = .5
    local ax, ay = iso(q[1], q[2], f + h) local bx, by = iso(q[3], q[2], f + h) local cx, cy = iso(q[3], q[4], f + h) local dx, dy = iso(q[1], q[4], f + h)
    G.line(ax + j, ay, bx + j, by, l, 1) G.line(bx + j, by, cx + j, cy, l, 1) G.line(cx + j, cy, dx + j, dy, l, 1) G.line(dx + j, dy, ax + j, ay, l, 1)
    local mx, my = iso((q[1] + q[3]) / 2, (q[2] + q[4]) / 2, f + h) G.t(mx - 5 + j, my - 2, "404", l)
  end
end
local function draw_plan(f)
  local K, ox, oy = 8.1, 2, 11
  local function sx(x) return floor(ox + x * K + .5) end
  local function sy(y) return floor(oy + y * 7.4 + .5) end
  for i = 0, 14 do for j = 0, 6 do G.lift(sx(i), sy(j), 1) end end
  local late = {}
  for r = 1, 15 do
    local b = B.rooms[r]
    if b.floor == f or r == 13 then
      local q, R = b.rect, S.room[r]
      local x0, y0, x1, y1 = sx(q[1]), sy(q[2]), sx(q[3]), sy(q[4])
      local l = roomlevel(r)
      if l > .3 then G.poly({ x0 + 1, y0 + 1, x1, y0 + 1, x1, y1, x0 + 1, y1 }, l) end
      G.box(x0, y0, x1 - x0 + 1, y1 - y0 + 1, r == U.room and 15 or 6)
      if r == U.room then G.box(x0 + 1, y0 + 1, x1 - x0 - 1, y1 - y0 - 1, 5) end
      local c = l > 5 and 0 or (r == U.room and 15 or 10)
      late[#late + 1] = function()
      if y1 - y0 > 16 then
        G.T(x0 + 4, y0 + 3, U.two(r), c)
        if x1 - x0 > 38 and P.over ~= 2 then G.t(x0 + 4, y0 + 12, x1 - x0 > 50 and b.short or b.tag, l > 5 and 0 or 6) end
        if P.over == 2 and x1 - x0 > 30 then G.t(x0 + 4, y0 + 12, string.format("%.1f C", R.temp), l > 5 and 0 or 7) end
      else G.t(x0 + 4, y0 + 4, U.two(r), c) local nm = G.w(b.short) < x1 - x0 - 17 and b.short or b.tag if G.w(nm) < x1 - x0 - 16 then G.t(x0 + 15, y0 + 4, nm, l > 5 and 0 or 6) end end
      if r == 13 then for k = 1, 6 do G.h(x0 + 5, x1 - 5, y0 + 12 + k * 2 - 4 + 4, 3) end end
      if R.motion > .05 then G.ring((x0 + x1) / 2 + 4, (y0 + y1) / 2, 3 + (1 - R.motion) * 8, 2 + (1 - R.motion) * 6, floor(R.motion * 15), 24) end
      end
      -- sensor in the corner
      G.px(x1 - 2, y0 + 2, R.motion > .1 and 15 or 4)
    end
  end
  for _, q in ipairs(late) do q() end
  for _, e in ipairs(B.doors) do         -- doors: a gap, and the leaf at its angle
    local a, b = B.rooms[e.a], B.rooms[e.b]
    local same = (a.floor == f or e.a == 13) and (b.floor == f or e.b == 13)
    if e.a == 13 or e.b == 13 then local o = e.a == 13 and b or a same = o.floor == f end
    if same then
      local x0, x1 = max(a.rect[1], b.rect[1]), min(a.rect[3], b.rect[3])
      local y0, y1 = max(a.rect[2], b.rect[2]), min(a.rect[4], b.rect[4])
      if x1 - x0 > y1 - y0 then
        local x, y = sx(x0 + (x1 - x0) * (.32 + (e.id % 3) * .18)), sy(y0)
        G.h(x - 2, x + 2, y, 0) if e.open > .1 then G.line(x - 2, y, x - 2 + floor(4 * (1 - e.open)), y + floor(4 * e.open), 13) else G.h(x - 2, x + 2, y, 3) end
      else
        local x, y = sx(x0), sy((y0 + y1) / 2)
        G.v(x, y - 2, y + 2, 0) if e.open > .1 then G.line(x, y - 2, x + floor(4 * e.open), y - 2 + floor(4 * (1 - e.open)), 13) else G.v(x, y - 2, y + 2, 3) end
      end
    end
  end
  local h = B.rooms[B.host()]
  if h.floor == f and (S.room[16].level > .15 or U.room == 16) and G.frame % 5 > 0 then G.sh(sx(h.cx) - 5, sy(h.cy) - 2, "404", U.room == 16 and 15 or 8) end
  for _, q in ipairs(S.trace) do
    local b = B.rooms[q.r == 16 and B.host() or q.r]
    if b.floor == f or q.r == 13 then local k = S.t - q.t local l = floor((1 - k / 2.4) * 12 * q.a) if l > 0 then G.ring(sx(b.cx), sy(b.cy), k * 34, k * 30, l, 90) end end
  end
end
function P.draw()
  G.clear()
  U.bar("MAP")
  if P.view == 1 then
    draw_iso()
    local R, b = S.room[U.room], B.rooms[U.room]
    local x = 89
    G.v(x - 3, 10, 63, 2)
    G.T2(x + 1, 12, U.two(U.room), 15)
    G.t(x + 25, 13, B.fcode[b.floor] or "?", 9) G.t(x + 25, 20, R.mood == "dormant" and "ZZ" or R.mood == "active" and "!!" or "..", 7)
    G.t(x, 29, b.short, 12)
    local l = floor(R.level * 36) G.fill(x, 36, 37, 3, 1) G.fill(x, 36, min(37, l), 3, 11)
    G.t(x, 41, U.room == 15 and "--" or string.format("%.1f", R.temp), 8) G.tr(126, 41, string.format("%d%%", floor(R.hum)), 6)
    G.t(x, 48, R.motion > .1 and "MOTION" or R.last and (S.t - R.last < 60 and "RECENT" or "QUIET") or "QUIET", R.motion > .1 and 15 or 6)
    if R.last_label and S.t - (R.last or 0) < 90 then local s = R.last_label if G.w(s) > 38 then s = s:sub(1, 9) end G.t(x, 55, s, 9) else G.t(x, 55, OV[P.over]:sub(1, 8), 4) end
  else
    draw_plan(4 - P.view)
    G.t(2, 58, VW[P.view], 7) G.tr(127, 58, U.two(U.room) .. " " .. B.rooms[U.room].tag, 13)
    G.t(40, 58, OV[P.over], 4)
  end
end
local order = { 3, 11, 6, 4, 10, 13, 1, 2, 5, 9, 8, 12, 7, 14, 15, 16 }
function P.enc(n, d)
  if n == 2 then
    local k = 1 for i, r in ipairs(order) do if r == U.room then k = i end end
    k = (k - 1 + d) % 16 + 1
    U.connect(order[k])
    if P.view > 1 then local f = B.rooms[U.room].floor if f <= 2 and U.room ~= 13 then P.view = 4 - f elseif U.room == 16 then P.view = 4 - B.rooms[B.host()].floor end end
  elseif n == 3 then P.view = max(1, min(4, P.view + d)) end
end
function P.key(n, z)
  if z == 0 then return end
  if n == 2 then P.over = P.over % 3 + 1 elseif n == 3 then U.goto_page(2) end
end
function P.init(x) X = x G, S, A, B, T, U = x.G, x.S, x.A, x.B, x.T, x.U end
return P
