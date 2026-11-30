-- building.lua: sixteen rooms, the doors, walls, ducts and pipes between them,
-- and how sound finds its way from any room to any microphone.

local B = {}

-- rect: x0 y0 x1 y1 on a floor of 14 by 6. floor: 0 basement, 1 ground, 2 upper
-- ac: size rt damp wet dry pre m1 m2 mamt slap samt      step: what the floor is made of
-- lamp: chance that the room's own lamps are on      glow: level of everything else that shines
-- mood: tendency to wake up       temp, hum: what the sensors should read
B.rooms = {
  { name = "RECEPTION", short = "RECEPTION", tag = "RECEPT", floor = 1, rect = { 0, 3.5, 7, 6 }, step = "tile", lamp = .25, glow = .75, mood = .8, temp = 11.5, hum = 58, bed = .9,
    ac = { 2.6, 1.7, .35, .42, .75, .014, 74, 171, .07, .034, .1 },
    ev = { glass = 3, door = 2, paper = 2, chair = 1, gust = 3, phone = .6, steps = 2, creak = 2, hum = 1, knock = 1 } },
  { name = "SECURITY OFFICE", short = "SECURITY", tag = "SECUR", floor = 1, rect = { 7, 3.5, 11, 6 }, step = "wood", lamp = .15, glow = 1, mood = .9, temp = 17, hum = 41, bed = .8,
    ac = { .8, .28, .5, .2, .95, .003, 118, 262, .08, .02, 0 },
    ev = { radio = 4, data = 2, relay = 4, teletype = 2, chair = 2, hum = 3, murmur = 1.2, keys = 1 } },
  { name = "LABORATORY", short = "LABORATORY", tag = "LAB", floor = 2, rect = { 0, 3.5, 6, 6 }, step = "tile", lamp = .3, glow = .5, mood = .8, temp = 12, hum = 47, bed = .9,
    ac = { 1.7, .95, .22, .36, .82, .008, 96, 310, .06, .021, .05 },
    ev = { glass = 4, motor = 3, relay = 2, drip = 2, data = 1, shimmer = 2, hum = 2, chair = 1 } },
  { name = "ARCHIVE", short = "ARCHIVE", tag = "ARCHIVE", floor = 2, rect = { 0, 0, 4.5, 2 }, step = "wood", lamp = .2, glow = .35, mood = .35, temp = 14, hum = 39, bed = 1,
    ac = { .7, .2, .7, .14, 1, .002, 88, 203, .05, .02, 0 },
    ev = { paper = 5, creak = 4, drag = 2, knock = 1, steps = 1, breath = .4, unknown = .6 } },
  { name = "CORRIDOR A", short = "CORRIDOR A", tag = "CORR A", floor = 1, rect = { 0, 2, 11, 3.5 }, step = "tile", lamp = .75, glow = .6, mood = 1, temp = 12, hum = 52, bed = .8,
    ac = { 1.9, 1.2, .3, .4, .78, .009, 61, 129, .06, .058, .2 },
    ev = { neon = 5, steps = 4, door = 3, pa = .7, trolley = 1, fan = 1, vent = 2, knock = 1 } },
  { name = "CORRIDOR B", short = "CORRIDOR B", tag = "CORR B", floor = 2, rect = { 0, 2, 11, 3.5 }, step = "wood", lamp = .15, glow = .85, mood = .7, temp = 8.5, hum = 63, bed = .9,
    ac = { 2.2, 2, .38, .44, .72, .011, 54, 117, .07, .05, .16 },
    ev = { gust = 5, steps = 3, creak = 3, door = 2, trolley = 1.4, murmur = .8, pa = .4, neon = 1 } },
  { name = "BOILER ROOM", short = "BOILER", tag = "BOILER", floor = 0, rect = { 6, 2.5, 11, 6 }, step = "concrete", lamp = .3, glow = .8, mood = 1, temp = 24, hum = 44, bed = .85,
    ac = { 2, 1.5, .4, .4, .8, .007, 48, 97, .12, .02, .05 },
    ev = { steam = 4, pipe = 4, hammer = 2, motor = 2, creakm = 3, relay = 1, throb = 1, knocklow = 1 } },
  { name = "ELECTRICAL ROOM", short = "ELECTRICAL", tag = "ELECTR", floor = 1, rect = { 6, 0, 11, 2 }, step = "concrete", lamp = .35, glow = .8, mood = .9, temp = 19, hum = 36, bed = .85,
    ac = { 1, .42, .35, .24, .92, .004, 100, 200, .1, .015, .04 },
    ev = { hum = 5, relay = 5, neon = 2, data = 1, fan = 2, radio = 1, throb = 1 } },
  { name = "STORAGE", short = "STORAGE", tag = "STORAGE", floor = 1, rect = { 0, 0, 6, 2 }, step = "concrete", lamp = .2, glow = .5, mood = .5, temp = 9, hum = 61, bed = .9,
    ac = { 1.6, .6, .6, .28, .88, .007, 66, 149, .06, .02, .02 },
    ev = { drag = 4, creak = 3, scrabble = 3, metal = 2, knock = 2, steps = 1, unknown = .6 } },
  { name = "CONFERENCE ROOM", short = "CONFERENCE", tag = "CONFER", floor = 2, rect = { 4.5, 0, 11, 2 }, step = "wood", lamp = .15, glow = .7, mood = .5, temp = 13, hum = 45, bed = .85,
    ac = { 1.3, .48, .6, .22, .92, .005, 71, 160, .05, .02, 0 },
    ev = { chair = 4, murmur = 3, paper = 2, fan = 2, knock = 1.5, glass = 1, vent = 1 } },
  { name = "MEDICAL ROOM", short = "MEDICAL", tag = "MEDICAL", floor = 2, rect = { 6, 3.5, 11, 6 }, step = "tile", lamp = .4, glow = .6, mood = .7, temp = 13.5, hum = 49, bed = .9,
    ac = { 1.4, .9, .2, .34, .84, .006, 112, 290, .06, .018, .06 },
    ev = { curtain = 3, trolley = 3, drip = 3, glass = 2, relay = 1, breath = 1, neon = 2, whisper = .7 } },
  { name = "BASEMENT", short = "BASEMENT", tag = "BASEMNT", floor = 0, rect = { 0, 0, 6, 6 }, step = "wet", lamp = .2, glow = .5, mood = .55, temp = 7, hum = 88, bed = .85,
    ac = { 4.8, 3.8, .45, .5, .62, .022, 31, 43, .12, .07, .06 },
    ev = { drip = 5, pipe = 3, knocklow = 2, drag = 1.5, steps = 2, unknown = 1.4, water = 3, throb = 1 } },
  { name = "STAIRWELL", short = "STAIRWELL", tag = "STAIRS", floor = 1, rect = { 11, 1.5, 14, 4.5 }, step = "metal", lamp = .5, glow = .7, mood = .7, temp = 9, hum = 57, bed = .85,
    ac = { 4, 4.2, .28, .52, .6, .016, 28, 84, .1, .045, .12 },
    ev = { steps = 4, doorheavy = 3, gust = 3, metal = 2, creakm = 2, knock = 1, choir = .4 } },
  { name = "MAINTENANCE", short = "MAINTENANCE", tag = "MAINT", floor = 0, rect = { 6, 0, 11, 2.5 }, step = "concrete", lamp = .4, glow = .5, mood = .9, temp = 15, hum = 55, bed = .85,
    ac = { 1.4, .75, .4, .3, .86, .005, 82, 187, .07, .017, .05 },
    ev = { motor = 4, metal = 3, pipe = 3, water = 3, keys = 1.5, relay = 2, drip = 1, creakm = 1 } },
  { name = "UNKNOWN ROOM", short = "UNKNOWN", tag = "UNKNOWN", floor = 0, rect = { 11, 4.5, 14, 6 }, step = "concrete", lamp = .1, glow = .6, mood = .4, temp = 4, hum = 12, bed = .9,
    ac = { 6, 6, .6, .6, .5, .04, 34, 51, .14, .08, .04 },
    ev = { unknown = 6, bowed = 3, throb = 3, choir = 1.5, breath = 1, knocklow = 2, grains = 2, swell = 2 } },
  { name = "ROOM 404", short = "ROOM 404", tag = "404", floor = 3, rect = { 0, 0, 3, 2 }, step = "tile", lamp = .1, glow = .5, mood = .35, temp = 21, hum = 40, bed = 1,
    ac = { .3, .12, .5, .1, 1, 0, 404, 808, .02, .01, 0 },
    ev = { echo = 5, data = 2, radio = 2, unknown = 2, knock = 1, murmur = .6, chair = .8 } },
}
B.N = 16
B.floors = { [0] = "BASEMENT", "GROUND", "UPPER" }
B.fcode = { [0] = "B", "G", "U" }
for i, r in ipairs(B.rooms) do r.id = i r.cx = (r.rect[1] + r.rect[3]) / 2 r.cy = (r.rect[2] + r.rect[4]) / 2 end

-- passages. the stairwell serves every floor
B.edges = {}
local adj = {}
for i = 1, 16 do adj[i] = {} end
local function edge(a, b, kind, extra)
  local e = { a = a, b = b, kind = kind, open = 0, id = #B.edges + 1 }
  if extra then for k, v in pairs(extra) do e[k] = v end end
  B.edges[#B.edges + 1] = e
  table.insert(adj[a], e) table.insert(adj[b], e)
  return e
end
for _, d in ipairs{ { 1, 5 }, { 2, 5 }, { 5, 9 }, { 5, 8 }, { 5, 13 }, { 6, 3 }, { 6, 11 }, { 6, 4 }, { 6, 10 }, { 6, 13 }, { 3, 11 }, { 1, 2 }, { 12, 7 }, { 12, 14 }, { 14, 13 }, { 7, 14 } } do
  edge(d[1], d[2], "door", (d[1] == 5 or d[1] == 6 or d[1] == 14) and d[2] == 13 and { heavy = true } or nil)
end
B.doors = {}
for _, e in ipairs(B.edges) do B.doors[#B.doors + 1] = e end
for _, d in ipairs{ { 7, 5 }, { 5, 6 }, { 6, 3 }, { 6, 10 }, { 5, 2 }, { 7, 12 } } do edge(d[1], d[2], "duct") end
for _, d in ipairs{ { 7, 11 }, { 7, 3 }, { 14, 9 }, { 12, 15 }, { 14, 12 }, { 7, 1 }, { 14, 11 } } do edge(d[1], d[2], "pipe") end
-- walls and floors follow from the plan
local function over(a0, a1, b0, b1) return math.min(a1, b1) - math.max(a0, b0) end
for i = 1, 15 do for j = i + 1, 15 do
  local p, q = B.rooms[i], B.rooms[j]
  local ox, oy = over(p.rect[1], p.rect[3], q.rect[1], q.rect[3]), over(p.rect[2], p.rect[4], q.rect[2], q.rect[4])
  local stair = i == 13 or j == 13
  if p.floor == q.floor or stair then
    if (ox == 0 and oy > .4) or (oy == 0 and ox > .4) then edge(i, j, "wall") end
  elseif math.abs(p.floor - q.floor) == 1 and ox > .4 and oy > .4 then edge(i, j, "slab") end
end end
B.link = edge(16, 12, "link")
B.adj = adj
B.version = 1

local LOSS = { duct = { 17, 1500 }, pipe = { 19, 750 }, wall = { 27, 420 }, slab = { 29, 230 }, link = { 14, 1700 } }
local function cost(e)
  if e.kind == "door" then return 21 - 13 * e.open, 700 + 5300 * e.open * e.open end
  local l = LOSS[e.kind] return l[1], l[2]
end

-- room 404 has an address only while it is somewhere
function B.move404(host)
  local e = B.link
  for k, v in ipairs(adj[e.b]) do if v == e then table.remove(adj[e.b], k) break end end
  e.b = host table.insert(adj[host], e)
  local h, r = B.rooms[host], B.rooms[16]
  for k = 1, 5 do r.ac[k] = h.ac[k] end
  B.version = B.version + 1
end
function B.host() return B.link.b end

function B.set_door(e, open) e.open = open B.version = B.version + 1 end
function B.door_between(a, b) for _, e in ipairs(adj[a]) do if e.kind == "door" and (e.a == b or e.b == b) then return e end end end
function B.other(e, r) return e.a == r and e.b or e.a end

-- where every sound ends up when it is heard from one room: loss in dB, cutoff in Hz
function B.hear(mic)
  local loss, inv, done = {}, {}, {}
  for i = 1, 16 do loss[i] = 1e9 inv[i] = 0 end
  loss[mic] = 0
  for _ = 1, 16 do
    local u, best = nil, 1e8
    for i = 1, 16 do if not done[i] and loss[i] < best then u, best = i, loss[i] end end
    if not u then break end
    done[u] = true
    for _, e in ipairs(adj[u]) do
      local w = B.other(e, u)
      local c, f = cost(e)
      if loss[u] + c < loss[w] then loss[w] = loss[u] + c inv[w] = inv[u] + 1 / (f * f) end
    end
  end
  local fc = {}
  for i = 1, 16 do fc[i] = inv[i] > 0 and 1 / math.sqrt(inv[i]) or 12000 end
  return loss, fc
end

function B.pan_from(mic, src)
  local a, b = B.rooms[mic == 16 and B.host() or mic], B.rooms[src == 16 and B.host() or src]
  local dx, dy = b.cx - a.cx, b.cy - a.cy
  return dx / (math.abs(dx) + math.abs(dy) * .6 + 1.5)
end

-- rooms that can be walked to
function B.ways(r)
  local t = {}
  for _, e in ipairs(adj[r]) do if e.kind == "door" then t[#t + 1] = { e = e, to = B.other(e, r) } end end
  return t
end
function B.pipes(r)
  local t = {}
  for _, e in ipairs(adj[r]) do if e.kind == "pipe" or e.kind == "duct" then t[#t + 1] = B.other(e, r) end end
  return t
end
function B.path(from, to)
  local prev, q, head = { [from] = 0 }, { from }, 1
  while q[head] do
    local u = q[head] head = head + 1
    if u == to then break end
    for _, w in ipairs(B.ways(u)) do if not prev[w.to] then prev[w.to] = u q[#q + 1] = w.to end end
  end
  if not prev[to] then return {} end
  local p, u = {}, to
  while u ~= from do table.insert(p, 1, u) u = prev[u] end
  return p
end
return B
