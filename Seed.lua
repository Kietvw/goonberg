-- Goonberg Terminal: price history that ships with the addon, and Goonberg Data.
--  * Goonberg Data (a separate download, CurseForge or GitHub): one load-on-demand
--    addon per market (GoonbergData_US_Normal_Horde, ..._Neutral), daily prices from
--    Blizzard's game data API (tools/fetch_blizzard.py). Only your own two markets
--    are loaded (your faction's AH and the neutral one), and only when newer than
--    what you already have.
--  * Seed\Data.lua: history built from players' saved data (tools/build_seed.py).
-- Either way the days are added to your history (never over a day you already have),
-- a little each frame, and the data is then dropped from memory. Your own scans stay
-- on top: they are fresher still.
---@type string, GoonbergTerminal
local _, FI = ...
---@class GT.Seed
local SD = { queue = {} }
FI.Seed = SD

local DAY = 86400
local BUDGET_MS = 6
local REGIONS = { [1] = "US", [2] = "KR", [3] = "EU", [4] = "TW", [5] = "CN" }
-- longest names first, so "roleplaypvp" isn't read as "pvp"
local RULESETS = {
  { "roleplaypvp", "Roleplay PvP" }, { "rppvp", "Roleplay PvP" },
  { "roleplay", "Roleplay" }, { "rp", "Roleplay" },
  { "normal", "Normal" }, { "pve", "Normal" },
  { "pvp", "PvP" },
}

local function n36(s) return s and tonumber(s, 36) end
local function norm(s) return ((s or ""):lower():gsub("[^a-z]", "")) end
-- the addon API moved into C_AddOns in newer clients; look it up when used
local function api(name)
  local ns = _G.C_AddOns
  return (ns and ns[name]) or _G[name]
end

local function addonExists(name)
  local doesExist = _G.C_AddOns and _G.C_AddOns.DoesAddOnExist
  if doesExist then
    local ok, yes = pcall(doesExist, name)
    if ok then return yes end
  end
  local info = api("GetAddOnInfo")
  if not info then return false end
  local ok, n, _, _, _, reason = pcall(info, name)
  return ok and n ~= nil and reason ~= "MISSING"
end

local function rulesetFrom(text)
  local n = norm(text)
  if n == "" then return nil end
  for _, r in ipairs(RULESETS) do
    if n == r[1] then return r[2] end
  end
  for _, r in ipairs(RULESETS) do
    if #r[1] > 3 and n:find(r[1], 1, true) then return r[2] end
  end
end
SD.RulesetFrom = rulesetFrom

-- "US Normal", worked out from the client (or /goon market <ruleset>)
function SD:Place()
  local region = REGIONS[GetCurrentRegion and GetCurrentRegion() or 0] or "US"
  local ruleset = (FI.settings and FI.settings.market) or rulesetFrom(GetRealmName and GetRealmName())
  if not ruleset then return nil end
  return region .. " " .. ruleset
end

-- Goonberg Data's market names: "US Normal - Horde" and "US Normal - Neutral"
function SD:Markets()
  local place = self:Place()
  local faction = UnitFactionGroup("player")
  if not place then return nil end
  local out = {}
  if faction == "Alliance" or faction == "Horde" then out.home = place .. " - " .. faction end
  out.neutral = place .. " - Neutral"
  return out
end

function SD.AddonName(market)
  local left, house = market:match("^(.-) %- (%a+)$")
  local region, ruleset = left:match("^(%S+) (.+)$")
  return ("GoonbergData_%s_%s_%s"):format(region, (ruleset:gsub("[^%w]", "")), house)
end

-- Is that market's data addon there, and is it newer than what we already merged?
function SD:Status(which)
  local markets = self:Markets()
  local market = markets and markets[which]
  if not market then return nil, "unknown" end
  local name = SD.AddonName(market)
  if not addonExists(name) then return market, "missing", name end
  local meta = api("GetAddOnMetadata")
  local built = tonumber(meta and meta(name, "X-Goonberg-Built") or "")
  if built and FI:Market(which).marketBuilt == built then return market, "current", name, built end
  return market, "new", name, built
end

-- Any Goonberg Data market at all? (to tell "not installed" from "wrong ruleset")
function SD:DataInstalled()
  local count = api("GetNumAddOns")
  local info = api("GetAddOnInfo")
  if not count or not info then return false end
  for i = 1, count() do
    local name = info(i)
    if type(name) == "string" and name:find("^GoonbergData_") then return true end
  end
  return false
end

-- ---------------------------------------------------------------------------
-- Merging, a little each frame
-- ---------------------------------------------------------------------------
local worker = CreateFrame("Frame")
worker:Hide()

local function start(job)
  job.ids, job.i, job.points, job.count = {}, 0, 0, 0
  for id in pairs(job.data.items) do job.ids[#job.ids + 1] = id end
  local realm = FI:Market(job.market or "home")
  realm.scanDays = realm.scanDays or {}
  for d in (job.data.days or ""):gmatch("%w+") do realm.scanDays[job.data.base + n36(d)] = true end
  SD.job = job
  worker:Show()
end

local function done(job)
  SD.job = nil
  local realm = FI:Market(job.market or "home")
  realm[job.field] = job.built
  FI.History.cache = nil
  if job.points > 0 then
    FI:Print("Added %s days of %s price history for %s items.", FI.Number(job.points), job.label, FI.Number(job.count))
    FI:Fire("FI_DATA_MERGED", "Goonberg")
  end
  local nextJob = table.remove(SD.queue, 1)
  if nextJob then start(nextJob) else worker:Hide() end
end

worker:SetScript("OnUpdate", function()
  local job = SD.job
  if not job then worker:Hide(); return end
  local realm = FI:Market(job.market or "home")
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
    local added = FI.History.Merge(realm, id, points, { source = job.source })
    if added > 0 then job.points = job.points + added; job.count = job.count + 1 end
    if debugprofilestop() > stopAt then return end
  end
end)

local function enqueue(job)
  if SD.job or SD.hold then SD.queue[#SD.queue + 1] = job else start(job) end
end

-- ---------------------------------------------------------------------------
-- Sources
-- ---------------------------------------------------------------------------
local bundled -- Seed\Data.lua, captured at login (the data addons reuse the global name)

local function pick(seed, key)
  if type(seed) ~= "table" or type(seed.realms) ~= "table" then return nil end
  return key and seed.realms[key]
end

function SD:Run(force)
  local queued = false
  -- 1) bundled history from players' saved data (your faction's market)
  local data = pick(bundled, FI.realmKey)
  if data and (force or FI:Market("home").seedBuilt ~= bundled.built) then
    enqueue({ data = data, built = bundled.built, field = "seedBuilt", label = "shared", market = "home" })
    queued = true
  end
  bundled = nil
  -- 2) Goonberg Data for your two markets
  for _, which in ipairs({ "home", "neutral" }) do
    local market, status, name, built = self:Status(which)
    if status == "new" or (force and status == "current") then
      _G.GoonbergSeed = nil
      local load = api("LoadAddOn")
      local ok = load and pcall(load, name)
      local seed = _G.GoonbergSeed
      _G.GoonbergSeed = nil -- the data lives on in the job until it's merged
      local mdata = ok and pick(seed, market)
      if mdata then
        enqueue({ data = mdata, built = seed.built or built, field = "marketBuilt", market = which, source = "Goonberg Data",
          label = which == "neutral" and "Goonberg Data (Neutral AH)" or "Goonberg Data" })
        queued = true
      end
    end
  end
  -- Goonberg Data is there, but which ruleset you're on isn't clear from the realm
  if not self:Place() and not FI.settings.marketHint and self:DataInstalled() then
    FI.settings.marketHint = true
    FI:Print("Goonberg Data is installed: tell Goonberg your ruleset once to get its prices: /goon market normal, pvp, rp or rppvp.")
  end
  return queued
end

-- At login the data files are read while the loading screen is still up (reading a
-- few MB takes a moment); the merge waits until after the Auctionator import (8 s)
-- so the two don't run at the same time.
FI:On("PLAYER_LOGIN", function()
  bundled = _G.GoonbergSeed
  _G.GoonbergSeed = nil
  SD.hold = true
  SD:Run(false)
  C_Timer.After(12, function()
    SD.hold = false
    local job = table.remove(SD.queue, 1)
    if job and not SD.job then start(job) end
  end)
end)

-- /goon market [normal|pvp|rp|rppvp|auto]
function SD:Command(rest)
  rest = (rest or ""):lower()
  if rest ~= "" then
    if rest == "auto" then
      FI.settings.market = nil
    else
      local r = rulesetFrom(rest)
      if not r then return FI:Print("Unknown ruleset %q. Use normal, pvp, rp, rppvp or auto.", rest) end
      FI.settings.market = r
    end
  end
  local place = self:Place()
  if not place then
    return FI:Print("Couldn't tell your ruleset from the realm name %q. Set it with /goon market normal|pvp|rp|rppvp.", tostring(GetRealmName()))
  end
  for _, which in ipairs({ "home", "neutral" }) do
    local market, status, name = self:Status(which)
    if market then
      local label = which == "neutral" and "Neutral AH" or FI:MarketName("home")
      if status == "missing" then
        FI:Print("%s (%s): no Goonberg Data for it (%s). Install Goonberg Data from CurseForge or GitHub.", label, market, name)
      else
        FI:Print("%s (%s): Goonberg Data is %s.", label, market, status == "current" and "up to date" or "being added")
      end
    end
  end
  if rest ~= "" then self:Run(false) end
end
