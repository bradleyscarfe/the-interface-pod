--[[
Units: the frames for you, your target, its target, your focus, your pet and your party. All of them are the same
kind of frame with different pieces switched on.

Health is always hidden from addons, and names, power and class can be: such a value goes straight to a bar or a
text and is never compared or calculated with. UI.issecret says whether a value is one.
]]

local _, UI = ...
local Style, Look, Anim, Parts, Settings = UI.Style, UI.Look, UI.Anim, UI.Parts, UI.Settings

local Units = { frames = {} }
UI.Units = Units

local PLAYER_CLASS = select(2, UnitClass("player"))
local HAS_COMBO = PLAYER_CLASS == "ROGUE" or PLAYER_CLASS == "DRUID"
local COMBO_MAX = 5
local KIND = { elite = { "elite", "gold" }, rare = { "elite", "silver" }, rareelite = { "elite", "silver" }, worldboss = { "boss", "danger" } }

local Unit = {}

-- Plain health turns gold at half and red at a quarter. The game picks the colour, as the value is hidden from us.
local byAmount
local function HealthCurve()
	if not byAmount then
		byAmount = C_CurveUtil.CreateColorCurve()
		byAmount:SetType(Enum.LuaCurveType.Linear)
		for _, point in ipairs({ { 0, "low" }, { 0.25, "low" }, { 0.5, "half" }, { 0.75, "health" }, { 1, "health" } }) do
			local c = Look.Colour(point[2])
			byAmount:AddPoint(point[1], CreateColor(c[1], c[2], c[3]))
		end
	end
	return byAmount
end

-- Writes an amount in the way chosen: "value", "both", "percent" or "none".
local function Write(text, mode, value, max, percent)
	if mode == "none" then
		text:SetText("")
	elseif mode == "percent" then
		text:SetFormattedText("%.0f%%", percent)
	elseif mode == "both" then
		text:SetFormattedText("%s / %s", BreakUpLargeNumbers(value), BreakUpLargeNumbers(max))
	else
		text:SetText(BreakUpLargeNumbers(value))
	end
end

function Units.WriteHealth(text, unit, mode)
	if mode ~= "none" and UnitIsDeadOrGhost(unit) then
		text:SetText(UnitIsGhost(unit) and "Ghost" or "Dead")
	elseif mode ~= "none" and UnitIsPlayer(unit) and not UnitIsConnected(unit) then
		text:SetText("Offline")
	else
		Write(text, mode, UnitHealth(unit), UnitHealthMax(unit), UnitHealthPercent(unit, true, CurveConstants.ScaleTo100))
	end
end

-- The health bar's colour as three numbers, which can be hidden ones.
function Units.HealthColour(unit, byClass)
	local c
	if UnitIsPlayer(unit) or unit == "pet" then
		local _, class = UnitClass(unit)
		if not UnitIsConnected(unit) and unit ~= "pet" then
			c = Look.Colour("offline")
		elseif byClass and UI.issecret(class) then
			return C_ClassColor.GetClassColor(class):GetRGB()
		elseif byClass and Look.class[class] then
			c = Look.class[class]
		elseif UnitCanAttack("player", unit) then
			c = Look.Colour("hostile")
		else
			return UnitHealthPercent(unit, true, HealthCurve()):GetRGB()
		end
	elseif UnitIsTapDenied(unit) then
		c = Look.Colour("tapped")
	else
		local reaction = UnitReaction(unit, "player") or 5
		c = Look.Colour(reaction >= 5 and "friendly" or reaction == 4 and "neutral" or "hostile")
	end
	return c[1], c[2], c[3]
end

function Unit:Get(key)
	return Settings.Get(self.key, key)
end

function Unit:Refresh(instantly)
	if UI.editing and not UnitExists(self.unit) then
		self:Sample()
		return
	end
	if not UnitExists(self.unit) then
		return
	end
	self:Health(instantly)
	self:Power(instantly)
	self:Names()
	self:Reach()
	self:Chosen()
	self:Portrait()
end

function Unit:Health(instantly)
	local unit = self.unit
	local max = UnitHealthMax(unit)
	self.health:Fill(UnitHealth(unit), max, instantly)
	self.health:SetStatusBarColor(Units.HealthColour(unit, self:Get("classColour")))
	local heal = UnitGetIncomingHeals(unit)
	self.heal:SetMinMaxValues(0, max)
	self.heal:SetValue(type(heal) == "nil" and 0 or heal)
	self.shield:SetMinMaxValues(0, max)
	self.shield:SetValue(UnitGetTotalAbsorbs(unit))
	Units.WriteHealth(self.number, unit, self:Get("number"))
end

function Unit:Power(instantly)
	if (self:Get("power") or 0) == 0 then
		return
	end
	local unit = self.unit
	local kind, token = UnitPowerType(unit)
	local c = Look.power[token] or Look.power.MANA
	local value, max = UnitPower(unit, kind), UnitPowerMax(unit, kind)
	self.power:Fill(value, max, instantly)
	self.power:SetStatusBarColor(c[1], c[2], c[3])
	-- Someone without any power has no bar. Its room stays: the frame can't change its size in a fight.
	self.power:SetAlpha(not UI.issecret(max) and max == 0 and 0 or 1)
	if self:Get("powerNumber") then
		Write(self.powerText, self:Get("number") == "none" and "value" or self:Get("number"), value, max, UnitPowerPercent(unit, kind, false, CurveConstants.ScaleTo100))
	end
end

-- What someone's marks say: a fight or rest for you, the elite star or the boss skull for others.
function Units.Kind(unit)
	if unit == "player" then
		return UnitAffectingCombat("player") and { "fight", "lit" } or IsResting() and { "resting", "lit" } or nil
	end
	return UnitEffectiveLevel(unit) <= 0 and KIND.worldboss or KIND[UnitClassification(unit)]
end

-- Paints one mark, or hides it. Raid marks are the game's own; which one it is stays hidden from us.
function Units.Mark(texture, kind)
	texture:SetShown(kind ~= nil)
	if kind then
		texture:SetTexture(Look.picture[kind[1]])
		Style.Colour(texture, kind[2])
	end
end

function Units.RaidMark(texture, unit)
	local index = GetRaidTargetIndex(unit)
	local marked = type(index) ~= "nil"
	texture:SetShown(marked)
	if marked then
		texture:SetSpriteSheetCell(index, 4, 4)
	end
end

--[[ The line of text: the name, and from the right the health number (when its bar is too thin for it), the level,
	and the marks. The number's width can't be asked, so it gets a fixed room. ]]
function Unit:Names()
	local unit, content = self.unit, self.content
	local there = UnitExists(unit)
	if there then
		self.name:SetText((UnitName(unit)))
		local level, kind = UnitEffectiveLevel(unit), Units.Kind(unit)
		local leader = UnitIsGroupLeader(unit)
		self.level:SetText((not kind or kind[1] ~= "boss") and level or "")
		Units.Mark(self.marks[1], kind)
		Units.Mark(self.marks[2], not UI.issecret(leader) and leader and { "leader", "gold" } or nil)
		Units.RaidMark(self.marks[3], unit)
	end
	local taken = self.numberRoom
	if self.level:IsShown() and self.level:GetParent() == self.words then
		self.level:ClearAllPoints()
		self.level:SetPoint("RIGHT", content, "TOPRIGHT", -taken, -self.line / 2)
		local width = self.level:GetStringWidth()
		taken = taken + (width > 0 and width + Look.gap or 0)
	end
	for _, mark in ipairs(self.marks) do
		if mark:IsShown() then
			mark:ClearAllPoints()
			mark:SetPoint("RIGHT", content, "TOPRIGHT", -taken, -self.line / 2)
			taken = taken + Look.mark + Look.gap
		end
	end
	self.name:SetWidth(math.max(20, content:GetWidth() - taken - Look.gap))
end

-- Dimmed when someone is offline, or in the party and too far away to help.
function Unit:Reach()
	if UnitIsPlayer(self.unit) and not UnitIsConnected(self.unit) then
		self:SetAlpha(Look.dimmed)
	elseif self.key == "party" then
		self:SetAlphaFromBoolean((UnitInRange(self.unit)), 1, Look.dimmed)
	else
		self:SetAlpha(1)
	end
end

-- The party member who is your target has a gold edge.
function Unit:Chosen()
	if self.chosen then
		self.chosen:SetAlphaFromBoolean(UnitExists("target") and UnitIsUnit(self.unit, "target"), 1, 0)
	end
end

function Unit:Portrait()
	if (self:Get("portrait") or "none") ~= "none" then
		SetPortraitTexture(self.portrait, self.unit)
	end
end

function Unit:Combo()
	if not self.pips then
		return
	end
	local on = self:Get("combo") and (PLAYER_CLASS ~= "DRUID" or UnitPowerType("player") == Enum.PowerType.Energy)
	self.pips:SetAlpha(on and 1 or 0)
	local points = GetComboPoints("player", "target")
	for i = 1, COMBO_MAX do
		self.pips[i]:SetValue(points, ThePod.HasMotion() and Enum.StatusBarInterpolation.ExponentialEaseOut or Enum.StatusBarInterpolation.Immediate)
	end
end

-- What move mode shows for someone who isn't there.
function Unit:Sample()
	local number = self:Get("number")
	self.name:SetText(self.sample)
	self.level:SetText("60")
	self.health:Fill(72, 100, true)
	self.health:Colour(self.key == "target" and "hostile" or "health")
	self.heal:SetValue(0)
	self.shield:SetValue(0)
	Write(self.number, number, 2384, 3312, 72)
	self.power:Fill(60, 100, true)
	self.power:SetAlpha(1)
	self.power:SetStatusBarColor(unpack(Look.power.MANA))
	Write(self.powerText, number == "none" and "value" or number, 1488, 2480, 60)
	self.portrait:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
	for _, mark in ipairs(self.marks) do
		mark:Hide()
	end
	self:Names()
	self:SetAlpha(1)
end

--[[ The pieces from the top: the line of text, health, power, combo points. A bar that is thick enough has its number
	on it; a thinner one sends the health number up to the line of text. Returns the frame's size. ]]
function Unit:Layout()
	local pad, gap = Look.pad, Look.gap
	local width, health, power = self:Get("width"), self:Get("health"), self:Get("power") or 0
	local number, face = self:Get("number"), self:Get("portrait") or "none"
	local big = self.key == "player" or self.key == "target"
	local inside = health >= Look.numberInside
	local above = number ~= "none" and not inside
	local showName, showLevel = self:Get("name") ~= false, self:Get("level") == true
	local line = big and Look.header.big or Look.header.small
	local header = (showName or above or (showLevel and face == "none")) and line + gap or 0
	local combo = self.pips and self:Get("combo") and Look.combo + gap or 0
	local strip = self.strip and self:Get("cast") and Look.combo + gap or 0
	local height = header + health + (power > 0 and gap + power or 0) + combo + strip
	local left = face ~= "none" and height - combo + pad or 0 -- the combo points hang below the portrait
	local inner = width - 2 * pad - left
	local content = self.content

	content:ClearAllPoints()
	content:SetPoint("TOPLEFT", pad + left, -pad)
	content:SetSize(inner, height)
	self.face:SetShown(left > 0)
	self.face:SetSize(math.max(1, left - pad), math.max(1, left - pad))
	self.mask:SetTexture(Look.picture[face == "round" and "round" or "square"], "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")

	local panel = self.part:HasPanel()
	Style.Font(self.name, big and "label" or "small")
	Style.Ground(self.name, "text", panel)
	self.level:SetParent(left > 0 and self.face or self.words)
	Style.Ground(self.level, "quiet", panel and left == 0)
	Style.Font(self.number, inside and health < Look.bigNumber and "number" or (inside or big) and "big" or "number")
	Style.Ground(self.number, big and "text" or "quiet", panel and above)

	self.name:SetShown(showName)
	self.level:SetShown(showLevel)
	self.levelTag:SetShown(showLevel and left > 0)
	self.number:ClearAllPoints()
	if above then
		self.number:SetPoint("RIGHT", content, "TOPRIGHT", 0, -line / 2)
	else
		self.number:SetPoint("CENTER", self.health)
	end
	local wide = number == "both" and 15 or number == "value" and 6 or 4 -- letters, each 0.6 of the font's size wide
	self.numberRoom = above and wide * 0.6 * Look.font[self.number.font].size + gap or 0
	self.line = line
	self.level:ClearAllPoints()
	if left > 0 then
		self.level:SetPoint("BOTTOMLEFT", self.face, 4, 2)
	end
	self.name:ClearAllPoints()
	self.name:SetPoint("LEFT", content, "TOPLEFT", 0, -line / 2)

	self.health:ClearAllPoints()
	self.health:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -header)
	self.health:SetSize(inner, health)
	self.heal:SetWidth(inner)
	self.shield:SetWidth(inner)
	self.power:SetShown(power > 0)
	self.power:ClearAllPoints()
	self.power:SetPoint("TOPLEFT", self.health, "BOTTOMLEFT", 0, -gap)
	self.power:SetSize(inner, math.max(1, power))
	self.powerText:SetShown(self:Get("powerNumber") == true and power >= Look.numberInside)
	if self.pips then
		local each = (inner - (COMBO_MAX - 1) * gap) / COMBO_MAX
		self.pips:SetShown(combo > 0)
		self.pips:SetSize(inner, Look.combo)
		for i, pip in ipairs(self.pips) do
			pip:SetSize(each, Look.combo)
			pip:ClearAllPoints()
			pip:SetPoint("LEFT", (i - 1) * (each + gap), 0)
		end
	end
	if self.strip then
		self.strip:ClearAllPoints()
		self.strip:SetPoint("BOTTOMLEFT", content)
		self.strip:Layout(inner, Look.combo, {})
		self.strip:SetUnit(strip > 0 and self.unit or nil)
	end
	self:SetSize(width, height + 2 * pad)
	return width, height + 2 * pad
end

-- By event: the methods it calls.
local HEALTH = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_HEAL_PREDICTION", "UNIT_FACTION", "UNIT_FLAGS", "UNIT_CONNECTION" }
local POWER = { "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER" }
local NAMES = { "UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_CLASSIFICATION_CHANGED", "UNIT_CONNECTION" }
local ANSWER = {}
local function Answers(list, method)
	for _, event in ipairs(list) do
		ANSWER[event] = ANSWER[event] or {}
		table.insert(ANSWER[event], method)
	end
end
Answers(HEALTH, "Health")
Answers(POWER, "Power")
Answers(NAMES, "Names")
Answers({ "UNIT_CONNECTION", "UNIT_IN_RANGE_UPDATE" }, "Reach")
Answers({ "UNIT_PORTRAIT_UPDATE", "UNIT_MODEL_CHANGED" }, "Portrait")

local function Tooltip(self)
	if UnitExists(self.unit) then
		GameTooltip_SetDefaultAnchor(GameTooltip, self)
		GameTooltip:SetUnit(self.unit)
	end
end

local function New(part, unit, sample)
	local key, holder = part.key, part.holder
	local frame = Mixin(CreateFrame("Button", UI.name .. "_" .. unit .. "Frame", holder, "SecureUnitButtonTemplate"), Unit)
	frame.part, frame.key, frame.unit, frame.sample = part, key, unit, sample
	frame:SetAttribute("unit", unit)
	frame:SetAttribute("*type1", "target")
	frame:SetAttribute("*type2", "togglemenu")
	frame:RegisterForClicks("AnyUp")
	frame:SetScript("OnEnter", Tooltip)
	frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
	ClickCastFrames = ClickCastFrames or {}
	ClickCastFrames[frame] = true

	local content = CreateFrame("Frame", nil, frame)
	frame.content = content
	frame.face = CreateFrame("Frame", nil, frame)
	frame.face:SetPoint("TOPLEFT", Look.pad, -Look.pad)
	frame.portrait = frame.face:CreateTexture(nil, "ARTWORK")
	frame.portrait:SetAllPoints()
	frame.mask = frame.face:CreateMaskTexture()
	frame.mask:SetAllPoints(frame.portrait)
	frame.portrait:AddMaskTexture(frame.mask)
	frame.health = Style.Bar(content, true)
	frame.power = Style.Bar(content)

	-- Healing on its way starts where health ends, a shield where that ends, and both are cut off at the bar's end.
	local clip = CreateFrame("Frame", nil, frame.health)
	clip:SetAllPoints(frame.health)
	clip:SetClipsChildren(true)
	local after = frame.health
	for _, key in ipairs({ "heal", "shield" }) do
		local extra = CreateFrame("StatusBar", nil, clip)
		extra:SetStatusBarTexture(Look.picture.bar)
		extra:SetStatusBarColor(unpack(Look.Colour("shield")))
		extra:SetPoint("TOPLEFT", after:GetStatusBarTexture(), "TOPRIGHT")
		extra:SetPoint("BOTTOMLEFT", after:GetStatusBarTexture(), "BOTTOMRIGHT")
		frame[key], after = extra, extra
	end

	local words = CreateFrame("Frame", nil, content)
	words:SetAllPoints(content)
	words:SetFrameLevel(content:GetFrameLevel() + 6)
	frame.words = words
	frame.name = Style.Text(words, "label")
	frame.level = Style.Text(words, "number", "quiet", "RIGHT")
	frame.levelTag = Style.Texture(frame.face, "OVERLAY", "white", "tag", -1)
	frame.levelTag:SetPoint("TOPLEFT", frame.level, -4, 2)
	frame.levelTag:SetPoint("BOTTOMRIGHT", frame.level, 4, -2)
	frame.number = Style.LitText(words, "big", "lit", "CENTER")
	frame.powerText = Style.LitText(words, "number", "lit", "CENTER")
	frame.powerText:SetPoint("CENTER", frame.power)
	frame.marks = {}
	for i = 1, 3 do
		frame.marks[i] = words:CreateTexture(nil, "OVERLAY")
		frame.marks[i]:SetSize(Look.mark, Look.mark)
		frame.marks[i]:Hide()
	end
	frame.marks[3]:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
	if key == "party" then
		frame.chosen = Style.Sliced(words, "OVERLAY", "outline", "gold")
		frame.chosen:SetAllPoints(frame)
		frame.chosen:SetAlpha(0)
	elseif key == "focus" then
		frame.strip = UI.Cast.New(content)
	end

	if key == "player" and HAS_COMBO then
		frame.pips = CreateFrame("Frame", nil, content)
		frame.pips:SetPoint("BOTTOMLEFT", content)
		for i = 1, COMBO_MAX do
			local pip = Style.Bar(frame.pips)
			pip:SetMinMaxValues(i - 1, i)
			pip:Colour("gold")
			UI.RegisterMessage("SETTINGS", function() pip:Colour("gold") end)
			frame.pips[i] = pip
		end
	end

	frame:SetScript("OnEvent", function(self, event)
		if UnitExists(self.unit) then
			for _, method in ipairs(ANSWER[event]) do
				self[method](self)
			end
		end
	end)
	for event in pairs(ANSWER) do
		frame:RegisterUnitEvent(event, unit)
	end
	frame:HookScript("OnShow", function(self) self:Refresh(true) end)
	Units.frames[unit] = frame
	return frame
end

-- When a frame is there at all. The game decides it, so it also works in a fight.
local WHEN = { player = "show", target = "[@target,exists] show; hide", targettarget = "[@targettarget,exists] show; hide",
	focus = "[@focus,exists] show; hide", pet = "[@pet,exists] show; hide" }
local function SetWhen(frame, rule)
	if not Settings.Get(frame.key, "on") then
		rule = "hide"
	elseif UI.editing then
		rule = "show"
	end
	if frame.when ~= rule then
		frame.when = rule
		RegisterStateDriver(frame, "visibility", rule)
	end
end

local function Single(key, sample)
	local part = Parts.New(key)
	local frame = New(part, key, sample)
	frame:SetPoint("TOPLEFT")
	part:Panel(frame) -- there only when the frame is
	part.frame = frame
	function part:Update()
		self:Size(frame:Layout())
		SetWhen(frame, WHEN[key])
		frame:Refresh(true)
		frame:Combo()
	end
	return part
end

local function Appear(frame)
	Anim.Run(frame, "appear", Look.motion.show, function(t) frame.content:SetAlpha(t) end)
end

UI.OnLogin(function()
	Single("player", UnitName("player"))
	local target = Single("target", "Target")
	local ofTarget = Single("targettarget", "Its target")
	local focus = Single("focus", "Focus")
	local pet = Single("pet", "Pet")
	Units.target = target
	UI.Auras.Attach(target)

	local party = Parts.New("party")
	party.members = {}
	for i = 1, 4 do
		local member = New(party, "party" .. i, "Party " .. i)
		member.panel = Style.Panel(member)
		party.members[i] = member
		UI.Auras.AttachMember(member)
	end
	function party:Update()
		local width, height, down = 0, 0, 0
		for i, member in ipairs(self.members) do
			width, height = member:Layout()
			member.panel:SetShown(self:HasPanel())
			member:ClearAllPoints()
			member:SetPoint("TOPLEFT", 0, -down)
			down = down + height + Look.gap
			SetWhen(member, "[group:raid] hide; [@party" .. i .. ",exists] show; hide")
			member:Refresh(true)
		end
		self:Size(width, down - Look.gap)
	end

	for _, name in ipairs({ "PlayerFrame", "TargetFrame", "FocusFrame", "PetFrame", "PartyFrame", "CompactPartyFrame", "ComboFrame" }) do
		Parts.PutAway(_G[name])
	end

	-- It fades in when there was none before; going from one to the next, the new values are just there.
	local function Again(part)
		local there = false
		return function()
			part.frame:Refresh(true)
			local now = UnitExists(part.frame.unit)
			if now and not there then
				Appear(part.frame)
			end
			there = now
		end
	end
	UI.RegisterEvent("PLAYER_TARGET_CHANGED", Again(target))
	UI.RegisterEvent("PLAYER_FOCUS_CHANGED", Again(focus))
	UI.RegisterEvent("UNIT_PET", Again(pet))
	UI.RegisterEvent("GROUP_ROSTER_UPDATE", function()
		for _, member in ipairs(party.members) do
			member:Refresh(true)
		end
	end)
	local function All(method)
		return function()
			for unit, frame in pairs(Units.frames) do
				if UnitExists(unit) then
					frame[method](frame)
				end
			end
		end
	end
	for _, event in ipairs({ "RAID_TARGET_UPDATE", "PARTY_LEADER_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_UPDATE_RESTING" }) do
		UI.RegisterEvent(event, All("Names"))
	end
	UI.RegisterEvent("PLAYER_TARGET_CHANGED", All("Chosen"))
	UI.RegisterEvent("PLAYER_FOCUS_CHANGED", function()
		if focus.frame.strip.unit then
			focus.frame.strip:SetUnit("focus")
		end
	end)
	local player = Units.frames.player
	for _, event in ipairs({ "PLAYER_TARGET_CHANGED", "UNIT_POWER_FREQUENT", "COMBO_TARGET_CHANGED", "UNIT_DISPLAYPOWER" }) do
		UI.RegisterEvent(event, function() player:Combo() end)
	end
	-- The game sends no events for a target's target, so it is asked.
	C_Timer.NewTicker(0.25, function()
		if ofTarget.frame:IsVisible() then
			ofTarget.frame:Refresh()
		end
	end)
end)
