--[[
Flyouts: the rows of spells that open from a slot of an action bar (portals, pets ...), and the totems to choose from on the
totem bar. They stay the game's own; they get the look of the bars, open away from the edge of the screen that their bar is
at, and keep their bar on the screen while the mouse is on them.

The game has one flyout for all slots. It makes the buttons in it when it first needs them, which may be in a fight. Then
only pictures and texts can be changed on them, not their size, so it is the whole flyout that is made larger, before that.
]]

local _, UI = ...
local Style, Look, Parts, Bars = UI.Style, UI.Look, UI.Parts, UI.Bars

local GROW = 45 / 30 -- the game's size for a slot, and for a button in a flyout
local OPPOSITE = { UP = "DOWN", DOWN = "UP", LEFT = "RIGHT", RIGHT = "LEFT" }
local SIDE = { UP = "TOP", DOWN = "BOTTOM", LEFT = "LEFT", RIGHT = "RIGHT" }
-- The corners of the arrow's picture, which points up, for each way it can point.
local TURN = { UP = { 0, 0, 0, 1, 1, 0, 1, 1 }, DOWN = { 0, 1, 0, 0, 1, 1, 1, 0 }, LEFT = { 0, 0, 1, 0, 0, 1, 1, 1 }, RIGHT = { 0, 1, 1, 1, 0, 0, 1, 0 } }

local home = {} -- the part that a slot belongs to

local function NewArrow(parent)
	local arrow = Style.Texture(parent, "OVERLAY", "arrow", nil, 3)
	arrow:SetSize(Look.slot.arrow, Look.slot.arrow)
	return arrow
end

-- On a slot with a flyout: an arrow at the edge it opens over, pointing back while it is open.
local function PlaceArrow(slot)
	local way = slot:GetPopupDirection()
	slot.arrow:SetShown(slot:HasPopup())
	slot.arrow:ClearAllPoints()
	slot.arrow:SetPoint(SIDE[way])
	slot.arrow:SetTexCoord(unpack(TURN[slot:IsPopupOpen() and OPPOSITE[way] or way]))
end

-- The tray around a flyout's buttons, as wide as around a bar's. unit: how many of the flyout's own units make one of the bar's.
local function PlaceTray(tray, first, last, way, unit)
	if way == "DOWN" or way == "LEFT" then
		first, last = last, first
	end
	local scale = Look.slice.scale * unit
	local border = Look.slot.border * unit / scale
	tray:SetScale(scale)
	tray:ClearAllPoints()
	-- From the lower left to the upper right.
	tray:SetPoint("BOTTOMLEFT", first, "BOTTOMLEFT", -border, -border)
	tray:SetPoint("TOPRIGHT", last, "TOPRIGHT", border, border)
	return border, scale
end

-- Lines, corners and numbers as large as on a slot, although all of the flyout is larger.
local function Fit(button, grown)
	for _, name in ipairs({ "corners", "CheckedTexture", "NewActionTexture", "SpellHighlightTexture" }) do
		if button[name] then
			button[name]:SetScale(Look.slice.scale / grown)
		end
	end
	button.Count:SetScale(1 / grown)
	button.cooldown:GetCountdownFontString():SetScale(1 / grown)
end

--[[ Which way a part's flyouts open. The game goes by the place where it has the bar, but we have moved the slots: from an
	upright bar to the side, from any other up or down, to where there is more room. ]]
local function Aim(part)
	local point, scale = part:Get("point"), part:Get("scale") / 100
	local function Middle(low, high, screen, offset, size)
		local at = point:find(low) and -0.5 or point:find(high) and 0.5 or 0
		return at * screen + (offset - at * size * scale) * part:Unit()
	end
	local way
	if part.height > part.width then
		way = Middle("LEFT", "RIGHT", UIParent:GetWidth(), part:Get("x"), part.width) > 0 and "LEFT" or "RIGHT"
	else
		way = Middle("BOTTOM", "TOP", UIParent:GetHeight(), part:Get("y"), part.height) > 0 and "DOWN" or "UP"
	end
	if way ~= part.flyoutWay then
		part.flyoutWay = way
		for _, bar in ipairs(part.bars) do
			for _, slot in ipairs(bar.actionButtons) do
				slot:SetAttribute("flyoutDirection", way)
			end
		end
	end
end

-- Lets the mouse on something else show a part too. over: says whether it is there.
local function Reach(part, over)
	part.hoverFrames = part.hoverFrames or {}
	table.insert(part.hoverFrames, { IsMouseOver = over })
end

UI.OnLogin(function()
	local flyout = SpellFlyout
	if not flyout then
		return
	end
	local back = flyout.Background
	for _, name in ipairs({ "Start", "End", "HorizontalMiddle", "VerticalMiddle" }) do
		back[name]:SetTexture(nil)
	end
	-- Nothing of ours is put on the flyout itself: the game measures all that is on it, in a fight too.
	local tray = Style.Tray(back)

	hooksecurefunc(flyout, "AttachToButton", function(self, slot)
		local part = home[slot]
		-- The spellbook has flyouts too, and those keep their size.
		if not InCombatLockdown() then
			self:SetScale(part and GROW or 1)
		end
		local grown, buttons = self:GetScale(), self.buttons
		for _, button in ipairs(buttons) do
			Bars.Skin(button, true)
			Fit(button, grown)
			if not button.offSpec then
				Bars.Wash(button)
			end
		end
		if #buttons > 0 then
			PlaceTray(tray, buttons[1], buttons[#buttons], slot:GetPopupDirection(), (part and slot:GetWidth() / part:Get("slot") or 1) / grown)
		end
		tray:SetShown(#buttons > 0 and (not part or part:HasBackground()))
	end)
	flyout:HookScript("OnHide", function(self)
		if not InCombatLockdown() then
			self:SetScale(GROW)
		end
	end)
	UI.WhenSafe("flyout", function()
		flyout:SetScale(GROW)
		back:SetFrameLevel(flyout:GetFrameLevel()) -- under the buttons, not among them
	end)

	local function Over(part)
		return flyout:IsShown() and home[flyout.flyoutButton] == part and flyout:IsMouseOver() or false
	end
	for _, key in ipairs({ "bars", "barleft", "barright", "sideright", "sideleft" }) do
		local part = Parts.all[key]
		if part then
			for _, bar in ipairs(part.bars) do
				for _, slot in ipairs(bar.actionButtons) do
					home[slot] = part
					slot.Arrow:SetAlpha(0)
					slot.arrow = NewArrow(slot)
					hooksecurefunc(slot, "UpdateArrowShown", PlaceArrow)
					hooksecurefunc(slot, "UpdateArrowPosition", PlaceArrow)
					PlaceArrow(slot)
				end
			end
			hooksecurefunc(part, "Update", Aim)
			Reach(part, function() return Over(part) end)
		end
	end
	-- The small bar shows along with the action bars under it.
	if Parts.all.smallbar and Parts.all.bars then
		Reach(Parts.all.smallbar, function() return Over(Parts.all.bars) end)
	end
end)

-- The totem bar has a flyout of its own, of an older kind, with a button above a slot to open it and one at its end to close it.
UI.OnLogin(function()
	local part, flyout, opener, closer = Parts.all.smallbar, MultiCastFlyoutFrame, MultiCastFlyoutFrameOpenButton, MultiCastFlyoutFrameCloseButton
	if not (part and flyout and tContains(part.bars, MultiCastActionBarFrame)) then
		return
	end
	flyout.top:SetTexture(nil)
	flyout.middle:SetTexture(nil)
	local tray = Style.Tray(flyout)
	for button, way in pairs({ [opener] = "UP", [closer] = "DOWN" }) do
		button:GetNormalTexture():SetTexture(nil)
		button:GetHighlightTexture():SetTexture(nil)
		button.arrow = NewArrow(button)
		button.arrow:SetPoint("CENTER")
		button.arrow:SetTexCoord(unpack(TURN[way]))
	end
	Style.Tray(opener)

	local dressed = {}
	hooksecurefunc("MultiCastFlyoutFrame_ToggleFlyout", function()
		local last
		for _, button in ipairs(flyout:IsShown() and flyout.buttons or {}) do
			if button:IsShown() then
				last = button
				if not dressed[button] then
					dressed[button] = true
					Style.Texture(button, "BORDER", "iconSheen"):SetAllPoints()
					Style.Sliced(button, "ARTWORK", "corners", "hud", 7)
					local light = button:GetHighlightTexture()
					light:SetTexture(Look.picture.white)
					light:SetBlendMode("BLEND")
					Style.Colour(light, "slotHover")
				end
				if button.spellId ~= 0 then -- the first one takes the totem out of the slot, and has a picture of the game's
					Style.CropIcon(button.icon)
				end
			end
		end
		if last then
			local border, scale = PlaceTray(tray, flyout.buttons[1], last, "UP", last:GetWidth() / part:Get("slot"))
			-- Up to the end of the button that closes it, which is wider than the others.
			tray:SetPoint("TOPRIGHT", closer, "TOPRIGHT", border - (closer:GetWidth() - last:GetWidth()) / 2 / scale, 0)
		end
		tray:SetShown(last ~= nil and part:HasBackground())
	end)
	-- Its buttons are as large as the slots.
	hooksecurefunc(part, "Update", function()
		flyout:SetScale(MultiCastSlotButton1:GetScale() * MultiCastSlotButton1:GetWidth() / 24)
	end)

	local function Over()
		return flyout:IsShown() and flyout:IsMouseOver() or opener:IsShown() and opener:IsMouseOver() or false
	end
	Reach(part, Over)
	if Parts.all.bars then
		Reach(Parts.all.bars, Over)
	end
end)
