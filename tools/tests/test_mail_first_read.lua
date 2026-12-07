-- An AH invoice collected straight after the mailbox opens is still counted: the first
-- inbox update with mail in it is read at once (it used to wait half a second, by
-- which time Open All or a mail addon had taken it). Taking a mail's money or items
-- reads the box at once too, while that mail is still in it.
local B = 20000 * 86400

local function fresh(takes)
  local fi, env = dofile("tools/tests/addon.lua")
  local S = { now = B, clock = 0, inbox = {}, timers = {}, pending = {}, taken = {} }
  env.UnitName = function() return "Tester" end
  env.time = function() return S.now end
  env.GetInboxNumItems = function() return #S.inbox end
  env.GetInboxHeaderInfo = function(i)
    return nil, nil, nil, "Auction successful: Copper Ore (20)", nil, nil, 30 - (S.now - S.inbox[i]) / 86400
  end
  env.GetInboxInvoiceInfo = function(i)
    return "seller", "Copper Ore", "Someone", 20000, nil, 0, 1000, nil, nil, nil, 20
  end
  -- Core.lua's FI:Debounce: the first call starts a timer, calls until it runs are dropped
  fi.Debounce = function(_, key, delay, fn)
    if S.pending[key] then return end
    S.pending[key] = true
    S.timers[#S.timers + 1] = { at = S.clock + delay, fn = function() S.pending[key] = nil; fn() end }
  end
  -- the game's take functions only ask the server: the mail leaves the list later
  for _, name in ipairs(takes) do
    env[name] = function(i) S.taken[#S.taken + 1] = i end
  end
  env.hooksecurefunc = function(name, post)
    local orig = env[name]
    env[name] = function(...) orig(...); post(...) end
  end
  local realm = {}
  fi.Realm = function() return realm end
  fi.load("Ledger")
  S.fi, S.env, S.L = fi, env, fi.Ledger
  return S
end

local function wait(S, seconds)
  local stop = S.clock + seconds
  while true do
    local nextT, idx
    for i, t in ipairs(S.timers) do if t.at <= stop and (not nextT or t.at < nextT.at) then nextT, idx = t, i end end
    if not nextT then break end
    table.remove(S.timers, idx)
    S.clock = nextT.at
    nextT.fn()
  end
  S.clock = stop
end

local function sales(S)
  local n = 0
  for _, e in ipairs(S.L:Data().entries) do if e.k == "sale" then n = n + 1 end end
  return n
end

-- The mailbox opens before the inbox has loaded; the first update brings one invoice,
-- which Open All takes 0.2 s later.
local S = fresh({ "TakeInboxMoney", "AutoLootMailItem", "TakeInboxItem" })
S.fi:Fire("MAIL_SHOW")
S.inbox = { B - 60 }
S.fi:Fire("MAIL_INBOX_UPDATE")
wait(S, 0.2)
S.inbox = {}
S.fi:Fire("MAIL_INBOX_UPDATE")
wait(S, 2)
assert(sales(S) == 1, "an invoice collected in the first half second was never counted: " .. sales(S))
-- the next visit reads it at once again; a mail already counted stays counted once
S.fi:Fire("MAIL_SHOW")
S.inbox = { B - 30, B - 60 }
S.fi:Fire("MAIL_INBOX_UPDATE")
S.fi:Fire("MAIL_INBOX_UPDATE")
wait(S, 1)
assert(sales(S) == 2)

-- k identical sales `gap` s apart, taken one by one from the top: each take reads the
-- box from the hook before the mail leaves, then the inbox updates.
for _, take in ipairs({ "TakeInboxMoney", "AutoLootMailItem", "TakeInboxItem" }) do
  for _, k in ipairs({ 2, 3, 4, 6, 10 }) do
    for _, gap in ipairs({ 5, 20, 45, 60, 100, 170 }) do
      S = fresh({ "TakeInboxMoney", "AutoLootMailItem", "TakeInboxItem" })
      S.now = B + k * gap + 5
      S.fi:Fire("MAIL_SHOW")
      for j = k, 1, -1 do S.inbox[#S.inbox + 1] = B + j * gap end
      S.fi:Fire("MAIL_INBOX_UPDATE")
      while #S.inbox > 0 do
        S.now = S.now + 1
        S.env[take](1)
        table.remove(S.inbox, 1)
        S.fi:Fire("MAIL_INBOX_UPDATE")
        wait(S, 0.3)
      end
      wait(S, 1)
      assert(#S.taken == k, "the hook must leave the take to the game")
      assert(sales(S) == k, ("%s k=%d gap=%d: %d booked"):format(take, k, gap, sales(S)))
    end
  end
end

-- A client without some of the take functions loads, and nothing is made up for it
S = fresh({ "TakeInboxMoney" })
assert(S.env.AutoLootMailItem == nil and S.env.TakeInboxItem == nil)
S.fi:Fire("MAIL_SHOW")
S.inbox = { B - 10 }
S.env.TakeInboxMoney(1)
assert(sales(S) == 1)
print("ok")
