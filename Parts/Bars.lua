--[[
Bars: the action bars, and the pet, stance and totem bars that share one place above them. The buttons stay the game's own, so
keys, paging, cooldowns and dragging work as always; this places them on black trays and gives them our look. Which bars
there are is set in the game's own options (Options > Gameplay > Action Bars).

A button sits in a "container" of the game's. Only the containers are moved and scaled, and only out of a fight.
]]

local _, UI = ...
local Style, Look, Anim, Parts = UI.Style, UI.Look, UI.Anim, UI.Parts

local CLASS = Look.classRing[select(2, UnitClass("player"))] or Look.Colour("lit")
local skinned = {}

-- One of the game's pictures on a button, as one of ours over all of it.
local function Cover(texture, picture, colour)
	texture:SetTexture(Look.picture[picture])
	texture:SetBlendMode("BLEND")
	texture:SetTexCoord(0, 1, 0, 1)
	texture:ClearAllPoints()
	texture:SetAllPoints()
	if colour then
		Style.Colour(texture, colour)
	else
		texture:SetVertexColor(1, 1, 1)
	end
end

-- A line along the slot's edge, in the class's colour unless another is named.
local function Line(texture, colour)
	Cover(texture, "slotLine", colour)
	Style.Slice(texture)
	texture:SetAllPoints()
	if not colour then
		texture:SetVertexColor(CLASS[1], CLASS[2], CLASS[3])
	end
end

-- The game draws these again whenever a button's action changes.
local function Undress(button)
	button.NormalTexture:SetAlpha(0)
	Cover(button.PushedTexture, "press")
	if button.SlotArt then
		button.SlotArt:SetAlpha(0)
		button.SlotBackground:SetAlpha(0)
	end
end

-- In the top right corner, and short: "s-1" is S1.
local function PlaceKey(button)
	local key = button.HotKey
	Style.Font(key, "number", true)
	key:SetJustifyH("RIGHT")
	key:ClearAllPoints()
	key:SetPoint("TOPRIGHT", button, "TOPRIGHT", -1, -2)
	local text = key:GetText()
	if text and not UI.issecret(text) and text:find("^%l%-") then
		key:SetText((text:gsub("(%l)%-", string.upper)))
	end
end

--[[ Why a slot can't be used is in its icon's colour: red when the target is too far away, blue without enough power, dark
	grey when it can't be used at all. The key's colour goes with it. ]]
local function Wash(button)
	local icon, key = button.icon, button.HotKey
	local usable, noPower = true, false
	if button.action and C_ActionBar.HasAction(button.action) then
		usable, noPower = C_ActionBar.IsUsableAction(button.action)
	elseif button.isActionBar and button.spellID then -- in a flyout
		usable, noPower = C_Spell.IsSpellUsable(button.spellID)
	end
	local grey = not button.tooFar and not usable and not noPower
	local colour = button.tooFar and Look.reaction.hostile or not usable and noPower and Look.noPower or grey and Look.unusable or Look.Colour("lit")
	icon:SetDesaturated(grey)
	icon:SetVertexColor(colour[1], colour[2], colour[3])
	local words = Look.Colour(button.tooFar and "attacker" or grey and "quietKey" or "lit")
	key:SetTextColor(words[1], words[2], words[3])
end

-- The icon is a little smaller while its key is down.
local function Press(button, down)
	local by = down and button:GetWidth() * 0.03 or 0
	button.icon:ClearAllPoints()
	button.icon:SetPoint("TOPLEFT", by, -by)
	button.icon:SetPoint("BOTTOMRIGHT", -by, by)
end

-- What is left of a cooldown is dark, with a light edge.
local function DressCooldown(cooldown)
	local shade = Look.Colour("cooldownShade")
	local busy = false
	local function Shade(_, _, _, _, alpha)
		if not busy and alpha ~= 0 then -- the game hides it with 0 while a spell is cast
			busy = true
			cooldown:SetSwipeColor(shade[1], shade[2], shade[3], shade[4])
			busy = false
		end
	end
	Shade()
	hooksecurefunc(cooldown, "SetSwipeColor", Shade)
	cooldown:SetEdgeTexture("Interface\\Cooldown\\UI-HUD-ActionBar-SecondaryCooldown", 1, 1, 1, 0.6)
	cooldown:SetDrawEdge(true)
	Style.Font(cooldown:GetCountdownFontString(), "number", true)
	cooldown:SetCountdownFormatter(UI.Auras.ShortTime())
end

-- A cooldown that ends lights its slot up for a moment. The short wait after every spell doesn't count.
local function Ready(cooldown)
	local button = cooldown:GetParent()
	if button.wasCooling then
		button.wasCooling = false
		local top = Look.Colour("flash")[4]
		Anim.Run(button, "ready", Look.motion.slotFlash, function(t) button.light:SetAlpha(top * (1 - t)) end)
	end
end

-- "Use it now": a gold line and a glow around the slot, in place of the game's.
local function Alert(button, on)
	if on and not button.alert then
		local alert = CreateFrame("Frame", nil, button)
		alert:SetAllPoints()
		alert:SetFrameLevel(button:GetFrameLevel() + 10)
		alert.glow = Style.Texture(alert, "BACKGROUND", "glow", "proc")
		alert.glow:SetTextureSliceMargins(21, 21, 21, 21)
		alert.glow:SetScale(Look.slot.glow / 21)
		alert.glow:SetPoint("TOPLEFT", -21, 21)
		alert.glow:SetPoint("BOTTOMRIGHT", 21, -21)
		Line(alert:CreateTexture(nil, "OVERLAY"), "proc")
		button.alert = alert
	end
	if button.alert then
		button.alert:SetShown(on)
	end
	if button.SpellActivationAlert then
		button.SpellActivationAlert:SetAlpha(0)
	end
end

-- What a slot is without an action: a little lighter than the tray, and darker at its top.
local function Empty(button, on)
	button.slot = CreateFrame("Frame", nil, on)
	button.slot:SetAllPoints(button)
	button.slot:SetFrameLevel(math.max(0, button:GetFrameLevel() - 1))
	Style.Texture(button.slot, "BACKGROUND", "white", "slotEmpty"):SetAllPoints()
	Style.Texture(button.slot, "BACKGROUND", "emptySlot", nil, 2):SetAllPoints()
end

-- inFlyout: it is one of a flyout's, which are never empty.
local function Skin(button, inFlyout)
	if skinned[button] then
		return
	end
	skinned[button] = true
	if not inFlyout then
		Empty(button, button.container or button:GetParent())
	end
	Undress(button)
	if button.UpdateButtonArt then
		hooksecurefunc(button, "UpdateButtonArt", Undress)
	end
	if button.IconMask then
		button.icon:RemoveMaskTexture(button.IconMask)
	end
	Press(button, false)
	Style.CropIcon(button.icon)
	button:HookScript("OnMouseDown", function(self) Press(self, true) end)
	button:HookScript("OnMouseUp", function(self) Press(self, false) end)
	hooksecurefunc(button, "SetButtonState", function(self, state) Press(self, state == "PUSHED") end)

	button.sheen = Style.Texture(button, "BORDER", "iconSheen")
	button.sheen:SetAllPoints()
	button.corners = Style.Sliced(button, "ARTWORK", "corners", "black", 7)
	button.light = Style.Texture(button, "ARTWORK", "white", nil, 3)
	button.light:SetAllPoints()
	button.light:SetAlpha(0)

	Cover(button.HighlightTexture, "white", "slotHover")
	Line(button.CheckedTexture)
	for _, name in ipairs({ "NewActionTexture", "SpellHighlightTexture" }) do
		if button[name] then
			Line(button[name], "proc")
		end
	end
	for _, name in ipairs({ "Border", "BorderShadow" }) do
		if button[name] then
			button[name]:SetAlpha(0)
		end
	end
	if button.Flash then
		Cover(button.Flash, "white", "slotHover")
	end
	for _, name in ipairs({ "cooldown", "lossOfControlCooldown", "chargeCooldown" }) do
		local cooldown = button[name]
		if cooldown then
			cooldown:ClearAllPoints()
			cooldown:SetAllPoints()
		end
	end
	DressCooldown(button.cooldown)
	button.cooldown:HookScript("OnCooldownDone", Ready)

	-- What the pet does by itself: a gold corner.
	local auto = button.AutoCastOverlay
	if auto then
		button.corner = Style.Texture(button, "OVERLAY", "corner", "proc", 2)
		button.corner:SetPoint("TOPRIGHT")
		button.corner:SetSize(Look.slot.corner, Look.slot.corner)
		button.corner:Hide()
		auto:SetAlpha(0)
		hooksecurefunc(auto, "ShowAutoCastEnabled", function(_, on) button.corner:SetShown(on and true or false) end)
	end

	if button.HotKey then
		PlaceKey(button)
		if button.UpdateHotkeys then
			hooksecurefunc(button, "UpdateHotkeys", PlaceKey)
		end
	end
	if button.Count then
		Style.Font(button.Count, "number", true)
		button.Count:ClearAllPoints()
		button.Count:SetPoint("BOTTOMRIGHT", -1, 2)
	end
	if button.Name then
		Style.Font(button.Name, "small", true)
		button.Name:ClearAllPoints()
		button.Name:SetPoint("BOTTOMLEFT", 2, 3)
		button.Name:SetPoint("BOTTOMRIGHT", -2, 3)
	end
	if button.UpdateUsable then
		hooksecurefunc(button, "UpdateUsable", Wash)
	end
end

UI.Bars = { Skin = Skin, Wash = Wash }

-- An empty slot shows its background only when empty slots are on; it still takes a spell that is dragged to it.
local function Slots(part)
	local empty = part:Get("empty")
	for _, bar in ipairs(part.bars) do
		for _, button in ipairs(bar.actionButtons) do
			local full = not button.action or C_ActionBar.HasAction(button.action)
			button.slot:SetAlpha((full or empty ~= false) and 1 or 0)
			button.sheen:SetShown(full)
			button.corners:SetShown(full or empty ~= false)
		end
	end
end

-- The slots of a bar that show now, in their order.
local function Shown(bar)
	return bar:IsShown() and (bar.Slots and bar:Slots() or bar.shownButtonContainers) or {}
end

--[[ Places the slots. A part is made of trays: each has one or more bars, stacked upwards. The trays stand side by side; on the
	left of the screen the first is the outer one, and on the right as well. Bars that the game doesn't show take no room. ]]
local function Layout(part)
	local slot, gap, perRow = part:Get("slot"), part:Get("gap"), part:Get("perRow")
	-- The containers stay in the game's bars, so the size of the part doesn't reach them by itself.
	local size = part:Get("scale") / 100 * part:Unit() * UIParent:GetEffectiveScale()
	local border, step = Look.slot.border, slot + gap
	local trays, high = {}, 0
	for i, bars in ipairs(part.trays) do
		local blocks, columns, rows = {}, 0, 0
		for _, bar in ipairs(bars) do
			local slots = Shown(bar)
			if #slots > 0 then
				local across = math.min(perRow, #slots)
				local down = math.ceil(#slots / across)
				table.insert(blocks, { slots = slots, across = across, down = down, from = rows })
				columns, rows = math.max(columns, across), rows + down
			end
		end
		part.backs[i]:SetShown(rows > 0 and part:HasBackground())
		if rows > 0 then
			local tray = { blocks = blocks, rows = rows, back = part.backs[i], width = columns * step - gap + 2 * border, height = rows * step - gap + 2 * border }
			if part.outerFirst and part:Get("point"):find("RIGHT") then
				table.insert(trays, 1, tray)
			else
				table.insert(trays, tray)
			end
			high = math.max(high, tray.height)
		end
	end
	local x = 0
	for _, tray in ipairs(trays) do
		tray.back:ClearAllPoints()
		tray.back:SetPoint("BOTTOMLEFT", x, 0)
		tray.back:SetSize(tray.width, tray.height)
		for _, block in ipairs(tray.blocks) do
			for i, container in ipairs(block.slots) do
				local scale = slot / container:GetWidth()
				local column, row = (i - 1) % block.across, math.floor((i - 1) / block.across)
				container:SetScale(scale * size / container:GetParent():GetEffectiveScale())
				container:ClearAllPoints()
				container:SetPoint("BOTTOMLEFT", part.holder, "BOTTOMLEFT", (x + border + column * step) / scale, (border + (block.from + block.down - 1 - row) * step) / scale)
			end
		end
		x = x + tray.width + Look.slot.apart
	end
	part.nothing = #trays == 0
	part:Size(math.max(slot, x - Look.slot.apart), math.max(slot, high))
end

-- trays: lists of the game's bars, one list for each tray.
local function BarPart(key, trays, outerFirst)
	local part = Parts.New(key)
	part.bars, part.trays, part.outerFirst, part.backs = {}, trays, outerFirst, {}
	function part:HasBackground()
		return self:Get("panel") == true
	end
	for i, bars in ipairs(trays) do
		part.backs[i] = CreateFrame("Frame", nil, part.holder)
		Style.Tray(part.backs[i])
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
			for _, method in ipairs({ "UpdateGridLayout", "UpdateShownButtons", "UpdateSystemSettingIconSize", "SetScale" }) do
				if bar[method] then
					hooksecurefunc(bar, method, Again)
				end
			end
			-- In a fight the slots stay where they are, but a tray without its bar goes at once.
			local back = part.backs[i]
			if #bars == 1 then
				bar:HookScript("OnShow", function() back:SetAlpha(1) end)
				bar:HookScript("OnHide", function() back:SetAlpha(0) end)
			end
			bar:HookScript("OnShow", Again)
			bar:HookScript("OnHide", Again)
		end
	end
	part.showForDrag = true
	function part:Update()
		self.placing = true
		Layout(self)
		self.placing = false
		for _, bar in ipairs(self.bars) do
			for _, button in ipairs(bar.actionButtons) do
				if button.HotKey then
					button.HotKey:SetAlpha(self:Get("keys") and 1 or 0)
				end
				if button.Name then
					button.Name:SetAlpha(self:Get("names") and 1 or 0)
				end
			end
		end
		Slots(self)
	end
	return part
end

--[[ The totem bar is an older kind of the game's: buttons for the slots of each element, and on them the buttons that cast, in
	pages. Only the slots are placed; the rest hangs on them. A totem that is down has a line and the time it has left. Every
	class has these frames, but only shamans use them. ]]
local function TotemBar()
	local bar = MultiCastActionBarFrame
	if not bar or select(2, UnitClass("player")) ~= "SHAMAN" then
		return nil
	end
	bar:EnableMouse(false)
	bar.actionButtons = {}
	local slots = { MultiCastSlotButton1, MultiCastSlotButton2, MultiCastSlotButton3, MultiCastSlotButton4 }
	local ends = { MultiCastSummonSpellButton, MultiCastRecallSpellButton }
	for _, button in ipairs(ends) do
		table.insert(bar.actionButtons, button)
	end
	for i = 1, 12 do
		local button = _G["MultiCastActionButton" .. i]
		button.overlayTex:SetAlpha(0)
		button:ClearAllPoints()
		button:SetAllPoints(slots[(i - 1) % 4 + 1])
		table.insert(bar.actionButtons, button)
	end
	for _, slot in ipairs(slots) do
		slot.background:SetAlpha(0)
		slot.overlayTex:SetAlpha(0)
		Empty(slot, bar)
		local down = CreateFrame("Frame", nil, bar)
		down:SetAllPoints(slot)
		down:SetFrameLevel(slot:GetFrameLevel() + 20)
		Line(down:CreateTexture(nil, "ARTWORK"))
		local time = Style.LitText(down, "number", "lit", "CENTER")
		time:SetPoint("CENTER")
		down:SetAlpha(0)
		slot.down = down
		down.left = C_DurationUtil.CreateDurationTextBinding()
		down.left:SetFormatter(UI.Auras.ShortTime())
		down.left:SetFontString(time)
	end
	function bar:Slots()
		local list = {}
		for _, button in ipairs({ ends[1], slots[1], slots[2], slots[3], slots[4], ends[2] }) do
			if button:IsShown() then
				table.insert(list, button)
			end
		end
		return list
	end
	local function Down()
		for _, slot in ipairs(slots) do
			-- Without a totem there the game may answer nothing.
			local id = slot:GetID()
			local there, left
			if id > 0 then
				there, left = (GetTotemInfo(id)), (GetTotemDuration(id))
			end
			if left then
				slot.down.left:SetDuration(left)
			end
			slot.down.left:SetEnabled(left ~= nil)
			slot.down:SetAlphaFromBoolean(type(there) ~= "nil" and there, 1, 0)
		end
	end
	UI.RegisterEvent("PLAYER_TOTEM_UPDATE", Down)
	Down()
	local function Again() Parts.Apply("smallbar") end
	hooksecurefunc("MultiCastSummonSpellButton_Update", Again)
	hooksecurefunc("MultiCastRecallSpellButton_Update", Again)
	return bar
end

-- Each of these starts by itself, so one that fails leaves the others as they should be.
UI.OnLogin(function()
	local main = MainActionBar
	-- The main bar's own art, with the gryphons at its ends. The bar itself must not catch clicks where it used to be.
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
end)

UI.OnLogin(function() BarPart("bars", { { MainActionBar, MultiBarBottomLeft } }) end)
UI.OnLogin(function() BarPart("barleft", { { MultiBarBottomRight } }) end)
UI.OnLogin(function() BarPart("barright", { { MultiBarRight } }) end)
UI.OnLogin(function() BarPart("sideright", { { MultiBarLeft }, { MultiBar5 } }, true) end)
UI.OnLogin(function() BarPart("sideleft", { { MultiBar6 }, { MultiBar7 } }, true) end)
UI.OnLogin(function()
	local small, large = BarPart("smallbar", { { PetActionBar }, { StanceBar }, { TotemBar() } }), Parts.all.bars
	-- With the mouse on one of them, the action bars and the small bar above them both show.
	if large then
		large.hoverFrames, small.hoverFrames = { small.holder }, { large.holder }
	end
end)

UI.OnLogin(function()
	hooksecurefunc("ActionButton_UpdateRangeIndicator", function(button, checks, inRange)
		if skinned[button] and button.HotKey then
			button.tooFar = checks and not inRange or false
			Wash(button)
		end
	end)
	hooksecurefunc(ActionButtonSpellAlertManager, "ShowAlert", function(_, button)
		if skinned[button] then
			Alert(button, true)
		end
	end)
	hooksecurefunc(ActionButtonSpellAlertManager, "HideAlert", function(_, button)
		if skinned[button] then
			Alert(button, false)
		end
	end)

	local function AllSlots()
		for _, key in ipairs({ "bars", "barleft", "barright", "sideright", "sideleft" }) do
			if Parts.all[key] then
				Slots(Parts.all[key])
			end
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
