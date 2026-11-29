-- JustX Library 5.0.0 — Secondary Menu / Preview test loader
-- Tests automatic Preview creation from JL:Window() without calling JL:Preview().
-- Execute this file in your Roblox executor.

local env = (getgenv and getgenv()) or _G

if env.JustXSecondaryMenuTest and env.JustXSecondaryMenuTest.Destroy then
    pcall(env.JustXSecondaryMenuTest.Destroy)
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

local ok, result = xpcall(function()
    local JL = loadLibrary()

    -- Do NOT call JL:Preview(). The library must create its built-in Preview
    -- destination automatically as part of normal window initialization.
    local Window = JL:Window({
        Title = "Secondary Menu Test",
        IconProvider = "lucide"
    })

    if not Window then
        error("JL:Window() did not return a window")
    end

    local Preview
    for _ = 1, 80 do
        Preview = JL:GetPreview()
        if Preview then break end
        task.wait(0.125)
    end
    if not Preview or Preview.IsStub then
        error("Default Preview did not initialize; check the [JustLib] PreviewUI warning above")
    end

    -- Add visible sample content so the Preview page is easy to identify.
    local Models = Preview:Tab({
        Name = "Models",
        Icon = "box",
        ShowAll = true
    })

    Models:Assets({
        {
            Name = "Preview Test Asset",
            Type = "Model",
            Creator = "JustX Library",
            Size = "Test entry",
            Version = "1.0",
            Description = "If you can see this card, Preview initialized and its content was registered successfully.",
            Tags = { "Test", "Secondary Menu", "Preview" },
            Info = {
                { Label = "Module", Value = "PreviewUI", Icon = "box" },
                { Label = "Navigation", Value = "Secondary Menu", Icon = "compass" }
            },
            Actions = {
                {
                    Name = "Test Action",
                    Icon = "check",
                    Callback = function()
                        print("[Secondary Menu Test] Preview card action works")
                    end
                }
            }
        },
        {
            Name = "Tools Rail Check",
            Type = "Interface",
            Creator = "JustX Library",
            Size = "UI test",
            Version = "1.0",
            Description = "Use the wrench button in the main top bar to collapse and reopen the secondary icon rail.",
            Tags = { "UI", "Navigation" },
            Info = {
                { Label = "Expected", Value = "Preview icon in rail", Icon = "eye" },
                { Label = "Interaction", Value = "Wrench toggles rail", Icon = "wrench" }
            }
        }
    })

    local test = {
        Library = JL,
        Window = Window,
        Preview = Preview
    }

    function test.OpenPreview()
        if not Preview or not Preview.Open then
            return false
        end
        Preview:Open()
        return true
    end

    function test.ClosePreview()
        if not Preview or not Preview.Close then
            return false
        end
        Preview:Close()
        return true
    end

    function test.Destroy()
        pcall(function()
            JL:Unload()
        end)
        if env.JustXSecondaryMenuTest == test then
            env.JustXSecondaryMenuTest = nil
        end
    end

    env.JustXSecondaryMenuTest = test

    -- Open Preview once so the secondary rail is expanded and visible immediately.
    Preview:Open()

    print("[Secondary Menu Test] Loaded JustLib " .. tostring(JL.Version))
    print("[Secondary Menu Test] Preview auto-created by JL:Window(): true (JL:Preview() was not called)")
    print("[Secondary Menu Test] Preview registered: " .. tostring(Preview._tab ~= nil))
    print("[Secondary Menu Test] Preview content: 2 sample cards")
    print("[Secondary Menu Test] The tools rail should be expanded. Click the wrench to collapse/reopen it.")
    print("[Secondary Menu Test] Reopen Preview: getgenv().JustXSecondaryMenuTest.OpenPreview()")
    print("[Secondary Menu Test] Close Preview: getgenv().JustXSecondaryMenuTest.ClosePreview()")
    print("[Secondary Menu Test] Cleanup: getgenv().JustXSecondaryMenuTest.Destroy()")

    return test
end, debug.traceback)

if not ok then
    warn("[Secondary Menu Test] " .. tostring(result))
end
