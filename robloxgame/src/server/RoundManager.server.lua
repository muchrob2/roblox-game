-- Script. Place in ServerScriptService.
-- Requires a child ModuleScript named "MonsterAI" (see src/server/MonsterAI.lua).
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))
local MonsterConfigs = require(ReplicatedStorage:WaitForChild("MonsterConfigs"))
local MapConfigs = require(ReplicatedStorage:WaitForChild("MapConfigs"))
local MonsterAI = require(script:WaitForChild("MonsterAI"))

-- Remote bootstrap: creates ReplicatedStorage.Remotes if missing so no manual setup is needed.
local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "Remotes"
	remotesFolder.Parent = ReplicatedStorage
end

local function ensureRemote(name)
	local remote = remotesFolder:FindFirstChild(name)
	if not remote then
		remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = remotesFolder
	end
	return remote
end

ensureRemote("RequestSprint")
ensureRemote("RequestClimb")
ensureRemote("RequestVault")
ensureRemote("RequestSlide")
local RoundStatusRemote = ensureRemote("RoundStatus")
local RoundResultRemote = ensureRemote("RoundResult")
local RoundSummaryRemote = ensureRemote("RoundSummary")

local roundInProgress = false

local function ensureLeaderstats(player)
	local leaderstats = player:FindFirstChild("leaderstats")
	if not leaderstats then
		leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"
		leaderstats.Parent = player
	end
	local coins = leaderstats:FindFirstChild("Coins")
	if not coins then
		coins = Instance.new("IntValue")
		coins.Name = "Coins"
		coins.Value = 0
		coins.Parent = leaderstats
	end
	return coins
end

local function initPlayer(player)
	ensureLeaderstats(player)
	player:SetAttribute("Stamina", GameConfig.Stamina.Max)
	player:SetAttribute("IsSprinting", false)
	player:SetAttribute("IsClimbing", false)
	player:SetAttribute("IsSliding", false)
	-- Players who join mid-round sit out as spectators until the next round starts.
	player:SetAttribute("Spectating", roundInProgress)
end

Players.PlayerAdded:Connect(initPlayer)
for _, player in ipairs(Players:GetPlayers()) do
	initPlayer(player)
end

local function broadcastStatus(data)
	RoundStatusRemote:FireAllClients(data)
end

local function getSpawnPoints(mapModel)
	local points = {}
	for _, tagged in ipairs(CollectionService:GetTagged("SpawnPoint")) do
		if tagged:IsDescendantOf(mapModel) then
			table.insert(points, tagged)
		end
	end
	return points
end

local function getMonsterSpawn(mapModel)
	for _, tagged in ipairs(CollectionService:GetTagged("MonsterSpawn")) do
		if tagged:IsDescendantOf(mapModel) then
			return tagged
		end
	end
	return nil
end

local function teleportCharacterTo(character, cframe)
	if character.PrimaryPart then
		character:SetPrimaryPartCFrame(cframe + Vector3.new(0, 3, 0))
	end
end

local function resetPlayerMovement(player)
	player:SetAttribute("IsSprinting", false)
	player:SetAttribute("IsClimbing", false)
	player:SetAttribute("IsSliding", false)
	if player.Character then
		local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid.WalkSpeed = GameConfig.Movement.BaseWalkSpeed
			humanoid.JumpPower = 50
		end
	end
end

local function hideCharacter(character)
	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Transparency = 1
			part.CanCollide = false
		elseif part:IsA("Decal") then
			part.Transparency = 1
		end
	end
end

-- Fresh-loads a player's character and drops them back at the lobby spawn (tag a part
-- "LobbySpawn" in Workspace to control where; falls back to the default spawn if untagged).
local function respawnToLobby(player)
	player:SetAttribute("Spectating", false)
	player:LoadCharacter()
	local character = player.Character or player.CharacterAdded:Wait()
	local lobbySpawns = CollectionService:GetTagged("LobbySpawn")
	if #lobbySpawns > 0 then
		teleportCharacterTo(character, lobbySpawns[math.random(1, #lobbySpawns)].CFrame)
	end
	resetPlayerMovement(player)
end

local function waitForPlayers()
	while #Players:GetPlayers() < GameConfig.MinPlayersToStart do
		broadcastStatus({
			phase = "WaitingForPlayers",
			needed = GameConfig.MinPlayersToStart,
			current = #Players:GetPlayers(),
		})
		task.wait(2)
	end
end

local function lobbyCountdown()
	for t = GameConfig.LobbyTime, 1, -1 do
		if #Players:GetPlayers() < GameConfig.MinPlayersToStart then
			return false
		end
		broadcastStatus({ phase = "Lobby", timeLeft = t })
		task.wait(1)
	end
	return true
end

local function runRound()
	local mapConfig = MapConfigs[math.random(1, #MapConfigs)]
	local monsterConfig = MonsterConfigs[math.random(1, #MonsterConfigs)]

	local mapsFolder = ServerStorage:FindFirstChild("Maps")
	local mapTemplate = mapsFolder and mapsFolder:FindFirstChild(mapConfig.ModelName)
	if not mapTemplate then
		warn("Missing map model in ServerStorage.Maps: " .. mapConfig.ModelName)
		task.wait(3)
		return
	end

	local mapClone = mapTemplate:Clone()
	mapClone.Name = "CurrentMap"
	mapClone.Parent = Workspace

	local spawnPoints = getSpawnPoints(mapClone)
	local monsterSpawn = getMonsterSpawn(mapClone)

	local participants = Players:GetPlayers()
	if #participants == 0 then
		mapClone:Destroy()
		return
	end

	roundInProgress = true

	-- survivors[player] = true (alive) / false (caught). Monster player is excluded.
	local survivors = {}
	local survivalTime = {}
	for _, player in ipairs(participants) do
		survivors[player] = true
		survivalTime[player] = 0
	end

	local monsterIsPlayer = monsterConfig.Mode == "Player" or GameConfig.MonsterMode == "Player"
	local monsterPlayer = nil
	local monsterAI = nil
	local monsterNPC = nil

	if monsterIsPlayer then
		monsterPlayer = participants[math.random(1, #participants)]
		survivors[monsterPlayer] = nil
	else
		local monstersFolder = ServerStorage:FindFirstChild("Monsters")
		local monsterTemplate = monstersFolder and monstersFolder:FindFirstChild(monsterConfig.ModelName)
		if monsterTemplate then
			monsterNPC = monsterTemplate:Clone()
			monsterNPC.Name = monsterConfig.Name
			monsterNPC.Parent = Workspace
			if monsterNPC.PrimaryPart and monsterSpawn then
				monsterNPC:SetPrimaryPartCFrame(monsterSpawn.CFrame + Vector3.new(0, 3, 0))
			end
			local humanoid = monsterNPC:WaitForChild("Humanoid")
			humanoid.WalkSpeed = monsterConfig.WalkSpeed
		else
			warn("Missing monster model in ServerStorage.Monsters: " .. monsterConfig.ModelName)
		end
	end

	-- Teleport survivors (and the monster player, if any) to spawn points.
	local spawnIndex = 1
	for _, player in ipairs(participants) do
		if player.Character and #spawnPoints > 0 then
			local point = spawnPoints[((spawnIndex - 1) % #spawnPoints) + 1]
			teleportCharacterTo(player.Character, point.CFrame)
			spawnIndex += 1
		end
		resetPlayerMovement(player)
		if player == monsterPlayer then
			local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				humanoid.WalkSpeed = monsterConfig.WalkSpeed
			end
		end
	end

	local function markCaught(player)
		if survivors[player] then
			survivors[player] = false
			player:SetAttribute("Spectating", true)
			local character = player.Character
			if character then
				local humanoid = character:FindFirstChildOfClass("Humanoid")
				if humanoid then
					humanoid.WalkSpeed = 0
					humanoid.JumpPower = 0
					humanoid.PlatformStand = true
				end
				hideCharacter(character)
			end
		end
	end

	if monsterNPC then
		monsterAI = MonsterAI.new(monsterNPC, monsterConfig, GameConfig.CatchRange)
		monsterAI.onCatch = markCaught
		monsterAI:start(survivors)
	end

	local touchConnections = {}
	if monsterPlayer and monsterPlayer.Character then
		for _, part in ipairs(monsterPlayer.Character:GetDescendants()) do
			if part:IsA("BasePart") then
				local conn = part.Touched:Connect(function(hit)
					local hitCharacter = hit:FindFirstAncestorOfClass("Model")
					if not hitCharacter then
						return
					end
					local hitPlayer = Players:GetPlayerFromCharacter(hitCharacter)
					if hitPlayer and survivors[hitPlayer] then
						markCaught(hitPlayer)
					end
				end)
				table.insert(touchConnections, conn)
			end
		end
	end

	local function survivorsRemaining()
		local count = 0
		for _, alive in pairs(survivors) do
			if alive then
				count += 1
			end
		end
		return count
	end

	local timeLeft = GameConfig.RoundTime
	while timeLeft > 0 and survivorsRemaining() > 0 do
		for player, alive in pairs(survivors) do
			if alive then
				survivalTime[player] += 1
			end
		end
		broadcastStatus({
			phase = "InRound",
			timeLeft = timeLeft,
			mapName = mapConfig.Name,
			monsterName = monsterConfig.Name,
			survivorsRemaining = survivorsRemaining(),
		})
		task.wait(1)
		timeLeft -= 1
	end

	if monsterAI then
		monsterAI:stop()
	end
	for _, conn in ipairs(touchConnections) do
		conn:Disconnect()
	end

	roundInProgress = false

	local survivorsWon = survivorsRemaining() > 0
	local summaryEntries = {}
	for _, player in ipairs(participants) do
		local result, coinsEarned
		if player == monsterPlayer then
			if not survivorsWon then
				local coins = ensureLeaderstats(player)
				coins.Value += GameConfig.Rewards.MonsterWinBonus
				result, coinsEarned = "MonsterWin", GameConfig.Rewards.MonsterWinBonus
			else
				result, coinsEarned = "MonsterLose", 0
			end
		else
			local coins = ensureLeaderstats(player)
			local earned = survivalTime[player] * GameConfig.Rewards.CoinsPerSecondSurvived
			if survivors[player] then
				earned += GameConfig.Rewards.FullRoundBonus
			end
			coins.Value += earned
			result, coinsEarned = (survivors[player] and "Survived" or "Caught"), earned
		end
		RoundResultRemote:FireClient(player, { result = result, coinsEarned = coinsEarned, survivalTime = survivalTime[player] })
		table.insert(summaryEntries, { name = player.Name, result = result, coinsEarned = coinsEarned })
	end

	if monsterNPC then
		monsterNPC:Destroy()
	end
	mapClone:Destroy()

	broadcastStatus({ phase = "RoundEnd", survivorsWon = survivorsWon })
	RoundSummaryRemote:FireAllClients({
		survivorsWon = survivorsWon,
		mapName = mapConfig.Name,
		monsterName = monsterConfig.Name,
		entries = summaryEntries,
	})

	-- Respawn everyone currently in the server back to the lobby, including players who
	-- joined mid-round and sat out as spectators.
	for _, player in ipairs(Players:GetPlayers()) do
		respawnToLobby(player)
	end

	task.wait(5)
end

while true do
	waitForPlayers()
	local started = lobbyCountdown()
	if started then
		local ok, err = pcall(runRound)
		if not ok then
			warn("Round error: " .. tostring(err))
			task.wait(3)
		end
	end
end
