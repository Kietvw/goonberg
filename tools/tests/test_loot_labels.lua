local fi = dofile("tools/tests/addon.lua")
fi.load("Loot")
local Loot = assert(fi.Loot)

-- Ordinary protocol labels remain valid and render without alteration.
assert(Loot.ValidPeerLabel("The Deadmines"))
assert(Loot.ValidPeerLabel(""))
assert(Loot.LiteralText("The Deadmines") == "The Deadmines")

-- Invalid peer labels are rejected as complete values rather than truncated.
assert(not Loot.ValidPeerLabel(string.rep("a", 101)))
assert(not Loot.ValidPeerLabel("North | South"))
assert(not Loot.ValidPeerLabel("Upper\nLower"))
assert(not Loot.ValidPeerLabel("Boss^Wing"))

-- Previously saved labels remain readable without controlling UI formatting.
assert(Loot.LiteralText("North | South") == "North || South")
assert(Loot.LiteralText("Upper\nLower") == "Upper Lower")
assert(Loot.LiteralText(nil) == "")
