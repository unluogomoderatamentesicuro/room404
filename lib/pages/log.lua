-- event log: the printer and the strip chart
local P = { view = 1, pos = 1, filter = 1, feed = 0 }
local X, G, S, A, B, T, U
local floor, min, max = math.floor, math.min, math.max
local F = { "ALL", "TAPED", "ANOMALIES", "MOTION", "VOICE", "THIS ROOM" }
local function pass(e)
  if P.filter == 2 then return e.tape and T.by_id(e.tape) elseif P.filter == 3 then return e.flag == "A" or e.flag == "R" elseif P.filter == 4 then return e.class == "MOTION" or e.class == "FOOTSTEPS" elseif P.filter == 5 then return e.class == "VOICE" or e.class == "RARE" elseif P.filter == 6 then return e.room == U.room end
  return true
end
local list, lt = {}, -1
local function build()
  if lt == S.t then return end
  lt = S.t list = {}
  for _, e in ipairs(T.log) do if pass(e) then list[#list + 1] = e end end
  P.pos = max(1, min(max(1, #list), P.pos))
end
-- a glyph for each class of sound
local ICON = {
  ELECTRICAL = { "00100", "01100", "11111", "00110", "00100" }, AIR = { "01110", "00001", "11110", "00001", "11110" }, PIPES = { "11011", "11011", "01010", "01110", "00100" }, WATER = { "00100", "00100", "01110", "11111", "01110" },
  DOOR = { "11110", "10010", "10110", "10010", "11110" }, FOOTSTEPS = { "01000", "11000", "11010", "00011", "00011" }, IMPACT = { "10101", "01110", "11111", "01110", "10101" }, STRUCTURE = { "10001", "01010", "00100", "01010", "10001" },
  INTERFERENCE = { "10010", "11010", "01011", "01001", "00001" }, MACHINE = { "01110", "10101", "11011", "10101", "01110" }, VOICE = { "01010", "11011", "11011", "11011", "01010" }, MOVEMENT = { "00100", "00010", "11111", "00010", "00100" },
  MOTION = { "01110", "10001", "10101", "10001", "01110" }, RARE = { "00100", "01110", "11111", "01110", "00100" }, SIGNAL = { "00001", "00101", "10101", "10101", "10101" },
}
ICON["SIGNAL 16"] = ICON.SIGNAL
local Q = { "01110", "00010", "00100", "00000", "00100" }
local function icon(x, y, c, l) local m = ICON[c] or Q for r = 1, 5 do for k = 1, 5 do if m[r]:byte(k) == 49 then G.px(x + k - 1, y + r - 1, l) end end end end
local function printer()
  U.bar("LOG")
  P.feed = P.feed + (P.pos - P.feed) * .35
  -- sprocket holes
  local off = floor((P.feed * 9) % 6)
  for y = 10, 63, 6 do G.px(2, y - off + 3, 5) G.px(125, y - off + 3, 5) end
  G.v(5, 9, 63, 2) G.v(122, 9, 63, 2)
  if #list == 0 then G.tc(64, 32, "NO ENTRIES", 6) return end
  for k = -1, 6 do
    local i = floor(P.feed + .5) + k - 1
    local e = list[i]
    if e then
      local y = floor(19 + (i - P.feed) * 9)
      if y > 8 and y < 60 then
        local sel = i == P.pos
        if sel then G.fill(6, y - 2, 116, 9, 12) end
        local c = sel and 0 or (e.flag == "R" and 15 or e.flag == "A" and 12 or (e.old and 5 or 8))
        G.t(8, y, e.clock:sub(1, 5), sel and 0 or 5) G.t(33, y, U.two(e.room), c) icon(44, y, e.class, c)
        local s = e.label while G.w(s) > 58 do s = s:sub(1, -2) end
        G.t(53, y, s, c)
        if e.tape and T.by_id(e.tape) then G.ring(117, y + 2, 2.2, 2.2, c, 14) G.px(117, y + 2, c) elseif e.flag ~= "" then G.tr(119, y, e.flag == "R" and "*" or "!", c) end
      end
    end
  end
  G.fill(0, 55, 128, 9, 0) G.h(0, 127, 55, 3)
  local e = list[P.pos]
  G.t(2, 58, F[P.filter], 9)
  if e then G.tc(72, 58, e.date, 6) G.tr(126, 58, string.format("%d%%", e.conf), e.conf < 50 and 14 or 6) end
end
local function chart()
  U.bar("LOG 24H")
  local now = T.slot()
  for r = 1, 16 do
    local y = 10 + (r - 1) * 3
    G.t(1, 0, "", 0)
    for c = 0, 95 do
      local h = T.hist[now - 95 + c]
      local v = h and h[r]
      local x = 20 + c
      if v then local l = min(15, 4 + v * 2) G.fill(x, y, 1, 2, l) elseif c % 4 == 0 then G.px(x, y + 1, 1) end
    end
    if r == U.room then G.h(14, 18, y, 15) G.h(14, 18, y + 1, 15) G.h(117, 120, y, 8) end
  end
  for _, r in ipairs{ 1, 4, 7, 10, 13, 16 } do G.t(3, 10 + (r - 1) * 3 - (r == 16 and 2 or 1), U.two(r), r == U.room and 15 or 5) end
  local tq = os.date("*t")
  for c = 0, 95 do
    local back = (95 - c) * 15
    local m = (tq.hour * 60 + tq.min - back) % 1440
    if m % 360 < 15 then G.v(20 + c, 9, 57, 2) G.t(17 + c, 58, U.two(m // 60), 6) end
  end
  local tot = 0 for s = now - 95, now do local h = T.hist[s] if h and h[U.room] then tot = tot + h[U.room] end end
  G.sh(20, 58, "", 0) G.tr(127, 58, U.two(U.room), 13)
  local x = 20 + floor(S.t * 12) % 96 G.v(x, 10, 57, 2)
end
function P.draw() build() G.clear() if P.view == 1 then printer() else chart() end end
function P.enc(n, d)
  if P.view == 2 then U.connect((U.room - 1 + d) % 16 + 1) return end
  if n == 2 then P.pos = max(1, min(max(1, #list), P.pos + d)) else P.filter = (P.filter - 1 + d) % #F + 1 P.pos = 1 lt = -1 end
end
function P.key(n, z)
  if z == 0 then return end
  if n == 2 then P.view = 3 - P.view U.say(P.view == 1 and "PRINTER" or "STRIP CHART") return end
  if P.view == 2 then U.goto_page(2) return end
  build()
  local e = list[P.pos]
  if not e then return end
  local tp, k = nil, nil
  if e.tape then tp, k = T.by_id(e.tape) end
  if tp then X.pages[7].select(k) U.goto_page(7) X.pages[7].start()
  else U.connect(e.room) U.goto_page(2) end
end
function P.enter() P.pos = 1 P.feed = 1 lt = -1 end
function P.init(x) X = x G, S, A, B, T, U = x.G, x.S, x.A, x.B, x.T, x.U end
P.icon = icon
return P
