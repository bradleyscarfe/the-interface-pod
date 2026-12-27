--[[
Frames: you and your target. A round portrait with a ring, two slanted bars beside it, the name above them and the cast bar
below. The target's is the same frame mirrored: its bars empty towards your side and only its words are not turned around.

Everything is placed from the sizes in the settings by Unit:Layout, the way the design's page does it. x goes from the
portrait's side, so At() is all that knows about mirroring.
]]

local _, UI = ...
local Style, Look, Anim, Parts, Settings, Units = UI.Style, UI.Look, UI.Anim, UI.Parts, UI.Settings, UI.Units

local PLAYER_CLASS = select(2, UnitClass("player"))
local HAS_COMBO = PLAYER_CLASS == "ROGUE" or PLAYER_CLASS == "DRUID"
local COMBO_MAX = 5
local DRAGON = { elite = "dragonElite", rare = "dragonRare", rareelite = "dragonRareelite", worldboss = "dragonElite" }

local Unit = {}

function Unit:Get(key)
	return Settings.Get(self.key, key)
end

-- Puts a piece at x from the portrait's side and y from the top.
function Unit:At(region, x, y, on)
	region:ClearAllPoints()
	if self.flip then
		region:SetPoint("TOPRIGHT", on or self.content, "TOPRIGHT", -x, -y)
	else
		region:SetPoint("TOPLEFT", on or self.content, "TOPLEFT", x, -y)
	end
end

function Unit:Refresh(instantly)
	if not self.at then -- not laid out yet
		return
	end
	if not UnitExists(self.unit) then
		if UI.editing then
			self:Sample()
		end
		return
	end
	self:Health(instantly)
	self:Power(instantly)
	self:Names()
	self:Reach()
	self:Portrait()
	self:Combo()
end

-- How much of someone's health is on its way back, and how much a shield takes first: neither more than is missing. The game
-- does the sum, as all of it is hidden from us.
local incoming
local function Extra(unit)
	if not incoming then
		incoming = CreateUnitHealPredictionCalculator()
		incoming:SetIncomingHealClampMode(Enum.UnitIncomingHealClampMode.MissingHealth)
		incoming:SetDamageAbsorbClampMode(Enum.UnitDamageAbsorbClampMode.MissingHealth)
	end
	UnitGetDetailedHealPrediction(unit, nil, incoming)
	return (incoming:GetIncomingHeals()), (incoming:GetDamageAbsorbs())
end

function Unit:Health(instantly)
	local unit = self.unit
	local max = UnitHealthMax(unit)
	self.health:Fill(UnitHealth(unit), max, instantly)
	self.health:PaintByHealth(unit)
	self.health:Light(UnitHealthPercent(unit, true, Style.SparkCurve()))
	local heal, shield = Extra(unit)
	self.health:Extra(heal, shield, max)
	Units.WriteHealth(self.healthText, unit, "both")
end

function Unit:Power(instantly)
	local unit = self.unit
	local kind, token = UnitPowerType(unit)
	local value, max = UnitPower(unit, kind), UnitPowerMax(unit, kind)
	local none = not UI.issecret(max) and max == 0
	self.power:Fill(none and 0 or value, none and 1 or max, instantly)
	self.power:Paint(Look.meter[token] or Look.meter.MANA)
	self.power:Light(none and 0 or UnitPowerPercent(unit, kind, false, Style.SparkCurve()))
	if none then
		self.powerText:SetText("")
	else
		self.powerText:SetFormattedText("%s / %s", BreakUpLargeNumbers(value), BreakUpLargeNumbers(max))
	end
end

-- The ring says who someone is: a player's class, or how they feel about you.
function Units.RingColour(unit)
	if UnitIsPlayer(unit) then
		local _, class = UnitClass(unit)
		if UI.issecret(class) then
			return C_ClassColor.GetClassColor(class):GetRGB()
		elseif Look.classRing[class] then
			return unpack(Look.classRing[class])
		end
	end
	local reaction = UnitReaction(unit, "player") or 5
	return unpack(Look.reaction[UnitIsTapDenied(unit) and "tapped" or reaction >= 5 and "friendly" or reaction == 4 and "neutral" or "hostile"])
end

-- The circles around the portrait, in their order: the level (a skull for a boss), then what applies.
function Unit:Names()
	local unit = self.unit
	self.name:SetText((UnitName(unit)))
	self.ring:SetVertexColor(Units.RingColour(unit))
	local kind = Units.Kind(unit)
	local boss = kind and kind[1] == "boss"
	local level = self.circles.level
	level.text:SetText(not boss and UnitEffectiveLevel(unit) or "")
	level.mark:SetShown(boss or false)
	if unit == "player" then
		local state = self.circles.state
		state:SetShown(kind ~= nil)
		if kind then
			Units.Mark(state.mark, { kind[1], "mark" })
		end
		local leader = UnitIsGroupLeader(unit)
		self.circles.leader:SetShown(leader)
	else
		self.circles.leader:SetShown(false)
		local raid = self.circles.raid
		Units.RaidMark(raid.mark, unit)
		raid:SetShown(raid.mark:IsShown())
		self:Dragon(boss and "worldboss" or UnitClassification(unit))
	end
	self:PlaceCircles()
end

function Unit:Dragon(rank)
	local picture = self:Get("dragon") and self:Get("portrait") and DRAGON[rank]
	self.dragon:SetShown(picture and true or false)
	if picture then
		self.dragon:SetTexture(Look.picture[picture])
	end
end

function Unit:PlaceCircles()
	local at = self.at
	local place = 0
	self.circles.level:SetShown(self:Get("level") == true)
	for _, circle in ipairs({ self.circles.level, self.circles.state, self.circles.raid, self.circles.leader }) do
		if circle:IsShown() then
			if at.disc > 0 then
				local angle = math.rad(315) - place * at.step
				self:At(circle, at.disc / 2 + math.sin(angle) * at.orbit - Look.frame.level / 2, at.discY + at.disc / 2 - math.cos(angle) * at.orbit - Look.frame.level / 2)
			else -- without a portrait: on the bars' end, and on outwards
				self:At(circle, -place * (Look.frame.level + 2), at.middle - Look.frame.level / 2)
			end
			place = place + 1
		end
	end
end

function Unit:Reach()
	self:SetAlpha(UnitIsPlayer(self.unit) and not UnitIsConnected(self.unit) and Look.dimmed or 1)
end

function Unit:Portrait()
	if self:Get("portrait") then
		SetPortraitTexture(self.portrait, self.unit)
	end
end

function Unit:Combo()
	if self.points then
		local on = self:Get("combo") and (PLAYER_CLASS ~= "DRUID" or UnitPowerType("player") == Enum.PowerType.Energy)
		local points = on and GetComboPoints("player", "target") or 0
		for _, gate in ipairs(self.points.gates) do
			gate:SetValue(points)
		end
		self.points:SetShown(UI.issecret(points) or points > 0)
	end
end

--[[ How many combo points there are can be hidden from us, so nothing here asks. Everything that comes with a point hangs on
	a "gate": an unseen bar that is empty below that many points and full from there on. ]]
local function Gate(parent, points)
	local gate = CreateFrame("StatusBar", nil, parent)
	gate:SetStatusBarTexture(Look.picture.white)
	gate:SetStatusBarColor(1, 1, 1, 0)
	gate:SetMinMaxValues(points - 1, points)
	gate:SetValue(0)
	gate.open = gate:GetStatusBarTexture()
	return gate
end

local function Gradient(texture, colours)
	texture:SetGradient("VERTICAL", CreateColor(unpack(colours[2])), CreateColor(unpack(colours[1])))
end

local function NewPoints(content)
	local look = Look.combo
	local points = CreateFrame("Frame", nil, content)
	points:SetFrameLevel(content:GetFrameLevel() + 1)
	-- The first point shows it all, with the room for the glow around it.
	local first = Gate(points, 1)
	first:SetPoint("TOPLEFT", -look.glow, look.glow)
	first:SetPoint("BOTTOMRIGHT", look.glow, -look.glow)
	local clip = CreateFrame("Frame", nil, points)
	clip:SetAllPoints(first.open)
	clip:SetClipsChildren(true)
	local all = Gate(clip, COMBO_MAX)
	all:SetAllPoints(first)
	local glow = Style.Texture(all, "BACKGROUND", "halo", "proc")
	glow:SetTextureSliceMargins(28, 28, 28, 28)
	glow:SetScale(0.5)
	glow:SetAllPoints(all.open)

	local tray = CreateFrame("Frame", nil, clip)
	tray:SetAllPoints(points)
	tray:SetFrameLevel(all:GetFrameLevel() + 1)
	Style.Tray(tray)
	local bar = CreateFrame("Frame", nil, tray)
	bar:SetPoint("TOPLEFT", Look.border, -Look.border)
	bar:SetPoint("BOTTOMRIGHT", -Look.border, Look.border)
	local empty = Style.Texture(bar, "BACKGROUND")
	empty:SetVertexColor(unpack(look.empty))
	empty:SetAllPoints()
	points.gates = { first, all }
	-- The points lean, and meet under the gaps, whose picture has the smooth edges.
	for i = 1, COMBO_MAX do
		local gate = Gate(bar, i)
		gate:SetFrameLevel(bar:GetFrameLevel() + 1)
		gate.piece = Style.Texture(gate, "ARTWORK")
		gate.piece:SetAllPoints(gate.open)
		Gradient(gate.piece, look.some)
		points[i] = gate
		table.insert(points.gates, gate)
	end
	local five = Gate(bar, COMBO_MAX)
	five:SetAllPoints(bar)
	five:SetFrameLevel(bar:GetFrameLevel() + 2)
	local gold = Style.Texture(five, "ARTWORK")
	gold:SetAllPoints(five.open)
	Gradient(gold, look.all)
	table.insert(points.gates, five)
	local over = CreateFrame("Frame", nil, bar)
	over:SetAllPoints()
	over:SetFrameLevel(bar:GetFrameLevel() + 3)
	points.gaps = {}
	for i = 1, COMBO_MAX - 1 do
		points.gaps[i] = Style.Texture(over, "ARTWORK", "gap", "black")
	end
	Style.Sliced(over, "BORDER", "corners", "black")

	-- The cast bar stands below this one: under the frame without points, and under the points with them.
	points.low = Gate(content, 1)
	points.low:SetOrientation("VERTICAL")
	points.low:SetReverseFill(true)
	table.insert(points.gates, points.low)

	function points:Layout(width)
		local border, height, gap = Look.border, look.height, look.gap
		self:SetSize(width, height + 2 * border)
		local inner, lean = width - 2 * border, Look.lean * height
		local piece = (inner - (COMBO_MAX - 1) * gap) / COMBO_MAX
		for i = 1, COMBO_MAX do
			local from, to = i == 1 and 0 or (i - 1) * (piece + gap) - gap / 2, i == COMBO_MAX and inner or i * (piece + gap) - gap / 2
			self[i]:SetPoint("TOPLEFT", bar, from, 0)
			self[i]:SetSize(to - from, height)
			local left, right = i == 1 and 0 or lean / 2, i == COMBO_MAX and 0 or lean / 2
			for corner, x in ipairs({ left, -left, right, -right }) do
				self[i].piece:SetVertexOffset(corner, x, 0)
			end
			if self.gaps[i] then
				self.gaps[i]:SetSize(gap + lean, height)
				self.gaps[i]:SetPoint("CENTER", bar, "LEFT", to, 0)
			end
		end
		self.low:SetSize(1, height + 2 * border + Look.frame.castGap)
	end
	return points
end

-- The numbers come and go with the mouse, unless they always or never show.
function Unit:Numbers(instantly)
	local how = self:Get("numbers")
	Anim.Fade(self.numbers, (how == "always" or how == "hover" and (self.over or UI.editing)) and 1 or 0, instantly and 0 or nil)
end

-- What move mode shows for someone who isn't there.
function Unit:Sample()
	self.name:SetText(self.sample)
	self.ring:SetVertexColor(unpack(Look.reaction.hostile))
	self.health:Paint(Look.meter.health)
	self.health:Fill(62, 100, true)
	self.health:Light(Look.spark.strength)
	self.health:Extra(0, 0, 100)
	self.healthText:SetText("1,894 / 3,055")
	self.power:Paint(Look.meter.MANA)
	self.power:Fill(90, 100, true)
	self.power:Light(Look.spark.strength)
	self.powerText:SetText("1,512 / 1,680")
	self.portrait:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
	self.circles.level.text:SetText("60")
	self.circles.level.mark:Hide()
	self.circles.raid:Hide()
	self.circles.leader:Hide()
	self:Dragon("elite")
	self:PlaceCircles()
	self:SetAlpha(1)
end

--[[ Where everything is, from the sizes chosen. The portrait's middle is level with that of the bars; they start behind the
	portrait and lean away from it at their end, and the power bar and the cast bar are tucked in under that. ]]
function Unit:Layout()
	local f, border, lean = Look.frame, Look.border, Look.lean
	local width, health, power = self:Get("width"), self:Get("health"), self:Get("power")
	local face, name = self:Get("portrait"), Look.font.label.size
	local across = border * math.sqrt(1 + lean * lean) -- a slanted border, measured straight across
	local bodyHeight = health + (power > 0 and power + border or 0) + 2 * border
	local disc = face and Look.frame.portrait + 2 * border or 0
	local healthY = math.max(border + name + 2 * f.nameSpace, disc / 2 - bodyHeight / 2 + border)
	local bodyY = healthY - border
	local discY = bodyY + bodyHeight / 2 - disc / 2
	local radius, orbit = disc / 2, disc / 2 + f.out
	local low = bodyY + bodyHeight
	local at = { disc = disc, discY = discY, orbit = orbit, middle = bodyY + bodyHeight / 2 }
	self.at = at

	local bodyX = face and radius or f.level / 2
	local barX = bodyX + border
	local castX = bodyX
	if face then
		at.step = 2 * math.asin((f.level + f.apart) / (2 * orbit))
		-- The bars start where the portrait covers them at every height, and the cast bar where the portrait's edge meets the bars'.
		local far = math.max(math.abs(healthY - discY - radius), math.abs(low - border - discY - radius))
		barX = math.floor(radius + math.sqrt(math.max(0, radius * radius - far * far))) - 1
		castX = radius + math.sqrt(math.max(0, radius * radius - (low - discY - radius) ^ 2)) + f.castGap
	end
	local tall = math.max(low, discY + disc)
	at.tall, at.nameX, at.nameY = tall, face and disc or bodyX + border, healthY - border - f.nameSpace - name
	at.width = width

	self.content:SetSize(width, tall)
	self.disc:SetShown(face)
	if face then
		self.disc:SetSize(disc, disc)
		self:At(self.disc, 0, discY)
		self.dragon:SetSize(disc * f.dragon, disc * f.dragon)
	end

	-- The black behind the bars, and its slanted end.
	local endWidth = Style.EndWidth("bodyEnd", bodyHeight)
	self.body:SetSize(width - bodyX - endWidth, bodyHeight)
	self:At(self.body, bodyX, bodyY)
	self.bodyEnd:SetSize(endWidth, bodyHeight)
	self:At(self.bodyEnd, width - endWidth, bodyY)

	self:At(self.health, barX, healthY)
	self.health:Layout(width - (lean * border + across) - barX, health, lean * health)
	local powerY = border + health + border -- in the body
	self.power:SetShown(power > 0)
	self:At(self.power, barX, bodyY + powerY)
	self.power:Layout(width - (lean * powerY + across) - barX, math.max(1, power), lean * power)

	-- Both numbers have one middle: that of the bars from the portrait to the slant.
	local middle = ((face and disc or bodyX) + width - lean * bodyHeight / 2) / 2 - barX
	for text, bar in pairs({ [self.healthText] = self.health, [self.powerText] = self.power }) do
		text:ClearAllPoints()
		text:SetPoint("CENTER", bar, self.flip and "RIGHT" or "LEFT", self.flip and -middle or middle, 0)
	end
	self.powerText:SetShown(power >= Look.font.number.size)

	self.name:SetShown(self:Get("name") == true)
	self:At(self.name, at.nameX, at.nameY - 1)
	self.name:SetWidth(width - at.nameX - f.nameSpace)

	local castWidth = width - lean * bodyHeight - castX
	self:At(self.cast, castX, low + f.castGap)
	if self.points then -- in the cast bar's place, which hangs on their lower end
		self:At(self.points, castX, low + f.castGap)
		self.points:Layout(castWidth)
		self:At(self.points.low, castX, low + f.castGap)
		self.cast:ClearAllPoints()
		self.cast:SetPoint("TOPLEFT", self.points.low.open, "BOTTOMLEFT")
	end
	self.cast:Layout(castWidth - 2 * border, f.cast, border, f.castPad)
	self:SetSize(width, tall)
	return width, low + f.castGap + f.cast + 2 * border -- the cast bar's room is kept, so nothing moves
end

local ANSWER = { UNIT_CONNECTION = { "Health", "Reach", "Names" }, UNIT_FACTION = { "Names" }, UNIT_FLAGS = { "Names" }, UNIT_NAME_UPDATE = { "Names" }, UNIT_LEVEL = { "Names" },
	UNIT_CLASSIFICATION_CHANGED = { "Names" }, UNIT_PORTRAIT_UPDATE = { "Portrait" }, UNIT_MODEL_CHANGED = { "Portrait" } }
for _, event in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_HEAL_PREDICTION" }) do
	ANSWER[event] = { "Health" }
end
for _, event in ipairs({ "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER" }) do
	ANSWER[event] = { "Power", "Combo" }
end

local function New(part, sample)
	local frame = Units.Button(part, part.key, sample, Unit, ANSWER)
	local flip = part.key == "target"
	frame.flip = flip
	frame:SetPoint(flip and "TOPRIGHT" or "TOPLEFT")
	local content = CreateFrame("Frame", nil, frame)
	content:SetPoint("TOPLEFT")
	frame.content = content
	local level = content:GetFrameLevel()

	frame.body = Style.Texture(content, "BACKGROUND", "white", "black")
	frame.bodyEnd = Style.End(content, "BACKGROUND", "bodyEnd", "black", flip)
	frame.health = Style.Meter(content, { flip = flip, far = "thickMask", extra = true })
	frame.power = Style.Meter(content, { flip = flip, far = "thinMask" })
	frame.numbers = CreateFrame("Frame", nil, content)
	frame.numbers:SetAllPoints()
	frame.numbers:SetFrameLevel(level + 8)
	frame.numbers:SetAlpha(0)
	frame.healthText = Style.LitText(frame.numbers, "number", "lit", "CENTER")
	frame.powerText = Style.LitText(frame.numbers, "number", "lit", "CENTER")

	-- The portrait lies on the bars' start: black, the ring, the face and the shadow at its edge.
	local disc = CreateFrame("Frame", nil, content)
	disc:SetFrameLevel(level + 9)
	frame.disc = disc
	Style.Texture(disc, "BACKGROUND", "disc", "black"):SetAllPoints()
	local function Inside(texture, by)
		texture:SetPoint("TOPLEFT", by, -by)
		texture:SetPoint("BOTTOMRIGHT", -by, by)
		return texture
	end
	local border, ring = Look.border, Look.border + Look.frame.ring
	frame.ring = Inside(Style.Texture(disc, "BORDER", "disc"), border)
	Inside(Style.Texture(disc, "BORDER", "ringShade", nil, 1), border)
	Inside(Style.Texture(disc, "BORDER", "disc", "black", 2), ring)
	frame.portrait = Inside(disc:CreateTexture(nil, "ARTWORK"), ring)
	local mask = disc:CreateMaskTexture()
	mask:SetAllPoints(frame.portrait)
	mask:SetTexture(Look.picture.disc, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	frame.portrait:AddMaskTexture(mask)
	Inside(Style.Texture(disc, "ARTWORK", "faceShade", nil, 1), ring)

	local over = CreateFrame("Frame", nil, content)
	over:SetAllPoints()
	over:SetFrameLevel(level + 10)
	frame.dragon = Style.Texture(over, "ARTWORK")
	frame.dragon:SetPoint("CENTER", disc)
	frame.dragon:Hide()
	frame.name = Style.LitText(over, "label", "lit", flip and "RIGHT" or "LEFT")

	frame.circles = {}
	for _, name in ipairs({ "level", "state", "raid", "leader" }) do
		local circle = Style.Circle(content, Look.frame.level)
		circle:SetFrameLevel(level + 12)
		circle:SetShown(name == "level")
		frame.circles[name] = circle
	end
	frame.circles.level.mark:SetTexture(Look.picture.boss)
	Style.Colour(frame.circles.level.mark, "mark")
	frame.circles.raid.mark:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
	Units.Mark(frame.circles.leader.mark, { "leader", "mark" })

	if part.key == "player" and HAS_COMBO then
		frame.points = NewPoints(content)
	end

	frame.cast = UI.Cast.New(content, { corner = "panel", flip = flip })
	frame:HookScript("OnEnter", function(self) self.over = true; self:Numbers() end)
	frame:HookScript("OnLeave", function(self) self.over = false; self:Numbers() end)
	return frame
end

local function Single(key, sample, rule)
	local part = Parts.New(key)
	local frame = New(part, sample)
	part.frame = frame
	function part:Update()
		self:Size(frame:Layout())
		Units.SetWhen(frame, rule)
		if UI.editing and frame:Get("cast") then
			frame.cast:Sample(key == "player" and "Your spell" or "Target's spell")
		else
			frame.cast:SetUnit(self:IsOn() and frame:Get("cast") and key or nil)
		end
		frame:Refresh(true)
		frame:Numbers(true)
	end
	return part
end

UI.OnLogin(function()
	local player = Single("player", UnitName("player"), "show").frame
	local target = Single("target", "Target", "[@target,exists] show; hide")
	UI.Auras.Attach(target)

	local again = Units.Again(target)
	UI.RegisterEvent("PLAYER_TARGET_CHANGED", function()
		again()
		player:Combo()
		if not UI.editing and target:IsOn() and target:Get("cast") then
			target.frame.cast:SetUnit("target")
		end
	end)
	UI.RegisterEvent("COMBO_TARGET_CHANGED", function() player:Combo() end)
end)
