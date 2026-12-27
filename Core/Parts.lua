--[[
Parts: the pieces of the HUD that have a place on the screen. Each is an empty frame (its holder) that the part is
drawn in: Parts puts it where the player wants it, sizes it, and fades it by its "Show" rule.

	local part = UI.Parts.New("target")     -- part.holder is the frame to build in
	part:Panel()                            -- its see-through background
	part:Size(256, 60)                      -- how big it is, before its scale
	part.fades = { someGameFrame }          -- other frames that fade with it (the game's own bars)
	part.hoverFrames = { someFrame }        -- where else the mouse shows it
	part.nothing = true                     -- there is nothing in it now (no pet, no stances)
	part.Update = function(self) end        -- called when one of its settings changes, never in a fight

Clickable frames can't be moved, sized or hidden in a fight, but they can be faded, so "Show" only changes alpha.
]]

local _, UI = ...
local Settings, Anim = UI.Settings, UI.Anim

local Parts = { all = {} }
UI.Parts = Parts

local Part = {}
Part.__index = Part

local fighting, target, dragging = false, false, false

function Parts.New(key)
	local part = setmetatable({ key = key, fades = {} }, Part)
	part.holder = CreateFrame("Frame", UI.name .. "_" .. key, UIParent)
	part.holder:SetFrameStrata("LOW")
	part.holder:SetSize(1, 1)
	Parts.all[key] = part
	return part
end

-- The part's background: behind the holder, or behind a frame in it. Shown by its "Background" setting.
function Part:Panel(parent, around, colour)
	self.panel = UI.Style.Panel(parent or self.holder, around, colour)
	return self.panel
end

function Part:HasPanel()
	return self:Get("panel") == true and UI.Style.PanelsOn()
end

function Part:Get(key)
	return Settings.Get(self.key, key)
end

function Part:IsOn()
	return self:Get("on")
end

function Part:Size(width, height)
	self.width, self.height = width, height
	self.holder:SetSize(math.max(1, width), math.max(1, height))
end

-- How many of the screen's units one of the part's own is, before the player's size for it.
function Part:Unit()
	return Settings.Part(self.key).pixels and UI.Look.Pixel() or 1
end

function Part:Place()
	local scale, point = self:Get("scale") / 100, self:Get("point")
	self.holder:SetScale(scale * self:Unit())
	self.holder:ClearAllPoints()
	-- A part that is off can't be hidden, as it may hold buttons of the game's; it waits far off the screen.
	if not self:IsOn() and not UI.editing then
		self.holder:SetPoint("TOPRIGHT", UIParent, "TOPLEFT", -4000, 4000)
		return
	end
	self.holder:SetPoint(point, UIParent, point, self:Get("x") / scale, self:Get("y") / scale)
end

-- What the "Show" rule says now.
function Part:Wanted()
	local rule = self:Get("show") or "always"
	if self.nothing or not self:IsOn() and not UI.editing then
		return false
	end
	return rule == "always" or UI.editing or self.hovered or (rule == "fight" and (fighting or target)) or (self.showForDrag and dragging) or false
end

function Part:Refresh(instantly)
	local wanted = self:Wanted() and 1 or 0
	if wanted == self.shownAlpha and not instantly then
		return
	end
	self.shownAlpha = wanted
	local duration = instantly and 0 or nil
	Anim.Fade(self.holder, wanted, duration)
	for _, frame in ipairs(self.fades) do
		Anim.Fade(frame, wanted, duration)
	end
end

local function Apply(part)
	if part.panel then
		part.panel:SetShown(part:HasPanel())
	end
	if part.Update then
		part:Update()
	end
	if not Settings.Part(part.key).fixed then
		part:Place()
	end
	part:Refresh(true)
end

function Parts.Apply(key)
	UI.WhenSafe("part " .. key, function()
		Apply(Parts.all[key])
	end)
end

UI.RegisterMessage("SETTINGS", function(_, key)
	if key and key ~= "hud" then
		if Parts.all[key] then
			Parts.Apply(key)
		end
		return
	end
	for name in pairs(Parts.all) do
		Parts.Apply(name)
	end
end)

-- The parts that are drawn in the screen's pixels follow its size.
for _, event in ipairs({ "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
	UI.RegisterEvent(event, function()
		for key in pairs(Parts.all) do
			if Settings.Part(key).pixels then
				Parts.Apply(key)
			end
		end
	end)
end

local function RefreshAll()
	for _, part in pairs(Parts.all) do
		part:Refresh()
	end
end
Parts.RefreshAll = RefreshAll

UI.RegisterEvent("PLAYER_REGEN_DISABLED", function() fighting = true; RefreshAll() end)
UI.RegisterEvent("PLAYER_REGEN_ENABLED", function() fighting = false; RefreshAll() end)
UI.RegisterEvent("PLAYER_TARGET_CHANGED", function() target = UnitExists("target"); RefreshAll() end)
UI.RegisterEvent("PLAYER_ENTERING_WORLD", function()
	fighting, target = UnitAffectingCombat("player") and true or false, UnitExists("target")
	RefreshAll()
end)
UI.RegisterEvent("ACTIONBAR_SHOWGRID", function() dragging = true; RefreshAll() end)
UI.RegisterEvent("ACTIONBAR_HIDEGRID", function() dragging = false; RefreshAll() end)

-- Watches the mouse for the parts that hide: a hidden part can't be sent "the mouse is here", so its place is asked.
local watch, since = CreateFrame("Frame"), 0
watch:SetScript("OnUpdate", function(_, elapsed)
	since = since + elapsed
	if since < 0.1 then
		return
	end
	since = 0
	for _, part in pairs(Parts.all) do
		if (part:Get("show") or "always") ~= "always" then
			local over = part.holder:IsMouseOver()
			for _, frame in ipairs(part.hoverFrames or {}) do
				over = over or frame:IsMouseOver()
			end
			if over ~= part.hovered then
				part.hovered = over
				part:Refresh()
			end
		end
	end
end)

-- Puts one of the game's own frames away for good. It keeps its place in the game's list, only its parent is hidden.
local attic = CreateFrame("Frame", nil, UIParent)
attic:SetAllPoints(UIParent)
attic:Hide()
local away = {}

function Parts.PutAway(frame)
	if not frame or away[frame] then
		return
	end
	away[frame] = true
	UI.WhenSafe(frame, function()
		frame:UnregisterAllEvents()
		frame:SetParent(attic)
		hooksecurefunc(frame, "SetParent", function(self, parent)
			if parent ~= attic then
				UI.WhenSafe(self, function() self:SetParent(attic) end)
			end
		end)
	end)
end
