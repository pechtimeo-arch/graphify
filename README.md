# Avion en papier

Code source du jeu Roblox **Avion en papier** (place 99467487856141), extrait de Roblox Studio.

## Structure

- `src/ReplicatedStorage/` : modules partagés (`PlaneConfig`, `PetModels`)
- `src/ServerScriptService/` : scripts serveur (`PlaneServer`, `PlaneExtras`, `PetServer`)
- `src/StarterPlayer/StarterPlayerScripts/` : scripts client (`PlaneClient`, `PlaneExtrasClient`)
- `blender/` : scripts Python de modélisation des avions 3D

Convention de nommage : `.server.luau` = Script, `.client.luau` = LocalScript, `.luau` = ModuleScript.
