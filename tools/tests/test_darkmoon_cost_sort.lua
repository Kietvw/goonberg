-- The Darkmoon tab's "Cards cost" sort (neon-math-arb #15): a deck with cards not priced
-- shows only what its priced cards cost; sorted by cost, it goes after the decks whose
-- every card is priced (it used to sort as if it were the cheapest). Turn-ins sort by
-- cost as before, the unpriced last.
local fi, env = dofile("tools/tests/addon.lua")
local prices = {}
function fi:Price(id) return prices[id] end
function fi:CutRate() return 0.05 end
function fi:CutText() return "5%" end
function fi:ItemName() return nil end
fi.load("Darkmoon")
local DM = fi.Darkmoon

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
fi.colors = setmetatable({}, { __index = function() return { 1, 1, 1, 1 } end })
fi.Widgets = setmetatable({
  SIZE = { cell = 13 },
  -- (as W.SortRows: by the getter when there is one, empty values last)
  SortRows = function(rows, key, dir, get)
    local function val(r) if get then return get(r) end return r[key] end
    table.sort(rows, function(a, b)
      local va, vb = val(a), val(b)
      if va == nil then return false elseif vb == nil then return true end
      if dir < 0 then return va > vb else return va < vb end
    end)
  end,
  List = function() local l = stub(); function l:SetCount(c) self.count = c end; return l end,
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

-- Beasts: every card at 10g (80g); Portals: 7 cards at 10g, the Ace not priced (70g + ?);
-- Elementals: every card at 12g (96g); Warlords: nothing priced
local beasts, portals, elementals = DM.DECKS[1], DM.DECKS[2], DM.DECKS[3]
for _, c in ipairs(beasts.cards) do prices[c] = 100000 end
for i, c in ipairs(portals.cards) do prices[c] = i > 1 and 100000 or nil end
for _, c in ipairs(elementals.cards) do prices[c] = 120000 end
D.deckSort = { sort = "cost", dir = 1 }
D:Refresh()
local order = {}
for i, x in ipairs(D.deckRows) do order[i] = x.id end
assert(order[1] == beasts.id and order[2] == elementals.id, "the priced decks first, cheapest first")
assert(D.deckRows[3].missing > 0 and D.deckRows[4].missing > 0, "an unpriced deck sorted among the priced")
-- turn-ins by cost: the unpriced last
prices[11404] = 2500
D.turnSort = { sort = "cost", dir = 1 }
D:Refresh()
assert(D.turnRows[1].id == 11404 and D.turnRows[#D.turnRows].cost == nil)
print("ok")
