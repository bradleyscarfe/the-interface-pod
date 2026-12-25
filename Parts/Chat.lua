--[[
Chat: the game's chat window on our background. The words, tabs and typing are the game's own. The background and
tabs show for new words, for the mouse and while typing, and fade when it has been quiet for a while.
]]

local _, UI = ...
local Style, Look, Anim, Parts, Settings = UI.Style, UI.Look, UI.Anim, UI.Parts, UI.Settings

local TABS, FIELD = 28, 32

local function Clear(texture)
	if texture and texture.SetTexture then
		texture:SetTexture(nil)
		texture:SetAlpha(0)
	end
end

local tabFont

-- A tab is its name alone, gold with a line below when it is the open one.
local function PaintTab(tab, selected)
	if not tab.line then
		return
	end
	local text = tab:GetFontString()
	local c = Look.Colour(selected and "gold" or "litQuiet")
	text:SetTextColor(c[1], c[2], c[3])
	tab.line:SetShown(selected and true or false)
	if tab.glow then
		tab.glow:SetVertexColor(unpack(Look.Colour("danger")))
	end
end

local function DressTab(tab)
	for _, name in ipairs({ "Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight", "HighlightLeft", "HighlightMiddle", "HighlightRight" }) do
		Clear(tab[name])
	end
	tab:SetNormalFontObject(tabFont)
	local text = tab:GetFontString()
	tab.line = Style.Texture(tab, "ARTWORK", "white", "gold")
	tab.line:SetHeight(2)
	tab.line:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -3)
	tab.line:SetPoint("TOPRIGHT", text, "BOTTOMRIGHT", 0, -3)
	-- New words in a tab that isn't open: a red dot.
	if tab.glow then
		tab.glow:SetTexture(Look.picture.round)
		tab.glow:SetBlendMode("BLEND")
		tab.glow:ClearAllPoints()
		tab.glow:SetSize(8, 8)
		tab.glow:SetPoint("LEFT", text, "RIGHT", 4, 0)
	end
	PaintTab(tab, SELECTED_CHAT_FRAME and tab:GetID() == SELECTED_CHAT_FRAME:GetID())
end

local function DressField(box)
	local name = box:GetName()
	for _, piece in ipairs({ "Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight" }) do
		Clear(_G[name .. piece])
	end
	Style.Sliced(box, "BACKGROUND", "small", "control", -8)
	Style.Outline(box, box, "gold", 2)
end

UI.OnLogin(function()
	local part = Parts.New("chat")
	local holder, chat = part.holder, ChatFrame1
	local panel = part:Panel()
	local typing = false

	tabFont = CreateFont(UI.folder .. "TabFont")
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
		local pad = Look.pad
		clear(chat)
		setPoint(chat, "TOPLEFT", holder, "TOPLEFT", pad, -pad - TABS)
		setPoint(chat, "BOTTOMRIGHT", holder, "BOTTOMRIGHT", -pad, pad + (typing and FIELD + Look.gap or 0))
		placing = false
	end

	local quietAt = 0
	local function Wake()
		quietAt = GetTime() + Look.chatQuiet
	end

	for i = 1, Constants.ChatFrameConstants.MaxChatWindows do
		local frame = _G["ChatFrame" .. i]
		local name = frame:GetName()
		for _, piece in ipairs(CHAT_FRAME_TEXTURES) do
			Clear(_G[name .. piece])
		end
		frame:SetClampedToScreen(false)
		if frame.buttonFrame then
			Parts.PutAway(frame.buttonFrame)
		end
		DressTab(_G[name .. "Tab"])
		DressField(frame.editBox)
		hooksecurefunc(frame, "AddMessage", Wake)
		frame.editBox:HookScript("OnEditFocusGained", function() typing = true; Place() end)
		frame.editBox:HookScript("OnEditFocusLost", function() typing = false; Place(); Wake() end)
	end
	hooksecurefunc("FCFTab_UpdateColors", PaintTab)
	local box = chat.editBox
	box:ClearAllPoints()
	box:SetPoint("BOTTOMLEFT", holder, Look.pad, Look.pad)
	box:SetPoint("BOTTOMRIGHT", holder, -Look.pad, Look.pad)
	box:SetHeight(FIELD)
	Parts.PutAway(QuickJoinToastButton)

	-- The game puts its chat window back whenever its own layout is read again.
	for _, method in ipairs({ "ApplySystemAnchor", "UpdateSystemSettingWidth", "UpdateSystemSettingHeight" }) do
		if chat[method] then
			hooksecurefunc(chat, method, Place)
		end
	end

	function part:Update()
		self:Size(self:Get("width"), self:Get("height"))
		Place()
		Wake()
	end

	local awake
	C_Timer.NewTicker(0.2, function()
		local now = UI.editing or typing or GetTime() < quietAt or holder:IsMouseOver() or not Settings.Get("hud", "chatFade")
		if now ~= awake then
			awake = now
			Anim.Fade(panel, now and 1 or 0)
		end
	end)
end)
