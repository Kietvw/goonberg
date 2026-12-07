-- If a mail's "days left" is a number the game took when the mailbox loaded (and does
-- not count down while the mailbox stays open), a send time worked out from the time
-- of each read moves later with every read. Past the 30 s margin, mails still in the
-- box read as new ones and were booked again. A days-left number now counts from the
-- read that first saw it.
local B = 20000 * 86400

local function fresh(frozen)
  local fi, env = dofile("tools/tests/addon.lua")
  local S = { now = B, loaded = B, inbox = {} }
  env.UnitName = function() return "Tester" end
  env.time = function() return S.now end
  env.GetInboxNumItems = function() return #S.inbox end
  env.GetInboxHeaderInfo = function(i)
    local asOf = frozen and S.loaded or S.now
    return nil, nil, nil, "Auction successful: Copper Ore (20)", nil, nil, 30 - (asOf - S.inbox[i]) / 86400
  end
  env.GetInboxInvoiceInfo = function()
    return "seller", "Copper Ore", "Someone", 20000, nil, 0, 1000, nil, nil, nil, 20
  end
  local realm = {}
  fi.Realm = function() return realm end
  fi.load("Ledger")
  S.L = fi.Ledger
  return S
end

local function sales(S)
  local n = 0
  for _, e in ipairs(S.L:Data().entries) do if e.k == "sale" then n = n + 1 end end
  return n
end

for _, frozen in ipairs({ true, false }) do
  local what = frozen and "days left frozen" or "days left counting down"
  local S = fresh(frozen)
  -- four identical sales, 100 s apart; the mailbox opens 50 s after the last
  local box = {}
  for j = 4, 1, -1 do box[#box + 1] = B - 50 - (4 - j) * 100 end -- newest first
  S.inbox = { table.unpack(box) }
  S.L:ReadInbox()
  assert(sales(S) == 4, what .. ": first read booked " .. sales(S))
  -- the mailbox stays open; a mail is taken from the top every 40 s, with a read each time
  for _ = 1, 3 do
    S.now = S.now + 40
    table.remove(S.inbox, 1)
    S.L:ReadInbox()
    assert(sales(S) == 4, what .. ": after " .. (S.now - B) .. " s open, booked " .. sales(S))
  end
  -- five minutes more with the last mail still in the box
  S.now = S.now + 300
  S.L:ReadInbox()
  assert(sales(S) == 4, what .. ": after five minutes, booked " .. sales(S))
  -- closed and opened again an hour later: the game loads the mailbox anew
  S.now = S.now + 3600
  S.loaded = S.now
  S.L:ReadInbox()
  assert(sales(S) == 4, what .. ": next visit booked " .. sales(S))
  -- and a new identical sale that arrived meanwhile is one more
  table.insert(S.inbox, 1, S.now - 600)
  S.L:ReadInbox()
  assert(sales(S) == 5, what .. ": the new sale: " .. sales(S))
end
print("ok")
