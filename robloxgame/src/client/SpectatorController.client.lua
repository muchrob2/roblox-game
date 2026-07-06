-- LocalScript. Place in StarterPlayerScripts.
-- When the server marks this player as "Spectating" (caught, or waiting out an in-progress
-- round after joining mid-game), takes the camera into a scriptable cycling view of the
-- remaining survivors instead of leaving it locked on a hidden, frozen character.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local renderConnection
local targets = {}
local targetIndex = 1

local function getAliveTargets()
	local list = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= player and not plr:GetAttribute("Spectating") and plr.Character then
			if plr.Character:FindFirstChild("HumanoidRootPart") then
				table.insert(list, plr)
			end
		end
	end
	return list
end

local function cycleTarget()
	targets = getAliveTargets()
	if #targets == 0 then
		return
	end
	targetIndex = (targetIndex % #targets) + 1
end

local function startSpectating()
	camera.CameraType = Enum.CameraType.Scriptable
	targets = getAliveTargets()
	targetIndex = 1

	renderConnection = RunService.RenderStepped:Connect(function()
		if #targets == 0 or not targets[targetIndex] or not targets[targetIndex].Character then
			targets = getAliveTargets()
			targetIndex = 1
		end
		local target = targets[targetIndex]
		local hrp = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
		if hrp then
			local offset = Vector3.new(0, 6, 12)
			camera.CFrame = CFrame.new(hrp.Position + offset, hrp.Position)
		end
	end)
end

local function stopSpectating()
	if renderConnection then
		renderConnection:Disconnect()
		renderConnection = nil
	end
	camera.CameraType = Enum.CameraType.Custom
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or not player:GetAttribute("Spectating") then
		return
	end
	if input.KeyCode == Enum.KeyCode.Tab or input.KeyCode == Enum.KeyCode.E then
		cycleTarget()
	end
end)

player:GetAttributeChangedSignal("Spectating"):Connect(function()
	if player:GetAttribute("Spectating") then
		startSpectating()
	else
		stopSpectating()
	end
end)

if player:GetAttribute("Spectating") then
	startSpectating()
end
