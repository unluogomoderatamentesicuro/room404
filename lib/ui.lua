-- ui.lua: what every screen shares. power on, title strip, alerts, the key card
local U = { room = 5, page = 2, switch = 1, quad = { 5, 7, 12, 6 }, qsel = 1, level = 1, shift = false, boot = 0, flash = 0, turn = 0 }
local X, G, S, A, B, T
U.SW = { "HOLD", "TOUR", "FOLLOW" }
U.names = { "BUILDING MAP", "ROOM MONITOR", "MULTI MONITOR", "EVENT LOG", "NIGHT MODE", "INVESTIGATION", "PLAYBACK", "SYSTEM" }
U.keys = {                             -- e2, e3, k2, k3
  { "ROOM", "VIEW: BUILDING / FLOORS", "OVERLAY", "CONNECT TO ROOM" },
  { "ROOM", "PAN CAMERA AND MIC", "CAMERA / SCOPE / FILE", "RECORD  ON / OFF" },
  { "CHANNEL", "ROOM", "FOUR / SIXTEEN", "SOLO / CONNECT" },
  { "SCROLL", "FILTER", "PRINTER / STRIP CHART", "PLAY TAPE / GO TO ROOM" },
  { "SENSITIVITY", "DWELL TIME", "NIGHT REPORT", "ARM / DISARM" },
  { "MOVE TO ROOM", "TUNE FILTER", "NEXT CASE", "HOLD TO IDENTIFY" },
  { "TAPE", "SPEED", "KEEP   (HOLD: ERASE)", "PLAY / STOP" },
  { "PAGE", "ROOM / SCROLL", "SELF TEST", "TEST TONE" },
}
function U.two(n) return string.format("%02d", n) end
local floor, max, min = math.floor, math.max, math.min

function U.connect(r, quiet)
  if r ~= U.room then U.room = r U.sync = S.t + .38 U.turn = U.turn * .4 if not quiet then engine.click(1) end end
  U.route()
end
function U.route()                     -- which microphones this screen needs
  if U.page == 3 and X.pages[3].route then X.pages[3].route()
  else A.single(U.room) end
end
function U.goto_page(n)
  n = max(1, min(8, n))
  if n == U.page then return end
  local old = X.pages[U.page]
  if old.leave then old.leave() end
  U.page = n U.flip = S.t U.title = S.t
  local p = X.pages[n]
  if p.enter then p.enter() end
  U.route()
  T.set.page = n
end

-- the strip at the top of every diagnostic screen: sixteen inputs, always visible
function U.strip(x, y)
  for i = 1, 16 do
    local R = S.room[i]
    local l = floor(1 + R.level * 16) if l > 13 then l = 13 end
    if R.anom and S.t - R.anom < 20 and G.frame % 8 < 4 then l = 15 end
    local h = 1 + floor(min(1, R.level * 1.5) * 4)
    G.fill(x + (i - 1) * 3, y + 5 - h, 2, h, l)
    if A.direct(i) then G.h(x + (i - 1) * 3, x + (i - 1) * 3 + 1, y + 6, 15) end
  end
end
function U.bar(title)
  G.t(1, 1, title, 12)
  U.strip(48, 0)
  G.tr(127, 1, S.clock(), 7)
  G.h(0, 127, 8, 2)
end
function U.recmark(x, y)
  local on = false
  for i = 1, 2 do if A.decks[i].tape then on = true end end
  if on and G.frame % 16 < 10 then G.fill(x, y + 1, 3, 3, 15) end
  return on
end

-- alerts -------------------------------------------------------------------
function U.alert_band()
  local a = S.alerts[1]
  if not a or S.t - a.t > 4.2 or a.level < 2 then return end
  local s = S.t - a.t
  local y = 56 + (s < .15 and floor((.15 - s) * 50) or 0)
  G.fill(0, y, 128, 8, a.level >= 3 and 13 or 0)
  G.h(0, 127, y, a.level >= 3 and 15 or 5)
  local c = a.level >= 3 and 0 or 13
  if G.frame % 10 < 6 or s > 2 then G.t(2, y + 2, a.level == 4 and "**" or a.level == 3 and "!!" or ">>", c) end
  G.t(13, y + 2, U.two(a.room), c) G.t(24, y + 2, a.text, c)
  if G.w(a.text) < 62 then G.tr(126, y + 2, a.clock, c) end
end

-- the card in the operator's pocket ----------------------------------------
function U.keycard()
  G.dim(0, 0, 128, 64, .25)
  G.fill(6, 4, 116, 56, 0) G.box(6, 4, 116, 56, 5)
  G.fill(6, 4, 116, 9, 12)
  G.t(9, 6, "OPERATOR CARD", 0) G.tr(118, 6, U.names[U.page], 0)
  local k = U.keys[U.page]
  for i = 1, 4 do G.t(10, 9 + i * 7, ({ "E2", "E3", "K2", "K3" })[i], 15) G.t(23, 9 + i * 7, k[i], 9) end
  G.h(10, 117, 43, 2)
  G.t(10, 46, "+E1 LEVEL", 6) G.t(64, 46, "+E2 " .. U.SW[U.switch], 13)
  G.t(10, 53, "+K2 BOOKMARK", 6) G.t(64, 53, "+K3 LAST ALERT", 6)
end
function U.osd()                       -- volume, switcher mode and similar, for a moment
  if U.note and S.t - U.notet < 1.6 then
    local w = #U.note * 6 + 7
    G.fill(64 - w // 2, 26, w, 13, 0) G.box(64 - w // 2, 26, w, 13, 9)
    G.T(64 - w // 2 + 4, 29, U.note, 15)
  end
  if U.title and S.t - U.title < 1.1 then
    local s = U.names[U.page]
    local f = min(1, (S.t - U.title) / .18)
    local w = floor((#s * 6 + 10) * f)
    G.fill(64 - w // 2, 24, w, 15, 0) G.h(64 - w // 2, 64 + w // 2, 24, 8) G.h(64 - w // 2, 64 + w // 2, 38, 8)
    if f == 1 then G.T(64 - G.TW(s) // 2, 28, s, 15)
      for i = 1, 8 do G.fill(44 + i * 4, 41, 3, 2, i == U.page and 15 or 3) end
    end
  end
end
function U.say(s) U.note = s U.notet = S.t end

-- power on -----------------------------------------------------------------
local LINES = { "NORDHAM AUDIO SYSTEMS", "AS-16 SURVEILLANCE   REV C 1979", "", "MEMORY 64K ................. OK", "CLOCK ...................... OK", "TAPE TRANSPORT A B ......... OK", "INPUTS" }
function U.draw_boot(t)
  G.clear()
  if t < .9 then                       -- the tube warms up
    local w = min(64, floor(t * 90))
    G.h(64 - w, 63 + w, 32, 15) if t > .5 then local h = floor((t - .5) * 60) G.static(0, max(0, 32 - h), 128, min(64, h * 2), 0, 7) end
    return
  end
  t = t - .9
  local n = floor(t * 5.5)
  for i = 1, min(#LINES, n) do G.t(3, 1 + (i - 1) * 7, LINES[i], i <= 2 and 13 or 7) end
  if n > #LINES then
    local k = floor((t - #LINES / 5.5) * 11)
    for i = 1, min(16, k) do
      local x, y = 32 + ((i - 1) % 8) * 11, 43 + ((i - 1) // 8) * 7
      if i < 16 then G.t(x, y, U.two(i), 10) else G.fill(x - 1, y - 1, 9, 7, G.frame % 8 < 4 and 13 or 3) G.t(x, y, "16", 0) end
    end
    if k > 18 then G.fill(0, 58, 128, 6, 0) G.t(3, 58, k > 30 and "16: CONNECTED SINCE 09 FEB 1983" or "16: NO CAMERA. NO ROOM. SIGNAL", G.frame % 10 < 7 and 15 or 8) end
  end
  if G.frame % 2 == 0 then G.tube(0, 0, 128, 64, t) end
end
U.BOOT = 7.2

function U.init(x) X = x G, S, A, B, T = x.G, x.S, x.A, x.B, x.T end
return U
