-- A fresh addon namespace and private WoW globals for each offline test.
local function noop() end
local env = setmetatable({}, { __index = _G })
env._G = env
env.time, env.date = os.time, os.date
env.debugprofilestop = function() return 0 end
env.CreateFrame = function()
  return { Hide = noop, Show = noop, SetScript = function(f, event, fn) f[event] = fn end }
end
local addon = { Print = noop, Number = tostring,
  WorkUntil = function() return math.huge end }
-- the text as it is (Locale.lua's FI.Tr: English, with no language table loaded)
function addon.Tr(s) return s end
-- the player's name, as Core.lua's FI:Me gives it (a test sets env.UnitName)
function addon:Me() return (env.UnitName and env.UnitName("player")) or "?" end
-- events between the addon's own files: handlers run at once, in the order they were added
local handlers = {}
function addon:On(event, fn)
  handlers[event] = handlers[event] or {}
  table.insert(handlers[event], fn)
end
function addon:Fire(event, ...)
  for _, fn in ipairs(handlers[event] or {}) do fn(event, ...) end
end
function addon.load(file)
  setfenv(assert(loadfile(file .. ".lua")), env)("GoonbergTerminal", addon)
end
return addon, env
