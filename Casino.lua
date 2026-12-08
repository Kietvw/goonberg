-- Goonberg Terminal: the Flight Path Casino. Goon Slots, Blackjack and Roulette to pass a flight,
-- played for Goon Chips: play money only. Chips can't be bought, sold or traded, and
-- no gold is ever involved. The window opens when you take a flight path and folds
-- away when you land (UI/Casino.lua); /goon casino opens it mid-flight. Goon Slots
-- itself is in Slots.lua.
---@type string, GoonbergTerminal
local _, FI = ...
---@class GT.Casino
local CS = {}
FI.Casino = CS

CS.START = 1000          -- chips you start with, and a refill tops you back up to
CS.BETS = { 10, 50, 100, 500 }
CS.MAX_BET = 10000 -- the most a typed (or Max) bet can be, on Goon Slots

-- ---------------------------------------------------------------------------
-- Chips
-- ---------------------------------------------------------------------------
function CS:Data()
  local db = FI.db
  db.casino = db.casino or { chips = self.START, best = 0, spins = 0, hands = 0 }
  return db.casino
end

function CS:Chips() return self:Data().chips end

-- Broke (under the smallest bet)? Reset to the starting chips, as often as it takes.
function CS:CanRefill()
  return self:Data().chips < self.BETS[1]
end

function CS:Refill()
  if not self:CanRefill() then return false end
  local d = self:Data()
  d.chips, d.resets = self.START, (d.resets or 0) + 1
  return true
end

---The count two reports agree on: the second highest (nil with fewer than two). Anyone
---can send the casino channel a made-up number; it takes two players saying it.
function CS.Agreed(reports)
  local a, b = 0, 0
  for _, n in pairs(reports) do
    if n > a then a, b = n, a elseif n > b then b = n end
  end
  return b > 0 and b or nil
end

local function take(bet)
  local d = CS:Data()
  if type(bet) ~= "number" or bet <= 0 or bet > d.chips then return false end
  d.chips = d.chips - bet
  return true
end

CS.Take = function(_, bet) return take(bet) end

local function pay(amount, bet)
  local d = CS:Data()
  d.chips = d.chips + amount
  local won = amount - (bet or 0)
  if won > (d.best or 0) then d.best = won end
end

CS.Pay = function(_, amount, bet) return pay(amount, bet) end

-- ---------------------------------------------------------------------------
-- Blackjack: a 6-deck shoe, the dealer stands on soft 17, blackjack pays 3:2, double
-- on any two cards (after a split too). Split a pair of the same rank (or any two 10-value cards) into two hands,
-- and again, up to 4 hands; split aces get one card each and can't be split again. A
-- 21 made after a split is an ordinary 21, paid 1:1, not a blackjack.
-- ---------------------------------------------------------------------------
CS.RANKS = { "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K" }
CS.SUITS = { "s", "h", "d", "c" }
CS.DECKS = 6
CS.MAX_HANDS = 4

local function newShoe()
  local shoe = {}
  for _ = 1, CS.DECKS do
    for s = 1, 4 do for r = 1, 13 do shoe[#shoe + 1] = { r = r, s = s } end end
  end
  for i = #shoe, 2, -1 do
    local j = math.random(i)
    shoe[i], shoe[j] = shoe[j], shoe[i]
  end
  return shoe
end

local function draw(bj)
  -- a fresh shoe when three quarters are dealt (between hands only, see Deal)
  local c = table.remove(bj.shoe)
  if not c then bj.shoe = newShoe(); c = table.remove(bj.shoe) end
  return c
end

---The best total for some cards, and whether it's soft (an ace counted as 11)
function CS.Total(cards)
  local total, aces = 0, 0
  for _, c in ipairs(cards) do
    if c.r == 1 then aces = aces + 1; total = total + 1
    elseif c.r >= 10 then total = total + 10
    else total = total + c.r end
  end
  if aces > 0 and total + 10 <= 21 then return total + 10, true end
  return total, false
end

local function blackjack(cards) return #cards == 2 and CS.Total(cards) == 21 end

---Two cards that can be split: the same rank, or any two worth 10 (10, J, Q, K)
function CS.IsPair(cards)
  if #cards ~= 2 then return false end
  local a, b = cards[1].r, cards[2].r
  return a == b or (a >= 10 and b >= 10)
end

---A hand's result against the dealer's cards: what comes back on `stake` and what to call
---it. `split`: the hand came from a split (so a 21 in two cards isn't a blackjack).
function CS.HandResult(cards, dealer, stake, split)
  local p, pBJ = CS.Total(cards), not split and blackjack(cards)
  local d, dBJ = CS.Total(dealer), blackjack(dealer)
  if p > 21 then return 0, "Bust" end
  if pBJ and not dBJ then return math.floor(stake * 2.5), "Blackjack!" end
  if dBJ and not pBJ then return 0, "Dealer blackjack" end
  if d > 21 then return stake * 2, "Dealer busts: you win" end
  if p > d then return stake * 2, "You win" end
  if p < d then return 0, "Dealer wins" end
  return stake, "Push: bet back"
end

---What several hands came to, in a few words ("2 won, 1 lost")
function CS.HandsSummary(nets)
  local won, lost, push = 0, 0, 0
  for _, n in ipairs(nets) do
    if n > 0 then won = won + 1 elseif n < 0 then lost = lost + 1 else push = push + 1 end
  end
  local parts = {}
  if won > 0 then parts[#parts + 1] = won .. " won" end
  if lost > 0 then parts[#parts + 1] = lost .. " lost" end
  if push > 0 then parts[#parts + 1] = push .. (push == 1 and " push" or " pushes") end
  return table.concat(parts, ", ")
end

-- The table: kept with your chips (so a /reload or a disconnect mid-hand doesn't lose
-- the bet: the hand is still there to finish), { shoe, hands, hand, dealer = {cards},
-- state, bet, result, paid }
--   hands: { cards, bet, split, aces, doubled, done, result, paid }, played left to right;
--   hand: the one being played. bet: everything staked this round (splits and doubles
--   included); paid: everything that came back.
-- state: "bet" (between hands), "play" (your turn), "done"
function CS:Table()
  local d = self:Data()
  local bj = d.bj
  if type(bj) ~= "table" or type(bj.shoe) ~= "table" or type(bj.hands) ~= "table" then
    bj = { shoe = newShoe(), state = "bet", hands = {}, hand = 1, dealer = {} }
    d.bj = bj
  end
  return bj
end

---The hand being played (nil between rounds)
function CS:Hand()
  local bj = self:Table()
  return bj.hands[bj.hand]
end

local function settle(bj)
  local back, nets = 0, {}
  for i, h in ipairs(bj.hands) do
    h.paid, h.result = CS.HandResult(h.cards, bj.dealer, h.bet, h.split)
    back = back + h.paid
    nets[i] = h.paid - h.bet
  end
  if back > 0 then pay(back, bj.bet) end
  local result = #bj.hands == 1 and bj.hands[1].result or CS.HandsSummary(nets)
  bj.state, bj.result, bj.paid = "done", result, back
  local data = CS:Data()
  data.hands = (data.hands or 0) + 1
  return result, back
end

local function dealerPlays(bj)
  -- only when a hand is still in it (not bust)
  local anyIn = false
  for _, h in ipairs(bj.hands) do if CS.Total(h.cards) <= 21 then anyIn = true end end
  if anyIn then
    while CS.Total(bj.dealer) < 17 do bj.dealer[#bj.dealer + 1] = draw(bj) end -- (stands on every 17)
  end
  return settle(bj)
end

-- on to the next hand still to play, or the dealer's turn when they're all played
local function advance(bj)
  for i, h in ipairs(bj.hands) do
    if not h.done then bj.hand = i; return end
  end
  return dealerPlays(bj)
end

-- a card for the hand being played; 21 or more ends it
local function hit(bj, h)
  h.cards[#h.cards + 1] = draw(bj)
  if CS.Total(h.cards) >= 21 then h.done = true end
end

---Deal a hand for `bet`. false if a hand is on or the bet can't be covered.
function CS:Deal(bet)
  local bj = self:Table()
  if bj.state == "play" then return false end
  if not take(bet) then return false end
  if #bj.shoe < 52 * CS.DECKS / 4 then bj.shoe = newShoe() end
  bj.bet, bj.result, bj.paid, bj.celebrated = bet, nil, nil, nil
  bj.hands = { { cards = { draw(bj), draw(bj) }, bet = bet } }
  bj.hand = 1
  bj.dealer = { draw(bj), draw(bj) }
  bj.state = "play"
  -- a blackjack on either side ends it at once
  if blackjack(bj.hands[1].cards) or blackjack(bj.dealer) then settle(bj) end
  return true
end

function CS:Hit()
  local bj = self:Table()
  local h = self:Hand()
  if bj.state ~= "play" or not h then return end
  hit(bj, h)
  if h.done then advance(bj) end
end

function CS:Stand()
  local bj = self:Table()
  local h = self:Hand()
  if bj.state ~= "play" or not h then return end
  h.done = true
  advance(bj)
end

function CS:CanDouble()
  local bj = self:Table()
  local h = self:Hand()
  return bj.state == "play" and h ~= nil and #h.cards == 2 and self:Chips() >= h.bet
end

function CS:Double()
  local bj = self:Table()
  local h = self:Hand()
  if not self:CanDouble() or not take(h.bet) then return end
  bj.bet = bj.bet + h.bet
  h.bet, h.doubled = h.bet * 2, true
  hit(bj, h)
  h.done = true
  advance(bj)
end

function CS:CanSplit()
  local bj = self:Table()
  local h = self:Hand()
  return bj.state == "play" and h ~= nil and CS.IsPair(h.cards) and not h.aces
    and #bj.hands < CS.MAX_HANDS and self:Chips() >= h.bet
end

---Split the hand being played into two, a card each from the shoe; the new hand waits
---to the right of it. Aces get just the one card each.
function CS:Split()
  local bj = self:Table()
  local h = self:Hand()
  if not self:CanSplit() or not take(h.bet) then return end
  bj.bet = bj.bet + h.bet
  local aces = h.cards[1].r == 1
  local other = { cards = { h.cards[2] }, bet = h.bet, split = true, aces = aces or nil }
  h.cards, h.split, h.aces = { h.cards[1] }, true, aces or nil
  table.insert(bj.hands, bj.hand + 1, other)
  for _, x in ipairs({ h, other }) do
    hit(bj, x)
    if aces then x.done = true end
  end
  advance(bj)
end

-- Landing mid-hand: you stand on what you have
function CS:Finish()
  local bj = self:Data().bj
  if bj and bj.state == "play" then dealerPlays(bj) end
end

-- ---------------------------------------------------------------------------
-- Roulette: a single-zero wheel (37 pockets, 0 to 36). Put chips on as many spots as
-- you like; a number pays 35 to 1, a dozen 2 to 1, red/black, odd/even and 1-18/19-36
-- 1 to 1. The zero loses every outside bet, so about 97% of bets come back over time.
-- ---------------------------------------------------------------------------
-- the pockets in order round the wheel, clockwise from the zero
CS.WHEEL = { 0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10,
  5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26 }
CS.WHEEL_AT = {} -- number -> its place round the wheel (1-37)
for i, n in ipairs(CS.WHEEL) do CS.WHEEL_AT[n] = i end
local REDS = {}
for _, n in ipairs({ 1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36 }) do REDS[n] = true end

---"red", "black" or "green" (the zero)
function CS.RouletteColor(n)
  if n == 0 then return "green" end
  return REDS[n] and "red" or "black"
end

-- The outside bets: what each is called, what it pays (bet included) and the numbers
-- it covers. A number's own spot is "n17" and pays 36 (35 to 1 plus the bet).
CS.OUTSIDE = {
  red   = { label = "Red",    pays = 2, covers = function(n) return REDS[n] == true end },
  black = { label = "Black",  pays = 2, covers = function(n) return n > 0 and not REDS[n] end },
  odd   = { label = "Odd",    pays = 2, covers = function(n) return n % 2 == 1 end },
  even  = { label = "Even",   pays = 2, covers = function(n) return n > 0 and n % 2 == 0 end },
  low   = { label = "1-18",   pays = 2, covers = function(n) return n >= 1 and n <= 18 end },
  high  = { label = "19-36",  pays = 2, covers = function(n) return n >= 19 end },
  d1    = { label = "1st 12", pays = 3, covers = function(n) return n >= 1 and n <= 12 end },
  d2    = { label = "2nd 12", pays = 3, covers = function(n) return n >= 13 and n <= 24 end },
  d3    = { label = "3rd 12", pays = 3, covers = function(n) return n >= 25 end },
}

local function spotNumber(key) local n = key:match("^n(%d+)$"); return n and tonumber(n) end

---A spot's name ("17", "Red", "2nd 12") and what it pays, bet included
function CS.SpotInfo(key)
  local n = spotNumber(key)
  if n then return tostring(n), 36 end
  local o = CS.OUTSIDE[key]
  if o then return o.label, o.pays end
end

---Whether a spot wins when the ball lands on n
function CS.SpotWins(key, n)
  local s = spotNumber(key)
  if s then return s == n end
  local o = CS.OUTSIDE[key]
  return o ~= nil and o.covers(n)
end

---The chips that come back on some bets ({ spot = chips }) when the ball lands on n
function CS.RouletteBack(bets, n)
  local back = 0
  for key, amount in pairs(bets) do
    if CS.SpotWins(key, n) then back = back + amount * (select(2, CS.SpotInfo(key))) end
  end
  return back
end

---A spin of the wheel with some bets ({ spot = chips }). Takes the chips, pays what won.
---Returns the number, the chips paid back and the total staked; nil if the bets aren't
---valid or can't be covered.
function CS:SpinRoulette(bets)
  local total = 0
  for key, amount in pairs(bets) do
    if not CS.SpotInfo(key) or type(amount) ~= "number" or amount <= 0 or amount % 1 ~= 0 then return nil end
    total = total + amount
  end
  if total <= 0 or not take(total) then return nil end
  local n = math.random(0, 36)
  local back = CS.RouletteBack(bets, n)
  if back > 0 then pay(back, total) end
  local d = self:Data()
  d.wheels = (d.wheels or 0) + 1
  return n, back, total
end
