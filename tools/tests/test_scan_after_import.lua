-- A scan must update an item whose newest point is today's import stamped ahead of it
-- (noon of the player's own day, which east of UTC is the next UTC day), and a
-- guildmate's older scan slotted in by day stays a scan.
local fi, env = dofile("tools/tests/addon.lua")
local day = 20000 * 86400
local scanT = day + 22 * 3600        -- 09:00 at UTC+11
local importT = day + 86400 + 3600   -- that local day's noon
env.time = function() return scanT end
fi.load("History")
local H, realm = fi.History, { items = {} }

H.Record(realm, 1, scanT - 5 * 3600, 100, 100, 50, 3)
H.Merge(realm, 1, { { importT, 90, 40 } }, { source = "Auctionator" })
H.Record(realm, 1, scanT, 100, 95, 7, 2)
local it = realm.items[1]
assert(it.seen == scanT and it.qty == 7 and it.min == 95, "the scan updated the item")
assert(it.h[#it.h - 3] == scanT, "and is its newest point")

H.Record(realm, 2, scanT - 3600, 100, 100, 50, 3)
H.Merge(realm, 2, { { importT, 90, 40 } }, { source = "Auctionator" })
H.Record(realm, 2, scanT, 0, nil, 0, 0)
assert(realm.items[2].qty == 0, "a sold-out scan counts too")

-- an import two days ahead is not today's: left alone
H.Record(realm, 3, scanT - 3600, 100, 100, 50, 3)
H.Merge(realm, 3, { { importT + 2 * 86400, 90, 40 } }, { source = "Auctionator" })
local n = #realm.items[3].h
H.Record(realm, 3, scanT, 100, 100, 40, 3)
assert(realm.items[3].h[n - 3] == importT + 2 * 86400 or realm.items[3].h[#realm.items[3].h - 3] == importT + 2 * 86400)

-- a guildmate's scan from two days ago, arriving after ours
H.Record(realm, 4, scanT, 100, 100, 50, 3)
assert(H.RecordShared(realm, 4, scanT - 2 * 86400, 80, 80, 20, 2))
local h = realm.items[4].h
assert(h[1] == scanT - 2 * 86400 and h[4] >= 0, "a scan, not a daily import")

-- an import saved before daily points were marked: 0 sales, on a quarter hour, its time
-- kept on the item. Ahead of the scan and on the next UTC day, it is still today's.
H.Record(realm, 5, scanT - 5 * 3600, 100, 100, 50, 3)
local old = realm.items[5]
local m = #old.h
old.h[m + 1], old.h[m + 2], old.h[m + 3], old.h[m + 4] = importT, 90, 40, 0
old.imported, old.src = importT, "Auctionator"
H.Record(realm, 5, scanT, 100, 95, 7, 2)
assert(old.seen == scanT and old.qty == 7 and old.min == 95, "the scan updated an item with an old-style import ahead of it")
assert(old.h[#old.h - 3] == scanT, "and is its newest point")
