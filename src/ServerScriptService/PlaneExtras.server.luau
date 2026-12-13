-- PlaneExtras : cadeau du jour, défis du jour, codes, événement de Noël, packs de pièces.
-- Tout ce qui est sauvegardé ici est rangé dans des attributs "S_..." (sauvegardés par PlaneServer).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("PlaneConfig"))
local remotes = ReplicatedStorage:WaitForChild("PlaneRemotes")
local hooks = ServerStorage:WaitForChild("PlaneHooks")
local LAUNCH_X = workspace.Monde.TourDeLancement:FindFirstChild("LaunchPoint", true).Position.X

local function stats(player)
	return player:FindFirstChild("leaderstats")
end

local function addCoins(player, n)
	local s = stats(player)
	if s then s["Pièces"].Value += n end
end

local function addForce(player, n)
	local s = stats(player)
	if s then s.Force.Value += n end
end

local function coinUnit(player)
	return Config.rewardUnit(player:GetAttribute("S_BestEarn") or 0)
end

local function forceUnit(player)
	local s = stats(player)
	return Config.forceUnit(s and s.Force.Value or 0)
end

local function popup(player, kind, data)
	remotes.ExtrasPopup:FireClient(player, kind, data)
end

-------------------------------------------------------------------------------
-- Défis du jour
-------------------------------------------------------------------------------
local function ensureDay(player)
	local today = Config.getDay()
	if player:GetAttribute("S_ChDay") == today then return end
	local s = stats(player)
	local record = s and s.Record.Value or 0
	player:SetAttribute("S_ChDay", today)
	player:SetAttribute("S_ChC", "000")
	player:SetAttribute("S_ChAll", false)
	for i, ch in ipairs(Config.getDailyChallenges(today)) do
		local goal = ch.goal
		if ch.id == "Distance" then
			goal = math.max(60, math.floor(record * 0.9 / 10) * 10)
		elseif ch.id == "Total" then
			goal = math.max(400, math.floor(record * 4 / 100) * 100)
		end
		player:SetAttribute("S_ChG" .. i, goal)
		player:SetAttribute("S_ChP" .. i, 0)
	end
end

local function progress(player, id, amount, isMax)
	ensureDay(player)
	for i, ch in ipairs(Config.getDailyChallenges(Config.getDay())) do
		if ch.id == id then
			local goal = player:GetAttribute("S_ChG" .. i) or ch.goal
			local cur = player:GetAttribute("S_ChP" .. i) or 0
			if cur < goal then
				local new = isMax and math.max(cur, amount) or (cur + amount)
				new = math.min(new, goal)
				player:SetAttribute("S_ChP" .. i, new)
				if new >= goal then
					popup(player, "challenge", { text = string.format(ch.text, goal), icon = ch.icon })
				end
			end
		end
	end
end

remotes.ClaimChallenge.OnServerInvoke = function(player, index)
	if not player:GetAttribute("Loaded") then return false, "Pas encore chargé" end
	ensureDay(player)
	if index == "all" then
		local claimed = player:GetAttribute("S_ChC") or "000"
		if claimed ~= "111" then return false, "Termine les 3 défis d'abord !" end
		if player:GetAttribute("S_ChAll") then return false, "Déjà récupéré" end
		player:SetAttribute("S_ChAll", true)
		player:SetAttribute("Stars", (player:GetAttribute("Stars") or 0) + Config.CHALLENGE_ALL_STARS)
		local gift = hooks.GiveItem:Invoke(player, 25)
		return true, "Bonus : +" .. Config.CHALLENGE_ALL_STARS .. " ⭐ et un objet !", gift
	end
	if typeof(index) ~= "number" or index < 1 or index > 3 then return false, "?" end
	local claimed = player:GetAttribute("S_ChC") or "000"
	if string.sub(claimed, index, index) == "1" then return false, "Déjà récupéré" end
	local goal = player:GetAttribute("S_ChG" .. index) or 1
	if (player:GetAttribute("S_ChP" .. index) or 0) < goal then return false, "Pas encore fini !" end
	local reward = coinUnit(player) * Config.CHALLENGE_REWARD
	addCoins(player, reward)
	player:SetAttribute("S_ChC", string.sub(claimed, 1, index - 1) .. "1" .. string.sub(claimed, index + 1))
	return true, "+" .. Config.formatNumber(reward) .. " 💰"
end

-------------------------------------------------------------------------------
-- Cadeau du jour (série de 7 jours)
-------------------------------------------------------------------------------
local function dailyInfo(player)
	local today = Config.getDay()
	local last = player:GetAttribute("S_DailyDay") or -10
	local streak = player:GetAttribute("S_Streak") or 0
	local available = last ~= today
	local nextStreak = (last == today - 1) and streak + 1 or 1
	if not available then nextStreak = streak end
	return available, nextStreak
end

remotes.ClaimDaily.OnServerInvoke = function(player)
	if not player:GetAttribute("Loaded") then return false, "Pas encore chargé" end
	local available, nextStreak = dailyInfo(player)
	if not available then return false, "Reviens demain !" end
	local r = Config.DailyRewards[(nextStreak - 1) % #Config.DailyRewards + 1]
	local parts = {}
	if r.coins then
		local n = r.coins * coinUnit(player)
		addCoins(player, n)
		table.insert(parts, "+" .. Config.formatNumber(n) .. " 💰")
	end
	if r.force then
		local n = r.force * forceUnit(player)
		addForce(player, n)
		table.insert(parts, "+" .. Config.formatNumber(n) .. " 💪")
	end
	if r.stars then
		player:SetAttribute("Stars", (player:GetAttribute("Stars") or 0) + r.stars)
		table.insert(parts, "+" .. r.stars .. " ⭐")
	end
	player:SetAttribute("S_DailyDay", Config.getDay())
	player:SetAttribute("S_Streak", nextStreak)
	return true, table.concat(parts, "  ")
end

-------------------------------------------------------------------------------
-- Codes
-------------------------------------------------------------------------------
remotes.RedeemCode.OnServerInvoke = function(player, code)
	if not player:GetAttribute("Loaded") then return false, "Pas encore chargé" end
	if typeof(code) ~= "string" then return false, "Code invalide" end
	code = string.upper((code:gsub("%s", "")))
	local c = Config.Codes[code]
	if not c then return false, "Ce code n'existe pas 😕" end
	local used = player:GetAttribute("S_Codes") or ""
	for u in string.gmatch(used, "[^,]+") do
		if u == code then return false, "Code déjà utilisé !" end
	end
	if c.flocons and not Config.isChristmas() then return false, "Ce code n'est valable qu'à Noël 🎄" end
	if c.coins then addCoins(player, c.coins * coinUnit(player)) end
	if c.force then addForce(player, c.force * forceUnit(player)) end
	if c.flocons then player:SetAttribute("S_Flocons", (player:GetAttribute("S_Flocons") or 0) + c.flocons) end
	player:SetAttribute("S_Codes", used == "" and code or (used .. "," .. code))
	return true, c.text
end

-------------------------------------------------------------------------------
-- Noël : flocons, boutique de l'atelier
-------------------------------------------------------------------------------
local giftFolder = workspace.Monde:FindFirstChild("Cadeaux")

remotes.BuyEvent.OnServerInvoke = function(player, id)
	if not player:GetAttribute("Loaded") then return false, "Pas encore chargé" end
	if not Config.isChristmas() then return false, "L'atelier de Noël est fermé" end
	local entry
	for _, e in ipairs(Config.EventShop) do
		if e.id == id then entry = e end
	end
	if not entry then return false, "?" end
	local flocons = player:GetAttribute("S_Flocons") or 0
	if entry.kind == "plane" then
		for owned in string.gmatch(player:GetAttribute("OwnedPlanes") or "", "[^,]+") do
			if owned == entry.id then return false, "Tu l'as déjà !" end
		end
	end
	if flocons < entry.cost then return false, "Pas assez de flocons ❄️" end
	player:SetAttribute("S_Flocons", flocons - entry.cost)
	if entry.kind == "plane" then
		hooks.GrantPlane:Invoke(player, entry.id)
		return true, "🛷 " .. entry.name .. " débloqué et équipé !"
	elseif entry.kind == "boost" then
		local now = os.time()
		player:SetAttribute("S_BoostUntil", math.max(now, player:GetAttribute("S_BoostUntil") or 0) + Config.BOOST_DURATION)
		return true, "☕ x2 pièces pendant 10 minutes !"
	elseif entry.kind == "item" then
		local gift = hooks.GiveItem:Invoke(player, 25)
		return true, "🎁 Cadeau ouvert !", gift
	end
	return false, "?"
end

-------------------------------------------------------------------------------
-- Après chaque lancer
-------------------------------------------------------------------------------
-------------------------------------------------------------------------------
-- Roue de la chance et succès
-------------------------------------------------------------------------------
local rng = Random.new()
local function newRemote(name)
	local r = remotes:FindFirstChild(name) or Instance.new("RemoteFunction")
	r.Name = name
	r.Parent = remotes
	return r
end

local function eggForPlayer(player)
	local s = stats(player)
	local rec = s and s.Record.Value or 0
	if rec >= 8000 then return "Cahier" elseif rec >= 4000 then return "Cosmos" elseif rec >= 1500 then return "Nuage" end
	return "Papier"
end

local function giveReward(player, r)
	local parts = {}
	if r.coins then
		local n = r.coins * coinUnit(player)
		addCoins(player, n)
		table.insert(parts, "+" .. Config.formatNumber(n) .. " 💰")
	end
	if r.force then
		local n = r.force * forceUnit(player)
		addForce(player, n)
		table.insert(parts, "+" .. Config.formatNumber(n) .. " 💪")
	end
	if r.stars then
		player:SetAttribute("Stars", (player:GetAttribute("Stars") or 0) + r.stars)
		table.insert(parts, "+" .. r.stars .. " ⭐")
	end
	if r.spins then
		player:SetAttribute("S_Spins", (player:GetAttribute("S_Spins") or 0) + r.spins)
		table.insert(parts, "+" .. r.spins .. " 🎡")
	end
	if r.boost then
		player:SetAttribute("S_BoostUntil", math.max(os.time(), player:GetAttribute("S_BoostUntil") or 0) + Config.BOOST_DURATION)
		table.insert(parts, "☕ x2 pièces 10 min")
	end
	if r.egg then
		local f = hooks:FindFirstChild("GrantPet")
		local id = f and f:Invoke(player, eggForPlayer(player))
		if id then
			table.insert(parts, "🐾 " .. Config.Pets[id].name)
		else
			addCoins(player, 5 * coinUnit(player))
			table.insert(parts, "+" .. Config.formatNumber(5 * coinUnit(player)) .. " 💰 (enclos plein)")
		end
	end
	if r.item then
		local gift = hooks.GiveItem:Invoke(player, 25)
		table.insert(parts, "🎁 un objet !")
		return table.concat(parts, "  "), gift
	end
	return table.concat(parts, "  ")
end

newRemote("Spin").OnServerInvoke = function(player)
	if not player:GetAttribute("Loaded") then return false, "Pas encore chargé" end
	local now = os.time()
	local free = (player:GetAttribute("S_WheelNext") or 0) <= now
	local extra = player:GetAttribute("S_Spins") or 0
	if not free and extra <= 0 then return false, "Prochain tour gratuit bientôt !" end
	if free then
		player:SetAttribute("S_WheelNext", now + Config.WHEEL_COOLDOWN)
	else
		player:SetAttribute("S_Spins", extra - 1)
	end
	local total = 0
	for _, s in ipairs(Config.Wheel) do total += s.weight end
	local x = rng:NextNumber() * total
	local index = #Config.Wheel
	for i, s in ipairs(Config.Wheel) do
		x -= s.weight
		if x <= 0 then index = i break end
	end
	local text, gift = giveReward(player, Config.Wheel[index])
	return true, index, text, gift
end

newRemote("ClaimAchievement").OnServerInvoke = function(player, id)
	if not player:GetAttribute("Loaded") or typeof(id) ~= "string" then return false, "?" end
	local ach
	for _, a in ipairs(Config.Achievements) do if a.id == id then ach = a end end
	if not ach then return false, "?" end
	local done = player:GetAttribute("S_Ach") or ""
	for d in string.gmatch(done, "[^,]+") do if d == id then return false, "Déjà récupéré" end end
	if Config.achievementValue(player, ach.stat) < ach.goal then return false, "Pas encore réussi !" end
	player:SetAttribute("S_Ach", done == "" and id or (done .. "," .. id))
	local text = giveReward(player, ach.reward)
	return true, "🏆 " .. ach.text .. " : " .. text
end

hooks.ThrowDone.Event:Connect(function(player, info)
	player:SetAttribute("S_Throws", (player:GetAttribute("S_Throws") or 0) + 1)
	player:SetAttribute("S_RingsTot", (player:GetAttribute("S_RingsTot") or 0) + (info.rings or 0))
	progress(player, "Lancers", 1)
	progress(player, "Anneaux", info.rings)
	if info.targetMult > 1 then progress(player, "Cibles", 1) end
	if info.bubbles > 0 then progress(player, "Bulles", info.bubbles) end
	progress(player, "Distance", info.distance, true)
	progress(player, "Total", info.distance)
	if Config.isChristmas() then
		local gained = math.floor(info.distance / 100) * Config.FLOCONS_PER_100M
		local gifts = 0
		if typeof(info.gifts) == "table" and giftFolder then
			local seen = {}
			for i, name in ipairs(info.gifts) do
				if i > 12 then break end
				if typeof(name) == "string" and not seen[name] then
					seen[name] = true
					local g = giftFolder:FindFirstChild(name)
					local pos = g and (g:IsA("Model") and g:GetPivot().Position or g.Position)
					if pos and pos.X <= LAUNCH_X + info.distance + 15 then
						gifts += 1
					end
				end
			end
		end
		gained += gifts * Config.GIFT_FLOCONS
		if gained > 0 then
			player:SetAttribute("S_Flocons", (player:GetAttribute("S_Flocons") or 0) + gained)
			popup(player, "flocons", { amount = gained, gifts = gifts })
		end
	end
end)

hooks.Trained.Event:Connect(function(player)
	progress(player, "Entrainement", 1)
end)

Players.PlayerAdded:Connect(function(player)
	while player.Parent and not player:GetAttribute("Loaded") do task.wait(0.2) end
	if not player.Parent then return end
	task.wait(1)
	ensureDay(player)
end)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(function()
		while p.Parent and not p:GetAttribute("Loaded") do task.wait(0.2) end
		ensureDay(p)
	end)
end

-- changement de jour pendant qu'on joue
task.spawn(function()
	while true do
		task.wait(60)
		for _, p in ipairs(Players:GetPlayers()) do
			if p:GetAttribute("Loaded") then ensureDay(p) end
		end
	end
end)

-------------------------------------------------------------------------------
-- Packs de pièces (achats Robux) : le montant grandit avec la progression du joueur
-------------------------------------------------------------------------------
local granted = {} -- reçus déjà traités pendant cette session
MarketplaceService.ProcessReceipt = function(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then return Enum.ProductPurchaseDecision.NotProcessedYet end
	if granted[receipt.PurchaseId] then return Enum.ProductPurchaseDecision.PurchaseGranted end
	local sp = Config.SpinProduct
	if sp.id ~= 0 and sp.id == receipt.ProductId then
		player:SetAttribute("S_Spins", (player:GetAttribute("S_Spins") or 0) + sp.spins)
		granted[receipt.PurchaseId] = true
		pcall(function() hooks.SaveNow:Invoke(player) end)
		popup(player, "spins", { amount = sp.spins })
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	for _, p in ipairs(Config.Products) do
		if p.id ~= 0 and p.id == receipt.ProductId then
			local n = p.units * coinUnit(player)
			addCoins(player, n)
			granted[receipt.PurchaseId] = true
			pcall(function() hooks.SaveNow:Invoke(player) end)
			popup(player, "product", { amount = n })
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end
