-- PlaneClient : l'interface, la jauge de lancer et le vol de l'avion.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local Config = require(ReplicatedStorage:WaitForChild("PlaneConfig"))
local remotes = ReplicatedStorage:WaitForChild("PlaneRemotes")
local sounds = game:GetService("SoundService"):WaitForChild("SonsAvion")

-- Joue un son (une copie, pour pouvoir en superposer plusieurs)
local function sfx(name, pitch, volume)
	local s = sounds:FindFirstChild(name)
	if not s then return end
	local c = s:Clone()
	c.PlaybackSpeed = pitch or 1
	if volume then c.Volume = volume end
	c.Parent = sounds
	c:Play()
	c.Ended:Once(function() c:Destroy() end)
	task.delay(8, function() if c.Parent then c:Destroy() end end)
end
local windSound = sounds:WaitForChild("Vent")
local planesFolder = ReplicatedStorage:WaitForChild("Planes")
local monde = workspace:WaitForChild("Monde")
local lobby = monde:WaitForChild("Lobby")
local padsFolder = lobby:WaitForChild("TapisEntrainement")
local hangar = lobby:WaitForChild("Hangar")
local launchPoint = monde:WaitForChild("TourDeLancement"):WaitForChild("LaunchPoint")
local ringFolder = monde:WaitForChild("Anneaux")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

-------------------------------------------------------------------------------
-- Petite aide pour créer l'interface
-------------------------------------------------------------------------------
local function make(className, props, parent)
	local obj = Instance.new(className)
	for k, v in pairs(props) do
		obj[k] = v
	end
	obj.Parent = parent
	return obj
end

local function corner(parent, r)
	make("UICorner", { CornerRadius = UDim.new(0, r or 12) }, parent)
end

local function stroke(parent, thickness)
	make("UIStroke", { Thickness = thickness or 2, Color = Color3.fromRGB(30, 30, 50) }, parent)
end

local FONT = Enum.Font.FredokaOne

-- Dégradé léger (donne du relief aux boutons et panneaux)
local function gradient(parent, top, bottom)
	make("UIGradient", {
		Color = ColorSequence.new(top or Color3.new(1, 1, 1), bottom or Color3.fromRGB(190, 190, 205)),
		Rotation = 90,
	}, parent)
end

-- Petit effet "enfoncé" quand on clique sur un bouton
local function pressAnim(button)
	local scale = make("UIScale", { Scale = 1 }, button)
	button.MouseButton1Down:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.08), { Scale = 0.92 }):Play()
	end)
	local function release()
		TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	button.MouseButton1Up:Connect(release)
	button.MouseLeave:Connect(release)
	button.MouseEnter:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 1.05 }):Play()
	end)
end

-------------------------------------------------------------------------------
-- Effets visuels (particules)
-------------------------------------------------------------------------------
local effectsFolder = Instance.new("Folder")
effectsFolder.Name = "PlaneEffects"
effectsFolder.Parent = workspace

local function burst(position, colors, count, speed, size, lifetime)
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(1, 1, 1)
	holder.Position = position
	holder.Parent = effectsFolder
	local emitter = Instance.new("ParticleEmitter")
	local keypoints = {}
	for i, c in ipairs(colors) do
		table.insert(keypoints, ColorSequenceKeypoint.new((i - 1) / math.max(#colors - 1, 1), c))
	end
	if #keypoints == 1 then
		table.insert(keypoints, ColorSequenceKeypoint.new(1, colors[1]))
	end
	emitter.Color = ColorSequence.new(keypoints)
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.LightEmission = 0.6
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size or 1.2), NumberSequenceKeypoint.new(1, 0) })
	emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	emitter.Lifetime = NumberRange.new((lifetime or 1) * 0.6, lifetime or 1)
	emitter.Speed = NumberRange.new((speed or 20) * 0.5, speed or 20)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 3
	emitter.RotSpeed = NumberRange.new(-200, 200)
	emitter.Rate = 0
	emitter.Parent = holder
	emitter:Emit(count or 30)
	task.delay((lifetime or 1) + 0.5, function()
		holder:Destroy()
	end)
end

local CONFETTI = {
	Color3.fromRGB(255, 90, 90),
	Color3.fromRGB(255, 220, 70),
	Color3.fromRGB(90, 220, 120),
	Color3.fromRGB(80, 170, 255),
	Color3.fromRGB(220, 120, 255),
}

local shakeUntil = 0
local function shake(duration)
	shakeUntil = os.clock() + duration
end

local gui = make("ScreenGui", { Name = "PlaneUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))

-- Stats en haut à gauche
local statsFrame = make("Frame", { Size = UDim2.fromOffset(230, 112), Position = UDim2.fromOffset(12, 60), BackgroundColor3 = Color3.fromRGB(40, 40, 70), BackgroundTransparency = 0.2 }, gui)
corner(statsFrame)
local coinsLabel = make("TextLabel", { Size = UDim2.new(1, -16, 0, 38), Position = UDim2.fromOffset(8, 4), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 215, 70), Text = "💰 0" }, statsFrame)
local forceLabel = make("TextLabel", { Size = UDim2.new(1, -16, 0, 30), Position = UDim2.fromOffset(8, 44), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 150, 120), Text = "💪 Force : 0" }, statsFrame)
local bestLabel = make("TextLabel", { Size = UDim2.new(1, -16, 0, 28), Position = UDim2.fromOffset(8, 78), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1), Text = "🏆 Record : 0 m" }, statsFrame)

-- Bouton LANCER
local launchButton = make("TextButton", { Size = UDim2.fromOffset(240, 70), Position = UDim2.new(0.5, 0, 1, -30), AnchorPoint = Vector2.new(0.5, 1), BackgroundColor3 = Color3.fromRGB(255, 140, 40), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "LANCER ✈️" }, gui)
corner(launchButton, 16)
stroke(launchButton, 3)
make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, launchButton)

-- Jauge de puissance
local powerBar = make("Frame", { Size = UDim2.fromOffset(360, 30), Position = UDim2.new(0.5, 0, 1, -115), AnchorPoint = Vector2.new(0.5, 1), BackgroundColor3 = Color3.fromRGB(30, 30, 50), Visible = false }, gui)
corner(powerBar, 8)
stroke(powerBar, 3)
make("Frame", { Size = UDim2.fromScale(1 - Config.PERFECT_THRESHOLD, 1), Position = UDim2.fromScale(Config.PERFECT_THRESHOLD, 0), BackgroundColor3 = Color3.fromRGB(80, 230, 110), BackgroundTransparency = 0.3, BorderSizePixel = 0 }, powerBar)
local powerFill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(255, 200, 60), BackgroundTransparency = 0.15, BorderSizePixel = 0 }, powerBar)
corner(powerFill, 8)
make("TextLabel", { Size = UDim2.new(1, 0, 0, 24), Position = UDim2.new(0, 0, 0, -28), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0.3, Text = "Arrête la jauge dans le VERT !" }, powerBar)

-- Infos de vol (en haut au centre)
local flightFrame = make("Frame", { Size = UDim2.fromOffset(420, 120), Position = UDim2.new(0.5, 0, 0, 50), AnchorPoint = Vector2.new(0.5, 0), BackgroundTransparency = 1, Visible = false }, gui)
local distanceLabel = make("TextLabel", { Size = UDim2.new(1, 0, 0.5, 0), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0, Text = "0 m" }, flightFrame)
local zoneLabel = make("TextLabel", { Size = UDim2.new(1, 0, 0.22, 0), Position = UDim2.fromScale(0, 0.5), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = Color3.fromRGB(150, 220, 255), TextStrokeTransparency = 0, Text = "Prairie" }, flightFrame)
local hintLabel = make("TextLabel", { Size = UDim2.new(1, 0, 0.2, 0), Position = UDim2.fromScale(0, 0.76), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = Color3.fromRGB(255, 240, 180), TextStrokeTransparency = 0.2, Text = "ESPACE / clic : monter • S : piquer • A / D : tourner • Vise les anneaux et les cibles 🎯" }, flightFrame)

-- Message central (résultat, "PARFAIT", etc.)
local bigLabel = make("TextLabel", { Size = UDim2.fromOffset(600, 90), Position = UDim2.fromScale(0.5, 0.4), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = Color3.fromRGB(255, 220, 70), TextStrokeTransparency = 0, Text = "", Visible = false }, gui)

local function flash(text, color, duration)
	bigLabel.Text = text
	bigLabel.TextColor3 = color or Color3.fromRGB(255, 220, 70)
	bigLabel.Visible = true
	bigLabel.Size = UDim2.fromOffset(300, 45)
	TweenService:Create(bigLabel, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Size = UDim2.fromOffset(600, 90) }):Play()
	local myText = text
	task.delay(duration or 1.5, function()
		if bigLabel.Text == myText then
			bigLabel.Visible = false
		end
	end)
end

-- Boutique d'améliorations (à droite)
local shop = make("Frame", { Name = "Ameliorations", Size = UDim2.fromOffset(250, 210), Position = UDim2.new(1, -12, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), BackgroundColor3 = Color3.fromRGB(40, 40, 70), BackgroundTransparency = 0.15, Visible = false }, gui)
corner(shop)
make("TextLabel", { Size = UDim2.new(1, 0, 0, 36), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "🛠️ AMÉLIORATIONS" }, shop)
local list = make("Frame", { Size = UDim2.new(1, -16, 1, -46), Position = UDim2.fromOffset(8, 40), BackgroundTransparency = 1 }, shop)
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, list)

-- Habillage : dégradés, contours, animations
gradient(statsFrame, Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 170, 200))
stroke(statsFrame, 2)
make("Frame", { Name = "Reflet", Size = UDim2.new(1, -16, 0.4, 0), Position = UDim2.fromOffset(8, 4), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.75, BorderSizePixel = 0, ZIndex = 0 }, launchButton)
corner(launchButton:FindFirstChild("Reflet"), 12)
pressAnim(launchButton)
gradient(shop, Color3.fromRGB(255, 255, 255), Color3.fromRGB(160, 160, 200))
stroke(shop, 2)
gradient(powerBar, Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 150, 170))
local coinScale = make("UIScale", { Scale = 1 }, coinsLabel)
make("UIStroke", { Thickness = 2, Color = Color3.fromRGB(90, 60, 0) }, coinsLabel)
make("UIStroke", { Thickness = 4, Color = Color3.fromRGB(20, 20, 40) }, distanceLabel)
distanceLabel.TextStrokeTransparency = 1
local zoneStroke = make("UIStroke", { Thickness = 2, Color = Color3.fromRGB(20, 20, 40) }, zoneLabel)
zoneLabel.TextStrokeTransparency = 1
make("UIStroke", { Thickness = 3, Color = Color3.fromRGB(40, 20, 0) }, bigLabel)
bigLabel.TextStrokeTransparency = 1

-- Bouton pour cacher/montrer la boutique
local shopToggle = make("TextButton", { Size = UDim2.fromOffset(44, 44), Position = UDim2.new(1, -12, 0.5, -112), AnchorPoint = Vector2.new(1, 1), BackgroundColor3 = Color3.fromRGB(60, 60, 100), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "X" }, gui)
corner(shopToggle, 22)
stroke(shopToggle, 2)
pressAnim(shopToggle)
shopToggle.Activated:Connect(function()
	shop.Visible = not shop.Visible
	shopToggle.Text = shop.Visible and "X" or "🛠️"
end)

local shopRows = {}
for i, upgrade in ipairs(Config.Upgrades) do
	local row = make("Frame", { Size = UDim2.new(1, 0, 0, 74), BackgroundColor3 = Color3.fromRGB(60, 60, 100), LayoutOrder = i }, list)
	corner(row, 10)
	local title = make("TextLabel", { Size = UDim2.new(1, -10, 0, 22), Position = UDim2.fromOffset(8, 4), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1), Text = upgrade.name }, row)
	local desc = make("TextLabel", { Size = UDim2.new(1, -10, 0, 16), Position = UDim2.fromOffset(8, 26), BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(200, 200, 230), Text = upgrade.desc }, row)
	local buy = make("TextButton", { Size = UDim2.new(1, -16, 0, 24), Position = UDim2.fromOffset(8, 45), BackgroundColor3 = Color3.fromRGB(80, 200, 100), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "..." }, row)
	corner(buy, 8)
	gradient(buy)
	gradient(row, Color3.fromRGB(255, 255, 255), Color3.fromRGB(200, 200, 225))
	pressAnim(buy)
	shopRows[upgrade.id] = { title = title, desc = desc, buy = buy, upgrade = upgrade }
	buy.Activated:Connect(function()
		local ok, msg = remotes.BuyUpgrade:InvokeServer(upgrade.id)
		if ok then
			sfx("Achat")
			flash("⬆️ " .. upgrade.name .. " !", Color3.fromRGB(120, 255, 140), 1)
		else
			flash(msg, Color3.fromRGB(255, 110, 110), 1)
		end
	end)
end

-------------------------------------------------------------------------------
-- Mise à jour de l'affichage
-------------------------------------------------------------------------------
local function getLevel(id)
	return player:GetAttribute("Lvl_" .. id) or 0
end

local function getCoins()
	local stats = player:FindFirstChild("leaderstats")
	return stats and stats:FindFirstChild("Pièces") and stats["Pièces"].Value or 0
end

local lastCoins = nil
-- le compteur de pièces défile au lieu de sauter d'un coup
local targetCoins = 0
local shownCoins = 0
coinsHoldUntil = 0 -- pendant l'écran de résultats, on attend que les pièces arrivent
RunService.RenderStepped:Connect(function(dt)
	if os.clock() < coinsHoldUntil then return end
	if shownCoins ~= targetCoins then
		local diff = targetCoins - shownCoins
		local step = diff * math.min(dt * 6, 1)
		if math.abs(diff) < 1 or math.abs(step) < 1 then
			shownCoins = targetCoins
		else
			shownCoins += step
		end
		coinsLabel.Text = "💰 " .. Config.formatNumber(math.floor(shownCoins + 0.5))
	end
end)
local function refreshUI()
	local stats = player:FindFirstChild("leaderstats")
	if stats then
		local newCoins = getCoins()
		if lastCoins and newCoins > lastCoins then
			coinScale.Scale = 1.35
			TweenService:Create(coinScale, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end
		lastCoins = newCoins
		targetCoins = newCoins
		bestLabel.Text = "🏆 " .. Config.formatNumber(stats.Record.Value) .. " m"
	end
	local coins = getCoins()
	for id, row in pairs(shopRows) do
		local lvl = getLevel(id)
		row.title.Text = row.upgrade.name .. "  (niv. " .. lvl .. ")"
		if lvl >= row.upgrade.max then
			row.buy.Text = "MAX"
			row.buy.BackgroundColor3 = Color3.fromRGB(120, 120, 140)
		else
			local cost = Config.getCost(row.upgrade, lvl, player:GetAttribute("Rebirths") or 0)
			row.buy.Text = "Acheter • 💰 " .. cost
			row.buy.BackgroundColor3 = coins >= cost and Color3.fromRGB(80, 200, 100) or Color3.fromRGB(150, 90, 90)
		end
	end
end

local function hookStats()
	local stats = player:WaitForChild("leaderstats")
	stats:WaitForChild("Force").Changed:Connect(function(v)
		forceLabel.Text = "💪 " .. Config.formatNumber(v)
	end)
	forceLabel.Text = "💪 " .. Config.formatNumber(stats.Force.Value)
	stats:WaitForChild("Pièces").Changed:Connect(refreshUI)
	stats:WaitForChild("Record").Changed:Connect(refreshUI)
	refreshUI()
end
task.spawn(hookStats)
player.AttributeChanged:Connect(refreshUI)

-------------------------------------------------------------------------------
-- Vol de l'avion
-------------------------------------------------------------------------------
local state = "idle" -- idle, charging, flying, landed
local pulling = false
local chargeStart = 0
local currentZone = nil

local function setZoneLighting(zone)
	if currentZone == zone then return end
	currentZone = zone
	TweenService:Create(Lighting, TweenInfo.new(1.5), { ClockTime = zone.clockTime }):Play()
	if zone.ambient then
		TweenService:Create(Lighting, TweenInfo.new(1.5), { Ambient = zone.ambient, OutdoorAmbient = zone.outdoor }):Play()
	end
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm and zone.atmColor then
		TweenService:Create(atm, TweenInfo.new(1.5), {
			Color = zone.atmColor,
			Decay = zone.atmDecay,
			Density = zone.atmDensity,
			Haze = zone.atmHaze,
		}):Play()
	end
	-- ciel de jour ou ciel étoilé, et nuages animés seulement le jour
	local night = zone.clockTime < 6 or zone.clockTime > 20
	local ciels = ReplicatedStorage:FindFirstChild("Ciels")
	if ciels then
		local wanted = zone.sky or (night and "Nuit" or "Jour")
		local current = Lighting:FindFirstChildOfClass("Sky")
		if not current or current:GetAttribute("Kind") ~= wanted then
			if current then current:Destroy() end
			local sky = ciels[wanted]:Clone()
			sky:SetAttribute("Kind", wanted)
			sky.Parent = Lighting
		end
	end
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
	if clouds then clouds.Enabled = not night and zone.sky ~= "Couchant" end
	zoneLabel.Text = zone.name
	zoneLabel.TextColor3 = zone.color or zoneLabel.TextColor3
	if zone.name ~= "Prairie" then
		flash("Nouvelle zone : " .. zone.name .. " !", Color3.fromRGB(150, 220, 255), 1.5)
	end
end

local function setControlsLocked(locked)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return end
	if locked then
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
		humanoid.JumpHeight = 0
	else
		humanoid.WalkSpeed = Config.getWalkSpeed(player:GetAttribute("Rebirths") or 0)
		humanoid.JumpPower = 50
		humanoid.JumpHeight = 7.2
	end
end

-- la vitesse de course grandit avec les renaissances
local function applyWalkSpeed()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.WalkSpeed > 0 then
		humanoid.WalkSpeed = Config.getWalkSpeed(player:GetAttribute("Rebirths") or 0)
	end
end
player.CharacterAdded:Connect(function(c)
	c:WaitForChild("Humanoid", 5)
	applyWalkSpeed()
end)
player:GetAttributeChangedSignal("Rebirths"):Connect(applyWalkSpeed)
task.defer(applyWalkSpeed)

local function getRings()
	local rings = {}
	for _, m in ipairs(ringFolder:GetChildren()) do
		local c = m:FindFirstChild("Centre")
		if c then
			table.insert(rings, { center = c.Position, model = m })
		end
	end
	return rings
end

local function setRingColor(model, color)
	for _, p in ipairs(model:GetChildren()) do
		if p:IsA("BasePart") and p.Name == "Seg" then
			p.Color = color
		end
	end
end

local TOWER_TOP = Vector3.new(-4, 18, 0)

-- Fait tourner les hélices d'un modèle (renvoie une fonction à appeler chaque image)
function setupSpinner(model)
	local blades = {}
	local root = model.PrimaryPart
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") and p.Name == "Helice" then
			table.insert(blades, { part = p, offset = root.CFrame:ToObjectSpace(p.CFrame) })
		end
	end
	return function(angle)
		if #blades == 0 then return end
		for _, b in ipairs(blades) do
			local axis = CFrame.new(b.offset.Position)
			b.part.CFrame = root.CFrame * axis * CFrame.Angles(0, 0, angle) * axis:Inverse() * b.offset
		end
	end
end

-- Salle fermée du lobby : téléportations avec un petit fondu
local LOBBY_POS = Vector3.new(-68, 6, 0)
local fadeGui = Instance.new("ScreenGui")
fadeGui.Name = "Fondu"; fadeGui.IgnoreGuiInset = true; fadeGui.DisplayOrder = 50; fadeGui.ResetOnSpawn = false
fadeGui.Parent = player:WaitForChild("PlayerGui")
local fadeFrame = Instance.new("Frame")
fadeFrame.Size = UDim2.fromScale(1, 1); fadeFrame.BackgroundColor3 = Color3.fromRGB(255, 250, 240)
fadeFrame.BackgroundTransparency = 1; fadeFrame.BorderSizePixel = 0; fadeFrame.Parent = fadeGui
local lastTeleport = 0
local function teleportWithFade(cf)
	lastTeleport = os.clock()
	local character = player.Character
	if not character then return end
	TweenService:Create(fadeFrame, TweenInfo.new(0.18), { BackgroundTransparency = 0 }):Play()
	task.wait(0.2)
	if character.Parent then character:PivotTo(cf) end
	TweenService:Create(fadeFrame, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
end
local function lobbyCF()
	return CFrame.lookAt(LOBBY_POS, LOBBY_POS + Vector3.new(-1, 0, 0))
end

local function resetAfterFlight(plane, rings)
	if plane then plane:Destroy() end
	task.spawn(teleportWithFade, lobbyCF())
	for _, r in ipairs(rings) do
		if r.hit or r.star then setRingColor(r.model, Color3.fromRGB(80, 230, 255)) end
		if r.star then
			for _, p in ipairs(r.model:GetChildren()) do
				if p:IsA("BasePart") and p:GetAttribute("Mat") then
					p.Material = Enum.Material[p:GetAttribute("Mat")]
					p:SetAttribute("Mat", nil)
				end
			end
			r.star = nil
		end
	end
	camera.CameraType = Enum.CameraType.Custom
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then camera.CameraSubject = humanoid end
	TweenService:Create(camera, TweenInfo.new(0.5), { FieldOfView = 70 }):Play()
	setZoneLighting(Config.Zones[1])
	setControlsLocked(false)
	flightFrame.Visible = false
	launchButton.Visible = true
	launchButton.Text = "LANCER ✈️"
	state = "idle"
end

-- Pilotage gauche/droite
local steerKeys = { left = false, right = false, dive = false }
local steerTouch = 0
local diveTouch = false
local function getSteer()
	local s = steerTouch
	if steerKeys.left then s -= 1 end
	if steerKeys.right then s += 1 end
	local gp = UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1)
	for _, st in ipairs(gp) do
		if st.KeyCode == Enum.KeyCode.Thumbstick1 and math.abs(st.Position.X) > 0.2 then
			s += st.Position.X
		end
	end
	return math.clamp(s, -1, 1)
end

-- Boutons ◀ ▶ pour mobile (visibles pendant le vol)
local steerFrame = make("Frame", { Size = UDim2.new(1, 0, 0, 90), Position = UDim2.new(0, 0, 1, -20), AnchorPoint = Vector2.new(0, 1), BackgroundTransparency = 1, Visible = false }, gui)
local function steerButton(text, dir, anchorX)
	local b = make("TextButton", { Size = UDim2.fromOffset(90, 90), Position = UDim2.new(anchorX, anchorX == 0 and 20 or -20, 0, 0), AnchorPoint = Vector2.new(anchorX, 0), BackgroundColor3 = Color3.fromRGB(40, 60, 110), BackgroundTransparency = 0.25, Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = text }, steerFrame)
	corner(b, 45)
	stroke(b, 3)
	b.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			steerTouch = dir
		end
	end)
	b.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			if steerTouch == dir then steerTouch = 0 end
		end
	end)
end
steerButton("<", -1, 0)
steerButton(">", 1, 1)
-- bouton pour piquer (descendre)
local diveButton = make("TextButton", { Size = UDim2.fromOffset(80, 80), Position = UDim2.new(1, -120, 0, 5), AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = Color3.fromRGB(110, 50, 60), BackgroundTransparency = 0.25, Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "v" }, steerFrame)
corner(diveButton, 40)
stroke(diveButton, 3)
diveButton.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then diveTouch = true end
end)
diveButton.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then diveTouch = false end
end)
local function isDiving()
	if steerKeys.dive or diveTouch then return true end
	for _, st in ipairs(UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1)) do
		if st.KeyCode == Enum.KeyCode.Thumbstick1 and st.Position.Y < -0.5 then return true end
	end
	return false
end

local function getCourants()
	local list = {}
	local folder = workspace:FindFirstChild("Monde") and workspace.Monde:FindFirstChild("Courants")
	if folder then
		for _, p in ipairs(folder:GetChildren()) do
			table.insert(list, { x = p.Position.X, z = p.Position.Z, r = p:GetAttribute("Radius") or 14, top = p:GetAttribute("Top") or 100 })
		end
	end
	return list
end

local function getBubbles()
	local list = {}
	local folder = workspace:FindFirstChild("Monde") and workspace.Monde:FindFirstChild("Bulles")
	if folder then
		for _, b in ipairs(folder:GetChildren()) do
			table.insert(list, { name = b.Name, center = b.Position, part = b })
		end
	end
	return list
end

-- Cadeaux de Noël à attraper en vol (seulement en décembre)
local function getGifts()
	local list = {}
	if not Config.isChristmas() then return list end
	local folder = workspace:FindFirstChild("Monde") and workspace.Monde:FindFirstChild("Cadeaux")
	if folder then
		for _, g in ipairs(folder:GetChildren()) do
			if g:IsA("Model") then
				table.insert(list, { name = g.Name, center = g:GetPivot().Position, model = g })
			end
		end
	end
	return list
end

local function setGiftVisible(m, visible)
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then p.LocalTransparencyModifier = visible and 0 or 1 end
		if p:IsA("PointLight") then p.Enabled = visible end
	end
end

local function setBubbleVisible(b, visible)
	b.Transparency = visible and 0.35 or 1
	local core = b:FindFirstChild("Coeur")
	if core then core.Transparency = visible and 0 or 1 end
	local bb = b:FindFirstChildOfClass("BillboardGui")
	if bb then bb.Enabled = visible end
	local pe = b:FindFirstChildOfClass("ParticleEmitter")
	if pe then pe.Enabled = visible end
end

local function getTargetMult(x, z)
	local folder = workspace:FindFirstChild("Monde") and workspace.Monde:FindFirstChild("Cibles")
	if not folder then return 1 end
	for _, m in ipairs(folder:GetChildren()) do
		if m.PrimaryPart then
			local c = m.PrimaryPart.Position
			local d = Vector2.new(x - c.X, z - c.Z).Magnitude
			for _, ring in ipairs(Config.TargetRings) do
				if d <= ring.radius then return ring.mult end
			end
		end
	end
	return 1
end

-- Lignes de vitesse (effet manga) autour de l'écran pendant le vol
local speedLinesFrame = make("Frame", { Name = "LignesVitesse", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 0 }, gui)
local speedLines = {}
for i = 1, 28 do
	local l = make("Frame", { Size = UDim2.fromOffset(math.random(60, 140), 3), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, BackgroundTransparency = 1, ZIndex = 0 }, speedLinesFrame)
	table.insert(speedLines, { frame = l, angle = math.random() * math.pi * 2, r = math.random() })
end
local boostUntil = 0
local function updateSpeedLines(speed, dt)
	local intensity = math.clamp((speed - 90) / 160, 0, 1)
	if os.clock() < boostUntil then intensity = math.max(intensity, 0.9) end
	local size = speedLinesFrame.AbsoluteSize
	local maxR = math.max(size.X, size.Y) * 0.6
	for _, s in ipairs(speedLines) do
		s.r += dt * (1.2 + intensity * 2.5)
		if s.r > 1 then
			s.r = 0.35 + math.random() * 0.2
			s.angle = math.random() * math.pi * 2
		end
		local rr = s.r * maxR
		s.frame.Position = UDim2.new(0.5, math.cos(s.angle) * rr, 0.5, math.sin(s.angle) * rr)
		s.frame.Rotation = math.deg(s.angle)
		s.frame.BackgroundTransparency = 1 - intensity * 0.55 * math.clamp((s.r - 0.35) * 3, 0, 1)
	end
end

local function startFlight(power)
	state = "flying"
	speedLinesFrame.Visible = true
	steerFrame.Visible = UserInputService.TouchEnabled
	pulling = false
	launchButton.Visible = false
	powerBar.Visible = false
	flightFrame.Visible = true
	setControlsLocked(true)

	local perfect = power >= Config.PERFECT_THRESHOLD
	if perfect then
		flash("PARFAIT ! 🔥", Color3.fromRGB(120, 255, 140), 1.2)
	end

	remotes.ThrowStarted:FireServer()

	local planeId = player:GetAttribute("EquippedPlane") or "Classique"
	local planeStats = Config.getPlane(planeId)
	local stats = player:FindFirstChild("leaderstats")
	local force = stats and stats:FindFirstChild("Force") and stats.Force.Value or 0
	local speed = Config.getLaunchSpeed(force) * planeStats.speed * (0.5 + 0.5 * power) * (perfect and Config.PERFECT_BONUS or 1)
		* Config.getLaunchStarMultiplier(player:GetAttribute("Star_Elan") or 0)
		* Config.getRebirthLaunchMultiplier(player:GetAttribute("Rebirths") or 0)
	local ringBoost = Config.getRingBoost(player:GetAttribute("Star_Souffle") or 0)
	local psi = 0 -- cap (0 = tout droit vers +X)
	local roll = 0
	local courants = getCourants()
	local inCourant = false
	local bubbles = getBubbles()
	local bubblesHit = {}
	local gifts = getGifts()
	local giftsHit = {}
	-- Ralenti quand on bat son record pendant le vol
	local stats0 = player:FindFirstChild("leaderstats")
	local oldRecord = stats0 and stats0:FindFirstChild("Record") and stats0.Record.Value or 0
	local recordBeaten = false
	local slowUntil = 0
	sfx("Lancer")
	windSound.Volume = 0
	windSound:Play()
	local drag = Config.getDrag(getLevel("Glide")) * planeStats.drag
	local simT = 0
	local gamma = Config.LAUNCH_ANGLE
	local startPos = launchPoint.Position
	local pos = startPos
	local rings = getRings()
	local ringCount = 0
	-- 2 anneaux étoile (roses) au hasard sur le trajet : x1.5 pièces chacun
	local starRings = 0
	do
		local lx = startPos.X
		local reach = lx + math.max(oldRecord, 150) * 1.15 + 120
		local cands = {}
		for _, r in ipairs(rings) do
			if r.center.X > lx + 50 and r.center.X < reach then table.insert(cands, r) end
		end
		for _ = 1, math.min(2, #cands) do
			local r = table.remove(cands, math.random(1, #cands))
			r.star = true
			setRingColor(r.model, Color3.fromRGB(255, 110, 230))
			for _, p in ipairs(r.model:GetChildren()) do
				if p:IsA("BasePart") and p.Name == "Seg" then
					p:SetAttribute("Mat", p.Material.Name)
					p.Material = Enum.Material.Neon
				end
			end
		end
	end
	local elapsed = 0

	local template = planesFolder:FindFirstChild(planeId) or planesFolder:FindFirstChild("Classique")
	local plane = template:Clone()
	plane:PivotTo(CFrame.new(pos))
	plane:SetAttribute("EnVol", true)
	plane.Parent = workspace
	local flame = plane.PrimaryPart:FindFirstChild("Flamme", true)
	if flame and planeStats.thrust > 0 then
		flame.Enabled = true
	end
	local spinner = setupSpinner(plane)
	-- traînées de vent au bout des ailes
	if not plane:FindFirstChildWhichIsA("Trail", true) and plane.PrimaryPart then
		local bcf, bsize = plane:GetBoundingBox()
		local tips = {}
		for _, side in ipairs({ -1, 1 }) do
			local world = bcf * Vector3.new(side * bsize.X * 0.45, 0, bsize.Z * 0.25)
			local a0 = make("Attachment", { Position = plane.PrimaryPart.CFrame:PointToObjectSpace(world) }, plane.PrimaryPart)
			local a1 = make("Attachment", { Position = plane.PrimaryPart.CFrame:PointToObjectSpace(world + bcf.UpVector * 0.25) }, plane.PrimaryPart)
			make("Trail", { Attachment0 = a0, Attachment1 = a1, Lifetime = 0.6, MinLength = 0.1, FaceCamera = true, LightEmission = 0.4, Color = ColorSequence.new(Color3.new(1, 1, 1)), Transparency = NumberSequence.new(0.35, 1), WidthScale = NumberSequence.new(1, 0.2) }, plane.PrimaryPart)
		end
	end
	burst(pos, { Color3.new(1, 1, 1), Color3.fromRGB(180, 230, 255) }, perfect and 50 or 20, 25, 1.5, 0.8)

	camera.CameraType = Enum.CameraType.Scriptable
	setZoneLighting(Config.Zones[1])

	local connection
	connection = RunService.RenderStepped:Connect(function(dt)
		dt = math.min(dt, 1 / 20)
		elapsed += dt
		local steps = 4
		local timeScale = os.clock() < slowUntil and 0.25 or 1
		local h = dt * Config.SIM_SPEED * timeScale / steps
		local landed = false
		for _ = 1, steps do
			local g = Config.GRAVITY
			local lift = Config.BASE_LIFT * planeStats.lift * (pulling and Config.PULL_LIFT_FACTOR or 1)
			local k = drag * (pulling and Config.PULL_DRAG_FACTOR or 1)
			simT += h
			if planeStats.thrust > 0 and simT < planeStats.fuel then
				speed += planeStats.thrust * h
			end
			if pos.X >= Config.Zones[3].startX then
				g *= Config.SPACE_GRAVITY_FACTOR
				lift *= Config.SPACE_LIFT_FACTOR
				k *= Config.SPACE_DRAG_FACTOR
			end
			-- Courants d'air ascendants
			local nowIn = false
			for _, c in ipairs(courants) do
				if pos.Y < c.top and (Vector2.new(pos.X - c.x, pos.Z - c.z)).Magnitude < c.r then
					nowIn = true
					break
				end
			end
			if nowIn then
				gamma += Config.UPDRAFT_LIFT * h
				speed += Config.UPDRAFT_SPEED * h
				if not inCourant then
					sfx("Courant", 0.8)
					flash("🌬️ COURANT ASCENDANT !", Color3.fromRGB(170, 240, 255), 0.8)
				end
			end
			inCourant = nowIn

			speed = math.max(speed + (-g * math.sin(gamma) - k * speed * speed) * h, 3)
			-- portance limitée (sinon les avions très rapides montent à la verticale)
			local liftAcc = math.min(lift * speed * speed, g * 3)
			-- plafond : au-dessus, l'avion n'arrive plus à monter
			liftAcc *= math.clamp((Config.CEILING_Y - pos.Y) / 120, 0, 1)
			gamma = math.clamp(gamma + ((liftAcc - g * math.cos(gamma)) / speed) * h, -1.4, 1.3)
			-- piqué : S / flèche du bas / bouton v
			if isDiving() then
				gamma = math.max(gamma - 0.7 * h, -0.9)
			end
			-- près du plafond, le nez redescend doucement vers l'horizontale
			local nearCeiling = math.clamp((pos.Y - (Config.CEILING_Y - 150)) / 150, 0, 1)
			if gamma > 0 and nearCeiling > 0 then
				gamma = math.max(gamma - 1.5 * nearCeiling * h, 0)
			end

			-- Virages (le couloir ramène doucement vers le centre)
			local steer = getSteer()
			psi += steer * Config.TURN_RATE * h
			if math.abs(pos.Z) > Config.CORRIDOR_Z and math.sign(psi) == math.sign(pos.Z) then
				psi -= math.sign(pos.Z) * Config.TURN_RATE * 2 * h
			end
			psi = math.clamp(psi, -Config.MAX_HEADING, Config.MAX_HEADING)
			pos += Vector3.new(math.cos(gamma) * math.cos(psi), math.sin(gamma), math.cos(gamma) * math.sin(psi)) * speed * h

			-- Anneaux de vent
			for _, r in ipairs(rings) do
				if not r.hit and (pos - r.center).Magnitude < Config.RING_RADIUS then
					r.hit = true
					ringCount += 1
					speed += ringBoost
					sfx("Anneau", 1 + math.min(ringCount, 10) * 0.05)
					setRingColor(r.model, Color3.fromRGB(255, 220, 60))
					burst(r.center, { Color3.fromRGB(120, 240, 255), Color3.fromRGB(255, 255, 255) }, 40, 35, 1.6, 0.9)
					if r.star then
						starRings += 1
						speed += ringBoost
						burst(r.center, { Color3.fromRGB(255, 110, 230), Color3.fromRGB(255, 240, 120) }, 60, 45, 2, 1.1)
						flash("🌟 ANNEAU ÉTOILE ! x1.5 pièces", Color3.fromRGB(255, 120, 230), 1.2)
						sfx("Record", 1.4, 0.5)
					else
						flash("💨 BOOST ! x" .. ringCount, Color3.fromRGB(80, 230, 255), 0.8)
					end
					boostUntil = os.clock() + 0.6
					camera.FieldOfView = math.min(camera.FieldOfView + 10, 105)
					shake(0.15)
				end
			end

			-- Bulles mystère
			for _, b in ipairs(bubbles) do
				if not b.hit and (pos - b.center).Magnitude < Config.BUBBLE_RADIUS then
					b.hit = true
					table.insert(bubblesHit, b.name)
					setBubbleVisible(b.part, false)
					sfx("Bulle")
					burst(b.center, { Color3.fromRGB(230, 150, 255), Color3.fromRGB(255, 230, 120) }, 40, 25, 1.4, 1)
					flash("🎁 BULLE MYSTÈRE !", Color3.fromRGB(230, 160, 255), 0.9)
				end
			end

			-- Cadeaux de Noël
			for _, g in ipairs(gifts) do
				if not g.hit and (pos - g.center).Magnitude < Config.GIFT_RADIUS then
					g.hit = true
					table.insert(giftsHit, g.name)
					setGiftVisible(g.model, false)
					sfx("Bulle", 1.3)
					burst(g.center, { Color3.fromRGB(255, 80, 80), Color3.fromRGB(255, 255, 255), Color3.fromRGB(80, 220, 120) }, 40, 25, 1.4, 1)
					flash("🎁 +" .. Config.GIFT_FLOCONS .. " ❄️", Color3.fromRGB(200, 240, 255), 0.8)
				end
			end

			if pos.Y <= Config.GROUND_Y + 0.6 or pos.X >= Config.WORLD_END_X or elapsed > 180 then
				pos = Vector3.new(math.min(pos.X, Config.WORLD_END_X), math.max(pos.Y, Config.GROUND_Y + 0.6), pos.Z)
				landed = true
				break
			end
		end

		-- Placement de l'avion (le nez suit la direction du vol, petit balancement)
		local dir = Vector3.new(math.cos(gamma) * math.cos(psi), math.sin(gamma), math.cos(gamma) * math.sin(psi))
		roll += (-getSteer() * 0.7 - roll) * math.min(1, dt * 5)
		plane:PivotTo(CFrame.lookAt(pos, pos + dir) * CFrame.Angles(0, 0, roll + math.sin(elapsed * 3) * 0.08))
		spinner(elapsed * 25)
		if flame and simT >= planeStats.fuel then
			flame.Enabled = false
		end

		-- Caméra qui suit l'avion
		local flat = Vector3.new(math.cos(psi), 0, math.sin(psi))
		local camPos = pos - flat * 22 + Vector3.new(0, 8, 0)
		local camCF = camera.CFrame:Lerp(CFrame.lookAt(camPos, pos + flat * 12 + Vector3.new(0, 2, 0)), math.min(1, dt * (6 + speed / 15)))
		camera.CFrame = camCF
		-- plus on va vite, plus le champ de vision s'élargit (sensation de vitesse)
		local targetFov = 70 + math.clamp((speed - 50) * 0.2, 0, 25)
		camera.FieldOfView += (targetFov - camera.FieldOfView) * math.min(1, dt * 3)

		updateSpeedLines(speed, dt)
		local distance = math.floor(pos.X - startPos.X)
		distanceLabel.Text = Config.formatNumber(math.max(distance, 0)) .. " m"
		windSound.Volume = math.clamp((speed - 30) / 150, 0.05, 0.6)
		if not recordBeaten and oldRecord >= 50 and distance > oldRecord then
			recordBeaten = true
			slowUntil = os.clock() + 1.4
			sfx("Record")
			flash("🏆 RECORD BATTU !", Color3.fromRGB(255, 220, 70), 1.6)
			burst(pos + Vector3.new(0, 3, 0), CONFETTI, 80, 30, 1.2, 1.8)
			camera.FieldOfView = 55
		end
		setZoneLighting(Config.getZone(pos.X))

		if landed then
			connection:Disconnect()
			state = "landed"
			pulling = false
			steerFrame.Visible = false
			steerTouch = 0
			local targetMult = getTargetMult(pos.X, pos.Z)
			if targetMult > 1 then
				burst(pos, CONFETTI, 70, 30, 1.4, 1.6)
			end
			local zone = Config.getZone(pos.X)
			local dust = zone.name == "Espace" and Color3.fromRGB(180, 150, 255) or (zone.name == "Mer de nuages" and Color3.new(1, 1, 1) or Color3.fromRGB(160, 220, 120))
			burst(pos, { dust, Color3.new(1, 1, 1) }, 35, 18, 2, 1.2)
			windSound:Stop()
			sfx("Atterrissage")
			shake(0.35)
			speedLinesFrame.Visible = false
			-- glissade : l'avion dérape un peu sur le sol en soulevant de la poussière
			local slide = math.clamp(speed * 0.12, 3, 18)
			local landCF = CFrame.lookAt(pos, pos + flat + Vector3.new(0, -0.15, 0)) * CFrame.Angles(0, 0, 0.4)
			plane:PivotTo(landCF)
			task.spawn(function()
				local t0 = os.clock()
				local lastDust = 0
				while os.clock() - t0 < 0.6 and plane.Parent do
					local k = (os.clock() - t0) / 0.6
					local d = slide * (1 - (1 - k) ^ 2)
					plane:PivotTo(landCF + flat * d)
					if os.clock() - lastDust > 0.08 then
						lastDust = os.clock()
						burst(pos + flat * d, { dust, Color3.new(1, 1, 1) }, 6, 8, 1.2, 0.7)
					end
					task.wait()
				end
			end)
			if pos.X >= Config.WORLD_END_X then
				flash("🌌 BORD DU MONDE !", Color3.fromRGB(200, 130, 255), 2)
			end
			remotes.ThrowFinished:FireServer(math.max(distance, 0), ringCount, pos.X, pos.Z, bubblesHit, giftsHit, starRings)
			task.delay(3, function()
				for _, b in ipairs(bubbles) do
					if b.hit then setBubbleVisible(b.part, true) end
				end
				for _, g in ipairs(gifts) do
					if g.hit then setGiftVisible(g.model, true) end
				end
			end)
			task.delay(3, function()
				resetAfterFlight(plane, rings)
			end)
		end
	end)
end

-- Carte "objet trouvé"
local itemCard = make("Frame", { Size = UDim2.fromOffset(300, 150), Position = UDim2.new(0.5, 0, 0.62, 0), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(40, 35, 70), Visible = false, ZIndex = 20 }, gui)
corner(itemCard, 18)
local itemCardStroke = make("UIStroke", { Thickness = 4, Color = Color3.new(1, 1, 1) }, itemCard)
local itemCardTitle = make("TextLabel", { Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 6), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = Color3.fromRGB(255, 230, 120), Text = "NOUVEL OBJET !", ZIndex = 21 }, itemCard)
local itemCardIcon = make("TextLabel", { Size = UDim2.fromOffset(80, 80), Position = UDim2.fromOffset(14, 40), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = "", ZIndex = 21 }, itemCard)
local itemCardName = make("TextLabel", { Size = UDim2.new(1, -120, 0, 50), Position = UDim2.fromOffset(104, 44), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1), Text = "", ZIndex = 21 }, itemCard)
local itemCardRarity = make("TextLabel", { Size = UDim2.new(1, -120, 0, 26), Position = UDim2.fromOffset(104, 98), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, Text = "", ZIndex = 21 }, itemCard)

local cardQueue = {}
local cardBusy = false
local function showNextCard()
	if cardBusy or #cardQueue == 0 then return end
	cardBusy = true
	local entry = table.remove(cardQueue, 1)
	local item, isNew = entry.item, entry.isNew
	local rarity = Config.getRarity(item.rarity)
	itemCardTitle.Text = isNew and "✨ NOUVEL OBJET !" or "Objet trouvé"
	itemCardIcon.Text = item.icon
	itemCardName.Text = item.name
	itemCardRarity.Text = item.rarity .. " (" .. rarity.weight .. "%)"
	itemCardRarity.TextColor3 = rarity.color
	itemCardStroke.Color = rarity.color
	itemCard.Visible = true
	local s = itemCard:FindFirstChildOfClass("UIScale") or make("UIScale", {}, itemCard)
	s.Scale = 0.5
	TweenService:Create(s, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	if rarity.weight <= 10 then
		burst(camera.CFrame.Position + camera.CFrame.LookVector * 12, { rarity.color, Color3.new(1, 1, 1) }, 60, 25, 1, 1.5)
	end
	task.delay(2.2, function()
		itemCard.Visible = false
		cardBusy = false
		showNextCard()
	end)
end

local function countOwnedItem(id)
	for pair in string.gmatch(player:GetAttribute("Items") or "", "[^,]+") do
		local k, n = string.match(pair, "([^:]+):(%d+)")
		if k == id then return tonumber(n) end
	end
	return 0
end

-------------------------------------------------------------------------------
-- ÉCRAN DE RÉSULTATS après l'atterrissage (avec compteurs et pièces qui volent)
-------------------------------------------------------------------------------
local resultsCard = make("TextButton", { Name = "Resultats", AutoButtonColor = false, Text = "", Size = UDim2.fromOffset(420, 310), Position = UDim2.fromScale(0.5, 0.45), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(35, 40, 85), Visible = false, ZIndex = 30 }, gui)
corner(resultsCard, 22)
make("UIStroke", { Thickness = 4, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, resultsCard)
gradient(resultsCard, Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 160, 220))
local resultsScale = make("UIScale", { Scale = 1 }, resultsCard)
local resultsHeader = make("TextLabel", { Size = UDim2.new(1, -40, 0, 56), Position = UDim2.new(0.5, 0, 0, -22), AnchorPoint = Vector2.new(0.5, 0), BackgroundColor3 = Color3.fromRGB(255, 150, 40), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "✈️ ATTERRISSAGE !", ZIndex = 32 }, resultsCard)
corner(resultsHeader, 16)
make("UIStroke", { Thickness = 3, Color = Color3.fromRGB(90, 40, 0), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, resultsHeader)
make("UIStroke", { Thickness = 2, Color = Color3.fromRGB(90, 40, 0) }, resultsHeader)
make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, resultsHeader)
local resultsDistance = make("TextLabel", { Size = UDim2.new(1, -30, 0, 70), Position = UDim2.fromOffset(15, 40), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "0 m", ZIndex = 31 }, resultsCard)
make("UIStroke", { Thickness = 4, Color = Color3.fromRGB(20, 20, 50) }, resultsDistance)
local resultsRows = make("Frame", { Size = UDim2.new(1, -40, 0, 110), Position = UDim2.fromOffset(20, 114), BackgroundTransparency = 1, ZIndex = 31 }, resultsCard)
make("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, resultsRows)
local resultsCoins = make("TextLabel", { Size = UDim2.new(1, -40, 0, 56), Position = UDim2.new(0, 20, 1, -70), BackgroundColor3 = Color3.fromRGB(255, 205, 60), Font = FONT, TextScaled = true, TextColor3 = Color3.fromRGB(80, 50, 0), Text = "+0 💰", ZIndex = 31 }, resultsCard)
corner(resultsCoins, 14)
make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, resultsCoins)
local resultsToken = 0

local function flyCoins(fromGui, amount)
	local from = fromGui.AbsolutePosition + fromGui.AbsoluteSize / 2 - gui.AbsolutePosition
	local to = coinsLabel.AbsolutePosition + Vector2.new(24, coinsLabel.AbsoluteSize.Y / 2) - gui.AbsolutePosition
	local n = math.clamp(math.floor(math.log10(math.max(amount, 1)) * 3) + 4, 5, 16)
	for i = 1, n do
		local c = make("TextLabel", { Size = UDim2.fromOffset(34, 34), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(from.X, from.Y), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = "💰", ZIndex = 40 }, gui)
		local spread = Vector2.new(math.random(-90, 90), math.random(-70, 30))
		local mid = from + spread
		TweenService:Create(c, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(mid.X, mid.Y) }):Play()
		task.delay(0.25 + i * 0.04, function()
			local tw = TweenService:Create(c, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromOffset(to.X, to.Y), Size = UDim2.fromOffset(22, 22) })
			tw:Play()
			tw.Completed:Once(function()
				c:Destroy()
				coinsHoldUntil = 0
				sfx("Piece", 1.2 + math.random() * 0.4, 0.25)
				coinScale.Scale = 1.25
				TweenService:Create(coinScale, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			end)
		end)
	end
end

local function hideResults()
	if not resultsCard.Visible then return end
	local t = TweenService:Create(resultsScale, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0 })
	t:Play()
	t.Completed:Once(function() resultsCard.Visible = false end)
end
resultsCard.Activated:Connect(hideResults)

function showResults(earned, isRecord, distance, rings, targetMult, foundCount)
	resultsToken += 1
	local token = resultsToken
	for _, c in ipairs(resultsRows:GetChildren()) do
		if c:IsA("TextLabel") then c:Destroy() end
	end
	resultsHeader.Text = isRecord and "🏆 NOUVEAU RECORD !" or "✈️ ATTERRISSAGE !"
	resultsHeader.BackgroundColor3 = isRecord and Color3.fromRGB(255, 200, 40) or Color3.fromRGB(255, 140, 50)
	resultsDistance.Text = "0 m"
	resultsCoins.Text = "+0 💰"
	coinsHoldUntil = os.clock() + 6
	resultsCard.Visible = true
	resultsScale.Scale = 0.3
	TweenService:Create(resultsScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	-- compteur de distance
	local t0 = os.clock()
	while os.clock() - t0 < 0.8 and token == resultsToken do
		local k = (os.clock() - t0) / 0.8
		resultsDistance.Text = Config.formatNumber(math.floor(distance * (1 - (1 - k) ^ 3))) .. " m"
		task.wait()
	end
	if token ~= resultsToken then return end
	resultsDistance.Text = Config.formatNumber(distance) .. " m"
	local rows = {}
	table.insert(rows, { "⭕ Anneaux traversés", tostring(rings or 0), Color3.fromRGB(140, 220, 255) })
	if targetMult and targetMult > 1 then
		table.insert(rows, { "🎯 Cible touchée", "x" .. targetMult, Color3.fromRGB(255, 120, 120) })
	end
	if foundCount and foundCount > 0 then
		table.insert(rows, { "🎁 Objets trouvés", tostring(foundCount), Color3.fromRGB(220, 160, 255) })
	end
	if #rows < 3 then
		local best = player:FindFirstChild("leaderstats") and player.leaderstats.Record.Value or 0
		table.insert(rows, { "🏆 Ton record", Config.formatNumber(best) .. " m", Color3.fromRGB(255, 230, 120) })
	end
	for i, r in ipairs(rows) do
		local row = make("TextLabel", { Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, Font = FONT, TextScaled = true, RichText = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = r[3], Text = r[1] .. "  <font color=\"#FFFFFF\">" .. r[2] .. "</font>", LayoutOrder = i, ZIndex = 31, TextTransparency = 1 }, resultsRows)
		make("UIStroke", { Thickness = 2, Color = Color3.fromRGB(20, 20, 50), Transparency = 1 }, row)
		TweenService:Create(row, TweenInfo.new(0.2), { TextTransparency = 0 }):Play()
		TweenService:Create(row.UIStroke, TweenInfo.new(0.2), { Transparency = 0 }):Play()
		sfx("Bulle", 1 + i * 0.15, 0.3)
		task.wait(0.18)
	end
	-- compteur de pièces
	t0 = os.clock()
	while os.clock() - t0 < 0.7 and token == resultsToken do
		local k = (os.clock() - t0) / 0.7
		resultsCoins.Text = "+" .. Config.formatNumber(math.floor(earned * k)) .. " 💰"
		task.wait()
	end
	if token ~= resultsToken then return end
	resultsCoins.Text = "+" .. Config.formatNumber(earned) .. " 💰"
	flyCoins(resultsCoins, earned)
	task.wait(isRecord and 3.2 or 2.6)
	if token == resultsToken then hideResults() end
end

remotes.ThrowResult.OnClientEvent:Connect(function(earned, isRecord, distance, rings, targetMult, found)
	sfx("Piece")
	if typeof(found) == "table" then
		for _, entry in ipairs(found) do
			local item = typeof(entry) == "table" and Config.getItem(entry.id)
			if item then
				table.insert(cardQueue, { item = item, isNew = entry.new == true })
			end
		end
		task.delay(1.5, showNextCard)
	end
	if isRecord then
		local focus = camera.CFrame.Position + camera.CFrame.LookVector * 15
		burst(focus, CONFETTI, 80, 30, 1.2, 2)
	end
	showResults(earned, isRecord, distance, rings, targetMult, typeof(found) == "table" and #found or 0)
end)

-------------------------------------------------------------------------------
-- Jauge de puissance
-------------------------------------------------------------------------------
local function getPower()
	local t = (os.clock() - chargeStart) * 1.1
	return 1 - math.abs((t % 2) - 1) -- monte de 0 à 1 puis redescend
end

RunService.RenderStepped:Connect(function()
	if os.clock() < shakeUntil then
		local k = (shakeUntil - os.clock()) * 1.5
		camera.CFrame = camera.CFrame * CFrame.new((math.random() - 0.5) * k, (math.random() - 0.5) * k, 0)
	end
	if state == "charging" then
		powerFill.Size = UDim2.fromScale(getPower(), 1)
	end
end)

launchButton.Activated:Connect(function()
	if state == "idle" then
		hideResults()
		-- si on est loin de la tour (ex : dans le lobby), on y est téléporté
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - launchPoint.Position).Magnitude > 25 then
			character:PivotTo(CFrame.lookAt(TOWER_TOP, TOWER_TOP + Vector3.new(1, 0, 0)))
		end
		state = "charging"
		chargeStart = os.clock()
		powerBar.Visible = true
		launchButton.Text = "STOP !"
	elseif state == "charging" then
		startFlight(getPower())
	end
end)

-- Porte "Vers la tour" de la salle, et retour au lobby si on se perd dehors
do
	local salle = lobby:FindFirstChild("Salle")
	local porte = salle and salle:FindFirstChild("PorteTour")
	local zoneTp = porte and porte:FindFirstChild("ZoneTeleport")
	if zoneTp then
		zoneTp.Touched:Connect(function(hit)
			local character = player.Character
			if state ~= "idle" or not character or not hit:IsDescendantOf(character) then return end
			if os.clock() - lastTeleport < 2 then return end
			teleportWithFade(CFrame.lookAt(TOWER_TOP, TOWER_TOP + Vector3.new(1, 0, 0)))
		end)
	end
	-- Bouton "Retour au lobby" (visible quand on n'est pas dans la salle)
	local homeButton = make("TextButton", { Name = "RetourLobby", Size = UDim2.fromOffset(190, 54), Position = UDim2.new(1, -14, 0, 62), AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = Color3.fromRGB(120, 90, 230), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "🏠 LOBBY", Visible = false, ZIndex = 5 }, gui)
	corner(homeButton, 16)
	make("UIStroke", { Thickness = 3, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, homeButton)
	make("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 215)), Rotation = 90 }, homeButton)
	make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, homeButton)
	local homeLabelStroke = make("UIStroke", { Thickness = 2, Color = Color3.fromRGB(30, 20, 70) }, homeButton)
	pressAnim(homeButton)
	homeButton.Activated:Connect(function()
		if state ~= "idle" and state ~= "charging" then return end
		if state == "charging" then
			state = "idle"
			powerBar.Visible = false
			launchButton.Text = "LANCER ✈️"
		end
		teleportWithFade(lobbyCF())
	end)
	RunService.Heartbeat:Connect(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local show = false
		if root and (state == "idle" or state == "charging") then
			local p = root.Position
			show = not (p.X > -168 and p.X < -32 and p.Z > -78 and p.Z < 78 and p.Y < 60)
		end
		homeButton.Visible = show
	end)

	task.spawn(function()
		while true do
			task.wait(1)
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if state == "idle" and root and os.clock() - lastTeleport > 3 then
				local p = root.Position
				local inLobby = p.X > -168 and p.X < -32 and p.Z > -78 and p.Z < 78 and p.Y < 60
				local nearTower = (p - TOWER_TOP).Magnitude < 45
				if not inLobby and not nearTower then
					teleportWithFade(lobbyCF())
				end
			end
		end
	end)
end

-------------------------------------------------------------------------------
-- Contrôle pendant le vol : maintenir pour faire monter l'avion
-------------------------------------------------------------------------------
local function isPullInput(input)
	return input.KeyCode == Enum.KeyCode.Space
		or input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
		or input.KeyCode == Enum.KeyCode.ButtonA
end

local STEER_LEFT = { [Enum.KeyCode.A] = true, [Enum.KeyCode.Q] = true, [Enum.KeyCode.Left] = true }
local STEER_RIGHT = { [Enum.KeyCode.D] = true, [Enum.KeyCode.Right] = true }
local DIVE_KEYS = { [Enum.KeyCode.S] = true, [Enum.KeyCode.Down] = true }

UserInputService.InputBegan:Connect(function(input, processed)
	if STEER_LEFT[input.KeyCode] then steerKeys.left = true end
	if STEER_RIGHT[input.KeyCode] then steerKeys.right = true end
	if DIVE_KEYS[input.KeyCode] then steerKeys.dive = true end
	if processed and input.UserInputType ~= Enum.UserInputType.Keyboard then return end -- clic sur un bouton
	if state == "flying" and isPullInput(input) then
		pulling = true
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if STEER_LEFT[input.KeyCode] then steerKeys.left = false end
	if STEER_RIGHT[input.KeyCode] then steerKeys.right = false end
	if DIVE_KEYS[input.KeyCode] then steerKeys.dive = false end
	if isPullInput(input) then
		pulling = false
	end
end)

-------------------------------------------------------------------------------
-- ENTRAÎNEMENT (lobby) : cliquer pour gagner de la Force
-------------------------------------------------------------------------------
local trainButton = make("TextButton", { Size = UDim2.fromOffset(200, 64), Position = UDim2.new(0, 16, 1, -30), AnchorPoint = Vector2.new(0, 1), BackgroundColor3 = Color3.fromRGB(240, 80, 90), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "💪 S'ENTRAÎNER" }, gui)
corner(trainButton, 16)
stroke(trainButton, 3)
make("UIPadding", { PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, trainButton)
pressAnim(trainButton)
local padLabel = make("TextLabel", { Size = UDim2.fromOffset(260, 26), Position = UDim2.new(0, 16, 1, -100), AnchorPoint = Vector2.new(0, 1), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1), Text = "" }, gui)
make("UIStroke", { Thickness = 2, Color = Color3.fromRGB(20, 20, 40) }, padLabel)

-- quel tapis est sous le joueur ? (pour l'affichage)
local function currentPad()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then return nil end
	for _, padDef in ipairs(Config.TrainingPads) do
		local pad = padsFolder:FindFirstChild(padDef.id)
		if pad and pad.PrimaryPart then
			local offset = root.Position - pad.PrimaryPart.Position
			if Vector3.new(offset.X, 0, offset.Z).Magnitude <= Config.PAD_RADIUS + 1 and math.abs(offset.Y) < 8 then
				return padDef
			end
		end
	end
	return nil
end

local function floatingText(text, color)
	local label = make("TextLabel", { Size = UDim2.fromOffset(120, 34), Position = UDim2.new(0, 116 + math.random(-50, 50), 1, -110), AnchorPoint = Vector2.new(0.5, 1), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = color, Text = text }, gui)
	make("UIStroke", { Thickness = 2, Color = Color3.fromRGB(40, 10, 10) }, label)
	TweenService:Create(label, TweenInfo.new(0.8, Enum.EasingStyle.Quad), { Position = label.Position - UDim2.fromOffset(0, 70), TextTransparency = 1 }):Play()
	task.delay(0.85, function() label:Destroy() end)
end

local lastTrainClick = 0
local function train()
	if state ~= "idle" then return end
	if os.clock() - lastTrainClick < Config.getTrainCooldown(player:GetAttribute("Rebirths") or 0) then return end
	lastTrainClick = os.clock()
	remotes.Train:FireServer()
	sfx("Piece", 1.3 + math.random() * 0.3, 0.25)
	local stats = player:FindFirstChild("leaderstats")
	local force = stats and stats.Force.Value or 0
	local pad = currentPad()
	local mult = (pad and force >= pad.required) and pad.mult or 1
	mult *= Config.getForceMultiplier(player:GetAttribute("Rebirths") or 0, player:GetAttribute("Star_Muscles") or 0, player:GetAttribute("Friends") or 0)
	local passes = {}
	for _, gp in ipairs(Config.GamePasses) do passes[gp.key] = player:GetAttribute("Pass_" .. gp.key) == true end
	mult *= (Config.getPassMultipliers(passes))
	mult *= (player:GetAttribute("PetMult") or 1)
	mult = math.floor(mult * 10 + 0.5) / 10
	floatingText("+" .. Config.formatNumber(mult) .. " 💪", pad and pad.color or Color3.fromRGB(255, 160, 140))
end
trainButton.Activated:Connect(train)

-- indique le tapis actuel
task.spawn(function()
	while true do
		task.wait(0.25)
		local pad = currentPad()
		local stats = player:FindFirstChild("leaderstats")
		local force = stats and stats:FindFirstChild("Force") and stats.Force.Value or 0
		if not pad then
			padLabel.Text = "Va sur un tapis pour t'entraîner plus vite !"
			padLabel.TextColor3 = Color3.fromRGB(230, 230, 240)
		elseif force < pad.required then
			padLabel.Text = "🔒 " .. pad.name .. " : il faut " .. Config.formatNumber(pad.required) .. " Force"
			padLabel.TextColor3 = Color3.fromRGB(255, 130, 130)
		else
			padLabel.Text = "✅ " .. pad.name .. " : x" .. pad.mult .. " par clic"
			padLabel.TextColor3 = pad.color
		end
		trainButton.Visible = state == "idle"
		padLabel.Visible = state == "idle"
	end
end)

-------------------------------------------------------------------------------
-- HANGAR : acheter et équiper les avions
-------------------------------------------------------------------------------
local hangarButton = make("TextButton", { Size = UDim2.fromOffset(230, 48), Position = UDim2.fromOffset(12, 182), BackgroundColor3 = Color3.fromRGB(70, 150, 255), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "✈️ AVIONS" }, gui)
corner(hangarButton, 12)
stroke(hangarButton, 2)
make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, hangarButton)
pressAnim(hangarButton)

local hangarPanel = make("Frame", { Size = UDim2.fromOffset(620, 430), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(40, 45, 80), Visible = false, ZIndex = 10 }, gui)
corner(hangarPanel, 18)
stroke(hangarPanel, 3)
gradient(hangarPanel, Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 170, 210))
make("UISizeConstraint", { MaxSize = Vector2.new(620, 430) }, hangarPanel)
make("TextLabel", { Size = UDim2.new(1, -80, 0, 44), Position = UDim2.fromOffset(20, 8), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1), Text = "✈️ HANGAR À AVIONS", ZIndex = 11 }, hangarPanel)
local closeHangar = make("TextButton", { Size = UDim2.fromOffset(44, 44), Position = UDim2.new(1, -12, 0, 8), AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = Color3.fromRGB(230, 80, 80), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "X", ZIndex = 11 }, hangarPanel)
corner(closeHangar, 22)
pressAnim(closeHangar)
local planeList = make("ScrollingFrame", { Size = UDim2.new(1, -24, 1, -70), Position = UDim2.fromOffset(12, 60), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 8, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 11 }, hangarPanel)
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, planeList)

local function ownsPlane(id)
	for owned in string.gmatch(player:GetAttribute("OwnedPlanes") or "Classique", "[^,]+") do
		if owned == id then return true end
	end
	return false
end

local function statBar(value, best)
	local n = math.clamp(math.floor(value / best * 5 + 0.5), 1, 5)
	return string.rep("■", n) .. string.rep("□", 5 - n)
end

local planeRows = {}
for i, p in ipairs(Config.Planes) do
	local row = make("Frame", { Size = UDim2.new(1, -12, 0, 110), BackgroundColor3 = Color3.fromRGB(60, 65, 110), LayoutOrder = i, ZIndex = 12 }, planeList)
	corner(row, 12)
	-- aperçu 3D de l'avion
	local vp = make("ViewportFrame", { Size = UDim2.fromOffset(130, 98), Position = UDim2.fromOffset(6, 6), BackgroundColor3 = Color3.fromRGB(150, 200, 255), Ambient = Color3.fromRGB(200, 200, 200), LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(-1, -1, -1), ZIndex = 13 }, row)
	corner(vp, 10)
	local model = planesFolder:FindFirstChild(p.id)
	if model then
		local clone = model:Clone()
		clone:PivotTo(CFrame.Angles(0, math.rad(-130), 0))
		clone.Parent = vp
		local cam = Instance.new("Camera")
		local size = clone:GetExtentsSize().Magnitude
		cam.CFrame = CFrame.lookAt(Vector3.new(0, size * 0.3, size * 0.55), Vector3.new())
		cam.Parent = vp
		vp.CurrentCamera = cam
	end
	make("TextLabel", { Size = UDim2.new(1, -300, 0, 30), Position = UDim2.fromOffset(146, 6), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1), Text = p.name, ZIndex = 13 }, row)
	make("TextLabel", { Size = UDim2.new(1, -300, 0, 20), Position = UDim2.fromOffset(146, 36), BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(210, 210, 235), Text = p.desc, ZIndex = 13 }, row)
	local statsText = "Vitesse " .. statBar(p.speed, 1.8) .. "   Planer " .. statBar(1 / p.drag, 1 / 0.35)
	if p.thrust > 0 then statsText ..= "   🔥 Moteur " .. p.fuel .. " s" end
	make("TextLabel", { Size = UDim2.new(1, -160, 0, 20), Position = UDim2.fromOffset(146, 62), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 230, 150), Text = statsText, ZIndex = 13 }, row)
	local btn = make("TextButton", { Size = UDim2.fromOffset(140, 44), Position = UDim2.new(1, -10, 0, 10), AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = Color3.fromRGB(80, 200, 100), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "...", ZIndex = 13 }, row)
	corner(btn, 10)
	make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, btn)
	pressAnim(btn)
	planeRows[p.id] = { button = btn, plane = p, row = row }
	btn.Activated:Connect(function()
		if player:GetAttribute("EquippedPlane") == p.id then return end
		local ok, msg
		if ownsPlane(p.id) then
			ok, msg = remotes.EquipPlane:InvokeServer(p.id)
		else
			ok, msg = remotes.BuyPlane:InvokeServer(p.id)
			if ok then
				sfx("Achat")
				burst(camera.CFrame.Position + camera.CFrame.LookVector * 12, CONFETTI, 60, 25, 1, 1.5)
			end
		end
		flash(msg, ok and Color3.fromRGB(120, 255, 140) or Color3.fromRGB(255, 110, 110), 1.2)
	end)
end

local function refreshHangar()
	local coins = getCoins()
	local equipped = player:GetAttribute("EquippedPlane") or "Classique"
	for id, r in pairs(planeRows) do
		if equipped == id then
			r.button.Text = "✅ Équipé"
			r.button.BackgroundColor3 = Color3.fromRGB(120, 120, 150)
			r.row.BackgroundColor3 = Color3.fromRGB(70, 110, 90)
		elseif ownsPlane(id) then
			r.button.Text = "Équiper"
			r.button.BackgroundColor3 = Color3.fromRGB(70, 150, 255)
			r.row.BackgroundColor3 = Color3.fromRGB(60, 65, 110)
		else
			if r.plane.event then
				r.button.Text = "❄️ " .. r.plane.flocons
				r.button.BackgroundColor3 = Color3.fromRGB(90, 170, 230)
			else
				local price, need = Config.getPlanePrice(r.plane, player:GetAttribute("Rebirths") or 0)
				if not price then
					r.button.Text = "🔒 Renaissance " .. need
					r.button.BackgroundColor3 = Color3.fromRGB(110, 90, 150)
				else
					r.button.Text = "💰 " .. Config.formatNumber(price)
					r.button.BackgroundColor3 = coins >= price and Color3.fromRGB(80, 200, 100) or Color3.fromRGB(150, 90, 90)
				end
			end
			r.row.BackgroundColor3 = Color3.fromRGB(60, 65, 110)
		end
	end
end
player.AttributeChanged:Connect(refreshHangar)

-- Prix sur les socles du hangar (suivent la renaissance du joueur)
do
	local vitrine = hangar:FindFirstChild("Vitrine")
	local function refreshSocles()
		if not vitrine then return end
		local r = player:GetAttribute("Rebirths") or 0
		for _, p in ipairs(Config.Planes) do
			local socle = vitrine:FindFirstChild("Socle_" .. p.id)
			if socle then
				local price, need = Config.getPlanePrice(p, r)
				local txt
				if ownsPlane(p.id) then txt = "✅ À toi"
				elseif not price then txt = "🔒 Renaissance " .. need
				elseif price == 0 then txt = "Gratuit"
				else txt = "💰 " .. Config.formatNumber(price) end
				for _, d in ipairs(socle:GetDescendants()) do
					if d:IsA("TextLabel") then d.Text = txt end
				end
			end
		end
	end
	player.AttributeChanged:Connect(refreshSocles)
	task.defer(refreshSocles)
end
task.spawn(function()
	local stats = player:WaitForChild("leaderstats")
	stats:WaitForChild("Pièces").Changed:Connect(refreshHangar)
	refreshHangar()
end)

local function setHangarOpen(open)
	if open and state ~= "idle" then return end
	hangarPanel.Visible = open
	if open then
		refreshHangar()
	end
end
hangarButton.Activated:Connect(function() setHangarOpen(not hangarPanel.Visible) end)
closeHangar.Activated:Connect(function() setHangarOpen(false) end)

local prompt = hangar:FindFirstChild("OuvrirHangar", true)
if prompt then
	prompt.Triggered:Connect(function() setHangarOpen(true) end)
end

-------------------------------------------------------------------------------
-- RENAISSANCE : repartir à zéro contre des Étoiles et des bonus permanents
-------------------------------------------------------------------------------
local rebirthButton = make("TextButton", { Size = UDim2.fromOffset(230, 48), Position = UDim2.fromOffset(12, 238), BackgroundColor3 = Color3.fromRGB(170, 90, 230), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "⭐ RENAISSANCE" }, gui)
corner(rebirthButton, 12)
stroke(rebirthButton, 2)
make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, rebirthButton)
pressAnim(rebirthButton)

local rebirthPanel = make("Frame", { Size = UDim2.fromOffset(580, 580), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(60, 40, 90), Visible = false, ZIndex = 10 }, gui)
corner(rebirthPanel, 18)
stroke(rebirthPanel, 3)
gradient(rebirthPanel, Color3.fromRGB(255, 255, 255), Color3.fromRGB(180, 160, 220))
make("TextLabel", { Size = UDim2.new(1, -80, 0, 40), Position = UDim2.fromOffset(20, 8), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1), Text = "🌟 RENAISSANCE", ZIndex = 11 }, rebirthPanel)
local closeRebirth = make("TextButton", { Size = UDim2.fromOffset(44, 44), Position = UDim2.new(1, -12, 0, 8), AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = Color3.fromRGB(230, 80, 80), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "X", ZIndex = 11 }, rebirthPanel)
corner(closeRebirth, 22)
pressAnim(closeRebirth)
local rebirthInfo = make("TextLabel", { Size = UDim2.new(1, -40, 0, 40), Position = UDim2.fromOffset(20, 52), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextScaled = true, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(240, 230, 255), Text = "", ZIndex = 11 }, rebirthPanel)
-- Tableau des bonus : ce que tu as maintenant -> ce que tu auras après la prochaine renaissance
local bonusBox = make("Frame", { Name = "Bonus", Size = UDim2.new(1, -40, 0, 150), Position = UDim2.fromOffset(20, 98), BackgroundColor3 = Color3.fromRGB(40, 25, 70), BackgroundTransparency = 0.2, ZIndex = 11 }, rebirthPanel)
corner(bonusBox, 12)
make("UIStroke", { Thickness = 2, Color = Color3.fromRGB(255, 220, 110), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, bonusBox)
make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, bonusBox)
make("UIListLayout", { Padding = UDim.new(0, 3), SortOrder = Enum.SortOrder.LayoutOrder }, bonusBox)
local bonusLines = {}
for i = 1, 5 do
	local l = make("TextLabel", { Size = UDim2.new(1, 0, 0, 24), BackgroundTransparency = 1, Font = FONT, TextScaled = true, RichText = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1), Text = "", LayoutOrder = i, ZIndex = 12 }, bonusBox)
	make("UIStroke", { Thickness = 1.5, Color = Color3.fromRGB(30, 15, 50) }, l)
	bonusLines[i] = l
end
local doRebirth = make("TextButton", { Size = UDim2.new(1, -40, 0, 54), Position = UDim2.fromOffset(20, 258), BackgroundColor3 = Color3.fromRGB(255, 200, 60), Font = FONT, TextScaled = true, TextColor3 = Color3.fromRGB(60, 40, 20), Text = "", ZIndex = 11 }, rebirthPanel)
corner(doRebirth, 12)
stroke(doRebirth, 2)
make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, doRebirth)
pressAnim(doRebirth)
local starsLabel = make("TextLabel", { Size = UDim2.new(1, -40, 0, 30), Position = UDim2.fromOffset(20, 320), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 230, 90), Text = "", ZIndex = 11 }, rebirthPanel)
make("UIStroke", { Thickness = 2, Color = Color3.fromRGB(40, 20, 60) }, starsLabel)
local starList = make("Frame", { Size = UDim2.new(1, -40, 1, -364), Position = UDim2.fromOffset(20, 356), BackgroundTransparency = 1, ZIndex = 11 }, rebirthPanel)
make("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, starList)

local starRows = {}
for i, u in ipairs(Config.StarUpgrades) do
	local row = make("Frame", { Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = Color3.fromRGB(80, 60, 120), LayoutOrder = i, ZIndex = 12 }, starList)
	corner(row, 10)
	local title = make("TextLabel", { Size = UDim2.new(1, -150, 0, 24), Position = UDim2.fromOffset(10, 2), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1), Text = u.name, ZIndex = 13 }, row)
	make("TextLabel", { Size = UDim2.new(1, -150, 0, 16), Position = UDim2.fromOffset(10, 27), BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(220, 210, 240), Text = u.desc, ZIndex = 13 }, row)
	local b = make("TextButton", { Size = UDim2.fromOffset(130, 36), Position = UDim2.new(1, -6, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), BackgroundColor3 = Color3.fromRGB(255, 200, 60), Font = FONT, TextScaled = true, TextColor3 = Color3.fromRGB(60, 40, 20), Text = "", ZIndex = 13 }, row)
	corner(b, 10)
	make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, b)
	pressAnim(b)
	b.Activated:Connect(function()
		local ok, msg = remotes.BuyStarUpgrade:InvokeServer(u.id)
		if ok then sfx("Achat", 1.2) end
		flash(msg, ok and Color3.fromRGB(255, 230, 90) or Color3.fromRGB(255, 110, 110), 1.2)
	end)
	starRows[u.id] = { title = title, button = b, upgrade = u }
end

local function refreshRebirth()
	local stats = player:FindFirstChild("leaderstats")
	local force = stats and stats:FindFirstChild("Force") and stats.Force.Value or 0
	local rebirths = player:GetAttribute("Rebirths") or 0
	local stars = player:GetAttribute("Stars") or 0
	local need = Config.getRebirthRequirement(rebirths)
	local gain = Config.getRebirthStars(rebirths)
	rebirthInfo.Text = "Tu repars à zéro (pièces, Force, améliorations) mais tu GARDES tes avions, ton record et tes compagnons. Et tu deviens plus fort pour toujours :"
	local function mx(v) return "x" .. (math.floor(v * 100 + 0.5) / 100) end
	local r, n = rebirths, rebirths + 1
	local arrow = "  <font color=\"#FFE066\">→ "
	bonusLines[1].Text = "💪 Force par clic : " .. mx(1 + Config.REBIRTH_FORCE_BONUS * r) .. arrow .. mx(1 + Config.REBIRTH_FORCE_BONUS * n) .. "</font>"
	bonusLines[2].Text = "💰 Pièces : " .. mx(Config.getRebirthCoinMultiplier(r)) .. arrow .. mx(Config.getRebirthCoinMultiplier(n)) .. "</font>"
	bonusLines[3].Text = "⚡ Clics d'entraînement : " .. string.format("%.1f", 1 / Config.getTrainCooldown(r)) .. "/s" .. arrow .. string.format("%.1f", 1 / Config.getTrainCooldown(n)) .. "/s</font>"
	bonusLines[4].Text = "🏃 Vitesse de course : " .. Config.getWalkSpeed(r) .. arrow .. Config.getWalkSpeed(n) .. "</font>"
	bonusLines[5].Text = "🚀 Vitesse de lancer : +" .. math.floor(Config.REBIRTH_LAUNCH_BONUS * r * 100 + 0.5) .. "%" .. arrow .. "+" .. math.floor(Config.REBIRTH_LAUNCH_BONUS * n * 100 + 0.5) .. "%</font>"
	doRebirth.Text = force >= need and ("🌟 RENAÎTRE ! (+" .. gain .. " ⭐)") or ("Force : " .. Config.formatNumber(force) .. " / " .. Config.formatNumber(need))
	doRebirth.BackgroundColor3 = force >= need and Color3.fromRGB(255, 200, 60) or Color3.fromRGB(150, 130, 150)
	starsLabel.Text = "⭐ " .. stars .. " Étoiles   •   Renaissances : " .. rebirths
	local badge = rebirthButton:FindFirstChild("Badge")
	if badge then badge.Visible = force >= need end
	for id, r in pairs(starRows) do
		local lvl = player:GetAttribute("Star_" .. id) or 0
		r.title.Text = r.upgrade.name .. "  (niv. " .. lvl .. "/" .. r.upgrade.max .. ")"
		if lvl >= r.upgrade.max then
			r.button.Text = "MAX"
			r.button.BackgroundColor3 = Color3.fromRGB(120, 120, 150)
		else
			local cost = Config.getStarCost(r.upgrade, lvl)
			r.button.Text = "⭐ " .. cost
			r.button.BackgroundColor3 = stars >= cost and Color3.fromRGB(255, 200, 60) or Color3.fromRGB(150, 130, 150)
		end
	end
end
player.AttributeChanged:Connect(refreshRebirth)
task.spawn(function()
	local stats = player:WaitForChild("leaderstats")
	stats:WaitForChild("Force").Changed:Connect(refreshRebirth)
	refreshRebirth()
end)

local function setRebirthOpen(open)
	if open and state ~= "idle" then return end
	rebirthPanel.Visible = open
	if open then
		hangarPanel.Visible = false
		refreshRebirth()
	end
end
rebirthButton.Activated:Connect(function() setRebirthOpen(not rebirthPanel.Visible) end)
closeRebirth.Activated:Connect(function() setRebirthOpen(false) end)
doRebirth.Activated:Connect(function()
	local ok, msg = remotes.Rebirth:InvokeServer()
	if ok then
		sfx("Record")
		burst(camera.CFrame.Position + camera.CFrame.LookVector * 12, { Color3.fromRGB(255, 230, 90), Color3.fromRGB(200, 150, 255), Color3.new(1, 1, 1) }, 90, 30, 1.2, 2)
		flash("🌟 RENAISSANCE ! " .. msg, Color3.fromRGB(255, 230, 90), 2)
	else
		flash(msg, Color3.fromRGB(255, 110, 110), 1.4)
	end
end)
local autel = workspace.Monde.Lobby:FindFirstChild("AutelEtoiles")
local rebirthPrompt = autel and autel:FindFirstChild("OuvrirRepliage", true)
if rebirthPrompt then
	rebirthPrompt.Triggered:Connect(function() setRebirthOpen(true) end)
end
local autelStar = autel and autel:FindFirstChild("Etoile")
if autelStar then
	local base = autelStar:GetPivot()
	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		autelStar:PivotTo(CFrame.new(base.Position + Vector3.new(0, math.sin(t * 1.3) * 0.7, 0)) * CFrame.Angles(0, t * 0.9, 0))
	end)
end

-- Décor du lobby : avions en papier qui tournent au-dessus de la place, statue qui flotte
local lobbyDeco = workspace.Monde.Lobby:FindFirstChild("Deco")
if lobbyDeco then
	local volants = lobbyDeco:FindFirstChild("AvionsVolants")
	local statuePlane = lobbyDeco:FindFirstChild("Statue") and lobbyDeco.Statue:FindFirstChild("GrandAvion")
	local statueBase = statuePlane and statuePlane:GetPivot()
	local center = Vector3.new(-100, 44, 0)
	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		if volants then
			for _, p in volants:GetChildren() do
				local a = t * 0.35 + (p:GetAttribute("Phase") or 0)
				local pos = center + Vector3.new(math.cos(a) * 26, math.sin(a * 2 + 1) * 3, math.sin(a) * 26)
				local tangent = Vector3.new(-math.sin(a), 0, math.cos(a))
				p:PivotTo(CFrame.lookAt(pos, pos + tangent) * CFrame.Angles(0, 0, math.rad(22)))
			end
		end
		if statuePlane then
			statuePlane:PivotTo(statueBase + Vector3.new(0, math.sin(t * 0.8) * 1.2, 0))
		end
	end)
end

-------------------------------------------------------------------------------
-- COLLECTION : les objets trouvés dans les bulles mystère
-------------------------------------------------------------------------------
local collectionButton = make("TextButton", { Size = UDim2.fromOffset(230, 48), Position = UDim2.fromOffset(12, 294), BackgroundColor3 = Color3.fromRGB(60, 190, 160), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "📖 COLLECTION" }, gui)
corner(collectionButton, 12)
stroke(collectionButton, 2)
make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, collectionButton)
pressAnim(collectionButton)

local collectionPanel = make("Frame", { Size = UDim2.fromOffset(600, 540), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(30, 70, 80), Visible = false, ZIndex = 10 }, gui)
corner(collectionPanel, 18)
stroke(collectionPanel, 3)
gradient(collectionPanel, Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 200, 210))
make("TextLabel", { Size = UDim2.new(1, -80, 0, 40), Position = UDim2.fromOffset(20, 8), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1), Text = "📖 COLLECTION", ZIndex = 11 }, collectionPanel)
local closeCollection = make("TextButton", { Size = UDim2.fromOffset(44, 44), Position = UDim2.new(1, -12, 0, 8), AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = Color3.fromRGB(230, 80, 80), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "X", ZIndex = 11 }, collectionPanel)
corner(closeCollection, 22)
pressAnim(closeCollection)
local collectionInfo = make("TextLabel", { Size = UDim2.new(1, -40, 0, 24), Position = UDim2.fromOffset(20, 52), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(220, 250, 240), Text = "", ZIndex = 11 }, collectionPanel)
-- les chances de chaque rareté (affichées clairement)
local chanceRow = make("Frame", { Size = UDim2.new(1, -40, 0, 26), Position = UDim2.fromOffset(20, 82), BackgroundTransparency = 1, ZIndex = 11 }, collectionPanel)
make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, chanceRow)
for i, r in ipairs(Config.Rarities) do
	local chip = make("TextLabel", { Size = UDim2.new(0.2, -5, 1, 0), BackgroundColor3 = r.color, Font = FONT, TextScaled = true, TextColor3 = Color3.fromRGB(30, 30, 40), Text = r.id .. " " .. r.weight .. "%", LayoutOrder = i, ZIndex = 12 }, chanceRow)
	corner(chip, 8)
	make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) }, chip)
end
local itemGrid = make("Frame", { Size = UDim2.new(1, -40, 1, -130), Position = UDim2.fromOffset(20, 118), BackgroundTransparency = 1, ZIndex = 11 }, collectionPanel)
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, itemGrid)
local itemCells = {}
for zi, zone in ipairs(Config.Zones) do
	local row = make("Frame", { Size = UDim2.new(1, 0, 0, 92), BackgroundTransparency = 1, LayoutOrder = zi, ZIndex = 11 }, itemGrid)
	make("TextLabel", { Size = UDim2.new(1, 0, 0, 18), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1), Text = zone.name, ZIndex = 12 }, row)
	local cells = make("Frame", { Size = UDim2.new(1, 0, 0, 70), Position = UDim2.fromOffset(0, 20), BackgroundTransparency = 1, ZIndex = 11 }, row)
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, cells)
	local order = 0
	for _, it in ipairs(Config.Items) do
		if it.zone == zone.name then
			order += 1
			local rarity = Config.getRarity(it.rarity)
			local cell = make("Frame", { Size = UDim2.new(0.2, -7, 1, 0), BackgroundColor3 = Color3.fromRGB(40, 45, 60), LayoutOrder = order, ZIndex = 12 }, cells)
			corner(cell, 10)
			make("UIStroke", { Thickness = 3, Color = rarity.color }, cell)
			local icon = make("TextLabel", { Size = UDim2.new(1, 0, 0, 44), Position = UDim2.fromOffset(0, 4), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = "?", TextColor3 = Color3.fromRGB(120, 120, 140), ZIndex = 13 }, cell)
			local label = make("TextLabel", { Size = UDim2.new(1, -6, 0, 24), Position = UDim2.new(0, 3, 1, -26), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextWrapped = true, TextColor3 = rarity.color, Text = "???", ZIndex = 13 }, cell)
			itemCells[it.id] = { icon = icon, label = label, item = it }
		end
	end
end

local function refreshCollection()
	local unique = 0
	for id, c in pairs(itemCells) do
		local n = countOwnedItem(id)
		if n > 0 then
			unique += 1
			c.icon.Text = c.item.icon
			c.label.Text = c.item.name .. (n > 1 and (" x" .. n) or "")
		else
			c.icon.Text = "?"
			c.label.Text = c.item.rarity
		end
	end
	local bonus = math.floor((Config.getCollectionMultiplier(unique) - 1) * 100 + 0.5)
	collectionInfo.Text = unique .. " / " .. #Config.Items .. " objets  •  Bonus : +" .. bonus .. "% de pièces  •  Attrape les bulles ❓ en vol !"
end
player.AttributeChanged:Connect(function(name)
	if name == "Items" then refreshCollection() end
end)
refreshCollection()

local function setCollectionOpen(open)
	if open and state ~= "idle" then return end
	collectionPanel.Visible = open
	if open then
		hangarPanel.Visible = false
		rebirthPanel.Visible = false
		refreshCollection()
		local s = collectionPanel:FindFirstChildOfClass("UIScale") or make("UIScale", {}, collectionPanel)
		s.Scale = 0.8
		TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
end
collectionButton.Activated:Connect(function() setCollectionOpen(not collectionPanel.Visible) end)
closeCollection.Activated:Connect(function() setCollectionOpen(false) end)

-------------------------------------------------------------------------------
-- BOUTIQUE (gamepasses) : prête, mais les passes ne sont pas encore créés
-------------------------------------------------------------------------------
local MarketplaceService = game:GetService("MarketplaceService")
local storeButton = make("TextButton", { Size = UDim2.fromOffset(230, 48), Position = UDim2.fromOffset(12, 350), BackgroundColor3 = Color3.fromRGB(255, 170, 40), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "🛒 BOUTIQUE" }, gui)
corner(storeButton, 12)
stroke(storeButton, 2)
make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, storeButton)
pressAnim(storeButton)

local storePanel = make("Frame", { Size = UDim2.fromOffset(560, 420), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.fromRGB(90, 55, 20), Visible = false, ZIndex = 10 }, gui)
corner(storePanel, 18)
stroke(storePanel, 3)
gradient(storePanel, Color3.fromRGB(255, 255, 255), Color3.fromRGB(210, 180, 150))
make("TextLabel", { Size = UDim2.new(1, -80, 0, 40), Position = UDim2.fromOffset(20, 8), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1), Text = "🛒 BOUTIQUE", ZIndex = 11 }, storePanel)
local closeStore = make("TextButton", { Size = UDim2.fromOffset(44, 44), Position = UDim2.new(1, -12, 0, 8), AnchorPoint = Vector2.new(1, 0), BackgroundColor3 = Color3.fromRGB(230, 80, 80), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "X", ZIndex = 11 }, storePanel)
corner(closeStore, 22)
pressAnim(closeStore)
local passList = make("ScrollingFrame", { Size = UDim2.new(1, -28, 1, -70), Position = UDim2.fromOffset(20, 58), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 8, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 11 }, storePanel)
make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, passList)

local autoClickOn = true
local passRows = {}
local refreshStore
for i, gp in ipairs(Config.GamePasses) do
	local row = make("Frame", { Size = UDim2.new(1, 0, 0, 80), BackgroundColor3 = Color3.fromRGB(120, 75, 35), LayoutOrder = i, ZIndex = 12 }, passList)
	corner(row, 12)
	make("TextLabel", { Size = UDim2.fromOffset(64, 64), Position = UDim2.fromOffset(8, 8), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = gp.icon, ZIndex = 13 }, row)
	make("TextLabel", { Size = UDim2.new(1, -230, 0, 30), Position = UDim2.fromOffset(80, 8), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1), Text = gp.name, ZIndex = 13 }, row)
	make("TextLabel", { Size = UDim2.new(1, -230, 0, 34), Position = UDim2.fromOffset(80, 40), BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextScaled = true, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Color3.fromRGB(255, 235, 210), Text = gp.desc, ZIndex = 13 }, row)
	local b = make("TextButton", { Size = UDim2.fromOffset(130, 44), Position = UDim2.new(1, -10, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), BackgroundColor3 = Color3.fromRGB(80, 200, 100), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "", ZIndex = 13 }, row)
	corner(b, 10)
	stroke(b, 2)
	make("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, b)
	pressAnim(b)
	b.Activated:Connect(function()
		local owned = player:GetAttribute("Pass_" .. gp.key) == true
		if owned then
			if gp.key == "AutoClic" then
				autoClickOn = not autoClickOn
			end
		elseif gp.id and gp.id > 0 then
			MarketplaceService:PromptGamePassPurchase(player, gp.id)
		else
			flash("Bientôt disponible !", Color3.fromRGB(255, 220, 120), 1.2)
		end
		refreshStore()
	end)
	passRows[gp.key] = { button = b, pass = gp }
end

-- Packs de pièces (achats uniques en Robux) : la quantité grandit avec ta progression
make("TextLabel", { Size = UDim2.new(1, -12, 0, 34), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 230, 120), Text = "💰 PACKS DE PIÈCES", LayoutOrder = 50, ZIndex = 12 }, passList)
local productRows = {}
for i, pr in ipairs(Config.Products) do
	local row = make("Frame", { Size = UDim2.new(1, -12, 0, 64), BackgroundColor3 = Color3.fromRGB(140, 95, 30), LayoutOrder = 50 + i, ZIndex = 12 }, passList)
	corner(row, 12)
	make("TextLabel", { Size = UDim2.fromOffset(50, 50), Position = UDim2.fromOffset(8, 7), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = pr.icon, ZIndex = 13 }, row)
	local title = make("TextLabel", { Size = UDim2.new(1, -220, 0, 26), Position = UDim2.fromOffset(66, 6), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.new(1, 1, 1), Text = pr.name, ZIndex = 13 }, row)
	local amount = make("TextLabel", { Size = UDim2.new(1, -220, 0, 22), Position = UDim2.fromOffset(66, 34), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(255, 220, 100), Text = "", ZIndex = 13 }, row)
	local b = make("TextButton", { Size = UDim2.fromOffset(120, 40), Position = UDim2.new(1, -10, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), BackgroundColor3 = Color3.fromRGB(80, 200, 100), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = pr.id > 0 and ("R$ " .. pr.price) or "Bientôt", ZIndex = 13 }, row)
	corner(b, 10)
	make("UIPadding", { PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7) }, b)
	pressAnim(b)
	b.Activated:Connect(function()
		if pr.id > 0 then
			MarketplaceService:PromptProductPurchase(player, pr.id)
		else
			flash("Bientôt disponible !", Color3.fromRGB(255, 220, 120), 1.2)
		end
	end)
	productRows[i] = { amount = amount, product = pr }
end
local function refreshProducts()
	for _, r in ipairs(productRows) do
		r.amount.Text = "+" .. Config.formatNumber(r.product.units * Config.rewardUnit(player:GetAttribute("S_BestEarn") or 0)) .. " pièces"
	end
end
player:GetAttributeChangedSignal("S_BestEarn"):Connect(refreshProducts)
refreshProducts()

function refreshStore()
	for key, r in pairs(passRows) do
		local owned = player:GetAttribute("Pass_" .. key) == true
		if owned and key == "AutoClic" then
			r.button.Text = autoClickOn and "✅ ON" or "⏸️ OFF"
			r.button.BackgroundColor3 = autoClickOn and Color3.fromRGB(80, 200, 100) or Color3.fromRGB(150, 130, 130)
		elseif owned then
			r.button.Text = "✅ Activé"
			r.button.BackgroundColor3 = Color3.fromRGB(120, 120, 150)
		elseif r.pass.id and r.pass.id > 0 then
			r.button.Text = "R$ " .. r.pass.price
			r.button.BackgroundColor3 = Color3.fromRGB(80, 200, 100)
		else
			r.button.Text = "Bientôt"
			r.button.BackgroundColor3 = Color3.fromRGB(150, 130, 130)
		end
	end
end
player.AttributeChanged:Connect(function(name)
	if string.sub(name, 1, 5) == "Pass_" then refreshStore() end
end)
refreshStore()

local function setStoreOpen(open)
	if open and state ~= "idle" then return end
	storePanel.Visible = open
	if open then
		hangarPanel.Visible = false
		refreshStore()
		local s = storePanel:FindFirstChildOfClass("UIScale") or make("UIScale", {}, storePanel)
		s.Scale = 0.8
		TweenService:Create(s, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
end
storeButton.Activated:Connect(function() setStoreOpen(not storePanel.Visible) end)
closeStore.Activated:Connect(function() setStoreOpen(false) end)

-- Auto-entraînement (gamepass)
task.spawn(function()
	while true do
		task.wait(Config.AUTO_CLICK_INTERVAL)
		if autoClickOn and player:GetAttribute("Pass_AutoClic") == true and state == "idle" then
			train()
		end
	end
end)

-- Bonus amis
local friendLabel = make("TextLabel", { Size = UDim2.fromOffset(255, 22), Position = UDim2.new(0, 16, 1, -130), AnchorPoint = Vector2.new(0, 1), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(140, 255, 170), Text = "" }, gui)
make("UIStroke", { Thickness = 2, Color = Color3.fromRGB(20, 40, 30) }, friendLabel)
local function refreshFriendLabel()
	local n = math.min(player:GetAttribute("Friends") or 0, Config.MAX_FRIENDS)
	friendLabel.Text = n > 0 and ("👥 " .. n .. " ami(s) ici : +" .. math.floor(n * Config.FRIEND_BONUS * 100) .. "% Force") or "👥 Invite tes amis : +5% Force chacun !"
end
player:GetAttributeChangedSignal("Friends"):Connect(refreshFriendLabel)
refreshFriendLabel()

-------------------------------------------------------------------------------
-- DÉBUT RAPIDE : petit guide pour les nouveaux joueurs
-------------------------------------------------------------------------------
local guideLabel = make("TextLabel", { Size = UDim2.fromOffset(440, 40), Position = UDim2.new(0.5, 0, 1, -140), AnchorPoint = Vector2.new(0.5, 1), BackgroundColor3 = Color3.fromRGB(30, 30, 60), BackgroundTransparency = 0.2, Font = FONT, TextScaled = true, TextColor3 = Color3.fromRGB(255, 240, 150), Text = "", Visible = false }, gui)
corner(guideLabel, 12)
stroke(guideLabel, 2)
make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, guideLabel)

-- un cadre jaune qui clignote autour du bouton à utiliser
local function guideHalo(button)
	local h = button:FindFirstChild("GuideHalo")
	if not h then
		h = make("Frame", { Name = "GuideHalo", Size = UDim2.new(1, 12, 1, 12), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), BackgroundTransparency = 1, Visible = false, ZIndex = button.ZIndex + 1 }, button)
		corner(h, 18)
		make("UIStroke", { Thickness = 5, Color = Color3.fromRGB(255, 235, 60) }, h)
	end
	return h
end
local guideTargets = { launchButton, trainButton, shopRows.Glide and shopRows.Glide.buy }

local function getGuideStep()
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return nil end
	local record = stats.Record.Value
	local coins = stats["Pièces"].Value
	local glide = player:GetAttribute("Lvl_Glide") or 0
	if (player:GetAttribute("Rebirths") or 0) > 0 then return nil end
	if record == 0 then
		return "👉 Clique sur LANCER, puis STOP quand la jauge est pleine !", launchButton
	end
	if glide == 0 then
		if coins >= Config.getCost(Config.getUpgrade("Glide"), 0) then
			shop.Visible = true
			return "⬆️ Achète « Pliage expert » à droite pour planer plus loin !", shopRows.Glide and shopRows.Glide.buy
		end
		return "✈️ Relance ! Passe dans les anneaux et vise les cibles 🎯", launchButton
	end
	if stats.Force.Value < 30 then
		return "💪 Clique sur S'ENTRAÎNER pour lancer plus fort !", trainButton
	end
	return nil
end

RunService.RenderStepped:Connect(function()
	local text, target = nil, nil
	if state == "idle" then
		text, target = getGuideStep()
	end
	guideLabel.Visible = text ~= nil
	if text then guideLabel.Text = text end
	local blink = math.abs(math.sin(os.clock() * 4))
	for _, b in ipairs(guideTargets) do
		if b then
			local h = guideHalo(b)
			h.Visible = b == target
			h.UIStroke.Transparency = 1 - blink
		end
	end
end)

-- La vitrine du hangar tourne doucement (et les hélices aussi)
local showcase = {}
for _, m in ipairs(hangar:WaitForChild("Vitrine"):GetChildren()) do
	if m:IsA("Model") then
		table.insert(showcase, { model = m, base = m:GetPivot(), spin = setupSpinner(m) })
	end
end
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	for i, s in ipairs(showcase) do
		s.model:PivotTo(CFrame.new(s.base.Position + Vector3.new(0, math.sin(t * 1.5 + i) * 0.6, 0)) * CFrame.Angles(0, t * 0.6 + i, 0))
		s.spin(t * 20)
	end
end)

-------------------------------------------------------------------------------
-- HABILLAGE FINAL DE L'INTERFACE : barre du haut, menu en tuiles, panneaux animés
-------------------------------------------------------------------------------
do
	-- 1) Barre du haut : 3 pastilles (pièces, Force, record)
	statsFrame.Name = "BarreHaut"
	flightFrame.Name = "InfosVol"
	statsFrame.Size = UDim2.fromOffset(600, 48)
	statsFrame.Position = UDim2.new(0.5, 0, 0, 6)
	statsFrame.AnchorPoint = Vector2.new(0.5, 0)
	statsFrame.BackgroundTransparency = 1
	for _, c in ipairs(statsFrame:GetChildren()) do
		if c:IsA("UIStroke") or c:IsA("UIGradient") then c:Destroy() end
	end
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, statsFrame)
	make("UIScale", { Scale = 1 }, statsFrame)
	local pillColors = {
		{ coinsLabel, Color3.fromRGB(255, 196, 50), Color3.fromRGB(120, 70, 0), 1, 200 },
		{ forceLabel, Color3.fromRGB(255, 110, 90), Color3.fromRGB(110, 20, 20), 2, 180 },
		{ bestLabel, Color3.fromRGB(110, 170, 255), Color3.fromRGB(20, 40, 110), 3, 180 },
	}
	for _, p in ipairs(pillColors) do
		local lbl = p[1]
		lbl.Size = UDim2.fromOffset(p[5], 44)
		lbl.Position = UDim2.new()
		lbl.LayoutOrder = p[4]
		lbl.BackgroundTransparency = 0
		lbl.BackgroundColor3 = p[2]
		lbl.TextColor3 = Color3.new(1, 1, 1)
		lbl.TextXAlignment = Enum.TextXAlignment.Center
		for _, c in ipairs(lbl:GetChildren()) do
			if c:IsA("UIStroke") then c:Destroy() end
		end
		corner(lbl, 22)
		make("UIStroke", { Thickness = 3, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, lbl)
		make("UIStroke", { Thickness = 2, Color = p[3] }, lbl)
		make("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 205, 215)), Rotation = 90 }, lbl)
		make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, lbl)
	end
	flightFrame.Position = UDim2.new(0.5, 0, 0, 62)

	-- 2) Menu en tuiles carrées à gauche
	hangarPanel.Name = "PanneauHangar"
	rebirthPanel.Name = "PanneauRepliage"
	collectionPanel.Name = "PanneauCollection"
	storePanel.Name = "PanneauBoutique"
	local menu = make("Frame", { Name = "Menu", Size = UDim2.fromOffset(180, 400), Position = UDim2.new(0, 10, 0, 62), AnchorPoint = Vector2.new(0, 0), BackgroundTransparency = 1 }, gui)
	local menuScale = make("UIScale", { Scale = 1 }, menu)
	make("UIGridLayout", { CellSize = UDim2.fromOffset(84, 84), CellPadding = UDim2.fromOffset(10, 10), FillDirectionMaxCells = 2, SortOrder = Enum.SortOrder.LayoutOrder }, menu)
	local upgradeTile = make("TextButton", { Size = UDim2.fromOffset(230, 48), BackgroundColor3 = Color3.fromRGB(80, 200, 110), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "" }, gui)
	corner(upgradeTile, 12)
	stroke(upgradeTile, 2)
	pressAnim(upgradeTile)
	upgradeTile.Activated:Connect(function()
		shop.Visible = not shop.Visible
	end)
	shopToggle.Visible = false
	shopToggle:GetPropertyChangedSignal("Visible"):Connect(function() shopToggle.Visible = false end)
	local tiles = {
		{ hangarButton, "✈️", "AVIONS" },
		{ upgradeTile, "🛠️", "AMÉLIO" },
		{ rebirthButton, "🌟", "RENAISSANCE" },
		{ collectionButton, "📖", "COLLECTION" },
		{ storeButton, "🛒", "BOUTIQUE" },
	}
	for i, t in ipairs(tiles) do
		local b = t[1]
		b.Parent = menu
		b.LayoutOrder = i
		b.Size = UDim2.fromOffset(84, 84)
		b.Position = UDim2.new()
		b.Text = ""
		for _, c in ipairs(b:GetChildren()) do
			if c:IsA("UIPadding") or c:IsA("UICorner") then c:Destroy() end
		end
		corner(b, 20)
		if not b:FindFirstChildOfClass("UIGradient") then
			make("UIGradient", { Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 205)), Rotation = 90 }, b)
		end
		local s = b:FindFirstChildOfClass("UIStroke")
		if s then s.Thickness = 3; s.Color = Color3.new(1, 1, 1); s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border end
		make("TextLabel", { Name = "Icone", Size = UDim2.new(1, -18, 0, 46), Position = UDim2.fromOffset(9, 7), BackgroundTransparency = 1, Font = FONT, TextScaled = true, Text = t[2], ZIndex = b.ZIndex + 1 }, b)
		local cap = make("TextLabel", { Name = "Legende", Size = UDim2.new(1, -8, 0, 20), Position = UDim2.new(0, 4, 1, -25), BackgroundTransparency = 1, Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = t[3], ZIndex = b.ZIndex + 1 }, b)
		make("UIStroke", { Thickness = 2, Color = Color3.fromRGB(20, 20, 40) }, cap)
	end
	local badge = make("TextLabel", { Name = "Badge", Size = UDim2.fromOffset(28, 28), Position = UDim2.new(1, -18, 0, -8), BackgroundColor3 = Color3.fromRGB(255, 60, 70), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "!", Visible = false, ZIndex = rebirthButton.ZIndex + 2 }, rebirthButton)
	corner(badge, 14)
	make("UIStroke", { Thickness = 2, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, badge)
	task.spawn(refreshRebirth)
	local upBadge = badge:Clone()
	upBadge.Name = "Badge"
	upBadge.Text = "!"
	upBadge.ZIndex = upgradeTile.ZIndex + 2
	upBadge.Parent = upgradeTile

	-- "+" sur la pastille des pièces : ouvre la boutique
	local plus = make("TextButton", { Name = "Plus", Size = UDim2.fromOffset(30, 30), Position = UDim2.new(1, 6, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), BackgroundColor3 = Color3.fromRGB(80, 210, 100), Font = FONT, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Text = "+", ZIndex = coinsLabel.ZIndex + 2 }, coinsLabel)
	corner(plus, 15)
	make("UIStroke", { Thickness = 2, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, plus)
	pressAnim(plus)
	plus.Activated:Connect(function()
		storePanel.Visible = true
	end)

	-- petite animation : le badge rebondit, la tuile Amélio brille quand on peut acheter
	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		badge.Rotation = math.sin(t * 6) * 12
		local canBuy = false
		local coins = getCoins()
		for id, row in pairs(shopRows) do
			local lvl = getLevel(id)
			if lvl < row.upgrade.max and coins >= Config.getCost(row.upgrade, lvl, player:GetAttribute("Rebirths") or 0) then canBuy = true end
		end
		upgradeTile.Icone.Rotation = canBuy and math.sin(t * 5) * 10 or 0
		upBadge.Visible = canBuy and not shop.Visible
		upBadge.Rotation = badge.Rotation
		upgradeTile.BackgroundColor3 = canBuy and Color3.fromRGB(80, 220, 110) or Color3.fromRGB(90, 150, 110)
	end)

	-- pendant le vol, on range le menu et les panneaux pour bien voir le décor
	local lastFlying = false
	local shopWasOpen = shop.Visible
	RunService.RenderStepped:Connect(function()
		local flying = state == "flying" or state == "landed"
		if flying ~= lastFlying then
			lastFlying = flying
			menu.Visible = not flying
			friendLabel.Visible = not flying
			if flying then
				shopWasOpen = shop.Visible
				shop.Visible = false
			else
				shop.Visible = shopWasOpen
			end
		end
	end)

	-- adapte la taille sur petits écrans (téléphones)
	local function rescale()
		local h = gui.AbsoluteSize.Y > 0 and gui.AbsoluteSize.Y or camera.ViewportSize.Y
		-- le menu tient entre la barre du haut et les boutons du bas
		local menuH = math.max(menu.Size.Y.Offset, 100)
		local k = math.clamp((h - 62 - 175) / menuH, 0.45, 1)
		menuScale.Scale = k
		statsFrame.UIScale.Scale = math.clamp(camera.ViewportSize.X / 1100, 0.55, 1)
	end
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	menu:GetPropertyChangedSignal("Size"):Connect(rescale)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
	task.delay(1, rescale)
	task.delay(3, rescale)
	rescale()

	-- 3) Panneau des améliorations : à droite, s'ouvre avec la tuile
	shop.Position = UDim2.new(1, -12, 0.5, 20)

	-- 4) Reflet qui passe sur le bouton LANCER
	local shineHolder = make("CanvasGroup", { Name = "BrillanceCadre", Size = UDim2.new(1, 0, 1, 16), Position = UDim2.fromOffset(0, -8), BackgroundTransparency = 1, ZIndex = launchButton.ZIndex + 1 }, launchButton)
	corner(shineHolder, 16)
	local shine = make("Frame", { Name = "Brillance", Size = UDim2.new(0, 40, 2, 0), Position = UDim2.new(-0.3, 0, -0.5, 0), Rotation = 20, BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.55, BorderSizePixel = 0 }, shineHolder)
	task.spawn(function()
		while true do
			shine.Position = UDim2.new(-0.3, 0, -0.5, 0)
			TweenService:Create(shine, TweenInfo.new(0.7, Enum.EasingStyle.Quad), { Position = UDim2.new(1.2, 0, -0.5, 0) }):Play()
			task.wait(2.6)
		end
	end)

	-- 5) Les panneaux s'ouvrent avec un petit "pop" et floutent le décor
	local blur = Instance.new("BlurEffect")
	blur.Size = 0
	blur.Parent = camera
	local panels = { hangarPanel, rebirthPanel, collectionPanel, storePanel }
	local function anyOpen()
		for _, p in ipairs(panels) do
			if p.Visible then return true end
		end
		return false
	end
	for _, p in ipairs(panels) do
		local sc = p:FindFirstChildOfClass("UIScale") or make("UIScale", { Scale = 1 }, p)
		p:GetPropertyChangedSignal("Visible"):Connect(function()
			if p.Visible then
				local vs = gui.AbsoluteSize
				local fit = math.min(1, (vs.X - 20) / p.Size.X.Offset, (vs.Y - 20) / p.Size.Y.Offset)
				sc.Scale = 0.6 * fit
				TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = fit }):Play()
				sfx("Bulle", 1.4, 0.3)
			end
			TweenService:Create(blur, TweenInfo.new(0.25), { Size = anyOpen() and 12 or 0 }):Play()
		end)
	end
end
