-- JustX Library 5.0.0 — Preview 3D Models Test
-- Loads a fresh JustLib window and populates Preview with procedural 3D models.
-- One asset is a Motor6D rig with a looping walk / idle animation.
-- Execute this file in your Roblox executor.

local env = (getgenv and getgenv()) or _G

if env.JustXPreviewModelsTest and env.JustXPreviewModelsTest.Destroy then
    pcall(env.JustXPreviewModelsTest.Destroy)
end

local SOURCE_URL = "https://raw.githubusercontent.com/JustUser-ALT/JustXLibrary/main/JustLib.lua"

local function loadLibrary()
    local ok, source = pcall(function()
        return game:HttpGet(SOURCE_URL)
    end)
    if not ok or type(source) ~= "string" or source == "" then
        error("Could not download JustLib.lua: " .. tostring(source))
    end

    local compiler = loadstring or load
    if type(compiler) ~= "function" then
        error("loadstring is not available in this executor")
    end

    local chunk, compileError = compiler(source)
    if type(chunk) ~= "function" then
        error("Could not compile JustLib.lua: " .. tostring(compileError))
    end

    local library = chunk()
    if type(library) ~= "table" or type(library.Window) ~= "function" then
        error("JustLib.lua did not return a valid library instance")
    end
    return library
end

local function makePart(model, name, size, cf, color, material, shape)
    local p = Instance.new("Part")
    p.Name = name
    p.Size = size
    p.CFrame = cf
    p.Color = color
    p.Material = material or Enum.Material.SmoothPlastic
    p.Shape = shape or Enum.PartType.Block
    p.TopSurface = Enum.SurfaceType.Smooth
    p.BottomSurface = Enum.SurfaceType.Smooth
    p.Anchored = true
    p.CanCollide = false
    p.Parent = model
    return p
end

local function buildRobot(model)
    local blue = Color3.fromRGB(65, 145, 245)
    local dark = Color3.fromRGB(35, 43, 62)
    local silver = Color3.fromRGB(190, 205, 225)
    makePart(model, "Core", Vector3.new(2.2, 2.2, 1.2), CFrame.new(0, 1.7, 0), blue)
    makePart(model, "Head", Vector3.new(1.45, 1.25, 1.25), CFrame.new(0, 3.45, 0), silver)
    makePart(model, "Visor", Vector3.new(1.05, 0.28, 0.12), CFrame.new(0, 3.5, -0.64), dark, Enum.Material.Neon)
    makePart(model, "LeftArm", Vector3.new(0.55, 1.8, 0.65), CFrame.new(-1.45, 1.75, 0), silver)
    makePart(model, "RightArm", Vector3.new(0.55, 1.8, 0.65), CFrame.new(1.45, 1.75, 0), silver)
    makePart(model, "LeftLeg", Vector3.new(0.7, 1.2, 0.75), CFrame.new(-0.55, 0.1, 0), dark)
    makePart(model, "RightLeg", Vector3.new(0.7, 1.2, 0.75), CFrame.new(0.55, 0.1, 0), dark)
    makePart(model, "Antenna", Vector3.new(0.12, 0.55, 0.12), CFrame.new(0, 4.35, 0), blue, Enum.Material.Neon)
end

local function buildTree(model)
    makePart(model, "Trunk", Vector3.new(0.8, 3.2, 0.8), CFrame.new(0, 1.6, 0), Color3.fromRGB(116, 76, 48), Enum.Material.Wood)
    makePart(model, "CanopyLower", Vector3.new(3.8, 2.8, 3.8), CFrame.new(0, 3.9, 0), Color3.fromRGB(55, 155, 94), Enum.Material.Grass, Enum.PartType.Ball)
    makePart(model, "CanopyUpper", Vector3.new(2.8, 2.6, 2.8), CFrame.new(0, 5.45, 0), Color3.fromRGB(75, 185, 112), Enum.Material.Grass, Enum.PartType.Ball)
    makePart(model, "FruitA", Vector3.new(0.35, 0.35, 0.35), CFrame.new(-0.85, 4.3, -1.05), Color3.fromRGB(255, 190, 65), Enum.Material.Neon, Enum.PartType.Ball)
    makePart(model, "FruitB", Vector3.new(0.35, 0.35, 0.35), CFrame.new(0.95, 4.8, 0.7), Color3.fromRGB(255, 190, 65), Enum.Material.Neon, Enum.PartType.Ball)
end

local function buildDrone(model)
    local body = Color3.fromRGB(65, 75, 100)
    local glow = Color3.fromRGB(75, 220, 255)
    makePart(model, "Body", Vector3.new(2.2, 0.65, 2.2), CFrame.new(0, 1.8, 0), body, Enum.Material.Metal)
    makePart(model, "Cockpit", Vector3.new(1.15, 0.5, 1.15), CFrame.new(0, 2.3, 0), glow, Enum.Material.Glass, Enum.PartType.Ball)
    for _, x in ipairs({-1.65, 1.65}) do
        for _, z in ipairs({-1.25, 1.25}) do
            makePart(model, "Arm", Vector3.new(1.2, 0.16, 0.16), CFrame.new(x * 0.52, 1.7, z * 0.52) * CFrame.Angles(0, math.atan2(z, x), 0), body, Enum.Material.Metal)
            makePart(model, "Rotor", Vector3.new(0.95, 0.08, 0.95), CFrame.new(x, 1.82, z), glow, Enum.Material.Neon, Enum.PartType.Cylinder)
        end
    end
    makePart(model, "Camera", Vector3.new(0.45, 0.35, 0.45), CFrame.new(0, 1.35, -0.95), glow, Enum.Material.Neon, Enum.PartType.Ball)
end

local function motor(parent, name, p0, p1, c0, c1)
    local m = Instance.new("Motor6D")
    m.Name = name
    m.Part0 = p0
    m.Part1 = p1
    m.C0 = c0
    m.C1 = c1
    m.Parent = p0
    return m
end

local function buildAnimatedRig(model)
    local skin = Color3.fromRGB(235, 184, 145)
    local shirt = Color3.fromRGB(105, 115, 245)
    local pants = Color3.fromRGB(48, 62, 105)
    local root = makePart(model, "HumanoidRootPart", Vector3.new(1.4, 2, 1), CFrame.new(0, 3, 0), Color3.new(1, 1, 1))
    root.Transparency = 1
    local torso = makePart(model, "Torso", Vector3.new(2, 2, 1), CFrame.new(0, 3, 0), shirt)
    local head = makePart(model, "Head", Vector3.new(1.25, 1.25, 1.25), CFrame.new(0, 4.65, 0), skin, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
    local la = makePart(model, "Left Arm", Vector3.new(0.65, 1.8, 0.7), CFrame.new(-1.35, 3, 0), skin)
    local ra = makePart(model, "Right Arm", Vector3.new(0.65, 1.8, 0.7), CFrame.new(1.35, 3, 0), skin)
    local ll = makePart(model, "Left Leg", Vector3.new(0.8, 1.8, 0.85), CFrame.new(-0.5, 1.1, 0), pants)
    local rl = makePart(model, "Right Leg", Vector3.new(0.8, 1.8, 0.85), CFrame.new(0.5, 1.1, 0), pants)
    motor(root, "RootJoint", root, torso, CFrame.new(), CFrame.new())
    local neck = motor(torso, "Neck", torso, head, CFrame.new(0, 1, 0), CFrame.new(0, -0.625, 0))
    local leftShoulder = motor(torso, "LeftShoulder", torso, la, CFrame.new(-1, 0.5, 0), CFrame.new(0.325, 0.0, 0))
    local rightShoulder = motor(torso, "RightShoulder", torso, ra, CFrame.new(1, 0.5, 0), CFrame.new(-0.325, 0.0, 0))
    local leftHip = motor(torso, "LeftHip", torso, ll, CFrame.new(-0.5, -1, 0), CFrame.new(0, 0.9, 0))
    local rightHip = motor(torso, "RightHip", torso, rl, CFrame.new(0.5, -1, 0), CFrame.new(0, 0.9, 0))
    model.PrimaryPart = root
end

local ok, result = xpcall(function()
    local JL = loadLibrary()
    local Window = JL:Window({
        Title = "Preview Models Test",
        IconProvider = "lucide"
    })
    if not Window then
        error("JL:Window() did not return a window")
    end

    local Preview
    for _ = 1, 100 do
        Preview = JL:GetPreview()
        if Preview then break end
        task.wait(0.1)
    end
    if not Preview or Preview.IsStub then
        error("Default Preview did not initialize")
    end

    local Models = Preview:Tab({ Name = "Models", Icon = "box", ShowAll = true })
    local Characters = Preview:Tab({ Name = "Characters", Icon = "user-round", ShowAll = true })

    Models:Assets({
        {
            Name = "Service Robot",
            Type = "3D Model",
            Creator = "JustX Test Set",
            Version = "1.0",
            Size = "8 parts",
            Description = "A small procedural robot. Drag the viewport to rotate and use the toolbar to reset the camera.",
            Tags = { "3D", "Robot", "Static", "Preview Test" },
            Build = buildRobot,
            Info = { { Label = "Geometry", Value = "Procedural Parts", Icon = "box" } }
        },
        {
            Name = "Forest Tree",
            Type = "3D Model",
            Creator = "JustX Test Set",
            Version = "1.0",
            Size = "5 parts",
            Description = "A stylized tree assembled from simple Roblox parts.",
            Tags = { "3D", "Nature", "Static", "Preview Test" },
            Build = buildTree
        },
        {
            Name = "Scout Drone",
            Type = "3D Model",
            Creator = "JustX Test Set",
            Version = "1.0",
            Size = "10 parts",
            Description = "A compact sci-fi drone with neon details.",
            Tags = { "3D", "Sci-Fi", "Static", "Preview Test" },
            Build = buildDrone
        }
    })

    local animated = Characters:Asset({
        Name = "Animated Test Rig",
        Type = "Animated R6 Rig",
        Creator = "JustX Test Set",
        Version = "1.0",
        Size = "6 body parts + joints",
        Description = "A procedural R6-style rig with a looping idle / walk cycle. Open the Animation page to watch it move.",
        Tags = { "3D", "Character", "Motor6D", "Animation", "Preview Test" },
        Build = buildAnimatedRig,
        Info = {
            { Label = "Rig", Value = "Motor6D", Icon = "bone" },
            { Label = "Motion", Value = "Looping idle / walk", Icon = "activity" }
        }
    })

    local animationPage = Preview:Page({
        Name = "Animation",
        Icon = "activity",
        Visible = function(asset)
            return asset == animated
        end,
        Build = function(parent, asset, pv)
            local viewport = pv:CreateViewport(parent, asset, {
                Rig = true,
                AutoRotate = false,
                Ground = true,
                Hint = true
            })
            if not viewport or not viewport.Model then
                local message = Instance.new("TextLabel")
                message.BackgroundTransparency = 1
                message.Size = UDim2.new(1, 0, 0, 36)
                message.Text = "Could not build the animated rig."
                message.TextColor3 = Color3.fromRGB(180, 180, 190)
                message.Parent = parent
                return
            end

            local joints = {}
            for _, d in ipairs(viewport.Model:GetDescendants()) do
                if d:IsA("Motor6D") then
                    joints[d.Name] = d
                end
            end
            local started = os.clock()
            local speed = 1
            local connection = game:GetService("RunService").RenderStepped:Connect(function()
                if not viewport.Model or not viewport.Model.Parent then
                    return
                end
                local t = (os.clock() - started) * speed
                local swing = math.sin(t * 4) * 0.48
                local bob = math.abs(math.sin(t * 4)) * 0.10
                if joints.LeftShoulder then joints.LeftShoulder.Transform = CFrame.Angles(swing, 0, 0) end
                if joints.RightShoulder then joints.RightShoulder.Transform = CFrame.Angles(-swing, 0, 0) end
                if joints.LeftHip then joints.LeftHip.Transform = CFrame.Angles(-swing * 0.72, 0, 0) end
                if joints.RightHip then joints.RightHip.Transform = CFrame.Angles(swing * 0.72, 0, 0) end
                if joints.Neck then joints.Neck.Transform = CFrame.Angles(math.sin(t * 2) * 0.05, 0, 0) end
                if joints.RootJoint then joints.RootJoint.Transform = CFrame.new(0, bob, 0) end
            end)

            return function()
                connection:Disconnect()
                if viewport then viewport:Destroy() end
            end
        end
    })

    local test = {
        Library = JL,
        Window = Window,
        Preview = Preview,
        Models = Models,
        Characters = Characters,
        AnimatedAsset = animated,
        AnimationPage = animationPage
    }

    function test.Open()
        Preview:Open({ Tab = "Characters", Asset = "Animated Test Rig" })
        return true
    end

    function test.OpenModels()
        Preview:Open("Models")
        return true
    end

    function test.OpenAnimation()
        animated:Select()
        task.defer(function()
            Preview:_showDetailPage(animationPage.id)
        end)
        return true
    end

    function test.Destroy()
        pcall(function() JL:Unload() end)
        if env.JustXPreviewModelsTest == test then
            env.JustXPreviewModelsTest = nil
        end
    end

    env.JustXPreviewModelsTest = test
    Preview:Open({ Tab = "Characters", Asset = "Animated Test Rig" })

    print("[Preview Models Test] Loaded. Added 3 static models + 1 animated R6 rig.")
    print("[Preview Models Test] Open animated rig: getgenv().JustXPreviewModelsTest.OpenAnimation()")
    print("[Preview Models Test] Open Models tab: getgenv().JustXPreviewModelsTest.OpenModels()")
    print("[Preview Models Test] Cleanup: getgenv().JustXPreviewModelsTest.Destroy()")
    return test
end, debug.traceback)

if not ok then
    warn("[Preview Models Test] " .. tostring(result))
end
