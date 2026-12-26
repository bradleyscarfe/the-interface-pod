--[[
Bars: the action, side, pet and stance bars. The buttons stay the game's own, so keys, paging, cooldowns and dragging
work as always; this places them and gives them our look. Which bars there are is set in the game's own options
(Options > Gameplay > Action Bars).

A button sits in a "container" of the game's. Only the containers are moved and scaled, and only out of a fight.
]]

local _, UI = ...
local Style, Look, Parts = UI.Style, UI.Look, UI.Parts

local skinned = {}

-- One of the game's pictures on a button, as one flat colour over it.
local function Flat(texture, colour)
	texture:SetTexture(Look.picture.white)
	texture:ClearAllPoints()
	texture:SetAllPoints()
	Style.Colour(texture, colour)
end

-- The game draws these again whenever a button's action changes.
local function Undress(button)
	button.NormalTexture:SetAlpha(0)
	Flat(button.PushedTexture, "press")
	if button.SlotArt then
		button.SlotArt:SetAlpha(0)
		button.SlotBackground:SetAlpha(0)
	end
end

local function PlaceKey(button)
	local key = button.HotKey
	Style.Font(key, "number", "OUTLINE")
	key:SetJustifyH("LEFT")
	key:ClearAllPoints()
	key:SetPoint("TOPLEFT", button, "TOPLEFT", 3, -2)
end

-- The colour over a slot says why it can't be used: too far away, not enough power, or not at all.
local function Wash(button)
	local colour = "clear"
	if button.tooFar then
		colour = "far"
	elseif button.action then
		local usable, noPower = C_ActionBar.IsUsableAction(button.action)
		colour = usable and "clear" or noPower and "noPower" or C_ActionBar.HasAction(button.action) and "unusable" or "clear"
	end
	button.icon:SetVertexColor(1, 1, 1)
	if colour ~= button.washed then
		button.washed = colour
		Look.Set(button.wash, colour)
	end
end

-- A cooldown that ends lights its slot up for a moment. The short wait after every spell doesn't count.
local function Ready(cooldown)
	local button = cooldown:GetParent()
	if button.wasCooling then
		button.wasCooling = false
		local top = Look.Colour("flash")[4]
		UI.Anim.Run(button, "ready", Look.motion.slotFlash, function(t) button.light:SetAlpha(top * (1 - t)) end)
	end
end

local function Skin(button)
	if skinned[button] then
		return
	end
	skinned[button] = true
	button.slot = Style.Texture(button.container, "BACKGROUND", "white", "empty")
	button.slot:SetPoint("TOPLEFT", button)
	button.slot:SetPoint("BOTTOMRIGHT", button)

	Undress(button)
	hooksecurefunc(button, "UpdateButtonArt", Undress)
	button.icon:RemoveMaskTexture(button.IconMask)
	button.icon:ClearAllPoints()
	button.icon:SetAllPoints()
	Style.CropIcon(button.icon)
	button.wash = Style.Texture(button, "ARTWORK", "white", nil, 2)
	button.wash:SetAllPoints()
	button.wash:SetVertexColor(1, 1, 1, 0)
	button.light = Style.Texture(button, "ARTWORK", "white", nil, 3)
	button.light:SetAllPoints()
	button.light:SetAlpha(0)
	button.line = Style.Outline(button, button, "line", 1)

	Flat(button.HighlightTexture, "hover")
	for _, name in ipairs({ "CheckedTexture", "Border", "NewActionTexture", "SpellHighlightTexture" }) do
		local texture = button[name]
		if texture then
			texture:SetTexture(Look.picture.slotOn)
			Style.Slice(texture)
			texture:ClearAllPoints()
			texture:SetAllPoints()
			if name ~= "Border" then
				Style.Colour(texture, "gold")
			end
		end
	end
	if button.Flash then
		Flat(button.Flash, "hover")
	end
	for _, name in ipairs({ "cooldown", "lossOfControlCooldown", "chargeCooldown" }) do
		local cooldown = button[name]
		if cooldown then
			cooldown:ClearAllPoints()
			cooldown:SetAllPoints()
		end
	end
	button.cooldown:SetSwipeColor(unpack(Look.Colour("cooldown")))
	Style.Font(button.cooldown:GetCountdownFontString(), "big", "OUTLINE")
	button.cooldown:HookScript("OnCooldownDone", Ready)
	if button.AutoCastOverlay then
		button.AutoCastOverlay:ClearAllPoints()
		button.AutoCastOverlay:SetAllPoints()
	end

	PlaceKey(button)
	if button.UpdateHotkeys then
		hooksecurefunc(button, "UpdateHotkeys", PlaceKey)
	end
	Style.Font(button.Count, "number", "OUTLINE")
	button.Count:ClearAllPoints()
	button.Count:SetPoint("BOTTOMRIGHT", -2, 2)
	Style.Font(button.Name, "small", "OUTLINE")
	button.Name:ClearAllPoints()
	button.Name:SetPoint("BOTTOMLEFT", 2, 3)
	button.Name:SetPoint("BOTTOMRIGHT", -2, 3)
	if button.UpdateUsable then
		hooksecurefunc(button, "UpdateUsable", Wash)
	end
end

-- An empty slot shows its background only when empty slots are on; it still takes a spell that is dragged to it.
local function Slots(part)
	local empty = part:Get("empty")
	for _, bar in ipairs(part.bars) do
		for _, button in ipairs(bar.actionButtons) do
			local full = empty ~= false or not button.action or C_ActionBar.HasAction(button.action)
			button.slot:SetAlpha(full and 1 or 0)
			button.line:SetShown(full)
		end
	end
end

--[[ Places the bars' slots in the part. Every bar makes a block of rows; blocks stack upwards, or stand side by side
	for the side bars. Bars the game doesn't show take no room. ]]
local function Layout(part)
	local slot, gap, perRow = part:Get("slot"), part:Get("gap"), part:Get("perRow")
	local pad = Look.pad
	local x, y, width, height = 0, 0, 0, 0
	for _, bar in ipairs(part.bars) do
		if bar:IsShown() and #bar.shownButtonContainers > 0 then
			local count = #bar.shownButtonContainers
			local columns = math.min(perRow, count)
			local rows = math.ceil(count / columns)
			for i, container in ipairs(bar.shownButtonContainers) do
				local scale = slot / container:GetWidth()
				local column, row = (i - 1) % columns, math.floor((i - 1) / columns)
				container:SetScale(scale)
				container:ClearAllPoints()
				if part.sideBySide then
					container:SetPoint("TOPLEFT", part.holder, "TOPLEFT", (pad + x + column * (slot + gap)) / scale, -(pad + row * (slot + gap)) / scale)
				else
					container:SetPoint("BOTTOMLEFT", part.holder, "BOTTOMLEFT", (pad + column * (slot + gap)) / scale, (pad + y + (rows - 1 - row) * (slot + gap)) / scale)
				end
			end
			local w, h = columns * (slot + gap), rows * (slot + gap)
			if part.sideBySide then
				x, width, height = x + w, x + w, math.max(height, h)
			else
				y, width, height = y + h, math.max(width, w), y + h
			end
		end
	end
	part.nothing = width == 0
	part:Size(math.max(slot, width - gap) + 2 * pad, math.max(slot, height - gap) + 2 * pad)
end

local function BarPart(key, bars, sideBySide)
	local part = Parts.New(key)
	part.bars, part.sideBySide = {}, sideBySide
	for _, bar in ipairs(bars) do
		table.insert(part.bars, bar)
		table.insert(part.fades, bar)
		for _, button in ipairs(bar.actionButtons) do
			Skin(button)
		end
		-- The game places the slots again when their number or its own bar options change.
		local function Again()
			if not part.placing then
				Parts.Apply(key)
			end
		end
		hooksecurefunc(bar, "UpdateGridLayout", Again)
		hooksecurefunc(bar, "UpdateShownButtons", Again)
		if bar.UpdateSystemSettingIconSize then
			hooksecurefunc(bar, "UpdateSystemSettingIconSize", Again)
		end
		bar:HookScript("OnShow", Again)
		bar:HookScript("OnHide", Again)
	end
	part:Panel()
	part.showForDrag = true
	function part:Update()
		self.placing = true
		Layout(self)
		self.placing = false
		for _, bar in ipairs(self.bars) do
			for _, button in ipairs(bar.actionButtons) do
				button.HotKey:SetAlpha(self:Get("keys") and self:Get("slot") >= Look.keyFrom and 1 or 0)
				button.Name:SetAlpha(self:Get("names") and 1 or 0)
			end
		end
		Slots(self)
	end
	return part
end

UI.OnLogin(function()
	local main = MainActionBar
	local parts = {
		BarPart("bars", { main, MultiBarBottomLeft, MultiBarBottomRight, MultiBar5, MultiBar6, MultiBar7 }),
		BarPart("sidebars", { MultiBarRight, MultiBarLeft }, true),
	}
	BarPart("petbar", { PetActionBar })
	BarPart("stance", { StanceBar })

	-- The main bar's own art. The bar itself must not catch clicks where it used to be.
	main:EnableMouse(false)
	main.BorderArt:SetAlpha(0)
	main.EndCaps:SetAlpha(0)
	local pages = main.ActionBarPageNumber
	pages:SetAlpha(0)
	pages.UpButton:EnableMouse(false)
	pages.DownButton:EnableMouse(false)
	local function NoDividers()
		for _, pool in ipairs({ main.HorizontalDividersPool, main.VerticalDividersPool }) do
			for divider in pool:EnumerateActive() do
				divider:SetAlpha(0)
			end
		end
	end
	hooksecurefunc(main, "UpdateDividers", NoDividers)
	NoDividers()

	hooksecurefunc("ActionButton_UpdateRangeIndicator", function(button, checks, inRange)
		if skinned[button] then
			local far = checks and not inRange or false
			if far ~= (button.tooFar or false) then
				button.tooFar = far
				Wash(button)
			end
		end
	end)

	local function AllSlots()
		for _, part in ipairs(parts) do
			Slots(part)
		end
	end
	UI.RegisterEvent("ACTIONBAR_SLOT_CHANGED", AllSlots)
	UI.RegisterEvent("ACTIONBAR_PAGE_CHANGED", AllSlots)
	UI.RegisterEvent("UPDATE_BONUS_ACTIONBAR", AllSlots)
	UI.RegisterEvent("SPELL_UPDATE_COOLDOWN", function()
		for button in pairs(skinned) do
			if button.action and button:IsVisible() and C_ActionBar.HasAction(button.action) then
				local info = C_ActionBar.GetActionCooldown(button.action)
				if info and info.isActive and not info.isOnGCD then
					button.wasCooling = true
				end
			end
		end
	end)
end)
