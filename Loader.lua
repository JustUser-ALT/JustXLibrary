--[[
    Just X Library — Loadstring Test Loader
    Loads the current demo from the main branch.
    The demo itself loads JustLib.lua and creates the test UI.
]]

local SOURCE = "https://raw.githubusercontent.com/JustUser-ALT/JustXLibrary/main/JustXLibraryDemo.lua"

local function loadSource(url)
    assert(type(game.HttpGet) == "function", "HttpGet is not available in this environment")
    local requestUrl = url .. "?cb=" .. tostring(os.time())
    local response = game:HttpGet(requestUrl, true)
    assert(type(response) == "string" and #response > 0, "GitHub returned an empty response")
    local compiler = loadstring or (getgenv and getgenv().loadstring)
    assert(type(compiler) == "function", "loadstring is not available in this environment")

    local chunk, compileError = compiler(response)
    assert(type(chunk) == "function", "Compilation failed: " .. tostring(compileError))
    return chunk
end

local ok, result = pcall(function()
    local chunk = loadSource(SOURCE)
    return chunk()
end)

if not ok then
    warn("[JustX Loader] Failed to start: " .. tostring(result))
else
    print("[JustX Loader] Demo started successfully.")
end
