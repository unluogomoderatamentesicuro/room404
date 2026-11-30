-- playback: two reels, a counter, the ink of the level recorder
local P = { k = 1, speed = 1, on = false, pos = 0, ang = 0, t0 = 0 }
local X, G, S, A, B, T, U
local floor, min, max = math.floor, math.min, math.max
local SP = { -2, -1, -.5, -.25, .25, .5, .75, 1, 1.5, 2, 4 }
local si = 8
local HX = {} for i = 0, 15 do HX[("0123456789ABCDEF"):byte(i + 1)] = i end
local function cur() return T.tapes[P.k] end
function P.select(k) P.stop() P.k = max(1, min(max(1, #T.tapes), k)) end
function P.start()
  local tp = cur()
  if not tp or (tp.ready or 0) > S.t then return end
  P.on = true P.tp = tp tp.playing = true P.t0 = S.t
  engine.play(tp.path, SP[si], 1, SP[si] < 0 and .98 or 0)
  A.pos = SP[si] < 0 and .98 or 0 P.last = A.pos
  A.set_level(.22)
end
function P.stop()
  if P.on then engine.play_stop(0) P.on = false A.set_level(1) end
  if P.tp then P.tp.playing = nil P.tp = nil end
end
local function reel(cx, cy, full, ang)
  G.ring(cx, cy, 13, 13, 9, 80) G.ring(cx, cy, 12.2, 12.2, 3, 60)
  local r = 4 + full * 7.5
  for q = 4, r, 1 do G.ring(cx, cy, q, q, 2 + floor(q) % 2, 40) end
  G.ring(cx, cy, r, r, 6, 50)
  for k = 0, 2 do local a = ang + k * 2.0944 G.line(cx + math.cos(a) * 4, cy + math.sin(a) * 4, cx + math.cos(a) * 12, cy + math.sin(a) * 12, 7) G.ring(cx + math.cos(a + 1.05) * 8.5, cy + math.sin(a + 1.05) * 8.5, 1.6, 1.6, 0, 8) end
  G.ring(cx, cy, 3, 3, 14, 18) G.px(cx, cy, 15)
end
function P.draw(dt)
  G.clear()
  local tp = cur()
  local p = P.on and A.pos or 0
  if P.on then
    P.ang = P.ang + dt * SP[si] * 3.2
    -- the end of the tape
    if S.t - P.t0 > .8 then
      if (SP[si] > 0 and (p < P.last - .5 or p > .995)) or (SP[si] < 0 and (p > P.last + .5 or p < .004)) then P.stop() p = 0 end
      P.last = p
    end
  end
  reel(16, 17, 1 - p, P.ang) reel(48, 17, p, P.ang * 1.1)
  -- tape path
  G.line(4, 25, 10, 34, 5) G.line(10, 34, 54, 34, 7) G.line(60, 25, 54, 34, 5) G.fill(28, 31, 8, 6, 3) G.box(28, 31, 8, 6, 8) G.px(25, 33, 12) G.px(38, 33, 12)
  if not tp then G.t(70, 8, "NO TAPES", 9) G.t(70, 18, "THE SYSTEM", 5) G.t(70, 25, "RECORDS WHAT", 5) G.t(70, 32, "IT NOTICES.", 5) return end
  G.T(68, 2, string.format("T%04d", tp.id), 15)
  if tp.keep then G.fill(103, 1, 23, 9, 11) G.t(106, 3, "KEEP", 0) end
  G.t(68, 12, U.two(tp.room) .. " " .. B.rooms[tp.room].short, 11)
  local lb = tp.label while G.w(lb) > 59 do lb = lb:sub(1, -2) end G.t(68, 19, lb, tp.kind == "EVENT" and 8 or 14)
  G.t(68, 26, tp.date:sub(1, 6) .. "  " .. tp.clock:sub(1, 5), 5)
  G.t(68, 33, tp.kind, 6)
  -- level recorder
  local e = tp.env or ""
  local n = #e
  G.h(0, 127, 48, 2)
  for x = 0, 127 do
    local v = n > 0 and HX[e:byte(min(n, floor(x / 128 * n) + 1))] or 0
    local past = P.on and x / 128 < p
    G.v(x, floor(48 - v * .55), floor(48 + v * .55), past and 5 or (3 + floor(v * .7)))
  end
  if P.on then local x = floor(p * 127) G.v(x, 39, 57, 15) end
  local sec = floor(p * tp.dur * 10) / 10
  G.t(1, 59, string.format("%04.1f/%04.1f", sec, tp.dur), P.on and 14 or 7)
  G.tc(70, 59, SP[si] < 0 and ("REV " .. -SP[si] .. "X") or (SP[si] .. "X"), SP[si] == 1 and 5 or 13)
  G.tr(127, 59, P.k .. "/" .. #T.tapes, 7)
  if (tp.ready or 0) > S.t then G.sh(44, 46, "REWINDING", 12) end
  if P.down and S.t - P.down > .35 then local f = min(1, (S.t - P.down - .35) / 1.2) G.fill(20, 24, 88, 14, 0) G.box(20, 24, 88, 14, 12) G.fill(22, 26, floor(84 * f), 10, 12) G.tc(64, 29, tp.keep and "KEPT" or "ERASE", f > .5 and 0 or 15)
    if f >= 1 then P.down = nil if tp.keep then U.say("KEPT") else P.stop() T.erase(P.k) P.k = max(1, min(#T.tapes, P.k)) T.save() U.say("ERASED") end end
  end
end
function P.enc(n, d)
  if n == 2 then P.select(P.k + d)
  else
    si = max(1, min(#SP, si + d))
    if P.on then engine.play_set(SP[si], 1) P.last = A.pos end
  end
end
function P.key(n, z)
  if n == 3 and z == 1 then if P.on then P.stop() else P.start() end end
  if n == 2 then
    if z == 1 then P.down = S.t
    elseif P.down then local tp = cur() if tp and S.t - P.down < .35 then tp.keep = not tp.keep U.say(tp.keep and "KEEP" or "NOT KEPT") T.save() end P.down = nil end
  end
end
function P.leave() P.stop() P.down = nil end
function P.enter() if T.tapes[1] and not P.seen then P.seen = true P.k = 1 end P.k = max(1, min(max(1, #T.tapes), P.k)) end
function P.init(x) X = x G, S, A, B, T, U = x.G, x.S, x.A, x.B, x.T, x.U end
return P
