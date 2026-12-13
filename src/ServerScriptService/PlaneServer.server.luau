-- PlaneServer : gère l'argent, le record, la Force, les avions, les améliorations et la sauvegarde.
-- Le serveur est le "chef" : c'est lui qui donne les pièces et la Force, pas le joueur.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")

local Config = require(ReplicatedStorage:WaitForChild("PlaneConfig"))
local remotes = ReplicatedStorage:WaitForChild("PlaneRemotes")
local padsFolder = workspace:WaitForChild("Monde"):WaitForChild("Lobby"):WaitForChild("TapisEntrainement")

local store = nil
local okStore = pcall(function()
	store = DataStoreService:GetDataStore("PaperPlane_v1")
end)
if not okStore then
	warn("[PlaneServer] Sauvegarde désactivée (normal tant que le jeu n'est pas publié).")
end

-- Liens avec PlaneExtras (défis, cadeaux, codes, Noël)
local hooks = game:GetService("ServerStorage"):FindFirstChild("PlaneHooks")
if not hooks then
	hooks = Instance.new("Folder")
	hooks.Name = "PlaneHooks"
	Instance.new("BindableEvent", hooks).Name = "ThrowDone"
	Instance.new("BindableEvent", hooks).Name = "Trained"
	Instance.new("BindableFunction", hooks).Name = "GrantPlane"
	Instance.new("BindableFunction", hooks).Name = "GiveItem"
	Instance.new("BindableFunction", hooks).Name = "SaveNow"
	hooks.Parent = game:GetService("ServerStorage")
end

local throwStart = {} -- [player] = heure du début du lancer
local lastTrain = {} -- [player] = heure du dernier clic d'entraînement
local owned = {} -- [player] = { [planeId] = true }
local forceCarry = {} -- [player] = morceau de Force pas encore donné
local items = {} -- [player] = { [itemId] = nombre trouvé }
local rng = Random.new()

local function itemsToString(player)
	local list = {}
	for id, n in pairs(items[player] or {}) do
		table.insert(list, id .. ":" .. n)
	end
	return table.concat(list, ",")
end

local function uniqueItems(player)
	local n = 0
	for _ in pairs(items[player] or {}) do n += 1 end
	return n
end

local function getLevel(player, id)
	return player:GetAttribute("Lvl_" .. id) or 0
end

local function getStarLevel(player, id)
	return player:GetAttribute("Star_" .. id) or 0
end

-------------------------------------------------------------------------------
-- Gamepasses : le serveur vérifie lui-même si le joueur possède le pass
-------------------------------------------------------------------------------
local MarketplaceService = game:GetService("MarketplaceService")

local function getPasses(player)
	local has = {}
	for _, gp in ipairs(Config.GamePasses) do
		has[gp.key] = player:GetAttribute("Pass_" .. gp.key) == true
	end
	return has
end

local function addVipBadge(player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not head or head:FindFirstChild("BadgeVIP") then return end
	local bb = Instance.new("BillboardGui")
	bb.Name = "BadgeVIP"; bb.Size = UDim2.fromOffset(90, 34); bb.StudsOffset = Vector3.new(0, 2.6, 0); bb.MaxDistance = 80
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.Font = Enum.Font.FredokaOne; t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(255, 215, 60); t.Text = "👑 VIP"
	local s = Instance.new("UIStroke"); s.Thickness = 2; s.Color = Color3.fromRGB(80, 50, 0); s.Parent = t
	t.Parent = bb; bb.Parent = head
end

local function checkPasses(player)
	for _, gp in ipairs(Config.GamePasses) do
		if gp.id and gp.id > 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, gp.id)
			end)
			if ok and owns then
				player:SetAttribute("Pass_" .. gp.key, true)
			end
		end
	end
	if player:GetAttribute("Pass_VIP") then addVipBadge(player) end
end

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
	if not purchased then return end
	for _, gp in ipairs(Config.GamePasses) do
		if gp.id == passId then
			player:SetAttribute("Pass_" .. gp.key, true)
			if gp.key == "VIP" then addVipBadge(player) end
		end
	end
end)

Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function()
		task.wait(1)
		if player:GetAttribute("Pass_VIP") then addVipBadge(player) end
	end)
	task.spawn(checkPasses, player)
end)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(checkPasses, p) end

local function ownedToString(player)
	local list = {}
	for _, p in ipairs(Config.Planes) do
		if owned[player] and owned[player][p.id] then
			table.insert(list, p.id)
		end
	end
	return table.concat(list, ",")
end

local function loadData(player)
	local data = nil
	if store then
		local ok, result = pcall(function()
			return store:GetAsync("Player_" .. player.UserId)
		end)
		if ok then
			data = result
		else
			warn("[PlaneServer] Chargement impossible :", result)
		end
	end
	return data or {}
end

local function saveData(player)
	if not store then return end
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return end
	local data = {
		Coins = stats["Pièces"].Value,
		Best = stats.Record.Value,
		Force = stats.Force.Value,
		Levels = {},
		Owned = ownedToString(player),
		Equipped = player:GetAttribute("EquippedPlane"),
		Stars = player:GetAttribute("Stars") or 0,
		Rebirths = player:GetAttribute("Rebirths") or 0,
		StarLevels = {},
		Items = items[player] or {},
		Extra = {},
	}
	-- tous les attributs "S_..." sont sauvegardés automatiquement (défis, série de jours, flocons...)
	for name, value in pairs(player:GetAttributes()) do
		if string.sub(name, 1, 2) == "S_" then
			data.Extra[name] = value
		end
	end
	for _, u in ipairs(Config.Upgrades) do
		data.Levels[u.id] = getLevel(player, u.id)
	end
	for _, u in ipairs(Config.StarUpgrades) do
		data.StarLevels[u.id] = getStarLevel(player, u.id)
	end
	local ok, err = pcall(function()
		store:SetAsync("Player_" .. player.UserId, data)
	end)
	if not ok then
		warn("[PlaneServer] Sauvegarde impossible :", err)
	end
end

local function onPlayerAdded(player)
	local data = loadData(player)

	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Pièces"
	coins.Value = data.Coins or 0
	coins.Parent = stats
	local force = Instance.new("IntValue")
	force.Name = "Force"
	force.Value = data.Force or 0
	force.Parent = stats
	local best = Instance.new("IntValue")
	best.Name = "Record"
	best.Value = data.Best or 0
	best.Parent = stats

	local levels = data.Levels or {}
	for _, u in ipairs(Config.Upgrades) do
		player:SetAttribute("Lvl_" .. u.id, levels[u.id] or 0)
	end

	for name, value in pairs(data.Extra or {}) do
		if typeof(name) == "string" and string.sub(name, 1, 2) == "S_" then
			player:SetAttribute(name, value)
		end
	end
	player:SetAttribute("Loaded", true)
	player:SetAttribute("Stars", data.Stars or 0)
	player:SetAttribute("Rebirths", data.Rebirths or 0)
	local starLevels = data.StarLevels or {}
	for _, u in ipairs(Config.StarUpgrades) do
		player:SetAttribute("Star_" .. u.id, starLevels[u.id] or 0)
	end

	items[player] = {}
	for id, n in pairs(data.Items or {}) do
		if Config.getItem(id) and typeof(n) == "number" then
			items[player][id] = n
		end
	end
	player:SetAttribute("Items", itemsToString(player))

	owned[player] = { Classique = true }
	for id in string.gmatch(data.Owned or "", "[^,]+") do
		owned[player][id] = true
	end
	player:SetAttribute("OwnedPlanes", ownedToString(player))
	local equipped = data.Equipped
	if not (equipped and owned[player][equipped]) then
		equipped = "Classique"
	end
	player:SetAttribute("EquippedPlane", equipped)

	stats.Parent = player
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, p)
end

Players.PlayerRemoving:Connect(function(player)
	saveData(player)
	throwStart[player] = nil
	lastTrain[player] = nil
	owned[player] = nil
	forceCarry[player] = nil
	items[player] = nil
end)

game:BindToClose(function()
	for _, p in ipairs(Players:GetPlayers()) do
		saveData(p)
	end
end)

-- Sauvegarde auto toutes les 2 minutes
task.spawn(function()
	while true do
		task.wait(120)
		for _, p in ipairs(Players:GetPlayers()) do
			saveData(p)
		end
	end
end)

-------------------------------------------------------------------------------
-- Entraînement : chaque clic donne de la Force (plus sur les meilleurs tapis)
-------------------------------------------------------------------------------
local function getPadMultiplier(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local stats = player:FindFirstChild("leaderstats")
	if not root or not stats then return 1, nil end
	local best, bestPad = 1, nil
	for _, padDef in ipairs(Config.TrainingPads) do
		local pad = padsFolder:FindFirstChild(padDef.id)
		if pad and pad.PrimaryPart then
			local offset = root.Position - pad.PrimaryPart.Position
			local flat = Vector3.new(offset.X, 0, offset.Z).Magnitude
			if flat <= Config.PAD_RADIUS + 1 and math.abs(offset.Y) < 8 then
				if stats.Force.Value >= padDef.required and padDef.mult > best then
					best, bestPad = padDef.mult, padDef
				end
			end
		end
	end
	return best, bestPad
end

remotes.Train.OnServerEvent:Connect(function(player)
	local now = os.clock()
	if lastTrain[player] and now - lastTrain[player] < Config.getTrainCooldown(player:GetAttribute("Rebirths") or 0) - 0.02 then return end
	lastTrain[player] = now
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return end
	local mult = getPadMultiplier(player)
	local bonus = Config.getForceMultiplier(player:GetAttribute("Rebirths") or 0, getStarLevel(player, "Muscles"), player:GetAttribute("Friends") or 0)
	-- on garde les morceaux de Force (ex : 1.4) pour qu'aucun bonus ne soit perdu
	local passForce = Config.getPassMultipliers(getPasses(player))
	local total = mult * bonus * passForce * (player:GetAttribute("PetMult") or 1) + (forceCarry[player] or 0)
	local whole = math.floor(total)
	forceCarry[player] = total - whole
	stats.Force.Value += whole
	hooks.Trained:Fire(player)
end)

-------------------------------------------------------------------------------
-- Lancers
-------------------------------------------------------------------------------
remotes.ThrowStarted.OnServerEvent:Connect(function(player)
	throwStart[player] = os.clock()
end)

local function getTargetMult(x, z)
	local folder = workspace.Monde:FindFirstChild("Cibles")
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

local LAUNCH_X = workspace.Monde.TourDeLancement:FindFirstChild("LaunchPoint", true).Position.X

local bubbleFolder = workspace.Monde:WaitForChild("Bulles")

remotes.ThrowFinished.OnServerEvent:Connect(function(player, distance, rings, landX, landZ, bubbles, gifts, starRings)
	local t0 = throwStart[player]
	if not t0 then return end
	throwStart[player] = nil
	if typeof(distance) ~= "number" or typeof(rings) ~= "number" then return end
	if distance ~= distance or rings ~= rings then return end -- NaN

	-- Vérifications anti-triche simples
	local elapsed = os.clock() - t0
	distance = math.clamp(math.floor(distance), 0, Config.WORLD_END_X)
	distance = math.min(distance, math.floor(elapsed * 1000 + 50))
	rings = math.clamp(math.floor(rings), 0, math.floor(distance / 40) + 1)

	-- Cible d'atterrissage : on vérifie que le point d'atterrissage colle à la distance
	local targetMult = 1
	if typeof(landX) == "number" and typeof(landZ) == "number" and landX == landX and landZ == landZ then
		if math.abs(landX - (LAUNCH_X + distance)) < 6 and math.abs(landZ) <= Config.CORRIDOR_Z + 60 then
			targetMult = getTargetMult(landX, landZ)
		end
	end

	-- Bulles mystère : le serveur vérifie chaque bulle et tire l'objet au hasard
	local found = {}
	if typeof(bubbles) == "table" and items[player] then
		local seen = {}
		for i, name in ipairs(bubbles) do
			if i > 12 then break end
			if typeof(name) == "string" and not seen[name] then
				seen[name] = true
				local b = bubbleFolder:FindFirstChild(name)
				if b and b.Position.X <= LAUNCH_X + distance + 15 then
					local item = Config.rollItem(Config.getZone(b.Position.X).name, rng)
					local isNew = (items[player][item.id] or 0) == 0
					items[player][item.id] = (items[player][item.id] or 0) + 1
					table.insert(found, { id = item.id, new = isNew })
				end
			end
		end
		if #found > 0 then
			player:SetAttribute("Items", itemsToString(player))
		end
	end

	local mult = Config.getMult(getLevel(player, "Mult")) * Config.getCoinStarMultiplier(getStarLevel(player, "Poches")) * targetMult
		* Config.getCollectionMultiplier(uniqueItems(player))
		* select(2, Config.getPassMultipliers(getPasses(player)))
		* (player:GetAttribute("PetMult") or 1)
		* Config.getRebirthCoinMultiplier(player:GetAttribute("Rebirths") or 0)
	-- anneaux étoile (2 max par lancer) : x1.5 chacun
	if typeof(starRings) == "number" and starRings == starRings then
		mult *= 1 + 0.5 * math.clamp(math.floor(starRings), 0, math.min(2, rings))
	end
	if (player:GetAttribute("S_BoostUntil") or 0) > os.time() then
		mult *= 2 -- chocolat chaud de Noël
	end
	local far = math.max(0, distance - Config.FAR_ZONE_X)
	local base = (distance - far) * Config.COINS_PER_STUD + far * Config.COINS_PER_STUD_FAR
	local earned = math.floor((base + rings * Config.COINS_PER_RING) * mult)

	local stats = player:FindFirstChild("leaderstats")
	if not stats then return end
	-- Bonus du tout premier lancer : de quoi acheter une amélioration tout de suite
	if stats.Record.Value == 0 and (player:GetAttribute("Rebirths") or 0) == 0 then
		earned = math.max(earned, Config.getCost(Config.getUpgrade("Glide"), 0))
	end
	stats["Pièces"].Value += earned
	local isRecord = distance > stats.Record.Value
	if isRecord then
		stats.Record.Value = distance
	end
	if earned > (player:GetAttribute("S_BestEarn") or 0) then
		player:SetAttribute("S_BestEarn", earned)
	end
	remotes.ThrowResult:FireClient(player, earned, isRecord, distance, rings, targetMult, found)
	hooks.ThrowDone:Fire(player, { distance = distance, rings = rings, targetMult = targetMult, bubbles = #found, gifts = gifts, earned = earned })
end)

-- Donner un avion (événement) ou un objet de collection depuis PlaneExtras
hooks.GrantPlane.OnInvoke = function(player, id)
	if not owned[player] then return false end
	owned[player][id] = true
	player:SetAttribute("OwnedPlanes", ownedToString(player))
	player:SetAttribute("EquippedPlane", id)
	return true
end
hooks.GiveItem.OnInvoke = function(player, minWeight)
	if not items[player] then return nil end
	local item
	for _ = 1, 50 do
		local zone = Config.Zones[rng:NextInteger(1, #Config.Zones)].name
		item = Config.rollItem(zone, rng)
		if Config.getRarity(item.rarity).weight <= minWeight then break end
	end
	local isNew = (items[player][item.id] or 0) == 0
	items[player][item.id] = (items[player][item.id] or 0) + 1
	player:SetAttribute("Items", itemsToString(player))
	return { id = item.id, new = isNew }
end
hooks.SaveNow.OnInvoke = function(player)
	saveData(player)
	return true
end

-------------------------------------------------------------------------------
-- Améliorations
-------------------------------------------------------------------------------
remotes.BuyUpgrade.OnServerInvoke = function(player, id)
	local upgrade = Config.getUpgrade(id)
	if not upgrade then return false, "Amélioration inconnue" end
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return false, "Pas encore chargé" end
	local level = getLevel(player, id)
	if level >= upgrade.max then return false, "Niveau max !" end
	local cost = Config.getCost(upgrade, level, player:GetAttribute("Rebirths") or 0)
	if stats["Pièces"].Value < cost then return false, "Pas assez de pièces" end
	stats["Pièces"].Value -= cost
	player:SetAttribute("Lvl_" .. id, level + 1)
	return true, "Acheté !"
end

-------------------------------------------------------------------------------
-- Repliage : on repart à zéro (pièces, Force, améliorations) contre des Étoiles.
-- On garde : les avions, le record, les Étoiles et leurs bonus.
-------------------------------------------------------------------------------
remotes.Rebirth.OnServerInvoke = function(player)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return false, "Pas encore chargé" end
	local rebirths = player:GetAttribute("Rebirths") or 0
	local need = Config.getRebirthRequirement(rebirths)
	if stats.Force.Value < need then
		return false, "Il faut " .. Config.formatNumber(need) .. " de Force"
	end
	local gained = Config.getRebirthStars(rebirths)
	stats["Pièces"].Value = 0
	stats.Force.Value = 0
	for _, u in ipairs(Config.Upgrades) do
		player:SetAttribute("Lvl_" .. u.id, 0)
	end
	player:SetAttribute("Rebirths", rebirths + 1)
	player:SetAttribute("Stars", (player:GetAttribute("Stars") or 0) + gained)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum and hum.WalkSpeed > 0 then hum.WalkSpeed = Config.getWalkSpeed(rebirths + 1) end
	return true, "+" .. gained .. " ⭐"
end

remotes.BuyStarUpgrade.OnServerInvoke = function(player, id)
	local upgrade = typeof(id) == "string" and Config.getStarUpgrade(id)
	if not upgrade then return false, "Bonus inconnu" end
	local level = getStarLevel(player, id)
	if level >= upgrade.max then return false, "Niveau max !" end
	local cost = Config.getStarCost(upgrade, level)
	local stars = player:GetAttribute("Stars") or 0
	if stars < cost then return false, "Pas assez d'Étoiles" end
	player:SetAttribute("Stars", stars - cost)
	player:SetAttribute("Star_" .. id, level + 1)
	return true, "Acheté !"
end

-------------------------------------------------------------------------------
-- Amis sur le serveur : chaque ami présent donne +5% de Force par clic
-------------------------------------------------------------------------------
local function refreshFriends()
	local list = Players:GetPlayers()
	for _, p in ipairs(list) do
		local count = 0
		for _, other in ipairs(list) do
			if other ~= p then
				local ok, isFriend = pcall(function()
					return p:IsFriendsWith(other.UserId)
				end)
				if ok and isFriend then count += 1 end
			end
		end
		if p.Parent then
			p:SetAttribute("Friends", count)
		end
	end
end
Players.PlayerAdded:Connect(function() task.delay(2, refreshFriends) end)
Players.PlayerRemoving:Connect(function() task.delay(1, refreshFriends) end)
task.spawn(refreshFriends)

-------------------------------------------------------------------------------
-- Classement du lobby : records de tous les joueurs (ou du serveur si le jeu
-- n'est pas encore publié)
-------------------------------------------------------------------------------
local boardList = workspace.Monde.Lobby:WaitForChild("Classement"):WaitForChild("Panneau"):WaitForChild("Ecran"):WaitForChild("Liste")
local boardTitle = boardList.Parent:WaitForChild("Titre")
local recordStore = nil
pcall(function()
	recordStore = DataStoreService:GetOrderedDataStore("Records_v1")
end)
local nameCache = {}
local function getName(userId)
	if nameCache[userId] then return nameCache[userId] end
	local ok, name = pcall(function() return Players:GetNameFromUserIdAsync(userId) end)
	nameCache[userId] = ok and name or ("Joueur " .. userId)
	return nameCache[userId]
end

local function updateBoard()
	local entries = nil
	if recordStore then
		for _, p in ipairs(Players:GetPlayers()) do
			local stats = p:FindFirstChild("leaderstats")
			if stats and stats.Record.Value > 0 then
				pcall(function() recordStore:SetAsync(tostring(p.UserId), stats.Record.Value) end)
			end
		end
		local ok, pages = pcall(function() return recordStore:GetSortedAsync(false, 10) end)
		if ok and pages then
			entries = {}
			for _, e in ipairs(pages:GetCurrentPage()) do
				table.insert(entries, { name = getName(tonumber(e.key)), value = e.value })
			end
			boardTitle.Text = "🏆 MEILLEURS RECORDS DU MONDE"
		end
	end
	if not entries then
		-- pas de sauvegarde possible : on montre les joueurs du serveur
		entries = {}
		for _, p in ipairs(Players:GetPlayers()) do
			local stats = p:FindFirstChild("leaderstats")
			if stats then table.insert(entries, { name = p.DisplayName, value = stats.Record.Value }) end
		end
		table.sort(entries, function(a, b) return a.value > b.value end)
		boardTitle.Text = "🏆 MEILLEURS RECORDS DU SERVEUR"
	end
	for i = 1, 10 do
		local row = boardList:FindFirstChild("Ligne" .. i)
		local e = entries[i]
		if row then
			row.Text = e and ("  " .. i .. ".  " .. e.name .. "  —  " .. Config.formatNumber(e.value) .. " m") or ("  " .. i .. ".  ---")
		end
	end
end
task.spawn(function()
	task.wait(3)
	while true do
		updateBoard()
		task.wait(recordStore and 60 or 10)
	end
end)

-------------------------------------------------------------------------------
-- Hangar : acheter / équiper un avion
-------------------------------------------------------------------------------
local function findPlane(id)
	for _, p in ipairs(Config.Planes) do
		if p.id == id then return p end
	end
	return nil
end

remotes.BuyPlane.OnServerInvoke = function(player, id)
	local plane = typeof(id) == "string" and findPlane(id)
	if not plane then return false, "Avion inconnu" end
	if not owned[player] then return false, "Pas encore chargé" end
	if owned[player][id] then return false, "Déjà à toi !" end
	if plane.event then return false, "À échanger contre des flocons ❄️ (menu NOËL)" end
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return false, "Pas encore chargé" end
	local price, need = Config.getPlanePrice(plane, player:GetAttribute("Rebirths") or 0)
	if not price then return false, "🔒 Débloqué à la renaissance " .. need end
	if stats["Pièces"].Value < price then return false, "Pas assez de pièces" end
	stats["Pièces"].Value -= price
	owned[player][id] = true
	player:SetAttribute("OwnedPlanes", ownedToString(player))
	player:SetAttribute("EquippedPlane", id)
	return true, plane.name .. " acheté !"
end

remotes.EquipPlane.OnServerInvoke = function(player, id)
	if typeof(id) ~= "string" or not owned[player] or not owned[player][id] then
		return false, "Tu n'as pas cet avion"
	end
	player:SetAttribute("EquippedPlane", id)
	return true, "Équipé !"
end
