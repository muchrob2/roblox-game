-- LocalScript. Place in StarterPlayerScripts.
-- Builds the round-status label and stamina bar entirely in code, so nothing needs to be
-- hand-built in StarterGui.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local remotesFolder = ReplicatedStorage:WaitForChild("Remotes")
local RoundStatusRemote = remotesFolder:WaitForChild("RoundStatus")
local RoundResultRemote = remotesFolder:WaitForChild("RoundResult")
local RoundSummaryRemote = remotesFolder:WaitForChild("RoundSummary")

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "GameHUD"
screenGui.ResetOnSpawn = false
screenGui.Parent = playerGui

local statusLabel = Instance.new("TextLabel")
statusLabel.Name = "StatusLabel"
statusLabel.Size = UDim2.new(0, 500, 0, 40)
statusLabel.Position = UDim2.new(0.5, -250, 0, 20)
statusLabel.BackgroundTransparency = 0.4
statusLabel.BackgroundColor3 = Color3.new(0, 0, 0)
statusLabel.TextColor3 = Color3.new(1, 1, 1)
statusLabel.Font = Enum.Font.GothamBold
statusLabel.TextScaled = true
statusLabel.Text = ""
statusLabel.Parent = screenGui

local staminaBg = Instance.new("Frame")
staminaBg.Name = "StaminaBarBackground"
staminaBg.Size = UDim2.new(0, 220, 0, 22)
staminaBg.Position = UDim2.new(0.5, -110, 1, -60)
staminaBg.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
staminaBg.BorderSizePixel = 0
staminaBg.Parent = screenGui

local staminaCorner = Instance.new("UICorner")
staminaCorner.CornerRadius = UDim.new(0, 6)
staminaCorner.Parent = staminaBg

local staminaFill = Instance.new("Frame")
staminaFill.Name = "StaminaBarFill"
staminaFill.Size = UDim2.new(1, 0, 1, 0)
staminaFill.BackgroundColor3 = Color3.fromRGB(80, 200, 120)
staminaFill.BorderSizePixel = 0
staminaFill.Parent = staminaBg

local fillCorner = Instance.new("UICorner")
fillCorner.CornerRadius = UDim.new(0, 6)
fillCorner.Parent = staminaFill

local staminaLabel = Instance.new("TextLabel")
staminaLabel.BackgroundTransparency = 1
staminaLabel.Size = UDim2.new(1, 0, 1, 0)
staminaLabel.TextColor3 = Color3.new(1, 1, 1)
staminaLabel.Font = Enum.Font.GothamBold
staminaLabel.TextScaled = true
staminaLabel.Text = "Stamina"
staminaLabel.Parent = staminaBg

local function updateStaminaBar()
	local stamina = player:GetAttribute("Stamina") or 100
	local ratio = math.clamp(stamina / 100, 0, 1)
	staminaFill.Size = UDim2.new(ratio, 0, 1, 0)
	if ratio > 0.5 then
		staminaFill.BackgroundColor3 = Color3.fromRGB(80, 200, 120)
	elseif ratio > 0.2 then
		staminaFill.BackgroundColor3 = Color3.fromRGB(230, 190, 60)
	else
		staminaFill.BackgroundColor3 = Color3.fromRGB(220, 70, 70)
	end
end

player:GetAttributeChangedSignal("Stamina"):Connect(updateStaminaBar)
updateStaminaBar()

RoundStatusRemote.OnClientEvent:Connect(function(data)
	if data.phase == "WaitingForPlayers" then
		statusLabel.Text = string.format("Waiting for players (%d/%d)", data.current, data.needed)
	elseif data.phase == "Lobby" then
		statusLabel.Text = string.format("Next round starts in %d...", data.timeLeft)
	elseif data.phase == "InRound" then
		statusLabel.Text = string.format(
			"%s | %s hunting | %ds left | %d survivors",
			data.mapName,
			data.monsterName,
			data.timeLeft,
			data.survivorsRemaining
		)
	elseif data.phase == "RoundEnd" then
		statusLabel.Text = data.survivorsWon and "Survivors won the round!" or "The monster won the round!"
	end
end)

RoundResultRemote.OnClientEvent:Connect(function(data)
	if data.result == "Caught" then
		statusLabel.Text = "You were caught!"
	elseif data.result == "Survived" then
		statusLabel.Text = string.format("You survived! +%d coins", data.coinsEarned or 0)
	elseif data.result == "MonsterWin" then
		statusLabel.Text = string.format("You caught everyone! +%d coins", data.coinsEarned or 0)
	elseif data.result == "MonsterLose" then
		statusLabel.Text = "The survivors escaped you!"
	end
end)

-- Round-end results panel: lists every participant's outcome and coins earned.
local summaryFrame = Instance.new("Frame")
summaryFrame.Name = "RoundSummary"
summaryFrame.Size = UDim2.new(0, 320, 0, 260)
summaryFrame.Position = UDim2.new(1, -340, 0.5, -130)
summaryFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
summaryFrame.BackgroundTransparency = 0.2
summaryFrame.Visible = false
summaryFrame.Parent = screenGui

local summaryCorner = Instance.new("UICorner")
summaryCorner.CornerRadius = UDim.new(0, 8)
summaryCorner.Parent = summaryFrame

local summaryTitle = Instance.new("TextLabel")
summaryTitle.Name = "Title"
summaryTitle.Size = UDim2.new(1, 0, 0, 30)
summaryTitle.BackgroundTransparency = 1
summaryTitle.Font = Enum.Font.GothamBold
summaryTitle.TextScaled = true
summaryTitle.TextColor3 = Color3.new(1, 1, 1)
summaryTitle.Text = "Round Results"
summaryTitle.Parent = summaryFrame

local summaryContainer = Instance.new("Frame")
summaryContainer.Name = "Entries"
summaryContainer.Size = UDim2.new(1, -10, 1, -40)
summaryContainer.Position = UDim2.new(0, 5, 0, 35)
summaryContainer.BackgroundTransparency = 1
summaryContainer.Parent = summaryFrame

local summaryListLayout = Instance.new("UIListLayout")
summaryListLayout.Padding = UDim.new(0, 2)
summaryListLayout.SortOrder = Enum.SortOrder.LayoutOrder
summaryListLayout.Parent = summaryContainer

local summaryHideDelay

RoundSummaryRemote.OnClientEvent:Connect(function(data)
	for _, child in ipairs(summaryContainer:GetChildren()) do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end

	for i, entry in ipairs(data.entries) do
		local label = Instance.new("TextLabel")
		label.Name = entry.name
		label.LayoutOrder = i
		label.Size = UDim2.new(1, 0, 0, 20)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.Gotham
		label.TextScaled = true
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextColor3 = Color3.new(1, 1, 1)
		label.Text = string.format("%s - %s (+%d)", entry.name, entry.result, entry.coinsEarned or 0)
		label.Parent = summaryContainer
	end

	summaryFrame.Visible = true
	if summaryHideDelay then
		task.cancel(summaryHideDelay)
	end
	summaryHideDelay = task.delay(6, function()
		summaryFrame.Visible = false
	end)
end)
