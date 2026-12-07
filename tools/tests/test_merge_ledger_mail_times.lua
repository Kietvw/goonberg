-- Two saved copies of one character's ledger (a realm's name and its market, merged at
-- login) each hold records of the AH mails they read, with each mail's send time. Merged
-- by count, a record lost its times (more mails than times), and its mails were matched
-- by count again: identical mails minutes apart could be booked twice. The merged record
-- keeps one time per mail; a mail both copies read is one mail.
local fi = dofile("tools/tests/addon.lua")
fi.load("History")
fi.load("Markets")
local merge = fi.Markets.MergeLedger
assert(merge, "Markets.MergeLedger")

local key = "seller|Copper Ore|20000|1000|20"
local new = { entries = {}, seen = { [key] = { { t = 1000, n = 2, ts = { 1000, 1100 } } } } }
local old = { entries = {}, seen = { [key] = { { t = 1005, n = 2, ts = { 1003, 1160 } } } } }
merge(new, old)
local recs = new.seen[key]
assert(#recs == 1, "records " .. #recs)
local r = recs[1]
table.sort(r.ts)
assert(r.n == 3 and #r.ts == 3, ("n=%d times=%d"):format(r.n, #r.ts))
assert(r.ts[1] == 1000 and r.ts[2] == 1100 and r.ts[3] == 1160)

-- two mails 10 s apart in one copy are two mails, even when the other copy has one of them
new = { entries = {}, seen = { [key] = { { t = 1000, n = 1, ts = { 1000 } } } } }
old = { entries = {}, seen = { [key] = { { t = 1000, n = 2, ts = { 1001, 1010 } } } } }
merge(new, old)
r = new.seen[key][1]
assert(r.n == 2 and #r.ts == 2, ("n=%d times=%d"):format(r.n, #r.ts))

-- a record without times (saved by an older version) is merged by count, as before
new = { entries = {}, seen = { [key] = { { t = 1000, n = 2, ts = { 1000, 1100 } } } } }
old = { entries = {}, seen = { [key] = { { t = 1000, n = 3 } } } }
merge(new, old)
r = new.seen[key][1]
assert(r.n == 3, "n=" .. r.n)

-- records far apart stay two records
new = { entries = {}, seen = { [key] = { { t = 1000, n = 1, ts = { 1000 } } } } }
old = { entries = {}, seen = { [key] = { { t = 9000, n = 1, ts = { 9000 } } } } }
merge(new, old)
assert(#new.seen[key] == 2)
print("ok")
