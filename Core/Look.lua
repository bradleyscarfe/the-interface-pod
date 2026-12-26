--[[
Look: every colour, size, font and picture the HUD is drawn with, and nothing else. The design is made in Brad's
Designer project; this file is where its values go, so no other file holds a colour or a measurement of the style. What
all of the addons share, the colours of panels and texts and the fonts, comes from The Pod.
The values are from its HUD page "Top left" of 25 December 2026. Brad chose the see-through panels there; everything
else on it is still a draft.
]]

local _, UI = ...

local MEDIA = "Interface\\AddOns\\" .. UI.name .. "\\Media\\"
local WHITE = "Interface\\Buttons\\WHITE8X8"

local function hex(code, alpha)
	return { tonumber(code:sub(1, 2), 16) / 255, tonumber(code:sub(3, 4), 16) / 255, tonumber(code:sub(5, 6), 16) / 255, alpha or 1 }
end

local Look = {}
UI.Look = Look

-- White pictures, coloured in code; tools/make_media.py draws them.
Look.picture = { bar = WHITE, white = WHITE, square = WHITE, round = MEDIA .. "Round" }
for _, name in ipairs({ "Panel", "Edge", "Ring", "Outline", "SlotOn", "Small", "Pill", "Dash", "Leader", "Elite", "Boss", "Fight", "Resting", "Mail" }) do
	Look.picture[name:sub(1, 1):lower() .. name:sub(2)] = MEDIA .. name
end
Look.slice = { size = 16, scale = 0.375 } -- a panel picture's fixed corner in pixels, and the scale it is drawn at: a corner of 6

local FONTS = "Interface\\AddOns\\ThePod\\Media\\Fonts\\"
local ROBOTO, MEDIUM, MONO = FONTS .. "Roboto-Regular.ttf", FONTS .. "Roboto-Medium.ttf", FONTS .. "RobotoMono-Medium.ttf"
Look.font = {
	label = { file = MEDIUM, size = 14 }, body = { file = ROBOTO, size = 14 }, small = { file = ROBOTO, size = 12 },
	number = { file = MONO, size = 11 }, big = { file = MONO, size = 16 },
}

-- What The Pod's colours are called here. The player picks the dark or the light ones in its options.
local ROLES = { surface = "surface", container = "surfaceContainer", control = "surfaceContainerHighest", chosen = "secondaryContainer", text = "onSurface",
	quiet = "onSurfaceVariant", line = "outlineVariant", gold = "primary", onGold = "onPrimary" }
local themes = {}
for name, colours in pairs(ThePod.Config.themes) do
	local theme = { edge = hex(colours.onSurface, 0.12) }
	for mine, role in pairs(ROLES) do
		theme[mine] = hex(colours[role])
	end
	themes[name] = theme
end
-- The same in both: what is on a bar or straight on the game.
local shared = {
	lit = hex("ffffff"), litQuiet = hex("dfe4ea"),
	empty = hex("080e16", 0.7), trail = hex("ffffff", 0.45), shield = hex("ffffff", 0.38), tag = hex("080e16", 0.78),
	health = hex("5f9434"), half = hex("b8901f"), low = hex("ab322e"),
	hostile = hex("c2413b"), neutral = hex("b8901f"), friendly = hex("3f8f3a"), tapped = hex("74797f"), offline = hex("74797f"),
	cast = hex("96733a"), channel = hex("96733a"), locked = hex("67717c"), stopped = hex("ab322e"), done = hex("5f9434"),
	experience = hex("7d5bb0"), rested = hex("3d6fa8", 0.6),
	hover = hex("ffffff", 0.12), press = hex("000000", 0.35), flash = hex("ffffff", 0.4), clear = hex("ffffff", 0),
	far = hex("ab322e", 0.55), noPower = hex("2f74bd", 0.5), unusable = hex("080e16", 0.58), cooldown = hex("080e16", 0.66),
	shade = hex("000000", 0.35), silver = hex("c7c7cf"), danger = hex("ea716c"), attacker = hex("ff8f8a"), friendlyName = hex("8fdc88"), gained = hex("cdb6f0"),
}
Look.power = { MANA = hex("2f74bd"), RAGE = hex("b83a34"), ENERGY = hex("a98a1c"), FOCUS = hex("b06a33") }
Look.class = { WARRIOR = hex("9c7550"), PALADIN = hex("c06a8f"), HUNTER = hex("5f9434"), ROGUE = hex("b0a45c"), PRIEST = hex("8e979f"), SHAMAN = hex("1f63c4"),
	MAGE = hex("2b8fae"), WARLOCK = hex("7072c4"), DRUID = hex("c0631a") }
Look.dispel = { Magic = hex("4a9cf5"), Curse = hex("c583f6"), Disease = hex("c98a4b"), Poison = hex("4fb848"), None = hex("ea716c") }

-- Seconds. Everything that moves slows down at its end, except the end of a cast.
Look.motion = { show = 0.15, hide = 0.3, trailWait = 0.15, castTurn = 0.1, castOut = 0.3, slotFlash = 0.3, auraIn = 0.15, gain = 0.4 }

Look.pad = 8 -- the room inside a panel
Look.gap = 4 -- between the pieces inside a panel, and between two party frames
Look.header = { big = 20, small = 16 } -- the line of text above the bars
Look.numberInside = 16 -- a bar at least this high has its number on it; a thinner one has it on the line above
Look.bigNumber = 22 -- from this height a number on a bar is the big one
Look.combo = 4 -- how high the combo point strips are
Look.dimmed, Look.dragged = 0.38, 0.72 -- someone too far away or offline, or a part turned off; and a part being dragged
Look.aura = { gap = 8, line = 4, time = 18 } -- between icons, between rows, and the room for the time below
Look.keyFrom = 32 -- keys are hidden on slots smaller than this
Look.mark = 16 -- the marks for a leader, an elite, a fight and so on
Look.pin = 28 -- the round buttons on the map
Look.snap = 8 -- the grid that parts settle on in move mode, and how near an edge must be to another to settle on that
Look.chatQuiet = 30 -- seconds without new words before the chat's background fades

Look.row = { pad = 16, height = 48, slider = 60, between = 2 } -- the lines in the "Edit HUD" window

function Look.Colour(name)
	return themes[ThePod.GetTheme()][name] or shared[name]
end

function Look.Set(region, name, alpha)
	local c = Look.Colour(name)
	region:SetVertexColor(c[1], c[2], c[3], alpha or c[4])
end
