-- JustX Library 5.0.0 — Subscription UI test loader
-- Tests the integrated Membership page with NO paid tiers configured.
-- Execute this file in your Roblox executor.

local env = (getgenv and getgenv()) or _G

-- Clean up a previous test instance.
if env.JustXSubscriptionTest and env.JustXSubscriptionTest.Destroy then
    pcall(env.JustXSubscriptionTest.Destroy)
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

    -- Deliberately leave Tiers empty: the page must still open and show Free.
    JL:Subscriptions({
        FreeName = "Free",
        FreeDescription = "Core library features, available to everyone.",
        FreePerks = {
            "Access to the library",
            "Install and manage addons",
            "Standard features"
        },
        Tiers = {}
    })

    local Window = JL:Window({
        Title = "Subscription UI Test",
        IconProvider = "lucide"
    })

    if not Window then
        error("JL:Window() did not return a window")
    end

    -- Register Preview so the More menu can be tested alongside Membership.
    local Preview = JL:Preview({ Title = "JustX Preview", Icon = "eye" })

    local test = {
        Library = JL,
        Window = Window,
        Preview = Preview
    }

    function test.Open()
        local opened = JL:OpenSubscriptions()
        if not opened then
            warn("[Subscription Test] OpenSubscriptions() returned false")
        end
        return opened
    end

    function test.OpenPreview()
        if Preview and Preview.Open then
            Preview:Open()
            return true
        end
        return false
    end

    function test.Destroy()
        pcall(function()
            JL:Unload()
        end)
        if env.JustXSubscriptionTest == test then
            env.JustXSubscriptionTest = nil
        end
    end

    env.JustXSubscriptionTest = test

    -- Open the integrated page immediately after the window is created.
    local opened = test.Open()
    print("[Subscription Test] Loaded JustLib " .. tostring(JL.Version))
    print("[Subscription Test] Paid tiers configured: 0")
    print("[Subscription Test] Preview registered: " .. tostring(Preview and not Preview.IsStub))
    print("[Subscription Test] Membership page opened: " .. tostring(opened))
    print("[Subscription Test] Reopen Membership with: getgenv().JustXSubscriptionTest.Open()")
    print("[Subscription Test] Open Preview with: getgenv().JustXSubscriptionTest.OpenPreview()")
    print("[Subscription Test] Cleanup with: getgenv().JustXSubscriptionTest.Destroy()")

    return test
end, debug.traceback)

if not ok then
    warn("[Subscription Test] " .. tostring(result))
end
