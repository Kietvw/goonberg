-- Alerts (opus-math-arb #7, nit 14): an alert set with the neutral AH on screen is set,
-- armed and pointed against your faction's AH, whose scans set it off, so it doesn't go
-- off at the next scan; /goon post names a wall only from the scan the price is from.
local fi, env = dofile("tools/tests/addon.lua")
local now = 1800000000
env.time = function() return now end
fi.db = { repairedImports = true }
fi.load("History")
local G = 10000
local watch = {}
local home = { items = {}, watch = watch }
local neutral = { items = {}, watch = watch } -- (watch is personal: the same list)
function fi:Market(which) return which == "neutral" and neutral or home end
function fi:Realm() return self:Market(self.market) end
function fi:ItemName(id) return "Item " .. id end
function fi:ItemLink() return nil end
function fi:MarketName(which) return which == "neutral" and "Neutral AH" or "Horde AH" end
local printed = {}
function fi:Print(fmt, ...) printed[#printed + 1] = fmt:format(...) end
fi.Money = function(c) return tostring(c) .. "c" end
fi.Coins = fi.Money
fi.Percent = function(p) return tostring(p) end
fi.ColoredPercent = fi.Percent
fi.settings = {}
fi.hex = { gold = "ffffd100" }
fi.load("Alerts")
local A = fi.Alerts
local toasts = 0
A.Toast = function() toasts = toasts + 1 end

-- --- the worked example: Horde AH lowest 10g, neutral AH lowest 30g -------------------
home.items[1] = { mkt = 11 * G, min = 10 * G, qty = 20, seen = now - 600, h = {} }
neutral.items[1] = { mkt = 31 * G, min = 30 * G, qty = 3, seen = now - 600, h = {} }
fi.market = "neutral"
-- an alert "below 25g" set on the neutral chart is already crossed at the Horde AH:
-- armed now, it doesn't go off at the next Horde scan
A:SetAlert(1, "below", 25 * G)
assert(watch[1] and watch[1].below == 25 * G)
fi:Fire("FI_SCAN_DONE", nil, nil, "home")
assert(toasts == 0, "an alert went off at the next scan")
-- and the player is told whose prices it watches
local told = false
for _, s in ipairs(printed) do if s:find("Horde AH's prices", 1, true) then told = true end end
assert(told, "not told which AH the alert watches")
-- right-click on the chart at 25g: under the Horde AH's 10g? no: it points "above"
assert(A:Direction(1, 25 * G) == "above", "direction: " .. A:Direction(1, 25 * G))
assert(A:Direction(1, 5 * G) == "below")
-- it goes off when the Horde AH crosses back and again
home.items[1].min = 30 * G
fi:Fire("FI_SCAN_DONE", nil, nil, "home")
assert(toasts == 0)
home.items[1].min = 20 * G
fi:Fire("FI_SCAN_DONE", nil, nil, "home")
assert(toasts == 1)
-- (neutral scans don't set it off)
home.items[1].min = 30 * G
fi:Fire("FI_SCAN_DONE", nil, nil, "home")
neutral.items[1].min = 1 * G
fi:Fire("FI_SCAN_DONE", nil, nil, "neutral")
assert(toasts == 1)

-- --- /goon post: the wall from the scan the price is from ---------------------------
local sent
env.SendChatMessage = function(msg) sent = msg end
env.IsInGuild = function() return true end
fi.market = "home"
-- a guildmate's newer scan: no listings of its own; ours are from an older scan
home.items[2] = { mkt = 5 * G, qty = 900, seen = now - 600, dt = now - 86400 * 3, d = { 4 * G, 200 }, h = {} }
A:Post(2)
assert(sent and not sent:find("wall", 1, true), "a wall from an older scan: " .. tostring(sent))
home.items[2].dt = home.items[2].seen
A:Post(2)
assert(sent:find("wall of 200 at 40000c", 1, true), sent)

print("ok")
