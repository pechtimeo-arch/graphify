-- PetModels : fabrique les compagnons origami en pièces (aucun modèle à importer).
-- Le compagnon regarde vers -Z. Les ailes ont l'attribut Wing = -1/1 et Hinge (point d'attache).

local Config = require(script.Parent:WaitForChild("PlaneConfig"))
local M = {}

local R = CFrame.Angles
local rad = math.rad
local GOLD = Color3.fromRGB(255, 205, 60)

local function part(model, class, size, cf, color, props)
	local p = Instance.new(class)
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props then for k, v in pairs(props) do p[k] = v end end
	p.Parent = model
	return p
end

-- toit (arête le long de Z) : base plate en bas
local function tent(model, cf, len, h, w, color)
	local base = cf * R(0, math.pi / 2, 0)
	local a = part(model, "WedgePart", Vector3.new(len, h, w / 2), base * CFrame.new(0, 0, -w / 4), color)
	local b = part(model, "WedgePart", Vector3.new(len, h, w / 2), base * CFrame.new(0, 0, w / 4) * R(0, math.pi, 0), color)
	return a, b
end

-- losange (toit en haut + toit inversé en bas)
local function diamond(model, cf, len, h, w, top, bottom)
	tent(model, cf * CFrame.new(0, h / 4, 0), len, h / 2, w, top)
	tent(model, cf * CFrame.new(0, -h / 4, 0) * R(0, 0, math.pi), len, h / 2, w, bottom or top)
end

local function eyes(model, cf, spread, size, white)
	for _, s in ipairs({ -1, 1 }) do
		if white then
			part(model, "Part", Vector3.one * size * 1.6, cf * CFrame.new(s * spread, 0, 0), Color3.new(1, 1, 1), { Shape = Enum.PartType.Ball })
			part(model, "Part", Vector3.one * size, cf * CFrame.new(s * spread, 0, -size * 0.45), Color3.fromRGB(25, 25, 35), { Shape = Enum.PartType.Ball })
		else
			part(model, "Part", Vector3.one * size, cf * CFrame.new(s * spread, 0, 0), Color3.fromRGB(25, 25, 35), { Shape = Enum.PartType.Ball })
		end
	end
end

-- aile : coin triangulaire plat, attachée au corps (hinge)
local function wing(model, side, hinge, span, depth, color, tilt)
	local cf = CFrame.new(hinge) * R(0, 0, side * rad(tilt or 8)) * CFrame.new(side * span / 2, 0, 0)
	local w = part(model, "WedgePart", Vector3.new(0.08, depth, span), cf * R(0, side * math.pi / 2, 0) * R(math.pi / 2, 0, 0), color)
	w:SetAttribute("Wing", side)
	w:SetAttribute("Hinge", hinge)
	return w
end

local function ear(model, cf, h, w, color)
	return part(model, "WedgePart", Vector3.new(0.12, h, w), cf, color)
end

local function legs(model, y, dx, dz, h, color)
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			part(model, "Part", Vector3.new(0.22, h, 0.22), CFrame.new(sx * dx, y - h / 2, sz * dz), color)
		end
	end
end

local builders = {}

function builders.frog(m, c1, c2)
	diamond(m, CFrame.new(0, 0, 0), 1.5, 0.9, 1.4, c1, c2)
	eyes(m, CFrame.new(0, 0.5, -0.55), 0.32, 0.22, true)
	for _, s in ipairs({ -1, 1 }) do
		part(m, "WedgePart", Vector3.new(0.3, 0.45, 0.8), CFrame.new(s * 0.7, -0.25, 0.35) * R(0, math.pi, 0), c1)
		part(m, "Part", Vector3.new(0.4, 0.1, 0.3), CFrame.new(s * 0.75, -0.48, -0.1), c2)
	end
	part(m, "Part", Vector3.new(0.5, 0.06, 0.06), CFrame.new(0, 0.05, -0.74), Color3.fromRGB(200, 60, 80))
end

local function fishBody(m, c1, c2, len, scale)
	diamond(m, CFrame.new(0, 0, 0), len, 1.0 * scale, 0.7 * scale, c1, c2)
	-- queue
	for _, s in ipairs({ -1, 1 }) do
		part(m, "WedgePart", Vector3.new(0.08, 0.5 * scale, 0.55 * scale), CFrame.new(0, s * 0.25 * scale, len / 2 + 0.25 * scale) * (s < 0 and R(math.pi, 0, 0) or CFrame.identity) * R(0, math.pi, 0), c1)
	end
	eyes(m, CFrame.new(0, 0.1 * scale, -len / 2 + 0.35 * scale), 0.24 * scale, 0.14 * scale)
end

function builders.fish(m, c1, c2)
	fishBody(m, c1, c2, 1.5, 1)
	for _, s in ipairs({ -1, 1 }) do
		part(m, "WedgePart", Vector3.new(0.06, 0.25, 0.35), CFrame.new(s * 0.3, -0.15, 0) * R(0, 0, s * rad(40)), c2)
	end
	part(m, "WedgePart", Vector3.new(0.06, 0.35, 0.6), CFrame.new(0, 0.55, 0.1) * R(0, math.pi, 0), c2)
end

function builders.whale(m, c1, c2)
	fishBody(m, c1, c2, 2.0, 1.25)
	part(m, "Part", Vector3.new(0.1, 0.5, 0.1), CFrame.new(0, 0.85, -0.3), Color3.fromRGB(180, 230, 255), { Transparency = 0.3 })
	part(m, "Part", Vector3.new(0.5, 0.1, 0.1), CFrame.new(0, 1.1, -0.3), Color3.fromRGB(180, 230, 255), { Transparency = 0.3 })
end

function builders.shark(m, c1, c2)
	fishBody(m, c1, c2, 1.9, 1)
	part(m, "WedgePart", Vector3.new(0.08, 0.6, 0.6), CFrame.new(0, 0.75, 0.05), c2)
	part(m, "WedgePart", Vector3.new(0.5, 0.3, 0.5), CFrame.new(0, 0, -1.2) * R(0, math.pi, 0) * R(0, 0, 0), Color3.fromRGB(255, 220, 200))
	part(m, "Part", Vector3.new(0.16, 0.16, 0.16), CFrame.new(0, 0, -1.48), Color3.fromRGB(60, 60, 60))
end

function builders.octopus(m, c1, c2)
	diamond(m, CFrame.new(0, 0.35, 0), 1.2, 1.4, 1.2, c1, c1)
	eyes(m, CFrame.new(0, 0.3, -0.5), 0.25, 0.2, true)
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		part(m, "WedgePart", Vector3.new(0.12, 0.7, 0.3), CFrame.new(math.cos(a) * 0.45, -0.55, math.sin(a) * 0.45) * R(0, -a, 0) * R(math.pi, 0, 0), c2)
	end
end

local function quadBody(m, c1, c2, len, legH)
	tent(m, CFrame.new(0, 0, 0), len, 0.7, 0.9, c1)
	part(m, "Part", Vector3.new(0.9, 0.12, len), CFrame.new(0, -0.06, 0), c2)
	legs(m, -0.1, 0.3, len / 2 - 0.25, legH, c1)
end

local function head(m, cf, c1, c2, snout)
	tent(m, cf, 0.7, 0.55, 0.75, c1)
	part(m, "Part", Vector3.new(0.75, 0.12, 0.7), cf * CFrame.new(0, -0.06, 0), c1)
	if snout and snout > 0 then
		part(m, "WedgePart", Vector3.new(0.35, 0.3, snout), cf * CFrame.new(0, -0.05, -0.35 - snout / 2) * R(0, math.pi, 0), c2)
		part(m, "Part", Vector3.new(0.1, 0.1, 0.1), cf * CFrame.new(0, 0.12, -0.35 - snout + 0.03), Color3.fromRGB(30, 30, 30))
	end
	eyes(m, cf * CFrame.new(0, 0.1, -0.33), 0.2, 0.12)
end

function builders.fox(m, c1, c2)
	quadBody(m, c1, c2, 1.3, 0.35)
	head(m, CFrame.new(0, 0.45, -0.75), c1, c2, 0.35)
	for _, s in ipairs({ -1, 1 }) do
		ear(m, CFrame.new(s * 0.22, 0.95, -0.7) * R(0, math.pi, 0), 0.45, 0.3, c1)
	end
	part(m, "WedgePart", Vector3.new(0.4, 0.5, 0.9), CFrame.new(0, 0.35, 1.0) * R(rad(-30), 0, 0), c1)
	part(m, "WedgePart", Vector3.new(0.4, 0.25, 0.4), CFrame.new(0, 0.55, 1.45) * R(rad(-30), 0, 0), c2)
end

function builders.cat(m, c1, c2)
	quadBody(m, c1, c1, 1.2, 0.35)
	head(m, CFrame.new(0, 0.45, -0.7), c1, c1, 0.1)
	for _, s in ipairs({ -1, 1 }) do
		ear(m, CFrame.new(s * 0.24, 0.9, -0.65) * R(0, math.pi, 0), 0.35, 0.3, c1)
	end
	part(m, "Part", Vector3.new(0.12, 0.9, 0.12), CFrame.new(0, 0.5, 0.75) * R(rad(-25), 0, 0), c1)
	for i = 1, 4 do
		part(m, "Part", Vector3.one * 0.14, CFrame.new((i % 2 == 0 and 0.2 or -0.2), 0.25 + i * 0.03, -0.4 + i * 0.25), c2, { Material = Enum.Material.Neon, Shape = Enum.PartType.Ball })
	end
end

function builders.rabbit(m, c1, c2)
	quadBody(m, c1, c1, 1.0, 0.25)
	head(m, CFrame.new(0, 0.45, -0.6), c1, c2, 0.05)
	for _, s in ipairs({ -1, 1 }) do
		part(m, "Part", Vector3.new(0.16, 0.8, 0.28), CFrame.new(s * 0.18, 1.1, -0.5) * R(rad(-10), 0, s * rad(-10)), c1)
		part(m, "Part", Vector3.new(0.17, 0.6, 0.14), CFrame.new(s * 0.18, 1.1, -0.57) * R(rad(-10), 0, s * rad(-10)), c2)
	end
	part(m, "Part", Vector3.one * 0.35, CFrame.new(0, 0.2, 0.6), Color3.new(1, 1, 1), { Shape = Enum.PartType.Ball })
end

local function antlers(m, c2, y, z)
	for _, s in ipairs({ -1, 1 }) do
		part(m, "Part", Vector3.new(0.08, 0.6, 0.08), CFrame.new(s * 0.2, y, z) * R(0, 0, s * rad(-20)), c2)
		part(m, "Part", Vector3.new(0.08, 0.3, 0.08), CFrame.new(s * 0.35, y + 0.15, z) * R(0, 0, s * rad(-60)), c2)
		part(m, "Part", Vector3.new(0.08, 0.3, 0.08), CFrame.new(s * 0.27, y + 0.3, z - 0.05) * R(rad(30), 0, s * rad(-10)), c2)
	end
end

function builders.deer(m, c1, c2)
	quadBody(m, c1, Color3.fromRGB(250, 240, 225), 1.3, 0.6)
	head(m, CFrame.new(0, 0.65, -0.75), c1, Color3.fromRGB(250, 240, 225), 0.25)
	antlers(m, c2, 1.25, -0.7)
	part(m, "Part", Vector3.new(0.3, 0.6, 0.3), CFrame.new(0, 0.35, -0.55) * R(rad(25), 0, 0), c1)
	for i = 1, 3 do
		part(m, "Part", Vector3.one * 0.12, CFrame.new(0.2 * (i - 2), 0.28, 0.2 * i - 0.3), Color3.new(1, 1, 1), { Shape = Enum.PartType.Ball })
	end
end

function builders.unicorn(m, c1, c2)
	quadBody(m, c1, c1, 1.3, 0.6)
	head(m, CFrame.new(0, 0.7, -0.75), c1, c1, 0.25)
	part(m, "Part", Vector3.new(0.3, 0.6, 0.3), CFrame.new(0, 0.4, -0.55) * R(rad(25), 0, 0), c1)
	part(m, "WedgePart", Vector3.new(0.1, 0.7, 0.2), CFrame.new(0, 1.3, -0.95) * R(rad(-25), 0, 0) * R(0, math.pi, 0), GOLD, { Material = Enum.Material.Neon })
	local rainbow = { Color3.fromRGB(255, 120, 180), Color3.fromRGB(255, 200, 90), Color3.fromRGB(120, 220, 255), Color3.fromRGB(190, 130, 255) }
	for i, col in ipairs(rainbow) do
		part(m, "WedgePart", Vector3.new(0.14, 0.35, 0.3), CFrame.new(0, 1.0 - i * 0.12, -0.45 + i * 0.18) * R(0, math.pi, 0), col)
		part(m, "WedgePart", Vector3.new(0.16, 0.3, 0.25), CFrame.new(0, 0.3 - i * 0.05, 0.6 + i * 0.12) * R(rad(-40), 0, 0), col)
	end
	for _, s in ipairs({ -1, 1 }) do
		wing(m, s, Vector3.new(s * 0.4, 0.3, -0.1), 1.1, 0.7, c2, 15)
	end
end

function builders.robot(m, c1, c2)
	part(m, "Part", Vector3.new(0.9, 0.8, 0.7), CFrame.new(0, 0, 0), c1, { Material = Enum.Material.Metal })
	part(m, "Part", Vector3.new(0.7, 0.6, 0.6), CFrame.new(0, 0.75, -0.05), c1, { Material = Enum.Material.Metal })
	for _, s in ipairs({ -1, 1 }) do
		part(m, "Part", Vector3.new(0.16, 0.16, 0.05), CFrame.new(s * 0.16, 0.8, -0.36), c2, { Material = Enum.Material.Neon })
		part(m, "Part", Vector3.new(0.18, 0.6, 0.18), CFrame.new(s * 0.55, -0.05, 0), Color3.fromRGB(120, 130, 140), { Material = Enum.Material.Metal })
		part(m, "Part", Vector3.new(0.2, 0.3, 0.2), CFrame.new(s * 0.22, -0.55, 0), Color3.fromRGB(120, 130, 140), { Material = Enum.Material.Metal })
	end
	part(m, "Part", Vector3.new(0.06, 0.4, 0.06), CFrame.new(0, 1.25, 0), Color3.fromRGB(120, 130, 140))
	part(m, "Part", Vector3.one * 0.2, CFrame.new(0, 1.5, 0), c2, { Material = Enum.Material.Neon, Shape = Enum.PartType.Ball })
	part(m, "Part", Vector3.new(0.5, 0.25, 0.05), CFrame.new(0, 0.05, -0.36), c2, { Material = Enum.Material.Neon, Transparency = 0.2 })
end

local function birdBody(m, c1, c2, len, neckH)
	diamond(m, CFrame.new(0, 0, 0), len, 0.8, 0.7, c1, c1)
	local hy = neckH or 0.35
	tent(m, CFrame.new(0, hy, -len / 2 - 0.1), 0.5, 0.4, 0.45, c1)
	part(m, "Part", Vector3.new(0.45, 0.1, 0.5), CFrame.new(0, hy - 0.05, -len / 2 - 0.1), c1)
	part(m, "WedgePart", Vector3.new(0.18, 0.15, 0.3), CFrame.new(0, hy - 0.02, -len / 2 - 0.48) * R(0, math.pi, 0), c2)
	eyes(m, CFrame.new(0, hy + 0.08, -len / 2 - 0.25), 0.18, 0.1)
end

function builders.bird(m, c1, c2)
	birdBody(m, c1, c2, 1.1)
	part(m, "WedgePart", Vector3.new(0.5, 0.08, 0.5), CFrame.new(0, 0.05, 0.75), c1)
	for _, s in ipairs({ -1, 1 }) do wing(m, s, Vector3.new(s * 0.25, 0.1, 0), 1.0, 0.7, c1) end
end

function builders.owl(m, c1, c2)
	diamond(m, CFrame.new(0, 0.1, 0), 0.9, 1.3, 1.0, c1, c2)
	eyes(m, CFrame.new(0, 0.45, -0.42), 0.22, 0.2, true)
	part(m, "WedgePart", Vector3.new(0.15, 0.2, 0.15), CFrame.new(0, 0.3, -0.5) * R(math.pi, 0, 0), Color3.fromRGB(255, 180, 60))
	for _, s in ipairs({ -1, 1 }) do
		ear(m, CFrame.new(s * 0.3, 0.95, -0.1) * R(0, math.pi, 0), 0.35, 0.25, c1)
		wing(m, s, Vector3.new(s * 0.4, 0.15, 0.05), 0.7, 0.8, c1, 30)
	end
end

function builders.swan(m, c1, c2)
	diamond(m, CFrame.new(0, 0, 0.1), 1.3, 0.8, 0.8, c1, c1)
	part(m, "Part", Vector3.new(0.18, 0.9, 0.18), CFrame.new(0, 0.6, -0.5) * R(rad(-10), 0, 0), c1)
	part(m, "Part", Vector3.new(0.3, 0.3, 0.45), CFrame.new(0, 1.05, -0.65), c1)
	part(m, "WedgePart", Vector3.new(0.14, 0.14, 0.3), CFrame.new(0, 1.0, -1.0) * R(0, math.pi, 0), c2)
	eyes(m, CFrame.new(0, 1.1, -0.75), 0.16, 0.08)
	part(m, "WedgePart", Vector3.new(0.4, 0.4, 0.4), CFrame.new(0, 0.3, 0.75), c1)
	for _, s in ipairs({ -1, 1 }) do wing(m, s, Vector3.new(s * 0.3, 0.2, 0.1), 1.2, 0.9, c1, 20) end
end

function builders.butterfly(m, c1, c2)
	part(m, "Part", Vector3.new(0.18, 0.18, 0.9), CFrame.new(0, 0, 0), Color3.fromRGB(60, 40, 50))
	for _, s in ipairs({ -1, 1 }) do
		part(m, "Part", Vector3.new(0.03, 0.4, 0.03), CFrame.new(s * 0.1, 0.15, -0.55) * R(rad(-30), 0, s * rad(-20)), Color3.fromRGB(60, 40, 50))
		local a = wing(m, s, Vector3.new(s * 0.08, 0.05, -0.15), 0.9, 0.9, c1, 25)
		local b = wing(m, s, Vector3.new(s * 0.08, 0.0, 0.25), 0.7, 0.6, c2, 5)
	end
end

function builders.dragon(m, c1, c2)
	diamond(m, CFrame.new(0, 0, 0), 1.6, 0.8, 0.8, c1, c2)
	head(m, CFrame.new(0, 0.4, -1.0), c1, c2, 0.3)
	for _, s in ipairs({ -1, 1 }) do
		part(m, "WedgePart", Vector3.new(0.1, 0.4, 0.15), CFrame.new(s * 0.2, 0.85, -0.85) * R(rad(-30), 0, 0), c2)
		wing(m, s, Vector3.new(s * 0.3, 0.2, -0.1), 1.3, 1.0, c1, 20)
	end
	for i = 1, 3 do
		part(m, "WedgePart", Vector3.new(0.12, 0.25, 0.3), CFrame.new(0, 0.42, -0.5 + i * 0.35), c2)
	end
	part(m, "WedgePart", Vector3.new(0.3, 0.3, 0.9), CFrame.new(0, 0.1, 1.2), c1)
	part(m, "WedgePart", Vector3.new(0.4, 0.25, 0.3), CFrame.new(0, 0.2, 1.7) * R(0, math.pi, 0), c2)
end

function builders.phoenix(m, c1, c2)
	birdBody(m, c1, c2, 1.1)
	part(m, "WedgePart", Vector3.new(0.1, 0.35, 0.2), CFrame.new(0, 0.75, -0.6), c2)
	for i = -1, 1 do
		part(m, "WedgePart", Vector3.new(0.12, 0.08, 1.2), CFrame.new(i * 0.2, 0, 1.1) * R(0, i * rad(15), 0), i == 0 and c2 or c1, { Material = Enum.Material.Neon })
	end
	for _, s in ipairs({ -1, 1 }) do wing(m, s, Vector3.new(s * 0.25, 0.1, 0), 1.3, 0.8, c1, 10) end
end

function builders.peacock(m, c1, c2)
	birdBody(m, c1, c2, 1.0, 0.6)
	for i = -3, 3 do
		local a = rad(i * 22)
		local cf = CFrame.new(0, 0.2, 0.5) * R(0, 0, a) * CFrame.new(0, 0.7, 0)
		part(m, "Part", Vector3.new(0.3, 1.2, 0.06), cf, c2)
		part(m, "Part", Vector3.new(0.2, 0.2, 0.08), cf * CFrame.new(0, 0.45, 0), Color3.fromRGB(30, 60, 160), { Shape = Enum.PartType.Ball })
	end
	part(m, "Part", Vector3.new(0.05, 0.25, 0.05), CFrame.new(0, 0.95, -0.6), c2)
end

function builders.crane(m, c1, c2)
	diamond(m, CFrame.new(0, 0, 0), 1.0, 0.7, 0.5, c1, c1)
	part(m, "WedgePart", Vector3.new(0.12, 1.0, 0.25), CFrame.new(0, 0.45, -0.6) * R(rad(-30), 0, 0) * R(0, math.pi, 0), c1)
	part(m, "WedgePart", Vector3.new(0.14, 0.2, 0.3), CFrame.new(0, 0.95, -0.95) * R(rad(40), 0, 0) * R(0, math.pi, 0), c2)
	part(m, "WedgePart", Vector3.new(0.12, 0.9, 0.25), CFrame.new(0, 0.4, 0.6) * R(rad(30), 0, 0), c1)
	for _, s in ipairs({ -1, 1 }) do wing(m, s, Vector3.new(s * 0.15, 0.25, 0), 1.6, 1.0, c1, 25) end
end

function M.build(key)
	local info, gold = Config.petInfo(key)
	if not info then return nil end
	local m = Instance.new("Model")
	m.Name = key
	local c1, c2 = info.c1, info.c2
	if gold then c1, c2 = GOLD, Color3.fromRGB(255, 250, 220) end
	local b = builders[info.kind] or builders.frog
	b(m, c1, c2)
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.one * 0.2
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = CFrame.new()
	root.Parent = m
	m.PrimaryPart = root
	if gold then
		local pe = Instance.new("ParticleEmitter")
		pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		pe.Color = ColorSequence.new(Color3.fromRGB(255, 230, 120))
		pe.Size = NumberSequence.new(0.3, 0)
		pe.Rate = 6
		pe.Lifetime = NumberRange.new(0.6, 1)
		pe.Speed = NumberRange.new(0.5)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.LightEmission = 0.6
		pe.Parent = root
	end
	return m
end

return M
