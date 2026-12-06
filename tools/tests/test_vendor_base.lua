-- Built-in vendor prices: used when no merchant read exists, overridden by merchant
-- reads, hidden by false, beaten by a cheaper AH price, valid VENDOR_BASE rows, and
-- K:ProfitAt agrees with K:ReagentPrice.
local now = 1700000000
local realm = { items = {} }
local fi = {
  db = { vendor = {} },
  settings = {},
  TSM = { Price = function() return nil end },
  WorkUntil = function() return math.huge end,
  Print = function() end,
}
function fi:Realm() return realm end
function fi:Market() return realm end
function fi:Item(id) return realm.items[id] end
function fi:CutRate() return 0.05 end
function fi:On() end
function fi:Fire() end

time = function() return now end
debugprofilestop = function() return 0 end
CreateFrame = function()
  local f = {}
  function f:Hide() end
  function f:Show() end
  function f:SetScript() end
  return f
end

assert(loadfile("History.lua"))("GT", fi)
assert(loadfile("Crafting.lua"))("GT", fi)
local K, H = fi.Crafting, fi.History

-- 1. Every row of K.VENDOR_BASE is a positive whole id and price
local count = 0
for id, price in pairs(K.VENDOR_BASE) do
  assert(type(id) == "number" and id > 0 and id == math.floor(id), "VENDOR_BASE id must be a positive integer")
  assert(type(price) == "number" and price > 0 and price == math.floor(price), "VENDOR_BASE price must be a positive integer")
  count = count + 1
end
assert(count == 36, "VENDOR_BASE has all 36 expected rows")

-- 2. Built-in price used with no merchant read
local v, kind = K:VendorPrice(3371) -- Empty Vial = 4c
assert(v == 4 and kind == "listed", "built-in vendor price returned as listed")
local p, src = K:ReagentPrice(3371, 1)
assert(p == 4 and src == "vendor", "ReagentPrice uses built-in vendor price when no AH or merchant data")

H.Record(realm, 3371, now, 50, 50, 10, 1)
p, src = K:ReagentPrice(3371, 1)
assert(p == 4 and src == "vendor", "built-in vendor price beats more expensive AH price")
assert(K:VendorPrice(999999) == nil, "unknown item has no vendor price")

-- 3. Merchant read wins over built-in price (lower or higher)
fi.db.vendor[14341] = 4500 -- Rune Thread (base 5000) with discount
v, kind = K:VendorPrice(14341)
assert(v == 4500 and kind == "seen", "merchant read overrides built-in price")
p, src = K:ReagentPrice(14341, 1)
assert(p == 4500 and src == "vendor", "ReagentPrice uses merchant read")

fi.db.vendor[3371] = 6
v, kind = K:VendorPrice(3371)
assert(v == 6 and kind == "seen", "higher merchant read still overrides built-in price")

-- 4. false hides the built-in price
fi.db.vendor[3371] = false
assert(K:VendorPrice(3371) == nil, "false hides built-in price")
p, src = K:ReagentPrice(3371, 1)
assert(p == 50 and src == "ah", "ReagentPrice falls back to AH when vendor price is false")

fi.db.vendor[2320] = false -- Coarse Thread, no AH price
assert(K:ReagentPrice(2320, 1) == nil, "false with no AH price returns nil")

-- 5. AH wins when cheaper than vendor; vendor wins on tie
H.Record(realm, 8925, now, 300, 300, 20, 2) -- Crystal Vial base 500, AH 300
p, src = K:ReagentPrice(8925, 1)
assert(p == 300 and src == "ah", "AH price wins when cheaper than vendor")

H.Record(realm, 3857, now, 500, 500, 20, 2) -- Coal base 500, AH 500
p, src = K:ReagentPrice(3857, 1)
assert(p == 500 and src == "vendor", "vendor wins when equal to AH")

-- 6. K:ProfitAt agrees with K:ReagentPrice across built-in, merchant override, false, and cheaper AH
H.Record(realm, 50000, now, 20000, 20000, 5, 1) -- crafted output: 20000 * 0.95 = 19000 after cut
H.Record(realm, 4291, now, 1200, 1200, 10, 1)   -- Silken Thread: base 500, AH 1200

local function near(a, b) return math.abs(a - b) < 1e-6 end

local recThread = { o = 50000, n = 1, r = { 4291, 2 } }
local evalBuiltIn = K:Evaluate(recThread)
local profBuiltIn = K:ProfitAt(recThread, now)
assert(near(profBuiltIn, 19000 - 500 * 2) and near(profBuiltIn, evalBuiltIn.profit),
  "ProfitAt agrees with ReagentPrice for built-in vendor price")

fi.db.vendor[4291] = 450
local evalSeen = K:Evaluate(recThread)
local profSeen = K:ProfitAt(recThread, now)
assert(near(profSeen, 19000 - 450 * 2) and near(profSeen, evalSeen.profit),
  "ProfitAt agrees with ReagentPrice for merchant read")

fi.db.vendor[4291] = false
local evalHidden = K:Evaluate(recThread)
local profHidden = K:ProfitAt(recThread, now)
assert(near(profHidden, 19000 - 1200 * 2) and near(profHidden, evalHidden.profit),
  "ProfitAt agrees with ReagentPrice when built-in price is hidden with false")

local recVial = { o = 50000, n = 1, r = { 8925, 3 } } -- Crystal Vial: base 500, AH 300
local evalAH = K:Evaluate(recVial)
local profAH = K:ProfitAt(recVial, now)
assert(near(profAH, 19000 - 300 * 3) and near(profAH, evalAH.profit),
  "ProfitAt agrees with ReagentPrice when AH is cheaper than vendor")
