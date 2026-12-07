-- An item's Profile (opus-math-deals #11, neon-math-deals C10, C18, M9, nit 15):
-- the crafting margin is the Crafting tab's own; "Worth" is at the usual price; a weekly
-- flip that lost money on average isn't the "Best flip"; "Lowest now" says "none
-- listed" only when none are.
local fi, env = dofile("tools/tests/addon.lua")
local now = 1800000000
env.time = function() return now end
fi.db = { repairedImports = true }
fi.load("History")
fi.load("Tooltip") -- (FI.LowestNow)
local items, recipes = {}, {}
local realm = { items = items, recipes = recipes, watch = {} }
function fi:Realm() return realm end
function fi:Item(id) return items[id] end
function fi:ValuePrice(id) local it = items[id]; return it and (it.usual or it.mkt) end
function fi:CutRate() return 0.05 end
function fi:ItemName(id) return "Item " .. id end
fi.colors = setmetatable({}, { __index = function() return { 1, 1, 1 } end })
fi.Widgets = {}
fi.ChartTab = {}
fi.Coins = function(c) return tostring(math.floor(c + 0.5)) .. "c" end
fi.Percent = function(p) return p and ("%+.1f%%"):format(p) or "-" end
fi.ChangeColor = function() return { 1, 1, 1 } end
fi.Number = function(n) return tostring(n) end
fi.GetItemInfo = function() return nil end
fi.GetItemCount = function(_, bank) return bank and 10 or 10 end
fi.Disenchant = { CanDisenchant = function() return false end }
fi.Alerts = { IsWatched = function() return false end }
local evaluate
fi.Crafting = { Evaluate = function(_, rec) return evaluate(rec) end }
local best
fi.Lab = { MIN_DAYS = 1, MIN_EDGE = 3, DAY_FULL = {}, DAY_NAMES = { "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun" },
  Series = function() return { days = { 1, 2, 3 }, price = { 100, 100, 100 } } end,
  WeeklyPattern = function() return {}, nil, 0 end,
  BestWeekly = function() return best end }
fi.load("UI/Profile")
local T = fi.ChartTab

local function panel()
  local p = { rows = {}, title = { SetText = function() end } }
  function p:Set(i, label, value) self.rows[i] = { label, value } end
  function p:Clear() self.rows = {} end
  return p
end
local function text() return { SetText = function(self, s) self.text = s end } end
local prof = { price = panel(), trade = panel(), week = panel(), make = panel(), used = panel(), you = panel() }
prof.week.note, prof.week.flip, prof.week.Layout = text(), text(), function() end
T.frame = { profile = prof }
local function find(p, label)
  for _, r in pairs(p.rows) do if r[1] == label then return r[2] end end
end
local G, S = 10000, 100

-- --- the crafting margin: market 12g, lowest listing 8g, a 9g craft -------------------
-- the Crafting tab: sells at 8g, 7g60s after the cut: -15.6%. Profile said +26.7%.
items[1] = { mkt = 12 * G, min = 8 * G, qty = 5, seen = now - 900, h = {} }
recipes.Me = { Alchemy = { [100] = { o = 1, n = 1, r = { 2, 1 } } } }
evaluate = function() return { cost = 9 * G, complete = true, profit = 760 * S - 9 * G, margin = (760 * S - 9 * G) / (9 * G) * 100 } end
best = { pct = -2, profit = -5, wins = 1, n = 4, buyDow = 1, sellDow = 3 }
T:DrawProfile(1)
assert(find(prof.make, "Crafting margin (after cut)") == "-15.6%", "margin: " .. tostring(find(prof.make, "Crafting margin (after cut)")))
-- a craft that costs nothing has no margin (not +inf)
evaluate = function() return { cost = 0, complete = true, profit = 760 * S } end
T:DrawProfile(1)
assert(find(prof.make, "Crafting margin (after cut)") == nil)

-- --- the best flip: one that lost money on average isn't shown as one -----------------
assert(not prof.week.flip.text:find("Best flip", 1, true), "a losing flip shown: " .. prof.week.flip.text)
best = { pct = 6, profit = 30, wins = 4, n = 5, buyDow = 1, sellDow = 3 }
T:DrawProfile(1)
assert(prof.week.flip.text:find("Best flip", 1, true))

-- --- Worth: at the usual price, not one troll listing ----------------------------------
items[1].usual = 3 * G
T:DrawProfile(1)
assert(find(prof.you, "Worth (usual price)") == tostring(30 * G) .. "c", "worth: " .. tostring(find(prof.you, "Worth (usual price)")))

-- --- Lowest now -------------------------------------------------------------------------
assert(find(prof.price, "Lowest now") == "80000c")
items[1] = { mkt = 12 * G, qty = 500, seen = now - 900, shared = true, h = {} } -- a guildmate's scan
T:DrawProfile(1)
assert(find(prof.price, "Lowest now") == "-", "lowest unknown: " .. tostring(find(prof.price, "Lowest now")))
items[1] = { mkt = 12 * G, qty = 0, seen = now - 9000, goneAt = now - 900, h = {} }
T:DrawProfile(1)
assert(find(prof.price, "Lowest now") == "none listed")

print("ok")
