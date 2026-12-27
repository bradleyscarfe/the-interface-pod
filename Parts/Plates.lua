--[[
Plates: the bars over enemies' heads, and the names over friends'. Each hangs on the game's own nameplate, which keeps
its place and its clicks and is made invisible. Nameplates the game forbids addons to touch (friends' in dungeons)
stay as they are.

Your target has a light blue border and is at full strength; the others are fainter until the mouse is over them. In a
group and a fight, the bars say who the enemy is after, and all are at full strength.
]]

local _, UI = ...
local Style, Look, Anim, Parts, Settings, Units = UI.Style, UI.Look, UI.Anim, UI.Parts, UI.Settings, UI.Units

local plates = {} -- by the game's nameplate frame
local shown = {} -- by unit

local Plate = {}

local function Get(key)
	return Settings.Get("plates", key)
end

-- The game's own drawing on a nameplate. It is only faded, so it can come back. The game makes it visible again by itself,
-- such as when its unit gets into a fight, so each time it does, it is faded again for as long as ours is on it.
local faded = {} -- by the game's drawing: true while ours is on its nameplate, false after

local function Fade(theirs)
	theirs:SetAlpha(faded[theirs] and 0 or 1)
	local highlight = theirs.selectionHighlight -- doesn't fade with the rest
	if highlight then
		highlight:SetAlpha(faded[theirs] and 0 or 0.25)
	end
end

local function HideTheGames(theirs)
	if faded[theirs] == nil then
		local busy = false
		local function Again()
			if faded[theirs] and not busy then
				busy = true
				Fade(theirs)
				busy = false
			end
		end
		hooksecurefunc(theirs, "SetAlpha", Again)
		if theirs.selectionHighlight then
			hooksecurefunc(theirs.selectionHighlight, "SetVertexColor", Again)
		end
	end
	faded[theirs] = true
	Fade(theirs)
end

local function ShowTheGames(theirs)
	faded[theirs] = false
	Fade(theirs)
end

-- "52 | Morrag" and a guild below it, or a name and what they do.
function Plate:Friend()
	local unit = self.unit
	local name = UnitName(unit)
	if UnitIsPlayer(unit) then
		local _, class = UnitClass(unit)
		local colour = type(class) ~= "nil" and C_ClassColor.GetClassColor(class)
		if colour then
			self.friend:SetTextColor(colour:GetRGB())
		end
		self.friend:SetFormattedText("%s | %s", UnitEffectiveLevel(unit), name)
		local guild = GetGuildInfo(unit)
		self:Role(guild)
	else
		self.friend:SetTextColor(unpack(Look.Colour("npc")))
		self.friend:SetText(name)
		self:Role(self:Title())
	end
end

function Plate:Role(words)
	if type(words) == "nil" then
		self.role:SetText("")
	else
		self.role:SetFormattedText("<%s>", words)
	end
end

-- What an NPC does is only written in its tooltip, in the line below its name, when that line isn't its level.
function Plate:Title()
	local data = C_TooltipInfo.GetUnit(self.unit)
	local line = data and data.lines and data.lines[2]
	local text = line and line.leftText
	if type(text) ~= "nil" and not UI.issecret(text) and text ~= "" and not text:find(LEVEL, 1, true) then
		return text
	end
end

-- How close this one is to attacking you, from 0 to 3; nothing when it isn't fighting your group or the game won't say.
function Plate:Danger()
	local threat = UnitThreatSituation("player", self.unit)
	if type(threat) ~= "nil" and not UI.issecret(threat) then
		return threat
	end
end

function Plate:Health(instantly)
	local unit = self.unit
	self.health:Fill(UnitHealth(unit), UnitHealthMax(unit), instantly)
	self.health:Light(UnitHealthPercent(unit, true, Style.SparkCurve()))
end

-- Who it is: a player's class, how it feels about you, or how close it is to attacking you.
function Plate:Colours()
	local danger = self:Danger()
	self.alarmed = danger and Get("threat") and IsInGroup() and UnitAffectingCombat("player") or false
	if self.alarmed then
		self.health:Paint(Look.MeterOf(unpack(Look.threat[danger])))
	else
		local r, g, b = Units.RingColour(self.unit)
		if UI.issecret(r) then -- a colour that can't be mixed: the same at both ends, on black
			self.health:PaintPlain(r, g, b)
		else
			self.health:Paint(Look.MeterOf(r, g, b))
		end
	end
	Style.Colour(self.name, not self.alarmed and danger and danger >= 2 and "attacker" or "lit")
	self:Strength()
end

function Plate:Names()
	local unit = self.unit
	self.name:SetText((UnitName(unit)))
	local rank = UnitEffectiveLevel(unit) <= 0 and "worldboss" or UnitClassification(unit)
	local boss, elite, rare = rank == "worldboss", rank == "elite", rank == "rare" or rank == "rareelite"
	local level = self.level
	level.text:SetText(not boss and UnitEffectiveLevel(unit) or "")
	level.mark:SetShown(boss)
	level.ring:SetShown(boss or elite or rare)
	Style.Colour(level.ring, rare and "rankSilver" or "rankGold")
	Units.RaidMark(self.raid, unit)
	self:Signs()
end

-- What is still needed for a quest: "3/8", or nothing but the sign when the game gives no numbers.
function Plate:Quest()
	self.quested, self.needed = false, ""
	if Get("quest") and not UnitIsPlayer(self.unit) and C_QuestLog.UnitIsRelatedToActiveQuest(self.unit) then
		local data = C_TooltipInfo.GetUnit(self.unit)
		for _, line in ipairs(data and data.lines or {}) do
			local text = line.type == Enum.TooltipDataLineType.QuestObjective and line.leftText
			if text and not UI.issecret(text) and not UI.issecret(line.completed) and not line.completed then
				self.quested = true
				self.needed = text:match("%d+%s*/%s*%d+") or self.needed
			end
		end
	end
	self:Signs()
end

-- Left of the level, from the right: the quest's sign, how many, and the raid mark.
function Plate:Signs()
	local gap = Look.plate.signGap
	local left = -Look.plate.levelOut - Look.plate.gap
	local sign, count = self.sign, self.count
	sign:SetShown(self.quested or false)
	count:SetShown(self.quested or false)
	if self.quested then
		sign:ClearAllPoints()
		sign:SetPoint("CENTER", self.body, "LEFT", left - 3, 0)
		left = left - 6 - gap
		count:SetText(self.needed)
		count:ClearAllPoints()
		count:SetPoint("RIGHT", self.body, "LEFT", left, 0)
		local width = self.needed ~= "" and count:GetStringWidth() or 0
		left = width > 0 and left - width - gap or left
	end
	self.raid:ClearAllPoints()
	self.raid:SetPoint("RIGHT", self.body, "LEFT", left, 0)
end

function Plate:Target()
	self.chosen = UnitExists("target") and C_NamePlate.GetNamePlateForUnit("target") == self.base
	local colour = self.chosen and "picked" or "black"
	for _, piece in ipairs(self.border) do
		Style.Colour(piece, colour)
	end
	self:Strength()
end

function Plate:Strength(instantly)
	local strength = (self.chosen or self.over or self.alarmed) and 1 or Get("others") / 100
	if strength ~= self.strength or instantly then
		self.strength = strength
		Anim.Fade(self.bars, strength, instantly and 0 or nil)
	end
end

function Plate:Layout()
	local look, lean = Look.plate, Look.lean
	local width, health = Get("width"), Get("height")
	local border = look.border
	local height = health + 2 * border
	self.body:SetSize(width, height)
	local ends = Style.EndWidth("plateEnd", height)
	Style.PlaceEnd(self.border[1], "plateEnd", self.body, "LEFT", height)
	Style.PlaceEnd(self.border[2], "plateEnd", self.body, "RIGHT", height)
	self.border[3]:SetPoint("TOPLEFT", ends, 0)
	self.border[3]:SetPoint("BOTTOMRIGHT", -ends, 0)
	local inset = lean * border + border * math.sqrt(1 + lean * lean)
	self.health:SetPoint("TOPLEFT", inset, -border)
	self.health:Layout(width - 2 * inset, health, lean * health)
	self.level:SetShown(Get("level"))

	-- The cast bar is as far in on the left as on the design's page, and grows with the bar.
	local cast = width * look.castWidth / 160 - 2 * border
	self.cast:Layout(cast, look.cast, border, look.castPad)
	self.cast:SetPoint("TOPLEFT", self.body, "BOTTOMLEFT", look.castX, -look.castGap)
	for _, row in ipairs({ self.auras, self.control }) do
		row:SetIcons(Get("icon"), math.max(1, math.floor((width + look.gap) / (Get("icon") + look.gap))))
	end
	self.auras:Place("BOTTOM", self.name, "TOP", 0, look.gap)
	self.control:Place("LEFT", self.body, "RIGHT", look.gap, 0)
end

function Plate:Meet(unit)
	self.unit = unit
	-- Asked once: who is a friend changes rarely, and UNIT_FACTION asks again.
	local friend = UnitIsFriend("player", unit) and not UnitCanAttack("player", unit)
	self.bars:SetShown(not friend)
	self.friend:SetShown(friend and Get("friends"))
	self.role:SetShown(friend and Get("friends"))
	self:UnregisterAllEvents()
	self:RegisterUnitEvent("UNIT_FACTION", unit)
	self:RegisterUnitEvent("UNIT_NAME_UPDATE", unit)
	self.isFriend = friend
	if friend then
		self.cast:SetUnit(nil)
		self.auras:SetUnit(nil)
		self.control:SetUnit(nil)
		self:Friend()
	else
		for _, event in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_FLAGS", "UNIT_LEVEL", "UNIT_CLASSIFICATION_CHANGED", "UNIT_THREAT_LIST_UPDATE", "UNIT_THREAT_SITUATION_UPDATE" }) do
			self:RegisterUnitEvent(event, unit)
		end
		self:Layout()
		self:Health(true)
		self:Names()
		self:Quest()
		self:Colours()
		self:Target()
		self:Strength(true)
		self.cast:SetUnit(Get("cast") and unit or nil)
		self.auras:SetUnit(unit)
		-- Crowd control has its own place beside the bar.
		self.auras:Enable("mine", Get("debuffs") and not Get("control"))
		self.auras:Enable("rest", Get("debuffs") and Get("control"))
		self.control:SetUnit(unit)
		self.control:Enable("control", Get("control"))
	end
	self:Show()
end

local ANSWER = { UNIT_HEALTH = "Health", UNIT_MAXHEALTH = "Health", UNIT_FLAGS = "Colours", UNIT_LEVEL = "Names", UNIT_CLASSIFICATION_CHANGED = "Names", 
	UNIT_THREAT_LIST_UPDATE = "Colours", UNIT_THREAT_SITUATION_UPDATE = "Colours" }
local function OnEvent(self, event)
	if event == "UNIT_FACTION" or event == "UNIT_NAME_UPDATE" then
		self:Meet(self.unit)
	else
		self[ANSWER[event]](self)
	end
end

local function Scale(plate)
	plate:SetScale(UIParent:GetEffectiveScale() * Look.Pixel())
end

local function New(base)
	local look = Look.plate
	local plate = Mixin(CreateFrame("Frame", nil, base), Plate)
	plate.base = base
	-- As large as the rest of the HUD, whatever size the game gives its nameplates.
	plate:SetIgnoreParentScale(true)
	Scale(plate)
	plate:SetPoint("CENTER", base)
	plate:SetSize(1, 1)
	local bars = CreateFrame("Frame", nil, plate)
	bars:SetAllPoints()
	plate.bars = bars
	local body = CreateFrame("Frame", nil, bars)
	body:SetPoint("CENTER")
	plate.body = body
	plate.health = Style.Meter(body, { near = "thinMask", far = "thinMask" })
	-- Black, or light blue around your target: both ends and the middle.
	plate.border = { Style.End(body, "BACKGROUND", "plateEnd", "black", true), Style.End(body, "BACKGROUND", "plateEnd", "black"), Style.Texture(body, "BACKGROUND", "white", "black") }

	plate.level = Style.Circle(body, look.level)
	plate.level:SetFrameLevel(body:GetFrameLevel() + 8)
	plate.level:SetPoint("LEFT", -look.levelOut, 0)
	plate.level.ring = Style.Texture(plate.level, "BORDER", "plateRing", "rankGold")
	plate.level.ring:SetAllPoints()
	plate.level.mark:SetTexture(Look.picture.boss)
	Style.Colour(plate.level.mark, "mark")

	plate.name = Style.LitText(bars, "label", "lit", "CENTER")
	plate.name:SetPoint("BOTTOM", body, "TOP", 0, 1)
	plate.sign = Style.Texture(body, "OVERLAY", "quest", "quest")
	plate.sign:SetSize(look.mark, look.mark)
	plate.count = Style.LitText(body, "count", "quest", "RIGHT")
	plate.raid = body:CreateTexture(nil, "OVERLAY")
	plate.raid:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
	plate.raid:SetSize(look.mark, look.mark)
	plate.cast = UI.Cast.New(body, { corner = "small", locked = "plateLocked" })
	plate.auras = UI.Auras.New(bars, "none", { { key = "mine", filter = "HARMFUL|PLAYER", max = 6 }, { key = "rest", filter = "HARMFUL|PLAYER|!CROWD_CONTROL", max = 6 } }, { base = 24, gap = look.gap, plate = true })
	plate.control = UI.Auras.New(bars, "none", { { key = "control", filter = "HARMFUL|CROWD_CONTROL", max = 2 } }, { base = 24, gap = look.gap, plate = true })
	plate.friend = Style.LitText(plate, "label", "lit", "CENTER")
	-- A friend has no bar, but the game still keeps the room for one, with its debuffs and cast. The name goes to the lower edge
	-- of that, right over the head: from the middle it would float far above it.
	plate.friend:SetPoint("BOTTOM", base)
	plate.role = Style.LitText(plate, "number", "lit", "CENTER")
	plate.role:SetPoint("TOP", plate.friend, "BOTTOM", 0, -2)
	plate:SetScript("OnEvent", OnEvent)
	plates[base] = plate
	return plate
end

local function Added(unit)
	local base = C_NamePlate.GetNamePlateForUnit(unit)
	if not base or Units.IsYou(unit) then
		return
	end
	local plate = plates[base] or New(base)
	shown[unit] = plate
	plate.theirs = base.UnitFrame
	if plate.theirs then
		HideTheGames(plate.theirs)
	end
	plate:Meet(unit)
end

local function Removed(unit)
	local plate = shown[unit]
	if plate then
		shown[unit] = nil
		plate:UnregisterAllEvents()
		plate.cast:SetUnit(nil)
		plate.auras:SetUnit(nil)
		plate.control:SetUnit(nil)
		plate.over = false
		plate:Hide()
		-- The game has taken its drawing off the nameplate by now, and puts it on another later.
		if plate.theirs then
			ShowTheGames(plate.theirs)
			plate.theirs = nil
		end
	end
end

UI.OnLogin(function()
	local part = Parts.New("plates")
	local function Enemies(method)
		return function()
			for _, plate in pairs(shown) do
				if not plate.isFriend then
					plate[method](plate)
				end
			end
		end
	end
	function part:Update()
		for _, base in ipairs(C_NamePlate.GetNamePlates()) do
			local unit = base.unitToken
			if unit then
				Removed(unit)
				if self:IsOn() then
					Added(unit)
				end
			end
		end
	end
	UI.RegisterEvent("NAME_PLATE_UNIT_ADDED", function(_, unit)
		if part:IsOn() then
			Added(unit)
		end
	end)
	UI.RegisterEvent("NAME_PLATE_UNIT_REMOVED", function(_, unit) Removed(unit) end)
	UI.RegisterEvent("PLAYER_TARGET_CHANGED", Enemies("Target"))
	UI.RegisterEvent("RAID_TARGET_UPDATE", Enemies("Names"))
	for _, event in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "GROUP_ROSTER_UPDATE" }) do
		UI.RegisterEvent(event, Enemies("Colours"))
	end

	-- The quest log tells of every change many times; one look at the enemies after it is enough.
	local asked = false
	UI.RegisterEvent("QUEST_LOG_UPDATE", function()
		if not asked then
			asked = true
			C_Timer.After(0.3, function()
				asked = false
				Enemies("Quest")()
			end)
		end
	end)

	-- The game says when the mouse comes to someone, not when it leaves them.
	local under
	local function Mouse()
		local base = UnitExists("mouseover") and C_NamePlate.GetNamePlateForUnit("mouseover")
		if base ~= under then
			for _, one in ipairs({ under or false, base or false }) do
				local plate = one and plates[one]
				if plate then
					plate.over = one == base
					plate:Strength()
				end
			end
			under = base
		end
	end
	UI.RegisterEvent("UPDATE_MOUSEOVER_UNIT", Mouse)
	C_Timer.NewTicker(0.1, function()
		if under then
			Mouse()
		end
	end)

	for _, event in ipairs({ "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
		UI.RegisterEvent(event, function()
			for _, plate in pairs(plates) do
				Scale(plate)
			end
		end)
	end
end)
