-- The Darkmoon tab: what a deck's eight cards cost against what the deck sells for
-- (after the AH cut), the cost of each prize ticket, and the tab draws its rows and
-- tooltips without errors, with prices and without.
local fi, env = dofile("tools/tests/addon.lua")
local prices = {}
function fi:Price(id) return prices[id] end
function fi:CutRate() return 0.05 end
function fi:CutText() return "5%" end
function fi:ItemName() return nil end
fi.load("Darkmoon")
local DM = fi.Darkmoon

-- --- the data: four decks of eight different cards; every turn-in is whole -------
local seen = {}
assert(#DM.DECKS == 4)
for _, d in ipairs(DM.DECKS) do
  assert(#d.cards == 8 and d.trinket and d.id, d.name)
  for _, c in ipairs(d.cards) do assert(not seen[c], "a card in two decks: " .. c); seen[c] = true end
end
for _, t in ipairs(DM.TURNINS) do
  assert(t.id and t.qty > 0 and t.tickets > 0 and t.level and t.quest and t.kind, t.name)
  assert(not t.repeatable or t.level == 40, "only the level 40 turn-ins repeat: " .. t.name)
end

-- --- decks -------------------------------------------------------------------------
local beasts = DM.DECKS[1]
for i, c in ipairs(beasts.cards) do prices[c] = i * 10000 end -- 1g .. 8g: 36g
prices[beasts.id] = 50 * 10000
local function deck(rows, id) for _, x in ipairs(rows) do if x.id == id then return x end end end
local x = deck(DM:Decks(), beasts.id)
assert(x.cost == 360000 and x.missing == 0)
assert(x.after == 475000, "the AH cut: " .. tostring(x.after))
assert(x.profit == 115000, "profit: " .. tostring(x.profit))
assert(math.abs(x.margin - 115000 / 360000 * 100) < 1e-9)
-- a card with no price: no profit, and it says how many are missing
prices[beasts.cards[3]] = nil
x = deck(DM:Decks(), beasts.id)
assert(x.missing == 1 and x.profit == nil and x.cost == 330000)
-- no price for the deck: no profit either
prices[beasts.cards[3]] = 30000
prices[beasts.id] = nil
x = deck(DM:Decks(), beasts.id)
assert(x.sell == nil and x.after == nil and x.profit == nil)
-- a loss is a loss
prices[beasts.id] = 30 * 10000
assert(deck(DM:Decks(), beasts.id).profit == 285000 - 360000)

-- --- turn-ins ----------------------------------------------------------------------
prices[11404] = 2500 -- Evil Bat Eye: 10 for 20 tickets
local bat
for _, t in ipairs(DM:TurnIns()) do if t.id == 11404 then bat = t end end
assert(bat.cost == 25000 and bat.perTicket == 1250 and bat.qty == 10 and bat.repeatable)
for _, t in ipairs(DM:TurnIns()) do
  if not prices[t.id] then assert(t.cost == nil and t.perTicket == nil and t.name) end
end

-- --- prizes: the cheapest turn-ins for their tickets ---------------------------------
assert(#DM.PRIZES == 10)
for _, p in ipairs(DM.PRIZES) do assert(p.id and p.name and p.tickets > 0 and p.level, p.name) end
local function prize(id) for _, p in ipairs(DM:Prizes()) do if p.id == id then return p end end end
local FLOWER, ORB = 19295, 19426 -- 5 and 1200 tickets
-- only Evil Bat Eyes priced (20 tickets for 25000c, repeatable)
local p = prize(FLOWER)
assert(p.viaTickets == 25000 and p.earned == 20 and #p.plan == 1 and p.plan[1].times == 1)
assert(p.cost == 25000 and p.how == "tickets")
p = prize(ORB)
assert(p.viaTickets == 60 * 25000 and p.plan[1].times == 60 and p.earned == 1200, "1200 tickets: " .. tostring(p.viaTickets))
-- two cheap once-a-visit turn-ins: 1 (paws, 500c) + 4 (pelts, 1000c) tickets beat a bat eye lot for 5
prices[5134], prices[11407] = 100, 200
p = prize(FLOWER)
assert(p.viaTickets == 1500 and p.earned == 5 and #p.plan == 2, "5 tickets: " .. tostring(p.viaTickets))
-- they're once each: 1200 still takes 60 lots of eyes (59 lots + 5 = 1185 is short)
p = prize(ORB)
assert(p.viaTickets == 60 * 25000, "once-only turn-ins counted twice: " .. tostring(p.viaTickets))
-- cheaper on the AH: the AH
prices[FLOWER] = 1000
p = prize(FLOWER)
assert(p.ah == 1000 and p.cost == 1000 and p.how == "ah")
prices[FLOWER] = nil
-- the knapsack against every combination (small cases): each once-only turn-in 0 or 1
-- times, the repeatable ones 0..k times
local function brute(n, rows)
  local best = math.huge
  local function go(i, t, c)
    if c >= best then return end
    if t >= n then best = c; return end
    local x = rows[i]
    if not x then return end
    if not x.cost then return go(i + 1, t, c) end
    local most = x.repeatable and math.ceil(n / x.tickets) or 1
    for k = 0, most do go(i + 1, t + k * x.tickets, c + k * x.cost) end
  end
  go(1, 0, 0)
  return best < math.huge and best or nil
end
math.randomseed(7)
for _ = 1, 40 do
  for _, t in ipairs(DM.TURNINS) do prices[t.id] = math.random() < 0.6 and math.random(1, 5000) or nil end
  local rows = DM:TurnIns()
  for _, n in ipairs({ 1, 5, 12, 40, 50 }) do
    local c, plan, earned = DM:CheapestTickets(n, rows)
    local want = brute(n, rows)
    assert(c == want, ("n=%d: %s, want %s"):format(n, tostring(c), tostring(want)))
    if c then
      local sum, got = 0, 0
      for _, st in ipairs(plan) do
        sum = sum + st.turnin.cost * st.times; got = got + st.turnin.tickets * st.times
        assert(st.turnin.repeatable or st.times == 1, "a once-only turn-in twice")
      end
      assert(sum == c and got == earned and earned >= n)
    end
  end
end
for _, t in ipairs(DM.TURNINS) do prices[t.id] = nil end
prices[11404] = 2500
-- nothing priced: no cost
prices[11404] = nil
assert(prize(FLOWER).viaTickets == nil and prize(FLOWER).cost == nil)
prices[11404] = 2500

-- --- the tab, with stand-in frames ---------------------------------------------------
local function stub()
  return setmetatable({}, { __index = function(_, k)
    if k == "GetHeight" then return function() return 30 end end
    if not k:match("^%u") then return nil end
    return function() return stub() end
  end })
end
env.CreateFrame = function() return stub() end
env.GameTooltip = stub()
env.GameTooltip_Hide = function() end
env.IsModifiedClick = function() return false end
fi.colors = setmetatable({}, { __index = function() return { 1, 1, 1, 1 } end })
local lists = {}
fi.Widgets = setmetatable({
  SIZE = { cell = 13 },
  SortRows = function(rows, key, dir)
    table.sort(rows, function(a, b)
      local va, vb = a[key], b[key]
      if va == nil then return false elseif vb == nil then return true end
      if dir < 0 then return va > vb else return va < vb end
    end)
  end,
  List = function(_, n, _, makeRow, update)
    local l = stub()
    l.makeRow, l.update = makeRow, update
    function l:SetCount(c) self.count = c end
    lists[#lists + 1] = l
    return l
  end,
}, { __index = function() return function() return stub() end end })
function fi:ItemIcon() return 1 end
function fi:ItemQualityColor() return 1, 1, 1 end
function fi:Market() return { lastScan = 0 } end
function fi:MarketName() return "Horde AH" end
fi.Coins = function(c) return tostring(c) .. "c" end
fi.Ago = function() return "now" end
fi.load("UI/Darkmoon")
local D = fi.DarkmoonTab
D:Build(stub())
D:Refresh()
assert(#lists == 3 and lists[1].count == 4 and lists[2].count == #DM.TURNINS and lists[3].count == #DM.PRIZES)
-- cheapest ticket first, the unpriced ones last
assert(D.turnRows[1].id == 11404, "the cheapest ticket isn't first")
assert(D.turnRows[#D.turnRows].perTicket == nil)
-- every row draws, and its tooltip too
-- prices for the prizes' plans, then Prizes in the bottom table
prices[5134], prices[11407] = 100, 200
D.tickets = "prizes"
D:Refresh()
assert(D.prizeRows[1].tickets == 5, "fewest tickets first")
for li, rows in ipairs({ D.deckRows, D.turnRows, D.prizeRows }) do
  local l = lists[li]
  for i = 1, #rows do
    local scripts = {}
    env.CreateFrame = function() local f = stub(); f.SetScript = function(_, ev, fn) scripts[ev] = fn end; return f end
    local r = l.makeRow(stub())
    env.CreateFrame = function() return stub() end
    l.update(r, i)
    scripts.OnEnter(r)
  end
end
print("ok")
