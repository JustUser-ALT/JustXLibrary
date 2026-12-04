-- JustXLibrary Hold control test loader
-- Execute in your Roblox executor:
-- loadstring(game:HttpGet("https://raw.githubusercontent.com/JustUser-ALT/JustXLibrary/feature/hold-control-v5/HoldTest.lua", true))()

local SOURCE = "https://raw.githubusercontent.com/JustUser-ALT/JustXLibrary/feature/hold-control-v5/JustLib.lua"

local ok, JustLib = pcall(function()
    return loadstring(game:HttpGet(SOURCE, true))()
end)

if not ok or type(JustLib) ~= "table" then
    warn("[JustX Hold Test] Failed to load JustXLibrary: " .. tostring(JustLib))
    return
end

if tostring(JustLib.Version) ~= "5.0.0" then
    warn("[JustX Hold Test] Wrong library version; expected 5.0.0, got " .. tostring(JustLib.Version))
    return
end

print("[JustX Hold Test] Loaded JustXLibrary v" .. tostring(JustLib.Version))

local Window = JustLib:Window({
    Title = "JustXLibrary · Hold Test",
    Config = "JustLib_HoldTest",
    IconProvider = "lucide",
})

local Main = Window:Tab({Name = "Hold", Icon = "hand", Type = "Grid"})
local Basic = Main:Section({Title = "Hold controls", Icon = "hand", Column = 1})
local Advanced = Main:Section({Title = "Methods & callbacks", Icon = "keyboard", Column = 2})

local function log(message)
    print("[JustX Hold Test] " .. tostring(message))
end

Basic:Label({Text = "HoldTime = 0: обычное нажатие, отпускать сразу можно."})
Basic:Hold({
    Name = "Instant · HoldTime 0",
    Icon = "mouse-pointer-click",
    HoldTime = 0,
    Callback = function(elapsed)
        log("Instant activated; elapsed = " .. tostring(elapsed))
        JustLib:Notify({
            Title = "Instant",
            Desc = "Обычное нажатие сработало.",
            Type = "Success",
            Duration = 2,
        })
    end,
})

Basic:Divider({Label = "Hold duration"})
Basic:Label({Text = "Удерживай кнопку 1.5 секунды. Если отпустить раньше — Callback не сработает."})
local chargeControl = Basic:Hold({
    Name = "Charge · 1.5 seconds",
    Icon = "timer",
    HoldTime = 1.5,
    Keybind = Enum.KeyCode.E,
    OnStart = function()
        log("Charge started")
    end,
    Callback = function(elapsed)
        log(string.format("Charge completed; elapsed = %.2f", elapsed))
        JustLib:Notify({
            Title = "Hold completed",
            Desc = string.format("Удержание: %.2f сек.", elapsed),
            Type = "Success",
            Duration = 3,
        })
    end,
    OnRelease = function(elapsed, completed)
        log(string.format("Charge released; elapsed = %.2f; completed = %s", elapsed, tostring(completed)))
        if not completed then
            JustLib:Notify({
                Title = "Hold cancelled",
                Desc = string.format("Отпущено слишком рано: %.2f сек.", elapsed),
                Type = "Warn",
                Duration = 2,
            })
        end
    end,
})

Basic:Divider({Label = "Long hold"})
Basic:Hold({
    Name = "Long hold · 3 seconds",
    Icon = "hourglass",
    HoldTime = 3,
    Callback = function(elapsed)
        log(string.format("Long hold completed; elapsed = %.2f", elapsed))
        JustLib:Notify({
            Title = "3 seconds reached",
            Desc = "Долгое удержание работает.",
            Type = "Success",
            Duration = 3,
        })
    end,
    OnRelease = function(elapsed, completed)
        log(string.format("Long hold released; elapsed = %.2f; completed = %s", elapsed, tostring(completed)))
    end,
})

Advanced:Label({Text = "Проверь клавишу E: удерживай её 1.5 секунды. Клавишу можно изменить через keybind-индикатор."})
Advanced:Button({
    Name = "Get hold state",
    Icon = "activity",
    Callback = function()
        if not chargeControl then return end
        log("IsHolding = " .. tostring(chargeControl:IsHolding()))
        log("Elapsed = " .. tostring(chargeControl:GetElapsed()))
        log("Keybind = " .. tostring(chargeControl:GetKeybind()))
        log("Get() = " .. tostring(chargeControl:Get()))
    end,
})

Advanced:Button({
    Name = "Call Press() manually",
    Icon = "zap",
    Callback = function()
        if chargeControl and chargeControl.Press then
            chargeControl:Press()
            log("Press() invoked manually")
        else
            warn("[JustX Hold Test] Press() is missing")
        end
    end,
})

Advanced:Button({
    Name = "Set keybind to R",
    Icon = "keyboard",
    Callback = function()
        if chargeControl and chargeControl.SetKeybind then
            chargeControl:SetKeybind(Enum.KeyCode.R)
            log("Keybind changed to R")
        end
    end,
})

Advanced:Button({
    Name = "Reset keybind to E",
    Icon = "rotate-ccw",
    Callback = function()
        if chargeControl and chargeControl.SetKeybind then
            chargeControl:SetKeybind(Enum.KeyCode.E)
            log("Keybind reset to E")
        end
    end,
})

JustLib:Notify({
    Title = "Hold test ready",
    Desc = "Проверь короткое нажатие, удержание, отмену и клавишу E.",
    Type = "Success",
    Duration = 5,
})

log("Ready. Test mouse, touch and keyboard input.")
