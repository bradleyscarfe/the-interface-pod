--[[
Chat: the game's chat windows, drawn our way. Each message has its time, a thin line and its words, whose later lines start
under the first. The words are always there; the panel behind them and the tabs show only for the mouse and while typing.

The game keeps the messages, the scrolling, the links and the windows; what it draws of them is put away. Words can be
hidden from addons, so nothing here reads them, and rows hang on each other instead of being measured.
]]

local _, UI = ...
local Style, Look, Anim, Parts, Settings = UI.Style, UI.Look, UI.Anim, UI.Parts, UI.Settings

local W = Look.words
local LEAD = W.line - Look.font.chat.size -- between two lines of one message
local BEFORE = W.time + 2 * W.side + W.divider -- where the words start

local function Clear(texture)
	if texture and texture.SetTexture then
		texture:SetTexture(nil)
		texture:SetAlpha(0)
	end
end

-- What kind of message a number of the game's stands for, to give it our colour.
local kinds
local function Colour(id, r, g, b)
	if not kinds then
		kinds = {}
		for name, info in pairs(ChatTypeInfo) do
			if info.id then
				kinds[info.id] = name:find("^CHANNEL%d") and "CHANNEL" or name
			end
		end
	end
	local c = type(id) == "number" and not UI.issecret(id) and Look.message[kinds[id]]
	if c then
		return c[1], c[2], c[3]
	end
	return r or 1, g or 1, b or 1
end

-- The names of players are in their class's colour, which the game writes into the words; ours are lighter, to be read on the
-- game itself. Words that are hidden keep the game's.
local names
local function Named(text)
	if UI.issecret(text) then
		return text
	end
	if not names then
		names = {}
		for class, code in pairs(Look.chatName) do
			names[RAID_CLASS_COLORS[class].colorStr] = "ff" .. code
		end
	end
	return (text:gsub("|c(%x%x%x%x%x%x%x%x)", function(code)
		return names[code] and "|c" .. names[code]
	end))
end

-- One window's words ---------------------------------------------------------------------------------------------------

local View = {}
local awake = false -- whether the panel is there behind the words, and not on its way in or out

function View:Row(i)
	local row = self.rows[i]
	if not row then
		row = { words = Style.LitText(self.frame, "chat"), time = Style.LitText(self.frame, "count", "chatTime"), line = Style.Texture(self.frame, "ARTWORK", "white", "divider") }
		row.words:SetWordWrap(true)
		row.words:SetJustifyV("TOP")
		row.words:SetSpacing(LEAD)
		row.time:SetPoint("TOPLEFT", row.words, "TOPLEFT", -BEFORE, -2)
		row.line:SetWidth(W.divider)
		row.line:SetPoint("TOPLEFT", row.words, "TOPLEFT", -W.side - W.divider, LEAD / 2)
		row.line:SetPoint("BOTTOMLEFT", row.words, "BOTTOMLEFT", -W.side - W.divider, -LEAD / 2)
		self.rows[i] = row
		self:Dress(row)
	end
	return row
end

-- On the panel the words are plain; straight on the game they have an outline.
function View:Dress(row)
	Style.Font(row.words, "chat", not awake)
	Style.Font(row.time, "count", not awake)
end

function View:Draw()
	local chat, timed = self.chat, Settings.Get("chat", "time")
	local count, back = chat:GetNumMessages(), chat:GetScrollOffset()
	local left = timed and BEFORE or 0
	local width = math.max(40, self.frame:GetWidth() - left)
	local most = math.ceil(self.frame:GetHeight() / (W.line + W.between)) + 2
	for i = 1, math.max(most, #self.rows) do
		local index = count - back - i + 1
		local row = i <= most and self:Row(i) or self.rows[i]
		local there = i <= most and index >= 1
		row.words:SetShown(there)
		row.time:SetShown(there and timed)
		row.line:SetShown(there and timed)
		if there then
			local text, r, g, b, id = chat:GetMessageInfo(index)
			row.words:SetWidth(width)
			row.words:SetText(Named(text))
			row.words:SetTextColor(Colour(id, r, g, b))
			row.time:SetText(self.times[#self.times - (count - index)] or "")
			row.words:ClearAllPoints()
			if i == 1 then
				row.words:SetPoint("BOTTOMLEFT", left, LEAD / 2)
			else
				row.words:SetPoint("BOTTOMLEFT", self.rows[i - 1].words, "TOPLEFT", 0, W.between + LEAD)
			end
		end
	end
	if self.fresh == 1 and back == 0 and count > 1 then
		self:Arrive()
	end
	self.fresh = 0
	self.Scrolled(self, back, count)
end

-- A new message: the old ones slide up to make room, and it fades in there. How far is only known when its words are.
function View:Arrive()
	local new, old = self.rows[1], self.rows[2]
	local high = new.words:GetStringHeight()
	local far = not UI.issecret(high) and high + LEAD + W.between or 0
	local slide, wait = Look.motion.slide, Look.motion.slideWait
	local whole = slide + wait
	Anim.Run(self.frame, "arrive", whole, function(t)
		local up = 1 - (1 - math.min(1, t * whole / slide)) ^ 3
		old.words:SetPoint("BOTTOMLEFT", new.words, "TOPLEFT", 0, W.between + LEAD - far * (1 - up))
		local alpha = math.max(0, math.min(1, (t * whole - wait) / slide))
		new.words:SetAlpha(alpha)
		new.time:SetAlpha(alpha)
		new.line:SetAlpha(alpha)
	end, nil, true)
end

local function NewView(chat, scrolled)
	local view = Mixin({ chat = chat, rows = {}, times = {}, fresh = 0, Scrolled = scrolled }, View)
	local frame = CreateFrame("Frame", nil, chat)
	view.frame = frame
	frame:SetAllPoints(chat)
	frame:SetClipsChildren(true)
	-- The links in the words are the window's own, as they are in the game's drawing.
	frame:SetHyperlinksEnabled(true)
	frame:SetHyperlinkPropagateToParent(true)
	chat.FontStringContainer:Hide()
	hooksecurefunc(chat, "AddMessage", function()
		table.insert(view.times, date("%H:%M"))
		if #view.times > 600 then
			table.remove(view.times, 1)
		end
		view.fresh = view.fresh + 1
		view.missed = chat:GetScrollOffset() > 0 and (view.missed or 0) + 1 or 0
	end)
	chat:AddOnDisplayRefreshedCallback(function() view:Draw() end)
	return view
end

-- The windows that stand on their own keep the game's tab, as its name alone. ----------------------------------------

local tabFont

local function PaintTab(tab, selected)
	if tab.line then
		tab:GetFontString():SetTextColor(unpack(Look.Colour(selected and "mark" or "litQuiet")))
		tab.line:SetShown(selected and true or false)
	end
end

local function DressTab(tab)
	for _, name in ipairs({ "Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight", "HighlightLeft", "HighlightMiddle", "HighlightRight" }) do
		Clear(tab[name])
	end
	tab:SetNormalFontObject(tabFont)
	local text = tab:GetFontString()
	tab.line = Style.Texture(tab, "ARTWORK", "white", "mark")
	tab.line:SetHeight(2)
	tab.line:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -3)
	tab.line:SetPoint("TOPRIGHT", text, "BOTTOMRIGHT", 0, -3)
	PaintTab(tab, true)
end

-- The box to type in: white words, with the channel's colour in the border around it. The game colours it anew with every channel.
local border
local function Channel(box)
	local kind = box:GetChatType()
	if not kind then
		return
	end
	local c = Look.message[kind]
	if not c then
		local info = ChatTypeInfo[kind] or ChatTypeInfo.SAY
		c = { info.r, info.g, info.b }
	end
	border:SetVertexColor(c[1], c[2], c[3])
	local lit = Look.Colour("lit")
	for _, text in ipairs({ box, box.header, box.headerSuffix }) do
		text:SetTextColor(lit[1], lit[2], lit[3])
	end
end

local function DressField(box)
	local name = box:GetName()
	for _, piece in ipairs({ "Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight" }) do
		Clear(_G[name .. piece])
	end
	-- The same letters as the messages, also for the channel's name and the hints in front of what is typed.
	Style.Font(box, "chat", false)
	for _, key in ipairs({ "header", "headerSuffix", "languageHeader", "NewcomerHint", "prompt" }) do
		Style.Font(box[key], "chat", false)
		box[key]:SetHeight(W.line)
	end
	hooksecurefunc(box, "UpdateHeader", Channel)
end

local function FadeChat(frame, to, done)
	Anim.Fade(frame, to, Look.motion[to == 1 and "chatShow" or "chatHide"], done, true)
end

UI.OnLogin(function()
	local part = Parts.New("chat")
	local holder, chat, dock = part.holder, ChatFrame1, GENERAL_CHAT_DOCK
	local pad = Look.pad
	local typing, quietAt = false, 0
	local views, unread = {}, {}
	-- The game's windows aren't in the holder, so its size doesn't reach them by itself.
	local function Size()
		return part:Get("scale") / 100 * part:Unit()
	end

	-- The panel, with the tabs, the scrollbar and "3 new messages" on it, fades as one.
	local panel = CreateFrame("Frame", nil, holder)
	Style.Tray(panel)
	part.back = panel
	panel:SetPoint("TOPLEFT")
	panel:SetPoint("BOTTOMRIGHT", 0, W.field + W.fieldGap)
	local top = CreateFrame("Frame", nil, holder)
	top:SetAllPoints(panel)
	top:SetFrameLevel(holder:GetFrameLevel() + 20)

	local field = CreateFrame("Frame", nil, holder)
	field:SetPoint("BOTTOMLEFT")
	field:SetPoint("BOTTOMRIGHT")
	field:SetHeight(W.field)
	Style.Tray(field)
	border = Style.Sliced(field, "BORDER", "outline", "lit")
	field:SetAlpha(0)

	local thumb = Style.Texture(top, "ARTWORK", "white", "chatQuiet")
	thumb:SetWidth(4)
	local missed = CreateFrame("Button", nil, top)
	missed.text = Style.Text(missed, "label", "mark", "RIGHT")
	missed.text:SetPoint("RIGHT")
	missed:SetPoint("TOPRIGHT", -2 * pad, -pad)
	missed:SetSize(140, 16)
	missed:SetScript("OnClick", function()
		local view = views[FCFDock_GetSelectedWindow(dock)]
		if view then
			view.chat:ScrollToBottom()
		end
	end)

	-- How far back the open window is scrolled.
	local function Scrolled(view, back, count)
		if view.chat ~= FCFDock_GetSelectedWindow(dock) then
			return
		end
		thumb:SetShown(back > 0)
		if back > 0 then
			local room = view.frame:GetHeight()
			local high = math.max(24, room * math.min(1, room / (W.line + W.between) / count))
			thumb:ClearAllPoints()
			thumb:SetPoint("TOPRIGHT", -2, -W.tabRow - pad - (room - high) * (1 - back / math.max(1, count - 1)))
			thumb:SetHeight(high)
		else
			view.missed = 0
		end
		local new = view.missed or 0
		missed:SetShown(new > 0)
		missed.text:SetText(new == 1 and "1 new message" or new .. " new messages")
	end

	-- Our tabs, for the windows in the game's dock.
	local tabs = {}
	local function Tab(i)
		local tab = tabs[i]
		if not tab then
			tab = CreateFrame("Button", nil, top)
			tab.text = Style.Text(top, "label", "chatQuiet")
			tab.line = Style.Texture(top, "ARTWORK", "white", "mark")
			tab.line:SetHeight(2)
			tab.line:SetPoint("TOPLEFT", tab.text, "BOTTOMLEFT", 0, -2)
			tab.line:SetPoint("TOPRIGHT", tab.text, "BOTTOMRIGHT", 0, -2)
			tab.dot = Style.Texture(top, "ARTWORK", "dot", "danger")
			tab.dot:SetSize(8, 8)
			tab.dot:SetPoint("LEFT", tab.text, "RIGHT", 4, 0)
			tab:SetPoint("TOPLEFT", tab.text, -6, 6)
			tab:SetPoint("BOTTOMRIGHT", tab.text, 6, -6)
			tab:RegisterForClicks("AnyUp")
			tab:SetScript("OnClick", function(self, button) FCF_Tab_OnClick(self.theirs, button) end)
			if i == 1 then
				tab.text:SetPoint("TOPLEFT", pad, -pad - 1)
			else
				tab.text:SetPoint("LEFT", tabs[i - 1].text, "RIGHT", W.tabs, 0)
			end
			tabs[i] = tab
		end
		return tab
	end
	local function PlaceBox(box)
		box:SetScale(Size())
		box:ClearAllPoints()
		box:SetAllPoints(field)
		box:SetFrameLevel(field:GetFrameLevel() + 2)
	end
	local function Tabs()
		local docked = FCFDock_GetChatFrames(dock)
		local open = FCFDock_GetSelectedWindow(dock)
		unread[open or false] = nil
		for i = 1, math.max(#docked, #tabs) do
			local tab, frame = Tab(i), docked[i]
			for _, piece in ipairs({ tab, tab.text, tab.line, tab.dot }) do
				piece:SetShown(frame ~= nil)
			end
			if frame then
				PlaceBox(frame.editBox)
				tab.theirs = _G[frame:GetName() .. "Tab"]
				tab.theirs:EnableMouse(false)
				tab.text:SetText(tab.theirs:GetFontString():GetText())
				Style.Colour(tab.text, frame == open and "mark" or "chatQuiet")
				tab.line:SetShown(frame == open)
				tab.dot:SetShown(unread[frame] or false)
			end
		end
		local view = views[open]
		if view then
			view:Draw()
		end
	end
	dock:SetAlpha(0)
	if dock.overflowButton then
		dock.overflowButton:EnableMouse(false)
	end

	tabFont = CreateFont(UI.name .. "TabFont")
	tabFont:SetFont(Look.font.label.file, Look.font.label.size, "")
	tabFont:SetShadowOffset(1, -1)
	tabFont:SetShadowColor(0, 0, 0, 1)

	local setPoint, clear = chat.SetPointBase or chat.SetPoint, chat.ClearAllPointsBase or chat.ClearAllPoints
	local placing = false
	local function Place()
		if placing then
			return
		end
		placing = true
		clear(chat)
		local size = Size() -- these distances are in the window's own units
		setPoint(chat, "TOPLEFT", panel, "TOPLEFT", pad * size, -(pad + W.tabRow) * size)
		setPoint(chat, "BOTTOMRIGHT", panel, "BOTTOMRIGHT", -pad * size, pad * size)
		placing = false
	end

	local function Typing(on)
		return function()
			typing = on
			quietAt = GetTime() + Look.chatQuiet
			FadeChat(field, on and 1 or 0)
		end
	end
	for i = 1, Constants.ChatFrameConstants.MaxChatWindows do
		local frame = _G["ChatFrame" .. i]
		local name = frame:GetName()
		for _, piece in ipairs(CHAT_FRAME_TEXTURES) do
			Clear(_G[name .. piece])
		end
		frame:SetClampedToScreen(false)
		Parts.PutAway(frame.buttonFrame)
		Parts.PutAway(frame.ScrollBar)
		Parts.PutAway(frame.ScrollToBottomButton)
		DressTab(_G[name .. "Tab"])
		DressField(frame.editBox)
		-- The combat log has columns and filters of its own and stays as the game draws it.
		if not IsCombatLog(frame) then
			views[frame] = NewView(frame, Scrolled)
			hooksecurefunc(frame, "AddMessage", function()
				if frame.isDocked and frame ~= FCFDock_GetSelectedWindow(dock) and not unread[frame] then
					unread[frame] = true
					Tabs()
				end
			end)
		end
		frame.editBox:HookScript("OnEditFocusGained", Typing(true))
		frame.editBox:HookScript("OnEditFocusGained", Channel)
		frame.editBox:HookScript("OnEditFocusLost", Typing(false))
	end
	hooksecurefunc("FCFTab_UpdateColors", PaintTab)
	hooksecurefunc("FCFDock_UpdateTabs", Tabs)
	hooksecurefunc("FCF_SetWindowName", Tabs)
	Parts.PutAway(QuickJoinToastButton)

	-- The game puts its chat window back whenever its own layout is read again.
	for _, method in ipairs({ "ApplySystemAnchor", "UpdateSystemSettingWidth", "UpdateSystemSettingHeight" }) do
		if chat[method] then
			hooksecurefunc(chat, method, Place)
		end
	end

	function part:Update()
		self:Size(self:Get("width"), self:Get("height") + W.fieldGap + W.field)
		panel:SetShown(self:Get("panel"))
		-- The game can write the time in front of the words; ours stands beside them.
		if self:Get("time") and GetCVar("showTimestamps") ~= "none" then
			SetCVar("showTimestamps", "none")
		end
		Place()
		for _, view in pairs(views) do
			view.frame:SetScale(Size())
		end
		Tabs()
	end

	-- The words lose their outline once the panel is whole, and have it back before it fades: black on almost black, nobody sees it.
	local function Awake(on)
		awake = on
		for _, view in pairs(views) do
			for _, row in ipairs(view.rows) do
				view:Dress(row)
			end
		end
	end
	local shown
	C_Timer.NewTicker(0.1, function()
		local over = holder:IsMouseOver()
		if over or typing then
			quietAt = GetTime() + Look.chatQuiet
		end
		local now = UI.editing or GetTime() < quietAt or not Settings.Get("hud", "chatFade")
		if now ~= shown then
			shown = now
			if not now then
				Awake(false)
			end
			FadeChat(panel, now and 1 or 0, now and function() Awake(part:Get("panel")) end)
			FadeChat(top, now and 1 or 0)
		end
	end)
end)
