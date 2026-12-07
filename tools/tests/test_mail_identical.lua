-- Identical AH mails (same item, quantity, price and cut) sent minutes apart are each
-- booked once, however they're read and collected. Saved send times used to be tied to
-- the group of mails they were first read with; collecting newest first split a group
-- on a later read and part of it was booked again (6 sales gave 13 entries).
local B = 20000 * 86400

local function fresh()
  local fi, env = dofile("tools/tests/addon.lua")
  local S = { now = B, inbox = {} } -- inbox: { kind, sent } in index order (1 = top)
  env.UnitName = function() return "Tester" end
  env.time = function() return S.now end
  env.GetInboxNumItems = function() return #S.inbox end
  env.GetInboxHeaderInfo = function(i)
    -- daysLeft falls as the mail ages (AH mail lasts 30 days); jitter: how far off
    -- the time worked out from it is on this read
    local m = S.inbox[i]
    return nil, nil, nil, "Auction successful: Copper Ore (20)", nil, nil,
      30 - (S.now - m[2] - (m[3] or 0)) / 86400
  end
  env.GetInboxInvoiceInfo = function(i)
    local kind = S.inbox[i][1]
    return kind, "Copper Ore", "Someone", 20000, nil, 0, kind == "seller" and 1000 or 0, nil, nil, nil, 20
  end
  local realm = {}
  fi.Realm = function() return realm end
  fi.load("Ledger")
  S.L = fi.Ledger
  return S
end

local function count(S, kind)
  local n = 0
  for _, e in ipairs(S.L:Data().entries) do if e.k == (kind or "sale") then n = n + 1 end end
  return n
end

-- read the box at `at` seconds, holding mails sent at `list` (top first)
local function rd(S, at, list, kind)
  S.now = B + at
  S.inbox = {}
  for _, s in ipairs(list) do S.inbox[#S.inbox + 1] = { kind or "seller", B + s } end
  S.L:ReadInbox()
end

local function copy(t) local o = {} for i, v in ipairs(t) do o[i] = v end return o end

-- k identical sales `gap` seconds apart, read and collected four ways
local function sweep(k, gap, mode, kind)
  local S = fresh()
  local mails = {}
  for j = 1, k do mails[j] = j * gap end
  local t = k * gap + 5
  local function read(list) rd(S, t, list, kind); t = t + 1 end
  local newest = {}
  for j = k, 1, -1 do newest[#newest + 1] = mails[j] end
  if mode == "all-then-take-top" then
    read(newest)
    local box = copy(newest)
    while #box > 0 do table.remove(box, 1); read(copy(box)) end
  elseif mode == "all-then-take-bottom" then
    read(newest)
    local box = copy(newest)
    while #box > 0 do table.remove(box); read(copy(box)) end
  elseif mode == "arrive-read-each" then
    local box = {}
    -- (Each mail is first read 2 to 4 s after it came, not always the same: a box whose
    -- every mail shows exactly the days left an earlier read saw is taken for the same
    -- mails with a days left that doesn't count down, see test_mail_days_left_frozen.)
    for j = 1, k do t = mails[j] + 2 + j % 3; table.insert(box, 1, mails[j]); read(copy(box)) end
  elseif mode == "arrive-take-each" then
    for j = 1, k do t = mails[j] + 2 + j % 3; read({ mails[j] }); read({}) end
  end
  return count(S, kind == "buyer" and "buy" or "sale")
end

local GAPS = { 5, 20, 45, 60, 100, 170 }
-- Known limit: a mail sent within SAME_SEND (30 s) of an identical one already
-- collected is taken for it. These are the counts the sweep gives for that case.
local LIMIT = {
  [2] = { [5] = 1, [20] = 1 }, [3] = { [5] = 1, [20] = 2 }, [4] = { [5] = 1, [20] = 2 },
  [6] = { [5] = 1, [20] = 3 }, [10] = { [5] = 2, [20] = 5 },
}
for _, kind in ipairs({ "seller", "buyer" }) do
  for _, mode in ipairs({ "all-then-take-top", "all-then-take-bottom", "arrive-read-each", "arrive-take-each" }) do
    for _, k in ipairs({ 2, 3, 4, 6, 10 }) do
      for _, gap in ipairs(GAPS) do
        local got = sweep(k, gap, mode, kind)
        local want = k
        if mode == "arrive-take-each" and gap < 30 then want = LIMIT[k][gap] end
        assert(got == want, ("%s %s k=%d gap=%d: %d booked, expected %d"):format(kind, mode, k, gap, got, want))
      end
    end
  end
end

-- The audit's cases
local S = fresh()
rd(S, 905, { 900 }); rd(S, 906, {})
rd(S, 1105, { 1000, 1100 }); rd(S, 1106, { 1100 })
assert(count(S) == 3, "A (oldest first): " .. count(S))
S = fresh()
rd(S, 905, { 900 }); rd(S, 906, {})
rd(S, 1105, { 1100, 1000 }); rd(S, 1106, { 1100 })
assert(count(S) == 3, "A' (newest first): " .. count(S))
S = fresh()
rd(S, 1005, { 1000 }); rd(S, 1105, { 1100, 1000 }); rd(S, 1205, { 1200, 1100, 1000 })
assert(count(S) == 3, "B: " .. count(S))
rd(S, 1300, { 1200, 1100, 1000 })
assert(count(S) == 3, "B read again: " .. count(S))
S = fresh()
rd(S, 1105, { 1100, 1000 }); rd(S, 1205, { 1200, 1100, 1000 })
assert(count(S) == 3, "C: " .. count(S))
S = fresh()
rd(S, 1005, { 1000 }); rd(S, 1205, { 1200, 1000 })
assert(count(S) == 2)
rd(S, 1210, { 1100, 1000, 1200 })
assert(count(S) == 3, "E: " .. count(S))
S = fresh()
local box = {}
for k = 1, 6 do table.insert(box, 1, k * 60); rd(S, k * 60 + 2, box) end
assert(count(S) == 6, "F: " .. count(S))
S = fresh()
rd(S, 400, { 360, 300, 240, 180, 120, 60 })
rd(S, 401, { 300, 240, 180, 120, 60 })
rd(S, 402, { 240, 180, 120, 60 })
rd(S, 403, { 180, 120, 60 })
assert(count(S) == 6, "G2: " .. count(S))
-- D: the known limit (20 s after a collected one: missed); D': 35 s is booked
S = fresh()
rd(S, 901, { 900 }); rd(S, 905, {}); rd(S, 925, { 920 })
assert(count(S) == 1)
S = fresh()
rd(S, 901, { 900 }); rd(S, 905, {}); rd(S, 940, { 935 })
assert(count(S) == 2)

-- Random runs: 8 identical sales at random gaps, read together, then collected from
-- the top with a read after each. Last band: each read works the send time out up to
-- 5 s off (gaps from 45 s).
math.randomseed(7)
for _, band in ipairs({ { 30, 300, 0 }, { 60, 900, 0 }, { 120, 1800, 0 }, { 45, 300, 5 } }) do
  local wrong = 0
  for _ = 1, 200 do
    S = fresh()
    local mails, t = {}, 0
    for j = 1, 8 do t = t + math.random(band[1], band[2]); mails[j] = t end
    local tt = t + 10
    local function read(list)
      S.now = B + tt; tt = tt + 1
      S.inbox = {}
      for _, s in ipairs(list) do
        S.inbox[#S.inbox + 1] = { "seller", B + s, band[3] > 0 and math.random(-band[3], band[3]) or 0 }
      end
      S.L:ReadInbox()
    end
    local newest = {}
    for j = 8, 1, -1 do newest[#newest + 1] = mails[j] end
    read(newest)
    local left = copy(newest)
    while #left > 0 do table.remove(left, 1); read(copy(left)) end
    if count(S) ~= 8 then wrong = wrong + 1 end
  end
  assert(wrong == 0, ("gaps %d-%d s: %d of 200 runs booked a wrong count"):format(band[1], band[2], wrong))
end

-- A record saved before each mail kept its own time (no ts) is matched by count, as
-- before: two mails it counted are still two, a third in the same group is booked,
-- and one of its mails collected leaves room that a new one in the group fills.
S = fresh()
local d = S.L:Data()
d.seen = { ["seller|Copper Ore|20000|1000|20"] = { { t = B + 1000, n = 2 } } }
d.entries = {
  { t = B + 1000, k = "sale", i = "Copper Ore", q = 20, g = 20000, f = 1000, v = 2 },
  { t = B + 1000, k = "sale", i = "Copper Ore", q = 20, g = 20000, f = 1000, v = 2 },
}
rd(S, 1100, { 1060, 1000 })
assert(count(S) == 2, "an older record's mails were booked again")
rd(S, 1200, { 1150, 1060, 1000 })
assert(count(S) == 3, "a third mail in an older record's group was never booked")
assert(d.seen["seller|Copper Ore|20000|1000|20"][1].n == 3 and not d.seen["seller|Copper Ore|20000|1000|20"][1].ts)
rd(S, 1300, { 1150, 1060 })
rd(S, 1310, { 1170, 1150, 1060 })
assert(count(S) == 3, "older record: counted as before (a collected mail's place is taken)")

-- Saved records stay as they were: one per booking, times kept, nothing rewritten
S = fresh()
rd(S, 100, { 60 })
rd(S, 200, { 160, 60 })
local recs = S.L:Data().seen["seller|Copper Ore|20000|1000|20"]
assert(#recs == 2 and recs[1].n == 1 and recs[1].ts[1] == B + 60 and recs[2].n == 1 and recs[2].ts[1] == B + 160)
-- a record lives as long as its newest mail can (30 days)
recs[1].ts[2], recs[1].n = B + 10 * 86400, 2
S.now = B + 35 * 86400
S.inbox = { { "seller", B + 34 * 86400 } }
S.L:ReadInbox()
recs = S.L:Data().seen["seller|Copper Ore|20000|1000|20"]
assert(recs[1].n == 2, "a record was forgotten while its newest mail could still be in the box")
print("ok")
