-- The Adventure Guide read at login runs a few milliseconds a frame, waits out combat
-- and an open Adventure Guide, and keeps the same result as reading it all at once,
-- even when something else moves the guide's page between frames.
local fi, env = dofile("tools/tests/addon.lua")
fi.db = { loot = {} }
function fi:Realm() return { items = {}, lastScan = 0 } end
local frames = {}
env.CreateFrame = function()
  local f = { shown = false }
  function f:Hide() self.shown = false end
  function f:Show() self.shown = true end
  function f:SetScript(k, fn) self[k] = fn end
  frames[#frames + 1] = f
  return f
end
env.GetBuildInfo = function() return "1.15", "12345" end

-- a fake guide: 2 tiers; each has dungeons and raids; bosses with loot. What it
-- answers depends on what's selected, as the game's does.
local sel = { tier = 1, inst = nil, enc = nil }
local guide = {}
for tier = 1, 2 do
  guide[tier] = { [false] = {}, [true] = {} }
  for _, raid in ipairs({ false, true }) do
    for i = 1, 4 do
      local inst = { id = tier * 1000 + (raid and 500 or 0) + i, name = ("T%d %s %d"):format(tier, raid and "raid" or "dungeon", i), bosses = {} }
      for j = 1, 3 + i % 2 do
        local enc = inst.id * 10 + j
        local loot = {}
        for k = 1, (enc % 5) + 1 do loot[k] = enc * 100 + k end
        inst.bosses[j] = { name = inst.name .. " boss " .. j, enc = enc, loot = loot }
      end
      guide[tier][raid][i] = inst
    end
  end
end
local byInst, byEnc = {}, {}
for _, t in ipairs(guide) do for _, list in pairs(t) do for _, inst in ipairs(list) do
  byInst[inst.id] = inst
  for _, b in ipairs(inst.bosses) do byEnc[b.enc] = b end
end end end
local calls = 0
env.EJ_GetNumTiers = function() return #guide end
env.EJ_SelectTier = function(t) sel.tier = t end
env.EJ_GetInstanceByIndex = function(i, raid)
  calls = calls + 1
  local inst = guide[sel.tier][raid][i]
  if inst then return inst.id, inst.name end
end
env.EJ_SelectInstance = function(id) sel.inst = id end
env.EJ_GetEncounterInfoByIndex = function(j, instID)
  calls = calls + 1
  local b = byInst[instID] and byInst[instID].bosses[j]
  if b then return b.name, nil, b.enc, nil, nil, nil, nil end
end
env.EJ_SelectEncounter = function(enc) sel.enc = enc end
env.EJ_GetNumLoot = function() return #byEnc[sel.enc].loot end
env.EJ_GetLootInfoByIndex = function(k) calls = calls + 1; return byEnc[sel.enc].loot[k] end
local clock = 0
env.debugprofilestop = function() return clock end
fi.WorkUntil = function() return clock + 4 end
local combat = false
env.InCombatLockdown = function() return combat end

fi.load("Loot")
local L = fi.Loot

-- all at once
assert(L:ImportJournal())
local whole = fi.db.loot.journal
assert(#whole.dungeons == 16 and whole.count > 0 and not whole.settled)

-- a few ms a frame: each guide call takes 1 ms here

local plain = env.EJ_GetLootInfoByIndex
env.EJ_GetLootInfoByIndex = function(k) clock = clock + 1; return plain(k) end
L:ImportJournalAsync()
local worker
for _, f in ipairs(frames) do if f.shown then worker = f end end
assert(worker and L.journalJob, "the read didn't start in the background")
-- in combat nothing happens
combat = true
local before = calls
for _ = 1, 5 do worker:OnUpdate() end
assert(calls == before and fi.db.loot.journal == whole, "read the guide in combat")
combat = false
-- the Adventure Guide open: waits too
env.EncounterJournal = { IsShown = function() return true end }
worker:OnUpdate()
assert(calls == before)
env.EncounterJournal = { IsShown = function() return false end }
local n = 0
while worker.shown do
  worker:OnUpdate()
  n = n + 1
  -- someone else moves the guide between frames
  sel.tier, sel.inst, sel.enc = 2 - (n % 2), 1001, 10011
  assert(n < 1000)
end
assert(n > 5, "not spread over frames: " .. n)
local sliced = fi.db.loot.journal
assert(sliced and sliced ~= whole and sliced.count == whole.count)
local function same(a, b)
  if type(a) ~= type(b) then return false end
  if type(a) ~= "table" then return a == b end
  for k, v in pairs(a) do if k ~= "settled" and k ~= "built" and not same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil and k ~= "settled" then return false end end
  return true
end
assert(same(whole, sliced), "a different read in slices")
assert(sliced.settled, "two reads that agree: settled")
print("ok")
