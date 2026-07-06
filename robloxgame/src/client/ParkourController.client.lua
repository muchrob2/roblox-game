-- LocalScript. Place in StarterPlayerScripts.
-- Sends movement intent to the server; the server is authoritative on whether any of it is
-- allowed (stamina, wall/obstacle checks, cooldowns all live in StaminaService).
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local remotesFolder = ReplicatedStorage:WaitForChild("Remotes")
local RequestSprintRemote = remotesFolder:WaitForChild("RequestSprint")
local RequestClimbRemote = remotesFolder:WaitForChild("RequestClimb")
local RequestVaultRemote = remotesFolder:WaitForChild("RequestVault")
local RequestSlideRemote = remotesFolder:WaitForChild("RequestSlide")

local SPRINT_KEY = Enum.KeyCode.LeftShift
local CLIMB_KEY = Enum.KeyCode.C -- not Space, so it doesn't fight with jump
local VAULT_KEY = Enum.KeyCode.Space -- also still jumps normally; server only vaults near a Vaultable part
local SLIDE_KEY = Enum.KeyCode.LeftControl

local sprinting = false
local climbing = false

local function setSprint(active)
	if sprinting == active then
		return
	end
	sprinting = active
	RequestSprintRemote:FireServer(active)
end

local function setClimb(active)
	if climbing == active then
		return
	end
	climbing = active
	RequestClimbRemote:FireServer(active)
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then
		return
	end
	if input.KeyCode == SPRINT_KEY then
		setSprint(true)
	elseif input.KeyCode == CLIMB_KEY then
		setClimb(true)
	elseif input.KeyCode == VAULT_KEY then
		RequestVaultRemote:FireServer()
	elseif input.KeyCode == SLIDE_KEY then
		RequestSlideRemote:FireServer()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == SPRINT_KEY then
		setSprint(false)
	elseif input.KeyCode == CLIMB_KEY then
		setClimb(false)
	end
end)

player.CharacterAdded:Connect(function()
	sprinting = false
	climbing = false
end)

-- Small camera dip while sliding, purely cosmetic (the server drives the actual movement).
local baseFov = camera.FieldOfView
player:GetAttributeChangedSignal("IsSliding"):Connect(function()
	local targetFov = player:GetAttribute("IsSliding") and (baseFov + 10) or baseFov
	TweenService:Create(camera, TweenInfo.new(0.2, Enum.EasingStyle.Sine), { FieldOfView = targetFov }):Play()
end)
