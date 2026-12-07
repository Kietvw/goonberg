-- Goonberg Terminal: languages
-- The window, tooltips and chat lines in the player's language: the game's own
-- (GetLocale) unless they pick another in Settings. The text in the code stays
-- English; everything shown goes through FI.Tr, which looks it up in the language's
-- table (Locales/*.lua: English text -> translation). Text made from parts
-- ("Sold %d for %s") is matched against the table's templates, so the numbers, names
-- and prices in it are kept and put where the translation wants them. Anything not
-- in the table shows in English, as before.
-- Item names come from the game and are already in the client's language.
---@type string, GoonbergTerminal
local _, FI = ...

---@class GT.Locale
local L = {}
FI.Locale = L

-- The languages there's a table for, in the order the Settings menu lists them.
-- (Chosen from the languages most WoW players play in.) Each table is its own
-- load-on-demand add-on, GoonbergTerminal_<code>, packaged next to this one: only the
-- one in use is ever loaded.
L.LIST = {
  { "auto", "Game language" },
  { "enUS", "English" },
  -- (each name in English too: a client without a Chinese font draws 简体中文 as nothing)
  { "zhCN", "Chinese (简体中文)" },
  { "deDE", "German (Deutsch)" },
  { "esES", "Spanish (Español)" },
}
-- languages whose text needs a font with Chinese, Japanese or Korean characters
L.CJK = { zhCN = true, zhTW = true, koKR = true }
L.HAVE = { zhCN = true, deDE = true, esES = true }

-- The language in use: the one picked in Settings, else the game's, else English.
-- Fixed for the session (the window is built once; a change asks for a /reload).
function FI:Language()
  if L.current then return L.current end
  local pick = self.settings and self.settings.language
  local code
  if pick and pick ~= "auto" and (pick == "enUS" or L.HAVE[pick]) then
    code = pick
  else
    code = GetLocale and GetLocale() or "enUS"
    if code == "esMX" then code = "esES" end -- (one Spanish table for both)
    if code == "enGB" then code = "enUS" end
    if not L.HAVE[code] then code = "enUS" end
  end
  -- (a client with no font for Chinese characters can't show them: English instead)
  if L.CJK[code] and self.Widgets and self.Widgets.CJKFont and not self.Widgets.CJKFont() then
    L.problem = "this game client has no font for Chinese characters"
    code = "enUS"
  end
  if self.settings then L.current = code end -- (before the saved settings are read it may still change)
  return code
end

-- ---------------------------------------------------------------------------
-- The table and its templates
-- ---------------------------------------------------------------------------
local dict             -- English -> translation, for the language in use (nil: English)
local byWord           -- word -> { template, ... }: templates that contain that word
local memo, memoN = {}, 0
local loaded = false

local SPEC = "%%[%-+#0]*%d*%.?%d*[sdfgixXc]"
local MAGIC = "([%^%$%(%)%%%.%[%]%*%+%-%?])"

-- "Sold %d for %s" -> the pattern "^Sold (.-) for (.-)$", and its first word of three
-- letters or more ("Sold"), which any text it matches must contain
local function compile(key)
  local parts, n, i = {}, 0, 1
  -- the literal pieces, and whether a %s sits right before / after each: a word glued
  -- to one ("character%s", shown as "characters") isn't a whole word in the text
  local lits, prevSpec = {}, false
  while i <= #key do
    local s, e = key:find(SPEC, i)
    local p, pe = key:find("%%%%", i, false)
    if p and (not s or p < s) then
      local lit = key:sub(i, p - 1)
      parts[#parts + 1] = lit:gsub(MAGIC, "%%%1") .. "%%"
      lits[#lits + 1] = { lit, prevSpec, false }
      prevSpec = false
      i = pe + 1
    elseif s then
      local lit = key:sub(i, s - 1)
      parts[#parts + 1] = lit:gsub(MAGIC, "%%%1") .. "(.-)"
      lits[#lits + 1] = { lit, prevSpec, true }
      prevSpec = true
      n = n + 1
      i = e + 1
    else
      local lit = key:sub(i)
      parts[#parts + 1] = lit:gsub(MAGIC, "%%%1")
      lits[#lits + 1] = { lit, prevSpec, false }
      break
    end
  end
  if n == 0 then return nil end
  -- the longest whole word of three letters or more: any text it matches has it
  local word, letters, plural = nil, 0, nil
  for _, l in ipairs(lits) do
    local text = l[1]:gsub("|c%x%x%x%x%x%x%x%x", "          "):gsub("|r", "  ")
    local _, c = text:gsub("%a", "")
    letters = letters + c
    for a, w, b in text:gmatch("()(%a+)()") do
      local glued = (a == 1 and l[2]) or (b == #text + 1 and l[3])
      if #w >= 3 and not glued and (not word or #w > #word) then word = w end
      -- (a word with a plural ending after it, "day%s": found as "day" in "days")
      if #w >= 3 and glued and not (a == 1 and l[2]) and not plural then plural = w end
    end
  end
  word = word or plural
  if not word then return nil end -- ("%s: %s" would match everything)
  return "^" .. table.concat(parts) .. "$", word:lower(), n, letters
end

local function load()
  loaded = true
  local code = FI:Language()
  if code == "enUS" then return end
  local loadAddOn = (C_AddOns and C_AddOns.LoadAddOn) or _G.LoadAddOn
  local name = "GoonbergTerminal_" .. code
  -- (a load-on-demand add-on turned off in the AddOns list won't load: it's turned on
  -- for this character first, since picking the language asked for it)
  local enable = (C_AddOns and C_AddOns.EnableAddOn) or _G.EnableAddOn
  if enable then pcall(enable, name, UnitName and UnitName("player") or nil) end
  local ok, loaded, reason = false, nil, nil
  if loadAddOn then ok, loaded, reason = pcall(loadAddOn, name) end
  local all = _G.GoonbergTerminalLocales
  _G.GoonbergTerminalLocales = nil
  dict = type(all) == "table" and all[code] or nil
  if not dict then -- (its add-on is missing or turned off: English)
    L.problem = ("its add-on, %s, didn't load (%s): reinstall Goonberg Terminal, or turn %s on in the AddOns list"):format(
      name, tostring(ok and reason or loaded or "no LoadAddOn"), name)
    return
  end
  L.count = 0
  for _ in pairs(dict) do L.count = L.count + 1 end
  byWord = {}
  for k in pairs(dict) do
    if k:find(SPEC) then
      local pattern, word, n, letters = compile(k)
      if pattern then
        local list = byWord[word]
        if not list then list = {}; byWord[word] = list end
        list[#list + 1] = { pattern = pattern, key = k, n = n, short = letters < 8 }
      end
    end
  end
  -- longer templates first: "Sold %d of %s for %s" before "Sold %s"
  for _, list in pairs(byWord) do
    table.sort(list, function(a, b) return #a.key > #b.key end)
  end
end

local tr

-- The translation's %s, %d... (or %2$s, to change their order) filled with what the
-- English text had in those places
local function fill(template, caps)
  local i = 0
  return (template:gsub("%%(%d*)%$?([%-+#0]*%d*%.?%d*[sdfgixXc%%])", function(pos, spec)
    if spec == "%" then return "%" end
    local k
    if pos ~= "" then k = tonumber(pos) else i = i + 1; k = i end
    local v = caps[k]
    if v == nil then return "" end
    return tr(v, true)
  end))
end

-- A short template ("%s for %s", "%s each") only fits text whose parts are numbers,
-- prices or names in another script: "Sold 3 for 12g" isn't "%s for %s" with "Sold 3"
-- left in English.
local function wordy(caps)
  for _, c in ipairs(caps) do
    c = c:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    -- (a name, a player's or an item's, is fine: "Bob", "Linen Cloth")
    local name = c:find("^%u[%l']+$") or c:find("^%u[%l']+ %u[%l']+$") or c:find("^%u[%l']+ of %u[%l']+$")
    -- (and a part that's itself in the table is fine: it's translated in its place)
    if not name and c:find("%a%a%a") and tr(c, true) == c then return true end
  end
end

local function template(s)
  local seen = {}
  for found in s:gsub("|c%x%x%x%x%x%x%x%x", " "):gsub("|r", " "):gmatch("%a%a%a+") do
    found = found:lower()
    -- (the word, and the word without a plural ending: "days" finds "day%s" too)
    local words = { found }
    local a, b = found:match("^(%a%a%a+)s$"), found:match("^(%a%a%a+)es$")
    if a then words[#words + 1] = a end
    if b then words[#words + 1] = b end
    for _, word in ipairs(words) do
      local list = byWord[word]
      if list and not seen[word] then
        seen[word] = true
        for _, t in ipairs(list) do
          local caps = { s:match(t.pattern) }
          if caps[1] ~= nil and #caps == t.n and not (t.short and wordy(caps)) then
            return fill(dict[t.key], caps)
          end
        end
      end
    end
  end
end

-- One piece of text: as it is, as a template, then line by line, then the parts
-- between colour codes
local function one(s, inner)
  local v = dict[s]
  if v then return v end
  -- (text with spaces around it: the table has it without)
  local lead, core, trail = s:match("^(%s*)(.-)(%s*)$")
  if core ~= s and core ~= "" then
    v = dict[core]
    if v then return lead .. v .. trail end
  end
  v = template(s)
  if v then return v end
  if inner then return s end
  if s:find("\n", 1, true) then
    local out = {}
    for line in (s .. "\n"):gmatch("(.-)\n") do out[#out + 1] = tr(line, true) end
    return table.concat(out, "\n")
  end
  if s:find("|c", 1, true) then
    return (s:gsub("(|c%x%x%x%x%x%x%x%x)(.-)(|r)", function(a, b, c)
      if b:find("%a%a") then return a .. tr(b, true) .. c end
    end))
  end
  return s
end

function tr(s, inner)
  local v = dict[s]
  if v then return v end
  if not s:find("%a%a") then return s end -- (numbers and prices)
  -- (prices with coin icons too: the icon's file name has letters but no words. Each
  -- price missed this and was looked for as a template, then kept in the memo.)
  if s:find("|T", 1, true) and not s:gsub("|T.-|t", ""):find("%a%a") then return s end
  v = memo[s]
  if v then return v end
  v = one(s, inner)
  if memoN > 5000 then memo, memoN = {}, 0 end
  memo[s], memoN = v, memoN + 1
  return v
end

---Text in the player's language (English if there's no translation for it)
---@param s any
---@return any
function FI.Tr(s)
  if type(s) ~= "string" then return s end
  if not loaded then
    if not FI.settings then return s end -- (before the saved settings are read)
    load()
  end
  if not dict then return s end
  return tr(s)
end

-- Saves the language for next login; it shows after a /reload.
function FI:SetLanguage(code)
  local ok = code == "auto" or code == "enUS" or L.HAVE[code]
  if not ok then return end
  self.settings.language = code
  self:Print("Language saved. Type /reload to see it.")
  local dialogs = _G.StaticPopupDialogs
  if dialogs and _G.StaticPopup_Show and _G.ReloadUI then
    dialogs.GOONBERG_RELOAD_LANGUAGE = dialogs.GOONBERG_RELOAD_LANGUAGE or {
      text = FI.Tr("Reload the interface to show Goonberg Terminal in the new language?"),
      button1 = _G.RELOADUI or "Reload", button2 = _G.CANCEL or "Cancel",
      OnAccept = function() _G.ReloadUI() end,
      timeout = 0, whileDead = true, hideOnEscape = true,
    }
    _G.StaticPopup_Show("GOONBERG_RELOAD_LANGUAGE")
  end
end

-- A language that was picked but can't be shown says why, once, at login
FI:On("PLAYER_LOGIN", function()
  C_Timer.After(3, function()
    local pick = FI.settings and FI.settings.language
    if not pick or pick == "auto" or pick == "enUS" then return end
    FI.Tr("") -- (loads its table, if nothing has yet)
    if L.problem then
      FI:Print("Goonberg is in English: %s. /goon language shows more.", L.problem)
    end
  end)
end)
