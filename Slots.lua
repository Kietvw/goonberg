-- Goonberg Terminal: Goon Slots, the Flight Path Casino's slot machine. Five reels,
-- three rows, nine lines. Play chips only: no gold, nothing to buy with money.
--
-- Your bet covers all nine lines; a line pays left to right for 3, 4 or 5 of a kind,
-- in multiples of the bet per line (bet / 9). On top of that:
--   Goblin Wild (reels 2-4)  stands in for any symbol on a line except Black Lotus
--   Gold coins (scatter)     3/4/5 anywhere pay 2x/5x/20x the bet and start 8/12/20
--                            free spins at the same bet, every win doubled (more coins
--                            in the free spins add more)
--   Lockboxes (reels 1,3,5)  all three: pick 3 of 9 lockboxes for 2x-25x the bet each
--   Goon Jackpot             1% of every bet goes into the pot (it starts at 5,000);
--                            five Black Lotus on a line wins all of it
-- Worked out exactly (tools/tests/test_slots.lua checks it against a long run): about
-- 95% of bets come back from the reels, plus the 1% that goes to the pot.
--
-- Everything a spin pays (free spins, lockboxes, the pot) is worked out and paid the
-- moment you spin, so landing mid-spin can't lose it; the window then plays it out.
---@type string, GoonbergTerminal
local _, FI = ...
local CS = FI.Casino
---@class GT.Slots
local SL = {}
FI.Slots = SL

SL.ROWS, SL.REELS = 3, 5
SL.JACKPOT_SEED = 5000
SL.JACKPOT_SHARE = 0.01

-- id: an item whose icon the symbol shows (or icon: a texture)
SL.LOTUS, SL.WILD, SL.COIN, SL.BOX = 1, 7, 8, 9
SL.SYMBOLS = {
  { id = 13468, name = "Black Lotus",  pays = { [3] = 25, [4] = 100 } }, -- 5: the jackpot
  { id = 12360, name = "Arcanite Bar", pays = { [3] = 15, [4] = 60, [5] = 250 } },
  { id = 14047, name = "Runecloth",    pays = { [3] = 12, [4] = 40, [5] = 150 } },
  { id = 10620, name = "Thorium Ore",  pays = { [3] = 9,  [4] = 25, [5] = 100 } },
  { id = 2589,  name = "Linen Cloth",  pays = { [3] = 5,  [4] = 15, [5] = 60 } },
  { id = 2770,  name = "Copper Ore",   pays = { [3] = 4,  [4] = 10, [5] = 40 } },
  { id = 10646, name = "Goblin Wild",  wild = true },
  { icon = "Interface\\Icons\\INV_Misc_Coin_01", name = "Gold Coin", scatter = true },
  { id = 4632,  name = "Lockbox",      bonus = true },
}
SL.COIN_PAYS = { [3] = 2, [4] = 5, [5] = 20 }   -- times the whole bet
SL.COIN_SPINS = { [3] = 8, [4] = 12, [5] = 20 }
SL.FREE_MULT = 2
SL.BOX_PRIZES = { 2, 3, 3, 4, 5, 6, 8, 12, 25 } -- times the whole bet, 9 lockboxes
SL.BOX_PICKS = 3
SL.MAX_FREE = 200 -- (a free-spin run ends here, however many coins come)

-- The reel strips, top to bottom (each reel stops at a random place on its strip and
-- shows three in a row). No two Lotus, Arcanite, Wilds, coins or lockboxes within two
-- places of each other, so a reel never shows two coins or two lockboxes.
SL.STRIPS = {
  { 2, 6, 5, 5, 5, 9, 2, 6, 4, 6, 5, 3, 3, 1, 3, 8, 4, 4, 6, 6, 4, 5, 6, 1 },
  { 8, 6, 4, 4, 5, 3, 6, 7, 2, 5, 4, 6, 6, 1, 4, 7, 6, 5, 5, 3, 5, 6, 2, 3, 1 },
  { 5, 5, 3, 7, 1, 6, 4, 9, 4, 3, 6, 5, 2, 1, 8, 7, 2, 6, 5, 4, 6, 3, 4, 5, 6, 6 },
  { 4, 2, 5, 8, 3, 3, 2, 6, 4, 6, 4, 6, 1, 3, 7, 1, 5, 6, 7, 6, 5, 4, 5, 6, 5 },
  { 3, 9, 4, 6, 4, 1, 6, 8, 5, 3, 4, 2, 5, 5, 5, 1, 4, 6, 3, 6, 6, 6, 2, 5 },
}

-- The nine lines: the row (1 top, 3 bottom) on each reel
SL.LINES = {
  { 2, 2, 2, 2, 2 },
  { 1, 1, 1, 1, 1 },
  { 3, 3, 3, 3, 3 },
  { 1, 2, 3, 2, 1 },
  { 3, 2, 1, 2, 3 },
  { 1, 1, 2, 3, 3 },
  { 3, 3, 2, 1, 1 },
  { 2, 1, 1, 1, 2 },
  { 2, 3, 3, 3, 2 },
}

function SL.Icon(sym)
  local s = SL.SYMBOLS[sym]
  if not s then return 134400 end
  return s.icon or FI:ItemIcon(s.id)
end

local function data()
  local d = CS:Data()
  d.slots = d.slots or {}
  local s = d.slots
  s.pot = s.pot or SL.JACKPOT_SEED
  return s
end
SL.Data = data
function SL:Pot() return math.floor(data().pot) end

---Where each reel stops: { stop1..stop5 } -> grid[reel][row] = symbol
function SL.Grid(stops)
  local g = {}
  for r = 1, SL.REELS do
    local strip = SL.STRIPS[r]
    g[r] = {}
    for row = 1, SL.ROWS do
      g[r][row] = strip[(stops[r] + row - 2) % #strip + 1]
    end
  end
  return g
end

local function randomStops(rand)
  local stops = {}
  for r = 1, SL.REELS do stops[r] = rand(#SL.STRIPS[r]) end
  return stops
end

---What a grid pays, in multiples of the whole bet (the jackpot apart).
---Returns { lines = { {line, sym, count, mult} }, lineMult, coins, coinMult, boxes, jackpot }
function SL.Evaluate(g)
  local out = { lines = {}, lineMult = 0, coins = 0, boxes = 0, jackpot = false }
  for li, rows in ipairs(SL.LINES) do
    local first = g[1][rows[1]]
    local s = SL.SYMBOLS[first]
    if s and s.pays then
      local n = 1
      for r = 2, SL.REELS do
        local x = g[r][rows[r]]
        if x == first or (SL.SYMBOLS[x].wild and first ~= SL.LOTUS) then n = n + 1 else break end
      end
      if first == SL.LOTUS and n == SL.REELS then
        out.jackpot = true
        out.lines[#out.lines + 1] = { line = li, sym = first, count = n, mult = 0, jackpot = true }
      elseif n >= 3 and s.pays[n] then
        local mult = s.pays[n] / #SL.LINES
        out.lines[#out.lines + 1] = { line = li, sym = first, count = n, mult = mult }
        out.lineMult = out.lineMult + mult
      end
    end
  end
  for r = 1, SL.REELS do
    for row = 1, SL.ROWS do
      local s = SL.SYMBOLS[g[r][row]]
      if s.scatter then out.coins = out.coins + 1 end
      if s.bonus then out.boxes = out.boxes + 1 end
    end
  end
  out.coinMult = SL.COIN_PAYS[out.coins] or 0
  return out
end

-- one round of the reels: the grid, what it shows and pays (chips, before the pot)
local function round(bet, rand, free)
  local stops = randomStops(rand)
  local g = SL.Grid(stops)
  local ev = SL.Evaluate(g)
  local mult = (ev.lineMult + ev.coinMult) * (free and SL.FREE_MULT or 1)
  return { stops = stops, grid = g, eval = ev, win = math.floor(bet * mult + 0.5) }
end

---Shuffle the 9 lockbox prizes; the first BOX_PICKS are what the picks get (the boxes
---are dealt at random, so whichever three you click, you get three random prizes).
function SL.Boxes(rand)
  local p = {}
  for i, v in ipairs(SL.BOX_PRIZES) do p[i] = v end
  for i = #p, 2, -1 do local j = rand(i); p[i], p[j] = p[j], p[i] end
  return p
end

---Spin. Takes the bet, works out everything it leads to and pays it all now.
---Returns nil if the bet can't be covered, else
---{ bet, base = round, free = { rounds }, box = { prizes, win }, jackpot = chips, back }
---(rand: for tests; math.random by default)
function SL:Spin(bet, rand)
  rand = rand or math.random
  if not CS:Take(bet) then return nil end
  local d = data()
  d.pot = d.pot + bet * SL.JACKPOT_SHARE
  local cd = CS:Data()
  cd.spins = (cd.spins or 0) + 1
  local res = { bet = bet, free = {}, back = 0 }
  local function jackpot(r)
    if not r.eval.jackpot then return end
    local pot = math.floor(d.pot)
    r.jackpot = pot
    r.win = r.win + pot
    d.pot = SL.JACKPOT_SEED
    d.jackpots = (d.jackpots or 0) + 1
    d.lastJackpot = { t = time(), chips = pot }
  end
  local base = round(bet, rand, false)
  jackpot(base)
  res.base = base
  local total = base.win
  -- lockboxes: on the reels you paid for, not in free spins
  if base.eval.boxes >= 3 then
    local prizes = SL.Boxes(rand)
    local mult = 0
    for i = 1, SL.BOX_PICKS do mult = mult + prizes[i] end
    res.box = { prizes = prizes, win = bet * mult }
    total = total + res.box.win
  end
  -- free spins, played out now (the window shows them one by one)
  local left = SL.COIN_SPINS[base.eval.coins] or 0
  res.freeAwarded = left
  while left > 0 and #res.free < SL.MAX_FREE do
    left = left - 1
    local r = round(bet, rand, true)
    jackpot(r)
    local more = SL.COIN_SPINS[r.eval.coins] or 0
    r.more = more
    left = left + more
    res.free[#res.free + 1] = r
    total = total + r.win
  end
  res.back = total
  if total > 0 then CS:Pay(total, bet) end
  d.biggest = math.max(d.biggest or 0, total)
  return res
end
