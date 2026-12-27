--[[
Cast: a bar for a spell being cast. The player's and the target's frames, the nameplates and the focus use the same one.

	local bar = UI.Cast.New(parent, { corner = "panel", flip = true })   -- black around it, slanting light on its end
	bar:Layout(width, height, border, pad)        -- the size of the bar itself; the border goes around it
	local strip = UI.Cast.New(parent)             -- or only a thin strip, as the focus has
	bar:SetUnit("nameplate3")                     -- or nil, to stop watching

The game hands over a "duration object" for a cast and moves the bar by itself, since the times can be hidden.
]]

local _, UI = ...
local Style, Look, Anim, Parts = UI.Style, UI.Look, UI.Anim, UI.Parts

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
	local name, _, _, _, _, _, _, locked = UnitCastingInfo(unit)
	local duration, direction, colour = nil, DIRECTION.ElapsedTime, "cast"
	if type(name) ~= "nil" then
		duration = UnitCastingDuration(unit)
	else
		name, _, _, _, _, _, locked = UnitChannelInfo(unit)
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
	if not self.name then
		Paint(self.bar:GetStatusBarTexture(), locked, colour)
		return true
	end
	if type(locked) == "nil" then
		self.bar:Paint(Look.meter.cast)
	else
		self.bar:PaintFrom(locked, Look.meter[self.how.locked or "locked"], Look.meter.cast)
	end
	self.bar:Light(Look.spark.strength)
	self.name:SetText(name)
	return true
end

function Bar:Start()
	if not self:Read() then
		return false
	end
	Anim.Stop(self, "leave")
	self.ended:SetAlpha(0)
	self.casting, self.why = true, nil
	self:Show()
	Anim.Fade(self, 1)
	return true
end

-- How a cast ends: it fades, and one that didn't get to its end changes its colour first and says why. Several events can tell
-- of the same end, in any order: the one that knows more wins.
local WHY = { failed = { rank = 1, text = "Failed", colours = "locked", out = "failOut" }, broken = { rank = 1, text = "Failed", colours = "stopped", out = "castOut" },
	interrupted = { rank = 2, text = "Interrupted", colours = "stopped", out = "castOut" } }
function Bar:End(why)
	why = WHY[why]
	if not self.casting and not (self:IsShown() and why and why.rank > (self.why and self.why.rank or 0)) then
		return
	end
	self.casting, self.duration, self.why = false, nil, why
	local text = why and why.text
	if why then
		self.ended:Paint(Look.meter[why.colours])
	end
	if self.name then
		if text then
			self.name:SetText(text)
		end
		self.time:SetText("")
		self.bar:Light(0)
	end
	Anim.Stop(self, "fade")
	local turn, out = Look.motion.castTurn, Look.motion[why and why.out or "castOut"]
	local whole = turn + out
	Anim.Run(self, "leave", whole, function(t)
		self.ended:SetAlpha(text and math.min(1, t * whole / turn) or 0)
		self.fadeAlpha = math.min(1, (1 - t) * whole / out)
		self:SetAlpha(self.fadeAlpha)
	end, function() self:Hide() end, true)
end

function Bar:Stop()
	Anim.Stop(self, "leave")
	Anim.Stop(self, "fade")
	self.casting, self.duration, self.why, self.fadeAlpha = false, nil, nil, 0
	self.ended:SetAlpha(0)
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

-- Your own cast is red when somebody interrupted it, and grey when it failed by itself: you moved, or cancelled it. The event
-- names who did it, which can be hidden from us, but not that there is a name.
local function Broken(self, by)
	local someone = type(by) ~= "nil" and (UI.issecret(by) or by ~= "" and by ~= UnitGUID(self.unit))
	return self.unit == "player" and not someone and "failed" or "interrupted"
end

local function OnEvent(self, event, _, _, _, by)
	if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START" then
		self:Start()
	elseif event == "UNIT_SPELLCAST_INTERRUPTED" then
		self:End(Broken(self, by))
	elseif event == "UNIT_SPELLCAST_FAILED" then
		-- Also sent for a spell that failed while another is being cast.
		if self.casting and not self:Read() then
			self:End(self.unit == "player" and "failed" or "broken")
		end
	elseif event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_CHANNEL_STOP" then
		if self.casting and not self:Read() then
			self:End(event == "UNIT_SPELLCAST_CHANNEL_STOP" and type(by) ~= "nil" and Broken(self, by) == "interrupted" and "interrupted" or nil)
		end
	elseif self.casting then
		self:Read()
	end
end

local function OnUpdate(self, elapsed)
	self.since = (self.since or 0) + elapsed
	if self.duration and self.since > 0.05 and self.time then
		self.since = 0
		self.time:SetFormattedText("%.1f", self.duration:GetRemainingDuration())
	end
end

function Bar:Layout(width, height, border, pad)
	border = border or 0
	self:SetSize(width + 2 * border, height + 2 * border)
	self.bar:ClearAllPoints()
	self.bar:SetPoint("TOPLEFT", border, -border)
	if not self.name then
		self.bar:SetSize(width, height)
		return
	end
	self.bar:Layout(width, height, 0)
	local side, other, way = "LEFT", "RIGHT", 1
	if self.how.flip then
		side, other, way = other, side, -1
	end
	self.name:ClearAllPoints()
	self.name:SetPoint(side, self.bar, way * pad, 0)
	self.name:SetWidth(math.max(10, width - 2 * pad - Look.castTime))
	self.name:SetJustifyH(side)
	self.time:ClearAllPoints()
	self.time:SetPoint(other, self.bar, -way * pad, 0)
end

-- What move mode shows.
function Bar:Sample(name)
	self:SetUnit(nil)
	self.bar:Paint(Look.meter.cast)
	self.bar:Fill(46, 100, true)
	self.bar:Light(Look.spark.strength)
	self.name:SetText(name)
	self.time:SetText("1.9")
	self.fadeAlpha = 1
	self:SetAlpha(1)
	self:Show()
end

function Cast.New(parent, how)
	local cast = Mixin(CreateFrame("Frame", nil, parent), Bar)
	cast.how = how
	if how then
		Style.Tray(cast, nil, how.corner)
		cast.bar = Style.Meter(cast, { flip = how.flip, corners = true })
		-- A whole bar in the colours of how it ended, to lie on the one that was stopped.
		cast.ended = CreateFrame("Frame", nil, cast.bar)
		cast.ended:SetAllPoints(cast.bar)
		cast.ended:SetFrameLevel(cast.bar:GetFrameLevel() + 4)
		local layers = {}
		for i, name in ipairs({ "white", "fade", "sheen" }) do
			layers[name] = Style.Texture(cast.ended, "ARTWORK", name, nil, i)
			layers[name]:SetAllPoints()
		end
		if how.flip then
			layers.fade:SetTexCoord(1, 0, 0, 1)
		end
		function cast.ended:Paint(colours)
			layers.white:SetVertexColor(unpack(colours.from))
			layers.fade:SetVertexColor(unpack(colours.to))
		end
		cast.name = Style.LitText(cast.bar.over, "number")
		cast.time = Style.LitText(cast.bar.over, "number", "lit", how.flip and "LEFT" or "RIGHT")
	else
		cast.bar = Style.Bar(cast)
		cast.ended = Style.Texture(cast.bar, "OVERLAY", "white", "stopped")
		cast.ended:SetAllPoints(cast.bar)
		cast.ended.Paint = function() end
	end
	cast:SetScript("OnEvent", OnEvent)
	cast:SetScript("OnUpdate", OnUpdate)
	cast:Stop()
	return cast
end

UI.OnLogin(function()
	Parts.PutAway(PlayerCastingBarFrame)
	Parts.PutAway(PetCastingBarFrame)
end)
