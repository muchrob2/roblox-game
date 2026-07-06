-- Script. Place in ServerScriptService.
-- Authoritative stamina + parkour handling. Trusts nothing from the client except "I want to
-- start/stop sprinting/climbing" or "try a vault/slide now" -- everything else (wall checks,
-- cooldowns, stamina cost) is validated here.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")

local GameConfig = require(ReplicatedStorage:WaitForChild("GameConfig"))

local remotesFolder = ReplicatedStorage:WaitForChild("Remotes")
local RequestSprintRemote = remotesFolder:WaitForChild("RequestSprint")
local RequestClimbRemote = remotesFolder:WaitForChild("RequestClimb")
local RequestVaultRemote = remotesFolder:WaitForChild("RequestVault")
local RequestSlideRemote = remotesFolder:WaitForChild("RequestSlide")

-- [player] = {sprinting, climbing, sliding, lastUseClock, slideUntil, slideCooldownUntil,
--             vaultCooldownUntil, baseHipHeight}
local state = {}
local climbVelocities = {} -- [player] = LinearVelocity

local function getState(player)
	local s = state[player]
	if not s then
		s = {
			sprinting = false,
			climbing = false,
			sliding = false,
			lastUseClock = os.clock(),
			slideUntil = 0,
			slideCooldownUntil = 0,
			vaultCooldownUntil = 0,
		}
		state[player] = s
	end
	return s
end

Players.PlayerAdded:Connect(function(player)
	getState(player)
	if player:GetAttribute("Stamina") == nil then
		player:SetAttribute("Stamina", GameConfig.Stamina.Max)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	state[player] = nil
	local vel = climbVelocities[player]
	if vel then
		vel:Destroy()
		climbVelocities[player] = nil
	end
end)

local function newRaycastParams(character)
	local raycastParams = RaycastParams.new()
	raycastParams.FilterDescendantsInstances = { character }
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	return raycastParams
end

local function isNearClimbableWall(character)
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return false
	end
	local direction = hrp.CFrame.LookVector * GameConfig.Movement.ClimbCheckDistance
	local result = Workspace:Raycast(hrp.Position, direction, newRaycastParams(character))
	return result ~= nil and CollectionService:HasTag(result.Instance, "Climbable")
end

-- Returns the ledge position to mantle onto, or nil if the climbable wall keeps going up
-- (i.e. there's nothing to mantle onto yet).
local function findMantleSurface(character)
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return nil
	end
	local raycastParams = newRaycastParams(character)

	local forwardOrigin = hrp.Position + Vector3.new(0, GameConfig.Parkour.MantleForwardHeight, 0)
	local forwardResult =
		Workspace:Raycast(forwardOrigin, hrp.CFrame.LookVector * GameConfig.Movement.ClimbCheckDistance, raycastParams)
	if forwardResult and CollectionService:HasTag(forwardResult.Instance, "Climbable") then
		return nil
	end

	local downOrigin = hrp.Position
		+ hrp.CFrame.LookVector * GameConfig.Parkour.MantleForwardReach
		+ Vector3.new(0, GameConfig.Parkour.MantleUpReach, 0)
	local downResult = Workspace:Raycast(downOrigin, Vector3.new(0, -(GameConfig.Parkour.MantleUpReach + 1), 0), raycastParams)
	if downResult then
		return downResult.Position
	end
	return nil
end

local function findVaultTarget(character)
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return nil
	end
	local direction = hrp.CFrame.LookVector * GameConfig.Parkour.VaultCheckDistance
	local result = Workspace:Raycast(hrp.Position, direction, newRaycastParams(character))
	if result and CollectionService:HasTag(result.Instance, "Vaultable") then
		return result
	end
	return nil
end

-- Anchors the root part and tweens it through an arc so the character clears an obstacle
-- without fighting normal humanoid physics, then releases control back to the humanoid.
local function tweenOverObstacle(hrp, humanoid, overCFrame, landCFrame)
	humanoid.PlatformStand = true
	local wasAnchored = hrp.Anchored
	hrp.Anchored = true

	local up = TweenService:Create(hrp, TweenInfo.new(0.15, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { CFrame = overCFrame })
	up:Play()
	up.Completed:Wait()

	local down = TweenService:Create(hrp, TweenInfo.new(0.2, Enum.EasingStyle.Sine, Enum.EasingDirection.In), { CFrame = landCFrame })
	down:Play()
	down.Completed:Wait()

	hrp.Anchored = wasAnchored
	humanoid.PlatformStand = false
end

local function performMantle(character, surfacePosition)
	local hrp = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not hrp or not humanoid then
		return
	end
	local lookVector = hrp.CFrame.LookVector
	local standPosition = surfacePosition + Vector3.new(0, 3, 0)
	local landCFrame = CFrame.new(standPosition, standPosition + lookVector)
	tweenOverObstacle(hrp, humanoid, hrp.CFrame + Vector3.new(0, 2, 0), landCFrame)
end

local function performVault(player)
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not hrp or not humanoid then
		return
	end

	local s = getState(player)
	local now = os.clock()
	if s.climbing or s.sliding or s.vaultCooldownUntil > now then
		return
	end

	local stamina = player:GetAttribute("Stamina") or 0
	if stamina < GameConfig.Parkour.VaultCost then
		return
	end

	if not findVaultTarget(character) then
		return
	end

	s.vaultCooldownUntil = now + GameConfig.Parkour.VaultCooldown
	player:SetAttribute("Stamina", stamina - GameConfig.Parkour.VaultCost)

	local lookVector = hrp.CFrame.LookVector
	local overCFrame = hrp.CFrame + lookVector * (GameConfig.Parkour.VaultForwardOffset * 0.4) + Vector3.new(0, GameConfig.Parkour.VaultUpOffset, 0)
	local landCFrame = hrp.CFrame + lookVector * GameConfig.Parkour.VaultForwardOffset

	task.spawn(tweenOverObstacle, hrp, humanoid, overCFrame, landCFrame)
end

local function performSlide(player)
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not hrp or not humanoid then
		return
	end

	local s = getState(player)
	local now = os.clock()
	if s.climbing or s.sliding or s.slideCooldownUntil > now then
		return
	end

	local stamina = player:GetAttribute("Stamina") or 0
	if stamina < GameConfig.Parkour.SlideCost then
		return
	end

	player:SetAttribute("Stamina", stamina - GameConfig.Parkour.SlideCost)
	s.sliding = true
	s.slideUntil = now + GameConfig.Parkour.SlideDuration
	s.slideCooldownUntil = now + GameConfig.Parkour.SlideCooldown
	s.lastUseClock = now
	s.baseHipHeight = humanoid.HipHeight
	humanoid.HipHeight = math.max(0, humanoid.HipHeight - GameConfig.Parkour.SlideHipHeightDrop)
	player:SetAttribute("IsSliding", true)
end

RequestSprintRemote.OnServerEvent:Connect(function(player, wantsSprint)
	local s = getState(player)
	local stamina = player:GetAttribute("Stamina") or 0
	if wantsSprint and not s.climbing and not s.sliding and stamina > 0 then
		s.sprinting = true
	else
		s.sprinting = false
	end
	player:SetAttribute("IsSprinting", s.sprinting)
end)

RequestClimbRemote.OnServerEvent:Connect(function(player, wantsClimb)
	local s = getState(player)
	local stamina = player:GetAttribute("Stamina") or 0
	local character = player.Character
	if wantsClimb and not s.sprinting and not s.sliding and stamina > 0 and isNearClimbableWall(character) then
		s.climbing = true
	else
		s.climbing = false
	end
	player:SetAttribute("IsClimbing", s.climbing)
end)

RequestVaultRemote.OnServerEvent:Connect(performVault)
RequestSlideRemote.OnServerEvent:Connect(performSlide)

RunService.Heartbeat:Connect(function(dt)
	for _, player in ipairs(Players:GetPlayers()) do
		local s = getState(player)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local hrp = character and character:FindFirstChild("HumanoidRootPart")
		local stamina = player:GetAttribute("Stamina") or GameConfig.Stamina.Max
		local now = os.clock()

		if s.sliding and now >= s.slideUntil then
			s.sliding = false
			player:SetAttribute("IsSliding", false)
			if humanoid and s.baseHipHeight then
				humanoid.HipHeight = s.baseHipHeight
			end
		end

		-- Re-validate every frame: wall might be gone, stamina might have run out.
		if s.climbing and (stamina <= 0 or not isNearClimbableWall(character)) then
			s.climbing = false
			player:SetAttribute("IsClimbing", false)
		end
		if s.sprinting and stamina <= 0 then
			s.sprinting = false
			player:SetAttribute("IsSprinting", false)
		end

		-- Auto-mantle: once the top of a climbable wall is reached, stand up onto the ledge.
		if s.climbing and character then
			local mantleSurface = findMantleSurface(character)
			if mantleSurface then
				s.climbing = false
				player:SetAttribute("IsClimbing", false)
				local vel = climbVelocities[player]
				if vel then
					vel:Destroy()
					climbVelocities[player] = nil
				end
				task.spawn(performMantle, character, mantleSurface)
			end
		end

		if s.sprinting or s.climbing then
			local drainRate = s.climbing and GameConfig.Stamina.ClimbDrainPerSecond
				or GameConfig.Stamina.SprintDrainPerSecond
			stamina = math.max(0, stamina - drainRate * dt)
			s.lastUseClock = now
		elseif now - s.lastUseClock >= GameConfig.Stamina.RegenDelayAfterUse then
			stamina = math.min(GameConfig.Stamina.Max, stamina + GameConfig.Stamina.RegenPerSecond * dt)
		end
		player:SetAttribute("Stamina", stamina)

		if humanoid then
			if s.sliding then
				humanoid.WalkSpeed = GameConfig.Parkour.SlideSpeed
			elseif s.sprinting then
				humanoid.WalkSpeed = GameConfig.Movement.SprintWalkSpeed
			elseif s.climbing then
				humanoid.WalkSpeed = 0
			else
				humanoid.WalkSpeed = GameConfig.Movement.BaseWalkSpeed
			end
		end

		if hrp then
			if s.climbing then
				local vel = climbVelocities[player]
				if not vel then
					local attachment = hrp:FindFirstChild("ClimbAttachment")
					if not attachment then
						attachment = Instance.new("Attachment")
						attachment.Name = "ClimbAttachment"
						attachment.Parent = hrp
					end
					vel = Instance.new("LinearVelocity")
					vel.Name = "ClimbVelocity"
					vel.Attachment0 = attachment
					vel.MaxForce = math.huge
					vel.VectorVelocity = Vector3.new(0, GameConfig.Movement.ClimbSpeed, 0)
					vel.RelativeTo = Enum.ActuatorRelativeTo.World
					vel.Parent = hrp
					climbVelocities[player] = vel
				end
			else
				local vel = climbVelocities[player]
				if vel then
					vel:Destroy()
					climbVelocities[player] = nil
				end
			end
		end
	end
end)
