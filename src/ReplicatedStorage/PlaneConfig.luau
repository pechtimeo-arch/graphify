-- PlaneConfig : tous les réglages du jeu au même endroit.
-- Change ces nombres pour équilibrer le jeu (vitesse, prix, etc.)
local Config = {}

-- Monde
Config.GROUND_Y = 0
Config.WORLD_END_X = 12000
Config.CEILING_Y = 420 -- altitude max (l'avion ne peut plus monter au-dessus)
Config.GRAVITY = 60
Config.SPACE_GRAVITY_FACTOR = 0.5 -- dans l'Espace, la gravité est plus faible
Config.SPACE_LIFT_FACTOR = 0.5
Config.SPACE_DRAG_FACTOR = 0.25 -- presque pas d'air : l'avion garde sa vitesse
Config.SIM_SPEED = 1.6 -- accélère tout le vol (plus dynamique)

Config.Zones = {
	{ name = "Prairie", startX = -math.huge, clockTime = 14, color = Color3.fromRGB(150, 230, 120),
		atmColor = Color3.fromRGB(215, 225, 245), atmDecay = Color3.fromRGB(140, 150, 190), atmDensity = 0.22, atmHaze = 0.35,
		ambient = Color3.fromRGB(90, 90, 110), outdoor = Color3.fromRGB(150, 150, 170) },
	{ name = "Mer de nuages", startX = 600, clockTime = 17.4, sky = "Couchant", color = Color3.fromRGB(255, 190, 220),
		atmColor = Color3.fromRGB(255, 210, 200), atmDecay = Color3.fromRGB(255, 140, 170), atmDensity = 0.32, atmHaze = 1.8,
		ambient = Color3.fromRGB(120, 90, 110), outdoor = Color3.fromRGB(180, 140, 170) },
	{ name = "Espace", startX = 1600, clockTime = 0, color = Color3.fromRGB(200, 150, 255),
		atmColor = Color3.fromRGB(60, 40, 110), atmDecay = Color3.fromRGB(40, 20, 80), atmDensity = 0.12, atmHaze = 0,
		ambient = Color3.fromRGB(100, 80, 150), outdoor = Color3.fromRGB(140, 110, 200) },
	{ name = "Cahier cosmique", startX = 6000, clockTime = 0, color = Color3.fromRGB(120, 220, 255),
		atmColor = Color3.fromRGB(70, 110, 190), atmDecay = Color3.fromRGB(220, 120, 220), atmDensity = 0.14, atmHaze = 0.6,
		ambient = Color3.fromRGB(110, 110, 160), outdoor = Color3.fromRGB(150, 150, 210) },
}

-- Vol
Config.LAUNCH_ANGLE = math.rad(15)
Config.BASE_LIFT = 0.02
Config.PULL_LIFT_FACTOR = 1.8 -- quand on maintient le bouton, l'avion remonte
Config.PULL_DRAG_FACTOR = 1.4 -- ...mais il freine un peu
Config.RING_BOOST = 20
Config.RING_RADIUS = 7
Config.PERFECT_THRESHOLD = 0.9
Config.PERFECT_BONUS = 1.15

-- Pilotage
Config.TURN_RATE = 1.1 -- vitesse de virage (radians/seconde)
Config.MAX_HEADING = math.rad(65) -- on ne peut pas faire demi-tour
Config.CORRIDOR_Z = 150 -- largeur max du couloir de vol

-- Courants d'air ascendants
Config.UPDRAFT_LIFT = 1.6 -- fait monter le nez
Config.UPDRAFT_SPEED = 18 -- et accélère un peu

-- Cibles d'atterrissage (rayon -> multiplicateur)
Config.TargetRings = {
	{ radius = 5, mult = 5 },
	{ radius = 12, mult = 3 },
	{ radius = 22, mult = 2 },
}

-- Récompenses
Config.COINS_PER_STUD = 0.2
Config.FAR_ZONE_X = 6000 -- dans le Cahier cosmique, chaque mètre rapporte plus
Config.COINS_PER_STUD_FAR = 0.6
Config.COINS_PER_RING = 15

-- Améliorations
Config.Upgrades = {
	{ id = "Glide", name = "Pliage expert", desc = "Plane plus loin", baseCost = 40, growth = 1.32, max = 25 },
	{ id = "Mult", name = "Multiplicateur", desc = "+25% de pièces", baseCost = 100, growth = 1.5, max = 20 },
}

function Config.getUpgrade(id)
	for _, u in ipairs(Config.Upgrades) do
		if u.id == id then return u end
	end
	return nil
end

-- Les améliorations coûtent +50% de plus à chaque renaissance
Config.UPGRADE_REBIRTH_SCALE = 0.5
function Config.getCost(upgrade, level, rebirths)
	return math.floor(upgrade.baseCost * upgrade.growth ^ level * (1 + Config.UPGRADE_REBIRTH_SCALE * (rebirths or 0)))
end

-- La Force (farmée dans le lobby) augmente la vitesse de lancer
function Config.getLaunchSpeed(force)
	return 70 + 12 * math.log(1 + (force or 0) / 50, 2)
end

-------------------------------------------------------------------------------
-- Entraînement (lobby)
-------------------------------------------------------------------------------
Config.TRAIN_COOLDOWN = 0.15 -- secondes minimum entre deux clics
Config.TrainingPads = {
	{ id = "Pad1", name = "Tapis Papier", mult = 1, required = 0, color = Color3.fromRGB(240, 240, 240) },
	{ id = "Pad2", name = "Tapis Carton", mult = 5, required = 500, color = Color3.fromRGB(200, 150, 90) },
	{ id = "Pad3", name = "Tapis Origami", mult = 25, required = 5000, color = Color3.fromRGB(255, 120, 180) },
	{ id = "Pad4", name = "Tapis Doré", mult = 100, required = 50000, color = Color3.fromRGB(255, 210, 60) },
	{ id = "Pad5", name = "Tapis Cosmique", mult = 400, required = 400000, color = Color3.fromRGB(170, 110, 255) },
}
Config.PAD_RADIUS = 9

-------------------------------------------------------------------------------
-- Avions (hangar)
-- speed : multiplie la vitesse de lancer
-- drag  : frottement (plus petit = plane plus loin)
-- lift  : portance
-- thrust/fuel : moteur (accélération pendant 'fuel' secondes de vol)
-------------------------------------------------------------------------------
Config.Planes = {
	{ id = "Classique", name = "Avion classique", price = 0, speed = 1.0, drag = 1.0, lift = 1.0, thrust = 0, fuel = 0,
		desc = "Le pliage de base. Fidèle et léger." },
	{ id = "Fleche", name = "Flèche rouge", price = 500, rebirths = 0, speed = 1.12, drag = 0.85, lift = 1.0, thrust = 0, fuel = 0,
		desc = "Fin et rapide comme une flèche." },
	{ id = "Grue", name = "Grue origami", price = 3000, rebirths = 0, speed = 1.22, drag = 0.72, lift = 1.05, thrust = 0, fuel = 0,
		desc = "L'oiseau porte-bonheur du pliage." },
	{ id = "Planeur", name = "Planeur", price = 15000, rebirths = 1, speed = 1.3, drag = 0.62, lift = 1.2, thrust = 0, fuel = 0,
		desc = "Grandes ailes : il plane très longtemps." },
	{ id = "Helice", name = "Avion à hélice", price = 60000, rebirths = 2, speed = 1.35, drag = 0.6, lift = 1.0, thrust = 25, fuel = 5,
		desc = "Une hélice en carton qui le pousse 5 s." },
	{ id = "Fusee", name = "Fusée en papier", price = 400000, rebirths = 4, speed = 1.6, drag = 0.5, lift = 0.9, thrust = 70, fuel = 6,
		desc = "Moteur fusée : décollage vers les étoiles !" },
	{ id = "Ovni", name = "OVNI en papier", price = 3000000, rebirths = 7, speed = 1.8, drag = 0.35, lift = 1.0, thrust = 60, fuel = 12,
		desc = "Personne ne sait qui l'a plié..." },
	{ id = "Comete", name = "Comète de papier", price = 25000000, rebirths = 10, speed = 2.0, drag = 0.25, lift = 1.0, thrust = 80, fuel = 16,
		desc = "Pliée dans une page du Cahier cosmique." },
	{ id = "Traineau", name = "Traîneau de Noël", price = 0, flocons = 150, event = "Noel", speed = 1.45, drag = 0.55, lift = 1.1, thrust = 30, fuel = 6,
		desc = "Édition limitée de Noël ! Il file sur la neige du ciel." },
}

-------------------------------------------------------------------------------
-- Renaissance (rebirth) : on repart à zéro contre des Étoiles
-- et des bonus permanents qui grandissent à chaque renaissance
-------------------------------------------------------------------------------
function Config.getRebirthRequirement(rebirths)
	return math.floor(2000 * 4 ^ rebirths) -- Force nécessaire
end

function Config.getRebirthStars(rebirths)
	return 1 + rebirths -- chaque renaissance rapporte un peu plus
end

Config.REBIRTH_FORCE_BONUS = 0.5 -- +50% de Force par clic par renaissance (x1.5, x2, x2.5...)
Config.REBIRTH_COIN_BONUS = 0.25 -- +25% de pièces par renaissance
Config.REBIRTH_LAUNCH_BONUS = 0.03 -- +3% de vitesse de lancer par renaissance

function Config.getRebirthCoinMultiplier(rebirths)
	return 1 + Config.REBIRTH_COIN_BONUS * (rebirths or 0)
end
function Config.getRebirthLaunchMultiplier(rebirths)
	return 1 + Config.REBIRTH_LAUNCH_BONUS * (rebirths or 0)
end
-- clics d'entraînement plus rapides : -10% d'attente par renaissance (minimum 0,06 s)
function Config.getTrainCooldown(rebirths)
	return math.max(0.06, Config.TRAIN_COOLDOWN * 0.9 ^ (rebirths or 0))
end
-- on court plus vite dans le lobby : +2 par renaissance (max 32)
function Config.getWalkSpeed(rebirths)
	return math.min(16 + 2 * (rebirths or 0), 32)
end

Config.StarUpgrades = {
	{ id = "Muscles", name = "Muscles de papier", desc = "+25% de Force par clic", baseCost = 1, max = 20 },
	{ id = "Poches", name = "Poches profondes", desc = "+20% de pièces", baseCost = 1, max = 20 },
	{ id = "Elan", name = "Élan du lanceur", desc = "+5% de vitesse de lancer", baseCost = 2, max = 10 },
	{ id = "Souffle", name = "Souffle des anneaux", desc = "+20% de boost des anneaux", baseCost = 2, max = 10 },
}

function Config.getStarUpgrade(id)
	for _, u in ipairs(Config.StarUpgrades) do
		if u.id == id then return u end
	end
	return nil
end

function Config.getStarCost(upgrade, level)
	return upgrade.baseCost + level -- 1, 2, 3, ... Étoiles
end

-------------------------------------------------------------------------------
-- Gamepasses (PRÉPARÉS, PAS ENCORE CRÉÉS SUR ROBLOX)
-- Quand tim aura créé les passes sur le site Roblox, il suffit de remplacer
-- les id = 0 par les vrais numéros. Tant que id = 0, le bouton affiche "Bientôt".
-------------------------------------------------------------------------------
Config.GamePasses = {
	{ key = "DoubleForce", id = 2108972675, name = "x2 Force", icon = "💪", desc = "Chaque clic d'entraînement donne 2 fois plus de Force", price = 99 },
	{ key = "AutoClic", id = 2107899362, name = "Auto-entraînement", icon = "🤖", desc = "S'entraîne tout seul quand tu ne lances pas", price = 149 },
	{ key = "DoublePieces", id = 2111559333, name = "x2 Pièces", icon = "💰", desc = "Chaque lancer rapporte 2 fois plus de pièces", price = 99 },
	{ key = "VIP", id = 2107905467, name = "VIP", icon = "👑", desc = "+25% Force et pièces, et un badge VIP au-dessus de ta tête", price = 249 },
	{ key = "OeufChance", id = 2108912534, name = "Œufs chanceux", icon = "🍀", desc = "3 fois plus de chances d'avoir un compagnon Épique ou Légendaire", price = 149 },
	{ key = "PlusCompagnons", id = 2111159330, name = "+2 compagnons", icon = "🐾", desc = "Équipe 5 compagnons en même temps au lieu de 3", price = 99 },
}
Config.AUTO_CLICK_INTERVAL = 0.5

function Config.getPassMultipliers(hasPass)
	local force, coins = 1, 1
	if hasPass.DoubleForce then force *= 2 end
	if hasPass.DoublePieces then coins *= 2 end
	if hasPass.VIP then force *= 1.25; coins *= 1.25 end
	return force, coins
end

-- Jouer avec ses amis : +5% de Force par ami sur le serveur (max 4 amis)
Config.FRIEND_BONUS = 0.05
Config.MAX_FRIENDS = 4

-- Bonus totaux (utilisés par le serveur et le client)
function Config.getForceMultiplier(rebirths, musclesLevel, friends)
	local f = math.min(friends or 0, Config.MAX_FRIENDS)
	return (1 + Config.REBIRTH_FORCE_BONUS * rebirths) * (1 + 0.25 * musclesLevel) * (1 + Config.FRIEND_BONUS * f)
end

function Config.getCoinStarMultiplier(pochesLevel)
	return 1 + 0.2 * pochesLevel
end

function Config.getLaunchStarMultiplier(elanLevel)
	return 1 + 0.05 * elanLevel
end

function Config.getRingBoost(souffleLevel)
	return Config.RING_BOOST * (1 + 0.2 * souffleLevel)
end

-------------------------------------------------------------------------------
-- Collection : objets trouvés dans les bulles mystère pendant le vol
-------------------------------------------------------------------------------
Config.BUBBLE_RADIUS = 8
Config.COLLECTION_BONUS = 0.03 -- +3% de pièces par objet différent trouvé

Config.Rarities = {
	{ id = "Commun", weight = 60, color = Color3.fromRGB(200, 200, 210) },
	{ id = "Rare", weight = 25, color = Color3.fromRGB(80, 170, 255) },
	{ id = "Épique", weight = 10, color = Color3.fromRGB(190, 90, 255) },
	{ id = "Légendaire", weight = 4, color = Color3.fromRGB(255, 190, 40) },
	{ id = "Mythique", weight = 1, color = Color3.fromRGB(255, 70, 120) },
}

Config.Items = {
	{ id = "Trefle", name = "Trèfle", icon = "🍀", rarity = "Commun", zone = "Prairie" },
	{ id = "Plume", name = "Plume de pie", icon = "🐦", rarity = "Rare", zone = "Prairie" },
	{ id = "Coccinelle", name = "Coccinelle porte-bonheur", icon = "🐞", rarity = "Épique", zone = "Prairie" },
	{ id = "Gland", name = "Gland doré", icon = "🌰", rarity = "Légendaire", zone = "Prairie" },
	{ id = "Pissenlit", name = "Pissenlit éternel", icon = "🌼", rarity = "Mythique", zone = "Prairie" },
	{ id = "Goutte", name = "Goutte de pluie", icon = "💧", rarity = "Commun", zone = "Mer de nuages" },
	{ id = "Flocon", name = "Flocon géant", icon = "❄️", rarity = "Rare", zone = "Mer de nuages" },
	{ id = "ArcEnCiel", name = "Bout d'arc-en-ciel", icon = "🌈", rarity = "Épique", zone = "Mer de nuages" },
	{ id = "Eclair", name = "Éclair en bouteille", icon = "⚡", rarity = "Légendaire", zone = "Mer de nuages" },
	{ id = "NuagePoche", name = "Nuage de poche", icon = "☁️", rarity = "Mythique", zone = "Mer de nuages" },
	{ id = "Caillou", name = "Caillou lunaire", icon = "🌕", rarity = "Commun", zone = "Espace" },
	{ id = "Poussiere", name = "Poussière d'étoile", icon = "✨", rarity = "Rare", zone = "Espace" },
	{ id = "Cristal", name = "Cristal cosmique", icon = "💎", rarity = "Épique", zone = "Espace" },
	{ id = "Anneau", name = "Anneau de planète", icon = "💫", rarity = "Légendaire", zone = "Espace" },
	{ id = "TrouNoir", name = "Trou noir miniature", icon = "🌑", rarity = "Mythique", zone = "Espace" },
	{ id = "Trombone", name = "Trombone spatial", icon = "📎", rarity = "Commun", zone = "Cahier cosmique" },
	{ id = "Crayon", name = "Crayon étoilé", icon = "✏️", rarity = "Rare", zone = "Cahier cosmique" },
	{ id = "Equerre", name = "Équerre d'argent", icon = "📐", rarity = "Épique", zone = "Cahier cosmique" },
	{ id = "PlumeEncre", name = "Plume d'encre dorée", icon = "🖋️", rarity = "Légendaire", zone = "Cahier cosmique" },
	{ id = "GrueMillenaire", name = "Grue millénaire", icon = "🕊️", rarity = "Mythique", zone = "Cahier cosmique" },
}

function Config.getRarity(id)
	for _, r in ipairs(Config.Rarities) do
		if r.id == id then return r end
	end
	return Config.Rarities[1]
end

function Config.getItem(id)
	for _, it in ipairs(Config.Items) do
		if it.id == id then return it end
	end
	return nil
end

-- Tire un objet au hasard dans une zone (d'abord la rareté, puis l'objet)
function Config.rollItem(zoneName, rng)
	local total = 0
	for _, r in ipairs(Config.Rarities) do total += r.weight end
	local roll = (rng and rng:NextNumber() or math.random()) * total
	local rarity = Config.Rarities[1].id
	for _, r in ipairs(Config.Rarities) do
		roll -= r.weight
		if roll <= 0 then rarity = r.id break end
	end
	for _, it in ipairs(Config.Items) do
		if it.zone == zoneName and it.rarity == rarity then return it end
	end
	return Config.Items[1]
end

function Config.getCollectionMultiplier(uniqueCount)
	return 1 + Config.COLLECTION_BONUS * uniqueCount
end

-- Prix d'un avion selon la renaissance du joueur :
-- il se débloque à une renaissance précise (plane.rebirths), puis son prix
-- monte de 35% à chaque renaissance suivante. Renvoie nil s'il est encore verrouillé.
Config.PLANE_PRICE_GROWTH = 1.35
function Config.getPlanePrice(plane, rebirths)
	rebirths = rebirths or 0
	local need = plane.rebirths or 0
	if rebirths < need then return nil, need end
	if (plane.price or 0) <= 0 then return 0, need end
	local p = plane.price * Config.PLANE_PRICE_GROWTH ^ (rebirths - need)
	-- prix arrondi joliment (2 chiffres significatifs)
	local mag = 10 ^ math.max(0, math.floor(math.log10(p)) - 1)
	return math.floor(p / mag + 0.5) * mag, need
end

function Config.getPlane(id)
	for _, p in ipairs(Config.Planes) do
		if p.id == id then return p end
	end
	return Config.Planes[1]
end

function Config.formatNumber(n)
	n = math.floor(n)
	if n >= 1e9 then
		return (string.format("%.1fB", n / 1e9):gsub("%.0B", "B"))
	elseif n >= 1e6 then
		return (string.format("%.1fM", n / 1e6):gsub("%.0M", "M"))
	elseif n >= 1e4 then
		return (string.format("%.1fk", n / 1e3):gsub("%.0k", "k"))
	end
	return tostring(n)
end

function Config.getDrag(level)
	return 0.006 * 0.95 ^ level
end

function Config.getMult(level)
	return 1 + 0.25 * level
end

function Config.getZone(x)
	local current = Config.Zones[1]
	for _, z in ipairs(Config.Zones) do
		if x >= z.startX then current = z end
	end
	return current
end

-------------------------------------------------------------------------------
-- CADEAU DU JOUR : on revient chaque jour, la récompense grandit (7 jours)
-- (montants = idée de design, à ajuster)
-------------------------------------------------------------------------------
Config.DailyRewards = {
	{ coins = 1 }, { coins = 2 }, { force = 3 }, { coins = 4 }, { force = 6 }, { coins = 8 }, { coins = 12, stars = 1 },
}
-- valeur de base d'une récompense : environ 1 bon lancer du joueur
function Config.rewardUnit(bestEarn)
	return math.max(100, math.floor((bestEarn or 0) * 0.5))
end
function Config.forceUnit(force)
	return math.max(50, math.floor((force or 0) * 0.04))
end

-------------------------------------------------------------------------------
-- DÉFIS DU JOUR : 3 défis tirés au hasard chaque jour (les mêmes pour tout le serveur)
-------------------------------------------------------------------------------
Config.Challenges = {
	{ id = "Lancers", text = "Fais %d lancers", goal = 10, icon = "✈️" },
	{ id = "Anneaux", text = "Traverse %d anneaux", goal = 15, icon = "⭕" },
	{ id = "Cibles", text = "Atterris %d fois sur une cible", goal = 2, icon = "🎯" },
	{ id = "Bulles", text = "Éclate %d bulles mystère", goal = 5, icon = "🎁" },
	{ id = "Distance", text = "Fais un lancer de %d m", goal = 0, icon = "📏" }, -- objectif = 90% du record
	{ id = "Entrainement", text = "Entraîne-toi %d fois", goal = 150, icon = "💪" },
	{ id = "Total", text = "Parcours %d m au total", goal = 0, icon = "🗺️" }, -- objectif = 4x le record
}
Config.CHALLENGE_REWARD = 3 -- en "unités" (≈ 3 bons lancers)
Config.CHALLENGE_ALL_STARS = 1 -- bonus si les 3 défis sont faits

function Config.getDay()
	return math.floor(os.time() / 86400)
end

function Config.getDailyChallenges(day)
	local r = Random.new(day * 7919 + 13)
	local pool = {}
	for i = 1, #Config.Challenges do pool[i] = i end
	local picked = {}
	for _ = 1, 3 do
		local k = r:NextInteger(1, #pool)
		table.insert(picked, Config.Challenges[table.remove(pool, k)])
	end
	return picked
end

-------------------------------------------------------------------------------
-- CODES : à partager sur les réseaux / dans la description du jeu
-------------------------------------------------------------------------------
Config.Codes = {
	BIENVENUE = { coins = 4, text = "Bienvenue ! +pièces" },
	AVIONPAPIER = { force = 4, text = "+Force !" },
	NOEL2026 = { flocons = 30, text = "Joyeux Noël ! +30 ❄️" },
	MERCI = { coins = 8, text = "Merci de jouer ! +pièces" },
	COMPAGNON = { coins = 6, text = "Pour ton prochain œuf ! +pièces" },
}

-------------------------------------------------------------------------------
-- ÉVÉNEMENT DE NOËL (actif en décembre)
-------------------------------------------------------------------------------
function Config.isChristmas()
	return os.date("!*t").month == 12
end
Config.FLOCONS_PER_100M = 1 -- flocons gagnés à chaque lancer
Config.GIFT_RADIUS = 9
Config.GIFT_FLOCONS = 3 -- flocons par cadeau attrapé en vol
Config.EventShop = {
	{ id = "Traineau", kind = "plane", name = "Traîneau de Noël", icon = "🛷", cost = 150, desc = "Avion exclusif : rapide et il plane très bien" },
	{ id = "BoostNoel", kind = "boost", name = "Chocolat chaud", icon = "☕", cost = 40, desc = "x2 pièces pendant 10 minutes" },
	{ id = "CadeauMystere", kind = "item", name = "Cadeau surprise", icon = "🎁", cost = 25, desc = "Un objet de collection Rare ou mieux" },
}
Config.BOOST_DURATION = 600

-------------------------------------------------------------------------------
-- PACKS DE PIÈCES (Robux) : à créer sur le site Roblox, puis coller l'id ici
-------------------------------------------------------------------------------
Config.Products = {
	{ key = "PetitSac", id = 3740793320, name = "Petit sac", icon = "💰", units = 20, price = 25 },
	{ key = "GrosSac", id = 3740793505, name = "Gros sac", icon = "💰", units = 120, price = 99 },
	{ key = "Coffre", id = 3740793690, name = "Coffre au trésor", icon = "🏆", units = 400, price = 249 },
}
-- 3 tours de roue (Robux), à créer aussi sur le site puis coller l'id
Config.SpinProduct = { key = "Tours", id = 3740793853, name = "3 tours de roue", icon = "🎡", spins = 3, price = 49 }

-------------------------------------------------------------------------------
-- ROUE DE LA CHANCE : 1 tour gratuit toutes les 4 heures
-------------------------------------------------------------------------------
Config.WHEEL_COOLDOWN = 4 * 3600
Config.Wheel = {
	{ icon = "💰", text = "Pièces", coins = 3, weight = 26, color = Color3.fromRGB(255, 200, 60) },
	{ icon = "💪", text = "Force", force = 4, weight = 20, color = Color3.fromRGB(255, 110, 100) },
	{ icon = "💰", text = "Gros sac", coins = 8, weight = 16, color = Color3.fromRGB(255, 170, 50) },
	{ icon = "⭐", text = "Étoile", stars = 1, weight = 8, color = Color3.fromRGB(190, 110, 255) },
	{ icon = "☕", text = "x2 pièces", boost = true, weight = 10, color = Color3.fromRGB(160, 100, 60) },
	{ icon = "🐾", text = "Œuf gratuit", egg = true, weight = 8, color = Color3.fromRGB(110, 200, 110) },
	{ icon = "🎁", text = "Objet rare", item = true, weight = 9, color = Color3.fromRGB(80, 170, 255) },
	{ icon = "💎", text = "JACKPOT", coins = 40, weight = 3, color = Color3.fromRGB(255, 90, 200) },
}

-------------------------------------------------------------------------------
-- SUCCÈS : objectifs à long terme (stat = attribut du joueur ou valeur calculée)
-- reward : stars (étoiles), coins (unités de pièces), spins (tours de roue)
-------------------------------------------------------------------------------
Config.Achievements = {
	{ id = "R1", icon = "🏆", text = "Vole à 500 m", stat = "Record", goal = 500, reward = { spins = 1 } },
	{ id = "R2", icon = "🏆", text = "Vole à 1 500 m", stat = "Record", goal = 1500, reward = { stars = 1 } },
	{ id = "R3", icon = "🏆", text = "Vole à 4 000 m", stat = "Record", goal = 4000, reward = { stars = 2 } },
	{ id = "R4", icon = "🏆", text = "Vole à 8 000 m", stat = "Record", goal = 8000, reward = { stars = 3 } },
	{ id = "R5", icon = "🌌", text = "Atteins le bord du monde", stat = "Record", goal = 11900, reward = { stars = 5 } },
	{ id = "T1", icon = "✈️", text = "Fais 25 lancers", stat = "S_Throws", goal = 25, reward = { coins = 5 } },
	{ id = "T2", icon = "✈️", text = "Fais 200 lancers", stat = "S_Throws", goal = 200, reward = { spins = 2 } },
	{ id = "T3", icon = "✈️", text = "Fais 1 000 lancers", stat = "S_Throws", goal = 1000, reward = { stars = 3 } },
	{ id = "A1", icon = "💨", text = "Traverse 100 anneaux", stat = "S_RingsTot", goal = 100, reward = { coins = 8 } },
	{ id = "A2", icon = "💨", text = "Traverse 1 000 anneaux", stat = "S_RingsTot", goal = 1000, reward = { stars = 2 } },
	{ id = "P1", icon = "🐾", text = "Ouvre 10 œufs", stat = "S_Hatched", goal = 10, reward = { spins = 1 } },
	{ id = "P2", icon = "🐾", text = "Ouvre 100 œufs", stat = "S_Hatched", goal = 100, reward = { stars = 2 } },
	{ id = "P3", icon = "✨", text = "Fabrique un compagnon doré", stat = "GoldPets", goal = 1, reward = { spins = 2 } },
	{ id = "C1", icon = "📖", text = "Trouve 10 objets différents", stat = "UniqueItems", goal = 10, reward = { stars = 1 } },
	{ id = "C2", icon = "📖", text = "Complète la collection (20)", stat = "UniqueItems", goal = 20, reward = { stars = 5 } },
	{ id = "H1", icon = "🛩️", text = "Possède 4 avions", stat = "PlanesOwned", goal = 4, reward = { coins = 10 } },
	{ id = "H2", icon = "🛩️", text = "Possède 8 avions", stat = "PlanesOwned", goal = 8, reward = { stars = 3 } },
	{ id = "B1", icon = "⭐", text = "Fais ta première renaissance", stat = "Rebirths", goal = 1, reward = { spins = 2 } },
	{ id = "B2", icon = "⭐", text = "Fais 5 renaissances", stat = "Rebirths", goal = 5, reward = { stars = 5 } },
}

-- valeur actuelle d'une stat de succès (marche côté serveur et client)
function Config.achievementValue(player, stat)
	if stat == "Record" then
		local s = player:FindFirstChild("leaderstats")
		return s and s:FindFirstChild("Record") and s.Record.Value or 0
	elseif stat == "GoldPets" then
		local n = 0
		for k, v in pairs(Config.decodePets(player:GetAttribute("S_Pets"))) do
			if string.sub(k, -1) == "*" then n += v end
		end
		return n
	elseif stat == "UniqueItems" then
		local n = 0
		for _, c in string.gmatch(player:GetAttribute("Items") or "", "([^,:]+):(%d+)") do
			if tonumber(c) > 0 then n += 1 end
		end
		return n
	elseif stat == "PlanesOwned" then
		local n = 0
		for _ in string.gmatch(player:GetAttribute("OwnedPlanes") or "", "[^,]+") do n += 1 end
		return n
	end
	return player:GetAttribute(stat) or 0
end

-------------------------------------------------------------------------------
-- COMPAGNONS ORIGAMI : ils suivent le joueur et donnent un bonus de pièces et de Force
-- power = bonus en % (pièces ET Force). La version dorée (5 identiques fusionnés) vaut x3.
-------------------------------------------------------------------------------
Config.PET_SLOTS = 3
Config.PET_SLOTS_PASS = 5
Config.PET_MAX = 60
Config.PET_FUSE_COUNT = 5
Config.PET_GOLD_FACTOR = 3
Config.PetRarityColor = {
	Commun = Color3.fromRGB(200, 200, 210),
	Rare = Color3.fromRGB(80, 170, 255),
	["Épique"] = Color3.fromRGB(190, 90, 255),
	["Légendaire"] = Color3.fromRGB(255, 190, 40),
}
Config.Pets = {
	Grenouille = { name = "Grenouille", kind = "frog", power = 10, rarity = "Commun", c1 = Color3.fromRGB(120, 210, 110), c2 = Color3.fromRGB(240, 250, 230) },
	Poisson = { name = "Poisson", kind = "fish", power = 15, rarity = "Commun", c1 = Color3.fromRGB(255, 160, 70), c2 = Color3.fromRGB(255, 240, 220) },
	Lapin = { name = "Lapin", kind = "rabbit", power = 25, rarity = "Rare", c1 = Color3.fromRGB(250, 250, 250), c2 = Color3.fromRGB(255, 180, 200) },
	Renard = { name = "Renard", kind = "fox", power = 50, rarity = "Épique", c1 = Color3.fromRGB(240, 120, 50), c2 = Color3.fromRGB(255, 245, 235) },
	Cerf = { name = "Cerf", kind = "deer", power = 100, rarity = "Légendaire", c1 = Color3.fromRGB(190, 130, 80), c2 = Color3.fromRGB(255, 225, 150) },

	Oiseau = { name = "Oiseau bleu", kind = "bird", power = 40, rarity = "Commun", c1 = Color3.fromRGB(90, 170, 255), c2 = Color3.fromRGB(255, 220, 80) },
	Papillon = { name = "Papillon", kind = "butterfly", power = 60, rarity = "Commun", c1 = Color3.fromRGB(255, 130, 200), c2 = Color3.fromRGB(255, 230, 120) },
	Hibou = { name = "Hibou", kind = "owl", power = 100, rarity = "Rare", c1 = Color3.fromRGB(160, 120, 90), c2 = Color3.fromRGB(255, 230, 170) },
	Cygne = { name = "Cygne", kind = "swan", power = 200, rarity = "Épique", c1 = Color3.fromRGB(250, 250, 255), c2 = Color3.fromRGB(255, 170, 60) },
	Dragon = { name = "Dragon de nuage", kind = "dragon", power = 500, rarity = "Légendaire", c1 = Color3.fromRGB(120, 230, 210), c2 = Color3.fromRGB(255, 255, 255) },

	Poulpe = { name = "Poulpe", kind = "octopus", power = 150, rarity = "Commun", c1 = Color3.fromRGB(200, 110, 255), c2 = Color3.fromRGB(255, 200, 255) },
	Baleine = { name = "Baleine", kind = "whale", power = 250, rarity = "Commun", c1 = Color3.fromRGB(70, 110, 220), c2 = Color3.fromRGB(200, 225, 255) },
	Chat = { name = "Chat cosmique", kind = "cat", power = 450, rarity = "Rare", c1 = Color3.fromRGB(60, 50, 110), c2 = Color3.fromRGB(255, 220, 90) },
	Phenix = { name = "Phénix", kind = "phoenix", power = 900, rarity = "Épique", c1 = Color3.fromRGB(255, 90, 40), c2 = Color3.fromRGB(255, 220, 60) },
	Licorne = { name = "Licorne", kind = "unicorn", power = 2500, rarity = "Légendaire", c1 = Color3.fromRGB(255, 240, 255), c2 = Color3.fromRGB(255, 120, 220) },

	Robot = { name = "Robot trombone", kind = "robot", power = 600, rarity = "Commun", c1 = Color3.fromRGB(170, 185, 200), c2 = Color3.fromRGB(90, 220, 255) },
	Requin = { name = "Requin crayon", kind = "shark", power = 1000, rarity = "Commun", c1 = Color3.fromRGB(255, 200, 60), c2 = Color3.fromRGB(255, 150, 150) },
	Paon = { name = "Paon d'encre", kind = "peacock", power = 1800, rarity = "Rare", c1 = Color3.fromRGB(30, 120, 170), c2 = Color3.fromRGB(80, 230, 140) },
	DragonEtoile = { name = "Dragon étoilé", kind = "dragon", power = 4000, rarity = "Épique", c1 = Color3.fromRGB(40, 30, 90), c2 = Color3.fromRGB(255, 230, 90) },
	GrueCeleste = { name = "Grue céleste", kind = "crane", power = 10000, rarity = "Légendaire", c1 = Color3.fromRGB(255, 255, 255), c2 = Color3.fromRGB(255, 80, 90) },
}
Config.Eggs = {
	{ id = "Papier", name = "Œuf de papier", cost = 400, color = Color3.fromRGB(245, 240, 225), accent = Color3.fromRGB(120, 200, 110),
		pets = { { "Grenouille", 50 }, { "Poisson", 30 }, { "Lapin", 15 }, { "Renard", 4.5 }, { "Cerf", 0.5 } } },
	{ id = "Nuage", name = "Œuf des nuages", cost = 20000, color = Color3.fromRGB(220, 240, 255), accent = Color3.fromRGB(255, 150, 200),
		pets = { { "Oiseau", 50 }, { "Papillon", 30 }, { "Hibou", 15 }, { "Cygne", 4.5 }, { "Dragon", 0.5 } } },
	{ id = "Cosmos", name = "Œuf cosmique", cost = 500000, color = Color3.fromRGB(70, 50, 140), accent = Color3.fromRGB(255, 220, 90),
		pets = { { "Poulpe", 50 }, { "Baleine", 30 }, { "Chat", 15 }, { "Phenix", 4.5 }, { "Licorne", 0.5 } } },
	{ id = "Cahier", name = "Œuf du cahier", cost = 12000000, color = Color3.fromRGB(250, 250, 240), accent = Color3.fromRGB(70, 110, 220),
		pets = { { "Robot", 50 }, { "Requin", 30 }, { "Paon", 15 }, { "DragonEtoile", 4.5 }, { "GrueCeleste", 0.5 } } },
}

function Config.getEgg(id)
	for _, e in ipairs(Config.Eggs) do
		if e.id == id then return e end
	 end
end

-------------------------------------------------------------------------------
-- TRAÎNÉES (cosmétique) : la traînée colorée derrière l'avion
-------------------------------------------------------------------------------
Config.Trails = {
	{ id = "Blanc", name = "Vent blanc", cost = 0, c1 = Color3.fromRGB(255, 255, 255), c2 = Color3.fromRGB(220, 235, 255) },
	{ id = "Bleu", name = "Ciel d'été", cost = 3000, c1 = Color3.fromRGB(110, 200, 255), c2 = Color3.fromRGB(255, 255, 255) },
	{ id = "Feu", name = "Flamme", cost = 30000, c1 = Color3.fromRGB(255, 230, 90), c2 = Color3.fromRGB(255, 70, 40) },
	{ id = "Bonbon", name = "Bonbon", cost = 150000, c1 = Color3.fromRGB(255, 120, 200), c2 = Color3.fromRGB(120, 220, 255) },
	{ id = "Foret", name = "Forêt magique", cost = 600000, c1 = Color3.fromRGB(110, 255, 150), c2 = Color3.fromRGB(255, 245, 120) },
	{ id = "Galaxie", name = "Galaxie", cost = 3000000, c1 = Color3.fromRGB(150, 80, 255), c2 = Color3.fromRGB(70, 210, 255) },
	{ id = "ArcEnCiel", name = "Arc-en-ciel", cost = 15000000, rainbow = true, c1 = Color3.fromRGB(255, 90, 90), c2 = Color3.fromRGB(140, 90, 255) },
	{ id = "Or", name = "Poussière d'or (VIP)", cost = 0, vip = true, c1 = Color3.fromRGB(255, 240, 150), c2 = Color3.fromRGB(255, 180, 30) },
}
function Config.getTrail(id)
	for _, t in ipairs(Config.Trails) do
		if t.id == id then return t end
	end
	return Config.Trails[1]
end

-- "Renard*" = Renard doré
function Config.petInfo(key)
	local gold = string.sub(key, -1) == "*"
	local id = gold and string.sub(key, 1, -2) or key
	local p = Config.Pets[id]
	if not p then return nil end
	return p, gold, id, p.power * (gold and Config.PET_GOLD_FACTOR or 1)
end

-- tirage au sort ; lucky = pass Œufs chanceux (x3 sur Épique et Légendaire)
function Config.rollPet(egg, rng, lucky)
	local total = 0
	local weights = {}
	for i, e in ipairs(egg.pets) do
		local w = e[2]
		local r = Config.Pets[e[1]].rarity
		if lucky and (r == "Épique" or r == "Légendaire") then w *= 3 end
		weights[i] = w
		total += w
	end
	local x = rng:NextNumber() * total
	for i, e in ipairs(egg.pets) do
		x -= weights[i]
		if x <= 0 then return e[1] end
	end
	return egg.pets[1][1]
end

-- "Grenouille:3,Renard*:1" <-> table
function Config.decodePets(s)
	local t = {}
	for k, n in string.gmatch(s or "", "([^,:]+):(%d+)") do t[k] = tonumber(n) end
	return t
end
function Config.encodePets(t)
	local parts = {}
	for k, n in pairs(t) do
		if n > 0 then table.insert(parts, k .. ":" .. n) end
	end
	table.sort(parts)
	return table.concat(parts, ",")
end

return Config
