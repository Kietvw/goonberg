-- A "newer version" whisper only counts from a guildmate, and only as plain digits:
-- anyone can whisper an addon message, and a stranger's made-up version used to nag
-- "update available" at every login from then on.
local fi, env = dofile("tools/tests/addon.lua")
env.UnitName = function() return "Me" end
env.GetTime = function() return 100 end
env.IsInGuild = function() return true end
env.GetNumGuildMembers = function() return 1 end
env.GetGuildRosterInfo = function() return "Friend-Realm", nil, nil, nil, nil, nil, nil, nil, true end
env.C_Timer = { After = function() end, NewTicker = function() return { Cancel = function() end } end }
env.RegisterAddonMessagePrefix = function() end
env.C_ChatInfo = { RegisterAddonMessagePrefix = function() end, SendAddonMessage = function() end }
fi.settings, fi.db, fi.version = {}, {}, "0.64.0"
fi.Debounce = function() end
fi.load("History")
fi.load("Sync")
local Y = fi.Sync

local function whisper(from, text) fi:Fire("CHAT_MSG_ADDON", "GoonbergSync", text, "WHISPER", from) end

whisper("Stranger-Elsewhere", "W99.0.0")
assert(fi.db.newestVersion == nil, "a stranger's version was believed")
assert(Y.versions["Stranger"] == nil)

whisper("Friend-Realm", "W0.65.0|Tinterface\\icons\\x|t")
assert(fi.db.newestVersion == "0.65.0", "a guildmate's newer version was missed")
assert(Y.versions["Friend"] == "0.65.0", "the version should be kept as plain digits")

whisper("Friend-Realm", "Wnot a version")
assert(Y.versions["Friend"] == "0.65.0", "junk replaced a good version")
print("ok")
