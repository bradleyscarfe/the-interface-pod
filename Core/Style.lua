--[[
Style: the pieces the HUD is drawn with. Every part is built from these, so a change to the look is made here or in
Look and shows everywhere. A colour is given by its name in Look, and follows the dark or light design by itself.

	UI.Style.Panel(frame)                       -- the see-through background, a frame of its own: panel:SetShown(on)
	UI.Style.Text(frame, "label", "text")       -- on a panel
	UI.Style.LitText(frame, "number")           -- on a bar or straight on the game: white with a dark outline
	UI.Style.Ground(text, "quiet", panelIsOn)   -- for a text that is one or the other
	UI.Style.Bar(frame)                         -- a status bar: bar:Fill(value, max, instantly), bar:Colour("health")
	UI.Style.Colour(region, "gold")

A picture made with Slice or Pill is drawn at a scale of its own, and so are its offsets: give it whole corners of
another frame to stand on, not distances.
]]

local _, UI = ...
local Look = UI.Look

local Style = {}
UI.Style = Style

local coloured, panels = {}, {}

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

-- A shape with round ends, for a given height: "pill", or only its "left" or "right" end.
function Style.Pill(parent, layer, colour, height, picture, sub)
	local texture = Style.Texture(parent, layer, picture or "pill", colour, sub)
	texture:SetTextureSliceMargins(31, 31, 31, 31)
	texture:SetScale(height / 64)
	return texture
end

function Style.Panel(parent, around)
	local panel = CreateFrame("Frame", nil, parent)
	panel:SetFrameLevel(parent:GetFrameLevel())
	panel:SetAllPoints(around or parent)
	panel.fill = Style.Sliced(panel, "BACKGROUND", "panel", "surface", -8)
	panel.edge = Style.Sliced(panel, "BACKGROUND", "edge", "edge", -7)
	panels[#panels + 1] = panel
	return panel
end

function Style.Font(text, font, flags)
	local f = Look.font[font]
	text.font, text.flags = font, flags or text.flags or ""
	text:SetFont(f.file, f.size, text.flags)
end

function Style.Text(parent, font, colour, justify)
	local text = parent:CreateFontString(nil, "OVERLAY")
	Style.Font(text, font, "")
	text:SetWordWrap(false)
	text:SetJustifyH(justify or "LEFT")
	Style.Colour(text, colour or "text")
	return text
end

function Style.LitText(parent, font, colour, justify)
	local text = Style.Text(parent, font, colour or "lit", justify)
	Style.Font(text, font, "OUTLINE")
	return text
end

function Style.Ground(text, colour, panel)
	Style.Font(text, text.font, panel and "" or "OUTLINE")
	Style.Colour(text, panel and colour or colour == "quiet" and "litQuiet" or "lit")
end

local STEP = Enum.StatusBarInterpolation

local Bar = {}

-- Values may be hidden from addons, so they go to the game as they are: nothing here looks at them.
function Bar:Fill(value, max, instantly)
	local glide = not instantly and UI.Settings.Get("hud", "motion") and STEP.ExponentialEaseOut or STEP.Immediate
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
	bar.empty = Style.Texture(bar, "BACKGROUND", "white", "empty")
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

-- How strong the backgrounds are. At none, a part looks as if its background were turned off.
function Style.PanelsOn()
	return UI.Settings.Get("hud", "glass") > 0
end

UI.Listen("SETTINGS", function(part)
	if part and part ~= "hud" then
		return
	end
	for region, how in pairs(coloured) do
		Style.Colour(region, how[1], how[2])
	end
	for _, panel in ipairs(panels) do
		Look.Set(panel.fill, "surface", panel.solid or UI.Settings.Get("hud", "glass") / 100)
		panel.edge:SetAlpha(panel.solid or Style.PanelsOn() and 1 or 0)
	end
end)
