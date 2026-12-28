--[[
Look: every colour, size, font and picture the HUD is drawn with, and nothing else. The design is made in Brad's
Designer project; this file is where its values go, so no other file holds a colour or a measurement of the style. What
all of the addons share, the colours of panels and texts and the fonts, comes from The Pod.
The values for the player and target, nameplates, action bars, minimap and chat are from its HUD design of 27 December
2026, in pixels of a screen 1440 high (Look.Pixel). The party and the focus were not redrawn and still
have the values of its page "Top left" of 25 December.
]]

local _, UI = ...

local MEDIA = "Interface\\AddOns\\" .. UI.name .. "\\Media\\"
local WHITE = "Interface\\Buttons\\WHITE8X8"

local function hex(code, alpha)
	return { tonumber(code:sub(1, 2), 16) / 255, tonumber(code:sub(3, 4), 16) / 255, tonumber(code:sub(5, 6), 16) / 255, alpha or 1 }
end

local Look = {}
UI.Look = Look

-- White pictures, coloured in code; tools/make_media.py draws them. Those that are light or shadow have their own colours.
Look.picture = { bar = WHITE, white = WHITE, square = WHITE, round = MEDIA .. "Round" }
for _, name in ipairs({ "Panel", "Edge", "Outline", "Small", "Pill", "Dash", "Leader", "Elite", "Boss", "Fight", "Resting", "Mail",
	"Sheen", "IconSheen", "EmptySlot", "Press", "Fade", "Spark", "SparkSmall", "Slant", "Stripes", "StripesLeft", "BodyEnd", "PlateEnd", "ThickMask", "ThickMaskLeft", "ThinMask", "ThinMaskLeft",
	"BodyEndSmall", "ThickMaskSmall", "ThickMaskSmallLeft", "ThinMaskSmall", "ThinMaskSmallLeft", "Corners", "SlotLine", "Glow", "Corner", "Arrow",
	"Disc", "Dot", "RingShade", "FaceShade", "FaceShadeSmall", "PlateRing", "DragonElite", "DragonRare", "DragonRareelite", "Halo", "Gap", "Queue", "Addons", "Tracking", "Quest", "Plus", "Minus", "Uneasy", "Unhappy" }) do
	Look.picture[name:sub(1, 1):lower() .. name:sub(2)] = MEDIA .. name
end
Look.slice = { size = 16, scale = 0.375 } -- a panel picture's fixed corner in pixels, and the scale it is drawn at: a corner of 6

local FONTS = "Interface\\AddOns\\ThePod\\Media\\Fonts\\"
local ROBOTO, MEDIUM, MONO = FONTS .. "Roboto-Regular.ttf", FONTS .. "Roboto-Medium.ttf", FONTS .. "RobotoMono-Medium.ttf"
Look.font = {
	label = { file = MEDIUM, size = 14 }, labelSmall = { file = MEDIUM, size = 12 }, body = { file = ROBOTO, size = 14 }, small = { file = ROBOTO, size = 12 },
	number = { file = MONO, size = 11 }, big = { file = MONO, size = 16 },
	count = { file = MONO, size = 14 }, chat = { file = ROBOTO, size = 16 },
}
-- The font flags of words straight on a bar or the game (outline), and of the others (plain). SLUG draws a letter from its
-- shape and not from a small picture of it, which the thin lines of Roboto Mono need to keep a clean edge. At 11 an outline is
-- too heavy for them: those words have a shadow of one pixel instead, which Brad chose from samples in the game.
for _, font in pairs(Look.font) do
	font.outline, font.plain = font.file == MONO and "OUTLINE, SLUG" or "OUTLINE", ""
end
Look.font.number.outline, Look.font.number.plain, Look.font.number.shadow = "SLUG", "SLUG", true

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
-- The same in both: what is on a bar or straight on the game. The HUD's backgrounds are dark in both too: "hud" for borders and
-- trays, and "well", which is darker, inside empty bars and slots.
local HUD = hex(ThePod.Config.themes.dark.surface)
local WELL = { HUD[1] * 0.55, HUD[2] * 0.55, HUD[3] * 0.55, 1 }
local shared = {
	hud = HUD, well = WELL, hudEdge = hex(ThePod.Config.themes.dark.onSurface, 0.12),
	lit = hex("ffffff"), litQuiet = hex("dfe4ea"),
	trail = hex("ffffff", 0.45), shield = hex("ffffff", 0.38),
	health = hex("5f9434"), half = hex("b8901f"), low = hex("ab322e"),
	hostile = hex("c2413b"), neutral = hex("b8901f"), friendly = hex("3f8f3a"), tapped = hex("74797f"), offline = hex("74797f"),
	cast = hex("96733a"), channel = hex("96733a"), locked = hex("67717c"), stopped = hex("ab322e"),
	rested = hex("24548f"), restedEnd = hex("8cc4ff"), questsDone = hex("d09a2c"), gained = hex("eadfff"),
	hover = hex("ffffff", 0.12), press = hex("000000", 0.35), flash = hex("ffffff", 0.4),
	cooldownShade = hex("000000", 0.6), cooldown = hex("080e16", 0.66),
	quietKey = hex("a8a8a8"), slotHover = hex("ffffff", 0.18), healing = hex("ffffff", 0.34),
	proc = hex("ffd23f"), quest = hex("ffd23f"), picked = hex("89cff0"), rankGold = hex("d9a441"), rankSilver = hex("c9ced6"), mark = hex("d6b380"),
	chatQuiet = hex("b7c3cf"), chatTime = hex("a9b2bd"), npc = hex("6fdc6a"), divider = hex("5f646a"), uneasy = hex("f2c14e"), unhappy = hex("f0604d"),
	shade = hex("000000", 0.35), silver = hex("c7c7cf"), danger = hex("ea716c"), attacker = hex("ff8f8a"),
}

-- What a bar is filled with: from the first colour at its start to the second at its end. Its empty part is a fifth of the first over "well".
local function emptied(from)
	return { from[1] * 0.2 + WELL[1] * 0.8, from[2] * 0.2 + WELL[2] * 0.8, from[3] * 0.2 + WELL[3] * 0.8, 1 }
end
local function meter(from, to)
	from, to = hex(from), hex(to)
	return { from = from, to = to, empty = emptied(from) }
end
Look.meter = { health = meter("1f6b2a", "7fd65a"), half = meter("8a5a10", "f2c14e"), low = meter("7a1717", "f0604d"), cast = meter("8a5a10", "f2c14e"),
	stopped = meter("7a1717", "f0604d"), locked = meter("3d454e", "aab4bf"), plateLocked = meter("4b525c", "c3c9d1"), experience = meter("4a2a8c", "b58cf5"),
	MANA = meter("1c3f94", "55b4f5"), RAGE = meter("7d1622", "ee5a4a"), ENERGY = meter("94720f", "f7e06a") }
Look.meter.FOCUS = Look.meter.ENERGY -- should the game say a hunter's pet has it: yellow, as the pet's bar is drawn
-- One made from a single colour, for the nameplates.
function Look.MeterOf(r, g, b)
	local from = { r * 0.45, g * 0.45, b * 0.45, 1 }
	return { from = from, to = { r * 0.92 + 0.08, g * 0.92 + 0.08, b * 0.92 + 0.08, 1 }, empty = emptied(from) }
end
Look.reaction = { hostile = hex("e8412f"), neutral = hex("f4d03c"), friendly = hex("4cc24a"), tapped = hex("8b929c") }
Look.noPower, Look.unusable = hex("3f7be0"), { 0.45, 0.45, 0.45 } -- what an icon is multiplied with
Look.threat = { [0] = hex("4cc24a"), hex("f4d03c"), hex("f0862a"), hex("e8412f") }
Look.classRing = { HUNTER = hex("aad372"), WARRIOR = hex("c69b6d"), PALADIN = hex("f48cba"), ROGUE = hex("fff468"), PRIEST = hex("ffffff"), SHAMAN = hex("0070dd"),
	MAGE = hex("3fc7eb"), WARLOCK = hex("8788ee"), DRUID = hex("ff7c0a") }
Look.land = { friendly = hex("4cc24a"), hostile = hex("ff6b5c"), contested = hex("ffd23f"), sanctuary = hex("7cc8ff"), dungeon = hex("ffffff") }
-- Chat: a colour for each kind of message, and lighter class colours for the names in them.
Look.message = { SAY = hex("ffffff"), EMOTE = hex("ffffff"), TEXT_EMOTE = hex("ffffff"), MONSTER_SAY = hex("fff3a6"), MONSTER_EMOTE = hex("fff3a6"), MONSTER_PARTY = hex("fff3a6"),
	YELL = hex("ff7a73"), MONSTER_YELL = hex("ff7a73"), GUILD = hex("5be368"), PARTY = hex("b0b4ff"), PARTY_LEADER = hex("b0b4ff"), WHISPER = hex("ff94f2"),
	WHISPER_INFORM = hex("ff94f2"), MONSTER_WHISPER = hex("ff94f2"), LOOT = hex("38bd4b"), MONEY = hex("ffe14d"), SYSTEM = hex("ffe14d"), CHANNEL = hex("ffc4bd") }
Look.chatName = { WARRIOR = "dcb38c", PRIEST = "ffffff", MAGE = "6fd6f3", SHAMAN = "6ea8ff", ROGUE = "fff27a", HUNTER = "b5dd86" }

Look.power = { MANA = hex("2f74bd"), RAGE = hex("b83a34"), ENERGY = hex("a98a1c") }
Look.class = { WARRIOR = hex("9c7550"), PALADIN = hex("c06a8f"), HUNTER = hex("5f9434"), ROGUE = hex("b0a45c"), PRIEST = hex("8e979f"), SHAMAN = hex("1f63c4"),
	MAGE = hex("2b8fae"), WARLOCK = hex("7072c4"), DRUID = hex("c0631a") }
Look.dispel = { Magic = hex("4a9cf5"), Curse = hex("c583f6"), Disease = hex("c98a4b"), Poison = hex("4fb848"), None = hex("ea716c") }

-- Seconds. Everything that moves slows down at its end, except the end of a cast and the fades of the chat.
Look.motion = { show = 0.15, hide = 0.3, trailWait = 0.15, castTurn = 0.1, castOut = 0.3, failOut = 0.15, slide = 0.2, slideWait = 0.1, slotFlash = 0.3, auraIn = 0.15, gain = 0.4,
	chatShow = 0.3, chatHide = 0.8, xpWait = 0.3, xpRun = 0.8, xpMark = 0.4 }

-- Slanted bars. An end leans 60 degrees: lean is how far across for one down. The pictures of ends are drawn for a height and
-- a corner, given here, and are wide enough for the slant and two corners.
Look.lean = 1 / math.tan(math.rad(60))
Look.ends = { bodyEnd = { 56, 6 }, plateEnd = { 16, 4 }, thickMask = { 32, 2 }, thinMask = { 12, 2 },
	bodyEndSmall = { 29, 4 }, thickMaskSmall = { 14, 2 }, thinMaskSmall = { 6, 2 } }
-- The light on a bar's end: how wide its picture is, and how much of that is before the bright line's end.
Look.spark = { spark = { width = 32, before = 26 }, sparkSmall = { width = 24, before = 18 }, strength = 0.6 }
Look.border = 4 -- around the player's and the target's bars, the trays of the action bars and the map
Look.frame = { border = Look.border, portrait = 88, ring = 4, shade = "faceShade", name = "label", nameSpace = 4, level = 24, mark = 16, apart = 4, out = -6,
	body = "bodyEnd", thick = "thickMask", thin = "thinMask", spark = "spark", castGap = 4, cast = 24, castPad = 6, dragon = 2.5, icon = 32, iconGap = 4 }
-- The same for the pet and the target's target, which have no ring around their portrait.
Look.smallFrame = { border = 3, portrait = 44, ring = 0, shade = "faceShadeSmall", name = "labelSmall", nameSpace = 3, level = 18, mark = 14, apart = 2, out = -2,
	body = "bodyEndSmall", thick = "thickMaskSmall", thin = "thinMaskSmall", spark = "sparkSmall" }
Look.plate = { border = 2, level = 24, levelOut = 7.38, cast = 16, castX = 17.56, castWidth = 133.2, castGap = 4, castPad = 4, gap = 4, signGap = 6, mark = 16 }
Look.slot = { border = 4, apart = 8, glow = 8, corner = 8.5, arrow = 14 }
Look.disc = { circle = 24, icon = 16, apart = 4, dot = 10, dotEdge = 2, name = 4 }
Look.xp = { side = 24, below = 3, border = 2, mark = 2, over = 3, stay = 15, turn = 1.5 } -- over: how far above it the mouse still shows it; the last two in seconds
Look.words = { line = 22, between = 8, time = 42, side = 8, divider = 2, tabs = 16, field = 32, fieldGap = 8, tabRow = 28 }

Look.pad = 8 -- the room inside a panel
Look.gap = 4 -- between the pieces inside a panel, and between two party frames
Look.header = 16 -- the line of text above the bars
Look.castTime = 34 -- the room for the time left on a cast bar
Look.numberInside = 16 -- a bar at least this high has its number on it; a thinner one has it on the line above
Look.bigNumber = 22 -- from this height a number on a bar is the big one
Look.strip = 4 -- how high the focus's cast bar is
-- Combo points: five pieces, from the first colour at the top to the second at the bottom; all five have their own, and a glow.
Look.combo = { height = 8, gap = 3, glow = 8, empty = hex("2b2b2b"), some = { hex("ffb35c"), hex("c25a10") }, all = { hex("fff0a8"), hex("ffc21f") } }
Look.dimmed, Look.dragged = 0.38, 0.72 -- someone too far away or offline, or a part turned off; and a part being dragged
Look.aura = { icon = 32, gap = 4, split = 8 } -- yours: between icons and rows, and from the last row of buffs to the debuffs
Look.mark = 16 -- the marks for a leader, an elite, a fight and so on
Look.snap = 8 -- the grid that parts settle on in move mode, and how near an edge must be to another to settle on that
Look.chatQuiet = 5 -- seconds after the mouse and the typing have gone before the chat's background fades

Look.row = { pad = 16, height = 48, slider = 60, between = 2 } -- the lines in the "Edit HUD" window

function Look.Colour(name)
	return themes[ThePod.GetTheme()][name] or shared[name]
end

function Look.Set(region, name, alpha)
	local c = Look.Colour(name)
	region:SetVertexColor(c[1], c[2], c[3], alpha or c[4])
end

-- How many of the game's units one pixel of the design is: one of the screen's own, larger on a screen higher than 1440.
function Look.Pixel()
	local _, high = GetPhysicalScreenSize()
	return UIParent:GetHeight() / math.min(high, 1440)
end
