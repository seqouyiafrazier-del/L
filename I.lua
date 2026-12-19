-- PrepactedLatency | NFL Universe Football Lite
-- No GUI. No labels. Paste and run.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local claimEvent = ReplicatedStorage:FindFirstChild("BallClaimed")

local Config = {
    Enabled = true,
    PredictionTime = 5,
    ThrowSpeed = 600,
    Cooldown = 0.30,
    AutoGrab = true,
}

pcall(function()
    settings().Physics.PhysicsEnvironmentalThrottle =
        Enum.EnviromentalPhysicsThrottle.Disabled
end)

pcall(function()
    settings().Physics.AllowSleep = false
end)

pcall(function()
    if setsimulationradius then
        setsimulationradius(math.huge, math.huge)
    end
end)

pcall(function()
    settings().Rendering.QualityLevel = Enum.QualityLevel.Level05
end)

local CachedBall = nil
local CacheTick = 0
local LastWideScan = 0
local LastTrigger = 0
local LastBallSpeed = 0

local scanFolders = {
    "Football", "Footballs", "Balls", "Ball", "DroppedItems",
    "GameItems", "Items", "Field", "Pitch", "Game",
    "Assets", "Misc"
}

local function GetCharacter()
    return player.Character
end

local function GetHRP()
    local char = GetCharacter()
    return char and char:FindFirstChild("HumanoidRootPart")
end

local function TrySetNetworkOwner(ball)
    pcall(function()
        if sethiddenproperty then
            sethiddenproperty(ball, "NetworkOwnershipRule", Enum.NetworkOwnership.Manual)
        end
    end)

    pcall(function()
        if ball.SetNetworkOwner then
            ball:SetNetworkOwner(player)
        end
    end)
end

local function IsBall(part)
    if not part or not part:IsA("BasePart") or part.Anchored then
        return false
    end

    local name = part.Name:lower()
    local parentName = part.Parent and part.Parent.Name:lower() or ""

    if name == "ball"
    or name:find("football", 1, true)
    or name:find("pigskin", 1, true)
    or name:find("throwball", 1, true)
    or parentName == "ball"
    or parentName == "football"
    or parentName == "pigskin" then
        return true
    end

    if part.Shape == Enum.PartType.Ball and part.Size.Magnitude < 8 then
        return true
    end

    if part:IsA("MeshPart") and part.Size.Magnitude < 8 then
        if name:find("foot", 1, true)
        or name:find("ball", 1, true)
        or name:find("pig", 1, true) then
            return true
        end
    end

    return false
end

local function validateBall(ball)
    return ball and ball.Parent and IsBall(ball)
end

local function FindBall()
    if validateBall(CachedBall) and tick() - CacheTick < 0.25 then
        return CachedBall
    end

    CachedBall = nil

    for _, folderName in ipairs(scanFolders) do
        local folder = workspace:FindFirstChild(folderName)
        if folder then
            for _, part in ipairs(folder:GetDescendants()) do
                if IsBall(part) then
                    CachedBall = part
                    CacheTick = tick()
                    return part
                end
            end
        end
    end

    if tick() - LastWideScan > 2 then
        LastWideScan = tick()
        for _, part in ipairs(workspace:GetDescendants()) do
            if IsBall(part) then
                CachedBall = part
                CacheTick = tick()
                return part
            end
        end
    end

    return nil
end

local function Touch(ball)
    if not firetouchinterest then
        return
    end

    local char = GetCharacter()
    if not char then
        return
    end

    for _, part in ipairs(char:GetChildren()) do
        if part:IsA("BasePart") then
            firetouchinterest(part, ball, 0)
            firetouchinterest(part, ball, 1)
        end
    end
end

local function GrabBall(ball)
    local hrp = GetHRP()
    if not hrp then
        return
    end

    TrySetNetworkOwner(ball)

    pcall(function()
        ball.AssemblyLinearVelocity = Vector3.zero
        ball.AssemblyAngularVelocity = Vector3.zero
        ball.Velocity = Vector3.zero
        ball.CFrame = hrp.CFrame * CFrame.new(0, 0, -2)
    end)

    if Config.AutoGrab then
        Touch(ball)
    end

    if claimEvent then
        pcall(function()
            claimEvent:FireServer()
        end)
    end
end

local function Process()
    if not Config.Enabled then
        return
    end

    local ball = FindBall()
    if not ball or not ball.Parent then
        return
    end

    local velocity = Vector3.zero
    pcall(function()
        velocity = ball.AssemblyLinearVelocity or ball.Velocity or Vector3.zero
    end)

    local speed = velocity.Magnitude
    local justThrown = LastBallSpeed < 15 and speed > Config.ThrowSpeed
    LastBallSpeed = speed

    if not justThrown then
        return
    end

    if tick() - LastTrigger < Config.Cooldown then
        return
    end

    LastTrigger = tick()

    local t = Config.PredictionTime
    local gravity = workspace.Gravity
    local predicted =
        ball.Position
        + velocity * t
        + Vector3.new(0, -0.5 * gravity * t * t, 0)

    local hrp = GetHRP()
    if hrp and predicted.Y < hrp.Position.Y - 5 then
        predicted = Vector3.new(predicted.X, hrp.Position.Y, predicted.Z)
    end

    if (predicted - ball.Position).Magnitude > 120 then
        predicted = ball.Position + velocity.Unit * math.clamp(velocity.Magnitude * t, 0, 120)
    end

    TrySetNetworkOwner(ball)

    pcall(function()
        ball.CFrame = CFrame.new(predicted)
        ball.AssemblyLinearVelocity = velocity * 0.15
        ball.Velocity = velocity * 0.15
    end)

    task.wait(0.03)
    GrabBall(ball)
end

local accumulator = 0
local ownerTimer = 0

RunService.Heartbeat:Connect(function(dt)
    accumulator = accumulator + dt
    ownerTimer = ownerTimer + dt

    if ownerTimer >= 0.12 then
        ownerTimer = 0
        local ball = FindBall()
        if ball and ball.Parent then
            TrySetNetworkOwner(ball)
        end
    end

    if accumulator < 0.1 then
        return
    end

    accumulator = 0
    pcall(Process)
end)

print("[PrepactedLatency] Lite mode enabled")local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
local humanoid = character:WaitForChild("Humanoid")
local root = character:WaitForChild("HumanoidRootPart")

local enabled = false
local pullStrength = 1.6
local stickiness = 3.3

----------------------------------------------------
-- SETTINGS
----------------------------------------------------

-- lower = smoother/slower turning
local rotationSmoothness = 0.08

-- keeps jump movement smoother
local airControlSmoothing = 0.16

----------------------------------------------------
-- GUI
----------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.ResetOnSpawn = false
gui.Parent = game.CoreGui

local frame = Instance.new("Frame")
frame.Size = UDim2.new(0,230,0,150)
frame.Position = UDim2.new(0.05,0,0.4,0)
frame.BackgroundColor3 = Color3.fromRGB(25,25,25)
frame.Parent = gui

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1,0,0,30)
status.BackgroundTransparency = 1
status.TextColor3 = Color3.new(1,1,1)
status.Text = "Sticky Head: OFF"
status.Parent = frame

local pullLabel = Instance.new("TextLabel")
pullLabel.Size = UDim2.new(1,0,0,20)
pullLabel.Position = UDim2.new(0,0,0.3,0)
pullLabel.BackgroundTransparency = 1
pullLabel.TextColor3 = Color3.new(1,1,1)
pullLabel.Text = "Pull Strength: 2.0"
pullLabel.Parent = frame

local pullButton = Instance.new("TextButton")
pullButton.Size = UDim2.new(0.8,0,0,25)
pullButton.Position = UDim2.new(0.1,0,0.45,0)
pullButton.Text = "Adjust Pull"
pullButton.Parent = frame

local stickyLabel = Instance.new("TextLabel")
stickyLabel.Size = UDim2.new(1,0,0,20)
stickyLabel.Position = UDim2.new(0,0,0.65,0)
stickyLabel.BackgroundTransparency = 1
stickyLabel.TextColor3 = Color3.new(1,1,1)
stickyLabel.Text = "Stickiness: 2.0"
stickyLabel.Parent = frame

local stickyButton = Instance.new("TextButton")
stickyButton.Size = UDim2.new(0.8,0,0,25)
stickyButton.Position = UDim2.new(0.1,0,0.8,0)
stickyButton.Text = "Adjust Stickiness"
stickyButton.Parent = frame

----------------------------------------------------
-- Slider Logic
----------------------------------------------------

pullButton.MouseButton1Click:Connect(function()
	pullStrength += 0.1
	pullStrength = math.floor(pullStrength * 10 + 0.5) / 10

	if pullStrength > 4.1 then
		pullStrength = 1.0
	end

	pullLabel.Text = "Pull Strength: "..string.format("%.1f",pullStrength)
end)

stickyButton.MouseButton1Click:Connect(function()
	stickiness += 0.1
	stickiness = math.floor(stickiness * 10 + 0.5) / 10

	if stickiness > 4.1 then
		stickiness = 1.0
	end

	stickyLabel.Text = "Stickiness: "..string.format("%.1f",stickiness)
end)

----------------------------------------------------
-- Controls
----------------------------------------------------

UserInputService.InputBegan:Connect(function(input,gpe)
	if gpe then return end

	if input.KeyCode == Enum.KeyCode.ButtonR1 then
		enabled = not enabled
		status.Text = enabled and "Sticky Head: ON" or "Sticky Head: OFF"
	end

	if input.KeyCode == Enum.KeyCode.DPadRight then
		frame.Visible = not frame.Visible
	end
end)

----------------------------------------------------
-- Closest player
----------------------------------------------------

local function closestPlayer()
	local nearest
	local dist = 35

	for _,p in pairs(Players:GetPlayers()) do
		if p ~= player and p.Character then
			local hrp = p.Character:FindFirstChild("HumanoidRootPart")
			local hum = p.Character:FindFirstChild("Humanoid")

			if hrp and hum and hum.Health > 0 then
				local d = (hrp.Position - root.Position).Magnitude

				if d < dist then
					dist = d
					nearest = p
				end
			end
		end
	end

	return nearest
end

----------------------------------------------------
-- MAIN
----------------------------------------------------

RunService.RenderStepped:Connect(function(dt)
	if not enabled then return end

	local target = closestPlayer()
	if not target or not target.Character then return end

	local head = target.Character:FindFirstChild("Head")
	if not head then return end

	if humanoid.FloorMaterial == Enum.Material.Air then

		local headPos = head.Position + Vector3.new(0,1.6,0)
		local offset = headPos - root.Position
		local dist = offset.Magnitude
		local vel = root.AssemblyLinearVelocity

		----------------------------------------------------
		-- SMOOTHER ROTATION
		----------------------------------------------------

		local flatTarget = Vector3.new(
			headPos.X,
			root.Position.Y,
			headPos.Z
		)

		local targetCF = CFrame.lookAt(root.Position, flatTarget)

		-- smooth turning instead of instant snapping
		local alpha = math.clamp(rotationSmoothness * 60 * dt, 0, 1)

		root.CFrame = root.CFrame:Lerp(targetCF, alpha)

		----------------------------------------------------
		-- SMOOTH AIR PULL
		----------------------------------------------------

		if dist > 2.5 then
			local multiplier = pullStrength * 18
			local desired = offset.Unit * multiplier

			local targetVelocity = Vector3.new(
				desired.X,
				vel.Y,
				desired.Z
			)

			root.AssemblyLinearVelocity =
				vel:Lerp(targetVelocity, airControlSmoothing)
		end

		----------------------------------------------------
		-- STICKINESS
		----------------------------------------------------

		if dist <= 3 then
			local centerDir = (headPos - root.Position)

			local horizontal = Vector3.new(
				centerDir.X,
				0,
				centerDir.Z
			)

			if horizontal.Magnitude > 0 then

				local added =
					horizontal.Unit * (stickiness * 5)

				root.AssemblyLinearVelocity =
					root.AssemblyLinearVelocity:Lerp(
						root.AssemblyLinearVelocity + added,
						0.12
					)
			end
		end

		----------------------------------------------------
		-- BOOST MODE
		----------------------------------------------------

		if dist <= 2 then
			local boostOffset = headPos - root.Position

			local boostVel = Vector3.new(
				boostOffset.X * (stickiness * 5),
				root.AssemblyLinearVelocity.Y,
				boostOffset.Z * (stickiness * 5)
			)

			root.AssemblyLinearVelocity =
				root.AssemblyLinearVelocity:Lerp(
					boostVel,
					0.18
				)
		end

		----------------------------------------------------
		-- HEAD LOCK
		----------------------------------------------------

		if dist <= 1.2 then
			local lock = headPos - root.Position

			local lockVel = Vector3.new(
				lock.X * (stickiness * 6),
				root.AssemblyLinearVelocity.Y,
				lock.Z * (stickiness * 6)
			)

			root.AssemblyLinearVelocity =
				root.AssemblyLinearVelocity:Lerp(
					lockVel,
					0.15
				)
		end
	end
end)
