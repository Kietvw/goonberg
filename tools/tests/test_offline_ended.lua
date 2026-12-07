-- An auction that ended while you were away (less than 3 days ago), with the AH opened
-- before the mailbox: the fresh read of your auctions no longer had it, our copy dropped
-- it, and the next check wrote off its whole cost (backdated to the purchase). Its
-- deposit was never counted. Now it waits as "on its way back by mail" until a mailbox
-- is opened, and its deposit is counted once, when its "Auction expired" mail is there.
local DAY = 86400
local G = 10000

local function setup()
  local events = {}
  local realm = { items = {}, bank = { Tester = { t = 1, items = {} } } }
  local S = { now = 100 * DAY, box = {} }
  local fi = { db = {}, settings = {}, Print = function() end, Coins = tostring, Number = tostring }
  function fi:Market() return realm end
  function fi:Realm() return realm end
  function fi:Me() return "Tester" end
  function fi:ItemName() return "Copper Ore" end
  function fi:ItemLink() return nil end
  function fi.LastBag() return 0 end
  function fi:Debounce() end
  function fi:CutRate() return 0.05 end
  function fi:On(event, fn) events[event] = events[event] or {}; table.insert(events[event], fn) end
  function fi:Fire(event, ...) for _, fn in ipairs(events[event] or {}) do fn(event, ...) end end
  -- luacheck: push ignore 111 121 122
  time = function() return S.now end
  GetTime = function() return S.now end
  C_Timer = { After = function() end }
  C_Container = { GetContainerNumSlots = function() return 1 end, GetContainerItemInfo = function() end }
  GetInboxNumItems = function() return #S.box, #S.box end
  GetInboxHeaderInfo = function(i)
    local m = S.box[i]
    if m then return nil, nil, nil, m.subj, nil, nil, m.days or 29, m.att end
  end
  GetInboxItem = function(i, a) local m = S.box[i]; if a == 1 and m and m.item then return m.item, nil, nil, m.n end end
  GetInboxInvoiceInfo = function(i) local m = S.box[i]; if m and m.inv then return unpack(m.inv) end end
  -- luacheck: pop
  assert(loadfile("Ledger.lua"))("GT", fi)
  assert(loadfile("Auctions.lua"))("GT", fi)
  S.fi, S.L, S.A = fi, fi.Ledger, fi.Auctions
  return S
end

-- days left of a mail sent at `sent`
local function daysLeft(S, sent) return 30 - (S.now - sent) / DAY end

local function openMailbox(S)
  S.fi:Fire("MAIL_SHOW")
  S.fi:Fire("MAIL_INBOX_UPDATE")
  S.L:ReadInbox()
end

for _, case in ipairs({ "expired", "sold" }) do
  local S = setup()
  local L, A, d, a = S.L, S.A, S.L:Data(), S.A:Data()
  local t0 = S.now
  -- 20 ore bought 10 days ago for 20g, listed for 8 hours with a 1g deposit
  d.entries = { { t = t0 - 10 * DAY, k = "buy", i = "Copper Ore", q = 20, g = 20 * G, f = 0, v = 2 } }
  L:SnapshotMail(true)
  local ends = t0 + 8 * 3600
  a.lists.home = { { n = "Copper Ore", id = 2770, m = "home", q = 20, buy = 25 * G, dep = G, expLo = ends, expHi = ends, posted = t0 } }
  -- log off; log in the next day and open the AH first: the list no longer has it
  S.now = t0 + 40000
  S.fi:Fire("PLAYER_LOGIN")
  A:Update("home", {}, false)
  assert(#a.lists.home == 0)
  assert(#a.incoming == 1 and a.incoming[1].away and a.incoming[1].expired and a.incoming[1].q == 20,
    "an auction that ended while you were away wasn't kept as on its way back by mail")
  S.now = S.now + 60
  assert(L:Reconcile() == 0, case .. ": the stack was written off before the mailbox was opened")
  local s = L:Summary(0)
  assert(s.written == 0 and s.net == 0 and s.fees == 0)

  S.now = S.now + 60
  if case == "expired" then
    S.box = { { subj = "Auction expired: Copper Ore", item = "Copper Ore", n = 20, att = 1, days = daysLeft(S, ends) } }
  else
    local soldAt = t0 + 25000
    S.box = { { subj = "Auction successful: Copper Ore", inv = { "seller", "Copper Ore", "Buyer", 25 * G, nil, 0, 12500, nil, nil, nil, 20 },
      days = daysLeft(S, soldAt + 3600) } }
  end
  openMailbox(S)
  S.fi:Fire("MAIL_INBOX_UPDATE") -- (read again: still once)
  S.fi:Fire("MAIL_CLOSED")
  assert(#a.incoming == 0)
  s = L:Summary(0)
  if case == "expired" then
    assert(s.written == 0, "the returned stack was written off")
    assert(s.fees == G and s.net == -G, "the deposit of an auction that ran out while you were away wasn't counted once: " .. s.fees)
    assert(s.open["Copper Ore"] == 20)
    -- loot it, read the mailbox again on another visit: nothing more
    S.box = {}
    openMailbox(S)
    S.fi:Fire("MAIL_CLOSED")
    s = L:Summary(0)
    assert(s.fees == G and s.written == 0)
  else
    assert(s.written == 0, "the sold stack was written off")
    for _, e in ipairs(d.entries) do assert(e.k ~= "deposit", "a sold auction's deposit was counted as lost") end
    assert(s.net == 25 * G - 12500 - 20 * G and s.farmed == 0, "the sale wasn't booked against the purchase")
    assert(a.awayDeps == nil, "a deposit waiting for an expiry mail outlived a whole mailbox read")
  end
  assert(L:Reconcile() == 0)
end

-- An expiry seen online (its deposit counted from the game's notice) and another stack
-- like it that ended while you were away and sold: the one expiry mail in the box is not
-- counted again for the other.
do
  local S = setup()
  local L, A, d, a = S.L, S.A, S.L:Data(), S.A:Data()
  local t0 = S.now
  d.entries = { { t = t0 - DAY, k = "buy", i = "Copper Ore", q = 40, g = 40 * G, f = 0, v = 2 } }
  L:SnapshotMail(true)
  local ends = t0 + 3600
  a.lists.home = {
    { n = "Copper Ore", id = 2770, m = "home", q = 20, buy = 25 * G, dep = G, expLo = ends, expHi = ends, posted = t0 },
    { n = "Copper Ore", id = 2770, m = "home", q = 20, buy = 25 * G, dep = G, expLo = ends, expHi = ends, posted = t0 },
  }
  S.now = ends
  A:OnExpired("Copper Ore")
  assert(L:Summary(0).fees == G)
  S.now = ends + 600
  A:Update("home", {}, false) -- the other one is gone too: it sold
  assert(#a.incoming == 2)
  S.box = { { subj = "Auction expired: Copper Ore", item = "Copper Ore", n = 20, att = 1, days = daysLeft(S, ends) } }
  openMailbox(S)
  S.fi:Fire("MAIL_CLOSED")
  assert(L:Summary(0).fees == G, "an expiry seen online had its deposit counted twice")
end

-- Two identical stacks posted together both ran out while you were away: two mails, two deposits
do
  local S = setup()
  local L, A, d, a = S.L, S.A, S.L:Data(), S.A:Data()
  local t0 = S.now
  d.entries = { { t = t0 - DAY, k = "buy", i = "Copper Ore", q = 40, g = 40 * G, f = 0, v = 2 } }
  L:SnapshotMail(true)
  local ends = t0 + 3600
  a.lists.home = {
    { n = "Copper Ore", id = 2770, m = "home", q = 20, buy = 25 * G, dep = G, expLo = ends, expHi = ends, posted = t0 },
    { n = "Copper Ore", id = 2770, m = "home", q = 20, buy = 25 * G, dep = G, expLo = ends, expHi = ends, posted = t0 },
  }
  S.now = ends + DAY
  A:Update("home", {}, false)
  assert(#a.incoming == 2)
  local mail = { subj = "Auction expired: Copper Ore", item = "Copper Ore", n = 20, att = 1, days = daysLeft(S, ends) }
  S.box = { mail, mail }
  openMailbox(S)
  S.fi:Fire("MAIL_CLOSED")
  local s = L:Summary(0)
  assert(s.fees == 2 * G, "two stacks that ran out together: " .. s.fees)
  assert(L:Reconcile() == 0)
end

-- Still up, or not yet past its end: an auction missing from a read before its end is
-- left as before (a cancellation, or a read that missed it, isn't taken for an expiry)
do
  local S = setup()
  local A, a = S.A, S.A:Data()
  local t0 = S.now
  a.lists.home = { { n = "Copper Ore", id = 2770, m = "home", q = 20, buy = 25 * G, dep = G, expLo = t0 + DAY, expHi = t0 + DAY, posted = t0 } }
  A:Update("home", {}, false)
  assert(#a.incoming == 0)
end

-- A 48-hour auction that sold two hours after you logged off: at the next login it is
-- not at its end yet, and the AH no longer lists it (its money was sent an hour after
-- the sale). It waits as on its way back by mail too, and the sale is booked against
-- the purchase when the mailbox is read.
do
  local S = setup()
  local L, A, d, a = S.L, S.A, S.L:Data(), S.A:Data()
  local t0 = S.now
  d.entries = { { t = t0 - 10 * DAY, k = "buy", i = "Copper Ore", q = 20, g = 20 * G, f = 0, v = 2 } }
  L:SnapshotMail(true)
  local ends = t0 + 48 * 3600
  a.lists.home = { { n = "Copper Ore", id = 2770, m = "home", q = 20, buy = 25 * G, dep = G, expLo = ends, expHi = ends, posted = t0 } }
  S.now = t0 + 40000
  S.fi:Fire("PLAYER_LOGIN")
  A:Update("home", {}, false)
  assert(#a.lists.home == 0 and #a.incoming == 1 and a.incoming[1].away,
    "an auction that sold before its end while you were away wasn't kept as on its way by mail")
  S.now = S.now + 60
  assert(L:Reconcile() == 0, "sold before its end: the stack was written off before the mailbox was opened")
  assert(L:Summary(0).written == 0)
  S.now = S.now + 60
  S.box = { { subj = "Auction successful: Copper Ore", inv = { "seller", "Copper Ore", "Buyer", 25 * G, nil, 0, 12500, nil, nil, nil, 20 },
    days = daysLeft(S, t0 + 7200 + 3600) } }
  openMailbox(S)
  S.fi:Fire("MAIL_CLOSED")
  local s = L:Summary(0)
  assert(#a.incoming == 0 and s.written == 0)
  assert(s.net == 25 * G - 12500 - 20 * G and s.farmed == 0, "sold before its end: the sale wasn't booked against the purchase")
  for _, e in ipairs(d.entries) do assert(e.k ~= "deposit", "a sold auction's deposit was counted as lost") end
  assert(L:Reconcile() == 0)
end

-- One posted this session and missing from a read of your list (a read asked for before
-- the post): it is still up, so it is not taken for mail on its way.
do
  local S = setup()
  local A, a = S.A, S.A:Data()
  S.fi:Fire("PLAYER_LOGIN")
  S.now = S.now + 600
  local ends = S.now + 48 * 3600
  a.lists.home = { { n = "Copper Ore", id = 2770, m = "home", q = 20, buy = 25 * G, dep = G, expLo = ends, expHi = ends, posted = S.now } }
  S.now = S.now + 1
  A:Update("home", {}, false)
  assert(#a.incoming == 0, "an auction just posted, missing from an older read, was taken for mail on its way")
end
print("ok")
