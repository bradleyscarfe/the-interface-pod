--[[
Controls: what the "Edit HUD" window is made of. Each is given a get and a set, and shows what get says whenever it is
refreshed: control:Refresh().

	Controls.Switch(parent, get, set)
	Controls.Slider(parent, option, get, set)      -- option has low, high, step and maybe unit
	Controls.Choice(parent, choices, get, set)     -- choices is a list of { value, name }
	Controls.Button(parent, text, filled, onClick)
	Controls.Tab(parent, onClick)                  -- tab:SetText(text), tab:Choose(is it the open one)
]]

local _, UI = ...
local Style, Look, Anim = UI.Style, UI.Look, UI.Anim

local Controls = {}
UI.Controls = Controls

-- A light over the control while the mouse is on it.
local function Hover(button, picture)
	local light = Style.Sliced(button, "HIGHLIGHT", picture or "small", "hover")
	light:SetBlendMode("ADD")
end

function Controls.Button(parent, text, filled, onClick)
	local button = CreateFrame("Button", nil, parent)
	if filled then
		Style.Sliced(button, "BACKGROUND", "small", "gold")
	end
	button.text = Style.Text(button, "label", filled and "onGold" or "gold", "CENTER")
	button.text:SetPoint("CENTER")
	function button:Say(words)
		self.text:SetText(words)
		self:SetSize(self.text:GetStringWidth() + 24, 32)
	end
	button:Say(text)
	Hover(button)
	button:SetScript("OnClick", onClick)
	return button
end

function Controls.Tab(parent, onClick)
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
		self:SetSize(self.text:GetStringWidth() + 24, Look.window.head)
	end
	function tab:Choose(on)
		Style.Colour(self.text, on and "gold" or "text")
		self.line:SetShown(on)
	end
	return tab
end

function Controls.Switch(parent, get, set)
	local switch = CreateFrame("Button", nil, parent)
	switch:SetSize(52, 32)
	local edge = Style.Pill(switch, "BACKGROUND", "quiet", 32)
	edge:SetAllPoints(switch)
	local middle = CreateFrame("Frame", nil, switch)
	middle:SetPoint("TOPLEFT", 2, -2)
	middle:SetPoint("BOTTOMRIGHT", -2, 2)
	local inner = Style.Pill(middle, "BACKGROUND", "control", 28)
	inner:SetAllPoints(middle)
	local knob = CreateFrame("Frame", nil, middle)
	local round = Style.Texture(knob, "ARTWORK", "round", "quiet")
	round:SetAllPoints(knob)

	local function Draw(t)
		knob:SetPoint("CENTER", switch, "LEFT", 16 + 20 * t, 0)
		knob:SetSize(16 + 8 * t, 16 + 8 * t)
	end
	function switch:Refresh(moving)
		local on = get() and true or false
		if on == self.on then
			return
		end
		self.on = on
		Style.Colour(edge, on and "gold" or "quiet")
		Style.Colour(inner, on and "gold" or "control")
		Style.Colour(round, on and "onGold" or "quiet")
		if moving then
			Anim.Run(self, "knob", Look.motion.show, function(t) Draw(on and t or 1 - t) end)
		else
			Anim.Stop(self, "knob")
			Draw(on and 1 or 0)
		end
	end
	switch:SetScript("OnClick", function(self)
		set(not get())
		self:Refresh(true)
	end)
	switch:Refresh()
	return switch
end

function Controls.Slider(parent, option, get, set)
	local WIDTH, HANDLE, GAP = 200, 4, 4
	local slider = CreateFrame("Frame", nil, parent)
	slider:SetSize(WIDTH, 44)
	slider:EnableMouse(true)
	slider:EnableMouseWheel(true)
	local handle = Style.Texture(slider, "ARTWORK", "white", "gold")
	handle:SetSize(HANDLE, 44)
	local before, after = CreateFrame("Frame", nil, slider), CreateFrame("Frame", nil, slider)
	before:SetHeight(16)
	before:SetPoint("LEFT")
	after:SetHeight(16)
	after:SetPoint("RIGHT")
	Style.Pill(before, "BACKGROUND", "gold", 16, "left"):SetAllPoints(before)
	Style.Pill(after, "BACKGROUND", "chosen", 16, "right"):SetAllPoints(after)
	slider.value = Style.Text(slider, "number", "text", "RIGHT")
	slider.value:SetPoint("RIGHT", slider, "LEFT", -12, 0)

	local low, high, step = option.low, option.high, option.step
	function slider:Refresh()
		local value = get()
		local x = (value - low) / (high - low) * (WIDTH - HANDLE)
		handle:ClearAllPoints()
		handle:SetPoint("LEFT", x, 0)
		before:SetShown(x > GAP)
		before:SetWidth(math.max(1, x - GAP))
		after:SetShown(WIDTH - HANDLE - x > GAP)
		after:SetWidth(math.max(1, WIDTH - HANDLE - x - GAP))
		self.value:SetText(value .. (option.unit or ""))
	end
	local function Take(value)
		value = math.max(low, math.min(high, low + math.floor((value - low) / step + 0.5) * step))
		if value ~= get() then
			set(value)
			slider:Refresh()
		end
	end
	local function Follow(self)
		if not IsMouseButtonDown("LeftButton") then
			self:SetScript("OnUpdate", nil)
			return
		end
		local x = GetCursorPosition() / self:GetEffectiveScale() - self:GetLeft() - HANDLE / 2
		Take(low + math.max(0, math.min(1, x / (WIDTH - HANDLE))) * (high - low))
	end
	slider:SetScript("OnMouseDown", function(self)
		self:SetScript("OnUpdate", Follow)
	end)
	slider:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
	slider:SetScript("OnMouseWheel", function(_, way) Take(get() + way * step) end)
	slider:Refresh()
	return slider
end

-- One open list for all the choices.
local list

local function List()
	if list then
		return list
	end
	list = CreateFrame("Frame", nil, UIParent)
	list:SetFrameStrata("FULLSCREEN_DIALOG")
	list:EnableMouse(true)
	Style.Sliced(list, "BACKGROUND", "small", "control", -8)
	list.lines = {}
	list:Hide()
	-- A click anywhere else closes it.
	list:SetScript("OnShow", function(self) self:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
	list:SetScript("OnHide", function(self)
		self:UnregisterEvent("GLOBAL_MOUSE_DOWN")
		self:Hide()
	end)
	list:SetScript("OnEvent", function(self)
		if not self:IsMouseOver() and not (self.owner and self.owner:IsMouseOver()) then
			self:Hide()
		end
	end)
	return list
end

local function Open(owner, choices, now, pick)
	local menu = List()
	menu.owner = owner
	menu:SetParent(owner)
	menu:SetFrameStrata("FULLSCREEN_DIALOG")
	menu:ClearAllPoints()
	menu:SetPoint("TOPRIGHT", owner, "BOTTOMRIGHT", 0, -4)
	menu:SetSize(owner:GetWidth(), #choices * 32 + 8)
	for i, choice in ipairs(choices) do
		local line = menu.lines[i]
		if not line then
			line = CreateFrame("Button", nil, menu)
			line:SetHeight(32)
			line:SetPoint("TOPLEFT", 0, -4 - (i - 1) * 32)
			line:SetPoint("RIGHT")
			line.text = Style.Text(line, "body")
			line.text:SetPoint("LEFT", 12, 0)
			local light = Style.Texture(line, "HIGHLIGHT", "white", "hover")
			light:SetAllPoints()
			menu.lines[i] = line
		end
		line.text:SetText(choice[2])
		Style.Colour(line.text, choice[1] == now and "gold" or "text")
		line:SetScript("OnClick", function()
			menu:Hide()
			pick(choice[1])
		end)
		line:Show()
	end
	for i = #choices + 1, #menu.lines do
		menu.lines[i]:Hide()
	end
	menu:Show()
end

function Controls.Choice(parent, choices, get, set)
	local choice = CreateFrame("Button", nil, parent)
	choice:SetSize(160, 32)
	Style.Sliced(choice, "BACKGROUND", "small", "control", -8)
	Hover(choice)
	local text = Style.Text(choice, "body")
	text:SetPoint("LEFT", 12, 0)
	text:SetPoint("RIGHT", -32, 0)
	local arrow = Style.Texture(choice, "ARTWORK", "down", "quiet")
	arrow:SetSize(16, 16)
	arrow:SetPoint("RIGHT", -8, 0)
	function choice:Refresh()
		local now = get()
		for _, one in ipairs(choices) do
			if one[1] == now then
				text:SetText(one[2])
			end
		end
	end
	choice:SetScript("OnClick", function(self)
		if list and list:IsShown() and list.owner == self then
			list:Hide()
			return
		end
		Open(self, choices, get(), function(value)
			set(value)
			self:Refresh()
		end)
	end)
	choice:Refresh()
	return choice
end
