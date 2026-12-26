--[[
Plates: the bars over enemies' heads, and the names over friends'. Each hangs on the game's own nameplate, which keeps
its place and its clicks and is made invisible. Nameplates the game forbids addons to touch (friends' in dungeons)
stay as they are.
]]

local _, UI = ...
local Style, Look, Parts, Settings, Units = UI.Style, UI.Look, UI.Parts, UI.Settings, UI.Units

local plates = {} -- by the game's nameplate frame
local shown = {} -- by unit

local Plate = {}

local function Get(key)
	return Settings.Get("plates", key)
end

-- The game's own drawing on a nameplate. It is only faded, so it can come back.
local function HideTheGames(base, hide)
	local theirs = base.UnitFrame
	if not theirs then
		return
	end
	theirs:SetAlpha(hide and 0 or 1)
	if theirs.selectionHighlight then
		theirs.selectionHighlight:SetAlpha(hide and 0 or 0.25)
	end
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
		self.role:SetText((GetGuildInfo(unit)))
	else
		self.friend:SetTextColor(unpack(Look.Colour("friendlyName")))
		self.friend:SetText(name)
		self.role:SetText(self:Title())
	end
end

-- What an NPC does is only written in its tooltip, in the line below its name, when that line isn't its level.
function Plate:Title()
	local data = C_TooltipInfo.GetUnit(self.unit)
	local line = data and data.lines and data.lines[2]
	local text = line and line.leftText
	if type(text) == "nil" or UI.issecret(text) or text:find(LEVEL, 1, true) then
		return ""
	end
	return text
end

function Plate:Health(instantly)
	local unit = self.unit
	self.health:Fill(UnitHealth(unit), UnitHealthMax(unit), instantly)
	self.health:SetStatusBarColor(Units.HealthColour(unit, true))
	Units.WriteHealth(self.number, unit, Get("number"))
end

function Plate:Names()
	local unit = self.unit
	self.name:SetText((UnitName(unit)))
	local kind = Units.Kind(unit)
	self.level:SetText(Get("level") and (not kind or kind[1] ~= "boss") and UnitEffectiveLevel(unit) or "")
	Units.Mark(self.kind, kind)
	Units.RaidMark(self.raid, unit)
	local taken = self.level:GetStringWidth()
	taken = taken > 0 and taken + Look.gap or 0
	for _, mark in ipairs({ self.kind, self.raid }) do
		if mark:IsShown() then
			mark:ClearAllPoints()
			mark:SetPoint("BOTTOMRIGHT", self.health, "TOPRIGHT", -taken, 2)
			taken = taken + Look.mark + Look.gap
		end
	end
	self.name:SetWidth(math.max(20, Get("width") - taken))
end

-- A red name for someone who is after you.
function Plate:Threat()
	local threat = UnitThreatSituation("player", self.unit)
	local after = not UI.issecret(threat) and threat and threat >= 2
	Style.Colour(self.name, after and "attacker" or "lit")
end

function Plate:Target()
	self.gold:SetShown(UnitExists("target") and C_NamePlate.GetNamePlateForUnit("target") == self.base)
end

function Plate:Layout()
	local width, height = Get("width"), Get("height")
	local line = Look.header.small + 2
	self:SetSize(width, height + line)
	self.health:SetSize(width, height)
	self.cast:Layout(width, math.max(Look.numberInside, height), { name = true, time = true })
	self.auras:SetIcons(Get("icon"), math.max(1, math.floor((width + Look.gap) / (Get("icon") + Look.gap))))
	self.auras:Place("BOTTOMLEFT", self.name, "TOPLEFT", 0, 4)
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
		self:Friend()
	else
		for _, event in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_FLAGS", "UNIT_LEVEL", "UNIT_CLASSIFICATION_CHANGED", "UNIT_THREAT_LIST_UPDATE" }) do
			self:RegisterUnitEvent(event, unit)
		end
		self:Layout()
		self:Health(true)
		self:Names()
		self:Threat()
		self:Target()
		self.cast:SetUnit(Get("cast") and unit or nil)
		self.auras:SetUnit(unit)
		self.auras:Enable("mine", Get("debuffs"))
	end
	self:Show()
end

local ANSWER = { UNIT_HEALTH = "Health", UNIT_MAXHEALTH = "Health", UNIT_FLAGS = "Health", UNIT_LEVEL = "Names", UNIT_CLASSIFICATION_CHANGED = "Names", UNIT_THREAT_LIST_UPDATE = "Threat" }
local function OnEvent(self, event)
	if event == "UNIT_FACTION" or event == "UNIT_NAME_UPDATE" then
		self:Meet(self.unit)
	else
		self[ANSWER[event]](self)
	end
end

local function New(base)
	local plate = Mixin(CreateFrame("Frame", nil, base), Plate)
	plate.base = base
	-- As large as the rest of the HUD, whatever size the game gives its nameplates.
	plate:SetIgnoreParentScale(true)
	plate:SetScale(UIParent:GetEffectiveScale())
	plate:SetPoint("CENTER", base)
	plate:SetSize(1, 1)
	local bars = CreateFrame("Frame", nil, plate)
	bars:SetAllPoints()
	plate.bars = bars
	plate.health = Style.Bar(bars, true)
	plate.health:SetPoint("BOTTOM")
	plate.gold = Style.Outline(plate.health, plate.health, "gold", -1)
	plate.name = Style.LitText(bars, "small")
	plate.name:SetPoint("BOTTOMLEFT", plate.health, "TOPLEFT", 0, 2)
	plate.level = Style.LitText(bars, "number", "lit", "RIGHT")
	plate.level:SetPoint("BOTTOMRIGHT", plate.health, "TOPRIGHT", 0, 3)
	local over = CreateFrame("Frame", nil, plate.health)
	over:SetAllPoints()
	plate.number = Style.LitText(over, "number", "lit", "CENTER")
	plate.number:SetPoint("CENTER")
	plate.kind = bars:CreateTexture(nil, "OVERLAY")
	plate.raid = bars:CreateTexture(nil, "OVERLAY")
	plate.raid:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
	plate.kind:SetSize(Look.mark, Look.mark)
	plate.raid:SetSize(Look.mark, Look.mark)
	plate.cast = UI.Cast.New(bars)
	plate.cast:SetPoint("TOP", plate.health, "BOTTOM", 0, -4)
	plate.auras = UI.Auras.New(bars, "none", { { key = "mine", filter = "HARMFUL|PLAYER", max = 6 } }, { base = 24, gap = Look.gap })
	plate.friend = Style.LitText(plate, "label", "lit", "CENTER")
	plate.friend:SetPoint("BOTTOM", plate, "CENTER")
	plate.role = Style.LitText(plate, "small", "lit", "CENTER")
	plate.role:SetPoint("TOP", plate.friend, "BOTTOM", 0, -1)
	plate:SetScript("OnEvent", OnEvent)
	plates[base] = plate
	return plate
end

local function Added(unit)
	local base = C_NamePlate.GetNamePlateForUnit(unit)
	if not base or UnitIsUnit(unit, "player") == true then
		return
	end
	local plate = plates[base] or New(base)
	shown[unit] = plate
	HideTheGames(base, true)
	plate:Meet(unit)
end

local function Removed(unit)
	local plate = shown[unit]
	if plate then
		shown[unit] = nil
		plate:UnregisterAllEvents()
		plate.cast:SetUnit(nil)
		plate.auras:SetUnit(nil)
		plate:Hide()
		HideTheGames(plate.base, false)
	end
end

UI.OnLogin(function()
	local part = Parts.New("plates")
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
	UI.RegisterEvent("PLAYER_TARGET_CHANGED", function()
		for _, plate in pairs(shown) do
			plate:Target()
		end
	end)
	UI.RegisterEvent("RAID_TARGET_UPDATE", function()
		for _, plate in pairs(shown) do
			if not plate.isFriend then
				plate:Names()
			end
		end
	end)
	UI.RegisterEvent("UI_SCALE_CHANGED", function()
		for _, plate in pairs(plates) do
			plate:SetScale(UIParent:GetEffectiveScale())
		end
	end)
end)
