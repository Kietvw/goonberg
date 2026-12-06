-- Net worth: a character's gold survives logging out (the game says 0 then), a true 0
-- is still believed, and characters already left at 0 get their gold back from the
-- gold list.
-- From the repo root: lua5.1 tools/tests/test_networth_gold.lua
local fi, env = dofile("tools/tests/addon.lua")
local now, money, name = 1700000000, 0, "Main"
env.time = function() return now end
env.GetMoney = function() return money end
env.UnitName = function() return name end
local timers = {}
env.C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local home = {}
fi.db = { gold = {} }
function fi:Market() return home end
function fi:Debounce() end
function fi:ValuePrice() return nil end
function fi:CutRate() return 0.05 end
fi.LastBag = function() return -1 end
fi.load("Portfolio")
local P = fi.Portfolio
local function gold(who) return home.wealth[who].gold end

-- playing: the gold is saved as it changes
money = 1234500
fi:Fire("PLAYER_MONEY")
assert(gold("Main") == 1234500)
-- logging out: the game already says 0, and that 0 isn't a change of money
now, money = now + 60, 0
fi:Fire("PLAYER_LOGOUT")
assert(gold("Main") == 1234500, "logging out left the character at 0 gold")
assert(home.wealth.Main.goldT == now - 60, "a 0 that wasn't believed still counted as seen")
-- on an alt, the first character still has its gold
name, money = "Alt", 50000
fi:Fire("PLAYER_LOGIN")
for _, fn in ipairs(timers) do fn() end
assert(gold("Alt") == 50000 and P:Character("Main").gold == 1234500)
assert(P:All("home").gold == 1234500 + 50000)
-- spending the last copper is a change of money: a true 0 is believed
money = 0
fi:Fire("PLAYER_MONEY")
assert(gold("Alt") == 0)
-- a character never seen with gold can be at 0 from the start
name = "New"
P:SaveGold()
assert(gold("New") == 0)

-- Left at 0 by a logout under an older version: the gold list kept the real amount.
-- A true 0 is a 0 in the list too and stays; so does a name two characters share.
home.wealth = { Main = { gold = 0, goldT = now }, Alt = { gold = 0, goldT = now }, Twin = { gold = 0, goldT = now },
  Rich = { gold = 777, goldT = now } }
fi.db.gold = {
  ["Main - Realm"] = { name = "Main", money = 1234500, t = now - 500 },
  ["Alt - Realm"] = { name = "Alt", money = 0, t = now },
  ["Twin - A"] = { name = "Twin", money = 10, t = now },
  ["Twin - B"] = { name = "Twin", money = 20, t = now },
  ["Rich - Realm"] = { name = "Rich", money = 999, t = now },
  ["old"] = 5,
}
assert(P:RepairGold() == true)
assert(gold("Main") == 1234500, "the gold list's amount wasn't taken")
assert(gold("Alt") == 0 and gold("Twin") == 0 and gold("Rich") == 777)
assert(home.wealth.Main.goldT == now, "when it was last seen is kept")
assert(P:RepairGold() == false)

print("ok")
