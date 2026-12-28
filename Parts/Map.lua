--[[
Map: the game's own small map, round and on a dark plate, with the area's name above it in the colour of who it belongs to and the
time below. Small signs on its edge say when there is mail, a queue or a dungeon, and only then. The buttons for zooming,
tracking and the addons appear when the mouse is over it.
]]

local _, UI = ...
local Style, Look, Anim, Parts = UI.Style, UI.Look, UI.Anim, UI.Parts

local LANDS = { friendly = "friendly", hostile = "hostile", contested = "contested", sanctuary = "sanctuary", arena = "hostile", combat = "hostile" }

local function Tip(circle, words)
	circle:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
		GameTooltip:SetText(words())
		GameTooltip:Show()
	end)
	circle:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

UI.OnLogin(function()
	local part = Parts.New("map")
	local holder = part.holder
	local cluster, map = MinimapCluster, Minimap

	local disc = CreateFrame("Frame", nil, holder)
	Style.Texture(disc, "BACKGROUND", "round", "hud"):SetAllPoints()
	map:SetParent(disc)
	map:ClearAllPoints()
	map:SetPoint("CENTER")
	map:SetFrameStrata("LOW")
	map:SetFrameLevel(disc:GetFrameLevel() + 1)
	map:SetMaskTexture(Look.picture.round)
	for _, piece in ipairs({ MinimapBackdrop, map.ZoomIn, map.ZoomOut, map.ZoomHitArea }) do
		piece:SetAlpha(0)
		piece:EnableMouse(false)
	end
	-- Other addons ask this to put their own buttons along the edge.
	function GetMinimapShape()
		return "ROUND"
	end

	-- The circles on the edge. Each has an angle from the top, clockwise; the next one is a step further.
	local level = map:GetFrameLevel() + 20
	local function Circle(icon, colour, kind)
		local circle = Style.Circle(disc, Look.disc.circle, kind)
		circle:SetFrameLevel(level)
		if icon then
			circle.mark:SetTexture(Look.picture[icon])
			circle.mark:SetSize(Look.disc.icon, Look.disc.icon)
			Style.Colour(circle.mark, colour)
			circle.mark:Show()
		end
		return circle
	end
	local function At(region, degrees, steps)
		local half = part:Get("size") / 2
		local step = 2 * math.asin((Look.disc.circle + Look.disc.apart) / 2 / half)
		local angle = math.rad(degrees) + steps * step
		region:ClearAllPoints()
		region:SetPoint("CENTER", disc, "CENTER", math.sin(angle) * half, math.cos(angle) * half)
	end

	local function Zoom(icon, by)
		local button = Circle(icon, "lit", "Button")
		button:SetScript("OnClick", function() map:SetZoom(math.max(0, math.min(map:GetZoomLevels() - 1, map:GetZoom() + by))) end)
		return button
	end
	-- One of the game's own buttons, unseen, on a circle of ours. The circle is there when the button is.
	local function Adopt(button, circle)
		if not button then
			return nil
		end
		button:SetParent(disc)
		button:ClearAllPoints()
		button:SetPoint("CENTER", circle)
		button:SetSize(Look.disc.circle, Look.disc.circle)
		button:SetFrameLevel(level + 1)
		button:SetAlpha(0)
		return button
	end
	local mail, queue, size = Circle("mail", "proc"), Circle("queue", "proc"), Circle()
	local plus, minus, addons, tracking = Zoom("plus", 1), Zoom("minus", -1), Circle("addons", "lit"), Circle("tracking", "lit")
	local hovered = { plus, minus, addons, tracking }
	mail:EnableMouse(true)
	Tip(mail, function() return HAVE_MAIL end)
	size:EnableMouse(true)
	Tip(size, function() return (GetInstanceInfo()) end)
	Style.Colour(size.text, "proc")
	local track = Adopt(cluster.Tracking and cluster.Tracking.Button, tracking)
	local list = Adopt(AddonCompartmentFrame, addons)
	local eye = Adopt(QueueStatusButton, queue)

	-- The signs that apply take the first places, in this order.
	local function Signs()
		local _, kind, _, _, most = GetInstanceInfo()
		mail:SetShown(HasNewMail())
		queue:SetShown(eye ~= nil and eye:IsShown())
		size:SetShown((kind == "party" or kind == "raid") and (most or 0) > 0)
		size.text:SetText(most)
		local place = 0
		for _, sign in ipairs({ mail, queue, size }) do
			if sign:IsShown() then
				At(sign, 315, -place)
				place = place + 1
			end
		end
	end
	if eye then
		eye:HookScript("OnShow", Signs)
		eye:HookScript("OnHide", Signs)
		-- The game puts it back beside its menu whenever that moves.
		hooksecurefunc(eye, "UpdateDefaultAnchor", function() Adopt(eye, queue) end)
	end

	local place = Style.LitText(disc, "label", "lit", "CENTER")
	place:SetPoint("BOTTOM", disc, "TOP", 0, Look.disc.name - 1)
	local time = CreateFrame("Button", nil, disc)
	time:SetPoint("TOP", disc, "BOTTOM", 0, -Look.disc.name + 1)
	time:SetSize(48, Look.font.label.size + 2)
	time.text = Style.LitText(time, "label", "lit", "CENTER")
	time.text:SetPoint("CENTER")
	time:RegisterForClicks("AnyUp")
	time:SetScript("OnClick", function(_, button)
		if button == "RightButton" and ToggleCalendar then
			ToggleCalendar()
		else
			ToggleTimeManager()
		end
	end)
	Parts.PutAway(cluster)

	-- Your group, in class colours. The game's own dots can't be coloured, so these lie on them.
	local dots = {}
	local function Dot(i)
		if not dots[i] then
			local dot = CreateFrame("Frame", nil, map)
			dot:SetSize(Look.disc.dot, Look.disc.dot)
			dot:SetFrameLevel(level - 5)
			Style.Texture(dot, "BACKGROUND", "dot", "hud"):SetAllPoints()
			dot.middle = Style.Texture(dot, "ARTWORK", "dot")
			dot.middle:SetPoint("TOPLEFT", Look.disc.dotEdge, -Look.disc.dotEdge)
			dot.middle:SetPoint("BOTTOMRIGHT", -Look.disc.dotEdge, Look.disc.dotEdge)
			dots[i] = dot
		end
		return dots[i]
	end
	-- Where a unit is on the map, from its middle; nothing in a dungeon, where the game keeps places to itself.
	local function Spot(unit, x, y, turn)
		local north, west = UnitPosition(unit)
		if not x or type(north) == "nil" or UI.issecret(north) or UI.issecret(x) then
			return nil
		end
		local right, up = y - west, north - x
		if turn then
			right, up = right * math.cos(turn) + up * math.sin(turn), up * math.cos(turn) - right * math.sin(turn)
		end
		local reach = C_Minimap.GetViewRadius()
		if right * right + up * up > reach * reach then
			return nil
		end
		local pixels = map:GetWidth() / 2 / reach
		return right * pixels, up * pixels
	end
	local function Group()
		local count = part:Get("group") and IsInGroup() and GetNumGroupMembers() or 0
		local x, y, turn
		if count > 0 then
			x, y = UnitPosition("player")
			turn = GetCVarBool("rotateMinimap") and GetPlayerFacing() or nil
		end
		local kind = IsInRaid() and "raid" or "party"
		for i = 1, math.max(count, #dots) do
			local unit, dot = kind .. i, Dot(i)
			local right, up
			if i <= count and UnitExists(unit) and not UI.Units.IsYou(unit) and UnitIsConnected(unit) then
				right, up = Spot(unit, x, y, turn)
			end
			dot:SetShown(right ~= nil)
			if right then
				dot:ClearAllPoints()
				dot:SetPoint("CENTER", map, "CENTER", right, up)
				dot.middle:SetVertexColor(UI.Units.RingColour(unit))
			end
		end
	end

	local function Place()
		local _, instance = GetInstanceInfo()
		local land = Look.land[instance ~= "none" and "dungeon" or LANDS[C_PvP.GetZonePVPInfo() or ""] or "contested"]
		place:SetText(GetMinimapZoneText())
		place:SetTextColor(land[1], land[2], land[3])
		Signs()
	end
	local function Tick()
		time.text:SetText(GameTime_GetTime(false))
	end
	local function Update()
		local wide = part:Get("size")
		disc:SetSize(wide, wide)
		map:SetSize(wide - 2 * Look.border, wide - 2 * Look.border)
		-- The map draws its new size only when its zoom changes.
		local zoom = map:GetZoom()
		map:SetZoom(zoom > 0 and zoom - 1 or zoom + 1)
		map:SetZoom(zoom)
	end
	hooksecurefunc(cluster, "UpdateMinimapConfig", function() UI.WhenSafe("map", function()
		map:SetMaskTexture(Look.picture.round)
		Update()
	end) end)

	function part:Update()
		Update()
		local line = Look.font.label.size + Look.disc.name
		local named, timed = self:Get("zone"), self:Get("clock")
		disc:ClearAllPoints()
		disc:SetPoint("TOP", 0, named and -line or 0)
		place:SetShown(named)
		place:SetWidth(self:Get("size"))
		time:SetShown(timed)
		At(plus, 120, 0)
		At(minus, 120, 1)
		At(addons, 225, 0)
		At(tracking, 225, 1)
		addons:SetShown(list ~= nil and list:IsShown())
		tracking:SetShown(track ~= nil)
		Place()
		Tick()
		self:Size(self:Get("size"), self:Get("size") + (named and line or 0) + (timed and line or 0))
	end

	for _, event in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do
		UI.RegisterEvent(event, Place)
	end
	UI.RegisterEvent("UPDATE_PENDING_MAIL", Signs)
	C_Timer.NewTicker(0.5, Tick)

	-- The buttons come and go with the mouse.
	local over
	for _, button in ipairs(hovered) do
		button:SetAlpha(0)
	end
	local out = Look.disc.circle / 2
	C_Timer.NewTicker(0.1, function()
		local now = disc:IsMouseOver(out, -out, -out, out)
		if now ~= over then
			over = now
			for _, button in ipairs(hovered) do
				Anim.Fade(button, now and 1 or 0)
			end
		end
		Group()
	end)
end)
