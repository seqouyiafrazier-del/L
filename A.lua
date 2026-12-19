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

print("[PrepactedLatency] Lite mode enabled")
