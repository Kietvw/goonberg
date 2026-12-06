-- Goonberg Terminal: price history that ships with the addon.
-- GoonbergTerminal_Seed (an add-on of its own, loaded on demand) holds history built
-- from players' saved data (tools/build_seed.py).
-- Its days are added to your own history (never over a day you already have), a
-- little each frame, and the data is then dropped from memory.
---@type string, GoonbergTerminal
local _, FI = ...
---@class GT.Seed
local SD = {}
FI.Seed = SD

local DAY = 86400
local BUDGET_MS = 6
local SEED = "GoonbergTerminal_Seed"

local function n36(s) return s and tonumber(s, 36) end

-- ---------------------------------------------------------------------------
-- Merging, a little each frame
-- ---------------------------------------------------------------------------
local worker = CreateFrame("Frame")
worker:Hide()

local function start(job)
  job.ids, job.i, job.points, job.count = {}, 0, 0, 0
  for id in pairs(job.data.items) do job.ids[#job.ids + 1] = id end
  local realm = FI:Market("home")
  realm.scanDays = realm.scanDays or {}
  for d in (job.data.days or ""):gmatch("%w+") do realm.scanDays[job.data.base + n36(d)] = true end
  SD.job = job
  worker:Show()
end

local function done(job)
  SD.job = nil
  local realm = FI:Market("home")
  realm.seedBuilt = job.built
  FI.History.cache = nil
  if job.points > 0 then
    FI:Print("Added %s days of shared price history for %s items.", FI.Number(job.points), FI.Number(job.count))
    FI:Fire("FI_DATA_MERGED", "Goonberg")
  end
  worker:Hide()
end

worker:SetScript("OnUpdate", function()
  local job = SD.job
  if not job then worker:Hide(); return end
  local realm = FI:Market("home")
  local stopAt = FI:WorkUntil(BUDGET_MS)
  while true do
    job.i = job.i + 1
    local id = job.ids[job.i]
    if not id then return done(job) end
    local points = {}
    for entry in job.data.items[id]:gmatch("[^;]+") do
      local d, p, q = entry:match("^(%w+),(%w+),(%w*)$")
      d, p, q = n36(d), n36(p), n36(q) or 0
      if d and p and p > 0 then points[#points + 1] = { (job.data.base + d) * DAY + 43200, p, q } end
    end
    local added = FI.History.Merge(realm, id, points)
    if added > 0 then job.points = job.points + added; job.count = job.count + 1 end
    if debugprofilestop() > stopAt then return end
  end
end)

-- The merge waits until after the Auctionator import (8 s) so the two don't run at
-- the same time.
FI:On("PLAYER_LOGIN", function()
  -- (the data is its own load-on-demand add-on, GoonbergTerminal_Seed: its TOC says
  -- when it was built, so it's only loaded when this market hasn't had it yet)
  local home = FI:Market("home")
  local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
  local built = meta and tonumber(meta(SEED, "X-Built") or "")
  if not built or home.seedBuilt == built then return end
  local loadAddOn = (C_AddOns and C_AddOns.LoadAddOn) or _G.LoadAddOn
  if loadAddOn then pcall(loadAddOn, SEED) end
  local seed = _G.GoonbergSeed
  _G.GoonbergSeed = nil -- the data lives on in the job until it's merged
  if type(seed) ~= "table" or type(seed.realms) ~= "table" then return end
  -- Kept by market ("US PvP - Horde"), like your own history
  local data = seed.realms[FI.realmKey]
  if not data then home.seedBuilt = built; return end
  C_Timer.After(12, function() start({ data = data, built = seed.built }) end)
end)
