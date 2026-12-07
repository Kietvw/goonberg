-- Net Worth read every bag and valued every character on bag changes and gold changes
-- in a fight too. Now that waits for the fight to end; logging out still saves it all.
local fi, env = dofile("tools/tests/addon.lua")
local now = 1700000000
env.time = function() return now end
env.GetMoney = function() return 100000 end
env.UnitName = function() return "Main" end
env.C_Timer = { After = function() end }
local combat = false
env.InCombatLockdown = function() return combat end
local reads = 0
env.C_Container = {
  GetContainerNumSlots = function(b) return b == 0 and 1 or 0 end,
  GetContainerItemInfo = function() reads = reads + 1; return { itemID = 2589, stackCount = 3 } end,
}
local home = {}
fi.db = { gold = {} }
function fi:Market() return home end
function fi:Debounce(_, _, fn) fn() end
function fi:ValuePrice() return 100 end
function fi:CutRate() return 0.05 end
fi.LastBag = function() return 0 end
local records = 0
fi:On("FI_WORTH_CHANGED", function() records = records + 1 end)
fi.load("Portfolio")
local P = fi.Portfolio
P:SaveGold()

combat = true
fi:Fire("BAG_UPDATE_DELAYED")
fi:Fire("PLAYER_MONEY")
assert(reads == 0, "your bags were read in a fight")
assert(records == 0, "net worth was worked out in a fight")
-- the fight ends: once
combat = false
fi:Fire("PLAYER_REGEN_ENABLED")
assert(reads == 1 and records == 1, ("reads %d, records %d"):format(reads, records))
assert(home.wealth.Main.bags[2589] == 3)
fi:Fire("PLAYER_REGEN_ENABLED")
assert(reads == 1 and records == 1)
-- logging out in a fight still saves
combat = true
fi:Fire("PLAYER_LOGOUT")
assert(reads == 2 and records == 2)
print("ok")
