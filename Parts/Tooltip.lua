--[[
Tooltip: the game's own tooltips, with what they say and how it is laid out left as it is. This gives them our font and
panel, shows them at one place on the screen (the bottom right corner), hides the health bar under them and writes a
player's name in the colour of their class.

A tooltip the game puts beside something, such as an item in a bag, stays there. The one for your buffs belongs to a part
of the game that addons can't reach: only its font changes.

The panel is dark in the light design too, as the game picks the colours of the words for a dark one.
]]

local _, UI = ...
local Style, Look, Parts, Units = UI.Style, UI.Look, UI.Parts, UI.Units

local FONTS = { GameTooltipHeaderText = "label", GameTooltipText = "body", GameTooltipTextSmall = "small" }
-- Other windows of the game write with these fonts as well, so a line keeps the game's size, and the tooltips are scaled
-- until that is ours.
local LINE = 12
local GROW = Look.font.body.size / LINE
-- Those that are there from the start. Others get their look when the game first sets theirs.
local TOOLTIPS = { "GameTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "ItemRefTooltip", "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2",
	"EmbeddedItemTooltip", "GameNoHeaderTooltip", "GameSmallHeaderTooltip", "BuffFrameTooltip" }
local PAD, BETWEEN = 12, 4 -- in the example of the "Edit HUD" window

UI.OnLogin(function()
	local part = Parts.New("tooltip")
	local holder = part.holder
	local skins, theirs = {}, {}

	local function Panel(parent)
		return Style.Panel(parent, nil, "hud", "hudEdge")
	end

	local function Dress(tooltip, skin)
		local on = part:IsOn()
		-- One inside another has no panel of its own, and the size of the other.
		local inside = skin.embedded or tooltip.IsEmbedded
		skin.panel:SetShown(on and not inside)
		tooltip.NineSlice:SetAlpha(on and 0 or 1)
		if tooltip.StatusBar then
			tooltip.StatusBar:SetAlpha(on and 0 or 1)
		end
		if skin.header then
			skin.header:SetShown(on)
			skin.label:SetAlpha(on and 0 or 1)
		end
		if not tooltip.IsEmbedded then
			tooltip:SetScale(on and Look.Pixel() * GROW * part:Get("scale") / 100 or 1)
		end
	end

	local function Skin(tooltip, embedded)
		if tooltip:IsForbidden() or not tooltip.NineSlice or tooltip:GetObjectType() ~= "GameTooltip" then
			return
		end
		local skin = skins[tooltip]
		if not skin then
			skin = { panel = Panel(tooltip) }
			skins[tooltip] = skin
			-- "Equipped", over the item that another is compared with.
			if tooltip.CompareHeader then
				skin.header, skin.label = Panel(tooltip.CompareHeader), tooltip.CompareHeader:GetRegions()
			end
		end
		skin.embedded = embedded
		Dress(tooltip, skin)
	end

	for _, name in ipairs(TOOLTIPS) do
		if _G[name] then
			Skin(_G[name])
		end
	end
	hooksecurefunc("SharedTooltip_SetBackdropStyle", function(tooltip, _, embedded) Skin(tooltip, embedded) end)

	-- With the corner it has on the screen, so a tall one grows away from the edge.
	hooksecurefunc("GameTooltip_SetDefaultAnchor", function(tooltip)
		if part:IsOn() and not tooltip:IsForbidden() then
			local point = part:Get("point")
			tooltip:ClearAllPoints()
			tooltip:SetPoint(point, holder, point)
		end
	end)

	TooltipDataProcessor.AddLinePostCall(Enum.TooltipDataLineType.UnitName, function(tooltip, line)
		local unit = line.unitToken
		if tooltip:IsForbidden() or not part:IsOn() or not part:Get("classColour") or UI.issecret(unit) or not unit or not UnitIsPlayer(unit) then
			return
		end
		local colour = Units.ClassColour(unit)
		if colour then
			tooltip:GetLeftLine(line.lineIndex):SetTextColor(colour:GetRGB())
		end
	end)

	local example = Panel(holder)
	local width, height = 0, PAD
	for i, words in ipairs({ "|c" .. RAID_CLASS_COLORS.WARRIOR.colorStr .. "Morrag|r", "Orgrimmar Guard", "Level 52 Orc Warrior" }) do
		local text = Style.Text(example, i == 1 and "label" or "body", "lit")
		text:SetText(words)
		text:SetPoint("TOPLEFT", PAD, -height)
		width, height = math.max(width, text:GetStringWidth()), height + text:GetStringHeight() + BETWEEN
	end
	part:Size(width + 2 * PAD, height - BETWEEN + PAD)

	function part:Update()
		example:SetShown(UI.editing or false)
		for name, font in pairs(FONTS) do
			local object, ours = _G[name], Look.font[font]
			theirs[name] = theirs[name] or { object:GetFont() }
			if self:IsOn() then
				object:SetFont(ours.file, ours.size / GROW, ours.plain)
			else
				object:SetFont(unpack(theirs[name]))
			end
		end
		for tooltip, skin in pairs(skins) do
			Dress(tooltip, skin)
		end
	end
end)
