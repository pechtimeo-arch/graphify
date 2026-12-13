-- PetServer : œufs, compagnons origami, équipement, fusion dorée.
-- Sauvegarde : S_Pets ("Renard:2,Lapin*:1") et S_PetEq ("Renard,Lapin*").
-- Bonus : attribut PetMult (ex : 1.35 = +35% pièces et Force), lu par PlaneServer.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("PlaneConfig"))
local remotes = ReplicatedStorage:WaitForChild("PlaneRemotes")
local rng = Random.new()

local function remote(name)
	local r = remotes:FindFirstChild(name)
	if not r then
		r = Instance.new("RemoteFunction")
		r.Name = name
		r.Parent = remotes
	end
	return r
end

local function slots(player)
	return player:GetAttribute("Pass_PlusCompagnons") and Config.PET_SLOTS_PASS or Config.PET_SLOTS
end

local function getPets(player)
	return Config.decodePets(player:GetAttribute("S_Pets"))
end

local function getEquipped(player)
	local t = {}
	for k in string.gmatch(player:GetAttribute("S_PetEq") or "", "[^,]+") do table.insert(t, k) end
	return t
end

local function count(pets)
	local n = 0
	for _, v in pairs(pets) do n += v end
	return n
end

-- recalcule le bonus et nettoie la liste équipée (si un compagnon a été fusionné...)
local function refresh(player)
	local pets = getPets(player)
	local used = {}
	local eq = {}
	local total = 0
	for _, k in ipairs(getEquipped(player)) do
		local info, _, _, power = Config.petInfo(k)
		if info and (used[k] or 0) < (pets[k] or 0) and #eq < slots(player) then
			used[k] = (used[k] or 0) + 1
			table.insert(eq, k)
			total += power
		end
	end
	player:SetAttribute("S_PetEq", table.concat(eq, ","))
	player:SetAttribute("PetMult", 1 + total / 100)
end

local function setPets(player, pets)
	player:SetAttribute("S_Pets", Config.encodePets(pets))
end

local function equipBest(player)
	local pets = getPets(player)
	local list = {}
	for k, n in pairs(pets) do
		local _, _, _, power = Config.petInfo(k)
		if power then
			for _ = 1, n do table.insert(list, { k = k, p = power }) end
		end
	end
	table.sort(list, function(a, b) return a.p > b.p end)
	local eq = {}
	for i = 1, math.min(#list, slots(player)) do table.insert(eq, list[i].k) end
	player:SetAttribute("S_PetEq", table.concat(eq, ","))
	refresh(player)
end

remote("Hatch").OnServerInvoke = function(player, eggId, amount)
	if not player:GetAttribute("Loaded") then return false, "Pas encore chargé" end
	local egg = Config.getEgg(eggId)
	if not egg then return false, "?" end
	amount = (amount == 3) and 3 or 1
	local stats = player:FindFirstChild("leaderstats")
	if not stats then return false, "?" end
	local pets = getPets(player)
	if count(pets) + amount > Config.PET_MAX then
		return false, "Ton enclos est plein (" .. Config.PET_MAX .. ") : fusionne ou libère des compagnons"
	end
	local cost = egg.cost * amount
	if stats["Pièces"].Value < cost then return false, "Pas assez de pièces 💰" end
	stats["Pièces"].Value -= cost
	local lucky = player:GetAttribute("Pass_OeufChance") == true
	local got = {}
	for _ = 1, amount do
		local id = Config.rollPet(egg, rng, lucky)
		pets[id] = (pets[id] or 0) + 1
		table.insert(got, id)
	end
	setPets(player, pets)
	-- le premier compagnon s'équipe tout seul, ensuite on garde les meilleurs
	local eq = getEquipped(player)
	if #eq < slots(player) then
		equipBest(player)
	else
		refresh(player)
	end
	player:SetAttribute("S_Hatched", (player:GetAttribute("S_Hatched") or 0) + amount)
	return true, got
end

remote("PetEquip").OnServerInvoke = function(player, key)
	if typeof(key) ~= "string" then return false end
	local pets = getPets(player)
	if not pets[key] then return false, "?" end
	local eq = getEquipped(player)
	local equippedCount = 0
	for _, k in ipairs(eq) do if k == key then equippedCount += 1 end end
	if equippedCount > 0 then
		-- déséquipe un exemplaire
		for i, k in ipairs(eq) do
			if k == key then table.remove(eq, i) break end
		end
	else
		if #eq >= slots(player) then return false, "Tu as déjà " .. slots(player) .. " compagnons équipés" end
		table.insert(eq, key)
	end
	player:SetAttribute("S_PetEq", table.concat(eq, ","))
	refresh(player)
	return true
end

remote("PetEquipBest").OnServerInvoke = function(player)
	equipBest(player)
	return true
end

remote("PetFuse").OnServerInvoke = function(player, key)
	if typeof(key) ~= "string" or string.sub(key, -1) == "*" then return false, "?" end
	local pets = getPets(player)
	if not Config.Pets[key] then return false, "?" end
	if (pets[key] or 0) < Config.PET_FUSE_COUNT then
		return false, "Il faut " .. Config.PET_FUSE_COUNT .. " compagnons identiques"
	end
	pets[key] -= Config.PET_FUSE_COUNT
	pets[key .. "*"] = (pets[key .. "*"] or 0) + 1
	setPets(player, pets)
	equipBest(player)
	return true, key .. "*"
end

remote("PetRelease").OnServerInvoke = function(player, key)
	if typeof(key) ~= "string" then return false end
	local pets = getPets(player)
	if not pets[key] or pets[key] <= 0 then return false end
	pets[key] -= 1
	setPets(player, pets)
	refresh(player)
	return true
end

-- Traînées
remote("BuyTrail").OnServerInvoke = function(player, id)
	if not player:GetAttribute("Loaded") then return false, "Pas encore chargé" end
	if typeof(id) ~= "string" then return false end
	local t = Config.getTrail(id)
	if t.id ~= id then return false, "?" end
	local owned = player:GetAttribute("S_Trails") or "Blanc"
	local has = t.cost == 0 and not t.vip
	for o in string.gmatch(owned, "[^,]+") do if o == id then has = true end end
	if t.vip then
		if not player:GetAttribute("Pass_VIP") then return false, "Réservée aux VIP 👑" end
		has = true
	end
	if not has then
		local stats = player:FindFirstChild("leaderstats")
		if not stats or stats["Pièces"].Value < t.cost then return false, "Pas assez de pièces 💰" end
		stats["Pièces"].Value -= t.cost
		player:SetAttribute("S_Trails", owned .. "," .. id)
	end
	player:SetAttribute("S_Trail", id)
	return true, has and ("Traînée équipée : " .. t.name) or ("✨ Nouvelle traînée : " .. t.name)
end

-- compagnon offert (roue de la chance)
do
	local hooks = game:GetService("ServerStorage"):WaitForChild("PlaneHooks")
	local f = hooks:FindFirstChild("GrantPet") or Instance.new("BindableFunction")
	f.Name = "GrantPet"
	f.Parent = hooks
	f.OnInvoke = function(player, eggId)
		local egg = Config.getEgg(eggId) or Config.Eggs[1]
		local pets = getPets(player)
		if count(pets) >= Config.PET_MAX then return nil end
		local id = Config.rollPet(egg, rng, player:GetAttribute("Pass_OeufChance") == true)
		pets[id] = (pets[id] or 0) + 1
		setPets(player, pets)
		if #getEquipped(player) < slots(player) then equipBest(player) else refresh(player) end
		return id
	end
end

local function setup(player)
	while player.Parent and not player:GetAttribute("Loaded") do task.wait(0.2) end
	if not player.Parent then return end
	refresh(player)
end

Players.PlayerAdded:Connect(setup)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(setup, p) end
