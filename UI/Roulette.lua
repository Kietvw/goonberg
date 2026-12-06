-- Goonberg Terminal: the Roulette tab of the Flight Path Casino (rules in Casino.lua).
-- A single-zero wheel made from the game's own art: a Golden Pearl for the ball and an
-- engineer's gear for the turret in the middle. The pockets are drawn round the wheel
-- and turn with it. Put chips on the board on the right, then spin: the ball races
-- round the rim against the wheel, slows and comes off the rim into its number, a
-- different way each spin (see Endings). Your chips are paid when you spin (landing mid-spin can't lose
-- them); the balance holds a win back until the ball lands.
---@type string, GoonbergTerminal
local _, FI = ...
local W = FI.Widgets
local C = FI.colors
local CS = FI.Casino
local CUI = FI.CasinoUI

-- bets: { spot = chips }, left on the table between spins. last: the latest numbers,
-- newest first. angle: where the wheel stopped.
local R = { bets = {}, last = {}, angle = 0 }
FI.RouletteUI = R

local TAU = 2 * math.pi
local POCKETS = #CS.WHEEL
local STEP = TAU / POCKETS
local WHEEL = 184                                       -- the wheel's size
-- the pockets (radius, size): each one's number on its outer half, where the ball
-- resting on the inner half doesn't cover it
local POCKET_MID, POCKET_W, POCKET_H = 67, 10, 26
local NUMBER_AT = 74
local BALL_TRACK, BALL_REST, BALL = 84, 61, 11           -- the ball: rim, pocket, size
local SETTLE = 0.6                 -- the wheel stops this long after the ball drops in
local SPIN_SPEED = 2.4             -- the wheel's speed at the start (radians a second)
local BX = 212                     -- the board's left edge
local HISTORY = 12

local COLOR = { red = { 0.74, 0.1, 0.1 }, black = { 0.09, 0.09, 0.09 }, green = { 0.08, 0.5, 0.22 } }
local HEX = { red = "ff5050", black = "e6e0d1", green = "4fd17a" }
local FELT = { 0.05, 0.25, 0.12 }
local WOOD = { 0.26, 0.14, 0.06 }
local MASK = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local GEAR = "Interface\\Icons\\INV_Misc_Gear_01"
local COIN = "Interface\\MoneyFrame\\UI-GoldIcon"
local PEARL = 13926 -- Golden Pearl

local function sound(name) if CUI.sound then return CUI.sound(name) end end
local function stopSound(h) if h and StopSound then pcall(StopSound, h, 300) end end

-- A round texture: a colour or a picture cut to a circle by the game's portrait mask
-- (square on a client without masks)
local function circle(parent, size, color, layer, sub)
  local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
  t:SetSize(size, size)
  t:SetPoint("CENTER")
  if color then t:SetColorTexture(color[1], color[2], color[3], color[4] or 1) end
  if parent.CreateMaskTexture and t.AddMaskTexture then
    local m = parent:CreateMaskTexture()
    m:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    m:SetAllPoints(t)
    t:AddMaskTexture(m)
  end
  return t
end

local function rotate(t, radians) if t.SetRotation then t:SetRotation(radians) end end

local function total(bets)
  local n = 0
  for _, v in pairs(bets) do n = n + v end
  return n
end

local function numberText(n)
  return ("|cff%s%d|r"):format(HEX[CS.RouletteColor(n)], n)
end

-- ---------------------------------------------------------------------------
-- Endings: how the ball comes off the rim and into its number, one picked at random
-- each spin. Each is a path over p (0 to 1, from leaving the rim to coming to rest)
-- giving the ball's height (1 on the rim, 0 down in a pocket) and how many pockets it
-- is off the one it ends in. Every path starts on the rim right where the ball is and
-- ends at height 0, 0 pockets off: in its number.
-- ---------------------------------------------------------------------------
local function smooth(x)
  x = math.max(0, math.min(1, x))
  return x * x * (3 - 2 * x)
end
-- n bounces, each lower (decay: how fast they die away); 1 at the start, 0 at the end
local function bounces(p, n, decay)
  return (1 - p) ^ decay * math.abs(math.cos(p * n * math.pi))
end

local ENDINGS = {
  -- straight in: three bounces, each lower
  { leave = 0.62, path = function(p) return bounces(p, 3, 1.3), 0 end },
  -- a rattle: quick little bounces, back and forth over the pockets next door
  { leave = 0.6, path = function(p, s)
    return bounces(p, 6, 2), 0.8 * s.side * math.sin(p * 6 * math.pi) * (1 - p)
  end },
  -- so close: it settles in the pocket next door (or the one past it), sits there,
  -- then pops out and hops into its number
  { leave = 0.58, secs = 0.8, path = function(p, s)
    local off = s.side * s.near
    if p < 0.45 then return bounces(p / 0.45, 2, 1.2), off * smooth(p / 0.35) end
    if p < 0.7 then return 0, off end
    local q = (p - 0.7) / 0.3
    local h = q < 0.75 and 0.7 * math.sin(q / 0.75 * math.pi) or 0.12 * math.sin((q - 0.75) / 0.25 * math.pi)
    return h, off * (1 - smooth(q / 0.75))
  end },
  -- a slow one: it hangs on the rim, spirals in and drops softly at the last moment
  { leave = 0.7, secs = 0.6, path = function(p)
    if p < 0.8 then return 1 - 0.35 * smooth(p / 0.8), 0 end
    return 0.65 * bounces((p - 0.8) / 0.2, 1.5, 1.5), 0
  end },
  -- a skater: it lands on the pocket edges and skips along a few of them before it
  -- falls in
  { leave = 0.6, secs = 0.4, path = function(p, s)
    local edge = 0.16
    if p < 0.25 then return 1 - (1 - edge) * smooth(p / 0.25), s.near * 1.5 * smooth(p / 0.25) end
    if p < 0.85 then
      local q = (p - 0.25) / 0.6
      return edge + 0.05 * math.abs(math.sin(q * 9 * math.pi)), s.near * 1.5 * (1 - smooth(q))
    end
    return edge * bounces((p - 0.85) / 0.15, 2, 1), 0
  end },
}
R.ENDINGS = ENDINGS

-- ---------------------------------------------------------------------------
-- Building
-- ---------------------------------------------------------------------------
-- a spot on the board you can put chips on
function R:Spot(key, w, h, color)
  local b = CreateFrame("Button", nil, self.frame, "BackdropTemplate")
  b:SetSize(w, h)
  b:SetFrameLevel(self.frame:GetFrameLevel() + 3)
  b:SetBackdrop({ bgFile = W.WHITE, edgeFile = W.WHITE, edgeSize = 1 })
  b:SetBackdropColor(color[1], color[2], color[3], 1)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.key = key
  local isNumber = key:sub(1, 1) == "n"
  b.text = W.Text(b, 11, { 1, 1, 1 }, isNumber, nil, true)
  b.text.raw = true -- (white on red, black and green in every skin)
  b.text:SetTextColor(1, 1, 1)
  b.text:SetPoint("CENTER", 0, 0)
  b.text:SetJustifyH("CENTER")
  b.label = (CS.SpotInfo(key))
  b.text:SetText(FI.Tr(b.label))
  -- a chip on a number: a gold coin in its corner (the amount is on hover)
  b.chip = b:CreateTexture(nil, "OVERLAY")
  b.chip:SetSize(9, 9)
  b.chip:SetPoint("TOPRIGHT", 2, 2)
  b.chip:SetTexture(COIN)
  b.chip:Hide()
  b:SetScript("OnClick", function(s, button) R:Place(s.key, button == "RightButton") end)
  b:SetScript("OnEnter", function(s) R:SpotTooltip(s) end)
  b:SetScript("OnLeave", GameTooltip_Hide)
  self.spots[key] = b
  return b
end

function R:Build(parent)
  if self.frame then return self.frame end
  local f = CreateFrame("Frame", nil, parent)
  f:SetPoint("TOPLEFT", 0, -100)
  f:SetPoint("BOTTOMRIGHT")
  f:Hide()
  self.frame = f

  -- the wheel: a gold rim, a wooden track for the ball, the pockets, and a gear turret
  local wheel = CreateFrame("Frame", nil, f)
  wheel:SetSize(WHEEL, WHEEL)
  wheel:SetPoint("TOPLEFT", 14, -4)
  self.wheel = wheel
  circle(wheel, WHEEL, C.gold, "BACKGROUND", 0)
  circle(wheel, WHEEL - 8, WOOD, "BACKGROUND", 1)
  circle(wheel, WHEEL - 16, { 0.17, 0.09, 0.04 }, "BACKGROUND", 2)
  circle(wheel, (POCKET_MID + POCKET_H / 2 + 1) * 2, { 0.04, 0.04, 0.04 }, "BORDER", 0)
  self.tiles = {}
  for i, n in ipairs(CS.WHEEL) do
    local t = wheel:CreateTexture(nil, "ARTWORK", nil, 0)
    t:SetSize(POCKET_W, POCKET_H)
    local c = COLOR[CS.RouletteColor(n)]
    t:SetColorTexture(c[1], c[2], c[3], 1)
    self.tiles[i] = t
  end
  -- The numbers, upright, on the outer half of their pockets. They're under the game's
  -- usual smallest size (11) to fit 37 of them round the wheel: the casino's corner grip
  -- makes the whole window bigger if they're hard to read.
  self.numbers = {}
  for i, n in ipairs(CS.WHEEL) do
    local fs = wheel:CreateFontString(nil, "OVERLAY")
    fs:SetFont(W.NUMFONT or STANDARD_TEXT_FONT, 9, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
    fs:SetTextColor(1, 1, 1)
    fs:SetText(FI.Tr(n))
    self.numbers[i] = fs
  end
  circle(wheel, (POCKET_MID - POCKET_H / 2 - 1) * 2, { 0.42, 0.26, 0.1 }, "ARTWORK", 1)
  local gear = circle(wheel, 76, nil, "ARTWORK", 2)
  gear:SetTexture(GEAR)
  gear:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  self.gear = gear
  -- the number the ball landed on, over the turret
  local top = CreateFrame("Frame", nil, wheel)
  top:SetAllPoints()
  top:SetFrameLevel(wheel:GetFrameLevel() + 5)
  self.center = W.Text(top, 26, { 1, 1, 1 }, true, "THICKOUTLINE")
  self.center.raw = true
  self.center:SetPoint("CENTER", 0, 0)
  self.center:SetJustifyH("CENTER")
  -- the ball
  local ball = CreateFrame("Frame", nil, wheel)
  ball:SetSize(BALL, BALL)
  ball:SetFrameLevel(wheel:GetFrameLevel() + 8)
  self.ballTex = circle(ball, BALL, nil, "OVERLAY", 0)
  self.ballTex:SetTexCoord(0.12, 0.88, 0.12, 0.88)
  self.ball = ball

  self.result = W.Text(f, 13, C.text)
  self.result:SetPoint("TOP", wheel, "BOTTOM", 0, -6)
  self.result:SetJustifyH("CENTER")
  self.history = W.Text(f, 11, C.muted)
  self.history:SetPoint("TOP", self.result, "BOTTOM", 0, -5)
  self.history:SetJustifyH("CENTER")

  -- the board: the zero, 1-36 in three rows, the dozens, then the even-money bets
  local board = W.Box(f, FELT, C.border, 1, true)
  board:SetPoint("TOPLEFT", BX - 3, -1)
  board:SetSize(426 - BX + 6, 140)
  board:SetFrameLevel(f:GetFrameLevel())
  self.spots = {}
  self:Spot("n0", 18, 58, COLOR.green):SetPoint("TOPLEFT", BX, -4)
  for col = 1, 12 do
    for row = 1, 3 do
      local n = 3 * col - (row - 1)
      self:Spot("n" .. n, 15, 18, COLOR[CS.RouletteColor(n)])
        :SetPoint("TOPLEFT", BX + 20 + (col - 1) * 16, -4 - (row - 1) * 20)
    end
  end
  local outside = { { "d1", "d2", "d3" }, { "low", "even", "red" }, { "black", "odd", "high" } }
  for line, keys in ipairs(outside) do
    for k, key in ipairs(keys) do
      local color = key == "red" and COLOR.red or key == "black" and COLOR.black or { 0.07, 0.33, 0.17 }
      self:Spot(key, 62, 20, color):SetPoint("TOPLEFT", BX + 20 + (k - 1) * 64, -66 - (line - 1) * 24)
    end
  end

  -- what's on the table (or how to bet)
  self.summary = W.Text(f, 11, C.soft)
  self.summary:SetPoint("TOPLEFT", BX, -146)
  self.summary:SetPoint("RIGHT", f, "RIGHT", -14, 0)
  self.summary:SetWordWrap(true)
  self.summary:SetJustifyH("LEFT")

  local spin = W.Button(f, "SPIN", 120, 30, "gold")
  spin:SetPoint("BOTTOMRIGHT", -14, 14)
  spin:SetScript("OnClick", function() R:Spin() end)
  self.spinBtn = spin
  local clear = W.Button(f, "Clear bets", 90, 30, "ghost")
  clear:SetPoint("RIGHT", spin, "LEFT", -8, 0)
  clear:SetScript("OnClick", function() R:Clear() end)
  self.clearBtn = clear
  self.session = W.Text(f, 11, C.soft)
  self.session:SetPoint("BOTTOMLEFT", 14, 52)
  self.session:SetPoint("RIGHT", f, "RIGHT", -14, 0)

  self:Lay(self.angle, 0, BALL_REST)
  self.ball:Hide()
  return f
end

-- ---------------------------------------------------------------------------
-- The wheel
-- ---------------------------------------------------------------------------
-- Everything in its place for the wheel at `angle` (clockwise from the top) and the
-- ball `phi` past it, `r` from the middle
function R:Lay(angle, phi, r)
  local wheel = self.wheel
  for i, t in ipairs(self.tiles) do
    local a = angle + (i - 1) * STEP
    t:SetPoint("CENTER", wheel, "CENTER", math.sin(a) * POCKET_MID, math.cos(a) * POCKET_MID)
    rotate(t, -a)
    self.numbers[i]:SetPoint("CENTER", wheel, "CENTER", math.sin(a) * NUMBER_AT, math.cos(a) * NUMBER_AT)
  end
  rotate(self.gear, -angle)
  local b = angle + phi
  self.ball:SetPoint("CENTER", wheel, "CENTER", math.sin(b) * r, math.cos(b) * r)
end

function R:Animate(elapsed)
  local s = self.spin
  if not s then self.frame:SetScript("OnUpdate", nil); return end
  s.t = s.t + elapsed
  local t = math.min(s.t, s.stop)
  -- the wheel slows evenly to a stop
  local angle = s.start + SPIN_SPEED * (t - t * t / (2 * s.stop))
  -- the ball runs against it, slowing until it moves with the wheel
  local x = math.min(t / s.drop, 1)
  local phi = s.phi0 + s.delta * (1 - (1 - x) ^ 3)
  local r = BALL_TRACK
  local e = s.ending
  if x >= e.leave then
    -- off the rim, along this spin's ending
    local h, off = e.path((x - e.leave) / (1 - e.leave), s)
    r = BALL_REST + (BALL_TRACK - BALL_REST) * h
    phi = phi + off * STEP
  end
  -- a click each time it comes down on the pockets
  if r <= BALL_REST + 0.6 then
    if s.up then s.up = false; sound("PUT_DOWN_SMALL_CHAIN") end
  elseif r > BALL_REST + 2 then
    s.up = true
  end
  if s.t > s.drop then
    -- a little rattle in the pocket
    local k = s.t - s.drop
    phi = phi + 0.04 * math.sin(k * 30) * math.max(0, 1 - k / 0.4)
    if not s.landed then
      s.landed = true
      stopSound(s.loop)
      self.center:SetText(FI.Tr(numberText(s.n)))
    end
  end
  self:Lay(angle, phi, r)
  if s.t >= s.stop then
    self.angle = angle % TAU
    self:Finish()
  end
end

-- ---------------------------------------------------------------------------
-- Betting
-- ---------------------------------------------------------------------------
---Put a chip of the bet size on a spot (remove: take everything off it)
function R:Place(key, remove)
  if self.spin then return end
  self.note = nil
  if remove then
    if self.bets[key] then
      self.bets[key] = nil
      sound("IG_BACKPACK_COIN_SELECT")
    end
  else
    local bet = CUI.bet or CS.BETS[1]
    if total(self.bets) + bet > CS:Chips() then
      self.note = "|cffff6060Not enough chips for another " .. FI.Number(bet) .. ".|r"
    else
      self.bets[key] = (self.bets[key] or 0) + bet
      sound("IG_BACKPACK_COIN_SELECT")
    end
  end
  self.won = nil
  self:Refresh()
  if GameTooltip:GetOwner() == self.spots[key] then self:SpotTooltip(self.spots[key]) end
end

function R:Clear()
  if self.spin then return end
  wipe(self.bets)
  self.note, self.won = nil, nil
  self:Refresh()
end

function R:SpotTooltip(b)
  local name, pays = CS.SpotInfo(b.key)
  GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
  local n = tonumber(b.key:match("^n(%d+)$"))
  if n then
    local col = CS.RouletteColor(n)
    GameTooltip:AddLine(FI.Tr(("%s  |cff%s%s|r"):format(name, HEX[col], col:sub(1, 1):upper() .. col:sub(2))), 1, 0.82, 0)
  else
    GameTooltip:AddLine(FI.Tr(name), 1, 0.82, 0)
  end
  GameTooltip:AddDoubleLine(FI.Tr("Pays"), FI.Tr(("%d to 1"):format(pays - 1)), 0.62, 0.6, 0.56, 1, 1, 1)
  local on = self.bets[b.key]
  if on then GameTooltip:AddDoubleLine(FI.Tr("Your chips on it"), FI.Tr(FI.Number(on)), 0.62, 0.6, 0.56, 1, 0.82, 0) end
  if not n and b.key ~= "n0" then GameTooltip:AddLine(FI.Tr("The zero loses it."), 0.62, 0.6, 0.56) end
  GameTooltip:AddLine(FI.Tr(("|cff9e998fClick: put %s on it.%s|r"):format(FI.Number(CUI.bet or CS.BETS[1]), on and " Right-click: take it off." or "")))
  GameTooltip:Show()
end

-- ---------------------------------------------------------------------------
-- Spinning
-- ---------------------------------------------------------------------------
function R:Spin()
  if self.spin then return end
  if total(self.bets) == 0 then
    self.note = "Put some chips on the board first."
    return self:Refresh()
  end
  local bets = {}
  for k, v in pairs(self.bets) do bets[k] = v end
  local n, back, staked = CS:SpinRoulette(bets)
  if not n then
    self.note = "|cffff6060Not enough chips for these bets: take some off.|r"
    return self:Refresh()
  end
  CUI.pendingWin = back > 0 and back or nil
  -- The ball starts anywhere on the rim and makes its turns against the wheel, plus
  -- whatever it takes to end over its number's pocket.
  -- The ending, how long the ball runs (4.6 to 5.6 seconds, plus what the ending needs)
  -- and its turns against the wheel (3 to 5) change every spin.
  local phi0 = math.random() * TAU
  local target = (CS.WHEEL_AT[n] - 1) * STEP
  local ending = ENDINGS[math.random(#ENDINGS)]
  local drop = 4.6 + math.random() + (ending.secs or 0)
  self.spin = { t = 0, n = n, back = back, staked = staked, bets = bets, start = self.angle, up = true,
    ending = ending, side = math.random(2) == 1 and 1 or -1, near = math.random(2), drop = drop, stop = drop + SETTLE,
    phi0 = phi0, delta = -(TAU * math.random(3, 5) + ((phi0 - target) % TAU)) }
  self.note, self.won = nil, nil
  self.center:SetText("")
  self.result:SetText("")
  self.ballTex:SetTexture(FI:ItemIcon(PEARL))
  self.ball:Show()
  sound("UI_BONUS_LOOT_ROLL_START")
  self.spin.loop = sound("UI_BONUS_LOOT_ROLL_LOOP")
  self.frame:SetScript("OnUpdate", function(_, e) R:Animate(e) end)
  CUI:Refresh()
end

-- the ball has landed: what came back, the history, a celebration for a big one
function R:Finish(quiet)
  local s = self.spin
  if not s then return end
  self.spin = nil
  self.frame:SetScript("OnUpdate", nil)
  stopSound(s.loop)
  CUI.pendingWin = nil
  local final = (s.phi0 + s.delta)
  self:Lay(self.angle, final, BALL_REST)
  self.center:SetText(FI.Tr(numberText(s.n)))
  table.insert(self.last, 1, s.n)
  while #self.last > HISTORY do table.remove(self.last) end
  self.won = s.n

  local net = s.back - s.staked
  local ss = CUI.Session()
  ss.spins = ss.spins + 1
  ss.net = ss.net + net
  if net > 0 then
    ss.streak = ss.streak + 1
    ss.best = math.max(ss.best, net)
  elseif net < 0 then
    ss.streak = 0
  end
  local col = CS.RouletteColor(s.n)
  local name = ("%s %s"):format(numberText(s.n), col:sub(1, 1):upper() .. col:sub(2))
  if net > 0 then
    self.result:SetText(FI.Tr(("%s  ·  |cff66c761+%s chips|r"):format(name, FI.Number(net))))
  elseif net < 0 then
    self.result:SetText(FI.Tr(("%s  ·  |cffff6060-%s|r"):format(name, FI.Number(-net))))
  else
    self.result:SetText(FI.Tr(name .. "  ·  |cffc8c8c8bets back|r"))
  end
  if s.back > 0 then CUI:ShowGain(s.back) end
  if not quiet then
    sound("PUT_DOWN_SMALL_CHAIN")
    if s.bets["n" .. s.n] then
      sound("UI_EPICLOOT_TOAST")
      CUI:Celebrate("STRAIGHT UP!", C.gold, ("%d  ·  +%s chips"):format(s.n, FI.Number(net)), 2.6)
      CUI:CoinBurst(30)
    elseif net > 0 then
      sound("LOOT_WINDOW_COIN_SOUND")
      if net >= s.staked * 2 then
        CUI:Celebrate("BIG WIN!", C.up, ("+%s chips"):format(FI.Number(net)), 1.8)
        CUI:CoinBurst(14)
      else
        CUI:CoinBurst(6)
      end
    end
  end
  CUI:Refresh()
end

-- ---------------------------------------------------------------------------
-- Drawing
-- ---------------------------------------------------------------------------
function R:Refresh()
  if not self.frame or not self.frame:IsShown() then return end
  local bets, staked = self.bets, total(self.bets)
  local spinning = self.spin ~= nil
  for key, b in pairs(self.spots) do
    local on = bets[key]
    local isNumber = key:sub(1, 1) == "n"
    if isNumber then
      b.chip:SetShown(on ~= nil)
    else
      b.text:SetText(FI.Tr(on and ("%s  |cffffd100%s|r"):format(b.label, FI.Number(on)) or b.label))
    end
    -- the edge: white on the number that came up, green on a bet that won, gold on a
    -- bet that's down
    local edge = C.border
    if self.won and key == "n" .. self.won then edge = { 1, 1, 1 }
    elseif self.won and on and CS.SpotWins(key, self.won) then edge = C.up
    elseif on then edge = C.gold end
    b:SetBackdropBorderColor(edge[1], edge[2], edge[3], 1)
    b:SetEnabled(not spinning)
  end

  local chips = CS:Chips()
  if self.note then
    self.summary:SetText(FI.Tr(self.note))
  elseif staked == 0 then
    self.summary:SetText(FI.Tr(("Click a spot to put %s on it, as many as you like; right-click takes it off. A number pays 35 to 1, a dozen 2 to 1, the rest 1 to 1.")
      :format(FI.Number(CUI.bet or CS.BETS[1]))))
  else
    local parts = {}
    local keys = {}
    for k in pairs(bets) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b2) return bets[a] > bets[b2] or (bets[a] == bets[b2] and a < b2) end)
    for _, k in ipairs(keys) do parts[#parts + 1] = ("%s %s"):format((CS.SpotInfo(k)), FI.Number(bets[k])) end
    local line = ("On the table: |cffffd100%s|r  ·  %s"):format(FI.Number(staked), table.concat(parts, ", "))
    if not spinning and staked > chips then
      line = line .. ("\n|cffff6060More than your %s chips: take some off.|r"):format(FI.Number(chips))
    elseif not spinning then
      line = line .. "\n|cff9e998fYour bets stay on for the next spin.|r"
    end
    self.summary:SetText(FI.Tr(line))
  end

  local hist = {}
  for i, n in ipairs(self.last) do hist[i] = numberText(n) end
  self.history:SetText(FI.Tr(#hist > 0 and ("Last: " .. table.concat(hist, " ")) or ""))
  if not spinning and #self.last == 0 then self.result:SetText(FI.Tr("|cff9e998fPlace your bets.|r")) end

  self.spinBtn:SetEnabled(not spinning and staked > 0 and staked <= chips)
  self.clearBtn:SetEnabled(not spinning and staked > 0)
  self.session:SetText(FI.Tr(CUI.sessionLine or ""))
end

function R:Show(on)
  if not self.frame then return end
  self.frame:SetShown(on)
  if on then self:Refresh() end
end

-- the casino closing (or landing) mid-spin: the ball drops where it was going (the
-- chips are already paid)
function R:Closed()
  if self.spin then
    self.angle = (self.spin.start + SPIN_SPEED * self.spin.stop / 2) % TAU
    self:Finish(true)
  end
end
