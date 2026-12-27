--[[
EditMode: move mode and the "Edit HUD" window, opened with /hud. Every part can be dragged, a corner of the chosen one
changes its size, and the window has its options, as The Pod's options menu does. The pages are built from the list in Settings.

Changes show at once. Done keeps them and Cancel puts back what was there; a fight closes it, keeping them.
]]

local _, UI = ...
local Style, Look, Parts, Settings = UI.Style, UI.Look, UI.Parts, UI.Settings
local Widget = ThePod.Widget

local ROW = Look.row
local WIDTH = Widget.MEDIUM_WIDTH
local PAGE = WIDTH - 2 * (Widget.PAD + Widget.LINE)
local GRID = Look.snap
local SIZE = Settings.SIZE

local shade, window, before
local movers = {}
local chosen = "player"
local page = "parts"

-- Where on the screen ------------------------------------------------------------------------------------------------

-- Saved from the nearest corner, side or middle, so a part keeps its place on another screen size.
local function Save(key, left, bottom, width, height)
	local across, up = UIParent:GetWidth(), UIParent:GetHeight()
	local middleX, middleY = left + width / 2, bottom + height / 2
	local side = middleX < across / 3 and "LEFT" or middleX > across * 2 / 3 and "RIGHT" or ""
	local level = middleY < up / 3 and "BOTTOM" or middleY > up * 2 / 3 and "TOP" or ""
	local x = side == "LEFT" and left or side == "RIGHT" and left + width - across or middleX - across / 2
	local y = level == "BOTTOM" and bottom or level == "TOP" and bottom + height - up or middleY - up / 2
	local point, unit = level .. side, Parts.all[key]:Unit()
	Settings.Place(key, point == "" and "CENTER" or point, math.floor(x / unit + 0.5), math.floor(y / unit + 0.5))
end

-- The part's box, in the screen's units.
local function Box(key)
	local holder = Parts.all[key].holder
	local scale = holder:GetScale()
	return (holder:GetLeft() or 0) * scale, (holder:GetBottom() or 0) * scale, holder:GetWidth() * scale, holder:GetHeight() * scale
end

local function Cursor()
	local x, y = GetCursorPosition()
	local scale = UIParent:GetEffectiveScale()
	return x / scale, y / scale
end

-- The nearest line within reach: another part's edge, the middle of the screen, or else the grid.
local function Snap(at, size, lines)
	local best, line, reach = nil, nil, GRID + 0.01
	for _, edge in ipairs(lines) do
		for _, part in ipairs(edge.middle and { size / 2 } or { 0, size }) do
			local far = math.abs(at + part - edge.at)
			if far < reach then
				best, line, reach = edge.at - part, edge.at, far
			end
		end
	end
	if best then
		return best, line
	end
	return math.floor(at / GRID + 0.5) * GRID
end

local function Lines(without)
	local across, up = { { at = UIParent:GetWidth() / 2, middle = true } }, { { at = UIParent:GetHeight() / 2, middle = true } }
	for key in pairs(movers) do
		if key ~= without and Settings.Get(key, "on") then
			local left, bottom, width, height = Box(key)
			for _, at in ipairs({ left, left + width }) do
				across[#across + 1] = { at = at }
			end
			for _, at in ipairs({ bottom, bottom + height }) do
				up[#up + 1] = { at = at }
			end
		end
	end
	return across, up
end

-- The outlines ---------------------------------------------------------------------------------------------------------

local function Dashes(mover)
	local lines = {}
	for i = 1, 4 do
		local line = mover:CreateTexture(nil, "ARTWORK")
		line:SetTexture(Look.picture.dash, "REPEAT", "REPEAT")
		line:SetVertexColor(unpack(Look.Colour("litQuiet")))
		lines[i] = line
	end
	local top, bottom, left, right = unpack(lines)
	top:SetPoint("BOTTOMLEFT", mover, "TOPLEFT", -2, 1)
	top:SetPoint("BOTTOMRIGHT", mover, "TOPRIGHT", 2, 1)
	bottom:SetPoint("TOPLEFT", mover, "BOTTOMLEFT", -2, -1)
	bottom:SetPoint("TOPRIGHT", mover, "BOTTOMRIGHT", 2, -1)
	left:SetPoint("TOPRIGHT", mover, "TOPLEFT", -1, 2)
	left:SetPoint("BOTTOMRIGHT", mover, "BOTTOMLEFT", -1, -2)
	right:SetPoint("TOPLEFT", mover, "TOPRIGHT", 1, 2)
	right:SetPoint("BOTTOMLEFT", mover, "BOTTOMRIGHT", 1, -2)
	top:SetHeight(1)
	bottom:SetHeight(1)
	left:SetWidth(1)
	right:SetWidth(1)
	-- The picture is one dash and one gap, eight long. Solid stays inside the dash.
	function lines:Draw(solid)
		local across, up = solid and 0.4 or mover:GetWidth() / 8, solid and 0.4 or mover:GetHeight() / 8
		local from = solid and 0.1 or 0
		top:SetTexCoord(from, across, 0, 1)
		bottom:SetTexCoord(from, across, 0, 1)
		left:SetTexCoord(from, 0, up, 0, from, 1, up, 1)
		right:SetTexCoord(from, 0, up, 0, from, 1, up, 1)
	end
	function lines:SetShown(on)
		for i = 1, 4 do
			self[i]:SetShown(on)
		end
	end
	function lines:SetAlpha(alpha)
		for i = 1, 4 do
			self[i]:SetAlpha(alpha)
		end
	end
	return lines
end

local Mover = {}

function Mover:Paint()
	local gold = self.key == chosen
	self.dashes:SetShown(not gold)
	self.dashes:Draw(self.over)
	self.gold:SetShown(gold)
	for _, handle in ipairs(self.handles) do
		handle:SetShown(gold)
	end
	Style.Colour(self.tag.back, gold and "gold" or "surface")
	Style.Colour(self.tag.text, gold and "onGold" or "text")
	local on = Settings.Get(self.key, "on")
	self.dashes:SetAlpha(on and 1 or 0.6)
	Parts.all[self.key].holder:SetAlpha(self.dragging and Look.dragged or on and 1 or Look.dimmed)
end

-- The name stands beside its part, on the side with more screen, or above when another part is there.
function Mover:PlaceTag()
	local tag = self.tag
	tag:ClearAllPoints()
	local left, bottom, width, height = Box(self.key)
	local across, up = UIParent:GetWidth(), UIParent:GetHeight()
	local toLeft = left + width / 2 > across * 0.6
	local from = toLeft and left - tag:GetWidth() - 8 or left + width + 8
	local free = from > 0 and from + tag:GetWidth() < across
	for key in pairs(movers) do
		if key ~= self.key then
			local x, y, w, h = Box(key)
			if x < from + tag:GetWidth() and x + w > from and y < bottom + height and y + h > bottom + height - tag:GetHeight() then
				free = false
			end
		end
	end
	if free then
		tag:SetPoint(toLeft and "TOPRIGHT" or "TOPLEFT", self, toLeft and "TOPLEFT" or "TOPRIGHT", toLeft and -8 or 8, 0)
	elseif bottom + height + 24 <= up then
		tag:SetPoint("BOTTOMLEFT", self, "TOPLEFT", 0, 4)
	else
		tag:SetPoint("TOPLEFT", self, "TOPLEFT", 4, -4)
	end
end

local function PaintAll()
	for _, mover in pairs(movers) do
		mover:Paint()
		mover:PlaceTag()
	end
end

local ShowPage

local function Choose(key)
	if chosen ~= key then
		chosen = key
		PaintAll()
		ShowPage(page)
	end
end

local function Guide(line, at, vertical)
	line:SetShown(at and true or false)
	if at then
		line:ClearAllPoints()
		if vertical then
			line:SetPoint("TOPLEFT", UIParent, "TOPLEFT", at, 0)
			line:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", at, 0)
		else
			line:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, at)
			line:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", 0, at)
		end
	end
end

-- Dragging the part: it follows the mouse freely, then settles. Nothing is saved until the button is let go.
local function StartDrag(mover)
	local key = mover.key
	local holder = Parts.all[key].holder
	local left, bottom, width, height = Box(key)
	local fromX, fromY = Cursor()
	local across, up = Lines(key)
	local atX, atY = left, bottom
	local moved = false
	mover:SetScript("OnUpdate", function(self)
		local x, y = Cursor()
		if not moved and math.abs(x - fromX) + math.abs(y - fromY) < 4 then
			return
		end
		if not moved then
			moved, self.dragging = true, true
			self:Paint()
		end
		local lineX, lineY
		atX, lineX = Snap(left + x - fromX, width, across)
		atY, lineY = Snap(bottom + y - fromY, height, up)
		atX = math.max(0, math.min(UIParent:GetWidth() - width, atX))
		atY = math.max(0, math.min(UIParent:GetHeight() - height, atY))
		local scale = holder:GetScale()
		holder:ClearAllPoints()
		holder:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", atX / scale, atY / scale)
		Guide(shade.across, lineX, true)
		Guide(shade.up, lineY)
	end)
	mover.drop = function(self)
		self:SetScript("OnUpdate", nil)
		self.drop, self.dragging = nil, nil
		Guide(shade.across)
		Guide(shade.up)
		if moved then
			Save(key, atX, atY, width, height)
		end
		PaintAll()
	end
end

-- Dragging a corner: the opposite corner stays, and the whole part grows or shrinks.
local function StartResize(mover, right, top)
	local key = mover.key
	local left, bottom, width, height = Box(key)
	local start = Settings.Get(key, "scale")
	local still = right and left or left + width
	mover:SetScript("OnUpdate", function()
		local x = Cursor()
		local scale = start * math.max(1, right and x - still or still - x) / width
		scale = math.max(SIZE.low, math.min(SIZE.high, math.floor(scale / SIZE.step + 0.5) * SIZE.step))
		if scale ~= Settings.Get(key, "scale") then
			local w, h = width * scale / start, height * scale / start
			Settings.Set(key, "scale", scale)
			Save(key, right and left or still - w, top and bottom or bottom + height - h, w, h)
		end
	end)
	mover.drop = function(self)
		self:SetScript("OnUpdate", nil)
		self.drop = nil
		PaintAll()
	end
end

local function Drop(self)
	if self.drop then
		self:drop()
	end
end

local function NewMover(key)
	local mover = Mixin(CreateFrame("Frame", nil, shade), Mover)
	mover.key = key
	mover:SetFrameStrata("HIGH")
	mover:SetAllPoints(Parts.all[key].holder)
	mover:EnableMouse(true)
	mover.dashes = Dashes(mover)
	mover.gold = Style.Outline(mover, mover, "gold", -2)
	mover.handles = {}
	for _, corner in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
		local handle = CreateFrame("Frame", nil, mover)
		handle:SetSize(12, 12)
		handle:SetPoint("CENTER", mover, corner)
		handle:EnableMouse(true)
		Style.Texture(handle, "OVERLAY", "white", "gold"):SetAllPoints()
		handle:SetScript("OnMouseDown", function() StartResize(mover, corner:find("RIGHT") and true, corner:find("TOP") and true) end)
		handle:SetScript("OnMouseUp", function() Drop(mover) end)
		table.insert(mover.handles, handle)
	end
	local tag = CreateFrame("Frame", nil, mover)
	tag.back = Style.Pill(tag, "BACKGROUND", "surface", 20)
	tag.back:SetAllPoints(tag)
	tag.text = Style.Text(tag, "small", "text", "CENTER")
	tag.text:SetPoint("CENTER")
	tag.text:SetText(Settings.Part(key).name)
	tag:SetSize(tag.text:GetStringWidth() + 16, 20)
	tag:SetFrameLevel(mover:GetFrameLevel() + 5)
	mover.tag = tag
	mover:SetScript("OnEnter", function(self) self.over = true; self:Paint() end)
	mover:SetScript("OnLeave", function(self) self.over = false; self:Paint() end)
	mover:SetScript("OnMouseDown", function(self, button)
		Choose(key)
		if button == "LeftButton" then
			StartDrag(self)
		else
			ShowPage("part")
		end
	end)
	mover:SetScript("OnMouseUp", Drop)
	mover:SetScript("OnHide", Drop)
	movers[key] = mover
end

-- The window -----------------------------------------------------------------------------------------------------------

local function Row(parent, name, high)
	local row = CreateFrame("Button", nil, parent)
	row:SetHeight(high)
	row.back = Style.Texture(row, "BACKGROUND", "white", "surface")
	row.back:SetAllPoints()
	row.text = Style.Text(row, "body")
	row.text:SetPoint("LEFT", ROW.pad, 0)
	row.text:SetText(name)
	return row
end

-- Rows below each other, in one column or two. Gives back how far down it came.
local function Lay(rows, top, columns)
	local width = (PAGE - (columns - 1) * ROW.between) / columns
	local down = top
	for i, row in ipairs(rows) do
		local column = (i - 1) % columns
		row:SetWidth(width)
		row:SetPoint("TOPLEFT", column * (width + ROW.between), -down)
		if column == columns - 1 or i == #rows then
			down = down + row:GetHeight() + ROW.between
		end
	end
	return down
end

local function NewPage()
	local new = CreateFrame("Frame", nil, window.content)
	new:SetPoint("TOPLEFT")
	new:SetWidth(PAGE)
	new.controls = {}
	function new:Refresh()
		for _, control in ipairs(self.controls) do
			control:Refresh()
		end
	end
	return new
end

-- A control of The Pod's at the end of a row. It shows what get gives whenever its page is refreshed.
local function Add(on, row, control, get)
	control:SetPoint("RIGHT", row, "RIGHT", -ROW.pad, 0)
	table.insert(on.controls, { Refresh = function()
		if control.SetChecked then
			control:SetChecked(get())
		else
			control:SetValue(get())
		end
	end })
end

-- One of the two or three pages, in the window's header.
local function NewTab(parent, onClick)
	local tab = CreateFrame("Button", nil, parent)
	tab.text = Style.Text(tab, "label", "text", "CENTER")
	tab.text:SetPoint("CENTER")
	tab.line = Style.Texture(tab, "ARTWORK", "white", "gold")
	tab.line:SetHeight(3)
	tab.line:SetPoint("BOTTOMLEFT", 12, 0)
	tab.line:SetPoint("BOTTOMRIGHT", -12, 0)
	tab:SetScript("OnClick", onClick)
	function tab:Say(words)
		self.text:SetText(words)
		self:SetSize(self.text:GetStringWidth() + 24, Widget.HEADER_HEIGHT)
	end
	function tab:Choose(on)
		Style.Colour(self.text, on and "gold" or "text")
		self.line:SetShown(on)
	end
	return tab
end

local function PartsPage()
	local new = NewPage()
	local rows = {}
	for _, part in ipairs(Settings.PARTS) do
		local row = Row(new, part.name, ROW.height)
		local light = Style.Texture(row, "HIGHLIGHT", "white", "hover")
		light:SetAllPoints()
		row:SetScript("OnClick", function()
			Choose(part.key)
			ShowPage("part")
		end)
		Add(new, row, Widget.Switch:New(row, function(on)
			Settings.Set(part.key, "on", on)
			PaintAll()
		end), function() return Settings.Get(part.key, "on") end)
		row.Refresh = function() Style.Colour(row.back, part.key == chosen and "chosen" or "surface") end
		table.insert(new.controls, row)
		table.insert(rows, row)
	end
	new:SetHeight(Lay(rows, 0, 2) - ROW.between)
	return new
end

-- Sliders and lists of choices take the whole width; the switches follow in two columns.
local function OptionsPage(part)
	local new = NewPage()
	local wide, switches = {}, {}
	local options = {}
	if part.point then
		options[1] = SIZE
	end
	for _, option in ipairs(part.options) do
		options[#options + 1] = option
	end
	for _, option in ipairs(options) do
		local key = option.key
		local function get() return Settings.Get(part.key, key) end
		local function set(value)
			Settings.Set(part.key, key, value)
			PaintAll()
		end
		local row = Row(new, option.name, option.kind == "slider" and ROW.slider or ROW.height)
		if option.kind == "slider" then
			Add(new, row, Widget.Slider:New(row, { low = option.low, high = option.high, step = option.step, unit = option.unit, wheel = true, onChange = set }), get)
		elseif option.kind == "choice" then
			Add(new, row, Widget.Dropdown:New(row, { width = 160, side = "BOTTOMRIGHT", options = option.choices, onPick = set }), get)
		else
			Add(new, row, Widget.Switch:New(row, set), get)
		end
		table.insert(option.kind == "switch" and switches or wide, row)
	end
	local down = Lay(wide, 0, 1)
	if #wide > 0 and #switches > 0 then
		down = down + ROW.pad - ROW.between
	end
	new:SetHeight(Lay(switches, down, 2) - ROW.between)
	return new
end

local pages = {}

function ShowPage(name)
	if not window then
		return
	end
	page = name
	local id = name == "part" and chosen or name
	if not pages[id] then
		pages[id] = id == "parts" and PartsPage() or OptionsPage(Settings.Part(id))
	end
	for other, frame in pairs(pages) do
		frame:SetShown(other == id)
	end
	pages[id]:Refresh()
	window.tabs.part:Say(Settings.Part(chosen).name)
	for key, tab in pairs(window.tabs) do
		tab:Choose(key == name)
	end
	window.reset:SetLabel(name == "part" and "Reset " .. Settings.Part(chosen).name:lower() or "Reset all")
	local height = Widget.HEADER_HEIGHT + pages[id]:GetHeight() + Widget.ACTIONS_HEIGHT + 2 * (Widget.PAD + Widget.LINE)
	window:SetHeight(height)
	-- A small screen gets a smaller window rather than one that runs off it.
	window:SetScale(math.min(1, (UIParent:GetHeight() - 48) / height))
end

local function Close(keep)
	if not UI.editing then
		return
	end
	UI.editing = false
	for _, mover in pairs(movers) do
		Drop(mover)
	end
	window:HideNow()
	shade:Hide()
	if keep then
		UI.SendMessage("SETTINGS")
	else
		Settings.Restore(before)
	end
end

local function BuildWindow()
	window = Widget.Window:New(UIParent, { name = UI.name .. "Edit", title = "Edit HUD", width = WIDTH, height = Widget.WINDOW_HEIGHT })
	window:SetFrameStrata("DIALOG") -- over the outlines
	window:SetScript("OnHide", function() Close(true) end)

	window.tabs = {}
	local beside, x = window.close, -Widget.PAD
	for _, key in ipairs({ "hud", "part", "parts" }) do
		local tab = NewTab(window.header, function() ShowPage(key) end)
		tab:Say(key == "hud" and "Whole HUD" or key == "parts" and "Parts" or "")
		tab:SetPoint("RIGHT", beside, "LEFT", x, 0)
		window.tabs[key], beside, x = tab, tab, 0
	end

	local actions = window:AddActions()
	actions:Add(Widget.Button:New(actions, { label = "Done", kind = "filled", onClick = function() Close(true) end }))
	actions:Add(Widget.Button:New(actions, { label = "Cancel", onClick = function() Close(false) end }))
	window.reset = actions:Add(Widget.Button:New(actions, { label = "Reset all", onClick = function()
		Settings.Reset(page == "part" and chosen or nil)
		ShowPage(page)
		PaintAll()
	end }), "LEFT")
end

local function Build()
	-- The game behind is dimmed; the HUD is not.
	shade = CreateFrame("Frame", nil, UIParent)
	shade:Hide()
	shade:SetAllPoints(UIParent)
	shade:SetFrameStrata("BACKGROUND")
	Style.Texture(shade, "BACKGROUND", "white", "shade", -8):SetAllPoints()
	local guides = CreateFrame("Frame", nil, shade)
	guides:SetFrameStrata("HIGH")
	guides:SetAllPoints(UIParent)
	shade.across = Style.Texture(guides, "OVERLAY", "white", "gold")
	shade.across:SetWidth(1)
	shade.across:Hide()
	shade.up = Style.Texture(guides, "OVERLAY", "white", "gold")
	shade.up:SetHeight(1)
	shade.up:Hide()
	for _, part in ipairs(Settings.PARTS) do
		if not part.fixed then
			NewMover(part.key)
		end
	end
	BuildWindow()
end

local function Open()
	if InCombatLockdown() then
		UI.Print(UI.title .. ": you can edit the HUD once the fight is over.")
		return
	end
	if not window then
		Build()
	end
	before = Settings.Snapshot()
	UI.editing = true
	UI.SendMessage("SETTINGS")
	shade:Show()
	PaintAll()
	ShowPage(page)
	window:Show()
end

-- Nothing clickable can move in a fight. This event comes just before the game locks it.
UI.RegisterEvent("PLAYER_REGEN_DISABLED", function() Close(true) end)

function UI.ToggleEdit()
	if UI.editing then
		Close(true)
	else
		Open()
	end
end

_G["SLASH_" .. UI.name:upper() .. "1"] = "/hud"
SlashCmdList[UI.name:upper()] = UI.ToggleEdit
