--[[
What the HUD needs of the game that The Pod's stand-in (game.lua) doesn't have. It is added to that one before an addon is
loaded: dofile("tools/test/more.lua")(game). Like there, a hidden value raises an error when something is done with it.
]]

return function(game)
	local hide, open = game.hide, game.open
	local function noop() end

	-- A screen of 3440 x 1440 with the game's own size for its interface.
	game.width, game.height = 1200 * 3440 / 1440, 1200
	function GetPhysicalScreenSize() return 3440, 1440 end

	-- Methods for objects of every kind that has them.
	local kinds = {}
	for _, kind in ipairs({ "Frame", "Button", "EditBox", "StatusBar", "Cooldown", "Minimap", "Texture", "FontString" }) do
		kinds[kind] = getmetatable(game.new(kind)).__index
	end
	local function method(name, fn, ...)
		for _, kind in ipairs({ ... }) do
			rawset(kinds[kind], name, fn)
		end
	end
	local function every(name, fn) method(name, fn, "Frame", "Button", "EditBox", "StatusBar", "Cooldown", "Minimap", "Texture", "FontString") end

	every("SetAlpha", function(self, alpha)
		alpha = open(alpha)
		assert(type(alpha) == "number" and alpha >= 0 and alpha <= 1.0001, "not an alpha: " .. tostring(alpha))
		self._.alpha = alpha
	end)
	method("SetShadowColor", function(self, r, g, b, alpha) self._.shadow = alpha > 0 end, "FontString")
	method("SetBlendMode", function(self, mode) self._.blend = mode end, "Texture")
	method("SetDesaturated", function(self, on) self._.grey = on end, "Texture")
	method("SetVertexOffset", function(self, corner, x, y)
		self._.offsets = self._.offsets or {}
		self._.offsets[corner] = { x, y }
	end, "Texture")
	method("AddMaskTexture", function(self, mask)
		self._.masks = self._.masks or {}
		table.insert(self._.masks, mask)
	end, "Texture")
	method("RemoveMaskTexture", function(self) self._.masks = nil end, "Texture")
	method("SetGradient", function(self, way, low, high)
		assert(way == "VERTICAL")
		self._.gradient = { { low:GetRGB() }, { high:GetRGB() } }
	end, "Texture")
	method("SetOrientation", function(self, way) self._.upright = way == "VERTICAL" end, "StatusBar")
	method("SetReverseFill", function(self, on) self._.reverse = on end, "StatusBar")
	method("SetCountdownFormatter", function(self, formatter) assert(formatter.points) end, "Cooldown")
	method("SetSwipeColor", function(self, ...) self._.tint = { ... } end, "Cooldown")

	-- A bar can fill from its right, and up or down.
	local rect = game.rect
	local function reversed(o, depth)
		local bar = o ~= UIParent and o._.fillOf
		if bar and bar._.upright then
			local x, y, w, h = reversed(bar, depth)
			local share = bar:Share()
			return x, bar._.reverse and y + h * (1 - share) or y, w, h * share
		elseif bar and bar._.reverse then
			local x, y, w, h = reversed(bar, depth)
			local share = bar:Share()
			return x + w * (1 - share), y, w * share, h
		end
		return rect(o, depth)
	end
	-- Every function there shares the one variable, but rect itself must go on by the new one too.
	for _, fn in ipairs({ rect, kinds.Frame.GetWidth }) do
		for i = 1, 20 do
			if debug.getupvalue(fn, i) == "rect" then
				debug.setupvalue(fn, i, reversed)
			end
		end
	end
	game.rect = reversed

	-- Curves, sums and times -------------------------------------------------------------------------------------------

	Enum.LuaCurveType.Step = 1
	Enum.UnitIncomingHealClampMode, Enum.UnitDamageAbsorbClampMode = { MissingHealth = 1 }, { MissingHealth = 1 }
	Enum.NumericRuleFormatRounding = { Nearest = 0, Up = 1, Down = 2 }
	Enum.TooltipDataLineType = { UnitName = 2, QuestObjective = 8 }
	AnchorUtil = { FlowDirection = { Left = 1, Right = 2, Up = 3, Down = 4 } }
	C_CurveUtil.CreateCurve = function()
		return { points = {}, SetType = noop, AddPoint = function(self, x, y) table.insert(self.points, { x, y }) end, Evaluate = function(self, x)
			for i = 2, #self.points do
				local a, b = self.points[i - 1], self.points[i]
				if x <= b[1] then
					return hide(a[2] + (b[2] - a[2]) * (x - a[1]) / (b[1] - a[1]))
				end
			end
		end }
	end
	local percent = UnitPowerPercent
	function UnitPowerPercent(id, kind, unmodified, curve)
		if not curve or curve == CurveConstants.ScaleTo100 then
			return percent(id)
		end
		local unit = game.units[id]
		return curve:Evaluate((unit.power or 0) / unit.powerMax)
	end
	function GetComboPoints() local points = game.combo or 0; return game.secret and hide(points) or points end
	function UnitGUID(id)
		local guid = id == "player" and "Player-1" or game.units[id] and game.units[id].guid or "Creature-1"
		return game.secret and id ~= "player" and hide(guid) or guid
	end
	-- A hunter's pet, from 1 (unhappy) to 3 (happy); other pets have no mood.
	function HasPetUI() return game.units.pet ~= nil, game.units.pet ~= nil and game.units.pet.mood ~= nil end
	C_PetInfo = { GetPetHappiness = function() if game.units.pet and game.units.pet.mood then return game.units.pet.mood, 100, 0 end end }
	function CreateUnitHealPredictionCalculator()
		return { SetIncomingHealClampMode = noop, SetDamageAbsorbClampMode = noop, GetIncomingHeals = function(self) return hide(self.heal) end, GetDamageAbsorbs = function(self) return hide(self.shield) end }
	end
	function UnitGetDetailedHealPrediction(id, _, sum)
		local unit = game.units[id]
		local missing = unit.max - unit.health
		sum.heal, sum.shield = math.min(unit.heal or 0, missing), math.min(unit.shield or 0, missing)
	end
	C_StringUtil = { CreateNumericRuleFormatter = function() return { SetBreakpoints = function(self, points) self.points = points end } end }
	C_DurationUtil = { CreateDurationTextBinding = function()
		return { SetFormatter = noop, SetFontString = function(self, text) self.text = text end, SetDuration = function(self, duration) self.duration = assert(duration, "bad argument #1 to 'SetDuration'") end,
			SetEnabled = function(self, on) self.text:SetText(on and self.duration.text or "") end }
	end }

	-- The game's container of buffs, once more: with all of the filters, and from any corner. ------------------------------

	local function passes(aura, filter)
		return (not filter:find("CROWD_CONTROL") or (aura.control or false) == not filter:find("!CROWD", 1, true)) and (not filter:find("PLAYER") or not aura.others)
	end
	function game.aura(frame)
		frame.groups, frame.order2, frame.perLine, frame.left, frame.up = {}, {}, 300, false, false
		local function build(group)
			local button = CreateFrame("Button", nil, frame)
			for _, name in ipairs({ "SetIcon", "SetDurationCooldown", "SetApplicationCount", "SetDurationText" }) do
				button[name] = function(self, piece) assert(piece); self[name .. "Piece"] = piece end
			end
			button.AddDispelTypeTexture = function(self, texture, how) assert(how.style and how.customDispelColorMap); self.edge, self.map = texture, how.customDispelColorMap end
			button.SetCancelAuraButtons, button.AddAuraShownAnimation = noop, function(_, animation) assert(animation) end
			group.options.initializeFrame(button)
			return button
		end
		local function lay()
			local across, down, x, y, high = 0, 0, 0, 0, 0
			for _, key in ipairs(frame.order2) do
				local group = frame.groups[key]
				for _, button in ipairs(group.buttons) do
					button:Hide()
				end
				local unit, layout, count = game.units[frame.unit], group.options.layout, 0
				if layout.forceNewLine and x > 0 then
					x, y = 0, y + high + layout.groupLineSpacing
				end
				for _, aura in ipairs(group.on and unit and unit[group.filter:find("HARMFUL") and "debuffs" or "buffs"] or {}) do
					if passes(aura, group.filter) and count < group.options.maxFrameCount then
						count = count + 1
						local button = group.buttons[count] or build(group)
						group.buttons[count] = button
						if x > 0 and x + layout.elementWidth > frame.perLine then
							x, y = 0, y + layout.elementHeight + layout.lineSpacing
						end
						button:ClearAllPoints()
						button:SetPoint((frame.up and "BOTTOM" or "TOP") .. (frame.left and "RIGHT" or "LEFT"), frame.left and -x or x, frame.up and y or -y)
						button.SetIconPiece:SetTexture("Interface\\Icons\\" .. (aura.icon or "Any"))
						button.SetApplicationCountPiece:SetText(aura.count)
						if button.SetDurationTextPiece then
							button.SetDurationTextPiece:SetText(aura.time)
						end
						if button.edge then
							button.edge._.tint = { button.map[aura.kind or "None"]:GetRGB() }
						end
						button:Show()
						across, down = math.max(across, x + layout.elementWidth), y + layout.elementHeight
						x, high = x + layout.elementWidth + layout.elementSpacing, layout.elementHeight
					end
				end
			end
			frame:SetSize(across, down)
		end
		frame.UpdateAllAuras = lay
		frame:HookScript("OnShow", lay)
		function frame:AddAuraGroup(key, filter, options)
			for word in filter:gmatch("[^|]+") do
				assert(("HELPFUL HARMFUL PLAYER RAID CROWD_CONTROL"):find(word:gsub("^!", ""), 1, true), "no such filter: " .. word)
			end
			assert(options.maxFrameCount and options.initializeFrame and options.layout.elementWidth)
			self.groups[key] = { filter = filter, options = options, buttons = {}, on = true }
			table.insert(self.order2, key)
		end
		function frame:AddItemEnchantment(slot, options) assert(slot and options.initializeFrame) end
		function frame:SetItemEnchantmentLayout(layout) assert(layout.elementWidth and layout.elementSpacing) end
		function frame:SetUnit(unit) assert(type(unit) == "string"); if unit ~= self.unit then self.unit = unit; lay() end end
		function frame:SetAuraGroupEnabled(key, on) assert(self.groups[key], key); self.groups[key].on = on; lay() end
		function frame:SetAuraGroupMaxFrameCount(key, count) self.groups[key].options.maxFrameCount = count; lay() end
		function frame:SetFlowLayoutMaximumLineSize(length) self.perLine = length; lay() end
		function frame:SetFlowLayoutAnchorPoint(point) assert(point:find("LEFT") or point:find("RIGHT")) end
		function frame:SetFlowLayoutGrowthDirection(across, down)
			self.left, self.up = across == AnchorUtil.FlowDirection.Left, down == AnchorUtil.FlowDirection.Up
			lay()
		end
	end

	function tContains(list, item) for _, one in pairs(list) do if one == item then return true end end return false end

	-- Places, groups and quests ----------------------------------------------------------------------------------------

	function GetZonePVPInfo() return "friendly" end
	C_PvP = { GetZonePVPInfo = function() return game.land or "friendly" end }
	function GetInstanceInfo() if game.dungeon then return game.dungeon[1], "party", 1, "", game.dungeon[2] end return "Kalimdor", "none", 0, "", 0 end
	function UnitPosition(id) local unit = game.units[id]; if unit and unit.at and not game.dungeon then return unit.at[1], unit.at[2], 0, 1 end end
	C_Minimap = { GetViewRadius = function() return 200 end }
	function GetPlayerFacing() return 1 end
	game.cvars = { showTimestamps = "%H:%M ", enableFloatingCombatText = "1", floatingCombatTextCombatDamage_v2 = "0", floatingCombatTextDodgeParryMiss_v2 = "1", floatingCombatTextFloatMode_v2 = "1" }
	function GetCVar(name) return game.cvars[name] end
	function SetCVar(name, value) game.cvars[name] = value end
	function GetCVarBool(name) return game.cvars[name] == "1" end
	local function members() local count = 0; while game.units["party" .. count + 1] do count = count + 1 end return count end
	function IsInRaid() return false end
	function IsInGroup() return members() > 0 end
	function GetNumGroupMembers() return members() > 0 and members() + 1 or 0 end
	-- { xp = , done = , ready = , header = }: done and ready are two ways the game says that one is finished.
	game.quests = {}
	function GetQuestLogRewardXP(id) return game.quests[id].xp end
	C_QuestLog = { GetNumQuestLogEntries = function() return #game.quests end,
		GetInfo = function(i) return { questID = game.quests[i].header and 0 or i, isHeader = game.quests[i].header or false,
			isHidden = game.quests[i].hidden or false, isTask = game.quests[i].task or false, isInternalOnly = game.quests[i].internal or false } end,
		IsComplete = function(id) return game.quests[id].done or false end, ReadyForTurnIn = function(id) return game.quests[id].ready end,
		UnitIsRelatedToActiveQuest = function(id) return game.units[id].quest ~= nil end }
	local tip = C_TooltipInfo.GetUnit
	C_TooltipInfo.GetUnit = function(id)
		local data = tip(id)
		if game.units[id].quest then
			table.insert(data.lines, { type = Enum.TooltipDataLineType.QuestObjective, leftText = game.units[id].quest, completed = false })
		end
		return data
	end
	local reaction = UnitReaction
	function UnitReaction(a, b) return game.units[a].neutral and 4 or reaction(a, b) end
	local shows = SetPortraitTexture
	function SetPortraitTexture(texture, id) shows(texture, id); texture:SetTexture("Interface\\Portraits\\" .. (id == "player" and "player" or "target")) end

	-- Totems, and what is on the edge of the map ----------------------------------------------------------------------------

	-- Without a totem there the game may answer nothing at all, as it does for most classes.
	game.totems = {}
	game.flyout = { { id = 1 }, { id = 2, count = 5 }, { id = 3, noPower = true }, { id = 4 } }
	function GetTotemInfo(slot) if game.totems[slot] then return hide(true) end end
	function GetTotemDuration(slot) return game.totems[slot] and { text = game.totems[slot] } end
	function MultiCastSummonSpellButton_Update() end
	function MultiCastRecallSpellButton_Update() end

	-- The game's own frames --------------------------------------------------------------------------------------------------

	-- Its tooltips: a box around lines of words, ten away from its edges, with a health bar below. A change of a font shows in them.
	local lines, calls = {}, {}
	local font = getmetatable(CreateFont("GameTooltipHeaderText")).__index
	rawset(font, "GetFont", function(self) return self._.file, self._.size, self._.flags end)
	rawset(font, "SetFont", function(self, file, size, flags)
		self._.file, self._.size, self._.flags = file:match("[^\\]+$"), size, flags
		for _, line in ipairs(lines) do
			if line.font == self then
				line._.file, line._.size, line._.flags = self._.file, self._.size, self._.flags
			end
		end
	end)
	CreateFont("GameTooltipText")
	CreateFont("GameTooltipTextSmall")
	GameTooltipHeaderText:SetFont("Fonts\\FRIZQT__.TTF", 14, "")
	GameTooltipText:SetFont("Fonts\\FRIZQT__.TTF", 12, "")
	GameTooltipTextSmall:SetFont("Fonts\\FRIZQT__.TTF", 10, "")
	TooltipDataProcessor = { AddLinePostCall = function(kind, call) calls[kind] = call end }

	function SharedTooltip_SetBackdropStyle(tip, _, embedded) tip.NineSlice:SetShown(not (embedded or tip.IsEmbedded)) end
	local container = CreateFrame("Frame", "GameTooltipDefaultContainer", UIParent)
	container:SetSize(250, 150)
	container:SetPoint("BOTTOMRIGHT", -9, 85)
	function GameTooltip_SetDefaultAnchor(tip)
		tip:ClearAllPoints()
		tip:SetPoint("BOTTOMRIGHT", container)
	end

	local tips = getmetatable(GameTooltip).__index
	rawset(tips, "IsForbidden", function(self) return self._.forbidden or false end)
	rawset(tips, "GetObjectType", function() return "GameTooltip" end)
	rawset(tips, "GetLeftLine", function(self, i) return self.lines[i] end)
	-- What the game does to show one: { words, r, g, b, kind = , unitToken = } for each line.
	local function Say(self, list)
		for _, line in ipairs(self.lines) do
			line:SetText("")
		end
		local width, height = 0, 10
		for i, data in ipairs(list) do
			local line = self.lines[i]
			if not line then
				line = self:CreateFontString(nil, "ARTWORK")
				line.font = i == 1 and GameTooltipHeaderText or GameTooltipText
				line._.file, line._.size, line._.flags = line.font:GetFont()
				self.lines[i] = line
				table.insert(lines, line)
			end
			line:SetText(data[1])
			line:SetTextColor(data[2] or 1, data[3] or 1, data[4] or 1)
			line:ClearAllPoints()
			line:SetPoint("TOPLEFT", 10, -height)
			width, height = math.max(width, line:GetStringWidth()), height + line:GetStringHeight() + 2
			data.lineIndex = i
			if calls[data.kind] then
				calls[data.kind](self, data)
			end
		end
		self:SetSize(width + 20, height + 8)
		self:Show()
	end
	function game.tooltip(name)
		local tip = _G[name] or game.new("GameTooltip", UIParent, name)
		tip._.shown, tip._.strata, tip.lines, tip.Say = false, "TOOLTIP", {}, Say
		tip.NineSlice, tip.StatusBar = CreateFrame("Frame", nil, tip), CreateFrame("StatusBar", nil, tip)
		tip.NineSlice:SetAllPoints()
		local box = tip.NineSlice:CreateTexture(nil, "BACKGROUND")
		box:SetAllPoints()
		box:SetTexture("Interface\\Buttons\\WHITE8X8")
		box:SetVertexColor(0.4, 0, 0)
		tip.StatusBar:SetPoint("TOPLEFT", tip, "BOTTOMLEFT", 2, -1)
		tip.StatusBar:SetPoint("TOPRIGHT", tip, "BOTTOMRIGHT", -2, -1)
		tip.StatusBar:SetHeight(8)
		return tip
	end
	game.tooltip("GameTooltip")
	local compared = game.tooltip("ShoppingTooltip1")
	compared.CompareHeader = CreateFrame("Frame", nil, compared)
	compared.CompareHeader.art = compared.CompareHeader:CreateTexture(nil, "BACKGROUND")
	compared.CompareHeader.GetRegions = function(self) return self.art end
	GameTooltip.SetUnit = noop
	RAID_CLASS_COLORS = {}
	for class, code in pairs({ WARRIOR = "c69b6d", PRIEST = "ffffff", MAGE = "3fc7eb", SHAMAN = "0070dd", ROGUE = "fff468", HUNTER = "aad372" }) do
		RAID_CLASS_COLORS[class] = { colorStr = "ff" .. code }
	end
	ChatTypeInfo = {}
	for i, name in ipairs({ "SYSTEM", "SAY", "PARTY", "GUILD", "WHISPER", "YELL", "EMOTE", "LOOT", "MONSTER_SAY", "CHANNEL1", "CHANNEL2" }) do
		ChatTypeInfo[name] = { id = i, r = 1, g = 1, b = 1 }
	end

	function date() return game.clock or "20:04" end

	-- A window of the chat keeps its messages and says when it draws them again: a moment after something changed.
	local function scrolling(chat)
		local list, back, dirty, told = {}, 0, false, {}
		chat.FontStringContainer, chat.ScrollBar, chat.ScrollToBottomButton = CreateFrame("Frame", nil, chat), CreateFrame("Frame", nil, chat), CreateFrame("Button", nil, chat)
		function chat:AddMessage(text, r, g, b, ...)
			table.insert(list, { text, r or 1, g or 1, b or 1, ... })
			back = back > 0 and back + 1 or 0
			dirty = true
		end
		function chat:GetNumMessages() return #list end
		function chat:GetMessageInfo(i) return unpack(list[i]) end
		function chat:GetScrollOffset() return back end
		function chat:SetScrollOffset(offset) back, dirty = math.max(0, math.min(offset, #list - 1)), true end
		function chat:ScrollToBottom() self:SetScrollOffset(0) end
		function chat:AddOnDisplayRefreshedCallback(fn) table.insert(told, fn) end
		chat:HookScript("OnUpdate", function()
			if dirty then
				dirty = false
				for _, fn in ipairs(told) do
					fn(chat)
				end
			end
		end)
	end

	local build = game.build
	function game.build()
		build()
		game.new("Button", MicroMenuContainer, "QueueStatusButton"):SetSize(45, 45)
		QueueStatusButton._.shown = game.queued or false
		QueueStatusButton.UpdateDefaultAnchor = noop
		ActionButtonSpellAlertManager = { ShowAlert = noop, HideAlert = noop }
		for _, bar in ipairs({ "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "PetActionBar", "StanceBar" }) do
			for i, button in ipairs(_G[bar].actionButtons) do
				button.icon:SetTexture("Interface\\Icons\\" .. i * 7 + #bar)
			end
		end
		for _, button in ipairs(PetActionBar.actionButtons) do
			button.AutoCastOverlay = CreateFrame("Frame", nil, button)
			button.AutoCastOverlay.ShowAutoCastEnabled = noop
			button.icon._.shown = true
		end

		local function piece(kind, name, parent)
			local button = CreateFrame(kind, name, parent, "SecureActionButtonTemplate")
			button:SetSize(30, 30)
			for _, texture in ipairs({ "icon", "NormalTexture", "PushedTexture", "HighlightTexture", "CheckedTexture", "background", "overlayTex" }) do
				button[texture] = button:CreateTexture()
				button[texture]._.shown = texture == "icon"
			end
			button.HighlightTexture._.layer = "HIGHLIGHT"
			button.icon:SetTexture("Interface\\Icons\\3")
			button.HotKey, button.cooldown = button:CreateFontString(), CreateFrame("Cooldown", nil, button)
			return button
		end
		local bar = CreateFrame("Frame", "MultiCastActionBarFrame", UIParent)
		bar._.shown = false
		piece("Button", "MultiCastSummonSpellButton", bar)
		piece("Button", "MultiCastRecallSpellButton", bar)
		for i = 1, 4 do
			piece("Button", "MultiCastSlotButton" .. i, bar).GetID = function() return i end
		end
		for i = 1, 12 do
			local button = piece("Button", "MultiCastActionButton" .. i, bar)
			button._.shown = i <= 4
		end

		-- A slot with a flyout opens the one there is; it makes its buttons when it needs them. ------------------------------

		local function picture(owner, name)
			owner[name] = owner:CreateTexture()
			owner[name]._.shown = name == "icon"
			return owner[name]
		end
		for _, name in ipairs({ "MainActionBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7" }) do
			for _, slot in ipairs(_G[name].actionButtons) do
				picture(slot, "Arrow")
				picture(slot, "BorderShadow")
				slot.UpdateArrowShown, slot.UpdateArrowPosition = noop, noop
				function slot:HasPopup() return self.popup ~= nil end
				function slot:IsPopupOpen() return self.popup and self.popup.flyoutButton == self or false end
				function slot:GetPopupDirection() return self.way or "DOWN" end
				local set = slot.SetAttribute
				function slot:SetAttribute(key, value)
					set(self, key, value)
					if key == "flyoutDirection" then
						self.way = value
						self:UpdateArrowPosition()
					end
				end
				-- What a click does.
				function slot:TogglePopup()
					if self:IsPopupOpen() then
						SpellFlyout._.shown = false -- with the game's own rights, so in a fight too
						SpellFlyout._.scripts.OnHide(SpellFlyout)
						SpellFlyout.flyoutButton = nil
					else
						SpellFlyout:AttachToButton(self)
					end
					self:UpdateArrowPosition()
				end
			end
		end
		local flyout = CreateFrame("Frame", "SpellFlyout", UIParent, "SecureFrameTemplate")
		flyout._.shown, flyout.buttons, flyout.Background = false, {}, CreateFrame("Frame", nil, flyout)
		flyout:SetFrameStrata("DIALOG")
		flyout.Background:SetAllPoints()
		for _, name in ipairs({ "Start", "End", "HorizontalMiddle", "VerticalMiddle" }) do
			picture(flyout.Background, name):SetTexture("Interface\\Blizzard")
		end
		local PLACE = { UP = { "BOTTOM", "TOP", 0, 1 }, DOWN = { "TOP", "BOTTOM", 0, -1 }, LEFT = { "RIGHT", "LEFT", -1, 0 }, RIGHT = { "LEFT", "RIGHT", 1, 0 } }
		-- The game does this with its own rights, so in a fight too.
		function flyout:AttachToButton(slot)
			local fighting, place, before = game.fighting, PLACE[slot:GetPopupDirection()], nil
			game.fighting = false
			self:SetParent(slot)
			self:ClearAllPoints()
			self:SetPoint(place[1], slot, place[2], -3 * place[3], -3 * place[4])
			for i, spell in ipairs(game.flyout) do
				local button = self.buttons[i]
				if not button then
					button = CreateFrame("Button", "SpellFlyoutPopupButton" .. i, self, "SecureActionButtonTemplate")
					button:SetSize(30, 30)
					for _, name in ipairs({ "icon", "NormalTexture", "PushedTexture", "HighlightTexture", "CheckedTexture", "Border", "BorderShadow", "NewActionTexture", "SpellHighlightTexture", "Flash" }) do
						picture(button, name)
					end
					button.HighlightTexture._.layer = "HIGHLIGHT"
					button.IconMask = button:CreateMaskTexture()
					button.HotKey, button.Name, button.Count = button:CreateFontString(), button:CreateFontString(), button:CreateFontString()
					button.cooldown, button.UpdateUsable = CreateFrame("Cooldown", nil, button), noop
					self.buttons[i] = button
				end
				button.spellID, button.isActionBar = spell.id, true
				button.icon:SetTexture("Interface\\Icons\\" .. spell.id)
				button.Count:SetText(spell.count or "")
				button:ClearAllPoints()
				button:SetPoint(place[1], before or self, before and place[2] or place[1], (before and 4 or 9) * place[3], (before and 4 or 9) * place[4])
				before = button
			end
			local long = #game.flyout * 34 + 4
			self:SetSize(place[3] ~= 0 and long or 38, place[4] ~= 0 and long or 38)
			self.flyoutButton = slot
			self:Show()
			game.fighting = fighting
		end
		C_Spell = { IsSpellUsable = function(id)
			for _, spell in ipairs(game.flyout) do
				if spell.id == id then
					return not spell.noPower, spell.noPower or false
				end
			end
		end }

		local errors = CreateFrame("Frame", "UIErrorsFrame", UIParent)
		errors:RegisterEvent("UI_ERROR_MESSAGE")
		errors:RegisterEvent("UI_INFO_MESSAGE")
		errors:SetScript("OnEvent", function(_, event) game.told = event end)
		CreateFrame("Frame", "CombatText", UIParent)

		-- The totem bar's own, older flyout.
		local totems = CreateFrame("Frame", "MultiCastFlyoutFrame", bar)
		totems._.shown, totems.buttons = false, {}
		picture(totems, "top")
		picture(totems, "middle")
		for name, parent in pairs({ MultiCastFlyoutFrameCloseButton = totems, MultiCastFlyoutFrameOpenButton = bar }) do
			local button = CreateFrame("Button", name, parent)
			button:SetSize(28, 18)
			local normal, light = button:CreateTexture(), button:CreateTexture(nil, "HIGHLIGHT")
			function button:GetNormalTexture() return normal end
			function button:GetHighlightTexture() return light end
		end
		MultiCastFlyoutFrameCloseButton:SetPoint("TOP")
		MultiCastFlyoutFrameOpenButton._.shown = false
		function MultiCastFlyoutFrame_ToggleFlyout(self, _, slot)
			for i = 1, 4 do
				local button = self.buttons[i] or CreateFrame("Button", "MultiCastFlyoutButton" .. i, self)
				self.buttons[i] = button
				button:SetSize(24, 24)
				button:SetPoint("BOTTOM", 0, 4 + (i - 1) * 26)
				button.spellId = i == 1 and 0 or i
				if not button.icon then
					picture(button, "icon"):SetTexture("Interface\\Icons\\" .. i)
					local light = button:CreateTexture(nil, "HIGHLIGHT")
					function button:GetHighlightTexture() return light end
				end
			end
			self:SetSize(32, 4 + 4 * 26 + 18)
			self:SetPoint("BOTTOM", slot, "TOP")
			self:Show()
		end

		-- The box to type in colours itself for the channel.
		for i = 1, Constants.ChatFrameConstants.MaxChatWindows do
			local box = _G["ChatFrame" .. i .. "EditBox"]
			for _, key in ipairs({ "header", "headerSuffix", "languageHeader", "NewcomerHint", "prompt" }) do
				box[key] = box:CreateFontString()
				box[key]:SetPoint("LEFT", 15, 0)
			end
			box.header:SetText("Say: ")
			function box:GetChatType() return self.channel or "SAY" end
			function box:UpdateHeader() self:SetTextColor(0.5, 0.5, 0.5) end
		end

		GENERAL_CHAT_DOCK = CreateFrame("Frame", "GeneralDockManager", UIParent)
		GENERAL_CHAT_DOCK.overflowButton = CreateFrame("Button", nil, GENERAL_CHAT_DOCK)
		GENERAL_CHAT_DOCK.selected, GENERAL_CHAT_DOCK.windows = ChatFrame1, { ChatFrame1, ChatFrame2, ChatFrame3 }
		for i, name in ipairs({ "General", "Combat log", "Whispers" }) do
			_G["ChatFrame" .. i].isDocked = true
			_G["ChatFrame" .. i .. "Tab"]:GetFontString():SetText(name)
			_G["ChatFrame" .. i .. "Tab"]:SetParent(GENERAL_CHAT_DOCK)
		end
		for i = 1, Constants.ChatFrameConstants.MaxChatWindows do
			scrolling(_G["ChatFrame" .. i])
		end
		function FCFDock_GetChatFrames(dock) return dock.windows end
		function FCFDock_GetSelectedWindow(dock) return dock.selected end
		function FCFDock_UpdateTabs() end
		function FCF_SetWindowName() end
		function IsCombatLog(frame) return frame == ChatFrame2 end
		function FCF_Tab_OnClick(tab)
			GENERAL_CHAT_DOCK.selected:Hide()
			GENERAL_CHAT_DOCK.selected = _G["ChatFrame" .. tab:GetID()]
			GENERAL_CHAT_DOCK.selected:Show()
			FCFDock_UpdateTabs(GENERAL_CHAT_DOCK, true)
		end
	end
end
