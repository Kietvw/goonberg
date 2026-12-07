-- H.IndexChange: the change over a window comes from a level that old, never from the
-- first level of any age (opus-math-deals nits, neon-math-deals C15).
local fi = dofile("tools/tests/addon.lua")
fi.load("History")
local H = fi.History
local DAY = 86400
local now = 20000 * DAY
local function ch(index, window) return H.IndexChange({ index = index }, now, window) end

-- opus t17: 2 days of index on the 7-day window
assert(ch({ now - 2 * DAY, 100, now, 110 }, 7 * DAY) == nil, "a 2-day move shown as the 7-day change")
-- neon: two scans an hour apart, 7-day window
assert(ch({ now - 3600, 100, now, 105 }, 7 * DAY) == nil)
-- neon: the previous scan 10 days ago, 15-minute window
assert(ch({ now - 10 * DAY, 100, now, 120 }, 900) == nil, "a 10-day gap shown as a 15-minute move")
-- one level
assert(ch({ now, 100 }, DAY) == nil)
assert(ch({}, DAY) == nil)
-- a level in [last - 2w, last - w]: the change from it (the latest one in there)
local idx = { now - 3 * DAY, 90, now - 1.5 * DAY, 100, now - 1.2 * DAY, 80, now - 3600, 95, now, 120 }
assert(math.abs(ch(idx, DAY) - 50) < 1e-9)
assert(math.abs(ch(idx, 2 * DAY) - (120 - 90) / 90 * 100) < 1e-9)
-- measured back from the latest level, not from now: 3 days without a scan
assert(math.abs(H.IndexChange({ index = idx }, now + 3 * DAY, DAY) - 50) < 1e-9)
print("ok")
