-- Answering a newcomer's history request is written out over several frames: the same
-- messages, the closing "F" last, for the 250 busiest items. And the leaderboard's
-- retry in combat waits once, however many times it's asked for.
local fi, env = dofile("tools/tests/addon.lua")
local t = 1700000000
local timers, sent, frames = {}, {}, {}
local inCombat = false
env.time = function() return t end
env.GetTime = function() return 100 end
env.UnitName = function() return "Me" end
env.IsInGuild = function() return true end
env.InCombatLockdown = function() return inCombat end
env.C_Timer = { After = function(d, fn) timers[#timers + 1] = { d = d, fn = fn } end, NewTicker = function() end }
env.C_ChatInfo = { RegisterAddonMessagePrefix = function() end,
  SendAddonMessage = function(prefix, text, channel, target) sent[#sent + 1] = { text, channel, target } end }
env.CreateFrame = function()
  local f = { shown = false }
  function f:Hide() self.shown = false end
  function f:Show() self.shown = true end
  function f:SetScript(ev, fn) self[ev] = fn end
  frames[#frames + 1] = f
  return f
end
env.debugprofilestop = function() return 1 end
fi.WorkUntil = function() return 0 end -- each slice ends at its first budget check
fi.settings, fi.db, fi.version = {}, {}, "0.68.1"
local realm = { items = {}, index = {} }
function fi:Market() return realm end
fi.load("History")
fi.load("Sync")
local H, Y = fi.History, fi.Sync
fi:Fire("PLAYER_LOGIN")

-- 300 items with 5 days of history: the 250 busiest are sent
for id = 1, 300 do
  for d = 5, 1, -1 do H.Record(realm, id, t - d * 86400, 100 + id, 100 + id, 10, 1) end
end
local function runTimers()
  while timers[1] do
    local list = timers
    timers = {}
    for _, tm in ipairs(list) do tm.fn() end
  end
end
local function pumpAll()
  for _ = 1, 100000 do
    local busy = false
    for _, f in ipairs(frames) do
      if f.shown and f.OnUpdate then f:OnUpdate(1); busy = true end
    end
    if not busy then return end
  end
  error("still busy")
end
fi:Fire("CHAT_MSG_ADDON", "GoonbergSync", "Q1", "GUILD", "Newbie-Realm")
runTimers()
pumpAll()
local items, last = {}, nil
for _, m in ipairs(sent) do
  if m[2] == "WHISPER" then
    local kind = m[1]:sub(1, 1)
    if kind == "H" then items[Y.n36(m[1]:match("^H(%w+):"))] = true end
    last = m[1]
  end
end
local count = 0
for id in pairs(items) do count = count + 1; assert(id > 50, "not one of the busiest: " .. id) end
assert(count == 250, "the 250 busiest items' histories are sent")
assert(last == "F" .. Y.b36(250), "the closing message goes last, with the count")

-- In combat, asked for the leaderboard totals five times: one retry, after the fight
fi.settings.sharePnl = true
local summaries = 0
fi.Ledger = { Summary = function() summaries = summaries + 1; return { total = 1, net = 1, farmed = 0, sales = 1 } end }
inCombat = true
timers = {}
for _ = 1, 5 do Y:ShareTotals(true) end
assert(#timers == 1 and timers[1].d == 10, "one retry waits, not one per request")
inCombat = false
runTimers()
assert(summaries == 3, "the totals are worked out once (three periods), not five times")
print("ok")
