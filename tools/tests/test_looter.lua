-- GoonbergLooter: off by default, /goon looter commands, Goonberg pricing (usual worth,
-- market price, random suffix, vendor fallback, grey/BoP vendor-only, optional AH cut),
-- CHAT_MSG_LOOT & CHAT_MSG_MONEY parsing, timer pause/resume/reload grace, safe 12-item
-- grey vendor selling, and the floating UI builds and draws without errors.
local fi, env = dofile("tools/tests/addon.lua")

local now = 1000000
env.time = function() return now end
env.UnitName = function() return "Farmer" end
env.GetRealmName = function() return "Doomhowl" end
env.C_Timer = { After = function(_, fn) fn() end }
env.ITEM_QUALITY_COLORS = {
  [0] = { r = 0.62, g = 0.62, b = 0.62 },
  [1] = { r = 1, g = 1, b = 1 },
  [2] = { r = 0.12, g = 1, b = 0 },
  [3] = { r = 0, g = 0.44, b = 0.87 },
  [4] = { r = 0.64, g = 0.21, b = 0.93 },
}

-- Core helpers used by Looter.lua and UI/Looter.lua
fi.db = { settings = {}, realms = {} }
fi.settings = fi.db.settings
fi.colors = setmetatable({}, { __index = function() return { 1, 1, 1, 1 } end })
function fi.Readable(msg) return type(msg) == "string" end
function fi:ItemIDFromLink(link)
  if type(link) ~= "string" then return nil end
  local id = link:match("|Hitem:(%d+)") or link:match("item:(%d+)")
  return id and tonumber(id)
end
function fi:CutRate() return 0.05 end
function fi:CutText() return "5%" end
function fi:MarketName() return "Horde AH" end
function fi.Money(c) return tostring(math.floor((c or 0) + 0.5)) .. "c" end
function fi.Coins(c) return fi.Money(c) end
function fi.ParseMoney(s)
  if s == "1g" then return 10000 end
  if s == "50s" then return 5000 end
  return tonumber(s) and math.floor(tonumber(s) * 10000) or nil
end
function fi:Debounce(_, _, fn) fn() end
function fi.LastBag() return 0 end

-- Mock item database + Goonberg prices
local itemInfo = {
  [13468] = { "Black Lotus", 4, 2500, 0 },           -- epic tradeable, vendor 25s
  [2589]  = { "Linen Cloth", 1, 13, 0 },             -- common tradeable, vendor 13c
  [4865]  = { "Ruined Pelt", 0, 500, 0 },            -- poor/grey, vendor 5s
  [19019] = { "Bind on Pickup Sword", 4, 50000, 1 }, -- BoP epic, vendor 5g
  [14175] = { "Buccaneer's Vest", 2, 1200, 2 },      -- BoE green with random suffix
  [99999] = { "Unpriced Trinket", 2, 3000, 2 },      -- no AH price -> vendor fallback
}
fi.GetItemInfo = function(arg)
  local id = type(arg) == "number" and arg or fi:ItemIDFromLink(arg)
  local e = id and itemInfo[id]
  if not e then return nil end
  return e[1], "|Hitem:" .. id .. ":::::::|h[" .. e[1] .. "]|h", e[2], 60, 1, "Misc", "Misc", 20, "", 134400, e[3], 0, 0, e[4]
end
function fi:ItemName(id) return itemInfo[id] and itemInfo[id][1] or ("Item " .. id) end
function fi:ItemIcon() return 134400 end
function fi:ItemLink(id) return "|Hitem:" .. id .. ":::::::|h[" .. self:ItemName(id) .. "]|h" end

local marketPrices = { [13468] = 600000, [2589] = 150, [4865] = 999999, [19019] = 999999, [14175] = 20000 }
local valuePrices  = { [13468] = 500000, [2589] = 100, [4865] = 999999, [19019] = 999999, [14175] = 15000 }
local realm = {
  items = {},
  sfx = {
    [14175] = {
      [765] = { n = "Buccaneer's Vest of the Owl", mkt = 85000, h = { 1, 70000, 2, 80000, 3, 90000 } },
    },
  },
}
function fi:Realm() return realm end
function fi:Price(id) return marketPrices[id] end
function fi:ValuePrice(id) return valuePrices[id] end
fi.Suffix = {
  FromLink = function(link)
    if type(link) ~= "string" then return nil end
    local s = link:match("item:%d+:%d*:%d*:%d*:%d*:%d*:(%-?%d+)")
    s = s and tonumber(s)
    return (s and s ~= 0) and s or nil
  end,
  Variants = function(_, r, id) return r and r.sfx and r.sfx[id] end,
  Value = function(_, v) return v and v.h and 80000 or nil end,
}

fi.load("Looter")
local LT = fi.Looter

-- 1. Off by default: ignores loot and money events while disabled
assert(not LT:Enabled(), "GoonbergLooter must be off by default")
fi:Fire("CHAT_MSG_LOOT", "You receive loot: |cff0070dd|Hitem:13468::::::::60:::::|h[Black Lotus]|h|r.")
fi:Fire("CHAT_MSG_MONEY", "You loot 1 Gold, 50 Silver, 25 Copper")
assert(LT:Summary().total == 0 and not LT:IsRunning(), "loot tracked while disabled")

-- 2. /goon looter toggles on, and tracks loot + raw gold + auto-starts timer
LT:Command("")
assert(LT:Enabled(), "/goon looter should toggle on")

-- ParseLoot ignores non-self and malformed lines
assert(LT.ParseLoot("Alice receives loot: |Hitem:13468::::::::60:::::|h[Black Lotus]|h.") == nil)
assert(LT.ParseLoot("You create: |Hitem:2589::::::::60:::::|h[Linen Cloth]|h.") == nil)
assert(LT.ParseLoot(12345) == nil)
assert(LT.ParseMoney("You loot 2 Gold, 10 Silver, 5 Copper") == 21005)
assert(LT.ParseMoney("Your share of the loot is 45 Silver, 12 Copper.") == 4512)

-- Loot a Black Lotus (usual worth 50g, market 60g), 4 Linen Cloth (1s worth each),
-- 2 Ruined Pelts (grey -> vendor 5s each, NOT AH 99g), 1 BoP sword (vendor 5g),
-- 1 suffixed Buccaneer's Vest of the Owl (suffix value 8g), 1 Unpriced Trinket (vendor 30s),
-- and 2g raw gold
fi:Fire("CHAT_MSG_LOOT", "You receive loot: |cffa335ee|Hitem:13468::::::::60:::::|h[Black Lotus]|h|r.")
assert(LT:IsRunning(), "first loot should auto-start timer")
fi:Fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:2589::::::::60:::::|h[Linen Cloth]|h|rx4.")
fi:Fire("CHAT_MSG_LOOT", "You receive loot: |cff9d9d9d|Hitem:4865::::::::60:::::|h[Ruined Pelt]|h|rx2.")
fi:Fire("CHAT_MSG_LOOT", "You receive loot: |cffa335ee|Hitem:19019::::::::60:::::|h[Bind on Pickup Sword]|h|r.")
fi:Fire("CHAT_MSG_LOOT", "You receive loot: |cff1eff00|Hitem:14175::::::765::60:::::|h[Buccaneer's Vest of the Owl]|h|r.")
fi:Fire("CHAT_MSG_LOOT", "You receive loot: |cff1eff00|Hitem:99999::::::::60:::::|h[Unpriced Trinket]|h|r.")
fi:Fire("CHAT_MSG_MONEY", "You loot 2 Gold")

now = now + 1800 -- 30 minutes elapsed
local sum = LT:Summary()
-- Worth mode expected:
-- Black Lotus: 500000
-- 4x Linen Cloth: 400
-- 2x Ruined Pelt (grey -> vendor): 1000
-- BoP sword (vendor): 50000
-- Suffixed Vest (suffix value): 80000
-- Unpriced Trinket (vendor fallback): 3000
-- Items total = 634400, raw = 20000, grand total = 654400
assert(sum.rawGold == 20000, "raw gold: " .. sum.rawGold)
assert(sum.itemsValue == 634400, "items worth: " .. sum.itemsValue)
assert(sum.total == 654400, "total: " .. sum.total)
assert(sum.gph == 654400 * 2, "GPH at 30min should be 2x total: " .. sum.gph)
assert(sum.itemCount == 10 and sum.kindCount == 6)
assert(sum.rows[1].id == 13468 and sum.rows[1].source == "worth")
-- Verify suffix item used suffix pricing
local vestRow
for _, r in ipairs(sum.rows) do if r.id == 14175 then vestRow = r end end
assert(vestRow and vestRow.unit == 80000 and vestRow.source == "suffix")

-- 3. Market mode uses current AH market prices (Black Lotus 60g, Linen 150c, suffix mkt 85g)
LT:Command("price market")
assert(LT:PriceMode() == "market")
local msum = LT:Summary()
-- 600000 + 600 + 1000 + 50000 + 85000 + 3000 = 739600
assert(msum.itemsValue == 739600, "market items value: " .. msum.itemsValue)

-- 4. AH cut toggle subtracts 5% from AH-priced items (never from vendor-priced items)
LT:Command("cut on")
assert(LT:UseCut())
local cunit, csrc = LT:ItemPrice(13468)
assert(cunit == math.floor(600000 * 0.95 + 0.5) and csrc == "market")
local vunit, vsrc = LT:ItemPrice(4865)
assert(vunit == 500 and vsrc == "vendor", "vendor price must not have AH cut applied")
LT:Command("cut off")

-- 5. Vendor mode values everything at vendor price
LT:Command("price vendor")
local vsum = LT:Summary()
-- 2500 + 52 + 1000 + 50000 + 1200 + 3000 = 57752
assert(vsum.itemsValue == 57752, "vendor items value: " .. vsum.itemsValue)
LT:Command("price worth")

-- 5b. Floor: vendor price (default), or the higher of disenchant value and vendor price
local deValues = { [19019] = 80000, [99999] = 1000, [14175] = 100000, [13468] = 999999 }
local deMemos = {}
fi.Disenchant = { Value = function(_, id, _, memo)
  deMemos[#deMemos + 1] = memo
  if id == 13468 then return nil end -- not gear: can't be disenchanted
  return deValues[id], true, {}
end }
assert(LT:FloorMode() == "vendor", "vendor floor by default")
assert(LT:Summary().itemsValue == 634400, "the vendor floor changes nothing")
assert(not LT:SetFloorMode("bogus") and LT:FloorMode() == "vendor")
LT:Command("floor disenchant")
assert(LT:FloorMode() == "disenchant" and fi.settings.looterFloor == "disenchant")
-- BoP sword: disenchant 8g beats vendor 5g; trinket: vendor 30s beats disenchant 10s
local u, src = LT:ItemPrice(19019)
assert(u == 80000 and src == "disenchant", "BoP gear takes the disenchant value: " .. u)
u, src = LT:ItemPrice(99999)
assert(u == 3000 and src == "vendor", "vendor wins when it's more")
-- grey items are never disenchanted (quality 0), even with a disenchant value
u, src = LT:ItemPrice(4865)
assert(u == 500 and src == "vendor")
-- worth mode: the suffixed vest's 8g AH worth is below its 10g disenchant value
local dsum = LT:Summary()
-- 500000 + 400 + 1000 + 80000 + 100000 + 3000 = 684400
assert(dsum.itemsValue == 684400, "disenchant floor, worth items: " .. dsum.itemsValue)
assert(deMemos[#deMemos] and deMemos[#deMemos] == deMemos[#deMemos - 1], "one material memo per summary")
-- vendor price mode: vendor or disenchant, whichever is more
LT:Command("price vendor")
-- 2500 + 52 + 1000 + 80000 + 100000 + 3000 = 186552
assert(LT:Summary().itemsValue == 186552, "disenchant floor, vendor mode: " .. LT:Summary().itemsValue)
-- the AH cut comes off the materials' value
LT:Command("cut on")
u, src = LT:ItemPrice(19019)
assert(u == 76000 and src == "disenchant", "disenchant value less the AH cut: " .. u)
LT:Command("cut off")
-- toggles back
LT:Command("de")
assert(LT:FloorMode() == "vendor")
assert(LT:Summary().itemsValue == 57752)
LT:Command("floor on")
assert(LT:FloorMode() == "disenchant")
LT:Command("floor off")
assert(LT:FloorMode() == "vendor")
LT:Command("price worth")
fi.Disenchant = nil

-- 6. Minimum quality & minimum price filters (without losing underlying session data)
LT:Command("quality rare")
local rsum = LT:Summary()
-- Only Black Lotus (4) and BoP Sword (4) pass quality >= 3
assert(rsum.kindCount == 2 and rsum.itemsValue == 550000)
LT:Command("quality poor")
LT:Command("min 1g")
local psum = LT:Summary()
-- Items >= 10000c unit: Black Lotus (500000), BoP Sword (50000), Vest (80000)
assert(psum.kindCount == 3 and psum.itemsValue == 630000)
LT:Command("min 0")

-- 7. Timer pause, resume, and reload grace
LT:Pause()
assert(not LT:IsRunning() and LT:Elapsed() == 1800)
now = now + 600 -- 10 minutes paused: must NOT count
assert(LT:Elapsed() == 1800, "paused time leaked into elapsed")
LT:Start()
now = now + 60 -- 1 minute running -> 1860s
fi:Fire("PLAYER_LOGOUT")
assert(not LT:IsRunning() and LT:Elapsed() == 1860)
now = now + 30 -- quick /reload (30s <= 120s grace)
fi:Fire("FI_READY")
assert(LT:IsRunning() and LT:Elapsed() == 1860, "quick reload should auto-resume without counting reload time")
fi:Fire("PLAYER_LOGOUT")
now = now + 600 -- long logout (10 min > 120s grace)
fi:Fire("FI_READY")
assert(not LT:IsRunning(), "long logout should stay paused")

-- 8. Safe grey selling: caps at 12 stacks per click
local soldCalls = {}
local bagSlots = {}
for i = 1, 15 do bagSlots[i] = { itemID = 4865, quality = 0, stackCount = 2 } end
bagSlots[16] = { itemID = 13468, quality = 4, stackCount = 1 } -- epic must never be sold
env.MerchantFrame = { IsShown = function() return true end }
env.C_Container = {
  GetContainerNumSlots = function(b) return b == 0 and #bagSlots or 0 end,
  GetContainerItemInfo = function(b, s) return b == 0 and bagSlots[s] or nil end,
  UseContainerItem = function(b, s) soldCalls[#soldCalls + 1] = { b, s } end,
}
local sold, earned, left = LT:SellGreys()
assert(sold == 12 and earned == 12 * 1000 and left == 3 and #soldCalls == 12, "batch grey sell failed")

-- 9. UI build, refresh, row rendering & tooltips, collapse/expand, reset, toggle off
local function stub()
  return setmetatable({ shown = true }, { __index = function(t, k)
    if k == "Show" then return function() t.shown = true end end
    if k == "Hide" then return function() t.shown = false end end
    if k == "SetShown" then return function(_, v) t.shown = v and true or false end end
    if k == "IsShown" then return function() return t.shown end end
    if k == "GetHeight" then return function() return 200 end end
    if not k:match("^%u") then return nil end
    return function() return stub() end
  end })
end
env.UIParent = stub()
env.CreateFrame = function() return stub() end
env.GameTooltip = stub()
env.GameTooltip_Hide = function() end
env.IsModifiedClick = function() return false end
local lists = {}
fi.Widgets = setmetatable({
  MoneyColumn = function() return { Fit = function() end } end,
  MoneyCell = function() local c = stub(); c.SetMoney = function() end; return c end,
  List = function(_, _, _, makeRow, update)
    local l = stub()
    l.makeRow, l.update = makeRow, update
    function l:SetCount(c) self.count = c end
    function l:Fit() end
    function l:Refresh() end
    lists[#lists + 1] = l
    return l
  end,
}, { __index = function() return function() return stub() end end })

fi.load("UI/Looter")
local LU = fi.LooterUI
LU:Show()
assert(LU.frame and LU.frame:IsShown() and lists[1].count == 6)
-- Every row draws and triggers OnEnter tooltip without errors
for i = 1, #LU.rows do
  local scripts = {}
  env.CreateFrame = function() local f = stub(); f.SetScript = function(_, ev, fn) scripts[ev] = fn end; return f end
  local r = lists[1].makeRow(stub())
  env.CreateFrame = function() return stub() end
  lists[1].update(r, i)
  scripts.OnEnter(r)
end
-- Reset clears everything
LT:Command("reset")
assert(LT:Summary().total == 0 and lists[1].count == 0)
-- Toggle off hides frame
LT:Command("off")
assert(not LT:Enabled() and not LU.frame:IsShown())

print("ok")
