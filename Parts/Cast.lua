--[[
Cast: a bar for a spell being cast. Yours and your target's are parts of the HUD; the nameplates use the same bar.

	local bar = UI.Cast.New(parent, "target")   bar:Layout(width, height, { icon = true, name = true, time = true })
	bar:SetUnit("nameplate3")                   -- or nil, to stop watching

The game hands over a "duration object" for a cast and moves the bar by itself, since the times can be hidden.
]]

local _, UI = ...
local Style, Look, Anim, Parts, Settings = UI.Style, UI.Look, UI.Anim, UI.Parts, UI.Settings

local Cast = {}
UI.Cast = Cast

local Bar = {}
local DIRECTION, STEP = Enum.StatusBarTimerDirection, Enum.StatusBarInterpolation
local EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED",
	"UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_CHANNEL_UPDATE",
	"UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE" }

-- Grey when it can't be interrupted, which only the game may know.
local function Paint(texture, locked, name)
	local normal, grey = CreateColor(unpack(Look.Colour(name))), CreateColor(unpack(Look.Colour("locked")))
	if type(locked) == "nil" then
		texture:SetVertexColor(normal:GetRGB())
	else
		texture:SetVertexColorFromBoolean(locked, grey, normal)
	end
end

-- Shows the cast that is running now, if there is one.
function Bar:Read()
	local unit = self.unit
	if not unit or not UnitExists(unit) then
		return false
	end
	local name, _, icon, _, _, _, _, locked = UnitCastingInfo(unit)
	local duration, direction, colour = nil, DIRECTION.ElapsedTime, "cast"
	if type(name) ~= "nil" then
		duration = UnitCastingDuration(unit)
	else
		name, _, icon, _, _, _, locked = UnitChannelInfo(unit)
		if type(name) == "nil" then
			return false
		end
		duration, direction, colour = UnitChannelDuration(unit), DIRECTION.RemainingTime, "channel"
	end
	if not duration then
		return false
	end
	self.duration = duration
	self.bar:SetTimerDuration(duration, STEP.Immediate, direction)
	Paint(self.bar:GetStatusBarTexture(), locked, colour)
	self.name:SetText(name)
	self.icon:SetTexture(icon)
	return true
end

function Bar:Start()
	if not self:Read() then
		return false
	end
	Anim.Stop(self, "leave")
	self.flash:SetAlpha(0)
	self.casting = true
	self:Show()
	Anim.Fade(self, 1)
	return true
end

-- How a cast ends: the bar turns green or red, and fades.
function Bar:End(colour, text)
	if not self.casting then
		return
	end
	self.casting, self.duration = false, nil
	Style.Colour(self.flash, colour)
	if text then
		self.name:SetText(text)
	end
	self.time:SetText("")
	Anim.Stop(self, "fade")
	local turn = Look.motion.castTurn
	local whole = turn + Look.motion.castOut
	Anim.Run(self, "leave", whole, function(t)
		self.flash:SetAlpha(math.min(1, t * whole / turn))
		self.fadeAlpha = math.min(1, (1 - t) * whole / Look.motion.castOut)
		self:SetAlpha(self.fadeAlpha)
	end, function() self:Hide() end, true)
end

function Bar:Stop()
	Anim.Stop(self, "leave")
	Anim.Stop(self, "fade")
	self.casting, self.duration, self.fadeAlpha = false, nil, 0
	self:SetAlpha(0)
	self:Hide()
end

function Bar:SetUnit(unit)
	self.unit = unit
	self:UnregisterAllEvents()
	self:Stop()
	if unit then
		for _, event in ipairs(EVENTS) do
			self:RegisterUnitEvent(event, unit)
		end
		self:Start()
	end
end

local function OnEvent(self, event)
	if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START" then
		self:Start()
	elseif event == "UNIT_SPELLCAST_INTERRUPTED" then
		self:End("stopped", "Interrupted")
	elseif event == "UNIT_SPELLCAST_FAILED" then
		-- Also sent for a spell that failed while another is being cast.
		if self.casting and not self:Read() then
			self:End("stopped", "Failed")
		end
	elseif event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_CHANNEL_STOP" then
		if self.casting and not self:Read() then
			self:End("done")
		end
	elseif self.casting then
		self:Read()
	end
end

local function OnUpdate(self, elapsed)
	self.since = (self.since or 0) + elapsed
	if self.duration and self.since > 0.05 and self.showTime then
		self.since = 0
		self.time:SetFormattedText("%.1f", self.duration:GetRemainingDuration())
	end
end

function Bar:Layout(width, height, show)
	local thick = height >= Look.numberInside
	local words = (show.name or show.time) and not thick and Look.header.small + 2 or 0
	local icon = show.icon and height + words or 0
	local left = icon > 0 and icon + Look.gap or 0
	self:SetSize(width, height + words)
	self.icon:SetShown(icon > 0)
	self.icon:SetSize(math.max(1, icon), math.max(1, icon))
	self.bar:ClearAllPoints()
	self.bar:SetPoint("BOTTOMLEFT", left, 0)
	self.bar:SetSize(width - left, height)
	self.showTime = show.time
	Style.Font(self.name, thick and height >= Look.bigNumber and "label" or "small")
	self.name:SetShown(show.name)
	self.time:SetShown(show.time)
	self.name:ClearAllPoints()
	self.time:ClearAllPoints()
	if thick then
		self.name:SetPoint("LEFT", self.bar, Look.pad, 0)
		self.time:SetPoint("RIGHT", self.bar, -Look.pad, 0)
	else
		self.name:SetPoint("BOTTOMLEFT", self.bar, "TOPLEFT", 0, 2)
		self.time:SetPoint("BOTTOMRIGHT", self.bar, "TOPRIGHT", 0, 2)
	end
	self.name:SetWidth(math.max(10, width - left - (thick and 2 * Look.pad or 0) - (show.time and 40 or 0)))
	return width, height + words
end

function Cast.New(parent)
	local cast = Mixin(CreateFrame("Frame", nil, parent), Bar)
	cast.bar = Style.Bar(cast)
	cast.icon = cast:CreateTexture(nil, "ARTWORK")
	cast.icon:SetPoint("TOPLEFT")
	Style.CropIcon(cast.icon)
	local over = CreateFrame("Frame", nil, cast.bar)
	over:SetAllPoints(cast.bar)
	cast.flash = Style.Texture(over, "ARTWORK")
	cast.flash:SetAllPoints(cast.bar)
	cast.flash:SetAlpha(0)
	cast.name = Style.LitText(over, "label")
	cast.time = Style.LitText(over, "number", "lit", "RIGHT")
	cast:SetScript("OnEvent", OnEvent)
	cast:SetScript("OnUpdate", OnUpdate)
	cast:Stop()
	return cast
end

local function CastPart(key, unit, sample)
	local part = Parts.New(key)
	local cast = Cast.New(part.holder)
	local pad = Look.pad
	cast:SetPoint("CENTER")
	local panel = part:Panel(cast) -- there only during a cast
	panel:ClearAllPoints()
	panel:SetPoint("TOPLEFT", -pad, pad)
	panel:SetPoint("BOTTOMRIGHT", pad, -pad)
	part.cast = cast
	function part:Update()
		local width, height = cast:Layout(self:Get("width") - 2 * pad, self:Get("height"), { icon = self:Get("icon"), name = self:Get("name"), time = self:Get("time") })
		self:Size(width + 2 * pad, height + 2 * pad)
		if UI.editing then
			cast:SetUnit(nil)
			cast.bar:Fill(60, 100, true)
			cast.bar:Colour(key == "cast" and "cast" or "stopped")
			cast.name:SetText(sample)
			cast.time:SetText("1.2")
			cast.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
			cast.fadeAlpha = 1
			cast:SetAlpha(1)
			cast:Show()
		else
			cast:SetUnit(self:IsOn() and unit or nil)
		end
	end
	return part
end

UI.OnLogin(function()
	CastPart("cast", "player", "Your spell")
	local target = CastPart("targetcast", "target", "Target's spell")
	UI.RegisterEvent("PLAYER_TARGET_CHANGED", function()
		if target:IsOn() and not UI.editing then
			target.cast:SetUnit("target")
		end
	end)
	Parts.PutAway(PlayerCastingBarFrame)
	Parts.PutAway(PetCastingBarFrame)
end)
