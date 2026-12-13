-- PlaneExtrasClient : défis du jour, cadeau quotidien, codes, atelier de Noël, notifications.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Config = require(ReplicatedStorage:WaitForChild("PlaneConfig"))
local remotes = ReplicatedStorage:WaitForChild("PlaneRemotes")
local sounds = SoundService:WaitForChild("SonsAvion")
local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui"):WaitForChild("PlaneUI")
local menu = gui:WaitForChild("Menu", 30)
local camera = workspace.CurrentCamera
local FONT = Enum.Font.FredokaOne
local christmas = Config.isChristmas()

local function make(className, props, parent)
	local obj = Instance.new(className)
	for k, v in pairs(props) do obj[k] = v end
	obj.Parent = parent
	return obj
end
local function corner(p, r) make("UICorner", { CornerRadius = UDim.new(0, r or 12) }, p) end
local function outline(p, t, c) make("UIStroke", { Thickness = t or 3, Color = c or Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, p) end
local function textStroke(p, t) make("UIStroke", { Thickness = t or 2, Color = Color3.fromRGB(20, 20, 40) }, p) end
local function grad(p, a, b) make("UIGradient", { Color = ColorSequence.new(a or Color3.new(1, 1, 1), b or Color3.fromRGB(190, 190, 210)), Rotation = 90 }, p) end
local function sfx(name, pitch, vol)
	local s = sounds:FindFirstChild(name)
	if not s then return end
	local c = s:Clone()
	c.PlaybackSpeed = pitch or 1
	if vol then c.Volume = vol end
	c.Parent = sounds
	c:Play()
	c.Ended:Once(function() c:Destroy() end)
end
local function press(b)
	local s = make("UIScale", { Scale = 1 }, b)
	b.MouseButton1Down:Connect(function() TweenService:Create(s, TweenInfo.new(0.08), { Scale = 0.92 }):Play() end)
	local function up() TweenService:Create(s, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play() end
	b.MouseButton1Up:Connect(up)
	b.MouseLeave:Connect(up)
end

-------------------------------------------------------------------------------
-- Petites notifications (en haut à droite)
-------------------------------------------------------------------------------
local toasts = make("Frame", { Name = "Notifs", Size = UDim2.fromOffset(300, 300), Position = UDim2.new(1, -12, 1, -110), AnchorPoint = Vector2.new(1, 1), BackgroundTransparency = 1, ZIndex = 50 }, gui)
make("UIListLayout", { Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Right, VerticalAlignment = Enum.VerticalAlignment.Bottom, SortOrder = Enum.SortOrder.LayoutOrder }, toasts)
local toastN = 0
local function toast(text, color)
	toastN += 1
	local t = make("TextLabel", { Size = UDim2.fromOffset(290, 46), BackgroundColor3 = color or Color3.fromRGB(60, 70, 140), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = text, LayoutOrder = toastN, TextTransparency = 1, BackgroundTransparency = 1 }, toasts)
	corner(t, 14)
	outline(t, 2)
	textStroke(t, 1.5)
	make("UIPadding", { PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, t)
	TweenService:Create(t, TweenInfo.new(0.25), { TextTransparency = 0, BackgroundTransparency = 0.05 }):Play()
	task.delay(3.5, function()
		local tw = TweenService:Create(t, TweenInfo.new(0.4), { TextTransparency = 1, BackgroundTransparency = 1 })
		tw:Play()
		tw.Completed:Once(function() t:Destroy() end)
	end)
end

-------------------------------------------------------------------------------
-- Panneau générique
-------------------------------------------------------------------------------
local blur = camera:FindFirstChildOfClass("BlurEffect")
local openPanels = {}
local function panel(name, title, color, w, h)
	local p = make("Frame", { Name = name, Size = UDim2.fromOffset(w, h), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = color, Visible = false, ZIndex = 10 }, gui)
	corner(p, 20)
	outline(p, 4)
	grad(p, Color3.new(1, 1, 1), Color3.fromRGB(170, 175, 215))
	local sc = make("UIScale", { Scale = 1 }, p)
	local head = make("TextLabel", { Size = UDim2.new(1, -90, 0, 44), Position = UDim2.fromOffset(20, 10), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1), Text = title, ZIndex = 11 }, p)
	textStroke(head, 2.5)
	local close = make("TextButton", { Size = UDim2.fromOffset(44, 44), Position = UDim2.new(1, -12, 0, 10), AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = Color3.fromRGB(230, 80, 80), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "X", ZIndex = 11 }, p)
	corner(close, 22)
	outline(close, 2)
	press(close)
	close.Activated:Connect(function() p.Visible = false end)
	p:GetPropertyChangedSignal("Visible"):Connect(function()
		openPanels[p] = p.Visible or nil
		local side = gui:FindFirstChild("Ameliorations")
		if side then
			if p.Visible then
				if side.Visible then side:SetAttribute("Cache", true) end
				side.Visible = false
			elseif not next(openPanels) and side:GetAttribute("Cache") then
				side:SetAttribute("Cache", nil)
				side.Visible = true
			end
		end
		if p.Visible then
			-- un seul grand panneau à la fois
			for _, other in ipairs(gui:GetChildren()) do
				if other ~= p and other:IsA("Frame") and string.sub(other.Name, 1, 7) == "Panneau" and other.Visible then
					other.Visible = false
				end
			end
			local vs = gui.AbsoluteSize
			local fit = math.min(1, (vs.X - 20) / w, (vs.Y - 20) / h)
			sc.Scale = 0.6 * fit
			TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = fit }):Play()
			sfx("Bulle", 1.4, 0.3)
		end
		if blur then
			TweenService:Create(blur, TweenInfo.new(0.25), { Size = next(openPanels) and 12 or 0 }):Play()
		end
	end)
	-- petits écrans
	local function fit()
		local vs = camera.ViewportSize
		local k = math.min(1, (vs.X - 20) / w, (vs.Y - 80) / h)
		if p.Visible then return end
		sc.Scale = k
	end
	return p, sc
end

local function tile(icon, label, color, order)
	local b = make("TextButton", { Size = UDim2.fromOffset(84, 84), BackgroundColor3 = color, Text = "", LayoutOrder = order, AutoButtonColor = true }, menu)
	corner(b, 20)
	outline(b, 3)
	grad(b)
	make("TextLabel", { Name = "Icone", Size = UDim2.new(1, -18, 0, 46), Position = UDim2.fromOffset(9, 7), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = icon, ZIndex = 2 }, b)
	local cap = make("TextLabel", { Size = UDim2.new(1, -8, 0, 20), Position = UDim2.new(0, 4, 1, -25), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = label, ZIndex = 2 }, b)
	textStroke(cap)
	local badge = make("TextLabel", { Name = "Badge", Size = UDim2.fromOffset(28, 28), Position = UDim2.new(1, -18, 0, -8), BackgroundColor3 = Color3.fromRGB(255, 60, 70), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "!", Visible = false, ZIndex = 4 }, b)
	corner(badge, 14)
	outline(badge, 2)
	press(b)
	return b, badge
end

-------------------------------------------------------------------------------
-- DÉFIS DU JOUR + CADEAU DU JOUR + CODES
-------------------------------------------------------------------------------
local defisTile, defisBadge = tile("🎯", "DÉFIS", Color3.fromRGB(255, 110, 80), 6)
local defis = panel("PanneauDefis", "🎯 DÉFIS DU JOUR", Color3.fromRGB(60, 50, 120), 600, 560)

-- cadeau du jour : 7 cases
local dailyTitle = make("TextLabel", { Size = UDim2.new(1, -40, 0, 26), Position = UDim2.fromOffset(20, 58), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 230, 140), Text = "🎁 Cadeau du jour (reviens chaque jour !)", ZIndex = 11 }, defis)
textStroke(dailyTitle)
local dayRow = make("Frame", { Size = UDim2.new(1, -40, 0, 70), Position = UDim2.fromOffset(20, 88), BackgroundTransparency = 1, ZIndex = 11 }, defis)
make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), HorizontalAlignment = Enum.HorizontalAlignment.Center }, dayRow)
local dayCells = {}
for i, r in ipairs(Config.DailyRewards) do
	local c = make("Frame", { Size = UDim2.fromOffset(72, 70), BackgroundColor3 = Color3.fromRGB(90, 80, 160), LayoutOrder = i, ZIndex = 12 }, dayRow)
	corner(c, 12)
	local st = make("UIStroke", { Thickness = 2, Color = Color3.fromRGB(30, 25, 70), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, c)
	local icon = r.stars and "⭐" or (r.force and "💪" or "💰")
	make("TextLabel", { Size = UDim2.new(1, 0, 0, 20), Position = UDim2.fromOffset(0, 3), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "Jour " .. i, ZIndex = 13 }, c)
	make("TextLabel", { Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 24), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = icon, ZIndex = 13 }, c)
	local amt = make("TextLabel", { Size = UDim2.new(1, -4, 0, 14), Position = UDim2.fromOffset(2, 54), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = Color3.fromRGB(255, 230, 140), Text = "", ZIndex = 13 }, c)
	dayCells[i] = { frame = c, stroke = st, amount = amt, reward = r }
end
local claimDaily = make("TextButton", { Size = UDim2.fromOffset(260, 44), Position = UDim2.new(0.5, 0, 0, 166), AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = Color3.fromRGB(255, 200, 60), Font = FONT, TextScaled = true, TextColor3 = Color3.fromRGB(80, 50, 0), Text = "RÉCUPÉRER !", ZIndex = 11 }, defis)
corner(claimDaily, 14)
outline(claimDaily, 3)
make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, claimDaily)
press(claimDaily)

-- 3 défis
local chTitle = make("TextLabel", { Size = UDim2.new(1, -40, 0, 26), Position = UDim2.fromOffset(20, 220), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(150, 230, 255), Text = "🎯 Défis (nouveaux chaque jour)", ZIndex = 11 }, defis)
textStroke(chTitle)
local chRows = {}
for i = 1, 3 do
	local row = make("Frame", { Size = UDim2.new(1, -40, 0, 62), Position = UDim2.fromOffset(20, 250 + (i - 1) * 68), BackgroundColor3 = Color3.fromRGB(85, 75, 160), ZIndex = 11 }, defis)
	corner(row, 12)
	local icon = make("TextLabel", { Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(8, 9), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = "", ZIndex = 12 }, row)
	local text = make("TextLabel", { Size = UDim2.new(1, -200, 0, 24), Position = UDim2.fromOffset(60, 6), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1), Text = "", ZIndex = 12 }, row)
	local bar = make("Frame", { Size = UDim2.new(1, -200, 0, 18), Position = UDim2.fromOffset(60, 36), BackgroundColor3 = Color3.fromRGB(40, 35, 80), ZIndex = 12 }, row)
	corner(bar, 9)
	local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(90, 220, 120), ZIndex = 13 }, bar)
	corner(fill, 9)
	local ptxt = make("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "", ZIndex = 14 }, bar)
	textStroke(ptxt, 1.5)
	local btn = make("TextButton", { Size = UDim2.fromOffset(120, 42), Position = UDim2.new(1, -10, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), BackgroundColor3 = Color3.fromRGB(120, 120, 150), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "", ZIndex = 12 }, row)
	corner(btn, 10)
	make("UIPadding", { PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }, btn)
	press(btn)
	chRows[i] = { icon = icon, text = text, fill = fill, ptxt = ptxt, btn = btn }
	btn.Activated:Connect(function()
		local ok, msg = remotes.ClaimChallenge:InvokeServer(i)
		toast(msg, ok and Color3.fromRGB(70, 170, 90) or Color3.fromRGB(170, 70, 70))
		if ok then sfx("Achat") end
	end)
end
local allBtn = make("TextButton", { Size = UDim2.new(1, -40, 0, 40), Position = UDim2.fromOffset(20, 456), BackgroundColor3 = Color3.fromRGB(255, 200, 60), Font = FONT, TextScaled = true, TextColor3 = Color3.fromRGB(80, 50, 0), Text = "", ZIndex = 11 }, defis)
corner(allBtn, 12)
outline(allBtn, 2)
make("UIPadding", { PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7) }, allBtn)
press(allBtn)
allBtn.Activated:Connect(function()
	local ok, msg = remotes.ClaimChallenge:InvokeServer("all")
	toast(msg, ok and Color3.fromRGB(200, 150, 40) or Color3.fromRGB(170, 70, 70))
	if ok then sfx("Record") end
end)

-- codes
local codeBox = make("TextBox", { Size = UDim2.new(1, -190, 0, 40), Position = UDim2.fromOffset(20, 506), BackgroundColor3 = Color3.fromRGB(245, 245, 255), Font = FONT, TextScaled = true, PlaceholderText = "Entre un code ici...", Text = "", TextColor3 = Color3.fromRGB(40, 40, 80), ClearTextOnFocus = false, ZIndex = 11 }, defis)
corner(codeBox, 10)
make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 10) }, codeBox)
local codeBtn = make("TextButton", { Size = UDim2.fromOffset(150, 40), Position = UDim2.new(1, -20, 0, 506), AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = Color3.fromRGB(80, 170, 255), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "🔑 VALIDER", ZIndex = 11 }, defis)
corner(codeBtn, 10)
make("UIPadding", { PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7) }, codeBtn)
press(codeBtn)
codeBtn.Activated:Connect(function()
	local ok, msg = remotes.RedeemCode:InvokeServer(codeBox.Text)
	toast(msg, ok and Color3.fromRGB(70, 170, 90) or Color3.fromRGB(170, 70, 70))
	if ok then
		sfx("Achat")
		codeBox.Text = ""
	end
end)

local function dailyState()
	local today = Config.getDay()
	local last = player:GetAttribute("S_DailyDay") or -10
	local streak = player:GetAttribute("S_Streak") or 0
	local available = last ~= today
	local nextStreak = available and ((last == today - 1) and streak + 1 or 1) or streak
	return available, nextStreak
end

local function refreshDefis()
	local unit = Config.rewardUnit(player:GetAttribute("S_BestEarn") or 0)
	local stats = player:FindFirstChild("leaderstats")
	local fUnit = Config.forceUnit(stats and stats:FindFirstChild("Force") and stats.Force.Value or 0)
	local available, nextStreak = dailyState()
	local cur = (nextStreak - 1) % #Config.DailyRewards + 1
	local claimedUpTo = available and cur - 1 or cur
	for i, c in ipairs(dayCells) do
		local r = c.reward
		local txt = r.coins and Config.formatNumber(r.coins * unit) or Config.formatNumber((r.force or 0) * fUnit)
		if r.stars then txt = txt .. " +⭐" end
		c.amount.Text = txt
		if i <= claimedUpTo then
			c.frame.BackgroundColor3 = Color3.fromRGB(70, 150, 90)
		elseif i == cur and available then
			c.frame.BackgroundColor3 = Color3.fromRGB(255, 170, 60)
		else
			c.frame.BackgroundColor3 = Color3.fromRGB(90, 80, 160)
		end
		c.stroke.Color = (i == cur) and Color3.fromRGB(255, 240, 120) or Color3.fromRGB(30, 25, 70)
		c.stroke.Thickness = (i == cur) and 4 or 2
	end
	claimDaily.Text = available and "🎁 RÉCUPÉRER (jour " .. cur .. ")" or "✅ Reviens demain !"
	claimDaily.BackgroundColor3 = available and Color3.fromRGB(255, 200, 60) or Color3.fromRGB(150, 150, 170)

	local list = Config.getDailyChallenges(Config.getDay())
	local claimed = player:GetAttribute("S_ChC") or "000"
	local ready = 0
	for i, ch in ipairs(list) do
		local row = chRows[i]
		local goal = player:GetAttribute("S_ChG" .. i) or ch.goal
		local p = player:GetAttribute("S_ChP" .. i) or 0
		row.icon.Text = ch.icon
		row.text.Text = string.format(ch.text, goal)
		row.fill.Size = UDim2.fromScale(math.clamp(goal > 0 and p / goal or 0, 0, 1), 1)
		row.ptxt.Text = Config.formatNumber(p) .. " / " .. Config.formatNumber(goal)
		if string.sub(claimed, i, i) == "1" then
			row.btn.Text = "✅ Fait"
			row.btn.BackgroundColor3 = Color3.fromRGB(110, 110, 140)
		elseif p >= goal then
			row.btn.Text = "+" .. Config.formatNumber(unit * Config.CHALLENGE_REWARD) .. " 💰"
			row.btn.BackgroundColor3 = Color3.fromRGB(80, 200, 100)
			ready += 1
		else
			row.btn.Text = Config.formatNumber(unit * Config.CHALLENGE_REWARD) .. " 💰"
			row.btn.BackgroundColor3 = Color3.fromRGB(120, 110, 170)
		end
	end
	local allDone = claimed == "111"
	local allClaimed = player:GetAttribute("S_ChAll") == true
	if allClaimed then
		allBtn.Text = "🏅 Bonus du jour récupéré, bravo !"
		allBtn.BackgroundColor3 = Color3.fromRGB(150, 150, 170)
	elseif allDone then
		allBtn.Text = "🏅 BONUS : +1 ⭐ et un objet surprise !"
		allBtn.BackgroundColor3 = Color3.fromRGB(255, 200, 60)
		ready += 1
	else
		allBtn.Text = "🏅 Fais les 3 défis : +1 ⭐ et un objet surprise"
		allBtn.BackgroundColor3 = Color3.fromRGB(170, 150, 120)
	end
	if available then ready += 1 end
	defisBadge.Visible = ready > 0
	defisBadge.Text = tostring(ready)
end
player.AttributeChanged:Connect(function(name)
	if string.sub(name, 1, 2) == "S_" then refreshDefis() end
end)
task.spawn(function()
	local stats = player:WaitForChild("leaderstats")
	refreshDefis()
	stats:WaitForChild("Force").Changed:Connect(function() if defis.Visible then refreshDefis() end end)
end)
RunService.Heartbeat:Connect(function()
	defisBadge.Rotation = math.sin(os.clock() * 6) * 12
end)

claimDaily.Activated:Connect(function()
	local ok, msg = remotes.ClaimDaily:InvokeServer()
	toast(ok and ("🎁 " .. msg) or msg, ok and Color3.fromRGB(200, 140, 40) or Color3.fromRGB(170, 70, 70))
	if ok then sfx("Record", 1.1) end
end)
defisTile.Activated:Connect(function()
	refreshDefis()
	defis.Visible = not defis.Visible
end)

-- au premier passage de la journée, on ouvre le cadeau du jour tout seul
task.spawn(function()
	while not player:GetAttribute("Loaded") do task.wait(0.5) end
	task.wait(3)
	local available = dailyState()
	local vol = gui:FindFirstChild("InfosVol")
	if available and not (vol and vol.Visible) and (player:FindFirstChild("leaderstats") and player.leaderstats.Record.Value > 0) then
		refreshDefis()
		defis.Visible = true
	end
end)

-------------------------------------------------------------------------------
-- NOËL : atelier, flocons, décor
-------------------------------------------------------------------------------
local noelFolder = workspace:WaitForChild("Monde"):WaitForChild("Lobby"):FindFirstChild("Noel")
local giftsFolder = workspace.Monde:FindFirstChild("Cadeaux")
if not christmas then
	if noelFolder then noelFolder:Destroy() end
	if giftsFolder then giftsFolder:Destroy() end
else
	local noelTile, noelBadge = tile("❄️", "NOËL", Color3.fromRGB(70, 170, 230), 7)
	local noel = panel("PanneauNoel", "🎄 ATELIER DE NOËL", Color3.fromRGB(40, 110, 80), 560, 470)
	local floc = make("TextLabel", { Size = UDim2.new(1, -40, 0, 40), Position = UDim2.fromOffset(20, 58), BackgroundColor3 = Color3.fromRGB(230, 245, 255), Font = FONT, TextScaled = true, TextColor3 = Color3.fromRGB(40, 90, 160), Text = "", ZIndex = 11 }, noel)
	corner(floc, 12)
	make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, floc)
	local info = make("TextLabel", { Size = UDim2.new(1, -40, 0, 40), Position = UDim2.fromOffset(20, 104), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextScaled = true, TextWrapped = true, TextColor3 = Color3.fromRGB(230, 255, 235), Text = "Gagne des flocons ❄️ : +1 tous les 100 m, et +3 pour chaque cadeau 🎁 attrapé en vol !", ZIndex = 11 }, noel)
	local shopRows = {}
	for i, e in ipairs(Config.EventShop) do
		local row = make("Frame", { Size = UDim2.new(1, -40, 0, 84), Position = UDim2.fromOffset(20, 152 + (i - 1) * 94), BackgroundColor3 = Color3.fromRGB(60, 140, 100), ZIndex = 11 }, noel)
		corner(row, 14)
		make("TextLabel", { Size = UDim2.fromOffset(64, 64), Position = UDim2.fromOffset(8, 10), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = e.icon, ZIndex = 12 }, row)
		local t = make("TextLabel", { Size = UDim2.new(1, -230, 0, 30), Position = UDim2.fromOffset(80, 8), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1), Text = e.name, ZIndex = 12 }, row)
		textStroke(t, 1.5)
		make("TextLabel", { Size = UDim2.new(1, -230, 0, 34), Position = UDim2.fromOffset(80, 40), BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextScaled = true, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Color3.fromRGB(220, 255, 230), Text = e.desc, ZIndex = 12 }, row)
		local b = make("TextButton", { Size = UDim2.fromOffset(130, 44), Position = UDim2.new(1, -10, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), BackgroundColor3 = Color3.fromRGB(90, 170, 230), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "❄️ " .. e.cost, ZIndex = 12 }, row)
		corner(b, 10)
		outline(b, 2)
		make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, b)
		press(b)
		shopRows[e.id] = { button = b, entry = e }
		b.Activated:Connect(function()
			local ok, msg = remotes.BuyEvent:InvokeServer(e.id)
			toast(msg, ok and Color3.fromRGB(60, 160, 110) or Color3.fromRGB(170, 70, 70))
			if ok then sfx("Achat") end
		end)
	end
	local function refreshNoel()
		local f = player:GetAttribute("S_Flocons") or 0
		floc.Text = "❄️ " .. Config.formatNumber(f) .. " flocons"
		local canBuy = false
		for id, r in pairs(shopRows) do
			local ownedPlane = false
			if r.entry.kind == "plane" then
				for o in string.gmatch(player:GetAttribute("OwnedPlanes") or "", "[^,]+") do
					if o == id then ownedPlane = true end
				end
			end
			if ownedPlane then
				r.button.Text = "✅ À toi"
				r.button.BackgroundColor3 = Color3.fromRGB(110, 130, 120)
			else
				r.button.Text = "❄️ " .. r.entry.cost
				r.button.BackgroundColor3 = f >= r.entry.cost and Color3.fromRGB(90, 200, 120) or Color3.fromRGB(90, 150, 200)
				if f >= r.entry.cost then canBuy = true end
			end
		end
		noelBadge.Visible = canBuy
	end
	player.AttributeChanged:Connect(function(n)
		if n == "S_Flocons" or n == "OwnedPlanes" then refreshNoel() end
	end)
	refreshNoel()
	noelTile.Activated:Connect(function()
		refreshNoel()
		noel.Visible = not noel.Visible
	end)
	-- le compteur de flocons en haut (à côté des pièces)
	local top = gui:WaitForChild("BarreHaut", 10)
	if top then
		local pill = make("TextLabel", { Size = UDim2.fromOffset(130, 44), LayoutOrder = 4, BackgroundColor3 = Color3.fromRGB(70, 150, 235), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "❄️ 0" }, top)
		corner(pill, 22)
		outline(pill, 3)
		make("UIStroke", { Thickness = 2, Color = Color3.fromRGB(20, 60, 120) }, pill)
		grad(pill, Color3.new(1, 1, 1), Color3.fromRGB(205, 205, 215))
		make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, pill)
		top.Size = UDim2.fromOffset(740, 48)
		local function upd() pill.Text = "❄️ " .. Config.formatNumber(player:GetAttribute("S_Flocons") or 0) end
		player:GetAttributeChangedSignal("S_Flocons"):Connect(upd)
		upd()
	end
	-- lumière qui clignote sur le sapin
	if noelFolder then
		local balls = {}
		for _, b in ipairs(noelFolder:GetDescendants()) do
			if b:IsA("BasePart") and b.Name == "Boule" then table.insert(balls, { part = b, color = b.Color, phase = math.random() * 6 }) end
		end
		RunService.Heartbeat:Connect(function()
			local t = os.clock()
			for _, b in ipairs(balls) do
				local k = (math.sin(t * 2.5 + b.phase) + 1) / 2
				b.part.Color = b.color:Lerp(Color3.new(1, 1, 1), k * 0.35)
			end
		end)
	end
	-- les cadeaux en vol tournent doucement
	if giftsFolder then
		local list = {}
		for _, g in ipairs(giftsFolder:GetChildren()) do
			if g:IsA("Model") then table.insert(list, { model = g, base = g:GetPivot(), phase = math.random() * 6 }) end
		end
		RunService.Heartbeat:Connect(function()
			local t = os.clock()
			for _, g in ipairs(list) do
				g.model:PivotTo(g.base * CFrame.new(0, math.sin(t * 1.5 + g.phase) * 0.8, 0) * CFrame.Angles(0, t * 0.8 + g.phase, 0))
			end
		end)
	end
end

-------------------------------------------------------------------------------
-- Boost "chocolat chaud" : petit compteur
-------------------------------------------------------------------------------
local boostLabel = make("TextLabel", { Size = UDim2.fromOffset(190, 36), Position = UDim2.new(0.5, 0, 0, 60), AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = Color3.fromRGB(150, 90, 50), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "", Visible = false }, gui)
corner(boostLabel, 18)
outline(boostLabel, 2)
make("UIPadding", { PaddingTop = UDim.new(0, 5), PaddingBottom = UDim.new(0, 5) }, boostLabel)
task.spawn(function()
	while true do
		local left = (player:GetAttribute("S_BoostUntil") or 0) - os.time()
		local vol = gui:FindFirstChild("InfosVol")
		boostLabel.Visible = left > 0 and not (vol and vol.Visible)
		if left > 0 then
			boostLabel.Text = string.format("☕ x2 pièces %d:%02d", left // 60, left % 60)
		end
		task.wait(1)
	end
end)

-------------------------------------------------------------------------------
-- Messages du serveur
-------------------------------------------------------------------------------
remotes.ExtrasPopup.OnClientEvent:Connect(function(kind, data)
	if kind == "challenge" then
		toast("🎯 Défi réussi : " .. data.text .. " !", Color3.fromRGB(70, 170, 90))
		sfx("Record", 1.2, 0.6)
	elseif kind == "flocons" then
		toast("❄️ +" .. data.amount .. " flocons" .. (data.gifts > 0 and (" (" .. data.gifts .. " 🎁)") or ""), Color3.fromRGB(70, 150, 220))
	elseif kind == "product" then
		toast("💰 Merci ! +" .. Config.formatNumber(data.amount) .. " pièces", Color3.fromRGB(200, 150, 40))
		sfx("Record")
	end
end)

-------------------------------------------------------------------------------
-- COMPAGNONS ORIGAMI
-------------------------------------------------------------------------------
local PetModels = require(ReplicatedStorage:WaitForChild("PetModels"))

local function rarityColor(r) return Config.PetRarityColor[r] or Color3.new(1, 1, 1) end

-- aperçu 3D d'un compagnon dans une case
local function petViewport(parent, key, size, pos, z)
	local vp = make("ViewportFrame", { Size = size, Position = pos or UDim2.new(), BackgroundTransparency = 1, Ambient = Color3.fromRGB(200, 200, 210), LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(-1, -2, -1), ZIndex = z or 13 }, parent)
	local m = PetModels.build(key)
	if m then
		m:PivotTo(CFrame.Angles(0, math.rad(-60), 0))
		m.Parent = vp
		local cam = Instance.new("Camera")
		local cf, sz = m:GetBoundingBox()
		local d = math.max(sz.X, sz.Y, sz.Z) * 0.95 + 0.3
		cam.FieldOfView = 40
		cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(d * 0.55, d * 0.45, -d * 1.1), cf.Position)
		cam.Parent = vp
		vp.CurrentCamera = cam
	end
	return vp, m
end

local petTile, petBadge = tile("🐾", "COMPAGNONS", Color3.fromRGB(120, 200, 110), 5)
local pets = panel("PanneauCompagnons", "🐾 COMPAGNONS ORIGAMI", Color3.fromRGB(60, 120, 90), 720, 540)

local bonusLabel = make("TextLabel", { Size = UDim2.new(0, 420, 0, 26), Position = UDim2.fromOffset(20, 56), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 240, 150), Text = "", ZIndex = 11 }, pets)
textStroke(bonusLabel)
local bestBtn = make("TextButton", { Size = UDim2.fromOffset(170, 34), Position = UDim2.new(1, -20, 0, 52), AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = Color3.fromRGB(255, 200, 60), Font = FONT, TextScaled = true, TextColor3 = Color3.fromRGB(80, 50, 0), Text = "⭐ Équiper les meilleurs", ZIndex = 11 }, pets)
corner(bestBtn, 10)
outline(bestBtn, 2)
make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, bestBtn)
press(bestBtn)

-- colonne des œufs
local eggCol = make("ScrollingFrame", { Size = UDim2.new(0, 250, 1, -110), Position = UDim2.fromOffset(20, 96), BackgroundColor3 = Color3.fromRGB(40, 90, 65), BackgroundTransparency = 0.2, ScrollBarThickness = 6, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 11, BorderSizePixel = 0 }, pets)
corner(eggCol, 12)
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center }, eggCol)
make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, eggCol)

-- inventaire
local inv = make("ScrollingFrame", { Size = UDim2.new(1, -310, 1, -180), Position = UDim2.fromOffset(290, 96), BackgroundColor3 = Color3.fromRGB(40, 90, 65), BackgroundTransparency = 0.2, ScrollBarThickness = 6, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 11, BorderSizePixel = 0 }, pets)
corner(inv, 12)
make("UIGridLayout", { CellSize = UDim2.fromOffset(96, 112), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder }, inv)
make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, inv)
local emptyLabel = make("TextLabel", { Size = UDim2.new(1, -330, 0, 80), Position = UDim2.fromOffset(300, 160), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextWrapped = true, TextColor3 = Color3.fromRGB(220, 255, 230), Text = "Ouvre un œuf à gauche pour avoir ton premier compagnon ! Il te suit partout et te donne des pièces et de la Force en plus.", ZIndex = 12 }, pets)

-- barre d'actions
local actions = make("Frame", { Size = UDim2.new(1, -310, 0, 64), Position = UDim2.new(0, 290, 1, -78), BackgroundColor3 = Color3.fromRGB(35, 75, 55), ZIndex = 11 }, pets)
corner(actions, 12)
local selName = make("TextLabel", { Size = UDim2.new(1, -280, 0, 26), Position = UDim2.fromOffset(10, 6), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1), Text = "Choisis un compagnon", ZIndex = 12 }, actions)
textStroke(selName, 1.5)
local selInfo = make("TextLabel", { Size = UDim2.new(1, -280, 0, 22), Position = UDim2.fromOffset(10, 36), TextWrapped = true, BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(200, 240, 210), Text = "", ZIndex = 12 }, actions)
local function actionBtn(text, color, x)
	local b = make("TextButton", { Size = UDim2.fromOffset(84, 44), Position = UDim2.new(1, x, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), BackgroundColor3 = color, Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = text, ZIndex = 12 }, actions)
	corner(b, 10)
	outline(b, 2)
	make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }, b)
	press(b)
	return b
end
local equipBtn = actionBtn("Équiper", Color3.fromRGB(80, 190, 100), -190)
local fuseBtn = actionBtn("✨ Dorer", Color3.fromRGB(230, 170, 40), -100)
local releaseBtn = actionBtn("Libérer", Color3.fromRGB(200, 80, 80), -10)

local selected
local function equippedList()
	local t = {}
	for k in string.gmatch(player:GetAttribute("S_PetEq") or "", "[^,]+") do t[k] = (t[k] or 0) + 1 end
	return t
end
local function slotCount()
	return player:GetAttribute("Pass_PlusCompagnons") and Config.PET_SLOTS_PASS or Config.PET_SLOTS
end

local cards = {}
local refreshPets
local function refreshActions()
	local owned = Config.decodePets(player:GetAttribute("S_Pets"))
	if not selected or not owned[selected] then
		selected = nil
		selName.Text = "Choisis un compagnon"
		selInfo.Text = "Clique sur une carte pour l'équiper"
		equipBtn.Visible, fuseBtn.Visible, releaseBtn.Visible = false, false, false
		return
	end
	local info, gold, id, power = Config.petInfo(selected)
	selName.Text = (gold and "✨ " or "") .. info.name .. (gold and " doré" or "")
	selName.TextColor3 = gold and Color3.fromRGB(255, 220, 90) or rarityColor(info.rarity)
	selInfo.Text = info.rarity .. " • +" .. Config.formatNumber(power) .. "% 💰💪 • x" .. owned[selected]
	local eq = equippedList()
	equipBtn.Visible = true
	equipBtn.Text = (eq[selected] or 0) > 0 and "Retirer" or "Équiper"
	equipBtn.BackgroundColor3 = (eq[selected] or 0) > 0 and Color3.fromRGB(120, 130, 150) or Color3.fromRGB(80, 190, 100)
	fuseBtn.Visible = not gold
	fuseBtn.Text = "✨ Dorer " .. math.min(owned[selected], Config.PET_FUSE_COUNT) .. "/" .. Config.PET_FUSE_COUNT
	fuseBtn.BackgroundColor3 = owned[selected] >= Config.PET_FUSE_COUNT and Color3.fromRGB(230, 170, 40) or Color3.fromRGB(130, 120, 100)
	releaseBtn.Visible = true
end

refreshPets = function()
	local owned = Config.decodePets(player:GetAttribute("S_Pets"))
	local eq = equippedList()
	local total, nEq = 0, 0
	for k, n in pairs(eq) do
		local _, _, _, p = Config.petInfo(k)
		total += (p or 0) * n
		nEq += n
	end
	local count = 0
	for _, n in pairs(owned) do count += n end
	bonusLabel.Text = "🐾 Équipés " .. nEq .. "/" .. slotCount() .. "  •  Bonus +" .. Config.formatNumber(total) .. "% 💰💪  •  " .. count .. "/" .. Config.PET_MAX
	-- tri : équipés d'abord, puis les plus forts
	local list = {}
	for k in pairs(owned) do
		local _, gold, _, p = Config.petInfo(k)
		if p then table.insert(list, { k = k, p = p, e = (eq[k] or 0) > 0 }) end
	end
	table.sort(list, function(a, b)
		if a.e ~= b.e then return a.e end
		if a.p ~= b.p then return a.p > b.p end
		return a.k < b.k
	end)
	local seen = {}
	for i, it in ipairs(list) do
		seen[it.k] = true
		local c = cards[it.k]
		if not c then
			local info, gold = Config.petInfo(it.k)
			local b = make("TextButton", { Size = UDim2.fromOffset(96, 112), BackgroundColor3 = Color3.fromRGB(70, 130, 100), Text = "", AutoButtonColor = true, ZIndex = 12 }, inv)
			corner(b, 12)
			local st = make("UIStroke", { Thickness = 3, Color = gold and Color3.fromRGB(255, 215, 80) or rarityColor(info.rarity), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
			petViewport(b, it.k, UDim2.new(1, 0, 0, 72), UDim2.fromOffset(0, 2), 13)
			local nm = make("TextLabel", { Size = UDim2.new(1, -6, 0, 16), Position = UDim2.fromOffset(3, 74), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = info.name, ZIndex = 14 }, b)
			textStroke(nm, 1)
			local pw = make("TextLabel", { Size = UDim2.new(1, -6, 0, 16), Position = UDim2.fromOffset(3, 92), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = Color3.fromRGB(255, 230, 120), Text = "", ZIndex = 14 }, b)
			textStroke(pw, 1)
			local cnt = make("TextLabel", { Size = UDim2.fromOffset(34, 20), Position = UDim2.new(1, -4, 0, 4), AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = Color3.fromRGB(30, 30, 50), BackgroundTransparency = 0.3, Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "", ZIndex = 15 }, b)
			corner(cnt, 8)
			local check = make("TextLabel", { Size = UDim2.fromOffset(24, 24), Position = UDim2.fromOffset(4, 4), BackgroundColor3 = Color3.fromRGB(80, 200, 100), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "✔", ZIndex = 15 }, b)
			corner(check, 12)
			c = { button = b, stroke = st, power = pw, count = cnt, check = check }
			cards[it.k] = c
			b.Activated:Connect(function()
				selected = it.k
				sfx("Bulle", 1.6, 0.25)
				refreshPets()
			end)
		end
		c.button.LayoutOrder = i
		c.power.Text = "+" .. Config.formatNumber(it.p) .. "%"
		c.count.Text = "x" .. owned[it.k]
		c.check.Visible = it.e
		c.button.BackgroundColor3 = (selected == it.k) and Color3.fromRGB(110, 180, 140) or Color3.fromRGB(70, 130, 100)
	end
	for k, c in pairs(cards) do
		if not seen[k] then c.button:Destroy() cards[k] = nil end
	end
	emptyLabel.Visible = #list == 0
	refreshActions()
	-- badge : un œuf est achetable et il reste de la place
	local stats = player:FindFirstChild("leaderstats")
	local coins = stats and stats:FindFirstChild("Pièces") and stats["Pièces"].Value or 0
	petBadge.Visible = nEq < slotCount() and coins >= Config.Eggs[1].cost
end

-- éclosion
local hatchGui = make("Frame", { Name = "Eclosion", Size = UDim2.new(1, 0, 1, 120), Position = UDim2.fromOffset(0, -120), BackgroundColor3 = Color3.fromRGB(10, 10, 30), BackgroundTransparency = 1, Visible = false, ZIndex = 60 }, gui)
local hatching = false
local function playHatch(egg, got)
	hatching = true
	pets.Visible = false
	hatchGui.Visible = true
	TweenService:Create(hatchGui, TweenInfo.new(0.3), { BackgroundTransparency = 0.35 }):Play()
	local n = #got
	local holders = {}
	for i = 1, n do
		local x = (i - (n + 1) / 2) * 240
		local h = make("Frame", { Size = UDim2.fromOffset(220, 260), Position = UDim2.new(0.5, x, 0.5, 0), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 61 }, hatchGui)
		local eggLbl = make("TextLabel", { Size = UDim2.fromOffset(170, 170), Position = UDim2.fromScale(0.5, 0.45), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = "🥚", ZIndex = 62 }, h)
		table.insert(holders, { frame = h, egg = eggLbl })
	end
	sfx("Bulle", 0.8, 0.5)
	-- l'œuf tremble de plus en plus
	local t0 = os.clock()
	while os.clock() - t0 < 1.6 do
		local k = (os.clock() - t0) / 1.6
		for _, h in ipairs(holders) do
			h.egg.Rotation = math.sin(os.clock() * (20 + k * 30)) * (8 + k * 18)
			h.egg.Size = UDim2.fromOffset(170 + k * 40, 170 + k * 40)
		end
		task.wait()
	end
	local best = "Commun"
	local order = { Commun = 1, Rare = 2, ["Épique"] = 3, ["Légendaire"] = 4 }
	for i, h in ipairs(holders) do
		local info = Config.Pets[got[i]]
		if order[info.rarity] > order[best] then best = info.rarity end
		h.egg.Visible = false
		local glow = make("Frame", { Size = UDim2.fromOffset(200, 200), Position = UDim2.fromScale(0.5, 0.42), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = rarityColor(info.rarity), BackgroundTransparency = 0.4, ZIndex = 61 }, h.frame)
		corner(glow, 100)
		make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }), Rotation = 0 }, glow)
		local vp = petViewport(h.frame, got[i], UDim2.fromOffset(200, 180), UDim2.fromOffset(10, 10), 63)
		local sc = make("UIScale", { Scale = 0.2 }, vp)
		TweenService:Create(sc, TweenInfo.new(0.45, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		local nm = make("TextLabel", { Size = UDim2.new(1, 0, 0, 34), Position = UDim2.fromOffset(0, 192), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = info.name, ZIndex = 63 }, h.frame)
		textStroke(nm, 2.5)
		local rr = make("TextLabel", { Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 228), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = rarityColor(info.rarity), Text = info.rarity .. " • +" .. info.power .. "%", ZIndex = 63 }, h.frame)
		textStroke(rr, 2)
		TweenService:Create(glow, TweenInfo.new(4, Enum.EasingStyle.Linear), { Rotation = 360 }):Play()
	end
	if order[best] >= 3 then
		sfx("Record", 1, 0.8)
		toast((best == "Légendaire" and "🌟 LÉGENDAIRE !!!" or "💜 Épique !"), rarityColor(best):Lerp(Color3.new(0, 0, 0), 0.3))
	else
		sfx("Achat", 1.2)
	end
	task.wait(2.3)
	TweenService:Create(hatchGui, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
	for _, h in ipairs(holders) do h.frame:Destroy() end
	task.wait(0.3)
	hatchGui.Visible = false
	hatching = false
	pets.Visible = true
end

local function hatch(egg, amount)
	if hatching then return end
	local ok, res = remotes:WaitForChild("Hatch"):InvokeServer(egg.id, amount)
	if not ok then
		toast(res, Color3.fromRGB(170, 70, 70))
		return
	end
	playHatch(egg, res)
end

local eggButtons = {}
for i, egg in ipairs(Config.Eggs) do
	local card = make("Frame", { Size = UDim2.new(1, -16, 0, 150), BackgroundColor3 = egg.color, LayoutOrder = i, ZIndex = 12 }, eggCol)
	corner(card, 12)
	outline(card, 2, egg.accent)
	grad(card, Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 210))
	local title = make("TextLabel", { Size = UDim2.new(1, -60, 0, 24), Position = UDim2.fromOffset(56, 6), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1), Text = egg.name, ZIndex = 13 }, card)
	textStroke(title, 1.5)
	make("TextLabel", { Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(6, 4), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = "🥚", ZIndex = 13 }, card)
	local cost = make("TextLabel", { Size = UDim2.new(1, -60, 0, 18), Position = UDim2.fromOffset(56, 30), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 230, 120), Text = "💰 " .. Config.formatNumber(egg.cost), ZIndex = 13 }, card)
	textStroke(cost, 1.2)
	-- les 5 compagnons possibles
	local row = make("Frame", { Size = UDim2.new(1, -12, 0, 44), Position = UDim2.fromOffset(6, 52), BackgroundTransparency = 1, ZIndex = 13 }, card)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 2), HorizontalAlignment = Enum.HorizontalAlignment.Center }, row)
	for j, e in ipairs(egg.pets) do
		local info = Config.Pets[e[1]]
		local cell = make("Frame", { Size = UDim2.fromOffset(42, 44), BackgroundColor3 = rarityColor(info.rarity), BackgroundTransparency = 0.45, LayoutOrder = j, ZIndex = 13 }, row)
		corner(cell, 8)
		petViewport(cell, e[1], UDim2.new(1, 0, 0, 32), UDim2.new(), 14)
		local pct = make("TextLabel", { Size = UDim2.new(1, 0, 0, 12), Position = UDim2.new(0, 0, 1, -12), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = e[2] .. "%", ZIndex = 15 }, cell)
		textStroke(pct, 1)
	end
	local b1 = make("TextButton", { Size = UDim2.new(0.5, -10, 0, 38), Position = UDim2.new(0, 6, 1, -44), BackgroundColor3 = Color3.fromRGB(80, 190, 100), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "Ouvrir x1", ZIndex = 13 }, card)
	local b3 = make("TextButton", { Size = UDim2.new(0.5, -10, 0, 38), Position = UDim2.new(0.5, 4, 1, -44), BackgroundColor3 = Color3.fromRGB(70, 150, 230), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "Ouvrir x3", ZIndex = 13 }, card)
	for _, b in ipairs({ b1, b3 }) do
		corner(b, 10)
		outline(b, 2)
		make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, b)
		press(b)
	end
	b1.Activated:Connect(function() hatch(egg, 1) end)
	b3.Activated:Connect(function() hatch(egg, 3) end)
	eggButtons[egg.id] = { b1 = b1, b3 = b3, egg = egg }
end

local function refreshEggs()
	local stats = player:FindFirstChild("leaderstats")
	local coins = stats and stats:FindFirstChild("Pièces") and stats["Pièces"].Value or 0
	for _, e in pairs(eggButtons) do
		e.b1.BackgroundColor3 = coins >= e.egg.cost and Color3.fromRGB(80, 190, 100) or Color3.fromRGB(130, 130, 140)
		e.b3.BackgroundColor3 = coins >= e.egg.cost * 3 and Color3.fromRGB(70, 150, 230) or Color3.fromRGB(130, 130, 140)
	end
end

equipBtn.Activated:Connect(function()
	if not selected then return end
	local ok, msg = remotes.PetEquip:InvokeServer(selected)
	if not ok and msg then toast(msg, Color3.fromRGB(170, 70, 70)) end
end)
fuseBtn.Activated:Connect(function()
	if not selected then return end
	local ok, res = remotes.PetFuse:InvokeServer(selected)
	if ok then
		selected = res
		sfx("Record", 1.2)
		toast("✨ Compagnon doré : bonus x" .. Config.PET_GOLD_FACTOR .. " !", Color3.fromRGB(200, 150, 40))
	else
		toast(res, Color3.fromRGB(170, 70, 70))
	end
end)
local releaseConfirm = 0
releaseBtn.Activated:Connect(function()
	if not selected then return end
	if os.clock() - releaseConfirm > 3 then
		releaseConfirm = os.clock()
		releaseBtn.Text = "Sûr ?"
		task.delay(3, function() releaseBtn.Text = "Libérer" end)
		return
	end
	releaseConfirm = 0
	releaseBtn.Text = "Libérer"
	remotes.PetRelease:InvokeServer(selected)
end)
bestBtn.Activated:Connect(function()
	remotes.PetEquipBest:InvokeServer()
	sfx("Achat", 1.3, 0.4)
end)

petTile.Activated:Connect(function()
	refreshPets()
	refreshEggs()
	pets.Visible = not pets.Visible
end)
player.AttributeChanged:Connect(function(n)
	if n == "S_Pets" or n == "S_PetEq" or n == "Pass_PlusCompagnons" then refreshPets() end
end)
task.spawn(function()
	local stats = player:WaitForChild("leaderstats")
	local coins = stats:WaitForChild("Pièces")
	refreshPets()
	refreshEggs()
	coins.Changed:Connect(function()
		refreshEggs()
		local eq = 0
		for _ in string.gmatch(player:GetAttribute("S_PetEq") or "", "[^,]+") do eq += 1 end
		petBadge.Visible = eq < slotCount() and coins.Value >= Config.Eggs[1].cost
	end)
end)

-- l'œuf géant du lobby ouvre le panneau
local nid = workspace.Monde:WaitForChild("Lobby"):FindFirstChild("NidCompagnons")
if nid then
	local prompt = nid:FindFirstChildWhichIsA("ProximityPrompt", true)
	if prompt then
		prompt.Triggered:Connect(function()
			refreshPets()
			refreshEggs()
			pets.Visible = true
		end)
	end
	local eggs = {}
	for _, d in ipairs(nid:GetDescendants()) do
		if d:IsA("Model") and d:GetAttribute("Oeuf") then table.insert(eggs, { m = d, base = d:GetPivot(), ph = math.random() * 6 }) end
	end
	RunService.Heartbeat:Connect(function()
		local t = os.clock()
		for _, e in ipairs(eggs) do
			e.m:PivotTo(e.base * CFrame.new(0, math.sin(t * 1.4 + e.ph) * 0.4, 0) * CFrame.Angles(0, t * 0.5 + e.ph, math.sin(t * 2 + e.ph) * 0.06))
		end
	end)
end

-------------------------------------------------------------------------------
-- STYLE : traînées colorées derrière l'avion
-------------------------------------------------------------------------------
local styleTile, styleBadge = tile("🌈", "STYLE", Color3.fromRGB(230, 110, 200), 9)
local style = panel("PanneauStyle", "🌈 TRAÎNÉES D'AVION", Color3.fromRGB(120, 60, 130), 560, 520)
local styleList = make("ScrollingFrame", { Size = UDim2.new(1, -40, 1, -80), Position = UDim2.fromOffset(20, 62), BackgroundTransparency = 1, ScrollBarThickness = 6, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 11, BorderSizePixel = 0 }, style)
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, styleList)
local function trailSeq(t)
	if t.rainbow then
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)), ColorSequenceKeypoint.new(0.2, Color3.fromRGB(255, 180, 60)),
			ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 240, 90)), ColorSequenceKeypoint.new(0.6, Color3.fromRGB(90, 230, 120)),
			ColorSequenceKeypoint.new(0.8, Color3.fromRGB(80, 170, 255)), ColorSequenceKeypoint.new(1, Color3.fromRGB(170, 90, 255)),
		})
	end
	return ColorSequence.new(t.c1, t.c2)
end
local styleRows = {}
for i, t in ipairs(Config.Trails) do
	local row = make("Frame", { Size = UDim2.new(1, -10, 0, 64), BackgroundColor3 = Color3.fromRGB(90, 50, 110), LayoutOrder = i, ZIndex = 12 }, styleList)
	corner(row, 12)
	local bar = make("Frame", { Size = UDim2.fromOffset(120, 22), Position = UDim2.fromOffset(12, 21), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 13 }, row)
	corner(bar, 11)
	make("UIGradient", { Color = trailSeq(t), Transparency = NumberSequence.new(0, 0.15) }, bar)
	local nm = make("TextLabel", { Size = UDim2.new(1, -300, 0, 30), Position = UDim2.fromOffset(146, 17), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1), Text = t.name, ZIndex = 13 }, row)
	textStroke(nm, 1.5)
	local b = make("TextButton", { Size = UDim2.fromOffset(140, 44), Position = UDim2.new(1, -10, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), BackgroundColor3 = Color3.fromRGB(80, 190, 100), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "", ZIndex = 13 }, row)
	corner(b, 10)
	outline(b, 2)
	make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }, b)
	press(b)
	b.Activated:Connect(function()
		local ok, msg = remotes:WaitForChild("BuyTrail"):InvokeServer(t.id)
		toast(msg or "?", ok and Color3.fromRGB(170, 80, 170) or Color3.fromRGB(170, 70, 70))
		if ok then sfx("Achat") end
	end)
	styleRows[t.id] = { button = b, trail = t }
end
local function refreshStyle()
	local owned = {}
	for o in string.gmatch(player:GetAttribute("S_Trails") or "Blanc", "[^,]+") do owned[o] = true end
	owned.Blanc = true
	if player:GetAttribute("Pass_VIP") then owned.Or = true end
	local cur = player:GetAttribute("S_Trail") or "Blanc"
	local stats = player:FindFirstChild("leaderstats")
	local coins = stats and stats:FindFirstChild("Pièces") and stats["Pièces"].Value or 0
	local canBuy = false
	for id, r in pairs(styleRows) do
		if cur == id then
			r.button.Text = "✔ Équipée"
			r.button.BackgroundColor3 = Color3.fromRGB(120, 120, 150)
		elseif owned[id] then
			r.button.Text = "Équiper"
			r.button.BackgroundColor3 = Color3.fromRGB(80, 190, 100)
		elseif r.trail.vip then
			r.button.Text = "👑 VIP"
			r.button.BackgroundColor3 = Color3.fromRGB(200, 160, 40)
		else
			r.button.Text = "💰 " .. Config.formatNumber(r.trail.cost)
			r.button.BackgroundColor3 = coins >= r.trail.cost and Color3.fromRGB(230, 120, 210) or Color3.fromRGB(130, 110, 140)
			if coins >= r.trail.cost then canBuy = true end
		end
	end
	styleBadge.Visible = canBuy
end
styleTile.Activated:Connect(function()
	refreshStyle()
	style.Visible = not style.Visible
end)
player.AttributeChanged:Connect(function(n)
	if n == "S_Trails" or n == "S_Trail" or n == "Pass_VIP" then refreshStyle() end
end)
task.spawn(function()
	local coins = player:WaitForChild("leaderstats"):WaitForChild("Pièces")
	refreshStyle()
	coins.Changed:Connect(refreshStyle)
end)

-- applique la traînée choisie sur l'avion en vol
workspace.ChildAdded:Connect(function(c)
	if not (c:IsA("Model") and c:GetAttribute("EnVol")) then return end
	task.wait()
	local t = Config.getTrail(player:GetAttribute("S_Trail") or "Blanc")
	local seq = trailSeq(t)
	for _, tr in ipairs(c:GetDescendants()) do
		if tr:IsA("Trail") then tr.Color = seq end
	end
	if t.id ~= "Blanc" and c.PrimaryPart then
		-- grand ruban coloré au centre
		local root = c.PrimaryPart
		local cf, size = c:GetBoundingBox()
		local back = root.CFrame:PointToObjectSpace(cf * Vector3.new(0, 0, size.Z * 0.45))
		local a0 = make("Attachment", { Position = back + Vector3.new(0, 0.3, 0) }, root)
		local a1 = make("Attachment", { Position = back - Vector3.new(0, 0.3, 0) }, root)
		make("Trail", { Attachment0 = a0, Attachment1 = a1, Lifetime = 0.45, MinLength = 0.1, FaceCamera = true, LightEmission = 0.5, Color = seq, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) }), WidthScale = NumberSequence.new(0.7, 0) }, root)
		if t.id == "Or" or t.id == "Galaxie" or t.id == "ArcEnCiel" then
			make("ParticleEmitter", { Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = seq, Size = NumberSequence.new(0.6, 0), Rate = 40, Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(180, 180), LightEmission = 0.8 }, a0)
		end
	end
end)

-------------------------------------------------------------------------------
-- ROUE DE LA CHANCE
-------------------------------------------------------------------------------
local MarketplaceService = game:GetService("MarketplaceService")
local wheelTile, wheelBadge = tile("🎡", "ROUE", Color3.fromRGB(255, 150, 60), 5)
local wheel = panel("PanneauRoue", "🎡 ROUE DE LA CHANCE", Color3.fromRGB(70, 60, 150), 520, 600)
local WHEEL = 360
local wheelBase = make("Frame", { Size = UDim2.fromOffset(WHEEL + 16, WHEEL + 16), Position = UDim2.new(0.5, 0, 0, 70), AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = Color3.fromRGB(255, 220, 90), ZIndex = 11 }, wheel)
corner(wheelBase, 999)
outline(wheelBase, 4)
local disk = make("Frame", { Size = UDim2.fromOffset(WHEEL, WHEEL), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 12, ClipsDescendants = false }, wheelBase)
corner(disk, 999)
local SEG = 360 / #Config.Wheel
for i, s in ipairs(Config.Wheel) do
	local a0 = (i - 1) * SEG - SEG / 2
	for k = 0, SEG - 1, 3 do
		local holder = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Rotation = a0 + k + 1.5, ZIndex = 12 }, disk)
		make("Frame", { Size = UDim2.new(0, 11, 0.5, -2), Position = UDim2.new(0.5, -5, 0, 2), BackgroundColor3 = (i % 2 == 0) and s.color:Lerp(Color3.new(1, 1, 1), 0.12) or s.color, BorderSizePixel = 0, ZIndex = 12 }, holder)
	end
	-- séparateur
	local sep = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Rotation = a0, ZIndex = 13 }, disk)
	make("Frame", { Size = UDim2.new(0, 3, 0.5, 0), Position = UDim2.new(0.5, -1, 0, 0), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, ZIndex = 13 }, sep)
	-- icône + texte
	local lab = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Rotation = (i - 1) * SEG, ZIndex = 14 }, disk)
	make("TextLabel", { Size = UDim2.fromOffset(50, 50), Position = UDim2.new(0.5, 0, 0, 40), AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = s.icon, ZIndex = 15 }, lab)
	local t = make("TextLabel", { Size = UDim2.fromOffset(88, 20), Position = UDim2.new(0.5, 0, 0, 14), AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = s.text, ZIndex = 15 }, lab)
	textStroke(t, 1.5)
end
local hub = make("Frame", { Size = UDim2.fromOffset(60, 60), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(255, 220, 90), ZIndex = 16 }, wheelBase)
corner(hub, 999)
outline(hub, 3)
make("TextLabel", { Size = UDim2.fromScale(0.7, 0.7), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = "✈️", ZIndex = 17 }, hub)
-- flèche en haut
local pointer = make("TextLabel", { Size = UDim2.fromOffset(50, 50), Position = UDim2.new(0.5, 0, 0, 46), AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = "🔻", ZIndex = 18 }, wheel)

local spinBtn = make("TextButton", { Size = UDim2.fromOffset(300, 56), Position = UDim2.new(0.5, 0, 0, 462), AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = Color3.fromRGB(80, 200, 100), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "TOURNER !", ZIndex = 11 }, wheel)
corner(spinBtn, 16)
outline(spinBtn, 3)
textStroke(spinBtn, 2)
make("UIPadding", { PaddingTop = UDim.new(0, 9), PaddingBottom = UDim.new(0, 9) }, spinBtn)
press(spinBtn)
local buyBtn = make("TextButton", { Size = UDim2.fromOffset(300, 40), Position = UDim2.new(0.5, 0, 0, 528), AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = Color3.fromRGB(60, 160, 240), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "🎡 +" .. Config.SpinProduct.spins .. " tours  •  " .. Config.SpinProduct.price .. " R$", ZIndex = 11 }, wheel)
corner(buyBtn, 12)
outline(buyBtn, 2)
make("UIPadding", { PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7) }, buyBtn)
press(buyBtn)
buyBtn.Activated:Connect(function()
	if Config.SpinProduct.id == 0 then
		toast("🔒 Bientôt disponible !", Color3.fromRGB(120, 120, 160))
	else
		MarketplaceService:PromptProductPurchase(player, Config.SpinProduct.id)
	end
end)

local spinning = false
local function wheelState()
	local left = (player:GetAttribute("S_WheelNext") or 0) - os.time()
	local extra = player:GetAttribute("S_Spins") or 0
	return left <= 0, left, extra
end
local function refreshWheel()
	local free, left, extra = wheelState()
	if spinning then return end
	if free then
		spinBtn.Text = "🎁 TOURNER (gratuit)"
		spinBtn.BackgroundColor3 = Color3.fromRGB(80, 200, 100)
	elseif extra > 0 then
		spinBtn.Text = "🎡 TOURNER (" .. extra .. " tour" .. (extra > 1 and "s" or "") .. ")"
		spinBtn.BackgroundColor3 = Color3.fromRGB(80, 200, 100)
	else
		spinBtn.Text = string.format("⏳ Gratuit dans %dh%02d", left // 3600, (left % 3600) // 60)
		spinBtn.BackgroundColor3 = Color3.fromRGB(130, 130, 160)
	end
	wheelBadge.Visible = free or extra > 0
end
task.spawn(function()
	while true do
		refreshWheel()
		task.wait(1)
	end
end)

spinBtn.Activated:Connect(function()
	if spinning then return end
	local free, _, extra = wheelState()
	if not free and extra <= 0 then return end
	spinning = true
	spinBtn.Text = "🎡 ..."
	local ok, index, text = remotes:WaitForChild("Spin"):InvokeServer()
	if not ok then
		spinning = false
		toast(index or "?", Color3.fromRGB(170, 70, 70))
		return
	end
	local start = disk.Rotation % 360
	disk.Rotation = start
	local target = start - (start % 360) + 360 * 6 + (360 - (index - 1) * SEG) % 360 + math.random(-14, 14)
	local tw = TweenService:Create(disk, TweenInfo.new(4.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Rotation = target })
	tw:Play()
	-- petit "tic" à chaque case
	local last = math.floor(disk.Rotation / SEG)
	local conn = RunService.RenderStepped:Connect(function()
		local cur = math.floor((disk.Rotation + SEG / 2) / SEG)
		if cur ~= last then
			last = cur
			sfx("Piece", 1.6, 0.15)
			pointer.Rotation = -18
			TweenService:Create(pointer, TweenInfo.new(0.12), { Rotation = 0 }):Play()
		end
	end)
	tw.Completed:Wait()
	conn:Disconnect()
	local seg = Config.Wheel[index]
	sfx(index == #Config.Wheel and "Record" or "Achat", 1, 0.7)
	toast(seg.icon .. " " .. text, seg.color:Lerp(Color3.new(0, 0, 0), 0.35))
	if index == #Config.Wheel then
		toast("💎 JACKPOT !!!", Color3.fromRGB(200, 60, 160))
	end
	spinning = false
	refreshWheel()
end)
wheelTile.Activated:Connect(function()
	refreshWheel()
	wheel.Visible = not wheel.Visible
end)

-------------------------------------------------------------------------------
-- SUCCÈS (bouton dans le panneau DÉFIS)
-------------------------------------------------------------------------------
local ach = panel("PanneauSucces", "🏆 SUCCÈS", Color3.fromRGB(150, 110, 40), 600, 560)
local achList = make("ScrollingFrame", { Size = UDim2.new(1, -40, 1, -80), Position = UDim2.fromOffset(20, 62), BackgroundTransparency = 1, ScrollBarThickness = 6, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ZIndex = 11, BorderSizePixel = 0 }, ach)
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, achList)
local achBtn = make("TextButton", { Size = UDim2.fromOffset(150, 40), Position = UDim2.new(1, -66, 0, 12), AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = Color3.fromRGB(255, 200, 60), Font = FONT, TextScaled = true, TextColor3 = Color3.fromRGB(80, 50, 0), Text = "🏆 SUCCÈS", ZIndex = 11 }, defis)
corner(achBtn, 12)
outline(achBtn, 2)
make("UIPadding", { PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }, achBtn)
press(achBtn)
local function rewardText(r)
	local t = {}
	if r.stars then table.insert(t, "+" .. r.stars .. " ⭐") end
	if r.spins then table.insert(t, "+" .. r.spins .. " 🎡") end
	if r.coins then table.insert(t, "💰 x" .. r.coins) end
	return table.concat(t, " ")
end
local achRows = {}
for i, a in ipairs(Config.Achievements) do
	local row = make("Frame", { Size = UDim2.new(1, -10, 0, 62), BackgroundColor3 = Color3.fromRGB(120, 85, 30), LayoutOrder = i, ZIndex = 12 }, achList)
	corner(row, 12)
	make("TextLabel", { Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(8, 9), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = a.icon, ZIndex = 13 }, row)
	local tx = make("TextLabel", { Size = UDim2.new(1, -210, 0, 24), Position = UDim2.fromOffset(60, 6), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1), Text = a.text, ZIndex = 13 }, row)
	textStroke(tx, 1.5)
	local bar = make("Frame", { Size = UDim2.new(1, -210, 0, 18), Position = UDim2.fromOffset(60, 36), BackgroundColor3 = Color3.fromRGB(70, 50, 20), ZIndex = 13 }, row)
	corner(bar, 9)
	local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(255, 210, 70), ZIndex = 14 }, bar)
	corner(fill, 9)
	local pt = make("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "", ZIndex = 15 }, bar)
	textStroke(pt, 1.2)
	local b = make("TextButton", { Size = UDim2.fromOffset(130, 42), Position = UDim2.new(1, -10, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), BackgroundColor3 = Color3.fromRGB(130, 110, 90), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "", ZIndex = 13 }, row)
	corner(b, 10)
	make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }, b)
	press(b)
	b.Activated:Connect(function()
		local ok, msg = remotes:WaitForChild("ClaimAchievement"):InvokeServer(a.id)
		toast(msg or "?", ok and Color3.fromRGB(190, 140, 40) or Color3.fromRGB(170, 70, 70))
		if ok then sfx("Record", 1.2, 0.6) end
	end)
	achRows[a.id] = { row = row, fill = fill, pt = pt, button = b, a = a }
end
local function refreshAch()
	local done = {}
	for d in string.gmatch(player:GetAttribute("S_Ach") or "", "[^,]+") do done[d] = true end
	local ready = 0
	for i, a in ipairs(Config.Achievements) do
		local r = achRows[a.id]
		local v = Config.achievementValue(player, a.stat)
		r.fill.Size = UDim2.fromScale(math.clamp(v / a.goal, 0, 1), 1)
		r.pt.Text = Config.formatNumber(math.min(v, a.goal)) .. " / " .. Config.formatNumber(a.goal)
		if done[a.id] then
			r.button.Text = "✅ Fait"
			r.button.BackgroundColor3 = Color3.fromRGB(110, 110, 120)
			r.row.LayoutOrder = 1000 + i
		elseif v >= a.goal then
			r.button.Text = rewardText(a.reward)
			r.button.BackgroundColor3 = Color3.fromRGB(80, 200, 100)
			r.row.LayoutOrder = i - 100
			ready += 1
		else
			r.button.Text = rewardText(a.reward)
			r.button.BackgroundColor3 = Color3.fromRGB(130, 110, 90)
			r.row.LayoutOrder = i
		end
	end
	achBtn.Text = ready > 0 and ("🏆 SUCCÈS (" .. ready .. ")") or "🏆 SUCCÈS"
	if ready > 0 then defisBadge.Visible = true end
end
achBtn.Activated:Connect(function()
	refreshAch()
	ach.Visible = true
end)
player.AttributeChanged:Connect(function(n)
	if string.sub(n, 1, 2) == "S_" or n == "Items" or n == "OwnedPlanes" or n == "Rebirths" then task.defer(refreshAch) end
end)
task.spawn(function()
	local rec = player:WaitForChild("leaderstats"):WaitForChild("Record")
	refreshAch()
	rec.Changed:Connect(refreshAch)
end)

remotes.ExtrasPopup.OnClientEvent:Connect(function(kind, data)
	if kind == "spins" then
		toast("🎡 Merci ! +" .. data.amount .. " tours de roue", Color3.fromRGB(200, 120, 40))
		sfx("Record")
	end
end)

-- ordre des tuiles du menu
do
	local order = { AVIONS = 1, ["AMÉLIO"] = 2, COMPAGNONS = 3, STYLE = 4, ROUE = 5, ["DÉFIS"] = 6, RENAISSANCE = 7, COLLECTION = 8, BOUTIQUE = 9, ["NOËL"] = 10 }
	local function apply()
		for _, b in ipairs(menu:GetChildren()) do
			if b:IsA("GuiButton") then
				for _, l in ipairs(b:GetChildren()) do
					if l:IsA("TextLabel") and order[l.Text] then b.LayoutOrder = order[l.Text] end
				end
			end
		end
	end
	apply()
	task.delay(2, apply)
	-- 9 tuiles : 5 rangées, le menu doit être un peu plus haut
	menu.Size = UDim2.fromOffset(180, 470)
	menu.AnchorPoint = Vector2.new(0, 0)
	menu.Position = UDim2.new(0, 10, 0, 62)
end

-------------------------------------------------------------------------------
-- Les compagnons suivent leur joueur (et volent à côté de l'avion pendant un lancer)
-------------------------------------------------------------------------------
local petFolder = Instance.new("Folder")
petFolder.Name = "CompagnonsVisibles"
petFolder.Parent = workspace
local followers = {} -- [player] = { key = string, list = { {model, parts, offsets, cf} } }
local flightPlane
workspace.ChildAdded:Connect(function(c)
	if c:IsA("Model") and c:GetAttribute("EnVol") then flightPlane = c end
end)

local PET_SCALE = 1.25
local function buildFollower(key)
	local m = PetModels.build(key)
	if not m then return nil end
	m:ScaleTo(PET_SCALE)
	local parts, offsets, wings = {}, {}, {}
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			table.insert(parts, p)
			table.insert(offsets, p.CFrame)
			wings[#parts] = p:GetAttribute("Wing") and { side = p:GetAttribute("Wing"), hinge = p:GetAttribute("Hinge") * PET_SCALE } or false
		end
	end
	m.Parent = petFolder
	return { model = m, parts = parts, offsets = offsets, wings = wings, cf = nil, ph = math.random() * 6, fly = (Config.Pets[(string.gsub(key, "%*", ""))] or {}).kind }
end

local FLYERS = { bird = true, butterfly = true, owl = true, swan = true, dragon = true, phoenix = true, crane = true, unicorn = true }

local function syncFollowers(p)
	local key = p:GetAttribute("S_PetEq") or ""
	local f = followers[p]
	if f and f.key == key then return end
	if f then
		for _, it in ipairs(f.list) do it.model:Destroy() end
	end
	f = { key = key, list = {} }
	for k in string.gmatch(key, "[^,]+") do
		local it = buildFollower(k)
		if it then table.insert(f.list, it) end
	end
	followers[p] = f
end

local function watch(p)
	syncFollowers(p)
	p:GetAttributeChangedSignal("S_PetEq"):Connect(function() syncFollowers(p) end)
end
Players.PlayerAdded:Connect(watch)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(watch, p) end
Players.PlayerRemoving:Connect(function(p)
	local f = followers[p]
	if f then for _, it in ipairs(f.list) do it.model:Destroy() end end
	followers[p] = nil
end)

-- places autour du joueur (derrière, en arc)
local SLOTS_WALK = { Vector3.new(-3.8, 0, 2.5), Vector3.new(3.8, 0, 2.5), Vector3.new(0, 0, 6), Vector3.new(-7, 0.3, 4.5), Vector3.new(7, 0.3, 4.5) }
local SLOTS_FLY = { Vector3.new(-9, 0, 0), Vector3.new(9, 0, 0), Vector3.new(0, -6, -3), Vector3.new(-15, 2, 3), Vector3.new(15, 2, 3) }
local lastPlanePos, flyDir = nil, Vector3.new(1, 0, 0)

RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	local allParts, allCF = {}, {}
	for p, f in pairs(followers) do
		local char = p.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local anchor, flying = nil, false
		if p == player and flightPlane and flightPlane.Parent and flightPlane.PrimaryPart then
			local pp = flightPlane.PrimaryPart.Position
			if lastPlanePos and (pp - lastPlanePos).Magnitude > 0.05 then
				flyDir = flyDir:Lerp((pp - lastPlanePos).Unit, 0.2)
			end
			lastPlanePos = pp
			anchor = CFrame.lookAt(pp, pp + flyDir)
			flying = true
		elseif hrp then
			anchor = hrp.CFrame
			if p == player then lastPlanePos, flyDir = nil, Vector3.new(1, 0, 0) end
		end
		if anchor then
			local look = anchor.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			if flat.Magnitude < 0.05 then flat = Vector3.new(0, 0, -1) end
			local base = flying and anchor or CFrame.lookAt(anchor.Position, anchor.Position + flat)
			for i, it in ipairs(f.list) do
				local slot = (flying and SLOTS_FLY or SLOTS_WALK)[i] or Vector3.new(0, 0, 3 + i * 2)
				local air = FLYERS[it.fly]
				local hover = flying and 0 or ((air and 1.2 or 0.2) + math.abs(math.sin(t * (air and 2 or 6) + it.ph)) * (air and 0.6 or 1.0))
				if not flying and not air then hover -= 1.7 end
				local target = base * CFrame.new(slot + Vector3.new(0, hover, 0))
				if not it.cf or (it.cf.Position - target.Position).Magnitude > 120 then
					it.cf = target
				else
					local k = 1 - math.exp(-dt * (flying and 14 or 7))
					local pos = it.cf.Position:Lerp(target.Position, k)
					local dir = target.Position - it.cf.Position
					local face = (dir.Magnitude > 0.3) and dir.Unit or base.LookVector
					if flying then face = base.LookVector end
					local want = CFrame.lookAt(pos, pos + face)
					it.cf = it.cf:Lerp(want, k)
					it.cf = CFrame.new(pos) * it.cf.Rotation
				end
				local flap = math.sin(t * (flying and 14 or 8) + it.ph) * 0.6
				for j, part in ipairs(it.parts) do
					local w = it.wings[j]
					local off = it.offsets[j]
					if w then
						local h = CFrame.new(w.hinge)
						off = h * CFrame.Angles(0, 0, w.side * flap) * h:Inverse() * off
					end
					table.insert(allParts, part)
					table.insert(allCF, it.cf * off)
				end
			end
		end
	end
	if #allParts > 0 then
		workspace:BulkMoveTo(allParts, allCF, Enum.BulkMoveMode.FireCFrameChanged)
	end
end)
