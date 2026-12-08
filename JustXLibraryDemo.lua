-- JustXLibrary demo — load from GitHub, build a small hub + Preview UI.
-- Drop this into Delta (or any executor) and execute.

local SOURCE = "https://raw.githubusercontent.com/JustUser-ALT/JustXLibrary/main/JustLib.lua"

local ok, JustLib = pcall(function()
    local url = SOURCE .. "?cb=" .. tostring(os.time())
    return loadstring(game:HttpGet(url, true))()
end)
if not ok or type(JustLib) ~= "table" then
    warn("[JustX Demo] Failed to load JustXLibrary: " .. tostring(JustLib))
    return
end

print("[JustX Demo] Loaded JustXLibrary v" .. tostring(JustLib.Version))

local Window = JustLib:Window({
    Title = "JustX Demo",
    Config = "JustXDemo",
    IconProvider = "lucide",
})

-- Main tab ----------------------------------------------------------
local Main = Window:Tab({ Name = "Main", Icon = "house", Type = "Grid" })

local Actions = Main:Section({ Title = "Actions", Icon = "zap", Column = 1 })
Actions:Button({
    Name = "Say hello",
    Icon = "message-circle",
    Callback = function()
        print("[JustX Demo] Hello from the demo button")
        JustLib:Notify({ Title = "Hello", Desc = "The demo button works.", Type = "Success", Duration = 3 })
    end,
})
Actions:Toggle({
    Name = "Demo toggle",
    Icon = "toggle-left",
    Default = false,
    Callback = function(v) print("[JustX Demo] Toggle:", v) end,
})
Actions:Slider({
    Name = "Demo slider",
    Icon = "sliders-horizontal",
    Min = 0, Max = 100, Step = 5, Default = 50,
    Callback = function(v) print("[JustX Demo] Slider:", v) end,
})
Actions:Dropdown({
    Name = "Demo dropdown",
    Icon = "list",
    Options = { "Alpha", "Beta", "Gamma" },
    Default = "Alpha",
    Callback = function(v) print("[JustX Demo] Dropdown:", v) end,
})
Actions:Input({
    Name = "Demo input",
    Icon = "pencil",
    Placeholder = "Type something",
    Callback = function(v) print("[JustX Demo] Input:", v) end,
})

local Icons = Main:Section({ Title = "Icons & theme", Icon = "palette", Column = 2 })
Icons:Label({ Text = "Icons come from the library pack; custom ones can be overridden with SetIcons." })
Icons:Button({
    Name = "Override a custom icon",
    Icon = "demo-star",
    Callback = function()
        JustLib:SetIcons({ ["demo-star"] = "rbxassetid://6031075938" })
        JustLib:Notify({ Title = "Icon override", Desc = "demo-star now points at a custom asset.", Type = "Info" })
    end,
})
Icons:Button({
    Name = "Test notification",
    Icon = "bell",
    Callback = function()
        JustLib:Notify({ Title = "Notification", Desc = "Info notification from JustX Demo.", Type = "Info", Duration = 4 })
    end,
})

-- Preview UI --------------------------------------------------------
local Preview = JustLib:Preview({
    Title = "JustX Demo Preview",
    Subtitle = "Assets, icons and 3D preview",
    Icon = "box",
    TabName = "Preview",
    Key = Enum.KeyCode.P,
    OnOpen = function() print("[JustX Demo] Preview opened") end,
    OnClose = function() print("[JustX Demo] Preview closed") end,
})

local Models = Preview:Tab({ Name = "Models", Icon = "box", ShowAll = true })

local function blockAsset(name, color)
    return Models:Asset({
        Name = name,
        Type = "Part",
        Creator = "JustX Demo",
        Created = os.date("%Y-%m-%d"),
        Size = "4 x 1 x 4",
        Version = "1.0",
        Description = "A generated block used to verify the 3D preview.",
        Tags = { "demo", "part" },
        Info = {
            { Label = "Material", Value = "SmoothPlastic", Icon = "layers" },
            { Label = "Anchored", Value = "true", Icon = "pin" },
        },
        Build = function(model)
            local part = Instance.new("Part")
            part.Name = name
            part.Size = Vector3.new(4, 1, 4)
            part.Color = color
            part.Material = Enum.Material.SmoothPlastic
            part.Anchored = true
            part.Parent = model
            model.PrimaryPart = part
        end,
        Actions = {
            {
                Name = "Print asset",
                Icon = "terminal",
                Callback = function(asset)
                    print("[JustX Demo] Selected asset:", asset.Name)
                end,
            },
        },
    })
end

blockAsset("Red Block", Color3.fromRGB(220, 80, 80))
blockAsset("Blue Block", Color3.fromRGB(80, 140, 220))
blockAsset("Green Block", Color3.fromRGB(90, 200, 120))

Models:Asset({
    Name = "Icon showcase",
    Type = "UI",
    Creator = "JustX Demo",
    Description = "Exercises the fallback glyph path for icons.",
    Tags = { "demo", "icons" },
    Info = {
        { Label = "Preview", Value = "No 3D model", Icon = "eye" },
        { Label = "Source", Value = "PreviewUI.lua", Icon = "code" },
    },
    Callback = function(asset)
        print("[JustX Demo] Icon showcase selected")
    end,
})

Preview:Page({
    Name = "Details",
    Icon = "info",
    Build = function(parent, asset)
        local label = Instance.new("TextLabel")
        label.BackgroundTransparency = 1
        label.Size = UDim2.new(1, 0, 0, 24)
        label.Text = "Details for " .. tostring(asset.Name)
        label.TextColor3 = Color3.fromRGB(230, 230, 240)
        label.Font = Enum.Font.GothamMedium
        label.TextSize = 14
        label.Parent = parent
    end,
})

Preview:QuickAction({
    Name = "Print tabs",
    Icon = "list",
    Callback = function()
        for _, tab in ipairs(Preview:GetTabs()) do
            print("[JustX Demo] Preview tab:", tab.Name)
        end
    end,
})

print("[JustX Demo] Ready. Press P to open Preview.")
JustLib:Notify({ Title = "JustX Demo", Desc = "Loaded. Press P for Preview.", Type = "Success", Duration = 5 })
