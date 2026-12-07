-- Net Worth's Holdings view valued every unit of an item at the market you're viewing,
-- auctions up on the other auction house included; the Characters view (and the cards)
-- value each auction at its own AH's price and cut. The two now agree.
local fi, env = dofile("tools/tests/addon.lua")
env.time = function() return 1700000000 end
env.UnitName = function() return "Main" end
env.GetMoney = function() return 0 end
env.C_Timer = { After = function() end }
local markets = {
  home = { wealth = { Main = { gold = 0, bags = { [1] = 10, [2] = 4 } } }, bank = {},
    auctions = { Main = { lists = {
      home = { { id = 1, q = 2, buy = 999, m = "home" } },
      neutral = { { id = 1, q = 5, buy = 999, m = "neutral" }, { id = 3, q = 1, buy = 2000, m = "neutral" } },
    }, incoming = { { expired = true, id = 2, q = 1 } } } } },
  neutral = {},
}
local prices = { home = { [1] = 100, [2] = 50 }, neutral = { [1] = 300 } }
local cuts = { home = 0.05, neutral = 0.15 }
fi.db = { gold = {} }
fi.market = "home"
function fi:Market(which) return markets[which or "home"] end
function fi:ValuePrice(id, m)
  for k, v in pairs(markets) do if v == m then return prices[k][id] end end
end
function fi:CutRate(which) return cuts[which or "home"] end
function fi:Debounce() end
fi.LastBag = function() return -1 end
fi.load("Portfolio")
local P = fi.Portfolio

local c = P:Character("Main", "home")
local h = c.held[1]
assert(h.bags == 10 and h.ah == 7)
-- 12 at home's 100 less 5%, 5 at the neutral AH's 300 less 15%
local want = 12 * 100 * 0.95 + 5 * 300 * 0.85
assert(h.value and math.abs(h.value - want) < 1e-6, ("Holdings value %s, the Characters view %s"):format(tostring(h.value), want))
-- every held item's value adds up to what the cards show
local sum = 0
for _, x in pairs(c.held) do sum = sum + (x.value or 0) end
assert(math.abs(sum - (c.bags + c.bank + c.ah + c.mailItems)) < 1e-6, ("%s vs %s"):format(sum, c.bags + c.bank + c.ah + c.mailItems))
-- one with no market price, up at its buyout, counts at the buyout less the cut, as there
assert(math.abs(c.held[3].value - 2000 * 0.85) < 1e-6)
-- and all characters together the same
local t = P:All("home")
assert(math.abs(t.held[1].value - want) < 1e-6)
print("ok")
