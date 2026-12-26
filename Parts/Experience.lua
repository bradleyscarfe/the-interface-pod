--[[
Experience: the thin bar along the bottom of the screen. At the highest level it shows the reputation you follow.
]]

local _, UI = ...
local Style, Look, Anim, Parts = UI.Style, UI.Look, UI.Anim, UI.Parts

UI.OnLogin(function()
	local part = Parts.New("xp")
	local holder = part.holder
	holder:SetPoint("BOTTOMLEFT", UIParent, 24, 4)
	holder:SetPoint("BOTTOMRIGHT", UIParent, -24, 4)

	-- From the back: how far the rested bonus reaches, what was just gained, and what you have.
	local rested, gained, bar = Style.Bar(holder), Style.Bar(holder), Style.Bar(holder)
	rested:Colour("rested")
	gained:Colour("gained")
	gained.empty:Hide()
	bar.empty:Hide()
	gained:SetFrameLevel(rested:GetFrameLevel() + 1)
	bar:SetFrameLevel(rested:GetFrameLevel() + 2)
	gained:SetAllPoints(rested)
	bar:SetAllPoints(rested)
	local left, right = Style.LitText(holder, "number"), Style.LitText(holder, "number", "lit", "RIGHT")
	left:SetPoint("LEFT")
	right:SetPoint("RIGHT")

	local last
	local function Show(value, max, bonus, instantly)
		rested:Fill(math.min(max, value + bonus), max, true)
		gained:Fill(value, max, true)
		if last and value > last and not instantly then
			local from = last
			Anim.Run(bar, "gain", Look.motion.gain, function(t) bar:Fill(from + (value - from) * t, max, true) end)
		else
			Anim.Stop(bar, "gain")
			bar:Fill(value, max, true)
		end
		last = value
	end

	-- The bar lies between the two texts.
	local function Lay()
		local text, height = part:Get("text"), part:Get("height")
		rested:ClearAllPoints()
		rested:SetHeight(height)
		rested:SetPoint("LEFT", text and left:GetStringWidth() + Look.pad or 0, 0)
		rested:SetPoint("RIGHT", text and -right:GetStringWidth() - Look.pad or 0, 0)
	end

	local function Refresh(instantly)
		local text = part:Get("text")
		local max = UnitXPMax("player")
		if not GameRulesUtil.IsPlayerAtEffectiveMaxLevel() and max > 0 then
			local value = UnitXP("player")
			bar:Colour("experience")
			Show(value, max, GetXPExhaustion() or 0, instantly)
			left:SetText(text and UnitLevel("player") or "")
			right:SetFormattedText(text and "%.0f%%" or "", value / max * 100)
			holder:Show()
			Lay()
			return
		end
		local faction = C_Reputation.GetWatchedFactionData()
		if not faction then
			holder:Hide()
			return
		end
		local low = faction.currentReactionThreshold
		local range = math.max(1, faction.nextReactionThreshold - low)
		bar:Colour("friendly")
		Show(faction.currentStanding - low, range, 0, instantly)
		left:SetText(text and faction.name or "")
		right:SetText(text and GetText("FACTION_STANDING_LABEL" .. faction.reaction, UnitSex("player")) or "")
		holder:Show()
		Lay()
	end

	function part:Update()
		holder:SetHeight(math.max(16, self:Get("height")))
		Refresh(true)
	end

	local function Again() Refresh() end
	UI.RegisterEvent("PLAYER_XP_UPDATE", function(_, unit)
		if unit == "player" then
			Refresh()
		end
	end)
	UI.RegisterEvent("UPDATE_EXHAUSTION", function() Refresh() end)
	UI.RegisterEvent("PLAYER_LEVEL_UP", function()
		last = nil
		C_Timer.After(0.2, Again)
	end)
	UI.RegisterEvent("UPDATE_FACTION", Again)
	Parts.PutAway(StatusTrackingBarManager)
end)
