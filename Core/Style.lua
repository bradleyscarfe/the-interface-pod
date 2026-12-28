--[[
Style: the pieces the HUD is drawn with. Every part is built from these, so a change to the look is made here or in
Look and shows everywhere. A colour is given by its name in Look, and follows the dark or light design by itself.

	UI.Style.Panel(frame)                       -- the background, a frame of its own: panel:SetShown(on)
	UI.Style.Text(frame, "label", "text")       -- on a panel
	UI.Style.LitText(frame, "number")           -- on a bar or straight on the game: white with a dark outline
	UI.Style.Ground(text, "quiet", panelIsOn)   -- for a text that is one or the other
	UI.Style.Bar(frame)                         -- a status bar: bar:Fill(value, max, instantly), bar:Colour("health")
	UI.Style.Colour(region, "gold")
	UI.Style.Meter(frame, { flip = true })      -- a bar of the new design, slanted and with light on its end
	UI.Style.Tray(frame)                        -- in the HUD's own colour, with round corners

A picture made with Slice or Pill is drawn at a scale of its own, and so are its offsets: give it whole corners of
another frame to stand on, not distances.
]]

local _, UI = ...
local Look = UI.Look

local Style = {}
UI.Style = Style

local coloured = {}

-- Paints a texture or a text in a named colour, and again whenever the design changes.
function Style.Colour(region, name, alpha)
	coloured[region] = { name, alpha }
	local c = Look.Colour(name)
	if region.SetTextColor then
		region:SetTextColor(c[1], c[2], c[3], alpha or c[4])
	else
		region:SetVertexColor(c[1], c[2], c[3], alpha or c[4])
	end
end

function Style.Texture(parent, layer, picture, colour, sub)
	local texture = parent:CreateTexture(nil, layer, nil, sub)
	texture:SetTexture(Look.picture[picture or "white"])
	if colour then
		Style.Colour(texture, colour)
	end
	return texture
end

-- A picture whose corners keep their size however far it is stretched.
function Style.Slice(texture)
	local size = Look.slice.size
	texture:SetTextureSliceMargins(size, size, size, size)
	texture:SetScale(Look.slice.scale)
	return texture
end

function Style.Sliced(parent, layer, picture, colour, sub)
	local texture = Style.Slice(Style.Texture(parent, layer, picture, colour, sub))
	texture:SetAllPoints(parent)
	return texture
end

-- A shape with round ends, for a given height.
function Style.Pill(parent, layer, colour, height)
	local texture = Style.Texture(parent, layer, "pill", colour)
	texture:SetTextureSliceMargins(31, 31, 31, 31)
	texture:SetScale(height / 64)
	return texture
end

-- In the panels' colours, unless others are named.
function Style.Panel(parent, around, colour, edge)
	local panel = CreateFrame("Frame", nil, parent)
	panel:SetFrameLevel(parent:GetFrameLevel())
	panel:SetAllPoints(around or parent)
	Style.Sliced(panel, "BACKGROUND", "panel", colour or "surface", -8)
	Style.Sliced(panel, "BACKGROUND", "edge", edge or "edge", -7)
	return panel
end

-- With an outline (or the shadow that a font has instead) or without; when that isn't said, it stays as it was.
function Style.Font(text, font, outlined)
	local f = Look.font[font]
	if outlined ~= nil then
		text.outlined = outlined
	end
	text.font = font
	text:SetFont(f.file, f.size, text.outlined and f.outline or f.plain)
	local shadow = text.outlined and f.shadow or false
	if shadow or text.shadow then
		text:SetShadowColor(0, 0, 0, shadow and 1 or 0)
		text:SetShadowOffset(1, -1)
	end
	text.shadow = shadow
end

function Style.Text(parent, font, colour, justify)
	local text = parent:CreateFontString(nil, "OVERLAY")
	Style.Font(text, font, false)
	text:SetWordWrap(false)
	text:SetJustifyH(justify or "LEFT")
	Style.Colour(text, colour or "text")
	return text
end

function Style.LitText(parent, font, colour, justify)
	local text = Style.Text(parent, font, colour or "lit", justify)
	Style.Font(text, font, true)
	return text
end

function Style.Ground(text, colour, panel)
	Style.Font(text, text.font, not panel)
	Style.Colour(text, panel and colour or colour == "quiet" and "litQuiet" or "lit")
end

local STEP = Enum.StatusBarInterpolation

local Bar = {}

-- Values may be hidden from addons, so they go to the game as they are: nothing here looks at them.
function Bar:Fill(value, max, instantly)
	local glide = not instantly and ThePod.HasMotion() and STEP.ExponentialEaseOut or STEP.Immediate
	self:SetMinMaxValues(0, max)
	self:SetValue(value, glide)
	local trail = self.trail
	if not trail then
		return
	end
	trail:SetMinMaxValues(0, max)
	trail.next = value
	if glide == STEP.Immediate then
		trail:SetValue(value, glide)
	elseif not trail.waiting then
		trail.waiting = true
		C_Timer.After(Look.motion.trailWait, function()
			trail.waiting = false
			trail:SetValue(trail.next, STEP.ExponentialEaseOut)
		end)
	end
end

function Bar:Colour(name)
	local c = Look.Colour(name)
	self:SetStatusBarColor(c[1], c[2], c[3], c[4])
end

-- With a trail, what was just lost stays a moment longer in a lighter colour.
function Style.Bar(parent, withTrail)
	local bar = Mixin(CreateFrame("StatusBar", nil, parent), Bar)
	bar:SetStatusBarTexture(Look.picture.bar)
	bar.empty = Style.Texture(bar, "BACKGROUND", "white", "well")
	bar.empty:SetAllPoints(bar)
	if withTrail then
		bar.trail = CreateFrame("StatusBar", nil, bar)
		bar.trail:SetAllPoints(bar)
		bar.trail:SetStatusBarTexture(Look.picture.bar)
		bar:SetFrameLevel(bar:GetFrameLevel() + 1)
		bar.trail:SetFrameLevel(bar:GetFrameLevel() - 1)
		bar.empty:SetParent(bar.trail)
		local c = Look.Colour("trail")
		bar.trail:SetStatusBarColor(c[1], c[2], c[3], c[4])
	end
	return bar
end

--[[ Meters: the bars of the player, the target, the nameplates and the casts. The game cuts and slants nothing by itself and won't
	draw a gradient in a hidden colour, so a meter is layers that hang on the end of an invisible status bar: the first
	colour, the second one fading in over it, light and shadow, and a triangle of the empty colour that cuts the end off. The
	bar's own slanted ends are masks, as on the game's health bars.

	meter = Style.Meter(frame, { flip = true, far = "thickMask", near = "thinMask" })   -- flip: it empties towards the right;
	                                                                                 -- far, near: how its two ends are cut
	                                                                                 -- spark: another picture for the light
	meter:Layout(width, height, cut)       -- cut: how far the moving end leans in; 0 is straight
	meter:Fill(value, max)                 meter:Paint(Look.meter.health)
	meter:Light(0.6)                       -- the light on its end; none on a full or an empty bar
	meter:Extra(heal, shield, max)         -- after WithExtra: healing on its way and a shield behind what is full ]]
local Meter = {}
Meter.Fill = function(self, value, max, instantly)
	self:SetMinMaxValues(0, max)
	self:SetValue(value, not instantly and ThePod.HasMotion() and STEP.ExponentialEaseOut or STEP.Immediate)
end

local function Tint(region, c)
	region:SetVertexColor(c[1], c[2], c[3], c[4])
end

-- How wide the picture of an end is on a bar of this height.
function Style.EndWidth(name, height)
	local made = Look.ends[name]
	return height * (Look.lean + 2 * made[2] / made[1])
end

function Style.End(parent, layer, name, colour, flip, sub)
	local texture = Style.Texture(parent, layer, name, colour, sub)
	if flip then
		texture:SetTexCoord(1, 0, 0, 1)
	end
	return texture
end

-- On one side of a frame, as high as it is.
function Style.PlaceEnd(texture, name, frame, side, height)
	texture:ClearAllPoints()
	texture:SetPoint("TOP" .. side, frame)
	texture:SetPoint("BOTTOM" .. side, frame)
	texture:SetWidth(Style.EndWidth(name, height))
end

function Meter:Paint(colours)
	Tint(self.base, colours.from)
	Tint(self.fade, colours.to)
	for _, region in ipairs(self.emptied) do
		Tint(region, colours.empty)
	end
end

-- One colour that is itself hidden, so it can't be mixed: the empty part has none of it.
function Meter:PaintPlain(r, g, b)
	self:Paint({ from = { 0, 0, 0, 1 }, to = { 0, 0, 0, 1 }, empty = Look.Colour("well") })
	self.base:SetVertexColor(r, g, b)
	self.fade:SetVertexColor(r, g, b)
end

-- Other colours when a hidden value says so, such as for a cast that can't be interrupted.
function Meter:PaintFrom(hidden, colours, others)
	local function either(region, key)
		region:SetVertexColorFromBoolean(hidden, CreateColor(unpack(colours[key])), CreateColor(unpack(others[key])))
	end
	either(self.base, "from")
	either(self.fade, "to")
	for _, region in ipairs(self.emptied) do
		either(region, "empty")
	end
end

-- The colours for how much health is left. The game picks them, as the value is hidden from us.
local byHealth
function Meter:PaintByHealth(unit)
	if not byHealth then
		byHealth = {}
		for _, key in ipairs({ "from", "to", "empty" }) do
			local curve = C_CurveUtil.CreateColorCurve()
			curve:SetType(Enum.LuaCurveType.Step)
			for _, point in ipairs({ { 0, "low" }, { 0.25, "half" }, { 0.5, "health" } }) do
				curve:AddPoint(point[1], CreateColor(unpack(Look.meter[point[2]][key])))
			end
			byHealth[key] = curve
		end
	end
	self.base:SetVertexColor(UnitHealthPercent(unit, true, byHealth.from):GetRGB())
	self.fade:SetVertexColor(UnitHealthPercent(unit, true, byHealth.to):GetRGB())
	local empty = UnitHealthPercent(unit, true, byHealth.empty)
	for _, region in ipairs(self.emptied) do
		region:SetVertexColor(empty:GetRGB())
	end
end

-- The light's strength for a share of the whole: none on an empty and on a full bar.
local bySpark
function Style.SparkCurve()
	if not bySpark then
		bySpark = C_CurveUtil.CreateCurve()
		bySpark:SetType(Enum.LuaCurveType.Linear)
		for _, point in ipairs({ { 0, 0 }, { 0.002, Look.spark.strength }, { 0.998, Look.spark.strength }, { 1, 0 } }) do
			bySpark:AddPoint(point[1], point[2])
		end
	end
	return bySpark
end

function Meter:Light(alpha)
	self.spark:SetAlpha(alpha)
end

function Meter:Extra(heal, shield, max)
	self.heal:SetMinMaxValues(0, max)
	self.heal:SetValue(heal)
	self.shield:SetMinMaxValues(0, max)
	self.shield:SetValue(shield)
end

function Meter:Layout(width, height, cut)
	self:SetSize(width, height)
	for _, region in ipairs(self.slants) do
		region:SetShown(cut > 0)
		region:SetWidth(math.max(0.01, cut))
	end
	-- The light leans by where on the picture each corner is: the picture itself is straight and empty at its sides.
	local long = Look.spark[self.sparkName].width
	local far = (long + cut) / long
	self.spark:SetWidth(long + cut)
	if self.flip then
		self.spark:SetTexCoord(1, 0, far, 1, -cut / long, 0, 0, 1)
	else
		self.spark:SetTexCoord(-cut / long, 0, 0, 1, 1, 0, far, 1)
	end
	for side, mask in pairs(self.masks) do
		Style.PlaceEnd(mask, mask.name, self, side, height)
	end
	if self.heal then
		self.heal:SetSize(width, height)
		self.shield:SetSize(width, height)
		local lean = self.flip and cut or -cut
		self.stripes:SetVertexOffset(2, lean, 0)
		self.stripes:SetVertexOffset(4, lean, 0)
	end
end

function Style.Meter(parent, how)
	local meter = Mixin(CreateFrame("StatusBar", nil, parent), Meter)
	meter.flip, meter.masks, meter.emptied, meter.slants, meter.sparkName = how.flip or false, {}, {}, {}, how.spark or "spark"
	local near, far = meter.flip and "RIGHT" or "LEFT", meter.flip and "LEFT" or "RIGHT"
	local level = meter:GetFrameLevel()
	local drawn = {}
	local function Draw(frame, layer, picture, colour, sub)
		local texture = Style.Texture(frame, layer, picture, colour, sub)
		table.insert(drawn, texture)
		return texture
	end

	local function Invisible(bar)
		bar:SetStatusBarTexture(Look.picture.white)
		bar:SetStatusBarColor(1, 1, 1, 0)
		bar:SetReverseFill(meter.flip)
		return bar:GetStatusBarTexture()
	end
	-- A triangle against the end of what a bar has filled.
	local function Slant(frame, filled, colour, sub)
		local texture = Draw(frame, "ARTWORK", "slant", colour, sub)
		if meter.flip then
			texture:SetTexCoord(1, 0, 0, 1)
		end
		texture:SetPoint("TOP" .. far, filled, "TOP" .. far)
		texture:SetPoint("BOTTOM" .. far, filled, "BOTTOM" .. far)
		table.insert(meter.slants, texture)
		if not colour then
			table.insert(meter.emptied, texture)
		end
		return texture
	end

	local filled = Invisible(meter)
	local empty = Draw(meter, "BACKGROUND")
	empty:SetAllPoints(meter)
	meter.emptied[1] = empty

	-- Everything that moves, cut off at the bar's sides.
	local clip = CreateFrame("Frame", nil, meter)
	clip:SetAllPoints(meter)
	clip:SetClipsChildren(true)
	local layers = CreateFrame("Frame", nil, clip)
	layers:SetAllPoints(meter)
	layers:SetFrameLevel(level + 1)
	for i, name in ipairs({ "base", "fade", "sheen" }) do
		meter[name] = Draw(layers, "ARTWORK", name == "base" and "white" or name, nil, i)
		meter[name]:SetAllPoints(filled)
	end
	if meter.flip then
		meter.fade:SetTexCoord(1, 0, 0, 1)
	end
	Slant(layers, filled, nil, 4)

	if how.extra then
		local last = filled
		for i, name in ipairs({ "heal", "shield" }) do
			local bar = CreateFrame("StatusBar", nil, clip)
			bar:SetFrameLevel(level + 1 + i)
			bar:SetPoint("TOP" .. near, last, "TOP" .. far)
			bar:SetPoint("BOTTOM" .. near, last, "BOTTOM" .. far)
			meter[name] = bar
			local after = Invisible(bar)
			if name == "heal" then
				Draw(bar, "ARTWORK", "white", "healing", 1):SetAllPoints(after)
				Slant(bar, last, "healing", 1)
				Slant(bar, after, nil, 2)
			else
				meter.stripes = Draw(bar, "ARTWORK", "stripes", nil, 1)
				meter.stripes:SetTexture(Look.picture[meter.flip and "stripesLeft" or "stripes"], "REPEAT", "REPEAT")
				meter.stripes:SetHorizTile(true)
				meter.stripes:SetVertTile(true)
				meter.stripes:SetAllPoints(after)
			end
			last = after
		end
	end

	local lit = CreateFrame("Frame", nil, clip)
	lit:SetAllPoints(meter)
	lit:SetFrameLevel(level + 4)
	meter.spark = Draw(lit, "ARTWORK", meter.sparkName)
	meter.spark:SetBlendMode("ADD")
	local light = Look.spark[meter.sparkName]
	local out = light.width - light.before
	meter.spark:SetPoint("TOP" .. far, filled, "TOP" .. far, meter.flip and -out or out, 0)
	meter.spark:SetPoint("BOTTOM" .. far, filled, "BOTTOM" .. far, meter.flip and -out or out, 0)
	meter.spark:SetAlpha(0)

	-- What lies on the bar: its round corners, and the words.
	meter.over = CreateFrame("Frame", nil, meter)
	meter.over:SetAllPoints(meter)
	meter.over:SetFrameLevel(level + 5)
	if how.corners then
		Style.Sliced(meter.over, "BORDER", "corners", "hud")
	end

	-- A mask is only as wide as its end: beyond it on the bar's side its edge goes on, which hides nothing.
	for side, name in pairs({ [near] = how.near or false, [far] = how.far or false }) do
		if name then
			local mask = meter:CreateMaskTexture()
			mask:SetTexture(Look.picture[name .. (side == "LEFT" and "Left" or "")], "CLAMP", "CLAMP")
			mask.name = name
			meter.masks[side] = mask
			for _, texture in ipairs(drawn) do
				texture:AddMaskTexture(mask)
			end
		end
	end
	return meter
end

function Style.Tray(parent, around, picture)
	local tray = Style.Sliced(parent, "BACKGROUND", picture or "panel", "hud", -8)
	tray:SetAllPoints(around or parent)
	return tray
end

-- A round plate with a number or a mark in it.
function Style.Circle(parent, size, kind)
	local circle = CreateFrame(kind or "Frame", nil, parent)
	circle:SetSize(size, size)
	circle.back = Style.Texture(circle, "BACKGROUND", "dot", "hud")
	circle.back:SetAllPoints()
	circle.text = Style.Text(circle, "number", "lit", "CENTER")
	circle.text:SetPoint("CENTER")
	circle.mark = circle:CreateTexture(nil, "ARTWORK")
	circle.mark:SetPoint("CENTER")
	circle.mark:SetSize(Look.mark, Look.mark)
	circle.mark:Hide()
	return circle
end

-- A line around a region, inside its edge (outside it with a negative thickness).
function Style.Outline(parent, around, colour, thickness)
	local lines = {}
	local size, out = math.abs(thickness or 1), (thickness or 1) < 0 and 2 or 0 -- outside: one unit of air between
	for i = 1, 4 do
		lines[i] = Style.Texture(parent, "OVERLAY", "white", colour)
	end
	local top, bottom, left, right = unpack(lines)
	top:SetPoint("TOPLEFT", around, -out, out)
	top:SetPoint("TOPRIGHT", around, out, out)
	top:SetHeight(size)
	bottom:SetPoint("BOTTOMLEFT", around, -out, -out)
	bottom:SetPoint("BOTTOMRIGHT", around, out, -out)
	bottom:SetHeight(size)
	left:SetPoint("TOPLEFT", around, -out, out - size)
	left:SetPoint("BOTTOMLEFT", around, -out, size - out)
	left:SetWidth(size)
	right:SetPoint("TOPRIGHT", around, out, out - size)
	right:SetPoint("BOTTOMRIGHT", around, out, size - out)
	right:SetWidth(size)
	function lines:SetShown(on)
		for i = 1, 4 do
			self[i]:SetShown(on)
		end
	end
	function lines:Colour(name)
		for i = 1, 4 do
			Style.Colour(self[i], name)
		end
	end
	return lines
end

-- The game's icons have a border of their own drawn in; this crops it off.
function Style.CropIcon(texture)
	texture:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end

UI.RegisterMessage("SETTINGS", function(_, part)
	if part and part ~= "hud" then
		return
	end
	for region, how in pairs(coloured) do
		Style.Colour(region, how[1], how[2])
	end
end)
