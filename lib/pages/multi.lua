-- multi monitor: four rooms heard together, or sixteen watched at once
local P = { view = 1, solo = nil, wsel = 1 }
local X, G, S, A, B, T, U
local floor, min, max = math.floor, math.min, math.max
function P.route()
  if P.view == 1 then
    local l = {}
    for i = 1, 4 do l[i] = (not P.solo or P.solo == i) and 1 or 0 end
    A.quad(U.quad, l)
  else A.quad(P.four or U.quad, { .8, .8, .8, .8 }) end
end
local ft = 0
local function follow()                  -- in the wall, the four audio channels go where something is happening
  if S.t < ft then return end
  ft = S.t + 4
  local l = {}
  for r = 1, 16 do l[r] = { r, (S.t - (S.room[r].last or -999) < 25 and 1 or 0) + S.room[r].level + S.room[r].motion + (A.direct(r) and .35 or 0) + (r == P.wsel and 3 or 0) } end
  table.sort(l, function(a, b) if a[2] == b[2] then return a[1] < b[1] end return a[2] > b[2] end)
  local want, old, new = {}, P.four or U.quad, {}
  for i = 1, 4 do want[l[i][1]] = true end
  for i = 1, 4 do if want[old[i]] then new[i] = old[i] want[old[i]] = nil end end
  for i = 1, 4 do if not new[i] then local r = next(want) if r then new[i] = r want[r] = nil end end end
  P.four = new P.route()
end
local function cell(m, r, x, y, w, h, k)
  local a, b, c = X.pages[2].light(r)
  local R = S.room[r]
  if r == 16 and R.level < .22 and S.t > R.glitch then G.static(x, y, w, h, 0, 5) return end
  local sh
  if S.t < R.glitch then local d = math.random(-6, 6) sh = function(q) return q % 7 < 3 and d or 0 end end
  G.scene(m, 0, (r - 1) * h, x, y, w, h, a * k, b * k, c * k, w > 40 and 1 or 0, sh)
end
function P.draw()
  if P.view == 1 then
    local m = G.quad_layers()
    for i = 1, 4 do
      local r, x, y = U.quad[i], ((i - 1) % 2) * 64, ((i - 1) // 2) * 32
      local R = S.room[r]
      cell(m, r, x, y, 64, 32, (P.solo and P.solo ~= i) and .25 or 1)
      G.sh(x + 3, y + 3, U.two(r) .. " " .. B.rooms[r].short, i == U.qsel and 15 or 12)
      local l = A.lev[i] or 0
      G.fill(x + 3, y + 27, 30, 2, 0) G.fill(x + 3, y + 27, floor(l * 2), 2, l > 12 and 15 or 10)
      if P.solo == i then G.sh(x + 44, y + 26, "SOLO", 15) elseif R.motion > .15 then if G.frame % 8 < 5 then G.sh(x + 37, y + 26, "MOTION", 15) end end
      if R.anom and S.t - R.anom < 15 and G.frame % 8 < 4 then G.box(x + 1, y + 1, 62, 30, 9) end
    end
    G.h(0, 127, 31, 0) G.h(0, 127, 32, 0) G.v(63, 0, 63, 0) G.v(64, 0, 63, 0)
    local x, y = ((U.qsel - 1) % 2) * 64, ((U.qsel - 1) // 2) * 32
    G.glass()
    G.brackets(x + (x > 0 and 1 or 0), y + (y > 0 and 1 or 0), 62, 30, 4, 15)
    G.tube(0, 0, 128, 64, S.t)
  else
    follow()
    local m = G.wall_layers()
    for r = 1, 16 do
      local x, y = ((r - 1) % 4) * 32, ((r - 1) // 4) * 16
      cell(m, r, x, y, 32, 16, 1)
      G.sh(x + 2, y + 2, U.two(r), A.direct(r) and 15 or 10)
      local R = S.room[r]
      local l = floor(min(1, R.level * 1.4) * 10) if l > 1 then G.fill(x + 29, y + 13 - l, 1, l, 14) end
      if R.motion > .15 and G.frame % 8 < 5 then G.brackets(x + 10, y + 4, 10, 8, 1, 15) end
    end
    for i = 1, 3 do G.h(0, 127, i * 16, 0) G.v(i * 32, 0, 63, 0) end
    local x, y = ((P.wsel - 1) % 4) * 32, ((P.wsel - 1) // 4) * 16
    G.box(x, y, 33, 17, G.frame % 12 < 8 and 15 or 6)
    G.tube(0, 0, 128, 64, S.t)
  end
end
function P.enc(n, d)
  if P.view == 1 then
    if n == 2 then U.qsel = (U.qsel - 1 + d) % 4 + 1
    else
      local r = U.quad[U.qsel]
      for _ = 1, 16 do r = (r - 1 + (d > 0 and 1 or -1)) % 16 + 1 local used = false for i = 1, 4 do if i ~= U.qsel and U.quad[i] == r then used = true end end if not used then break end end
      U.quad[U.qsel] = r T.set.quad = U.quad engine.click(1) P.route()
    end
  else
    if n == 2 then P.wsel = (P.wsel - 1 + d) % 16 + 1 else P.wsel = (P.wsel - 1 + d * 4) % 16 + 1 end
    ft = min(ft, S.t + .5)
  end
end
function P.key(n, z)
  if z == 0 then return end
  if n == 2 then P.view = 3 - P.view P.solo = nil P.four = nil ft = 0 U.say(P.view == 1 and "FOUR" or "SIXTEEN") P.route()
  elseif P.view == 1 then P.solo = P.solo ~= U.qsel and U.qsel or nil P.route()
  else U.room = P.wsel U.goto_page(2) end
end
function P.leave() P.solo = nil if P.view == 1 then U.room = U.quad[U.qsel] end end
function P.enter() end
function P.init(x) X = x G, S, A, B, T, U = x.G, x.S, x.A, x.B, x.T, x.U end
return P
