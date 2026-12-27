--[[
Frames: you and your target, and smaller ones for your pet and your target's target. A round portrait, two slanted bars
beside it and the name above them. Yours and the target's also have a ring around the portrait and a cast bar below. The
target's and its target's are mirrored: their bars empty towards your side and only their words are not turned around.

Everything is placed by Unit:Layout, from the sizes in the settings and those of the look (Look.frame or Look.smallFrame),
the way the design's page does it. x goes from the portrait's side, so At() is all that knows about mirroring.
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
	if not self.powerText then
		return
	elseif none then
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
	if self.ring then
		self.ring:SetVertexColor(Units.RingColour(unit))
	end
	local circles, kind = self.circles, Units.Kind(unit)
	local boss = kind and kind[1] == "boss"
	if circles.level then
		circles.level.text:SetText(not boss and UnitEffectiveLevel(unit) or "")
		circles.level.mark:SetShown(boss or false)
	end
	if circles.state then
		circles.state:SetShown(kind ~= nil)
		if kind then
			Units.Mark(circles.state.mark, { kind[1], "mark" })
		end
	end
	if circles.leader then
		circles.leader:SetShown(UnitIsGroupLeader(unit))
	end
	if circles.raid then
		Units.RaidMark(circles.raid.mark, unit)
		circles.raid:SetShown(circles.raid.mark:IsShown())
	end
	if circles.mood then
		self:Mood()
	end
	if self.dragon then
		self:Dragon(boss and "worldboss" or UnitClassification(unit))
	end
	self:PlaceCircles()
end

-- How a hunter's pet feels: a yellow face when it is a little unhappy, a red one when it is unhappy, and none when it is happy.
local MOOD = { "unhappy", "uneasy" }
function Unit:Mood()
	local mood
	local _, hunters = HasPetUI()
	if self:Get("mood") and hunters then
		local happiness = C_PetInfo.GetPetHappiness()
		mood = not UI.issecret(happiness) and MOOD[happiness]
	end
	self.circles.mood:SetShown(mood and true or false)
	Units.Mark(self.circles.mood.mark, mood and { mood, mood } or nil)
end

function Unit:Dragon(rank)
	local picture = self:Get("dragon") and self:Get("portrait") and DRAGON[rank]
	self.dragon:SetShown(picture and true or false)
	if picture then
		self.dragon:SetTexture(Look.picture[picture])
	end
end

local ORDER = { "level", "mood", "state", "raid", "leader" }
function Unit:PlaceCircles()
	local at, size = self.at, self.look.level
	local place = 0
	if self.circles.level then
		self.circles.level:SetShown(self:Get("level"))
	end
	for _, name in ipairs(ORDER) do
		local circle = self.circles[name]
		if circle and circle:IsShown() then
			if at.disc > 0 then
				local angle = math.rad(315) - place * at.step
				self:At(circle, at.disc / 2 + math.sin(angle) * at.orbit - size / 2, at.discY + at.disc / 2 - math.cos(angle) * at.orbit - size / 2)
			else -- without a portrait: on the bars' end, and on outwards
				self:At(circle, -place * (size + 2), at.middle - size / 2)
			end
			place = place + 1
		end
	end
end

-- Someone offline is dimmed. The black behind it all stays as it is.
function Unit:Dim(alpha)
	for _, piece in ipairs({ self.health, self.power, self.portrait, self.name, self.ring }) do
		piece:SetAlpha(alpha)
	end
end

function Unit:Reach()
	self:Dim(UnitIsPlayer(self.unit) and not UnitIsConnected(self.unit) and Look.dimmed or 1)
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
	if self.ring then
		self.ring:SetVertexColor(unpack(Look.reaction.hostile))
	end
	self.health:Paint(Look.meter.health)
	self.health:Fill(62, 100, true)
	self.health:Light(Look.spark.strength)
	self.health:Extra(0, 0, 100)
	self.healthText:SetText("1,894 / 3,055")
	self.power:Paint(Look.meter.MANA)
	self.power:Fill(90, 100, true)
	self.power:Light(Look.spark.strength)
	if self.powerText then
		self.powerText:SetText("1,512 / 1,680")
	end
	self.portrait:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
	for name, circle in pairs(self.circles) do
		circle:SetShown(name == "level")
	end
	if self.circles.level then
		self.circles.level.text:SetText("60")
		self.circles.level.mark:Hide()
	end
	if self.dragon then
		self:Dragon("elite")
	end
	self:PlaceCircles()
	self:Dim(1)
end

--[[ Where everything is, from the sizes chosen. The portrait's middle is level with that of the bars; they start behind the
	portrait and lean away from it at their end, and the power bar and the cast bar are tucked in under that. ]]
function Unit:Layout()
	local f, lean = self.look, Look.lean
	local border = f.border
	local width, health, power = self:Get("width"), self:Get("health"), self:Get("power")
	local face, name = self:Get("portrait"), Look.font[f.name].size
	local across = border * math.sqrt(1 + lean * lean) -- a slanted border, measured straight across
	local bodyHeight = health + (power > 0 and power + border or 0) + 2 * border
	local disc = face and f.portrait + 2 * border or 0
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
		castX = radius + math.sqrt(math.max(0, radius * radius - (low - discY - radius) ^ 2)) + (f.castGap or 0)
	end
	local tall = math.ceil(math.max(low, discY + disc))
	at.tall, at.nameX, at.nameY = tall, face and disc or bodyX + border, healthY - border - f.nameSpace - name
	at.width = width

	self.content:SetSize(width, tall)
	self.disc:SetShown(face)
	if face then
		self.disc:SetSize(disc, disc)
		self:At(self.disc, 0, discY)
		if self.dragon then
			self.dragon:SetSize(disc * f.dragon, disc * f.dragon)
		end
	end

	-- The black behind the bars, and its slanted end.
	local endWidth = Style.EndWidth(f.body, bodyHeight)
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

	-- The numbers and the name have one middle: that of the bars from the portrait to the slant. A name that is longer than the
	-- room for it on both sides of that is cut off by the game.
	local from = face and disc or bodyX
	local middle = (from + width - lean * bodyHeight / 2) / 2
	local function Centre(text, bar)
		local x = middle - barX
		text:ClearAllPoints()
		text:SetPoint("CENTER", bar, self.flip and "RIGHT" or "LEFT", self.flip and -x or x, 0)
	end
	Centre(self.healthText, self.health)
	if self.powerText then
		Centre(self.powerText, self.power)
		self.powerText:SetShown(power >= Look.font.number.size)
	end
	local room = 2 * math.min(middle - from, width - middle)
	self.name:SetShown(self:Get("name"))
	self.name:SetWidth(room)
	self:At(self.name, middle - room / 2, at.nameY)

	self:SetSize(width, tall)
	if not self.cast then
		return width, tall
	end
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
	return width, low + f.castGap + f.cast + 2 * border -- the cast bar's room is kept, so nothing moves
end

local ANSWER = { UNIT_HAPPINESS = { "Names" }, UNIT_CONNECTION = { "Health", "Reach", "Names" }, UNIT_FACTION = { "Names" }, UNIT_FLAGS = { "Names" }, UNIT_NAME_UPDATE = { "Names" }, UNIT_LEVEL = { "Names" },
	UNIT_CLASSIFICATION_CHANGED = { "Names" }, UNIT_PORTRAIT_UPDATE = { "Portrait" }, UNIT_MODEL_CHANGED = { "Portrait" } }
for _, event in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_HEAL_PREDICTION" }) do
	ANSWER[event] = { "Health" }
end
for _, event in ipairs({ "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER" }) do
	ANSWER[event] = { "Power", "Combo" }
end

--[[ What a frame has besides its portrait, bars and name:
	look = Look.frame        its sizes and pictures
	flip = true              mirrored
	circles = { "level" }    which of the circles in ORDER
	power, dragon, cast      its power as a number, a dragon for elites, a cast bar with this name in move mode ]]
local function New(part, sample, has)
	local look = has.look
	local frame = Units.Button(part, part.key, sample, Unit, ANSWER)
	local flip = has.flip or false
	frame.flip, frame.look = flip, look
	frame:SetPoint(flip and "TOPRIGHT" or "TOPLEFT")
	local content = CreateFrame("Frame", nil, frame)
	content:SetPoint("TOPLEFT")
	frame.content = content
	local level = content:GetFrameLevel()

	frame.body = Style.Texture(content, "BACKGROUND", "white", "black")
	frame.bodyEnd = Style.End(content, "BACKGROUND", look.body, "black", flip)
	frame.health = Style.Meter(content, { flip = flip, far = look.thick, spark = look.spark, extra = true })
	frame.power = Style.Meter(content, { flip = flip, far = look.thin, spark = look.spark })
	frame.numbers = CreateFrame("Frame", nil, content)
	frame.numbers:SetAllPoints()
	frame.numbers:SetFrameLevel(level + 8)
	frame.numbers:SetAlpha(0)
	frame.healthText = Style.LitText(frame.numbers, "number", "lit", "CENTER")
	if has.power then
		frame.powerText = Style.LitText(frame.numbers, "number", "lit", "CENTER")
	end

	-- The portrait lies on the bars' start: black, the ring if it has one, the face and the shadow at its edge.
	local disc = CreateFrame("Frame", nil, content)
	disc:SetFrameLevel(level + 9)
	frame.disc = disc
	Style.Texture(disc, "BACKGROUND", "disc", "black"):SetAllPoints()
	local function Inside(texture, by)
		texture:SetPoint("TOPLEFT", by, -by)
		texture:SetPoint("BOTTOMRIGHT", -by, by)
		return texture
	end
	local inner = look.border + look.ring
	if look.ring > 0 then
		frame.ring = Inside(Style.Texture(disc, "BORDER", "disc"), look.border)
		Inside(Style.Texture(disc, "BORDER", "ringShade", nil, 1), look.border)
		Inside(Style.Texture(disc, "BORDER", "disc", "black", 2), inner)
	end
	frame.portrait = Inside(disc:CreateTexture(nil, "ARTWORK"), inner)
	local mask = disc:CreateMaskTexture()
	mask:SetAllPoints(frame.portrait)
	mask:SetTexture(Look.picture.disc, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	frame.portrait:AddMaskTexture(mask)
	Inside(Style.Texture(disc, "ARTWORK", look.shade, nil, 1), inner)

	local over = CreateFrame("Frame", nil, content)
	over:SetAllPoints()
	over:SetFrameLevel(level + 10)
	if has.dragon then
		frame.dragon = Style.Texture(over, "ARTWORK")
		frame.dragon:SetPoint("CENTER", disc)
		frame.dragon:Hide()
	end
	frame.name = Style.LitText(over, look.name, "lit", "CENTER")

	frame.circles = {}
	for _, name in ipairs(has.circles) do
		local circle = Style.Circle(content, look.level)
		circle:SetFrameLevel(level + 12)
		circle.mark:SetSize(look.mark, look.mark)
		circle:SetShown(name == "level")
		frame.circles[name] = circle
	end
	local circles = frame.circles
	if circles.level then
		circles.level.mark:SetTexture(Look.picture.boss)
		Style.Colour(circles.level.mark, "mark")
	end
	if circles.raid then
		circles.raid.mark:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
	end
	if circles.leader then
		Units.Mark(circles.leader.mark, { "leader", "mark" })
	end

	if part.key == "player" and HAS_COMBO then
		frame.points = NewPoints(content)
	end
	if has.cast then
		frame.cast = UI.Cast.New(content, { corner = "panel", flip = flip })
	end
	frame:HookScript("OnEnter", function(self) self.over = true; self:Numbers() end)
	frame:HookScript("OnLeave", function(self) self.over = false; self:Numbers() end)
	return frame
end

local function Single(key, sample, rule, has)
	local part = Parts.New(key)
	local frame = New(part, sample, has)
	part.frame = frame
	function part:Update()
		self:Size(frame:Layout())
		Units.SetWhen(frame, rule)
		if frame.cast then
			if UI.editing and frame:Get("cast") then
				frame.cast:Sample(has.cast)
			else
				frame.cast:SetUnit(self:IsOn() and frame:Get("cast") and key or nil)
			end
		end
		frame:Refresh(true)
		frame:Numbers(true)
	end
	return part
end

UI.OnLogin(function()
	local you = Single("player", UnitName("player"), "show", { look = Look.frame, circles = { "level", "state", "leader" }, power = true, cast = "Your spell" })
	local target = Single("target", "Target", "[@target,exists] show; hide",
		{ look = Look.frame, flip = true, circles = { "level", "raid" }, power = true, dragon = true, cast = "Target's spell" })
	local pet = Single("pet", "Pet", "[@pet,exists] show; hide", { look = Look.smallFrame, circles = { "level", "mood" } })
	local ofTarget = Single("targettarget", "Its target", "[@targettarget,exists] show; hide", { look = Look.smallFrame, flip = true, circles = {} })
	local player = you.frame
	pet.hoverFrames = { you.holder } -- it shows along with yours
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
	UI.RegisterEvent("UNIT_PET", Units.Again(pet))

	-- The game sends no events for a target's target, so it is asked. A portrait is drawn again only for someone else, or when
	-- the game won't say who it is.
	local someoneElse, who = Units.Again(ofTarget), nil
	C_Timer.NewTicker(0.25, function()
		local frame = ofTarget.frame
		local now = UnitExists(frame.unit) and UnitGUID(frame.unit) or nil
		if UI.issecret(now) then
			now = "hidden"
		end
		if now ~= who then
			who = now
			someoneElse()
		elseif now and frame.at then
			frame:Health()
			frame:Power()
			frame:Names()
			frame:Reach()
			if now == "hidden" then
				frame:Portrait()
			end
		end
	end)
end)
