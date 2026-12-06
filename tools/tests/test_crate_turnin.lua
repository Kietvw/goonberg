-- Sealed crates turn themselves in at the officer: the "A Sealed Crate" quest is picked
-- from the NPC's list, accepted, completed and rewarded; nothing else is touched, and the
-- setting off or Shift held leaves it all to the player.
local fi, env = dofile("tools/tests/addon.lua")
fi.settings = {}
local did = {}
local function log(what) return function(...) did[#did + 1] = { what, ... } end end
local active, available, title = {}, {}, "A Sealed Crate"
local shift, completable, choices = false, true, 0
env.IsShiftKeyDown = function() return shift end
env.C_GossipInfo = {
  GetActiveQuests = function() return active end,
  GetAvailableQuests = function() return available end,
  SelectActiveQuest = log("active"),
  SelectAvailableQuest = log("available"),
}
env.GetTitleText = function() return title end
env.AcceptQuest = log("accept")
env.IsQuestCompletable = function() return completable end
env.CompleteQuest = log("complete")
env.GetNumQuestChoices = function() return choices end
env.GetQuestReward = log("reward")
fi.load("Crates")
local CR = fi.Crates

local function last() return did[#did] and did[#did][1] end
local function reset() did = {} end

-- the gossip list: a finished crate quest is handed in first
active = { { title = "Something Else", questID = 1, isComplete = true }, { title = "A Sealed Crate", questID = 77, isComplete = true } }
available = { { title = "A Sealed Crate", questID = 78 } }
fi:Fire("GOSSIP_SHOW")
assert(last() == "active" and did[1][2] == 77, "the finished crate quest first")
-- no finished one: the offered one
reset(); active = { { title = "A Sealed Crate", questID = 77, isComplete = false } }
fi:Fire("GOSSIP_SHOW")
assert(last() == "available" and did[1][2] == 78)
-- nothing about crates: nothing picked
reset(); active, available = { { title = "Other", questID = 5, isComplete = true } }, { { title = "Kill Boars", questID = 6 } }
fi:Fire("GOSSIP_SHOW")
assert(#did == 0, "another quest was picked")

-- accept, complete, reward
reset()
fi:Fire("QUEST_DETAIL"); fi:Fire("QUEST_PROGRESS"); fi:Fire("QUEST_COMPLETE")
assert(#did == 3 and did[1][1] == "accept" and did[2][1] == "complete" and did[3][1] == "reward" and did[3][2] == 0)
assert(CR.turnedIn == 1)
-- not handed in when the crate isn't there; a choice of rewards is the player's
reset(); completable = false; fi:Fire("QUEST_PROGRESS"); assert(#did == 0)
completable = true; choices = 2; fi:Fire("QUEST_COMPLETE"); assert(#did == 0)
choices = 1; fi:Fire("QUEST_COMPLETE"); assert(last() == "reward" and did[1][2] == 1)
-- another quest's windows: left alone
reset(); title = "Kill Boars"
fi:Fire("QUEST_DETAIL"); fi:Fire("QUEST_PROGRESS"); fi:Fire("QUEST_COMPLETE")
assert(#did == 0, "another quest was touched")
title = "A Sealed Crate"

-- Shift held, or the setting off: hands off
active = { { title = "A Sealed Crate", questID = 77, isComplete = true } }
reset(); shift = true
fi:Fire("GOSSIP_SHOW"); fi:Fire("QUEST_DETAIL"); fi:Fire("QUEST_COMPLETE")
assert(#did == 0, "shift held")
shift = false; fi.settings.autoCrates = false
fi:Fire("GOSSIP_SHOW"); fi:Fire("QUEST_DETAIL"); fi:Fire("QUEST_COMPLETE")
assert(#did == 0, "turned off")
fi.settings.autoCrates = nil

-- the greeting window (an NPC with no gossip)
reset()
local acts, avs = { { "Other", true }, { "A Sealed Crate", true } }, {}
env.GetNumActiveQuests = function() return #acts end
env.GetActiveTitle = function(i) return acts[i][1], acts[i][2] end
env.GetNumAvailableQuests = function() return #avs end
env.GetAvailableTitle = function(i) return avs[i] end
env.SelectActiveQuest = log("gactive")
env.SelectAvailableQuest = log("gavailable")
fi:Fire("QUEST_GREETING")
assert(last() == "gactive" and did[1][2] == 2)
reset(); acts, avs = {}, { "Kill Boars", "A Sealed Crate" }
fi:Fire("QUEST_GREETING")
assert(last() == "gavailable" and did[1][2] == 2)
print("ok")
