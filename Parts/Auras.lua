--[[
Auras: rows of buffs and debuffs. What is on whom can be hidden from addons, so the game fills the icons in itself:
a "container" is told which buffs to show and how to lay them out, and each icon is built once, by Build.

	UI.Auras.New(parent, "target", { { key = "debuffs", filter = "HARMFUL", max = 16 } }, { base = 24, time = true })

With options.plate, the icons are those of the target's frame and the nameplates: close together, with the time inside.

The icons are drawn at options.base, the size the design gives, and the whole container is scaled when the player
chose another size: an icon can't be changed once the game has it.
]]

local _, UI = ...
local Style, Look, Parts, Settings = UI.Style, UI.Look, UI.Parts, UI.Settings

local Auras = {}
UI.Auras = Auras

local function DispelColours()
	local map = {}
	for name, c in pairs(Look.dispel) do
		map[name] = CreateColor(c[1], c[2], c[3])
	end
	return map
end

-- "9", "8m" or "2h": what fits in a small icon.
local short
function Auras.ShortTime()
	if not short then
		local up = Enum.NumericRuleFormatRounding.Up
		short = C_StringUtil.CreateNumericRuleFormatter()
		short:SetBreakpoints({
			{ threshold = 0, step = 1, rounding = up, format = "%d" },
			{ threshold = 60, format = "%dm", components = { { div = 60, step = 1 } } },
			{ threshold = 3570, format = "%dh", components = { { div = 3600, step = 1 } } },
		})
	end
	return short
end

-- For the new design. The edge is a black plate for a buff, and in its type's colour for a debuff.
local function BuildPlate(options, harmful)
	return function(button)
		button:SetSize(options.base, options.base)
		local edge = Style.Sliced(button, "BACKGROUND", "small", not harmful and "black" or nil)
		if harmful then
			button:AddDispelTypeTexture(edge, { showAlways = true, style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset, customDispelColorMap = DispelColours() })
		end
		local icon = button:CreateTexture(nil, "ARTWORK")
		icon:SetPoint("TOPLEFT", 2, -2)
		icon:SetPoint("BOTTOMRIGHT", -2, 2)
		Style.CropIcon(icon)
		button:SetIcon(icon)
		local count = Style.LitText(button, "number", "lit", "RIGHT")
		count:SetPoint("TOPRIGHT", -1, -1)
		button:SetApplicationCount(count)
		local time = Style.LitText(button, "number", "lit", "CENTER")
		time:SetPoint("BOTTOM", 0, 1)
		button:SetDurationText(time, { textFormatter = Auras.ShortTime() })
	end
end

-- Only here may an icon be changed: afterwards the game keeps it to itself.
local function Build(options, harmful)
	if options.plate then
		return BuildPlate(options, harmful)
	end
	return function(button)
		button:SetSize(options.base, options.base)
		-- The edge is a plate behind the icon: thin and quiet for a buff, thicker in its type's colour for a debuff.
		local edge = Style.Texture(button, "BACKGROUND", "white", not harmful and "line" or nil)
		edge:SetAllPoints(button)
		local inset = harmful and 2 or 1
		if harmful then
			button:AddDispelTypeTexture(edge, { showAlways = true, style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset, customDispelColorMap = DispelColours() })
		end
		local icon = button:CreateTexture(nil, "ARTWORK")
		icon:SetPoint("TOPLEFT", inset, -inset)
		icon:SetPoint("BOTTOMRIGHT", -inset, inset)
		Style.CropIcon(icon)
		button:SetIcon(icon)

		local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
		cooldown:SetAllPoints(icon)
		cooldown:SetReverse(true)
		cooldown:SetDrawEdge(false)
		cooldown:SetDrawBling(false)
		cooldown:SetHideCountdownNumbers(true)
		cooldown:SetSwipeColor(unpack(Look.Colour("cooldown")))
		button:SetDurationCooldown(cooldown)

		local words = CreateFrame("Frame", nil, button)
		words:SetAllPoints(button)
		words:SetFrameLevel(cooldown:GetFrameLevel() + 1)
		local count = Style.LitText(words, "number", "lit", "RIGHT")
		count:SetPoint("BOTTOMRIGHT", -1, 2)
		button:SetApplicationCount(count)
		if options.time then
			local time = Style.LitText(words, "number", "lit", "CENTER")
			time:SetPoint("TOP", button, "BOTTOM", 0, -2)
			button:SetDurationText(time)
		end
		if options.cancel then
			button:SetCancelAuraButtons("RightButtonUp")
		end

		local appear = button:CreateAnimationGroup()
		local fade = appear:CreateAnimation("Alpha")
		fade:SetFromAlpha(0)
		fade:SetToAlpha(1)
		fade:SetDuration(Look.motion.auraIn)
		fade:SetSmoothing("OUT")
		button:AddAuraShownAnimation(appear)
	end
end

local Row = {}

function Row:SetIcons(size, perRow)
	local base = self.base
	self.frame:SetScale(size / base)
	self.frame:SetFlowLayoutMaximumLineSize(perRow * base + (perRow - 1) * self.gap + 0.5)
end

function Row:Enable(key, on)
	self.frame:SetAuraGroupEnabled(key, on and true or false)
end

function Row:SetUnit(unit)
	self.frame:SetUnit(unit or "none")
end

-- The game follows the buffs of whoever the unit is, but not that "target" or "party1" is someone else now.
function Row:Again()
	self.frame:UpdateAllAuras()
end

-- Distances are given on the screen, whatever the icons' scale is.
function Row:Place(point, to, toPoint, x, y)
	local scale = self.frame:GetScale()
	self.frame:ClearAllPoints()
	self.frame:SetPoint(point, to, toPoint, x / scale, y / scale)
end

function Auras.New(parent, unit, groups, options)
	local row = Mixin({ base = options.base, gap = options.gap or Look.aura.gap }, Row)
	row.frame = CreateFrame("AuraContainer", nil, parent, "CustomAuraContainerTemplate")
	local size, gap = options.base, options.gap or Look.aura.gap
	local line = options.plate and gap or Look.aura.line + (options.time and Look.aura.time or 0)
	for i, group in ipairs(groups) do
		row.frame:AddAuraGroup(group.key, group.filter, {
			maxFrameCount = group.max,
			initializeFrame = Build(options, group.filter:find("HARMFUL") ~= nil),
			layout = { elementSpacing = gap, lineSpacing = line, groupLineSpacing = line, forceNewLine = i > 1, elementWidth = size, elementHeight = size, layoutIndex = i },
		})
	end
	if options.enchants then
		for _, slot in ipairs({ AuraContainerItemEnchantmentSlot.MainHand, AuraContainerItemEnchantmentSlot.OffHand }) do
			row.frame:AddItemEnchantment(slot, { initializeFrame = Build(options, false) })
		end
	end
	if options.from then -- the corner the first icon is in; the others go away from it
		local way = AnchorUtil.FlowDirection
		row.frame:SetFlowLayoutAnchorPoint(options.from)
		row.frame:SetFlowLayoutGrowthDirection(options.from:find("RIGHT") and way.Left or way.Right, options.from:find("BOTTOM") and way.Up or way.Down)
	end
	row.frame:SetUnit(unit)
	return row
end

-- The target's: above its name, from the portrait on. Its debuffs are nearest the name; a full row carries on upwards.
function Auras.Attach(part)
	local size, gap = Look.frame.icon, Look.frame.iconGap
	local row = Auras.New(part.frame.content, "target", { { key = "debuffs", filter = "HARMFUL", max = 18 }, { key = "mine", filter = "HARMFUL|PLAYER", max = 18 },
		{ key = "buffs", filter = "HELPFUL", max = 18 } }, { base = size, gap = gap, plate = true, from = "BOTTOMRIGHT" })
	UI.RegisterEvent("PLAYER_TARGET_CHANGED", function() row:Again() end)
	local update = part.Update
	function part:Update()
		update(self)
		local at, icon = self.frame.at, self:Get("icon")
		local scale = icon / size
		row:SetIcons(icon, math.max(1, math.floor(((at.width - at.nameX) / scale + gap) / (size + gap))))
		row:Place("BOTTOMRIGHT", self.frame.content, "TOPRIGHT", -at.nameX, -at.nameY + gap)
		local mine = self:Get("mine")
		row:Enable("debuffs", self:Get("debuffs") and not mine)
		row:Enable("mine", self:Get("debuffs") and mine)
		row:Enable("buffs", self:Get("buffs"))
	end
end

-- A party member's debuffs: beside the frame, one line.
function Auras.AttachMember(member)
	local row = Auras.New(member, member.unit, { { key = "debuffs", filter = "HARMFUL|RAID", max = 3 } }, { base = 24, gap = Look.gap })
	UI.RegisterEvent("GROUP_ROSTER_UPDATE", function() row:Again() end)
	local layout = member.Layout
	function member:Layout()
		local width, height = layout(self)
		row:SetIcons(self:Get("icon"), 3)
		row:Place("LEFT", self, "RIGHT", Look.gap, 0)
		row:Enable("debuffs", self:Get("debuffs"))
		return width, height
	end
end

--[[ Yours: rows of buffs with room kept for all of them, and one row of debuffs below that never moves. Each is there
	twice, with and without the time below the icons. ]]
UI.OnLogin(function()
	local part = Parts.New("auras")
	local BUFFS, DEBUFFS = { { key = "buffs", filter = "HELPFUL", max = 12 } }, { { key = "debuffs", filter = "HARMFUL", max = 6 } }
	local sets = {}
	for _, time in ipairs({ true, false }) do
		sets[time] = {
			buffs = Auras.New(part.holder, "player", BUFFS, { base = 40, time = time, cancel = true, enchants = true }),
			debuffs = Auras.New(part.holder, "player", DEBUFFS, { base = 40, time = time }),
		}
	end
	function part:Update()
		local size, perRow, rows, time = self:Get("icon"), self:Get("perRow"), self:Get("rows"), self:Get("time") == true
		local scale = size / 40
		local down = (40 + (time and Look.aura.time or 0) + Look.aura.line) * scale -- from one row to the next
		for timed, set in pairs(sets) do
			for key, row in pairs(set) do
				row:SetIcons(size, perRow)
				row.frame:SetAuraGroupMaxFrameCount(key, key == "buffs" and perRow * rows or perRow)
				row:Enable(key, self:Get(key))
				row.frame:SetShown(timed == time and self:IsOn())
			end
			set.buffs:Place("TOPLEFT", self.holder, "TOPLEFT", 0, 0)
			set.debuffs:Place("TOPLEFT", self.holder, "TOPLEFT", 0, self:Get("buffs") and -rows * down or 0)
		end
		self:Size((perRow * (40 + Look.aura.gap) - Look.aura.gap) * scale, ((self:Get("buffs") and rows or 0) + (self:Get("debuffs") and 1 or 0)) * down)
	end
	Parts.PutAway(BuffFrame)
	Parts.PutAway(DebuffFrame)
end)
