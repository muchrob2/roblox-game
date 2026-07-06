-- ModuleScript. Lives alongside RoundManager.server.lua in ServerScriptService.Server (Rojo
-- syncs src/server flat, so this ends up as RoundManager's sibling, not its child).
local PathfindingService = game:GetService("PathfindingService")
local RunService = game:GetService("RunService")

local MonsterAI = {}
MonsterAI.__index = MonsterAI

function MonsterAI.new(monsterModel, config, catchRange)
	local self = setmetatable({}, MonsterAI)
	self.model = monsterModel
	self.humanoid = monsterModel:WaitForChild("Humanoid")
	self.root = monsterModel:WaitForChild("HumanoidRootPart")
	self.config = config
	self.catchRange = catchRange
	self.active = true
	self.onCatch = nil -- callback(player)
	self.waypoints = {}
	self.waypointIndex = 1
	self.repathTimer = 0
	self.lastTargetPos = nil
	return self
end

function MonsterAI:getNearestSurvivor(survivors)
	local nearest, nearestDist = nil, math.huge
	for player, alive in pairs(survivors) do
		if alive and player.Character then
			local hrp = player.Character:FindFirstChild("HumanoidRootPart")
			if hrp then
				local dist = (hrp.Position - self.root.Position).Magnitude
				if dist < nearestDist then
					nearest, nearestDist = player, dist
				end
			end
		end
	end
	return nearest, nearestDist
end

function MonsterAI:computePath(targetPosition)
	local path = PathfindingService:CreatePath({
		AgentRadius = 2,
		AgentHeight = 5,
		AgentCanJump = true,
		WaypointSpacing = 4,
	})

	local ok = pcall(function()
		path:ComputeAsync(self.root.Position, targetPosition)
	end)

	if ok and path.Status == Enum.PathStatus.Success then
		self.waypoints = path:GetWaypoints()
		self.waypointIndex = 2 -- index 1 is the monster's current position
	else
		self.waypoints = {}
	end
end

function MonsterAI:start(survivors)
	self.connection = RunService.Heartbeat:Connect(function(dt)
		if not self.active then
			return
		end

		local target, dist = self:getNearestSurvivor(survivors)
		if not target then
			return
		end

		if dist <= self.catchRange then
			if self.onCatch then
				self.onCatch(target)
			end
			return
		end

		local hrp = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
		if not hrp then
			return
		end

		self.repathTimer -= dt
		local movedFar = (not self.lastTargetPos) or (hrp.Position - self.lastTargetPos).Magnitude > 6
		if self.repathTimer <= 0 or movedFar then
			self.repathTimer = 0.75
			self.lastTargetPos = hrp.Position
			self:computePath(hrp.Position)
		end

		local waypoint = self.waypoints[self.waypointIndex]
		if waypoint then
			self.humanoid:MoveTo(waypoint.Position)
			if (self.root.Position - waypoint.Position).Magnitude < 3 then
				self.waypointIndex += 1
			end
			if waypoint.Action == Enum.PathWaypointAction.Jump then
				self.humanoid.Jump = true
			end
		else
			self.humanoid:MoveTo(hrp.Position)
		end
	end)
end

function MonsterAI:stop()
	self.active = false
	if self.connection then
		self.connection:Disconnect()
	end
end

return MonsterAI
