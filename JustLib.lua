local function createWorkspaceModule(deps)
    local shared = deps.Shared
    local readfile = deps.ReadFile
    local writefile = deps.WriteFile
    local isfolder = deps.IsFolder
    local makefolder = deps.MakeFolder
    local loadstring = deps.LoadString

    local workspace = shared._JLWorkspace
    if type(workspace) ~= "table" or workspace.Version ~= 1 then
        workspace = {Version = 1, Hubs = {}, ActiveHubId = nil, MultiHubTabsEnabled = true}
        shared._JLWorkspace = workspace
    end
    if type(workspace.Hubs) ~= "table" then workspace.Hubs = {} end
    if type(workspace.ConfigSaveQueue) ~= "table" then workspace.ConfigSaveQueue = {} end
    if workspace.MultiHubTabsLoaded ~= true then
        local loaded
        if type(readfile) == "function" then
            local ok, raw = pcall(readfile, "JustX/HubSettings.lua")
            if ok and type(raw) == "string" and raw ~= "" and type(loadstring) == "function" then
                local okFn, fn = pcall(loadstring, raw)
                if okFn and type(fn) == "function" then
                    local okData, data = pcall(fn)
                    if okData and type(data) == "table" then loaded = data end
                end
            end
        end
        if type(loaded) == "table" and type(loaded.MultiHubTabs) == "boolean" then
            workspace.MultiHubTabsEnabled = loaded.MultiHubTabs
        elseif workspace.MultiHubTabsEnabled == nil then
            workspace.MultiHubTabsEnabled = true
        end
        workspace.MultiHubTabsLoaded = true
    end
    workspace.JoinPolicy = nil
    workspace.JoinPromptEnabled = nil
    workspace.JoinSettingsLoaded = nil

    local function saveSettings()
        if type(writefile) ~= "function" then return false end
        if type(isfolder) == "function" then
            local ok, exists = pcall(isfolder, "JustX")
            if not ok or not exists then
                if type(makefolder) == "function" then pcall(makefolder, "JustX") end
            end
        elseif type(makefolder) == "function" then
            pcall(makefolder, "JustX")
        end
        local data = "return {MultiHubTabs=" .. tostring(workspace.MultiHubTabsEnabled ~= false) .. "}"
        local ok = pcall(writefile, "JustX/HubSettings.lua", data)
        return ok
    end

    local function setActiveHub(hubId, openTarget)
        local target = workspace.Hubs[hubId]
        if not target or not target.alive then return false end
        workspace.ActiveHubId = hubId
        shared._JLActive = target
        for otherId, entry in pairs(workspace.Hubs) do
            if entry and entry.alive and type(entry.setWorkspaceVisible) == "function" then
                pcall(entry.setWorkspaceVisible, otherId == hubId)
            end
        end
        if openTarget == true and type(target.openWindow) == "function" then
            pcall(target.openWindow)
        end
        return true
    end
    workspace.SetActiveHub = setActiveHub

    local currentHubId = "JustLib"
    local guiRoots = {}
    local function scopedGuiName(baseName, hubId)
        local safe = tostring(hubId or "JustLib"):gsub('[\\/:*?"<>|]', "_"):gsub("[%c]", "_")
        return "JL_" .. safe .. "_" .. tostring(baseName or "UI")
    end
    local function registerHubGui(gui, baseName)
        if not gui then return nil end
        gui.Name = scopedGuiName(baseName, currentHubId)
        guiRoots[#guiRoots + 1] = gui
        return gui
    end
    local function resolveHubIdentity(opts)
        local raw = opts.HubId
        if raw == nil or tostring(raw):match("^%s*$") then raw = opts.Config end
        if raw == nil or tostring(raw):match("^%s*$") then raw = "JustLib" end
        return tostring(raw):match("^%s*(.-)%s*$")
    end

    return {
        Workspace = workspace,
        SaveSettings = saveSettings,
        SetCurrentHubId = function(value) currentHubId = tostring(value or "JustLib") end,
        GetCurrentHubId = function() return currentHubId end,
        GuiRoots = guiRoots,
        ScopedGuiName = scopedGuiName,
        RegisterGui = registerHubGui,
        ResolveHubIdentity = resolveHubIdentity,
    }
end
-- Icons module factory. Dependencies are injected; icon state stays on the library instance.
local function createIconsModule(deps)
    local JL = deps.JL
    local GB = deps.BoldFont
    local C = deps.Colors
    local Instance = deps.Instance
    local Enum = deps.Enum
    local UDim2 = deps.UDim2
    local Vector2 = deps.Vector2
    local typeof = deps.Typeof
    local game = deps.Game
    local loadstring = deps.LoadString

    JL._iconOverrides = {}
    JL._iconTextNodes = {}
    local ICON_GLYPHS = {
        house = "⌂", settings = "⚙", search = "⌕", ellipsis = "⋯", ["message-circle"] = "✉",
        ["key-round"] = "⚿", key = "⚿", ["log-out"] = "↗", gem = "◆", user = "●",
        home = "⌂", plus = "+", x = "×", close = "×", menu = "☰", ["chevron-right"] = "›",
        ["refresh-cw"] = "↻", shuffle = "⇄", layers = "▱", users = "♟", puzzle = "◇", palette = "◉", activity = "⌁",
        ["chevron-left"] = "‹", ["arrow-left"] = "←", ["arrow-right"] = "→", refresh = "↻",
        copy = "▣", info = "ⓘ", help = "?", shield = "⬟", globe = "◎", gamepad = "⌘",
    }
    local ICON_PACK_URL = "https://raw.githubusercontent.com/notpoiu/lucide-roblox-direct/main/source.lua"
    local function iconAsset(name)
        local pack = JL._iconPack
        if not pack then return nil end
        local asset
        if type(pack.GetAsset) == "function" then
            local ok,value = pcall(pack.GetAsset, name)
            if ok then asset = value end
        end
        if asset == nil and type(pack.GetIcon) == "function" then
            local ok,value = pcall(pack.GetIcon, name)
            if ok then asset = value end
        end
        if typeof(asset) == "Instance" then
            if asset:IsA("ImageLabel") or asset:IsA("ImageButton") then
                asset = {Url = asset.Image, ImageRectOffset = asset.ImageRectOffset, ImageRectSize = asset.ImageRectSize}
            elseif asset:IsA("TextLabel") or asset:IsA("TextButton") then
                asset = {Text = asset.Text, Font = asset.Font, FontFace = asset.FontFace}
            else
                return nil
            end
        end
        if type(asset) == "string" or type(asset) == "number" then
            local value = tostring(asset)
            if value ~= "" then return {Url = value} end
            return nil
        end
        if type(asset) ~= "table" then return nil end
        local url = asset.Url or asset.Image or asset.ImageUrl or asset.Texture
            or asset.Asset or asset.AssetId or asset.ImageId or asset.Id
        local text = asset.Text or asset.Glyph
        if url ~= nil and tostring(url) ~= "" then
            return {
                Url = tostring(url),
                ImageRectOffset = typeof(asset.ImageRectOffset) == "Vector2" and asset.ImageRectOffset or Vector2.zero,
                ImageRectSize = typeof(asset.ImageRectSize) == "Vector2" and asset.ImageRectSize or Vector2.zero,
                FontFace = asset.FontFace,
                Text = text,
            }
        end
        if text ~= nil and tostring(text) ~= "" then
            return {Text = tostring(text), Font = asset.Font, FontFace = asset.FontFace}
        end
        return nil
    end
    local function iconImageId(value)
        local value = tostring(value or "")
        if value:match("^%d+$") then return "rbxassetid://" .. value end
        if value:match("^rbxassetid://") or value:match("^rbxasset://") or value:match("^https?://") then return value end
        return nil
    end
    local function applyIcon(entry)
        local label = entry and entry.label
        if not (label and label.Parent) then return false end
        local raw = JL._iconOverrides[entry.name]
        local asset
        if raw ~= nil then
            if type(raw) == "table" then
                asset = raw
            else
                asset = {Url = tostring(raw)}
            end
        else
            asset = iconAsset(entry.name)
            if not asset and JL._iconPack and JL._iconPack[entry.name] ~= nil then
                local fallback = JL._iconPack[entry.name]
                if type(fallback) == "string" or type(fallback) == "number" then
                    asset = {Url = tostring(fallback)}
                end
            end
        end
        local imageUrl = asset and iconImageId(asset.Url or asset.Image or asset.Id)
        local image = label:FindFirstChild("JLIconAsset")
        if imageUrl then
            if not image then
                image = Instance.new("ImageLabel")
                image.Name = "JLIconAsset"
                image.BackgroundTransparency = 1
                image.BorderSizePixel = 0
                image.Size = UDim2.new(1,0,1,0)
                image.Position = UDim2.new(0,0,0,0)
                image.ScaleType = Enum.ScaleType.Fit
                image.ZIndex = label.ZIndex
                image.Parent = label
            end
            image.Image = imageUrl
            image.ImageRectOffset = typeof(asset.ImageRectOffset) == "Vector2" and asset.ImageRectOffset or Vector2.zero
            image.ImageRectSize = typeof(asset.ImageRectSize) == "Vector2" and asset.ImageRectSize or Vector2.zero
            image.ImageColor3 = label.TextColor3
            image.Visible = true
            if not image:GetAttribute("JLLoadFallbackBound") then
                image:SetAttribute("JLLoadFallbackBound", true)
                image:GetPropertyChangedSignal("IsLoaded"):Connect(function()
                    if label.Parent then label.TextTransparency = 1 end
                end)
            end
            label.Text = ICON_GLYPHS[entry.name] or "◇"
            -- IsLoaded is unreliable for cached/bundled assets; an opaque glyph
            -- would stay painted on top of a perfectly valid image icon.
            label.TextTransparency = 1
            return true
        end
        if image then image.Visible = false end
        if asset and asset.Text then
            label.Text = tostring(asset.Text)
            label.TextTransparency = 0
            if asset.FontFace then
                pcall(function() label.FontFace = asset.FontFace end)
            elseif asset.Font then
                pcall(function() label.Font = asset.Font end)
            end
            return true
        end
        -- Keep a readable fallback if the remote icon pack is unavailable.
        label.Text = ICON_GLYPHS[entry.name] or entry.name
        label.TextTransparency = 0
        label.Font = GB
        return false
    end
    local function refreshIconTextNodes()
        for i = #JL._iconTextNodes, 1, -1 do
            local entry = JL._iconTextNodes[i]
            if not (entry.label and entry.label.Parent) then
                table.remove(JL._iconTextNodes, i)
            else
                applyIcon(entry)
            end
        end
    end
    function JL:LoadIconPack(url, provider)
        url = url or ICON_PACK_URL
        provider = tostring(provider or "lucide")
        if provider == "" then provider = "lucide" end

        if JL._iconPack then
            if JL._iconProvider == provider then return true end
            local switched, switchError = self:SetIconType(provider)
            if switched then return true end
            warn("[JustLib Icons] Provider switch failed: " .. tostring(switchError))
            return false
        end

        if JL._iconLoadState == "loading" then
            return false, "Icon pack is already loading"
        end
        JL._iconLoadState = "loading"

        local lastStage = "HttpGet"
        local lastDetail = "unknown error"
        local function waitBeforeRetry()
            if deps.Task and type(deps.Task.wait) == "function" then
                pcall(deps.Task.wait, 1)
            end
        end

        for attempt = 1, 3 do
            local ok, result = pcall(function()
                lastStage = "HttpGet"
                local body = game:HttpGet(url)
                if type(body) ~= "string" or body == "" then
                    error("HTTP returned an empty or non-string body")
                end

                lastStage = "compile"
                local compiler = loadstring
                if type(compiler) ~= "function" then
                    error("loadstring is unavailable")
                end
                local chunk = compiler(body)
                if type(chunk) ~= "function" then
                    error("compiler did not return a function")
                end

                lastStage = "execute"
                local mod = chunk()
                if type(mod) ~= "table" then
                    error("icon source must return a table, got " .. type(mod))
                end
                if type(mod.GetAsset) ~= "function" then
                    error("icon module does not expose GetAsset(name)")
                end

                lastStage = "provider"
                local providerSetter = mod.SetProvider or mod.SetIconsType
                if type(providerSetter) == "function" then
                    local setOk, setResult = pcall(providerSetter, provider)
                    if not setOk then
                        setOk, setResult = pcall(providerSetter, mod, provider)
                    end
                    if not setOk or setResult == false then
                        error("provider '" .. provider .. "' rejected: " .. tostring(setResult))
                    end
                elseif provider ~= "lucide" then
                    error("this icon module has no provider selector; only its built-in 'lucide' provider is available")
                end

                lastStage = "validate"
                local probeOk, probe = pcall(mod.GetAsset, "settings")
                if not probeOk then
                    error("GetAsset('settings') threw: " .. tostring(probe))
                end
                if probe == nil then
                    error("GetAsset('settings') returned nil")
                end

                local previousPack = JL._iconPack
                JL._iconPack = mod
                local normalized = iconAsset("settings")
                local imageUrl = normalized and iconImageId(normalized.Url or normalized.Image or normalized.Id)
                if not imageUrl then
                    JL._iconPack = previousPack
                    error("settings did not resolve to a usable image asset (returned " .. type(probe) .. ")")
                end

                JL._iconProvider = provider
                JL._iconLoadState = "loaded"
                refreshIconTextNodes()
                warn("[JustLib Icons] Loaded " .. provider .. " provider; settings image verified")
                return true
            end)

            if ok and result == true then
                return true
            end
            lastDetail = tostring(result)
            if attempt < 3 then
                waitBeforeRetry()
            end
        end

        JL._iconLoadState = "failed"
        warn("[JustLib Icons] Load failed at " .. lastStage .. " after 3 attempts: " .. lastDetail)
        return false, lastDetail
    end
    function JL:SetIconType(iconType)
        if type(iconType) ~= "string" or iconType == "" then
            return false, "Icon provider must be a non-empty string"
        end
        local pack = JL._iconPack
        if not pack then return false, "Icon pack is not loaded" end
        local setProvider = pack.SetProvider or pack.SetIconsType
        if type(setProvider) ~= "function" then
            return false, "Icon pack does not support provider switching"
        end
        local ok,result = pcall(setProvider, iconType)
        if not ok then
            ok,result = pcall(setProvider, pack, iconType)
        end
        if not ok or result == false then
            return false, tostring(result or "provider rejected: " .. iconType)
        end
        JL._iconProvider = iconType
        refreshIconTextNodes()
        return true
    end
    function JL:SetIcons(tbl)
        for k,v in pairs(tbl or {}) do JL._iconOverrides[k] = v end
        refreshIconTextNodes()
    end
    local function resolveIcon(s)
        local override = JL._iconOverrides[s]
        if override ~= nil then
            if type(override) == "table" then return override end
            return tostring(override)
        end
        local asset = iconAsset(s)
        if asset then return asset end
        if JL._iconPack and JL._iconPack[s] then return JL._iconPack[s] end
        return s
    end
    local function mkIcon(parent,icon,sz,z)
        sz = sz or 20; z = z or 13
        local name = tostring(icon)
        local resolved = resolveIcon(name)
        local label = Instance.new("TextLabel")
        label.Size = UDim2.new(0,sz,0,sz)
        label.BackgroundTransparency = 1
        label.BorderSizePixel = 0
        label.Text = name
        label.TextScaled = true
        label.Font = GB
        label.TextColor3 = C.txt
        label.ZIndex = z
        label.Parent = parent
        local entry = {label = label, name = name}
        JL._iconTextNodes[#JL._iconTextNodes + 1] = entry
        if type(resolved) == "table" then
            applyIcon(entry)
        elseif type(resolved) == "string" then
            local imageUrl = iconImageId(resolved)
            if imageUrl then
                applyIcon({label = label, name = name})
                local image = label:FindFirstChild("JLIconAsset")
                if not image then
                    image = Instance.new("ImageLabel")
                    image.Name = "JLIconAsset"
                    image.BackgroundTransparency = 1
                    image.BorderSizePixel = 0
                    image.Size = UDim2.new(1,0,1,0)
                    image.ScaleType = Enum.ScaleType.Fit
                    image.ZIndex = z
                    image.Parent = label
                end
                image.Image = imageUrl
                image.ImageColor3 = label.TextColor3
                label.Text = ""
                label.TextTransparency = 1
            else
                label.Text = ICON_GLYPHS[resolved] or resolved
                label.TextTransparency = 0
            end
        end
        return label
    end

    return {
        Make = mkIcon,
        Resolve = resolveIcon
    }
end
-- Background module factory. Dependencies are injected; background state stays on the library instance.
local function createBackgroundsModule(deps)
    local JL = deps.JL
    local Enum = deps.Enum
    local Instance = deps.Instance
    local UDim2 = deps.UDim2
    local Color3 = deps.Color3
    local Vector2 = deps.Vector2
    local task = deps.Task
    local clock = deps.Clock
    local math = deps.Math
    local trackedSpawn = deps.TrackedSpawn
    local corner = deps.Corner

    local BG = {reg = {}}
    JL._bgs = {}
    JL._newRows = {}
    local BG_SCALE = {Crop = Enum.ScaleType.Crop, Stretch = Enum.ScaleType.Stretch, Fit = Enum.ScaleType.Fit, Tile = Enum.ScaleType.Tile}
    local bgAnims = {}
    local bgRunning = false
    local function bgImage(v)
        local str = tostring(v or "")
        if str:match("^%d+$") then return "rbxassetid://" .. str end
        return str
    end
    local function bgStartAnim()
        if bgRunning then return end
        bgRunning = true
        trackedSpawn(function()
            local last = os.clock()
            while #bgAnims > 0 do
                task.wait(1 / 30)
                local now = os.clock(); local dt = now - last; last = now
                for i = #bgAnims,1,-1 do
                    local a = bgAnims[i]
                    if not (a.img and a.img.Parent) then
                        table.remove(bgAnims,i)
                    else
                        a.t = a.t + dt * a.fps
                        local f = math.floor(a.t) % a.count
                        if f ~= a.f then
                            a.f = f
                            a.img.ImageRectOffset = Vector2.new((f % a.cols) * a.fw, math.floor(f / a.cols) * a.fh)
                        end
                    end
                end
            end
            bgRunning = false
        end)
    end
    function BG.clear(face)
        for _,c in ipairs(face:GetChildren()) do if c.Name == "JLBg" then c:Destroy() end end
    end
    function BG.attach(face,cfg,radius)
        BG.clear(face)
        if cfg == nil or cfg == false then return end
        if type(cfg) ~= "table" then cfg = {Image = cfg} end
        if not cfg.Image then return end
        local img = Instance.new("ImageLabel"); img.Name = "JLBg"; img.Size = UDim2.new(1,0,1,0); img.BackgroundTransparency = 1; img.BorderSizePixel = 0; img.ZIndex = 0
        img.Image = bgImage(cfg.Image); img.ImageTransparency = cfg.Transparency or 0.25; img.ImageColor3 = cfg.Color or Color3.new(1,1,1)
        img.ScaleType = BG_SCALE[cfg.ScaleType or "Crop"] or Enum.ScaleType.Crop
        if img.ScaleType == Enum.ScaleType.Tile then local t = cfg.TileSize or 64; img.TileSize = UDim2.new(0,t,0,t) end
        img:SetAttribute("JLNoRepaint", true)
        corner(radius or 8, img)
        if cfg.Frames then
            local cols = math.max(1, math.floor(cfg.Frames.X)); local rows = math.max(1, math.floor(cfg.Frames.Y))
            local sheet = cfg.SheetSize or Vector2.new(1024,1024)
            local fw, fh = sheet.X / cols, sheet.Y / rows
            img.ImageRectSize = Vector2.new(fw,fh); img.ImageRectOffset = Vector2.new(0,0)
            if cfg.ScaleType == nil then img.ScaleType = Enum.ScaleType.Crop end
            bgAnims[#bgAnims + 1] = {img = img, t = 0, f = -1, fps = cfg.FPS or 12, cols = cols, fw = fw, fh = fh, count = math.max(1, math.floor(cfg.FrameCount or (cols * rows)))}
            bgStartAnim()
        end
        if (cfg.Dim or 0) > 0 then
            local d = Instance.new("Frame"); d.Size = UDim2.new(1,0,1,0); d.BackgroundColor3 = Color3.new(0,0,0); d.BackgroundTransparency = 1 - math.clamp(cfg.Dim,0,1); d.BorderSizePixel = 0
            d:SetAttribute("JLNoRepaint", true); d.Parent = img; corner(radius or 8, d)
        end
        img.Parent = face
    end
    function BG.register(kind,face,radius,own,elem)
        BG.reg[#BG.reg + 1] = {kind = kind, face = face, radius = radius, own = own ~= nil, elem = elem}
        local cfg = own
        if cfg == nil then cfg = JL._bgs[kind] end
        if cfg == nil and elem then cfg = JL._bgs.Element end
        if cfg then BG.attach(face, cfg, radius) end
    end
    function BG.face(row)
        -- Background decoration is optional. Some restricted executor threads
        -- cannot inspect a GuiObject's children; fall back to the row itself
        -- instead of aborting the control constructor.
        local ok, children = pcall(function()
            return row:GetChildren()
        end)
        if not ok or type(children) ~= "table" then
            return row
        end

        for _,c in ipairs(children) do
            local childOk, matches = pcall(function()
                return c:IsA("GuiObject")
                    and c.BackgroundTransparency < 1
                    and c.Size == UDim2.new(1,0,1,0)
            end)
            if childOk and matches then
                return c
            end
        end
        return row
    end
    function JL:SetBackground(kind,cfg)
        JL._bgs[kind] = cfg
        local keep = {}
        for _,e in ipairs(BG.reg) do
            if e.face and e.face.Parent then
                keep[#keep + 1] = e
                if not e.own then
                    if e.kind == kind then
                        BG.attach(e.face, cfg or (e.elem and JL._bgs.Element) or nil, e.radius)
                    elseif kind == "Element" and e.elem and JL._bgs[e.kind] == nil then
                        BG.attach(e.face, cfg, e.radius)
                    end
                end
            end
        end
        BG.reg = keep
    end
    function JL:GetBackground(kind) return JL._bgs[kind] end
    function JL:ClearBackground(kind) JL:SetBackground(kind, nil) end

    return {
        BG = BG
    }
end
-- Guide module factory. Dependencies are injected; guide state stays private to the library instance.
local function createGuideModule(deps)
    local JL = deps.JL
    local Instance = deps.Instance
    local UDim2 = deps.UDim2
    local ACCENTS = deps.Accents
    local corner = deps.Corner
    local stroke = deps.Stroke
    local TweenInfo = deps.TweenInfo
    local Enum = deps.Enum
    local createTween = deps.CreateTween
    local trackedDelay = deps.TrackedDelay
    local trackedSpawn = deps.TrackedSpawn
    local task = deps.Task
    local clock = deps.Clock

    local GUIDE = {pulses = {}, active = nil}
    function GUIDE.targetOf(n)
        if n.Target then return n.Target end
        if n.Flag then return JL._registry[n.Flag] end
    end
    function GUIDE.met(n,base)
        local target = GUIDE.targetOf(n)
        if not target or not target.Get then return true end
        local v = target:Get()
        if n.Press then
            if base == nil then return false end
            return (tonumber(v) or 0) > base
        end
        if n.Check then
            local ok,res = pcall(n.Check, v)
            return (ok and res) and true or false
        end
        if n.State ~= nil then return v == n.State end
        return true
    end
    function GUIDE.stopPulse()
        for _,f in ipairs(GUIDE.pulses) do if f and f.Parent then f:Destroy() end end
        GUIDE.pulses = {}
    end
    function GUIDE.cancel() GUIDE.active = nil; GUIDE.stopPulse() end
    function GUIDE.pulse(row,duration)
        local hl = Instance.new("Frame"); hl.Name = "JLGuideHL"; hl.Size = UDim2.new(1,0,1,0); hl.BackgroundColor3 = ACCENTS[1]; hl.BackgroundTransparency = 0.88
        hl.BorderSizePixel = 0; hl.ZIndex = 40; hl.Parent = row; corner(7,hl)
        hl:SetAttribute("JLNoRepaint", true)
        local st = stroke(ACCENTS[1], 2, hl); st:SetAttribute("JLNoRepaint", true)
        local info = TweenInfo.new(.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
        createTween(hl, info, {BackgroundTransparency = 0.7}):Play()
        createTween(st, info, {Transparency = 0.75}):Play()
        GUIDE.pulses[#GUIDE.pulses + 1] = hl
        if duration and duration > 0 then trackedDelay(duration, function() if hl and hl.Parent then hl:Destroy() end end) end
        return hl
    end
    local function groupRules(o)
        if not o.Masters then return nil end
        local ml = o.Masters
        if type(ml) == "string" then ml = {ml} end
        local set = {}
        for _,m in ipairs(ml) do set[m] = true end
        return {list = ml, set = set, move = (o.Mode == "Move"), clear = o.ClearOthers ~= false}
    end
    function GUIDE.first(list,skip)
        for _,m in ipairs(list) do if m ~= skip and not GUIDE.met(m, nil) then return m end end
    end
    function GUIDE.start(src,n)
        GUIDE.cancel()
        local token = {}
        GUIDE.active = token
        trackedSpawn(function()
            local target = GUIDE.targetOf(n)
            local trow = target and target.Row
            local msg = n.Message or src.cfg.NeedsMessage
            if msg then JL:Notify({Title = n.Title or "Action required", Desc = msg, Type = "Warn", Duration = 3}) end
            if not (trow and trow.Parent) then GUIDE.active = nil; return end
            local base = n.Press and (tonumber(target:Get()) or 0) or nil
            if GUIDE.nav then GUIDE.nav(trow) end
            if GUIDE.active ~= token then return end
            GUIDE.pulse(trow)
            local t0 = clock()
            while GUIDE.active == token and clock() - t0 < (src.cfg.NeedsTimeout or 180) do
                if GUIDE.met(n, base) then break end
                task.wait(.15)
            end
            if GUIDE.active ~= token then return end
            GUIDE.stopPulse()
            if not GUIDE.met(n, base) then GUIDE.active = nil; return end
            local nxt = GUIDE.first(src.list, n)
            if nxt then GUIDE.start(src, nxt); return end
            GUIDE.active = nil
            if src.cfg.AutoReturn ~= false and src.row and src.row.Parent then
                task.wait(.25)
                if GUIDE.nav then GUIDE.nav(src.row) end
                GUIDE.pulse(src.row, 2.4)
            end
            if src.cfg.AutoApply and src.apply then src.apply() end
        end)
    end
    function GUIDE.block(o,row,apply)
        local list = o.Needs
        if list.Flag or list.Target then list = {list} end
        local first = GUIDE.first(list, nil)
        if not first then return false end
        GUIDE.start({row = row, cfg = o, list = list, apply = apply}, first)
        return true
    end

    return {
        Guide = GUIDE,
        GroupRules = groupRules
    }
end
-- Theme module factory. Theme palettes and repaint behavior are isolated from core.
local function createThemesModule(deps)
    local JL = deps.JL
    local C = deps.Colors
    local ACCENTS = deps.Accents
    local shared = deps.Shared
    local Color3 = deps.Color3
    local pcall = deps.PCall
    local pairs = deps.Pairs
    local ipairs = deps.IPairs
    local themes = {
        Midnight = {
            panel=Color3.fromRGB(40,40,44),    pHdr=Color3.fromRGB(31,31,35),
            border=Color3.fromRGB(66,66,72),   txt=Color3.fromRGB(240,240,242),
            dim=Color3.fromRGB(150,150,158),   togOn=Color3.fromRGB(46,204,113),
            togOff=Color3.fromRGB(28,28,32),   slTrack=Color3.fromRGB(58,58,64),
            btnBg=Color3.fromRGB(50,50,55),    btnHov=Color3.fromRGB(66,66,73),
            sidebar=Color3.fromRGB(28,28,31),  fpsGrn=Color3.fromRGB(72,214,92),
            badge=Color3.fromRGB(33,33,37),    badgeHi=Color3.fromRGB(50,60,90),
            divLine=Color3.fromRGB(70,70,76),  input=Color3.fromRGB(50,50,55),
            danger=Color3.fromRGB(200,68,68),  backdrop=Color3.fromRGB(16,16,18),
            accents={Color3.fromRGB(82,152,255),Color3.fromRGB(148,92,255),Color3.fromRGB(72,198,138),
                     Color3.fromRGB(255,132,72),Color3.fromRGB(255,72,108),Color3.fromRGB(72,208,208)},
        },
        Nord = {
            panel=Color3.fromRGB(46,52,64),    pHdr=Color3.fromRGB(38,43,53),
            border=Color3.fromRGB(76,86,106),  txt=Color3.fromRGB(236,239,244),
            dim=Color3.fromRGB(148,161,178),   togOn=Color3.fromRGB(163,190,140),
            togOff=Color3.fromRGB(30,34,42),   slTrack=Color3.fromRGB(59,66,82),
            btnBg=Color3.fromRGB(59,66,82),    btnHov=Color3.fromRGB(76,86,106),
            sidebar=Color3.fromRGB(36,41,51),  fpsGrn=Color3.fromRGB(163,190,140),
            badge=Color3.fromRGB(41,46,57),    badgeHi=Color3.fromRGB(59,81,108),
            divLine=Color3.fromRGB(76,86,106), input=Color3.fromRGB(59,66,82),
            danger=Color3.fromRGB(191,97,106), backdrop=Color3.fromRGB(22,25,31),
            accents={Color3.fromRGB(136,192,208),Color3.fromRGB(129,161,193),Color3.fromRGB(94,129,172),
                     Color3.fromRGB(163,190,140),Color3.fromRGB(235,203,139),Color3.fromRGB(180,142,173)},
        },
        Dracula = {
            panel=Color3.fromRGB(47,50,69),    pHdr=Color3.fromRGB(33,34,44),
            border=Color3.fromRGB(68,71,90),   txt=Color3.fromRGB(248,248,242),
            dim=Color3.fromRGB(98,114,164),    togOn=Color3.fromRGB(80,250,123),
            togOff=Color3.fromRGB(26,27,35),   slTrack=Color3.fromRGB(60,63,82),
            btnBg=Color3.fromRGB(58,61,80),    btnHov=Color3.fromRGB(74,77,98),
            sidebar=Color3.fromRGB(30,31,41),  fpsGrn=Color3.fromRGB(80,250,123),
            badge=Color3.fromRGB(36,37,48),    badgeHi=Color3.fromRGB(68,55,92),
            divLine=Color3.fromRGB(68,71,90),  input=Color3.fromRGB(58,61,80),
            danger=Color3.fromRGB(255,85,85),  backdrop=Color3.fromRGB(19,20,26),
            accents={Color3.fromRGB(255,121,198),Color3.fromRGB(189,147,249),Color3.fromRGB(80,250,123),
                     Color3.fromRGB(255,184,108),Color3.fromRGB(139,233,253),Color3.fromRGB(255,85,85)},
        },
        Emerald = {
            panel=Color3.fromRGB(24,36,30),    pHdr=Color3.fromRGB(17,27,22),
            border=Color3.fromRGB(45,71,58),   txt=Color3.fromRGB(228,242,234),
            dim=Color3.fromRGB(126,161,143),   togOn=Color3.fromRGB(52,211,153),
            togOff=Color3.fromRGB(14,22,18),   slTrack=Color3.fromRGB(37,58,48),
            btnBg=Color3.fromRGB(33,51,42),    btnHov=Color3.fromRGB(45,71,58),
            sidebar=Color3.fromRGB(16,25,21),  fpsGrn=Color3.fromRGB(74,222,128),
            badge=Color3.fromRGB(19,29,24),    badgeHi=Color3.fromRGB(24,64,48),
            divLine=Color3.fromRGB(45,71,58),  input=Color3.fromRGB(33,51,42),
            danger=Color3.fromRGB(220,90,90),  backdrop=Color3.fromRGB(9,15,12),
            accents={Color3.fromRGB(52,211,153),Color3.fromRGB(16,185,129),Color3.fromRGB(110,231,183),
                     Color3.fromRGB(251,191,36),Color3.fromRGB(34,211,238),Color3.fromRGB(163,230,182)},
        },
        Crimson = {
            panel=Color3.fromRGB(36,20,23),    pHdr=Color3.fromRGB(26,14,16),
            border=Color3.fromRGB(74,32,40),   txt=Color3.fromRGB(245,230,232),
            dim=Color3.fromRGB(166,122,128),   togOn=Color3.fromRGB(239,68,68),
            togOff=Color3.fromRGB(20,11,12),   slTrack=Color3.fromRGB(58,32,37),
            btnBg=Color3.fromRGB(48,27,31),    btnHov=Color3.fromRGB(74,32,40),
            sidebar=Color3.fromRGB(24,13,15),  fpsGrn=Color3.fromRGB(129,222,105),
            badge=Color3.fromRGB(28,16,18),    badgeHi=Color3.fromRGB(74,24,30),
            divLine=Color3.fromRGB(74,32,40),  input=Color3.fromRGB(48,27,31),
            danger=Color3.fromRGB(220,38,38),  backdrop=Color3.fromRGB(12,7,8),
            accents={Color3.fromRGB(239,68,68),Color3.fromRGB(248,113,113),Color3.fromRGB(251,146,60),
                     Color3.fromRGB(251,191,36),Color3.fromRGB(255,107,129),Color3.fromRGB(190,60,60)},
        },
        Cyberpunk = {
            panel=Color3.fromRGB(20,18,28),    pHdr=Color3.fromRGB(12,10,18),
            border=Color3.fromRGB(58,42,82),   txt=Color3.fromRGB(240,233,255),
            dim=Color3.fromRGB(139,122,168),   togOn=Color3.fromRGB(5,255,161),
            togOff=Color3.fromRGB(10,9,16),    slTrack=Color3.fromRGB(42,34,58),
            btnBg=Color3.fromRGB(34,28,48),    btnHov=Color3.fromRGB(58,42,82),
            sidebar=Color3.fromRGB(14,12,20),  fpsGrn=Color3.fromRGB(5,255,161),
            badge=Color3.fromRGB(17,14,24),    badgeHi=Color3.fromRGB(58,20,72),
            divLine=Color3.fromRGB(58,42,82),  input=Color3.fromRGB(34,28,48),
            danger=Color3.fromRGB(255,46,146), backdrop=Color3.fromRGB(8,6,13),
            accents={Color3.fromRGB(255,46,146),Color3.fromRGB(0,245,255),Color3.fromRGB(176,38,255),
                     Color3.fromRGB(255,225,86),Color3.fromRGB(5,255,161),Color3.fromRGB(255,110,199)},
        },
        Amoled = {
            panel=Color3.fromRGB(8,8,8),       pHdr=Color3.fromRGB(3,3,3),
            border=Color3.fromRGB(32,32,32),   txt=Color3.fromRGB(245,245,245),
            dim=Color3.fromRGB(140,140,140),   togOn=Color3.fromRGB(59,130,246),
            togOff=Color3.fromRGB(2,2,2),      slTrack=Color3.fromRGB(28,28,28),
            btnBg=Color3.fromRGB(18,18,18),    btnHov=Color3.fromRGB(32,32,32),
            sidebar=Color3.fromRGB(4,4,4),     fpsGrn=Color3.fromRGB(74,222,128),
            badge=Color3.fromRGB(5,5,5),       badgeHi=Color3.fromRGB(20,28,44),
            divLine=Color3.fromRGB(34,34,34),  input=Color3.fromRGB(18,18,18),
            danger=Color3.fromRGB(239,68,68),  backdrop=Color3.fromRGB(2,2,2),
            accents={Color3.fromRGB(59,130,246),Color3.fromRGB(168,85,247),Color3.fromRGB(16,185,129),
                     Color3.fromRGB(245,158,11),Color3.fromRGB(236,72,153),Color3.fromRGB(6,182,212)},
        },
        Daylight = {
            panel=Color3.fromRGB(252,252,253), pHdr=Color3.fromRGB(243,244,247),
            border=Color3.fromRGB(222,225,231),txt=Color3.fromRGB(28,30,36),
            dim=Color3.fromRGB(120,126,138),   togOn=Color3.fromRGB(34,197,94),
            togOff=Color3.fromRGB(214,217,224),slTrack=Color3.fromRGB(224,227,233),
            btnBg=Color3.fromRGB(240,241,245), btnHov=Color3.fromRGB(226,229,236),
            sidebar=Color3.fromRGB(246,247,250),fpsGrn=Color3.fromRGB(22,163,74),
            badge=Color3.fromRGB(252,252,253), badgeHi=Color3.fromRGB(223,232,255),
            divLine=Color3.fromRGB(222,225,231),input=Color3.fromRGB(240,241,245),
            danger=Color3.fromRGB(220,38,38),  backdrop=Color3.fromRGB(252,252,253),
            accents={Color3.fromRGB(37,99,235),Color3.fromRGB(124,58,237),Color3.fromRGB(5,150,105),
                     Color3.fromRGB(217,119,6),Color3.fromRGB(219,39,119),Color3.fromRGB(8,145,178)},
        },
    }
    JL._themeOrder = {"Midnight","Nord","Dracula","Emerald","Crimson","Cyberpunk","Amoled","Daylight"}
    JL._currentTheme = "Midnight"
    JL._userTheme = "Midnight"
    JL._activeWin, JL._activeBadge = nil, nil
    JL._noRepaintRoots = {}
    local function walkRepaint(root,swap)
        local function excluded(obj)
            for _,r in ipairs(JL._noRepaintRoots) do
                if r and r.Parent and (obj == r or obj:IsDescendantOf(r)) then return true end
            end
            return false
        end
        local function paint(obj)
            if excluded(obj) then return end
            if obj:GetAttribute("JLNoRepaint") then return end
            pcall(function()
                if obj:IsA("UIStroke") then
                    local nv = swap[obj.Color:ToHex()]; if nv then obj.Color = nv end
                elseif obj:IsA("ImageLabel") or obj:IsA("ImageButton") then
                    local nv = swap[obj.ImageColor3:ToHex()]; if nv then obj.ImageColor3 = nv end
                    if obj.BackgroundTransparency < 1 then local nv2 = swap[obj.BackgroundColor3:ToHex()]; if nv2 then obj.BackgroundColor3 = nv2 end end
                elseif obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then
                    local nv = swap[obj.TextColor3:ToHex()]; if nv then obj.TextColor3 = nv end
                    if obj.BackgroundTransparency < 1 then local nv2 = swap[obj.BackgroundColor3:ToHex()]; if nv2 then obj.BackgroundColor3 = nv2 end end
                elseif obj:IsA("Frame") or obj:IsA("ScrollingFrame") then
                    if obj.BackgroundTransparency < 1 then local nv = swap[obj.BackgroundColor3:ToHex()]; if nv then obj.BackgroundColor3 = nv end end
                end
            end)
        end
        paint(root)
        for _,d in ipairs(root:GetDescendants()) do paint(d) end
    end
    local function applyTheme(name,persist)
        local theme = themes[name]; if not theme then return false end
        local oldRoles = {}; for k,v in pairs(C) do oldRoles[k] = v end
        local oldAccents = {}; for i,v in ipairs(ACCENTS) do oldAccents[i] = v end
        for k,v in pairs(theme) do if k ~= "accents" then C[k] = v end end
        if theme.accents then for i,v in ipairs(theme.accents) do ACCENTS[i] = v end end
        JL._currentTheme = name
        local swap = {}
        for k,v in pairs(oldRoles) do if C[k] then swap[v:ToHex()] = C[k] end end
        for i,v in ipairs(oldAccents) do if ACCENTS[i] then swap[v:ToHex()] = ACCENTS[i] end end
        if JL._activeWin then walkRepaint(JL._activeWin, swap) end
        if JL._activeBadge then walkRepaint(JL._activeBadge, swap) end
        for _,nd in ipairs(shared._JLNotifs or {}) do if nd and nd.f then walkRepaint(nd.f, swap) end end
        for _,r in ipairs(JL._extraRoots or {}) do if r and r.Parent then walkRepaint(r, swap) end end
        for _,fn in ipairs(JL._themeHooks or {}) do pcall(fn, name) end
        if persist then pcall(function() if JL._activeCfgSet then JL._activeCfgSet("_theme", name) end end) end
        return true
    end
    function JL:SetTheme(name)
        if not themes[name] then return false end
        JL._userTheme = name
        return applyTheme(name, true)
    end
    function JL:GetTheme() return JL._currentTheme end
    return themes
end
-- Lifecycle module factory. Owns tracked resources, async tasks, connections, and tweens.
local function createLifecycleModule(deps)
    local TS = deps.TweenService
    local TweenInfo = deps.TweenInfo
    local Enum = deps.Enum
    local Task = deps.Task
    local Typeof = deps.Typeof
    local PCall = deps.PCall
    local Pack = deps.Pack
    local Unpack = deps.Unpack
    local Error = deps.Error
    local Type = deps.Type
    local Pairs = deps.Pairs
    local IPairs = deps.IPairs
    local IsDisposed = deps.IsDisposed
    local connections = {}
    local resources = {}
    local threads = {}
    local tweens = {}

    local function cleanupResource(resource, cleanup)
        PCall(function()
            if cleanup then cleanup(resource); return end
            local kind = Typeof(resource)
            if kind == "RBXScriptConnection" then resource:Disconnect()
            elseif kind == "Instance" then resource:Destroy()
            elseif kind == "thread" then Task.cancel(resource)
            elseif Type(resource) == "function" then resource()
            elseif Type(resource) == "table" then
                if resource.Destroy then resource:Destroy()
                elseif resource.Disconnect then resource:Disconnect()
                elseif resource.Cancel then resource:Cancel() end
            end
        end)
    end

    local function trackedRunner(record, callback)
        return function(...)
            if IsDisposed() then threads[record] = nil; return end
            local result = Pack(PCall(callback, ...))
            threads[record] = nil
            if not result[1] then Error(result[2], 0) end
            return Unpack(result, 2, result.n)
        end
    end

    local function trackedSpawn(callback, ...)
        if IsDisposed() then return nil end
        local record = {}; threads[record] = true
        record.thread = Task.spawn(trackedRunner(record, callback), ...)
        return record.thread
    end

    local function trackedDelay(seconds, callback, ...)
        if IsDisposed() then return nil end
        local record = {}; threads[record] = true
        record.thread = Task.delay(seconds, trackedRunner(record, callback), ...)
        return record.thread
    end

    local function trackedDefer(callback, ...)
        if IsDisposed() then return nil end
        local record = {}; threads[record] = true
        record.thread = Task.defer(trackedRunner(record, callback), ...)
        return record.thread
    end

    local function keep(connection)
        if connection then connections[#connections + 1] = connection end
        return connection
    end

    local function createTween(...)
        local tween = TS:Create(...)
        local record = {tween = tween}
        tweens[record] = true
        record.connection = tween.Completed:Connect(function()
            tweens[record] = nil
            if record.connection then PCall(function() record.connection:Disconnect() end) end
        end)
        return tween
    end

    local function tw(object, properties, duration, style, direction)
        createTween(object, TweenInfo.new(duration or .2, style or Enum.EasingStyle.Quart, direction or Enum.EasingDirection.Out), properties):Play()
    end

    local function cleanupResources()
        for record in Pairs(tweens) do
            tweens[record] = nil
            if record.connection then PCall(function() record.connection:Disconnect() end) end
            if record.tween then
                PCall(function() record.tween:Cancel() end)
                PCall(function() record.tween:Destroy() end)
            end
        end
        for record in Pairs(threads) do
            if record.thread then PCall(Task.cancel, record.thread) end
            threads[record] = nil
        end
        for i = #resources, 1, -1 do
            local item = resources[i]
            resources[i] = nil
            if item then PCall(cleanupResource, item.resource, item.cleanup) end
        end
    end

    return {
        Connections = connections,
        Resources = resources,
        Threads = threads,
        Tweens = tweens,
        CleanupResource = cleanupResource,
        CleanupResources = cleanupResources,
        Keep = keep,
        TrackedSpawn = trackedSpawn,
        TrackedDelay = trackedDelay,
        TrackedDefer = trackedDefer,
        CreateTween = createTween,
        Tween = tw
    }
end
-- UI primitives module factory. Shared low-level UI helpers are injected explicitly.
local function createUIPrimitivesModule(deps)
    local UIS = deps.UserInputService
    local Enum = deps.Enum
    local Vector2 = deps.Vector2
    local UDim2 = deps.UDim2
    local UDim = deps.UDim
    local Instance = deps.Instance
    local TextService = deps.TextService
    local G = deps.Font
    local C = deps.Colors
    local keep = deps.Keep
    local pcall = deps.PCall
    local math = deps.Math
    local function touchLast() return UIS:GetLastInputType() == Enum.UserInputType.Touch end
    local function corner(r,p) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0,r); c.Parent = p; return c end
    local function stroke(col,t,p) local s = Instance.new("UIStroke"); s.Color = col; s.Thickness = t; s.Parent = p; return s end
    local function pad(l,r,t,b,p)
        local u = Instance.new("UIPadding")
        u.PaddingLeft = UDim.new(0,l); u.PaddingRight = UDim.new(0,r); u.PaddingTop = UDim.new(0,t); u.PaddingBottom = UDim.new(0,b)
        u.Parent = p; return u
    end
    local function newTxt(props)
        local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.BorderSizePixel = 0
        l.Font = props.Font or G; l.TextSize = props.Size or 11
        l.TextColor3 = props.Color or C.txt; l.Text = props.Text or ""
        l.TextXAlignment = props.XAlign or Enum.TextXAlignment.Left
        l.TextTruncate = Enum.TextTruncate.AtEnd; l.ZIndex = props.Z or 17
        if props.Wrap then l.TextWrapped = true; l.TextTruncate = Enum.TextTruncate.None end
        l.Size = props.Sz or UDim2.new(1,0,1,0); l.Position = props.Pos or UDim2.new(0,0,0,0)
        l.Parent = props.Parent; return l
    end
    local function fitH(text,size,font,w,minH,padV)
        local ok,b = pcall(function()
            return TextService:GetTextSize(tostring(text), size, font, Vector2.new(math.max(w,20), 10000))
        end)
        local th = ok and b.Y or (size + 2)
        return math.max(minH, th + padV)
    end
    local function isPtr(i)
        return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
    end
    local function beginDrag(onMove,onEnd)
        local c1,c2
        c1 = keep(UIS.InputChanged:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then onMove(i) end
        end))
        c2 = keep(UIS.InputEnded:Connect(function(i)
            if isPtr(i) then c1:Disconnect(); c2:Disconnect(); if onEnd then onEnd() end end
        end))
    end
    local function draggable(handle,frame,onTap,onDragEnd)
        handle.InputBegan:Connect(function(i)
            if not isPtr(i) then return end
            local ds = Vector2.new(i.Position.X, i.Position.Y); local sp = frame.Position; local moved = false
            beginDrag(function(m)
                local d = Vector2.new(m.Position.X, m.Position.Y) - ds
                if d.Magnitude > 8 then moved = true end
                if moved then frame.Position = UDim2.new(sp.X.Scale, sp.X.Offset + d.X, sp.Y.Scale, sp.Y.Offset + d.Y) end
            end, function()
                if moved and onDragEnd then onDragEnd(frame.Position)
                elseif not moved and onTap then onTap() end
            end)
        end)
    end
    return {
        TouchLast = touchLast,
        Corner = corner,
        Stroke = stroke,
        Pad = pad,
        NewText = newTxt,
        FitHeight = fitH,
        IsPointer = isPtr,
        BeginDrag = beginDrag,
        Draggable = draggable
    }
end
local function createControlHelpersModule(deps)
    local Color3 = deps.Color3
    local Math = deps.Math
    local String = deps.String
    local ToString = deps.ToString

    local function skinKnob(knob, knobStroke)
        knob.BackgroundTransparency = 0
        knob.BackgroundColor3 = Color3.new(1, 1, 1)
        knobStroke.Color = Color3.fromRGB(20, 20, 24)
        knobStroke.Transparency = 0
    end

    local function decimalsOf(step)
        local d = ToString(step):match("%.(%d+)$")
        return d and #d or 0
    end

    local function fmtNum(v, dec)
        if dec <= 0 then return ToString(Math.floor(v + 0.5)) end
        local s = String.format("%." .. dec .. "f", v)
        s = s:gsub("0+$", ""):gsub("%.$", "")
        return s
    end

    local function snap(v, vmin, vmax, step)
        v = Math.clamp(v, vmin, vmax)
        v = vmin + Math.floor((v - vmin) / step + 0.5) * step
        local m = 10 ^ decimalsOf(step)
        v = Math.floor(v * m + 0.5) / m
        return Math.clamp(v, vmin, vmax)
    end

    return {
        SkinKnob = skinKnob,
        DecimalsOf = decimalsOf,
        FormatNumber = fmtNum,
        Snap = snap
    }
end
local JL = {}; JL.Flags = {}; JL._winOpen = false; JL._listening = false; JL.Version = "5.0.0"
JL._registry = {}; JL._noSave = {}

local Workspace = createWorkspaceModule({
    Shared = shared,
    ReadFile = readfile,
    WriteFile = writefile,
    IsFolder = isfolder,
    MakeFolder = makefolder,
    LoadString = loadstring,
})
local _workspace = Workspace.Workspace
local saveWorkspaceSettings = Workspace.SaveSettings
local resolveHubIdentity = Workspace.ResolveHubIdentity
local scopedGuiName = Workspace.ScopedGuiName
local registerHubGui = Workspace.RegisterGui
local _hubGuiRoots = Workspace.GuiRoots
local TS          = game:GetService("TweenService")
local UIS         = game:GetService("UserInputService")
local HTTP        = game:GetService("HttpService")
local TextService = game:GetService("TextService")
local RunSvc      = game:GetService("RunService")
local LP          = game:GetService("Players").LocalPlayer
local PG          = LP:WaitForChild("PlayerGui")
local GB = Enum.Font.GothamBold
local GM = Enum.Font.GothamMedium
local G  = Enum.Font.Gotham
local C = {
    panel   = Color3.fromRGB(40,40,44),   pHdr    = Color3.fromRGB(31,31,35),
    border  = Color3.fromRGB(66,66,72),   txt     = Color3.fromRGB(240,240,242),
    dim     = Color3.fromRGB(150,150,158),togOn   = Color3.fromRGB(46,204,113),
    togOff  = Color3.fromRGB(28,28,32),   slTrack = Color3.fromRGB(58,58,64),
    btnBg   = Color3.fromRGB(50,50,55),   btnHov  = Color3.fromRGB(66,66,73),
    sidebar = Color3.fromRGB(28,28,31),   fpsGrn  = Color3.fromRGB(72,214,92),
    badge   = Color3.fromRGB(33,33,37),   badgeHi = Color3.fromRGB(50,60,90),
    divLine = Color3.fromRGB(70,70,76),   input   = Color3.fromRGB(50,50,55),
    danger  = Color3.fromRGB(200,68,68),  backdrop= Color3.fromRGB(16,16,18),
}
local ACCENTS = {
    Color3.fromRGB(82,152,255), Color3.fromRGB(148,92,255),
    Color3.fromRGB(72,198,138), Color3.fromRGB(255,132,72),
    Color3.fromRGB(255,72,108), Color3.fromRGB(72,208,208),
}

-- Named colors are generated from a compact base palette; shades are never stored individually.
local COLOR_BASES = {
    Red = Color3.fromRGB(244,67,54), Pink = Color3.fromRGB(233,30,99),
    Purple = Color3.fromRGB(156,39,176), DeepPurple = Color3.fromRGB(103,58,183),
    Indigo = Color3.fromRGB(63,81,181), Blue = Color3.fromRGB(33,150,243),
    LightBlue = Color3.fromRGB(3,169,244), Cyan = Color3.fromRGB(0,188,212),
    Teal = Color3.fromRGB(0,150,136), Green = Color3.fromRGB(76,175,80),
    LightGreen = Color3.fromRGB(139,195,74), Lime = Color3.fromRGB(205,220,57),
    Yellow = Color3.fromRGB(255,235,59), Amber = Color3.fromRGB(255,193,7),
    Orange = Color3.fromRGB(255,152,0), DeepOrange = Color3.fromRGB(255,87,34),
    Brown = Color3.fromRGB(121,85,72), Gray = Color3.fromRGB(158,158,158),
    BlueGray = Color3.fromRGB(96,125,139), White = Color3.fromRGB(255,255,255),
    Black = Color3.fromRGB(25,25,25),
}
local COLOR_SHADES = {
    [50] = {1.48, 0.18}, [100] = {1.35, 0.30}, [200] = {1.22, 0.48},
    [300] = {1.10, 0.68}, [400] = {1.04, 0.86}, [500] = {1, 1},
    [600] = {0.88, 1.08}, [700] = {0.75, 1.14},
    [800] = {0.62, 1.18}, [900] = {0.49, 1.20},
}
local COLOR_ALIASES = {
    Aqua = "Cyan", Magenta = "Pink", Violet = "Purple",
    Grey = "Gray", Silver = "Gray", Navy = "Blue",
    Gold = "Amber", Maroon = "Red",
}
local function resolveColor(value)
    if typeof(value) == "Color3" then return value end
    if type(value) ~= "string" then return nil end
    local name, shade = value:match("^%s*([%a]+)%s*:%s*(%d+)%s*$")
    if not name then name = value:match("^%s*([%a]+)%s*$") end
    if not name then return nil end
    local normalized = name:lower():gsub("[%s_%-]", "")
    local key
    for paletteName in pairs(COLOR_BASES) do
        if paletteName:lower():gsub("[%s_%-]", "") == normalized then key = paletteName; break end
    end
    if not key then
        for alias, target in pairs(COLOR_ALIASES) do
            if alias:lower():gsub("[%s_%-]", "") == normalized then key = target; break end
        end
    end
    local base = key and COLOR_BASES[key]
    if not base then return nil end
    if not shade then return base end
    local shadeNumber = tonumber(shade)
    local settings = COLOR_SHADES[shadeNumber]
    if not settings then return nil end
    local h, s, v = base:ToHSV()
    return Color3.fromHSV(h, math.clamp(s * settings[2], 0, 1), math.clamp(v * settings[1], 0, 1))
end
JL.Color = resolveColor
JL.GetColor = function(_, value) return resolveColor(value) end

local _ai = 0
local function nxAc() _ai = _ai + 1; return ACCENTS[((_ai - 1) % #ACCENTS) + 1] end
local _disposed = false
local Lifecycle = createLifecycleModule({
    TweenService = TS,
    TweenInfo = TweenInfo,
    Enum = Enum,
    Task = task,
    Typeof = typeof,
    PCall = pcall,
    Pack = table.pack,
    Unpack = table.unpack,
    Error = error,
    Type = type,
    Pairs = pairs,
    IPairs = ipairs,
    IsDisposed = function() return _disposed end
})
local _conns = Lifecycle.Connections
local _resources = Lifecycle.Resources
local _threads = Lifecycle.Threads
local cleanupResource = Lifecycle.CleanupResource
local cleanupResources = Lifecycle.CleanupResources
local keep = Lifecycle.Keep
local trackedSpawn = Lifecycle.TrackedSpawn
local trackedDelay = Lifecycle.TrackedDelay
local trackedDefer = Lifecycle.TrackedDefer
local createTween = Lifecycle.CreateTween
local tw = Lifecycle.Tween
function JL:Track(resource, cleanup)
    if resource == nil then return nil end
    if _disposed then cleanupResource(resource, cleanup); return resource end
    _resources[#_resources + 1] = {resource = resource, cleanup = cleanup}
    return resource
end
function JL:Connect(signal, callback)
    if _disposed then return nil end
    return keep(signal:Connect(callback))
end
function JL:Spawn(callback, ...)
    return trackedSpawn(callback, ...)
end
function JL:Delay(seconds, callback, ...)
    return trackedDelay(seconds, callback, ...)
end
function JL:Defer(callback, ...)
    return trackedDefer(callback, ...)
end
function JL:OnUnload(callback)
    if type(callback) ~= "function" then return false end
    if _disposed then pcall(callback); return false end
    self._unloadHooks[#self._unloadHooks + 1] = callback
    return true
end
function JL:IsAlive() return not _disposed end
function JL:GetCleanupStats()
    local connections, threads = 0, 0
    for _,connection in ipairs(_conns) do
        if connection and connection.Connected then connections = connections + 1 end
    end
    for _ in pairs(_threads) do threads = threads + 1 end
    return {Connections = connections, Threads = threads, Resources = #_resources, Alive = not _disposed}
end
local UIPrimitives = createUIPrimitivesModule({
    UserInputService = UIS,
    Enum = Enum,
    Vector2 = Vector2,
    UDim2 = UDim2,
    UDim = UDim,
    Instance = Instance,
    TextService = TextService,
    Font = G,
    Colors = C,
    Keep = keep,
    PCall = pcall,
    Math = math
})
local touchLast = UIPrimitives.TouchLast
local corner = UIPrimitives.Corner
local stroke = UIPrimitives.Stroke
local pad = UIPrimitives.Pad
local newTxt = UIPrimitives.NewText
local fitH = UIPrimitives.FitHeight
local isPtr = UIPrimitives.IsPointer
local beginDrag = UIPrimitives.BeginDrag
local draggable = UIPrimitives.Draggable
local Icons = createIconsModule({
    JL = JL,
    BoldFont = GB,
    Colors = C,
    Instance = Instance,
    Enum = Enum,
    UDim2 = UDim2,
    Vector2 = Vector2,
    Typeof = typeof,
    Game = game,
    LoadString = loadstring,
    Task = task
})
local mkIcon = Icons.Make
local resolveIcon = Icons.Resolve
local Backgrounds = createBackgroundsModule({
    JL = JL,
    Enum = Enum,
    Instance = Instance,
    UDim2 = UDim2,
    Color3 = Color3,
    Vector2 = Vector2,
    Task = task,
    Clock = os.clock,
    Math = math,
    TrackedSpawn = trackedSpawn,
    Corner = corner
})
local BG = Backgrounds.BG
JL._secPanels = setmetatable({}, {__mode = "k"})
JL._searchPageTargets = {}
local GuideModule = createGuideModule({
    JL = JL,
    Instance = Instance,
    UDim2 = UDim2,
    Accents = ACCENTS,
    Corner = corner,
    Stroke = stroke,
    TweenInfo = TweenInfo,
    Enum = Enum,
    CreateTween = createTween,
    TrackedDelay = trackedDelay,
    TrackedSpawn = trackedSpawn,
    Task = task,
    Clock = os.clock
})
local GUIDE = GuideModule.Guide
local groupRules = GuideModule.GroupRules
JL._themes = createThemesModule({
    JL = JL,
    Colors = C,
    Accents = ACCENTS,
    Shared = shared,
    Color3 = Color3,
    PCall = pcall,
    Pairs = pairs,
    IPairs = ipairs
})
-- Seasonal Themes удалены (были нестабильны). Старые вызовы оставлены пустышками, чтобы чужие скрипты не падали.
function JL:SetSeason() end
function JL:GetSeason() return nil end
function JL:SetSeasonTheme() end
function JL:SetSeasonIcons() end
local ControlHelpers = createControlHelpersModule({
    Color3 = Color3,
    Math = math,
    String = string,
    ToString = tostring
})
local skinKnob = ControlHelpers.SkinKnob
local decimalsOf = ControlHelpers.DecimalsOf
local fmtNum = ControlHelpers.FormatNumber
local snap = ControlHelpers.Snap
-- Config module factory. Dependencies are injected; config state stays private.
local function createConfigModule(deps)
    local JL = deps.JL
    local _workspace = deps.Workspace
    local HTTP = deps.HTTP
    local readfile = deps.ReadFile
    local writefile = deps.WriteFile
    local isfolder = deps.IsFolder
    local makefolder = deps.MakeFolder
    local loadstring = deps.LoadString
    local task = deps.Task

    local _cfgFile = nil
    local _cfgData = {}
    local _memData = {}
    local _globalSettingsFile = "JustX/Settings.lua"
    _workspace.GlobalSettings = type(_workspace.GlobalSettings) == "table" and _workspace.GlobalSettings or {}
    _workspace.GlobalSettingsEnabled = _workspace.GlobalSettingsEnabled ~= false
    _workspace.GlobalSettingsLoaded = _workspace.GlobalSettingsLoaded == true
    local _globalSettingsData = _workspace.GlobalSettings
    local _applyingPreset = false
    local _presetSettingsOverrides = {}
    local _autoSave = true
    local _addonAutoSave = false
    JL._autoSave = _autoSave; JL._addonAutoSave = _addonAutoSave
    JL._globalSettingsEnabled = _workspace.GlobalSettingsEnabled ~= false

local function safeFileName(value)
    local name = tostring(value or "JustLib")
    name = name:gsub("[\\/:*?\"<>|]", "_"):gsub("[%c]", "_")
    name = name:gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" or name == "." or name == ".." then name = "JustLib" end
    return name
end
local function ensureFolder(path)
    if type(path) ~= "string" or path == "" then return false end
    local current = ""
    for part in string.gmatch(path, "[^/\\]+") do
        current = (current == "") and part or (current .. "/" .. part)
        local exists = false
        if isfolder then
            local ok, result = pcall(isfolder, current)
            exists = ok and result == true
        end
        if not exists and makefolder then pcall(makefolder, current) end
    end
    if isfolder then
        local ok, result = pcall(isfolder, path)
        return ok and result == true
    end
    return makefolder ~= nil
end
local function serializeLua(value, seen)
    local kind = type(value)
    if kind == "string" then return string.format("%q", value) end
    if kind == "number" then
        if value ~= value or value == math.huge or value == -math.huge then return "0" end
        return tostring(value)
    end
    if kind == "boolean" then return tostring(value) end
    if kind ~= "table" then return "nil" end
    seen = seen or {}
    if seen[value] then return "{}" end
    seen[value] = true
    local parts = {}
    for key, item in pairs(value) do
        local keyType = type(key)
        if keyType == "string" or keyType == "number" then
            parts[#parts + 1] = "[" .. serializeLua(key, seen) .. "]=" .. serializeLua(item, seen)
        end
    end
    seen[value] = nil
    return "{" .. table.concat(parts, ",") .. "}"
end
local function isLibrarySetting(flag)
    if type(flag) ~= "string" or flag:sub(1,1) ~= "_" then return false end
    local excluded = {
        _autosave = true, _addons_autosave = true, _autoload = true,
        _autoload_name = true, _preset_save_settings = true,
        _global_settings = true, _enabled = true, _jl_changelog_seen_version = true,
    }
    return not excluded[flag]
end
local function saveGlobalSettings()
    if not writefile or _workspace.GlobalSaveQueued then return end
    _workspace.GlobalSaveQueued = true
    -- This write belongs to the shared workspace, not to one hub's lifetime.
    task.delay(.4, function()
        _workspace.GlobalSaveQueued = false
        ensureFolder("JustX")
        _globalSettingsData._enabled = _workspace.GlobalSettingsEnabled ~= false
        pcall(function()
            writefile(_globalSettingsFile, "return " .. serializeLua(_globalSettingsData))
        end)
    end)
end
local function loadGlobalSettings()
    if not _workspace.GlobalSettingsLoaded then
        local loaded = {}
        if readfile then
            local ok, raw = pcall(readfile, _globalSettingsFile)
            if ok and type(raw) == "string" and raw ~= "" and type(loadstring) == "function" then
                local okFn, fn = pcall(loadstring, raw)
                if okFn and type(fn) == "function" then
                    local okData, data = pcall(fn)
                    if okData and type(data) == "table" then loaded = data end
                end
            end
        end
        for key in pairs(_globalSettingsData) do _globalSettingsData[key] = nil end
        for key, value in pairs(loaded) do _globalSettingsData[key] = value end
        _workspace.GlobalSettingsEnabled = _globalSettingsData._enabled ~= false
        _workspace.GlobalSettingsLoaded = true
    end
    JL._globalSettingsEnabled = _workspace.GlobalSettingsEnabled ~= false
end
local function persistable(flag)
    if type(flag) ~= "string" then return true end
    if flag:sub(1,1) == "_" then return true end -- настройки интерфейса сохраняются всегда
    if flag:sub(1,6) == "addon." then return _addonAutoSave == true end
    return _autoSave ~= false
end
local function cfgLoad(name)
    loadGlobalSettings()
    local configName = safeFileName(name)
    ensureFolder("JustX/Configs")
    _cfgFile = "JustX/Configs/" .. configName .. ".json"
    for key in pairs(_cfgData) do _cfgData[key] = nil end
    local pendingSave = _workspace.ConfigSaveQueue[_cfgFile]
    if pendingSave and type(pendingSave.data) == "string" and pendingSave.data ~= "" then
        local decodeOk, data = pcall(HTTP.JSONDecode, HTTP, pendingSave.data)
        if decodeOk and type(data) == "table" then for key, value in pairs(data) do _cfgData[key] = value end end
    elseif readfile then
        local ok, raw = pcall(readfile, _cfgFile)
        if (not ok or not raw or raw == "") then
            local legacyPath = tostring(name) .. ".json"
            local oldOk, oldRaw = pcall(readfile, legacyPath)
            if oldOk and type(oldRaw) == "string" and oldRaw ~= "" then
                local decodeOk, oldData = pcall(HTTP.JSONDecode, HTTP, oldRaw)
                if decodeOk and type(oldData) == "table" then
                    for key, value in pairs(oldData) do _cfgData[key] = value end
                    if writefile then pcall(writefile, _cfgFile, oldRaw) end
                end
            end
        else
            local decodeOk, data = pcall(HTTP.JSONDecode, HTTP, raw)
            if decodeOk and type(data) == "table" then for key, value in pairs(data) do _cfgData[key] = value end end
        end
    end
    _autoSave = (_cfgData._autosave ~= false)
    _addonAutoSave = (_cfgData._addons_autosave == true)
    JL._autoSave = _autoSave; JL._addonAutoSave = _addonAutoSave
    if _workspace.GlobalSettingsEnabled then
        local seeded = false
        for flag,val in pairs(_cfgData) do
            if isLibrarySetting(flag) and _globalSettingsData[flag] == nil then
                _globalSettingsData[flag] = val
                seeded = true
            end
        end
        if seeded then saveGlobalSettings() end
    end
    return _cfgFile
end
local function cfgSave()
    if not (_cfgFile and writefile) then return end
    local okEncode, encoded = pcall(HTTP.JSONEncode, HTTP, _cfgData)
    if not okEncode or type(encoded) ~= "string" then return end
    local path = _cfgFile
    local queue = _workspace.ConfigSaveQueue
    local pending = queue[path]
    if pending then
        pending.data = encoded
        return
    end
    pending = {data = encoded}
    queue[path] = pending
    -- Config writes must outlive the hub being reloaded or destroyed.
    task.delay(.4, function()
        if queue[path] ~= pending then return end
        local payload = pending.data
        ensureFolder("JustX/Configs")
        pcall(function() writefile(path, payload) end)
        if queue[path] == pending then queue[path] = nil end
    end)
end
local function cfgHas(flag)
    if flag == nil then return false end
    if flag == "_global_settings" then return true end
    if isLibrarySetting(flag) and _presetSettingsOverrides[flag] ~= nil then return true end
    if isLibrarySetting(flag) and _workspace.GlobalSettingsEnabled and _globalSettingsData[flag] ~= nil then return true end
    if persistable(flag) then return _cfgData[flag] ~= nil end
    return _memData[flag] ~= nil
end
local function cfgSet(flag,val,store)
    if not flag then return end
    if store == nil then store = val end
    if flag == "_autosave" then _autoSave = val ~= false; JL._autoSave = _autoSave end
    if flag == "_addons_autosave" then _addonAutoSave = val == true; JL._addonAutoSave = _addonAutoSave end
    JL.Flags[flag] = val
    if flag == "_global_settings" then
        if val == true then for key in pairs(_presetSettingsOverrides) do _presetSettingsOverrides[key] = nil end end
        _workspace.GlobalSettingsEnabled = val == true
        JL._globalSettingsEnabled = _workspace.GlobalSettingsEnabled
        _globalSettingsData._enabled = _workspace.GlobalSettingsEnabled
        saveGlobalSettings()
        return
    end
    if persistable(flag) then _cfgData[flag] = store; _memData[flag] = nil; cfgSave()
    else _memData[flag] = store end
    if isLibrarySetting(flag) then
        if _applyingPreset then
            _presetSettingsOverrides[flag] = store
        else
            _presetSettingsOverrides[flag] = nil
            if _workspace.GlobalSettingsEnabled then
                _globalSettingsData[flag] = store
                saveGlobalSettings()
            end
        end
    end
end
local function cfgGet(flag,default)
    if flag then
        if flag == "_global_settings" then
            JL.Flags[flag] = _workspace.GlobalSettingsEnabled
            return _workspace.GlobalSettingsEnabled
        end
        if isLibrarySetting(flag) and _presetSettingsOverrides[flag] ~= nil then
            JL.Flags[flag] = _presetSettingsOverrides[flag]
            return _presetSettingsOverrides[flag]
        end
        if isLibrarySetting(flag) and _workspace.GlobalSettingsEnabled and _globalSettingsData[flag] ~= nil then
            JL.Flags[flag] = _globalSettingsData[flag]
            return _globalSettingsData[flag]
        end
        if persistable(flag) then
            if _cfgData[flag] ~= nil then JL.Flags[flag] = _cfgData[flag]; return _cfgData[flag] end
        elseif _memData[flag] ~= nil then
            JL.Flags[flag] = _memData[flag]; return _memData[flag]
        end
        JL.Flags[flag] = default
    end
    return default
end
-- Auto Save снова включили: записываем на диск то, что копилось в памяти
local function cfgFlush()
    local any = false
    for flag,v in pairs(_memData) do
        if persistable(flag) then _cfgData[flag] = v; _memData[flag] = nil; any = true end
    end
    if any then cfgSave() end
end

    JL._cfgFlush = cfgFlush
    return {
        Data = _cfgData,
        MemoryData = _memData,
        GlobalSettingsData = _globalSettingsData,
        PresetSettingsOverrides = _presetSettingsOverrides,
        Load = cfgLoad,
        Save = cfgSave,
        Has = cfgHas,
        Set = cfgSet,
        Get = cfgGet,
        Flush = cfgFlush,
        SafeFileName = safeFileName,
        EnsureFolder = ensureFolder,
        IsLibrarySetting = isLibrarySetting,
        LoadGlobalSettings = loadGlobalSettings,
        GetFile = function() return _cfgFile end,
        SetApplyingPreset = function(value) _applyingPreset = value == true end,
        ClearPresetSettingsOverrides = function()
            for key in pairs(_presetSettingsOverrides) do _presetSettingsOverrides[key] = nil end
        end,
        Fork = function() return createConfigModule(deps) end
    }
end
local Config = createConfigModule({
    JL = JL,
    Workspace = _workspace,
    HTTP = HTTP,
    ReadFile = readfile,
    WriteFile = writefile,
    IsFolder = isfolder,
    MakeFolder = makefolder,
    LoadString = loadstring,
    Task = task
})
local _cfgFile = nil
local _cfgData = Config.Data
local _memData = Config.MemoryData
local _globalSettingsData = Config.GlobalSettingsData
local _presetSettingsOverrides = Config.PresetSettingsOverrides
local function safeFileName(value) return Config.SafeFileName(value) end
local function ensureFolder(path) return Config.EnsureFolder(path) end
local function isLibrarySetting(flag) return Config.IsLibrarySetting(flag) end
local function loadGlobalSettings() return Config.LoadGlobalSettings() end
local function cfgLoad(name)
    _cfgFile = Config.Load(name)
    return _cfgFile
end
local function cfgSave() return Config.Save() end
local function cfgHas(flag) return Config.Has(flag) end
local function cfgSet(flag, val, store) return Config.Set(flag, val, store) end
local function cfgGet(flag, default) return Config.Get(flag, default) end
-- ===== Preview UI bridge (PreviewUI.lua берёт отсюда темы, конфиг и хуки Unload) =====
JL._extraRoots = {}; JL._themeHooks = {}; JL._unloadHooks = {}
JL._streamerMode = false
local streamerRecords = setmetatable({}, {__mode = "k"})
local streamerConnections = {}
local function streamerNames()
    local names, seen = {}, {}
    for _,name in ipairs({LP.Name, LP.DisplayName}) do
        if type(name) == "string" and name ~= "" and not seen[name] then
            seen[name] = true
            names[#names + 1] = name
        end
    end
    table.sort(names, function(a,b) return #a > #b end)
    return names
end
local function streamerMaskText(value)
    if type(value) ~= "string" or value == "" then return value end
    local names = streamerNames()
    for _,name in ipairs(names) do
        local charCount = #name
        if utf8 and utf8.len then
            local ok,count = pcall(utf8.len, name)
            if ok and count then charCount = count end
        end
        local replacement = string.rep("#", charCount)
        local parts, position = {}, 1
        while true do
            local first,last = string.find(value, name, position, true)
            if not first then
                parts[#parts + 1] = string.sub(value, position)
                break
            end
            parts[#parts + 1] = string.sub(value, position, first - 1)
            parts[#parts + 1] = replacement
            position = last + 1
        end
        value = table.concat(parts)
    end
    return value
end
local function streamerWatch(obj)
    if not JL._streamerMode or not obj or streamerRecords[obj] then return end
    local isText = false
    pcall(function()
        isText = obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox")
    end)
    if not isText then return end
    local record = {original = obj.Text, masked = nil, writing = false}
    streamerRecords[obj] = record
    local function apply()
        if record.writing then return end
        local current
        local ok = pcall(function() current = obj.Text end)
        if not ok then return end
        record.original = current
        local masked = streamerMaskText(current)
        record.masked = masked
        if masked ~= current then
            record.writing = true
            pcall(function() obj.Text = masked end)
            record.writing = false
        end
    end
    local ok,connection = pcall(function()
        return obj:GetPropertyChangedSignal("Text"):Connect(apply)
    end)
    if ok and connection then record.connection = connection end
    apply()
end
local function streamerStop()
    for _,connection in ipairs(streamerConnections) do
        pcall(function() connection:Disconnect() end)
    end
    table.clear(streamerConnections)
    for obj,record in pairs(streamerRecords) do
        if record.connection then pcall(function() record.connection:Disconnect() end) end
        pcall(function()
            if obj.Parent and record.masked ~= nil and obj[record.property] == record.masked then
                obj[record.property] = record.original
            end
        end)
        streamerRecords[obj] = nil
    end
end
function JL:SetStreamerMode(enabled)
    enabled = enabled == true
    if JL._streamerMode == enabled then return true end
    JL._streamerMode = enabled
    if not enabled then
        streamerStop()
        return true
    end
    local ok,descendants = pcall(function() return game:GetDescendants() end)
    if ok then
        for _,obj in ipairs(descendants) do streamerWatch(obj) end
    end
    local added
    pcall(function()
        added = game.DescendantAdded:Connect(streamerWatch)
    end)
    if added then streamerConnections[#streamerConnections + 1] = added end
    return true
end
function JL:GetStreamerMode()
    return JL._streamerMode == true
end
table.insert(JL._unloadHooks, function()
    JL._streamerMode = false
    streamerStop()
end)

JL._remoteAttach = function() end -- заменяется, когда создаётся окно (Remote)
JL._bridge = {
    C = C, ACCENTS = ACCENTS, cfgGet = cfgGet, cfgSet = cfgSet, cfgHas = cfgHas,
    keep = keep, tw = tw, icon = resolveIcon,
    hasIconPack = function() return JL._iconPack ~= nil end,
    loadIconPack = function() return JL:LoadIconPack(JL._iconPackURL, JL._preferredIconProvider or JL._iconProvider or "lucide") end,
    track = function(resource, cleanup) return JL:Track(resource, cleanup) end,
    connect = function(signal, callback) return JL:Connect(signal, callback) end,
    spawn = trackedSpawn, delay = trackedDelay, defer = trackedDefer,
    isAlive = function() return not _disposed end,
    registry = JL._registry, noSave = JL._noSave, flags = JL.Flags,
    extraRoots = JL._extraRoots, themeHooks = JL._themeHooks, unloadHooks = JL._unloadHooks,
    notify = function(c) return JL:Notify(c) end,
    isListening = function() return JL._listening end,
    onDestroyed = function(obj) if JL._preview == obj then JL._preview = nil end end,
}
do
    local CoreGui = game:GetService("CoreGui")
    shared._JLNotifs = shared._JLNotifs or {}
    local active = shared._JLNotifs
    local W,H = 300,72
    local MARGIN = 14
    local GAP = 17.5
    local function notifySide() return tostring(cfgGet("_notify_side","TopRight")) end
    local function edgeXY(side, width)
        local camObj = workspace.CurrentCamera
        local vp = camObj and camObj.ViewportSize or Vector2.new(1280,720)
        local top = (side == "TopLeft" or side == "TopRight")
        local left = (side == "TopLeft" or side == "BottomLeft")
        local x = left and MARGIN or (vp.X - (width or W) - MARGIN)
        local yBase = top and MARGIN or (vp.Y - H - MARGIN)
        return x, yBase, top, left
    end
    local function updPos()
        local side = notifySide()
        local top = (side == "TopLeft" or side == "TopRight")
        local camObj = workspace.CurrentCamera
        local vpY = camObj and camObj.ViewportSize.Y or 720
        local off = 0
        for k = #active, 1, -1 do
            local nd = active[k]
            if nd and nd.f then
                local y = top and (MARGIN + off) or (vpY - MARGIN - nd.h - off)
                local nx = edgeXY(side, nd.w or W)
                tw(nd.f,{Position = UDim2.new(0,nx,0,y)},.35,Enum.EasingStyle.Quad,Enum.EasingDirection.InOut)
                off = off + nd.h + GAP
            end
        end
    end
    JL._notifyReposition = updPos
    local function typeAllowed(typ)
        if typ == "Warn" then return cfgGet("_notify_show_warning", true) end
        if typ == "Error" then return cfgGet("_notify_show_error", true) end
        return cfgGet("_notify_show_regular", true)
    end
    function JL:Notify(cfg2)
        if _disposed then return false end
        cfg2 = cfg2 or {}
        local typ = cfg2.Type or "Info"
        if not typeAllowed(typ) then return end
        local title = cfg2.Title or "JustLib"
        local desc = cfg2.Desc or ""
        local dur = cfg2.Duration or tonumber(cfgGet("_notify_duration",5)) or 5
        local screen = cfg2.Screen
        local hasScreen = screen ~= nil and screen ~= false
        local noteW = hasScreen and 340 or W
        local textX = hasScreen and 66 or 58
        local textRight = 42
        local contentW = noteW - textX - textRight
        local col = Color3.fromRGB(158,198,255)
        local ico = "rbxassetid://70718918423383"
        if typ == "Error" then
            col = Color3.fromRGB(255,82,82); ico = "rbxassetid://113114601887005"
        elseif typ == "Success" then
            col = Color3.fromRGB(145,255,128); ico = "rbxassetid://18567015051"
        elseif typ == "Warn" then
            col = Color3.fromRGB(255,225,117); ico = "rbxassetid://14863060512"
        end
        if cfgGet("_notify_stack", false) then
            for _,nd in ipairs(active) do
                if nd and not nd.closing and nd.title == title and nd.desc == desc and nd.typ == typ then
                    nd.count = nd.count + 1
                    if nd.countLbl then nd.countLbl.Text = "x" .. nd.count; nd.countLbl.Visible = true end
                    nd.restart(dur)
                    return
                end
            end
        end
        local side = notifySide()
        local x, _, top, left = edgeXY(side, noteW)
        local startX = left and (x - noteW - 60) or (x + noteW + 60)
        local titleH = math.max(18, math.min(TextService:GetTextSize(title, 14, GB, Vector2.new(contentW,160)).Y, 42))
        local descH = desc == "" and 0 or math.max(14, math.min(TextService:GetTextSize(desc, 10, G, Vector2.new(contentW,1200)).Y + 2, 120))
        local contentBottom = 12 + titleH + (desc ~= "" and (4 + descH) or 0)
        local h = math.max(72, contentBottom + 14)
        local camObj = workspace.CurrentCamera
        local vpY = camObj and camObj.ViewportSize.Y or 720
        local startY = top and MARGIN or (vpY - MARGIN - h)

        local sg2 = registerHubGui(Instance.new("ScreenGui"), "Notif")
        sg2.ResetOnSpawn = false
        sg2.IgnoreGuiInset = true
        sg2.ClipToDeviceSafeArea = false
        sg2.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        sg2.DisplayOrder = 10001
        local parentOk = pcall(function() sg2.Parent = CoreGui end)
        if not parentOk or not sg2.Parent then sg2.Parent = PG end

        local f = Instance.new("Frame")
        f.Name = "Notification"
        f.BorderSizePixel = 0
        f.BackgroundColor3 = Color3.fromRGB(17,19,25)
        f.Size = UDim2.new(0,noteW,0,h)
        f.Position = UDim2.new(0,startX,0,startY)
        f.ClipsDescendants = true
        f.Parent = sg2
        corner(10,f)
        stroke(C.border,1,f)
        f:SetAttribute("JLNoRepaint", true)

        local rail = Instance.new("Frame")
        rail.Name = "Accent"
        rail.BorderSizePixel = 0
        rail.BackgroundColor3 = col
        rail.Size = UDim2.new(0,3,1,-20)
        rail.Position = UDim2.new(0,0,0,10)
        rail.ZIndex = 2
        rail.Parent = f
        corner(2,rail)

        if hasScreen then
            local image = Instance.new("ImageLabel")
            image.Name = "NotificationScreen"
            image.BorderSizePixel = 0
            image.BackgroundColor3 = Color3.fromRGB(31,34,43)
            image.BackgroundTransparency = 0
            image.Size = UDim2.new(0,40,0,40)
            image.Position = UDim2.new(0,14,0, math.floor((h-40)/2))
            image.ScaleType = (type(screen) == "table" and screen.ScaleType) or Enum.ScaleType.Fit
            image.ZIndex = 3
            image.Parent = f
            corner(8,image)
            local screenPlayer = type(screen) == "table" and screen.Player or nil
            local screenAsset = type(screen) == "table" and (screen.Image or screen.Asset or screen.Id) or screen
            if screenPlayer ~= nil then
                trackedSpawn(function()
                    local userId = (typeof(screenPlayer) == "Instance" and screenPlayer:IsA("Player")) and screenPlayer.UserId or tonumber(screenPlayer)
                    if userId then
                        local okThumb,content = pcall(function()
                            return game:GetService("Players"):GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, (type(screen) == "table" and screen.ThumbSize) or Enum.ThumbnailSize.Size180x180)
                        end)
                        if okThumb and image.Parent then image.Image = content end
                    end
                end)
            elseif screenAsset ~= nil then
                local value = tostring(screenAsset)
                image.Image = value:match("^%d+$") and ("rbxassetid://" .. value) or value
            end
            if type(screen) == "table" and screen.ImageColor3 then image.ImageColor3 = screen.ImageColor3 end
        else
            local iconBack = Instance.new("Frame")
            iconBack.Name = "IconHolder"
            iconBack.Size = UDim2.new(0,36,0,36)
            iconBack.Position = UDim2.new(0,12,0,math.floor((h-36)/2))
            iconBack.BackgroundColor3 = Color3.fromRGB(31,34,43)
            iconBack.BorderSizePixel = 0
            iconBack.ZIndex = 3
            iconBack.Parent = f
            corner(9,iconBack)
            local ti = Instance.new("ImageLabel")
            ti.Name = "TypeIcon"
            ti.BorderSizePixel = 0
            ti.BackgroundTransparency = 1
            ti.ImageColor3 = col
            ti.Image = ico
            ti.Size = UDim2.new(0,19,0,19)
            ti.AnchorPoint = Vector2.new(0.5,0.5)
            ti.Position = UDim2.new(0.5,0,0.5,0)
            ti.ZIndex = 4
            ti.Parent = iconBack
        end

        local titleLbl = newTxt({
            Parent=f, Text=title, Font=GB, Size=14, Color=Color3.new(1,1,1),
            Wrap=true, Sz=UDim2.new(0,contentW,0,titleH),
            Pos=UDim2.new(0,textX,0,11), Z=5
        })
        titleLbl:SetAttribute("JLNoRepaint", true)

        local countLbl = newTxt({
            Parent=f, Text="", Font=GB, Size=11, Color=col,
            XAlign=Enum.TextXAlignment.Right, Sz=UDim2.new(0,26,0,18),
            Pos=UDim2.new(1,-52,0,10), Z=5
        })
        countLbl.Visible = false

        local td = newTxt({
            Parent=f, Text=desc, Size=10, Color=Color3.fromRGB(190,194,204),
            Sz=UDim2.new(0,contentW,0,descH),
            Pos=UDim2.new(0,textX,0,11+titleH+4), Z=5, Wrap=true
        })
        td.TextTransparency = 0.08
        td.TextYAlignment = Enum.TextYAlignment.Top
        td:SetAttribute("JLNoRepaint", true)

        local barY = h - 5
        local db = Instance.new("Frame")
        db.Name = "Progress"
        db.BorderSizePixel = 0
        db.BackgroundColor3 = col
        db.Size = UDim2.new(0,noteW-24,0,2)
        db.Position = UDim2.new(0,12,0,barY)
        db.BackgroundTransparency = 0.12
        db.ZIndex = 3
        db.Parent = f
        corner(2,db)

        local cb = Instance.new("TextButton")
        cb.Name = "Close"
        cb.BorderSizePixel = 0
        cb.BackgroundTransparency = 1
        cb.TextSize = 17
        cb.Font = GB
        cb.TextColor3 = Color3.fromRGB(185,190,201)
        cb.ZIndex = 7
        cb.Size = UDim2.new(0,26,0,26)
        cb.Position = UDim2.new(1,-32,0,6)
        cb.Text = "×"
        cb.Parent = f
        cb:SetAttribute("JLNoRepaint", true)

        local nd = {
            f=f, g=sg2, w=noteW, HubId=Workspace.GetCurrentHubId(),
            title=title, desc=desc, typ=typ, count=1, countLbl=countLbl,
            db=db, closing=false, h=h, gen=0
        }
        table.insert(active,nd)

        local function close()
            if nd.closing then return end
            nd.closing = true
            if nd.barTw then nd.barTw:Cancel() end
            for i,v in ipairs(active) do
                if v == nd then table.remove(active,i); break end
            end
            updPos()
            if f and f.Parent then
                local exitX = left and (x - noteW - 60) or (x + noteW + 60)
                local t2 = createTween(f,TweenInfo.new(0.32,Enum.EasingStyle.Quad,Enum.EasingDirection.InOut),{
                    Position=UDim2.new(0,exitX,0,f.Position.Y.Offset),
                    BackgroundTransparency=0.15
                })
                t2:Play()
                t2.Completed:Connect(function() sg2:Destroy() end)
            else
                sg2:Destroy()
            end
        end
        nd.close = close
        function nd.restart(d)
            nd.gen = nd.gen + 1
            local gen = nd.gen
            if nd.barTw then nd.barTw:Cancel() end
            db.Size = UDim2.new(0,noteW-24,0,2)
            local tween = createTween(db,TweenInfo.new(d,Enum.EasingStyle.Linear),{Size=UDim2.new(0,0,0,2)})
            nd.barTw = tween
            tween.Completed:Connect(function(state)
                if state == Enum.PlaybackState.Completed and nd.gen == gen and not nd.closing then close() end
            end)
            tween:Play()
        end
        cb.MouseButton1Click:Connect(close)
        if cfgGet("_notify_hide_on_click", false) then
            local clickSurface = Instance.new("TextButton")
            clickSurface.Name = "HideOnClick"
            clickSurface.BackgroundTransparency = 1
            clickSurface.BorderSizePixel = 0
            clickSurface.Text = ""
            clickSurface.AutoButtonColor = false
            clickSurface.Active = true
            clickSurface.Size = UDim2.new(1,0,1,0)
            clickSurface.ZIndex = 6
            clickSurface.Parent = f
            clickSurface.MouseButton1Click:Connect(close)
            cb.ZIndex = 7
        end
        updPos()
        trackedDelay(.35,function()
            if not nd.closing and nd.gen == 0 then nd.restart(dur) end
        end)
    end
    table.insert(JL._unloadHooks,function()
        for i = #active,1,-1 do
            local nd = active[i]
            if nd and nd.HubId == Workspace.GetCurrentHubId() then
                if nd.close then
                    pcall(nd.close)
                else
                    if nd.g then pcall(function() nd.g:Destroy() end) end
                    table.remove(active,i)
                end
            end
        end
        pcall(updPos)
    end)
end
local function mkPopup(backdrop,w,h,hero)
    local shell = Instance.new("Frame"); shell.Size = UDim2.new(0,w,0,h); shell.BackgroundTransparency = 1; shell.BorderSizePixel = 0
    shell.Position = UDim2.new(0.5,-w/2,0.5,-h/2 + 10); shell.Parent = backdrop
    local group = Instance.new("CanvasGroup"); group.Size = UDim2.new(1,0,1,0); group.BackgroundColor3 = C.panel; group.BorderSizePixel = 0
    group.ClipsDescendants = true
    group.GroupTransparency = 1; group.Parent = shell; corner(16,group)
    BG.register("Popup", group, 16)
    local ol = stroke(C.border,1,group); ol.Transparency = 1
    local heroH = 0
    local shineTw
    if hero then
        heroH = hero.Height or 76
        local col = hero.Color or ACCENTS[1]
        local band = Instance.new("Frame"); band.Size = UDim2.new(1,0,0,heroH); band.BackgroundColor3 = col; band.BorderSizePixel = 0; band.ClipsDescendants = true; band.Parent = group
        local bg = Instance.new("UIGradient"); bg.Rotation = 105; bg.Color = ColorSequence.new(col:Lerp(Color3.new(1,1,1),0.12), col:Lerp(Color3.new(0,0,0),0.45)); bg.Parent = band
        local shine = Instance.new("Frame"); shine.Size = UDim2.new(0.45,0,3,0); shine.Position = UDim2.new(-0.5,0,-1,0); shine.Rotation = 18
        shine.BackgroundColor3 = Color3.new(1,1,1); shine.BorderSizePixel = 0; shine.BackgroundTransparency = 1; shine.ZIndex = 2; shine.Parent = band
        local sg = Instance.new("UIGradient"); sg.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(0.5,0.82),NumberSequenceKeypoint.new(1,1)}); sg.Parent = shine
        shineTw = createTween(shine, TweenInfo.new(3.4,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true), {Position = UDim2.new(1.15,0,-1,0)})
        shineTw:Play()
        if hero.Icon then
            local ic = mkIcon(band, hero.Icon, 26, 4); ic.AnchorPoint = Vector2.new(0.5,0.5); ic.Position = UDim2.new(0, (hero.Title and 30 or (w/2)), 0.5, 2)
            if not hero.Title then ic.Position = UDim2.new(0.5,0,0.5,2) end
            if ic:IsA("TextLabel") then ic.TextColor3 = Color3.new(1,1,1) else ic.ImageColor3 = Color3.new(1,1,1) end
            ic.ZIndex = 3
        end
        if hero.Title then
            local tx = hero.Icon and 56 or 18
            newTxt({Parent=band,Text=hero.Title,Font=GB,Size=17,Color=Color3.new(1,1,1),Sz=UDim2.new(1,-tx - 44,0,22),Pos=UDim2.new(0,tx,0,heroH/2 - (hero.Subtitle and 16 or 11)),Z=3})
            if hero.Subtitle then newTxt({Parent=band,Text=hero.Subtitle,Font=GM,Size=11,Color=Color3.new(1,1,1),Sz=UDim2.new(1,-tx - 44,0,14),Pos=UDim2.new(0,tx,0,heroH/2 + 6),Z=3}).TextTransparency = 0.2 end
        end
    end
    local function show()
        tw(backdrop,{BackgroundTransparency = 0.45},.2)
        tw(group,{GroupTransparency = 0},.2); tw(ol,{Transparency = 0},.2)
        tw(shell,{Position = UDim2.new(0.5,-w/2,0.5,-h/2)},.25,Enum.EasingStyle.Back,Enum.EasingDirection.Out)
    end
    local function hide()
        tw(backdrop,{BackgroundTransparency = 1},.15)
        tw(group,{GroupTransparency = 1},.15); tw(ol,{Transparency = 1},.15)
        tw(shell,{Position = UDim2.new(0.5,-w/2,0.5,-h/2 + 8)},.15)
        if shineTw then shineTw:Cancel() end
    end
    return shell, group, show, hide, heroH
end
local function mkTopBar(parent,color,z)
    local b = Instance.new("Frame"); b.Size = UDim2.new(1,-32,0,3); b.Position = UDim2.new(0,16,0,0); b.BackgroundColor3 = color; b.BorderSizePixel = 0
    if z then b.ZIndex = z end
    b.Parent = parent; corner(2,b)
    return b
end
local function confirmDialog(promptTitle,promptDesc,opts)
    opts = opts or {}
    local hasCheckbox = type(opts.CheckboxText) == "string" and opts.CheckboxText ~= ""
    local CoreGui = game:GetService("CoreGui")
    local sg3 = registerHubGui(Instance.new("ScreenGui"), "Confirm"); sg3.ResetOnSpawn = false; sg3.IgnoreGuiInset = true; sg3.DisplayOrder = 1000
    local okp = pcall(function() sg3.Parent = CoreGui end); if not okp or not sg3.Parent then sg3.Parent = PG end
    local bd = Instance.new("Frame"); bd.Size = UDim2.new(1,0,1,0); bd.BackgroundColor3 = Color3.new(0,0,0); bd.BackgroundTransparency = 1; bd.BorderSizePixel = 0; bd.Active = true; bd.Parent = sg3
    local shell,card,showPopup,hidePopup = mkPopup(bd,280,hasCheckbox and 178 or 150)
    local accentCol = opts.Danger and C.danger or ACCENTS[1]
    local topBar = mkTopBar(card, accentCol)
    newTxt({Parent=card,Text=promptTitle,Font=GB,Size=15,XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(1,-20,0,20),Pos=UDim2.new(0,10,0,16)})
    newTxt({Parent=card,Text=promptDesc,Size=11,Color=C.dim,Wrap=true,XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(1,-28,0,52),Pos=UDim2.new(0,14,0,42)})
    local checkboxValue = opts.CheckboxDefault == true
    if hasCheckbox then
        local checkboxRow = Instance.new("Frame")
        checkboxRow.Size = UDim2.new(1,-36,0,22)
        checkboxRow.Position = UDim2.new(0,18,0,105)
        checkboxRow.BackgroundTransparency = 1
        checkboxRow.Parent = card
        local checkboxBox = Instance.new("TextButton")
        checkboxBox.Size = UDim2.new(0,17,0,17)
        checkboxBox.Position = UDim2.new(0,0,0,2)
        checkboxBox.BackgroundColor3 = checkboxValue and ACCENTS[1] or C.btnBg
        checkboxBox.BorderSizePixel = 0
        checkboxBox.AutoButtonColor = false
        checkboxBox.Text = checkboxValue and "✓" or ""
        checkboxBox.Font = GB
        checkboxBox.TextSize = 12
        checkboxBox.TextColor3 = Color3.new(1,1,1)
        checkboxBox.Parent = checkboxRow
        corner(5,checkboxBox)
        stroke(C.border,1,checkboxBox)
        local checkboxLabel = Instance.new("TextButton")
        checkboxLabel.Size = UDim2.new(1,-25,1,0)
        checkboxLabel.Position = UDim2.new(0,25,0,0)
        checkboxLabel.BackgroundTransparency = 1
        checkboxLabel.BorderSizePixel = 0
        checkboxLabel.AutoButtonColor = false
        checkboxLabel.Text = opts.CheckboxText
        checkboxLabel.Font = GM
        checkboxLabel.TextSize = 11
        checkboxLabel.TextColor3 = C.dim
        checkboxLabel.TextXAlignment = Enum.TextXAlignment.Left
        checkboxLabel.Parent = checkboxRow
        local function toggleCheckbox()
            checkboxValue = not checkboxValue
            checkboxBox.Text = checkboxValue and "✓" or ""
            tw(checkboxBox,{BackgroundColor3 = checkboxValue and ACCENTS[1] or C.btnBg},.12)
        end
        checkboxBox.MouseButton1Click:Connect(toggleCheckbox)
        checkboxLabel.MouseButton1Click:Connect(toggleCheckbox)
    end
    local function mkB(txt,col,bordered,pos)
        local b = Instance.new("TextButton"); b.Size = UDim2.new(0.5,-22,0,32); b.Position = pos; b.BackgroundColor3 = col; b.Text = txt; b.Font = GB; b.TextSize = 13
        b.TextColor3 = Color3.new(1,1,1); b.AutoButtonColor = true; b.Parent = card; corner(8,b); if bordered then stroke(C.border,1,b) end; return b
    end
    local confirmBtn = mkB(opts.ConfirmText or "Yes", opts.Danger and C.danger or Color3.fromRGB(72,198,138), false, UDim2.new(0,14,1,-46))
    local cancelBtn  = mkB(opts.CancelText or "No",  C.btnBg, true, UDim2.new(0.5,8,1,-46))
    local result = nil
    confirmBtn.MouseButton1Click:Connect(function() if result == nil then result = true end end)
    cancelBtn.MouseButton1Click:Connect(function() if result == nil then result = false end end)
    showPopup()
    while result == nil do task.wait() end
    hidePopup(); task.wait(.16)
    sg3:Destroy()
    return result, checkboxValue
end
local function unloadDialog()
    local CoreGui = game:GetService("CoreGui")
    local sgU = registerHubGui(Instance.new("ScreenGui"), "Unload"); sgU.ResetOnSpawn = false; sgU.IgnoreGuiInset = true; sgU.DisplayOrder = 1000
    local okp = pcall(function() sgU.Parent = CoreGui end); if not okp or not sgU.Parent then sgU.Parent = PG end
    local bd = Instance.new("Frame"); bd.Size = UDim2.new(1,0,1,0); bd.BackgroundColor3 = Color3.new(0,0,0); bd.BackgroundTransparency = 1; bd.BorderSizePixel = 0; bd.Active = true; bd.Parent = sgU
    local shell,card,showPopup,hidePopup = mkPopup(bd,340,222)
    local function dlgIcon(parent,name,sz,col,z)
        if not JL._iconPack then return nil end
        local ic = mkIcon(parent,name,sz,z)
        if ic:IsA("ImageLabel") then ic.ImageColor3 = col else ic:Destroy(); return nil end
        return ic
    end
    local accent = mkTopBar(card, C.danger, 12)
    local badge = Instance.new("Frame"); badge.Size = UDim2.new(0,38,0,38); badge.Position = UDim2.new(0,18,0,19); badge.BackgroundColor3 = C.panel:Lerp(C.danger,0.25); badge.BorderSizePixel = 0; badge.ZIndex = 12; badge.Parent = card; corner(10,badge)
    local warn = dlgIcon(badge,"triangle-alert",19,C.danger,13)
    if warn then warn.AnchorPoint = Vector2.new(0.5,0.5); warn.Position = UDim2.new(0.5,0,0.5,0) end
    newTxt({Parent=card,Text="Unload interface?",Font=GB,Size=16,Sz=UDim2.new(1,-86,0,23),Pos=UDim2.new(0,67,0,19),Z=12})
    newTxt({Parent=card,Text="You are about to close the hub",Font=G,Size=11,Color=C.dim,Sz=UDim2.new(1,-86,0,18),Pos=UDim2.new(0,67,0,43),Z=12})
    local div = Instance.new("Frame"); div.Size = UDim2.new(1,-36,0,1); div.Position = UDim2.new(0,18,0,72); div.BackgroundColor3 = C.border; div.BorderSizePixel = 0; div.ZIndex = 12; div.Parent = card
    newTxt({Parent=card,Text="The interface will be removed. Any running features may stop.",Font=G,Size=12,Color=C.dim,Wrap=true,Sz=UDim2.new(1,-38,0,43),Pos=UDim2.new(0,19,0,87),Z=12}).TextYAlignment = Enum.TextYAlignment.Top
    local row = Instance.new("Frame"); row.Size = UDim2.new(1,-36,0,40); row.Position = UDim2.new(0,18,1,-58); row.BackgroundTransparency = 1; row.ZIndex = 12; row.Parent = card
    local lay = Instance.new("UIListLayout"); lay.FillDirection = Enum.FillDirection.Horizontal; lay.HorizontalAlignment = Enum.HorizontalAlignment.Center; lay.VerticalAlignment = Enum.VerticalAlignment.Center; lay.SortOrder = Enum.SortOrder.LayoutOrder; lay.Padding = UDim.new(0,10); lay.Parent = row
    local cancelBtn = Instance.new("TextButton"); cancelBtn.LayoutOrder = 1; cancelBtn.Size = UDim2.new(0.5,-5,1,0); cancelBtn.BackgroundColor3 = C.btnBg; cancelBtn.BorderSizePixel = 0; cancelBtn.AutoButtonColor = false
    cancelBtn.Text = "Cancel"; cancelBtn.Font = GM; cancelBtn.TextSize = 13; cancelBtn.TextColor3 = C.txt; cancelBtn.ZIndex = 13; cancelBtn.Parent = row; corner(8,cancelBtn); stroke(C.border,1,cancelBtn)
    local unloadBtn = Instance.new("TextButton"); unloadBtn.LayoutOrder = 2; unloadBtn.Size = UDim2.new(0.5,-5,1,0); unloadBtn.BackgroundColor3 = C.danger; unloadBtn.BorderSizePixel = 0; unloadBtn.AutoButtonColor = false
    unloadBtn.Text = ""; unloadBtn.ZIndex = 13; unloadBtn.Parent = row; corner(8,unloadBtn)
    local exitIcon = dlgIcon(unloadBtn,"log-out",15,Color3.new(1,1,1),14)
    if exitIcon then exitIcon.Position = UDim2.new(0,17,0.5,-7) end
    newTxt({Parent=unloadBtn,Text="Unload",Font=GB,Size=13,Color=Color3.new(1,1,1),XAlign=exitIcon and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center,Sz=UDim2.new(1,exitIcon and -42 or 0,1,0),Pos=UDim2.new(0,exitIcon and 37 or 0,0,0),Z=14})
    cancelBtn.MouseEnter:Connect(function() if touchLast() then return end tw(cancelBtn,{BackgroundColor3 = C.btnHov},.1) end)
    cancelBtn.MouseLeave:Connect(function() tw(cancelBtn,{BackgroundColor3 = C.btnBg},.1) end)
    unloadBtn.MouseEnter:Connect(function() tw(unloadBtn,{BackgroundColor3 = C.danger:Lerp(Color3.new(1,1,1),0.1)},.1) end)
    unloadBtn.MouseLeave:Connect(function() tw(unloadBtn,{BackgroundColor3 = C.danger},.1) end)
    local result = nil
    cancelBtn.Activated:Connect(function() if result == nil then result = false end end)
    unloadBtn.Activated:Connect(function() if result == nil then result = true end end)
    bd.InputBegan:Connect(function(i)
        if not isPtr(i) or result ~= nil then return end
        local p,s = shell.AbsolutePosition, shell.AbsoluteSize
        local x,y = i.Position.X, i.Position.Y
        if x < p.X or x > p.X + s.X or y < p.Y or y > p.Y + s.Y then result = false end
    end)
    showPopup()
    while result == nil do task.wait() end
    hidePopup(); task.wait(.16)
    sgU:Destroy()
    return result
end
function JL:Confirm(opts)
    opts = opts or {}
    return confirmDialog(opts.Title or "Are you sure?", opts.Desc or "", opts)
end
local function restartPrompt(titleText, descriptionText, actionText)
    local CoreGui = game:GetService("CoreGui")
    local sg4 = registerHubGui(Instance.new("ScreenGui"), "Restart"); sg4.ResetOnSpawn = false; sg4.IgnoreGuiInset = true; sg4.DisplayOrder = 1000
    local okp = pcall(function() sg4.Parent = CoreGui end); if not okp or not sg4.Parent then sg4.Parent = PG end
    local bd = Instance.new("Frame"); bd.Size = UDim2.new(1,0,1,0); bd.BackgroundColor3 = Color3.new(0,0,0); bd.BackgroundTransparency = 1; bd.BorderSizePixel = 0; bd.Active = true; bd.Parent = sg4
    local shell,card,showPopup,hidePopup = mkPopup(bd,260,300)
    local glowHolder = Instance.new("Frame"); glowHolder.Size = UDim2.new(0,86,0,86); glowHolder.AnchorPoint = Vector2.new(0.5,0); glowHolder.Position = UDim2.new(0.5,0,0,34); glowHolder.BackgroundTransparency = 1; glowHolder.Parent = card
    local ring = Instance.new("Frame"); ring.Size = UDim2.new(1,0,1,0); ring.AnchorPoint = Vector2.new(0.5,0.5); ring.Position = UDim2.new(0.5,0,0.5,0); ring.BackgroundTransparency = 1; ring.Parent = glowHolder
    corner(43,ring); local ringStroke = stroke(ACCENTS[1],2,ring); ringStroke.Transparency = 0.3
    local pulseTw = createTween(ring, TweenInfo.new(1.6,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true), {Size = UDim2.new(1.25,0,1.25,0)})
    local pulseFadeTw = createTween(ringStroke, TweenInfo.new(1.6,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true), {Transparency = 0.85})
    pulseTw:Play(); pulseFadeTw:Play()
    local iconCircle = Instance.new("Frame"); iconCircle.Size = UDim2.new(0,64,0,64); iconCircle.AnchorPoint = Vector2.new(0.5,0.5); iconCircle.Position = UDim2.new(0.5,0,0.5,0); iconCircle.BackgroundColor3 = ACCENTS[1]; iconCircle.BorderSizePixel = 0; iconCircle.Parent = glowHolder; corner(32,iconCircle)
    local ig = Instance.new("UIGradient"); ig.Rotation = 100; ig.Color = ColorSequence.new(ACCENTS[1]:Lerp(Color3.new(1,1,1),0.15), ACCENTS[1]:Lerp(Color3.new(0,0,0),0.4)); ig.Parent = iconCircle
    local ic = mkIcon(iconCircle, "refresh-cw", 28, 4); ic.AnchorPoint = Vector2.new(0.5,0.5); ic.Position = UDim2.new(0.5,0,0.5,0)
    if ic:IsA("TextLabel") then ic.TextColor3 = Color3.new(1,1,1) else ic.ImageColor3 = Color3.new(1,1,1) end
    newTxt({Parent=card,Text=titleText or "Hub Already Running",Font=GB,Size=16,XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(1,-30,0,20),Pos=UDim2.new(0,15,0,130)})
    newTxt({Parent=card,Text=descriptionText or "Another JustLib hub is already open.",Font=GM,Size=11,Color=C.dim,Wrap=true,XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(1,-36,0,44),Pos=UDim2.new(0,18,0,154)})
    local restartBtn = Instance.new("TextButton"); restartBtn.Size = UDim2.new(1,-32,0,38); restartBtn.Position = UDim2.new(0,16,1,-86); restartBtn.BackgroundColor3 = ACCENTS[1]; restartBtn.BorderSizePixel = 0; restartBtn.AutoButtonColor = false; restartBtn.Text = ""; restartBtn.Parent = card; corner(9,restartBtn)
    newTxt({Parent=restartBtn,Text=actionText or "Reload",Font=GB,Size=13,Color=Color3.new(1,1,1),XAlign=Enum.TextXAlignment.Center})
    local cancelBtn = Instance.new("TextButton"); cancelBtn.Size = UDim2.new(1,-32,0,32); cancelBtn.Position = UDim2.new(0,16,1,-40); cancelBtn.BackgroundTransparency = 1; cancelBtn.AutoButtonColor = false; cancelBtn.Text = ""; cancelBtn.Parent = card
    newTxt({Parent=cancelBtn,Text="Cancel",Font=GB,Size=12,Color=C.dim,XAlign=Enum.TextXAlignment.Center})
    local result = nil
    restartBtn.MouseEnter:Connect(function() tw(restartBtn,{BackgroundColor3 = ACCENTS[1]:Lerp(Color3.new(1,1,1),0.1)},.1) end)
    restartBtn.MouseLeave:Connect(function() tw(restartBtn,{BackgroundColor3 = ACCENTS[1]},.1) end)
    restartBtn.MouseButton1Click:Connect(function() if result == nil then result = true end end)
    cancelBtn.MouseButton1Click:Connect(function() if result == nil then result = false end end)
    showPopup()
    while result == nil do task.wait() end
    pulseTw:Cancel(); pulseFadeTw:Cancel()
    hidePopup(); task.wait(.16)
    sg4:Destroy()
    return result
end
local function detectExecutor()
    local ok,name,ver = pcall(function()
        if identifyexecutor then return identifyexecutor() end
        if getexecutorname then return getexecutorname() end
        return nil
    end)
    if ok and name then return tostring(name), ver and tostring(ver) or nil end
    return nil, nil
end
local function execRequest(reqOpts)
    local fn = (typeof(request) == "function" and request)
        or (typeof(http_request) == "function" and http_request)
        or (syn and typeof(syn.request) == "function" and syn.request)
    if not fn then return nil end
    local ok,res = pcall(fn, reqOpts)
    return ok and res or nil
end
local function joinLowestServer(placeId, onFail)
    local hasReq = typeof(request) == "function" or typeof(http_request) == "function" or (syn and typeof(syn.request) == "function")
    if not hasReq then
        if onFail then onFail("Your executor doesn't support cross-origin requests") end
        return
    end
    trackedSpawn(function()
        local best,bestN,cursor = nil,math.huge,""
        for _ = 1,6 do
            local url = "https://games.roblox.com/v1/games/" .. placeId .. "/servers/Public?sortOrder=Asc&limit=100" .. (cursor ~= "" and ("&cursor=" .. cursor) or "")
            local res = execRequest({Url = url, Method = "GET"})
            if not res or not res.Body then break end
            local ok,data = pcall(HTTP.JSONDecode, HTTP, res.Body)
            if not ok or type(data) ~= "table" or not data.data then break end
            for _,srv in ipairs(data.data) do
                if srv.playing and srv.id ~= game.JobId and srv.playing < bestN and (not srv.maxPlayers or srv.playing < srv.maxPlayers) then
                    bestN = srv.playing; best = srv.id
                end
            end
            cursor = data.nextPageCursor
            if not cursor or cursor == "" then break end
        end
        if best then
            local ok = pcall(function() game:GetService("TeleportService"):TeleportToPlaceInstance(placeId, best, LP) end)
            if not ok and onFail then onFail("Teleport failed") end
        elseif onFail then
            onFail("No other server found")
        end
    end)
end
-- ===== Sub-Places v2: список карточек с картинками + окно места (Teleport / Copy Teleport Script) =====
-- Иконки рисуются фреймами: символы вроде ◈ ➤ ❐ ✓ в шрифте Gotham отсутствуют и превращаются в квадраты
local function spIcon(kind, parent, size, color, z)
    z = z or 18
    local f = Instance.new("Frame"); f.Size = UDim2.new(0,size,0,size); f.BackgroundTransparency = 1; f.BorderSizePixel = 0; f.ZIndex = z; f.Parent = parent
    local function bar(w, h, x, y, rot)
        local b = Instance.new("Frame"); b.AnchorPoint = Vector2.new(0.5,0.5); b.Size = UDim2.new(0,w,0,h); b.Position = UDim2.new(0,x,0,y); b.Rotation = rot or 0
        b.BackgroundColor3 = color; b.BorderSizePixel = 0; b.ZIndex = z; b.Parent = f; corner(math.min(w,h) / 2, b); return b
    end
    local function ring(d, x, y, th)
        local r = Instance.new("Frame"); r.AnchorPoint = Vector2.new(0.5,0.5); r.Size = UDim2.new(0,d,0,d); r.Position = UDim2.new(0,x,0,y)
        r.BackgroundTransparency = 1; r.BorderSizePixel = 0; r.ZIndex = z; r.Parent = f; corner(d / 2, r); stroke(color, th, r); return r
    end
    local s = size
    if kind == "compass" then ring(s, s/2, s/2, 1.6); bar(2, s*0.55, s/2, s/2, 45)
    elseif kind == "pin" then ring(s*0.86, s/2, s/2, 1.6); bar(s*0.3, s*0.3, s/2, s/2, 0)
    elseif kind == "copy" then
        bar(s*0.45, 1.6, s*0.33, s*0.12, 0); bar(1.6, s*0.45, s*0.12, s*0.33, 0)
        local fr = Instance.new("Frame"); fr.Size = UDim2.new(0,s*0.58,0,s*0.58); fr.Position = UDim2.new(0,s*0.34,0,s*0.34); fr.BackgroundTransparency = 1; fr.BorderSizePixel = 0
        fr.ZIndex = z; fr.Parent = f; corner(2, fr); stroke(color, 1.6, fr)
    elseif kind == "info" then ring(s, s/2, s/2, 1.4); bar(2, 2, s/2, s*0.3, 0); bar(2, s*0.32, s/2, s*0.62, 0)
    elseif kind == "check" then bar(s*0.34, 2.2, s*0.34, s*0.58, 45); bar(s*0.7, 2.2, s*0.62, s*0.48, -50)
    elseif kind == "menu" then bar(s*0.72, 2.2, s/2, s*0.26, 0); bar(s*0.72, 2.2, s/2, s*0.5, 0); bar(s*0.72, 2.2, s/2, s*0.74, 0)
    elseif kind == "window" then
        local fr = Instance.new("Frame"); fr.Size = UDim2.new(0,s*0.86,0,s*0.68); fr.Position = UDim2.new(0,s*0.07,0,s*0.16); fr.BackgroundTransparency = 1; fr.BorderSizePixel = 0
        fr.ZIndex = z; fr.Parent = f; corner(2, fr); stroke(color, 1.5, fr); bar(s*0.78, 1.5, s/2, s*0.36, 0)
    elseif kind == "minus" then bar(s*0.62, 2.2, s/2, s/2, 0)
    end
    return f
end
local function spChev(parent, dir, color, z)
    local f = Instance.new("Frame"); f.Size = UDim2.new(0,10,0,10); f.AnchorPoint = Vector2.new(0.5,0.5); f.Position = UDim2.new(0.5,0,0.5,0)
    f.BackgroundTransparency = 1; f.BorderSizePixel = 0; f.ZIndex = z or 18; f.Parent = parent
    local right = (dir == "right")
    for k = 1,2 do
        local b = Instance.new("Frame"); b.AnchorPoint = Vector2.new(0.5,0.5); b.Size = UDim2.new(0,7,0,2); b.Position = UDim2.new(0.5, right and -1 or 1, 0.5, (k == 1) and -2.5 or 2.5)
        b.Rotation = ((k == 1) == right) and 45 or -45; b.BackgroundColor3 = color; b.BorderSizePixel = 0; b.ZIndex = f.ZIndex; b.Parent = f; corner(1, b)
    end
    return f
end
-- Лёгкий попап без CanvasGroup: CanvasGroup перерисовывает всё окно на каждый кадр (наведение, прокрутка, ввод),
-- на телефонах это вызывало сильные фризы
local function spPopup(backdrop, w, h)
    local shell = Instance.new("Frame"); shell.AnchorPoint = Vector2.new(0.5,0.5); shell.Position = UDim2.new(0.5,0,0.5,0); shell.Size = UDim2.new(0,w,0,h)
    shell.BackgroundColor3 = C.panel; shell.BorderSizePixel = 0; shell.Parent = backdrop; corner(16, shell); stroke(C.border, 1, shell)
    local sc = Instance.new("UIScale"); sc.Parent = shell
    local function fit()
        local cam = workspace.CurrentCamera
        local v = cam and cam.ViewportSize or Vector2.new(1280,720)
        return math.min(1, (v.Y * 0.94) / h, (v.X * 0.96) / w)
    end
    local base = fit(); sc.Scale = base * 0.94
    local function show() base = fit(); sc.Scale = base * 0.94; tw(backdrop,{BackgroundTransparency = 0.45},.2); tw(sc,{Scale = base},.3,Enum.EasingStyle.Quint) end
    local function hide() tw(backdrop,{BackgroundTransparency = 1},.15); tw(sc,{Scale = base * 0.94},.15) end
    return shell, shell, show, hide
end
local function spInitial(name)
    local s = tostring(name or "?"):gsub("^%s+", "")
    local ok,ch = pcall(function() return utf8.char(utf8.codepoint(s, 1)) end)
    if ok and ch and ch ~= "" then return ch:upper() end
    return "?"
end
local function spColor(name)
    local h, s = 0, tostring(name or "")
    for i = 1,#s do h = (h * 31 + s:byte(i)) % 360 end
    return Color3.fromHSV(h / 360, 0.45, 0.55)
end
-- картинка места: градиент с буквой, поверх плавно проявляется иконка, когда она загрузится
local function spThumb(parent, pl, radius)
    local base = spColor(pl.name)
    local holder = Instance.new("Frame"); holder.Size = UDim2.new(1,0,1,0); holder.BackgroundColor3 = base; holder.BorderSizePixel = 0
    holder.ClipsDescendants = true; holder.Parent = parent; corner(radius, holder); holder:SetAttribute("JLNoRepaint", true)
    local g = Instance.new("UIGradient"); g.Rotation = 125; g.Color = ColorSequence.new(base:Lerp(Color3.new(1,1,1),0.12), base:Lerp(Color3.new(0,0,0),0.45)); g.Parent = holder
    local letter = newTxt({Parent=holder,Text=spInitial(pl.name),Font=GB,Size=34,Color=Color3.new(1,1,1),XAlign=Enum.TextXAlignment.Center,Z=2})
    letter.TextTransparency = 0.35
    local img = Instance.new("ImageLabel"); img.Size = UDim2.new(1,0,1,0); img.BackgroundTransparency = 1; img.ScaleType = Enum.ScaleType.Crop
    img.ImageTransparency = 1; img.ZIndex = 3; img.Parent = holder; img:SetAttribute("JLNoRepaint", true)
    local function setImage(asset)
        if not asset or not img.Parent then return end
        img.Image = asset
        tw(img,{ImageTransparency = 0},.35); tw(letter,{TextTransparency = 1},.35)
    end
    return holder, setImage
end
local spPlayersCache = {}
local function buildSubPlacesUI(universeId, places)
    local CoreGui = game:GetService("CoreGui")
    local sgP = registerHubGui(Instance.new("ScreenGui"), "SubPlaces"); sgP.ResetOnSpawn = false; sgP.IgnoreGuiInset = true; sgP.DisplayOrder = 1000
    local okp = pcall(function() sgP.Parent = CoreGui end); if not okp or not sgP.Parent then sgP.Parent = PG end
    local alive = true
    local bd = Instance.new("Frame"); bd.Size = UDim2.new(1,0,1,0); bd.BackgroundColor3 = Color3.new(0,0,0); bd.BackgroundTransparency = 1; bd.BorderSizePixel = 0; bd.Active = true; bd.Parent = sgP
    local W, H = 540, 410
    local shell,card,showPopup,hidePopup = spPopup(bd, W, H)
    mkTopBar(card, ACCENTS[1])
    local HDR = 52
    local hdr = Instance.new("Frame"); hdr.Size = UDim2.new(1,0,0,HDR); hdr.Position = UDim2.new(0,0,0,3); hdr.BackgroundColor3 = C.pHdr; hdr.BorderSizePixel = 0; hdr.Parent = card; corner(14, hdr)
    local hfix = Instance.new("Frame"); hfix.Size = UDim2.new(1,0,0.5,0); hfix.Position = UDim2.new(0,0,0.5,0); hfix.BackgroundColor3 = C.pHdr; hfix.BorderSizePixel = 0; hfix.Parent = hdr
    local hline = Instance.new("Frame"); hline.Size = UDim2.new(1,0,0,1); hline.Position = UDim2.new(0,0,1,0); hline.BackgroundColor3 = C.divLine; hline.BorderSizePixel = 0; hline.ZIndex = 3; hline.Parent = hdr
    local hicon = spIcon("compass", hdr, 24, ACCENTS[1], 4); hicon.Position = UDim2.new(0,16,0.5,-12)
    local backBtn = Instance.new("TextButton"); backBtn.Size = UDim2.new(0,30,0,30); backBtn.Position = UDim2.new(0,10,0.5,-15); backBtn.BackgroundColor3 = C.btnBg; backBtn.BorderSizePixel = 0
    backBtn.Text = ""; backBtn.AutoButtonColor = false; backBtn.Visible = false; backBtn.ZIndex = 5; backBtn.Parent = hdr
    corner(8, backBtn); stroke(C.border, 1, backBtn); spChev(backBtn, "left", C.txt, 6)
    local titleL = newTxt({Parent=hdr,Text="Sub-Places",Font=GB,Size=15,Sz=UDim2.new(1,-110,0,20),Pos=UDim2.new(0,52,0,8),Z=4})
    local subL = newTxt({Parent=hdr,Text=#places .. " place" .. (#places == 1 and "" or "s") .. " in this experience",Font=GM,Size=10,Color=C.dim,Sz=UDim2.new(1,-110,0,14),Pos=UDim2.new(0,52,0,28),Z=4})
    local closeBtn = Instance.new("TextButton"); closeBtn.Size = UDim2.new(0,28,0,28); closeBtn.Position = UDim2.new(1,-40,0.5,-14); closeBtn.BackgroundColor3 = C.btnBg; closeBtn.BorderSizePixel = 0
    closeBtn.Text = ""; closeBtn.AutoButtonColor = false; closeBtn.ZIndex = 5; closeBtn.Parent = hdr; corner(8, closeBtn); stroke(C.border, 1, closeBtn)
    local xl = {}
    for _,rot in ipairs({45,-45}) do
        local l = Instance.new("Frame"); l.AnchorPoint = Vector2.new(0.5,0.5); l.Position = UDim2.new(0.5,0,0.5,0); l.Size = UDim2.new(0,12,0,2); l.Rotation = rot
        l.BackgroundColor3 = C.dim; l.BorderSizePixel = 0; l.ZIndex = 6; l.Parent = closeBtn; corner(1, l); xl[#xl + 1] = l
    end
    closeBtn.MouseEnter:Connect(function() if not touchLast() then for _,l in ipairs(xl) do tw(l,{BackgroundColor3 = C.danger},.12) end end end)
    closeBtn.MouseLeave:Connect(function() for _,l in ipairs(xl) do tw(l,{BackgroundColor3 = C.dim},.12) end end)
    local function closePopup()
        alive = false
        hidePopup()
        trackedDelay(.18, function() sgP:Destroy() end)
    end
    closeBtn.MouseButton1Click:Connect(closePopup)

    local body = Instance.new("Frame"); body.Position = UDim2.new(0,0,0,HDR + 3); body.Size = UDim2.new(1,0,1,-(HDR + 3)); body.BackgroundTransparency = 1; body.BorderSizePixel = 0
    body.ClipsDescendants = true; body.Parent = card
    local listPage = Instance.new("Frame"); listPage.Size = UDim2.new(1,0,1,0); listPage.BackgroundTransparency = 1; listPage.BorderSizePixel = 0; listPage.Parent = body
    local detailPage = Instance.new("Frame"); detailPage.Size = UDim2.new(1,0,1,0); detailPage.Position = UDim2.new(1,0,0,0); detailPage.BackgroundTransparency = 1
    detailPage.BorderSizePixel = 0; detailPage.Visible = false; detailPage.Parent = body

    -- иконки мест: сначала то, что есть сразу (иконка игры для текущего места), потом настоящие иконки мест
    local setters, assets = {}, {}
    local function applyAsset(id, asset)
        id = tostring(id); assets[id] = asset
        for _,fn in ipairs(setters[id] or {}) do pcall(fn, asset) end
    end
    local function thumbFor(parent, pl, radius)
        local holder,setImage = spThumb(parent, pl, radius)
        local id = tostring(pl.id)
        setters[id] = setters[id] or {}
        table.insert(setters[id], setImage)
        if assets[id] then setImage(assets[id]) end
        return holder
    end

    -- ===== список =====
    local searchBox = Instance.new("Frame"); searchBox.Size = UDim2.new(1,-28,0,30); searchBox.Position = UDim2.new(0,14,0,10); searchBox.BackgroundColor3 = C.input; searchBox.BorderSizePixel = 0; searchBox.Parent = listPage
    corner(8, searchBox); stroke(C.border, 1, searchBox)
    local lens = Instance.new("Frame"); lens.Size = UDim2.new(0,11,0,11); lens.Position = UDim2.new(0,11,0,9); lens.BackgroundTransparency = 1; lens.Parent = searchBox; corner(6, lens); stroke(C.dim, 1.5, lens)
    local lh = Instance.new("Frame"); lh.Size = UDim2.new(0,6,0,2); lh.Position = UDim2.new(0,19,0,20); lh.Rotation = 45; lh.BackgroundColor3 = C.dim; lh.BorderSizePixel = 0; lh.Parent = searchBox
    local search = Instance.new("TextBox"); search.Size = UDim2.new(1,-90,1,0); search.Position = UDim2.new(0,32,0,0); search.BackgroundTransparency = 1; search.Font = G; search.TextSize = 12
    search.TextColor3 = C.txt; search.PlaceholderText = "Search places..."; search.PlaceholderColor3 = C.dim; search.Text = ""; search.ClearTextOnFocus = false
    search.TextXAlignment = Enum.TextXAlignment.Left; search.Parent = searchBox
    local countL = newTxt({Parent=searchBox,Text="",Font=GM,Size=10,Color=C.dim,XAlign=Enum.TextXAlignment.Right,Sz=UDim2.new(0,52,1,0),Pos=UDim2.new(1,-60,0,0)})

    local gridSc = Instance.new("ScrollingFrame"); gridSc.Position = UDim2.new(0,0,0,48); gridSc.Size = UDim2.new(1,0,1,-48); gridSc.BackgroundTransparency = 1; gridSc.BorderSizePixel = 0
    gridSc.ScrollBarThickness = 4; gridSc.ScrollBarImageColor3 = C.border; gridSc.CanvasSize = UDim2.new(0,0,0,0); gridSc.Parent = listPage
    local usable = W - 28 - 6
    local GAPC = 10
    local cols = 3
    local cw = math.floor((usable - GAPC * (cols - 1)) / cols)
    local grid = Instance.new("UIGridLayout"); grid.CellSize = UDim2.new(0,cw,0,150); grid.CellPadding = UDim2.new(0,GAPC,0,GAPC); grid.SortOrder = Enum.SortOrder.LayoutOrder; grid.Parent = gridSc
    pad(14,8,6,14,gridSc)
    grid:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function() gridSc.CanvasSize = UDim2.new(0,0,0,grid.AbsoluteContentSize.Y + 22) end)
    local emptyL = newTxt({Parent=listPage,Text="No places found.",Font=GM,Size=12,Color=C.dim,XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(1,0,0,24),Pos=UDim2.new(0,0,0,110)})
    emptyL.Visible = false
    showPopup()

    local showDetail
    local cards = {}
    local cardBuildStarted = os.clock()
    for i,pl in ipairs(places) do
        local isCur = (tostring(pl.id) == tostring(game.PlaceId))
        local cf = Instance.new("Frame"); cf.BackgroundColor3 = C.badge; cf.BorderSizePixel = 0; cf.LayoutOrder = i; cf.Parent = gridSc; corner(10, cf)
        local st = stroke(isCur and ACCENTS[1] or C.border, isCur and 1.5 or 1, cf)
        local imgBox = Instance.new("Frame"); imgBox.Size = UDim2.new(1,-12,0,92); imgBox.Position = UDim2.new(0,6,0,6); imgBox.BackgroundTransparency = 1; imgBox.Parent = cf
        thumbFor(imgBox, pl, 7)
        if isCur then
            local ck = Instance.new("Frame"); ck.Size = UDim2.new(0,20,0,20); ck.Position = UDim2.new(1,-26,0,6); ck.BackgroundColor3 = ACCENTS[1]; ck.BorderSizePixel = 0; ck.ZIndex = 8; ck.Parent = imgBox; corner(10, ck)
            local cki = spIcon("check", ck, 12, Color3.new(1,1,1), 9); cki.Position = UDim2.new(0.5,-6,0.5,-6)
        end
        newTxt({Parent=cf,Text=pl.name or ("Place " .. tostring(pl.id)),Font=GB,Size=12,Sz=UDim2.new(1,-20,0,16),Pos=UDim2.new(0,10,0,104)})
        newTxt({Parent=cf,Text=isCur and "Current location" or ("ID " .. tostring(pl.id)),Font=GM,Size=10,Color=isCur and ACCENTS[1] or C.dim,Sz=UDim2.new(1,-20,0,14),Pos=UDim2.new(0,10,0,122)})
        local btn = Instance.new("TextButton"); btn.Size = UDim2.new(1,0,1,0); btn.BackgroundTransparency = 1; btn.Text = ""; btn.AutoButtonColor = false; btn.ZIndex = 30; btn.Parent = cf
        btn.MouseEnter:Connect(function()
            if touchLast() then return end
            tw(cf,{BackgroundColor3 = C.btnBg},.15); if not isCur then tw(st,{Color = C.dim},.15) end
        end)
        btn.MouseLeave:Connect(function()
            tw(cf,{BackgroundColor3 = C.badge},.15); if not isCur then tw(st,{Color = C.border},.15) end
        end)
        btn.MouseButton1Click:Connect(function() showDetail(pl) end)
        cards[#cards + 1] = {frame = cf, pl = pl}
        if i % 6 == 0 and i < #places then task.wait() end
    end
    if JL._perfEnabled then
        warn("[JustLib Perf] Sub-Places cards: " .. tostring(#cards) .. " cards in " .. string.format("%.3f s", os.clock() - cardBuildStarted))
    end
    local function applySearch()
        local q = search.Text:lower()
        local n = 0
        for _,c in ipairs(cards) do
            local hay = (tostring(c.pl.name or "") .. " " .. tostring(c.pl.id)):lower()
            local ok = q == "" or hay:find(q, 1, true) ~= nil
            c.frame.Visible = ok
            if ok then n = n + 1 end
        end
        countL.Text = n .. "/" .. #cards
        emptyL.Visible = (#cards > 0 and n == 0) or #cards == 0
        emptyL.Text = (#cards == 0) and "No places found." or "No matches."
    end
    search:GetPropertyChangedSignal("Text"):Connect(applySearch)
    applySearch()

    -- ===== окно места =====
    local view = "list"
    local curPl
    local function slide(toDetail)
        view = toDetail and "detail" or "list"
        local info = TweenInfo.new(.38, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
        if toDetail then
            detailPage.Visible = true; detailPage.Position = UDim2.new(0.14,0,0,0)
            createTween(detailPage, info, {Position = UDim2.new(0,0,0,0)}):Play()
            createTween(listPage, info, {Position = UDim2.new(-0.14,0,0,0)}):Play()
            backBtn.Visible = true; hicon.Visible = false
        else
            listPage.Visible = true
            createTween(listPage, info, {Position = UDim2.new(0,0,0,0)}):Play()
            createTween(detailPage, info, {Position = UDim2.new(0.14,0,0,0)}):Play()
            backBtn.Visible = false; hicon.Visible = true
            titleL.Text = "Sub-Places"; subL.Text = #places .. " place" .. (#places == 1 and "" or "s") .. " in this experience"
        end
        local mark = view
        trackedDelay(.4, function()
            if not alive or view ~= mark then return end
            if toDetail then listPage.Visible = false else detailPage.Visible = false end
        end)
    end
    backBtn.MouseButton1Click:Connect(function() if view == "detail" then slide(false) end end)
    backBtn.MouseEnter:Connect(function() if not touchLast() then tw(backBtn,{BackgroundColor3 = C.btnHov},.12) end end)
    backBtn.MouseLeave:Connect(function() tw(backBtn,{BackgroundColor3 = C.btnBg},.12) end)

    local function spButton(parent, y, text, iconKind, primary)
        local b = Instance.new("TextButton"); b.Size = UDim2.new(1,0,0,38); b.Position = UDim2.new(0,0,0,y)
        b.BackgroundColor3 = primary and ACCENTS[1] or C.btnBg; b.BorderSizePixel = 0; b.Text = ""; b.AutoButtonColor = false; b.Parent = parent
        corner(9, b); local st = stroke(primary and ACCENTS[1] or C.border, 1, b)
        local ic = spIcon(iconKind, b, 16, primary and Color3.new(1,1,1) or ACCENTS[1], 5); ic.Position = UDim2.new(0,14,0.5,-8)
        local lbl = newTxt({Parent=b,Text=text,Font=GB,Size=12,Color=primary and Color3.new(1,1,1) or C.txt,Sz=UDim2.new(1,-62,1,0),Pos=UDim2.new(0,40,0,0),Z=5})
        local ch = spChev(b, "right", primary and Color3.new(1,1,1) or C.dim, 5); ch.Position = UDim2.new(1,-20,0.5,0)
        local rest = b.BackgroundColor3
        b.MouseEnter:Connect(function()
            if touchLast() or b:GetAttribute("off") then return end
            tw(b,{BackgroundColor3 = primary and rest:Lerp(Color3.new(1,1,1),0.14) or C.btnHov},.12)
        end)
        b.MouseLeave:Connect(function() tw(b,{BackgroundColor3 = rest},.12) end)
        return b, lbl, ic, ch
    end

    local function loadPlayers(pl, label, force)
        local id = tostring(pl.id)
        local e = spPlayersCache[id]
        if e and not force and os.clock() - e.t < 60 then label.Text = e.text; return end
        label.Text = "..."
        trackedSpawn(function()
            local total, cursor, pages, truncated = 0, "", 0, false
            for _ = 1,4 do
                local res = execRequest({Url = "https://games.roblox.com/v1/games/" .. id .. "/servers/Public?limit=100" .. (cursor ~= "" and ("&cursor=" .. cursor) or ""), Method = "GET"})
                local ok,data = false,nil
                if res and res.Body then ok,data = pcall(HTTP.JSONDecode, HTTP, res.Body) end
                if not ok or type(data) ~= "table" or type(data.data) ~= "table" then
                    if pages == 0 then if label.Parent then label.Text = "-" end; return end
                    break
                end
                for _,s in ipairs(data.data) do total = total + (tonumber(s.playing) or 0) end
                pages = pages + 1
                cursor = data.nextPageCursor
                if not cursor or cursor == "" then break end
                if pages == 4 then truncated = true end
            end
            local text = tostring(total) .. (truncated and "+" or "")
            spPlayersCache[id] = {t = os.clock(), text = text}
            if label.Parent and curPl == pl then label.Text = text end
        end)
    end

    showDetail = function(pl)
        curPl = pl
        for _,ch in ipairs(detailPage:GetChildren()) do ch:Destroy() end
        local isCur = (tostring(pl.id) == tostring(game.PlaceId))
        titleL.Text = pl.name or ("Place " .. tostring(pl.id))
        subL.Text = isCur and "You are here" or ("Place ID " .. tostring(pl.id))
        -- слева: картинка и две «таблетки»
        local imgBox = Instance.new("Frame"); imgBox.Size = UDim2.new(0,232,0,170); imgBox.Position = UDim2.new(0,16,0,16); imgBox.BackgroundTransparency = 1; imgBox.Parent = detailPage
        thumbFor(imgBox, pl, 12); stroke(C.border, 1, imgBox); corner(12, imgBox)
        if isCur then
            local tag = Instance.new("Frame"); tag.Size = UDim2.new(0,104,0,22); tag.Position = UDim2.new(0,8,0,8); tag.BackgroundColor3 = ACCENTS[1]; tag.BorderSizePixel = 0; tag.ZIndex = 8; tag.Parent = imgBox; corner(11, tag)
            local tci = spIcon("check", tag, 10, Color3.new(1,1,1), 9); tci.Position = UDim2.new(0,10,0.5,-5)
            newTxt({Parent=tag,Text="You are here",Font=GB,Size=10,Color=Color3.new(1,1,1),Sz=UDim2.new(1,-24,1,0),Pos=UDim2.new(0,24,0,0),Z=9})
        end
        local function chip(y, label, value, onClick)
            local c = Instance.new("TextButton"); c.Size = UDim2.new(0,232,0,28); c.Position = UDim2.new(0,16,0,y); c.BackgroundColor3 = C.badge; c.BorderSizePixel = 0; c.Text = ""; c.AutoButtonColor = false; c.Parent = detailPage
            corner(8, c); stroke(C.border, 1, c)
            newTxt({Parent=c,Text=label,Font=GM,Size=11,Color=C.dim,Sz=UDim2.new(0.5,0,1,0),Pos=UDim2.new(0,10,0,0),Z=5})
            local v = newTxt({Parent=c,Text=value,Font=GB,Size=11,XAlign=Enum.TextXAlignment.Right,Sz=UDim2.new(0.5,-10,1,0),Pos=UDim2.new(0.5,0,0,0),Z=5})
            c.MouseEnter:Connect(function() if not touchLast() then tw(c,{BackgroundColor3 = C.btnBg},.12) end end)
            c.MouseLeave:Connect(function() tw(c,{BackgroundColor3 = C.badge},.12) end)
            c.MouseButton1Click:Connect(function() onClick(v) end)
            return v
        end
        chip(196, "Place ID", tostring(pl.id), function(v)
            if setclipboard then
                setclipboard(tostring(pl.id)); v.Text = "Copied!"
                trackedDelay(1.2, function() if v.Parent then v.Text = tostring(pl.id) end end)
            else JL:Notify({Title = "Copy", Desc = "Clipboard unsupported", Type = "Error", Duration = 3}) end
        end)
        local pv = chip(230, "Players online", "...", function(v) loadPlayers(pl, v, true) end)
        loadPlayers(pl, pv, false)
        -- справа: название, описание, кнопки
        local nm = newTxt({Parent=detailPage,Text=pl.name or ("Place " .. tostring(pl.id)),Font=GB,Size=18,Wrap=true,Sz=UDim2.new(0,260,0,46),Pos=UDim2.new(0,264,0,14)})
        nm.TextYAlignment = Enum.TextYAlignment.Top
        local desc = tostring(pl.description or "")
        if desc == "" then desc = "No description." end
        local dsc = Instance.new("ScrollingFrame"); dsc.Size = UDim2.new(0,260,0,108); dsc.Position = UDim2.new(0,264,0,66); dsc.BackgroundTransparency = 1; dsc.BorderSizePixel = 0
        dsc.ScrollBarThickness = 3; dsc.ScrollBarImageColor3 = C.border; dsc.CanvasSize = UDim2.new(0,0,0,0); dsc.Parent = detailPage
        local dh = fitH(desc, 12, GM, 250, 16, 4)
        local dl = newTxt({Parent=dsc,Text=desc,Font=GM,Size=12,Color=C.dim,Wrap=true,Sz=UDim2.new(1,-8,0,dh),Pos=UDim2.new(0,0,0,0)})
        dl.TextYAlignment = Enum.TextYAlignment.Top
        dsc.CanvasSize = UDim2.new(0,0,0,dh + 4)
        local btnHost = Instance.new("Frame"); btnHost.Size = UDim2.new(0,260,0,84); btnHost.Position = UDim2.new(0,264,0,186); btnHost.BackgroundTransparency = 1; btnHost.Parent = detailPage
        local tp, tpLbl = spButton(btnHost, 0, isCur and "You are here" or "Teleport", "pin", true)
        if isCur then tp.BackgroundTransparency = 0.55; tp.AutoButtonColor = false; tp:SetAttribute("off", true) end
        local busy = false
        tp.MouseButton1Click:Connect(function()
            if isCur or busy then return end
            busy = true; tpLbl.Text = "Teleporting..."
            local ok = pcall(function() game:GetService("TeleportService"):Teleport(pl.id, LP) end)
            if not ok then
                JL:Notify({Title = "Teleport", Desc = "Teleport failed", Type = "Error", Duration = 4})
            end
            trackedDelay(4, function() busy = false; if tpLbl.Parent then tpLbl.Text = "Teleport" end end)
        end)
        local cp, cpLbl = spButton(btnHost, 46, "Copy Teleport Script", "copy", false)
        cp.MouseButton1Click:Connect(function()
            if setclipboard then
                setclipboard('game:GetService("TeleportService"):Teleport(' .. tostring(pl.id) .. ', game.Players.LocalPlayer)')
                cpLbl.Text = "Copied!"
                JL:Notify({Title = "Copied", Desc = "Teleport script copied", Type = "Success", Duration = 3})
                trackedDelay(1.4, function() if cpLbl.Parent then cpLbl.Text = "Copy Teleport Script" end end)
            else
                JL:Notify({Title = "Copy", Desc = "Clipboard unsupported", Type = "Error", Duration = 3})
            end
        end)
        -- нижняя подпись
        local fl = Instance.new("Frame"); fl.Size = UDim2.new(1,-32,0,1); fl.Position = UDim2.new(0,16,0,282); fl.BackgroundColor3 = C.divLine; fl.BorderSizePixel = 0; fl.Parent = detailPage
        local sh = spIcon("info", detailPage, 14, C.dim, 4); sh.Position = UDim2.new(0,16,0,298)
        newTxt({Parent=detailPage,Text=isCur and "You are already in this place." or "Teleporting will move you to the selected sub place.",Font=GM,Size=11,Color=C.dim,Sz=UDim2.new(1,-60,0,16),Pos=UDim2.new(0,38,0,297)})
        slide(true)
    end

    -- настоящие иконки мест: Roblox thumbnails -> файл -> getcustomasset (если executor умеет); иначе остаётся градиент с буквой
    pcall(function()
        for _,pl in ipairs(places) do
            if tostring(pl.id) == tostring(game.PlaceId) then
                applyAsset(pl.id, "rbxthumb://type=GameIcon&id=" .. tostring(universeId) .. "&w=256&h=256")
            end
        end
    end)
    -- Для остальных мест оставляем локальный градиент с первой буквой.
    -- Не скачиваем миниатюры через executor request: синхронный HTTP может
    -- заморозить весь клиент даже из task.spawn/task.delay.
end
local function openSubPlaces(universeId)
    local hasReq = typeof(request) == "function" or typeof(http_request) == "function" or (syn and typeof(syn.request) == "function")
    if not hasReq then
        JL:Notify({Title = "Sub-Places", Desc = "Your executor doesn't support cross-origin requests", Type = "Error", Duration = 4})
        return
    end
    JL:Notify({Title = "Sub-Places", Desc = "Fetching place list...", Type = "Info", Duration = 2})
    trackedSpawn(function()
        local fetchStarted = os.clock()
        local places, cursor = {}, ""
        for _ = 1,3 do
            local res = execRequest({Url = "https://develop.roblox.com/v1/universes/" .. universeId .. "/places?sortOrder=Asc&limit=100" .. (cursor ~= "" and ("&cursor=" .. cursor) or ""), Method = "GET"})
            if not res or not res.Body then
                if #places == 0 then JL:Notify({Title = "Sub-Places", Desc = "Could not fetch the place list", Type = "Error", Duration = 4}); return end
                break
            end
            local ok,data = pcall(HTTP.JSONDecode, HTTP, res.Body)
            if not ok or type(data) ~= "table" or not data.data then
                if #places == 0 then JL:Notify({Title = "Sub-Places", Desc = "Unexpected response from Roblox", Type = "Error", Duration = 4}); return end
                break
            end
            for _,pl in ipairs(data.data) do places[#places + 1] = pl end
            cursor = data.nextPageCursor
            if not cursor or cursor == "" then break end
        end
        if JL._perfEnabled then
            warn("[JustLib Perf] Sub-Places fetch: " .. tostring(#places) .. " places in " .. string.format("%.3f s", os.clock() - fetchStarted))
        end
        local uiStarted = os.clock()
        local ok,err = pcall(buildSubPlacesUI, universeId, places)
        if JL._perfEnabled then
            warn("[JustLib Perf] Sub-Places UI total: " .. string.format("%.3f s", os.clock() - uiStarted))
        end
        if not ok then
            JL:Notify({Title = "Sub-Places", Desc = "UI error: " .. tostring(err), Type = "Error", Duration = 5})
            local g = (PG and PG:FindFirstChild("JLSubPlaces")) or game:GetService("CoreGui"):FindFirstChild("JLSubPlaces")
            if g then g:Destroy() end
        end
    end)
end
local function fetchDiscordInfo(inviteUrl, callback)
    local code = tostring(inviteUrl):match("discord%.gg/([%w-]+)") or tostring(inviteUrl):match("discord%.com/invite/([%w-]+)")
    if not code then return end
    trackedSpawn(function()
        local ok,body = pcall(function() return game:HttpGet("https://discord.com/api/v10/invites/" .. code .. "?with_counts=true") end)
        if not ok or not body then return end
        local ok2,data = pcall(HTTP.JSONDecode, HTTP, body)
        if ok2 and type(data) == "table" then
            pcall(callback, {
                name = data.guild and data.guild.name,
                members = data.approximate_member_count,
                online = data.approximate_presence_count,
            })
        end
    end)
end
function JL:KeySystem(kopts)
    kopts = kopts or {}
    local keyFile = (kopts.ConfigFile or (kopts.Title or "JustLib") .. "_Key") .. ".json"
    local function checkKey(key)
        if kopts.Subscription then
            local ok,reason = JL:RedeemKey(key)
            return ok, reason
        end
        if kopts.KeyValidator then
            local ok,r = pcall(kopts.KeyValidator, key)
            if ok and r then return true end
            return false, (ok and type(r) == "string" and r) or nil
        end
        if kopts.Keys then
            for _,k in ipairs(kopts.Keys) do if k == key then return true end end
        end
        return false
    end
    if kopts.SaveKey and readfile and isfile and pcall(isfile, keyFile) and isfile(keyFile) then
        local ok,raw = pcall(readfile, keyFile)
        if ok and raw and raw ~= "" then
            local ok2,saved = pcall(HTTP.JSONDecode, HTTP, raw)
            if ok2 and type(saved) == "table" and saved.userId == LP.UserId and saved.key and checkKey(saved.key) then
                return true
            end
        end
    end
    local CoreGui = game:GetService("CoreGui")
    local sgK = registerHubGui(Instance.new("ScreenGui"), "KeySystem"); sgK.ResetOnSpawn = false; sgK.IgnoreGuiInset = true; sgK.DisplayOrder = 1000
    local okp = pcall(function() sgK.Parent = CoreGui end); if not okp or not sgK.Parent then sgK.Parent = PG end
    local bd = Instance.new("Frame"); bd.Size = UDim2.new(1,0,1,0); bd.BackgroundColor3 = Color3.new(0,0,0); bd.BackgroundTransparency = 1; bd.BorderSizePixel = 0; bd.Active = true; bd.Parent = sgK
    local CW,CH = 580,352
    local shell,card,showPopup,hidePopup,heroH = mkPopup(bd,CW,CH,{
        Color = kopts.AccentColor or ACCENTS[1], Icon = kopts.Icon or "key-round",
        Title = kopts.Title or "Key System", Subtitle = kopts.Subtitle or "Key system",
    })
    local closeBtn = Instance.new("TextButton"); closeBtn.Size = UDim2.new(0,26,0,26); closeBtn.Position = UDim2.new(1,-38,0,heroH/2 - 13); closeBtn.BackgroundColor3 = Color3.new(0,0,0); closeBtn.BackgroundTransparency = 0.65; closeBtn.Text = "x"; closeBtn.Font = GB; closeBtn.TextSize = 13; closeBtn.TextColor3 = Color3.new(1,1,1); closeBtn.ZIndex = 5; closeBtn.Parent = card; corner(8,closeBtn)
    local topY = heroH + 20
    local LW = 348
    local left = Instance.new("Frame"); left.Size = UDim2.new(0,LW,1,-topY - 16); left.Position = UDim2.new(0,20,0,topY); left.BackgroundTransparency = 1; left.Parent = card
    local divider = Instance.new("Frame"); divider.Size = UDim2.new(0,1,1,-topY - 20); divider.Position = UDim2.new(0,LW + 32,0,topY); divider.BackgroundColor3 = C.divLine; divider.BorderSizePixel = 0; divider.Parent = card
    local right = Instance.new("Frame"); right.Size = UDim2.new(0,CW - LW - 68,1,-topY - 16); right.Position = UDim2.new(0,LW + 48,0,topY); right.BackgroundTransparency = 1; right.Parent = card
    if kopts.Note then newTxt({Parent=left,Text=kopts.Note,Font=GM,Size=11,Color=C.dim,Wrap=true,Sz=UDim2.new(1,0,0,32),Pos=UDim2.new(0,0,0,0)}) end
    local inputY = kopts.Note and 40 or 0
    newTxt({Parent=left,Text="License key",Font=GM,Size=11,Color=C.dim,Sz=UDim2.new(1,0,0,14),Pos=UDim2.new(0,0,0,inputY)})
    local inputBg = Instance.new("Frame"); inputBg.Size = UDim2.new(1,0,0,38); inputBg.Position = UDim2.new(0,0,0,inputY + 18); inputBg.BackgroundColor3 = C.input; inputBg.BorderSizePixel = 0; inputBg.Parent = left; corner(8,inputBg)
    local inputStroke = stroke(C.border,1,inputBg)
    local keyIcon = mkIcon(inputBg, "key", 15, 3); keyIcon.Position = UDim2.new(0,12,0.5,-7); if keyIcon:IsA("TextLabel") then keyIcon.TextColor3 = C.dim else keyIcon.ImageColor3 = C.dim end
    local keyBox = Instance.new("TextBox"); keyBox.Size = UDim2.new(1,-40,1,0); keyBox.Position = UDim2.new(0,34,0,0); keyBox.BackgroundTransparency = 1
    keyBox.PlaceholderText = "Paste your key here"; keyBox.PlaceholderColor3 = C.dim; keyBox.Font = GB; keyBox.TextSize = 13; keyBox.TextColor3 = C.txt; keyBox.ClearTextOnFocus = false; keyBox.Text = ""; keyBox.Parent = inputBg
    local btnY = inputY + 64
    local submitBtn = Instance.new("TextButton"); submitBtn.Size = UDim2.new(0.62,-4,0,38); submitBtn.Position = UDim2.new(0,0,0,btnY); submitBtn.BackgroundColor3 = ACCENTS[1]; submitBtn.BorderSizePixel = 0; submitBtn.AutoButtonColor = false; submitBtn.Text = ""; submitBtn.Parent = left; corner(8,submitBtn)
    newTxt({Parent=submitBtn,Text="Submit",Font=GB,Size=13,Color=Color3.new(1,1,1),XAlign=Enum.TextXAlignment.Center})
    local getKeyBtn = Instance.new("TextButton"); getKeyBtn.Size = UDim2.new(0.38,-4,0,38); getKeyBtn.Position = UDim2.new(0.62,8,0,btnY); getKeyBtn.BackgroundColor3 = C.btnBg; getKeyBtn.BorderSizePixel = 0; getKeyBtn.AutoButtonColor = false; getKeyBtn.Text = ""; getKeyBtn.Parent = left; corner(8,getKeyBtn); stroke(C.border,1,getKeyBtn)
    newTxt({Parent=getKeyBtn,Text="Get a key",Font=GB,Size=12,XAlign=Enum.TextXAlignment.Center})
    getKeyBtn.MouseButton1Click:Connect(function()
        if not kopts.GetKeyURL then return end
        if setclipboard then setclipboard(kopts.GetKeyURL); JL:Notify({Title = "Get a Key", Desc = "Link copied — open it in your browser", Type = "Info", Duration = 4})
        else JL:Notify({Title = "Get a Key", Desc = kopts.GetKeyURL, Type = "Info", Duration = 6}) end
    end)
    local statusY = btnY + 52
    
    avatarBox:SetAttribute("JLNoRepaint", true)
    trackedSpawn(function()
        local ok,content = pcall(function() return game:GetService("Players"):GetUserThumbnailAsync(LP.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100) end)
        if ok then avatarBox.Image = content end
    end)
    newTxt({Parent=left,Text="Welcome Back",Font=GM,Size=10,Color=C.dim,Sz=UDim2.new(1,-46,0,12),Pos=UDim2.new(0,46,0,statusY + 2)})
    newTxt({Parent=left,Text=LP.DisplayName .. "!",Font=GB,Size=13,Sz=UDim2.new(1,-46,0,18),Pos=UDim2.new(0,46,0,statusY + 14)})
    newTxt({Parent=right,Text="Detected game",Font=GM,Size=10,Color=C.dim,Sz=UDim2.new(1,0,0,14)})
    local gameCard = Instance.new("Frame"); gameCard.Size = UDim2.new(1,0,0,54); gameCard.Position = UDim2.new(0,0,0,18); gameCard.BackgroundColor3 = C.pHdr; gameCard.BorderSizePixel = 0; gameCard.Parent = right; corner(9,gameCard)
    local gIcon = Instance.new("ImageLabel"); gIcon.Size = UDim2.new(0,38,0,38); gIcon.Position = UDim2.new(0,8,0.5,-19); gIcon.BackgroundColor3 = C.btnBg; gIcon.BorderSizePixel = 0; gIcon.Parent = gameCard; corner(7,gIcon)
    gIcon:SetAttribute("JLNoRepaint", true)
    local gName = newTxt({Parent=gameCard,Text="Loading...",Font=GB,Size=12,Wrap=true,Sz=UDim2.new(1,-56,0,16),Pos=UDim2.new(0,50,0,8)})
    local gSub = newTxt({Parent=gameCard,Text="",Font=GM,Size=10,Color=C.dim,Sz=UDim2.new(1,-56,0,14),Pos=UDim2.new(0,50,0,26)})
    trackedSpawn(function()
        local ok,info = pcall(function() return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId, Enum.InfoType.Asset) end)
        if ok and info then
            gName.Text = kopts.GameName or info.Name or "Unknown"
            gSub.Text = "In list"
            if info.IconImageAssetId and info.IconImageAssetId ~= 0 then gIcon.Image = "rbxassetid://" .. info.IconImageAssetId end
        end
    end)
    local execName = detectExecutor()
    local rowY = 84
    local function statRow(label,value,valueColor)
        local row = Instance.new("Frame"); row.Size = UDim2.new(1,0,0,18); row.Position = UDim2.new(0,0,0,rowY); row.BackgroundTransparency = 1; row.Parent = right
        newTxt({Parent=row,Text=label,Font=GM,Size=11,Color=C.dim,Sz=UDim2.new(0.5,0,1,0)})
        local v = newTxt({Parent=row,Text=value,Font=GB,Size=11,Color=valueColor or C.txt,XAlign=Enum.TextXAlignment.Right,Sz=UDim2.new(0.5,0,1,0),Pos=UDim2.new(0.5,0,0,0)})
        rowY = rowY + 22
        return v
    end
    statRow("Executor", execName or "Unknown")
    local statusV = statRow("Status", "Key required", ACCENTS[4] or C.dim)
    if kopts.DiscordInvite then
        rowY = rowY + 6
        local commCard = Instance.new("Frame"); commCard.Size = UDim2.new(1,0,0,64); commCard.Position = UDim2.new(0,0,0,rowY); commCard.BackgroundColor3 = C.pHdr; commCard.BorderSizePixel = 0; commCard.Parent = right; corner(9,commCard)
        local dIcon = mkIcon(commCard, "message-circle", 20, 3); dIcon.Position = UDim2.new(0,10,0,8)
        newTxt({Parent=commCard,Text="Community",Font=GB,Size=11,Sz=UDim2.new(1,-16,0,14),Pos=UDim2.new(0,10,0,32)})
        local dSub = newTxt({Parent=commCard,Text="...",Font=GM,Size=9,Color=C.dim,Sz=UDim2.new(1,-16,0,12),Pos=UDim2.new(0,10,0,46)})
        fetchDiscordInfo(kopts.DiscordInvite, function(info2)
            local bits = {}
            if info2.members then bits[#bits+1] = info2.members .. " members" end
            if info2.online then bits[#bits+1] = info2.online .. " online" end
            if #bits > 0 then dSub.Text = table.concat(bits, " · ") end
        end)
        local joinBtn = Instance.new("TextButton"); joinBtn.Size = UDim2.new(0,50,0,22); joinBtn.Position = UDim2.new(1,-58,0,7); joinBtn.BackgroundColor3 = ACCENTS[1]; joinBtn.BorderSizePixel = 0; joinBtn.Text = "Join"; joinBtn.Font = GB; joinBtn.TextSize = 10; joinBtn.TextColor3 = Color3.new(1,1,1); joinBtn.Parent = commCard; corner(6,joinBtn)
        joinBtn.MouseButton1Click:Connect(function()
            if setclipboard then setclipboard(kopts.DiscordInvite); JL:Notify({Title = "Copied", Desc = "Invite link copied", Type = "Success", Duration = 3}) end
        end)
    end
    local result = nil
    closeBtn.MouseButton1Click:Connect(function() if result == nil then result = false end end)
    local function shakeInvalid(msg)
        tw(inputStroke,{Color = C.danger},.1)
        trackedDelay(.5, function() tw(inputStroke,{Color = C.border},.2) end)
        statusV.Text = "Invalid"; statusV.TextColor3 = C.danger
        JL:Notify({Title = "Key System", Desc = msg or "That key is not valid", Type = "Error", Duration = 4})
    end
    submitBtn.MouseButton1Click:Connect(function()
        local key = keyBox.Text:gsub("^%s+",""):gsub("%s+$","")
        if key == "" then shakeInvalid("Enter a key first"); return end
        statusV.Text = "Checking..."; statusV.TextColor3 = C.dim
        local valid,reason = checkKey(key)
        if valid then
            statusV.Text = "Valid"; statusV.TextColor3 = C.fpsGrn
            if kopts.SaveKey and writefile then
                pcall(writefile, keyFile, HTTP:JSONEncode({key = key, userId = LP.UserId}))
            end
            trackedDelay(.2, function() if result == nil then result = true end end)
        else
            shakeInvalid(reason)
        end
    end)
    showPopup()
    while result == nil do task.wait() end
    hidePopup(); task.wait(.16)
    sgK:Destroy()
    return result
end
local SUB = {tiers = {}, order = {}, current = nil, expDay = 0, key = nil, watchers = {}, opts = {}}
JL._sub = SUB
local function mul32(a,b)
    local ah,al = math.floor(a / 65536), a % 65536
    local bh,bl = math.floor(b / 65536), b % 65536
    return (((ah * bl + al * bh) % 65536) * 65536 + al * bl) % 4294967296
end
local function fnv32(str,seed)
    local h = seed
    for i = 1,#str do
        h = bit32.bxor(h, string.byte(str,i))
        h = mul32(h, 16777619)
    end
    h = bit32.bxor(h, bit32.rshift(h,15)); h = mul32(h, 2246822519)
    h = bit32.bxor(h, bit32.rshift(h,13)); h = mul32(h, 3266489917)
    return bit32.bxor(h, bit32.rshift(h,16))
end
local B36 = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
local function toB36(n,width)
    local out = ""
    repeat
        local d = n % 36
        out = B36:sub(d + 1,d + 1) .. out
        n = math.floor(n / 36)
    until n == 0
    while width and #out < width do out = "0" .. out end
    return out
end
local function keySig(secret,tierName,bind,nonce,expS)
    local msg = secret .. "|" .. tierName .. "|" .. bind .. "|" .. nonce .. "|" .. expS
    return toB36(fnv32(msg,2166136261),7) .. toB36(fnv32(msg .. "#",2654435761),7)
end
local function bindValue(mode)
    if mode == "Name" then return LP.Name:lower() end
    return tostring(LP.UserId)
end
local function todayDay() return math.floor(DateTime.now().UnixTimestamp / 86400) end
local function subFile() return (SUB.opts.File or "JustLib") .. "_Sub.json" end
function JL:GenerateKey(g)
    g = g or {}
    assert(g.Secret and g.Tier, "GenerateKey needs Secret and Tier")
    local prefix = g.Prefix or (g.Tier:gsub("%s",""))
    local mode = g.Bind or "UserId"
    local bind = "0"
    if mode == "UserId" and g.UserId then bind = tostring(g.UserId)
    elseif mode == "Name" and g.Name then bind = tostring(g.Name):lower() end
    local expDay = 0
    if g.Days and g.Days > 0 then expDay = todayDay() + math.floor(g.Days) end
    local rnd = Random.new()
    local nonce = ""
    for _ = 1,6 do local d = rnd:NextInteger(1,36); nonce = nonce .. B36:sub(d,d) end
    local expS = toB36(expDay)
    return prefix .. "-" .. nonce .. "-" .. expS .. "-" .. keySig(g.Secret, g.Tier, bind, nonce, expS)
end
function JL:ValidateKey(key)
    key = tostring(key or ""):gsub("%s","")
    if key == "" then return nil, "Enter a key first" end
    local o = SUB.opts
    if o.Validator then
        local ok,tierName,extra = pcall(o.Validator, key)
        if ok and type(tierName) == "string" and SUB.tiers[tierName] then
            local expDay = (type(extra) == "number" and extra > 0) and math.floor(extra / 86400) or 0
            return tierName, expDay
        end
        if o.ValidatorOnly then return nil, (ok and type(extra) == "string") and extra or "Invalid key" end
    end
    if not o.Secret then return nil, "Invalid key" end
    local up = key:upper()
    for _,rk in ipairs(o.Revoked or {}) do
        if tostring(rk):upper() == up then return nil, "This key was revoked" end
    end
    local prefix,nonce,expS,sig = up:match("^(.+)%-(%w+)%-(%w+)%-(%w+)$")
    if not prefix then return nil, "That doesn't look like a valid key" end
    local tier
    for _,t in ipairs(SUB.order) do
        local p = t.Prefix or (t.Name:gsub("%s",""))
        if p:upper() == prefix then tier = t; break end
    end
    if not tier then return nil, "Unknown key type" end
    local expDay = tonumber(expS,36) or 0
    if expDay ~= 0 and expDay <= todayDay() then return nil, "This key has expired" end
    local mode = o.Bind or "UserId"
    local binds = {"0"}
    if mode ~= "None" then binds[#binds + 1] = bindValue(mode) end
    for _,b in ipairs(binds) do
        if keySig(o.Secret, tier.Name, b, nonce, expS) == sig then return tier.Name, expDay end
    end
    return nil, "Invalid key, or it belongs to another account"
end
local function notifyTier()
    for _,cb in ipairs(SUB.watchers) do pcall(cb, SUB.current) end
end
local function clearSaved()
    if delfile and isfile then pcall(function() if isfile(subFile()) then delfile(subFile()) end end) end
end
local function applyTier(tierName,expDay,key,persist)
    SUB.current = tierName; SUB.expDay = expDay or 0; SUB.key = key
    if persist and writefile then pcall(writefile, subFile(), HTTP:JSONEncode({key = key, userId = LP.UserId})) end
    notifyTier()
end
local function checkExpiry()
    if SUB.current and SUB.expDay ~= 0 and SUB.expDay <= todayDay() then
        clearSaved(); applyTier(nil,0,nil,false)
    end
end
local function levelOf(name)
    if not name then return 0 end
    for i,t in ipairs(SUB.order) do if t.Name == name then return i end end
    return 0
end
function JL:RedeemKey(key,expectTier)
    local t,extra = JL:ValidateKey(key)
    if not t then return false, extra end
    if expectTier and t ~= expectTier then return false, "That key is for " .. t .. ", not " .. expectTier end
    applyTier(t, extra, (tostring(key):gsub("%s","")), true)
    return true
end
function JL:DeactivateSubscription() clearSaved(); applyTier(nil,0,nil,false) end
function JL:GetTier() checkExpiry(); return SUB.current end
function JL:GetTierLevel() checkExpiry(); return levelOf(SUB.current) end
function JL:HasTier(name)
    if not name then return true end
    local need = levelOf(name)
    if need == 0 then return false end
    return JL:GetTierLevel() >= need
end
function JL:OnTierChanged(cb) SUB.watchers[#SUB.watchers + 1] = cb; return cb end
function JL:OffTierChanged(cb)
    for i,w in ipairs(SUB.watchers) do if w == cb then table.remove(SUB.watchers, i); break end end
end
function JL:GetSubscriptionInfo()
    checkExpiry()
    local timeText
    if SUB.current then
        if SUB.expDay == 0 then timeText = "Lifetime"
        else
            local left = SUB.expDay - todayDay()
            timeText = left .. (left == 1 and " day left" or " days left")
        end
    end
    return {Name = SUB.current or (SUB.opts.FreeName or "Free"), Tier = SUB.current and SUB.tiers[SUB.current] or nil, Subscribed = SUB.current ~= nil, TimeText = timeText}
end
function JL:Subscriptions(o)
    SUB.opts = o or {}; SUB.tiers = {}; SUB.order = {}
    for _,t in ipairs(SUB.opts.Tiers or {}) do SUB.tiers[t.Name] = t; SUB.order[#SUB.order + 1] = t end
    if readfile and isfile then
        local okf,exists = pcall(isfile, subFile())
        if okf and exists then
            local okr,raw = pcall(readfile, subFile())
            if okr and raw and raw ~= "" then
                local okj,saved = pcall(HTTP.JSONDecode, HTTP, raw)
                if okj and type(saved) == "table" and saved.userId == LP.UserId and saved.key then
                    local t2,extra = JL:ValidateKey(saved.key)
                    if t2 then SUB.current = t2; SUB.expDay = extra or 0; SUB.key = saved.key end
                end
            end
        end
    end
    checkExpiry()
    notifyTier()
end
function JL:OpenSubscriptions()
    if type(JL._openSubscriptionPage) == "function" then
        local ok,result = pcall(JL._openSubscriptionPage)
        if ok then return result ~= false end
        warn("[JustLib Subscriptions] Could not open membership page: " .. tostring(result))
        return false
    end
    return false
end
local function mkSwitch(parent,pos,state,ac)
    local track = Instance.new("Frame"); track.Size = UDim2.new(0,34,0,18); track.Position = pos
    track.BackgroundColor3 = state and ac or C.togOff; track.BorderSizePixel = 0; track.Parent = parent; corner(9,track)
    local st = stroke(state and ac or C.border, 1, track)
    local knob = Instance.new("Frame"); knob.Size = UDim2.new(0,12,0,12)
    knob.Position = state and UDim2.new(1,-15,0.5,-6) or UDim2.new(0,3,0.5,-6)
    knob.BackgroundColor3 = state and Color3.new(1,1,1) or C.dim; knob.BorderSizePixel = 0; knob.Parent = track; corner(6,knob)
    local obj = {Frame = track}
    function obj.Set(v)
        tw(track,{BackgroundColor3 = v and ac or C.togOff},.15)
        tw(knob,{Position = v and UDim2.new(1,-15,0.5,-6) or UDim2.new(0,3,0.5,-6), BackgroundColor3 = v and Color3.new(1,1,1) or C.dim},.15)
        tw(st,{Color = v and ac or C.border},.15)
    end
    return obj
end
local function mkSliderBar(parent,pos,size,ac,vmin,vmax,step,init,onChange,onRelease)
    local track = Instance.new("Frame"); track.Size = size; track.Position = pos; track.BackgroundColor3 = C.slTrack; track.BorderSizePixel = 0; track.Parent = parent; corner(3,track)
    local fill = Instance.new("Frame"); fill.BackgroundColor3 = ac; fill.BorderSizePixel = 0; fill.Parent = track; corner(3,fill)
    local knob = Instance.new("Frame"); knob.Size = UDim2.new(0,14,0,14); knob.BackgroundColor3 = Color3.new(1,1,1); knob.BorderSizePixel = 0; knob.ZIndex = 2; knob.Parent = track; corner(7,knob)
    local knobStroke = stroke(Color3.fromRGB(20,20,24),1,knob)
    skinKnob(knob, knobStroke)
    local hit = Instance.new("TextButton"); hit.Size = UDim2.new(1,14,0,26); hit.Position = UDim2.new(0,-7,0.5,-13); hit.BackgroundTransparency = 1; hit.Text = ""; hit.AutoButtonColor = false; hit.ZIndex = 3; hit.Parent = track
    local val = snap(tonumber(init) or vmin, vmin, vmax, step)
    local function paint()
        local p = (vmax > vmin) and (val - vmin) / (vmax - vmin) or 0
        fill.Size = UDim2.new(p,0,1,0); knob.Position = UDim2.new(p,-7,0.5,-7)
    end
    paint()
    local obj = {}
    function obj.Set(v,silent)
        v = snap(tonumber(v) or vmin, vmin, vmax, step)
        local changed = (v ~= val); val = v; paint()
        if changed and not silent and onChange then onChange(v) end
    end
    function obj.Get() return val end
    local function fromX(x)
        local w = track.AbsoluteSize.X; if w <= 0 then return end
        local p = math.clamp((x - track.AbsolutePosition.X) / w, 0, 1)
        obj.Set(vmin + p * (vmax - vmin), false)
    end
    hit.InputBegan:Connect(function(i)
        if not isPtr(i) then return end
        fromX(i.Position.X); beginDrag(function(m) fromX(m.Position.X) end, onRelease)
    end)
    return obj
end
local function buildSteps(cfg)
    local steps = {}
    if cfg.Labels then
        for i,l in ipairs(cfg.Labels) do steps[i] = {label = tostring(l), value = (cfg.LabelValues and cfg.LabelValues[i]) or l} end
    else
        local mn,mx,st = cfg.Min or 1, cfg.Max or 5, cfg.Step or 1
        if st <= 0 then st = 1 end
        local dec = decimalsOf(st)
        local k = 0
        while mn + k * st <= mx + 1e-9 and k < 200 do
            local v = snap(mn + k * st, mn, mx, st)
            steps[#steps + 1] = {label = fmtNum(v, dec) .. (cfg.Suffix or ""), value = v}
            k = k + 1
        end
    end
    if cfg.All then
        local allStep = {label = cfg.AllText or "All", value = cfg.AllValue or "All"}
        if cfg.All == "Start" or cfg.All == "First" then table.insert(steps, 1, allStep) else steps[#steps + 1] = allStep end
    end
    return steps
end
local function mkSegmented(parent,pos,size,options,init,ac,onChange)
    local f = Instance.new("Frame"); f.Size = size; f.Position = pos; f.BackgroundColor3 = C.pHdr; f.BorderSizePixel = 0; f.Parent = parent; corner(8,f); stroke(C.border,1,f)
    local cur = init; local btns = {}; local n = math.max(#options,1)
    local function paint()
        for name,b in pairs(btns) do
            local on = (name == cur)
            tw(b,{BackgroundColor3 = on and ac or C.pHdr, TextColor3 = on and Color3.new(1,1,1) or C.dim},.15)
        end
    end
    local obj = {}
    for i,name in ipairs(options) do
        local b = Instance.new("TextButton"); b.Size = UDim2.new(1/n,-4,1,-6); b.Position = UDim2.new((i-1)/n,2,0,3)
        b.BackgroundColor3 = C.pHdr; b.BorderSizePixel = 0; b.AutoButtonColor = false; b.Text = tostring(name); b.Font = GB
        b.TextSize = 11; b.TextScaled = true; b.TextColor3 = C.dim; b.Parent = f; corner(6,b)
        local tc = Instance.new("UITextSizeConstraint"); tc.MaxTextSize = 11; tc.MinTextSize = 6; tc.Parent = b
        btns[name] = b
        b.MouseButton1Click:Connect(function()
            if cur == name then return end
            cur = name; paint(); if onChange then onChange(name) end
        end)
    end
    paint()
    function obj.Set(v,silent) if btns[v] then cur = v; paint(); if not silent and onChange then onChange(v) end end end
    function obj.Get() return cur end
    return obj
end
-- Переключатель страниц мультисекции (до 9 страниц):
--   "Segmented" - как раньше, одна полоса (удобно для 2-3 страниц)
--   "Scroll"    - одна лента, которую можно листать вправо/влево (колесо, перетаскивание, стрелки)
--   "Rows"      - кнопки складываются в строки по N штук (по умолчанию 3 в строке)
local function mkPageTabs(parent,pos,size,options,init,ac,onChange,mode,cols,unscale)
    if mode ~= "Rows" and mode ~= "Scroll" then return mkSegmented(parent,pos,size,options,init,ac,onChange) end
    unscale = unscale or function(px) return px end
    local f = Instance.new("Frame"); f.Size = size; f.Position = pos; f.BorderSizePixel = 0; f.Parent = parent
    local cur = init; local btns = {}; local obj = {}
    if mode == "Scroll" then f.BackgroundColor3 = C.pHdr; corner(8,f); stroke(C.border,1,f) else f.BackgroundTransparency = 1 end
    local function paint()
        for name,b in pairs(btns) do
            local on = (name == cur)
            tw(b,{BackgroundColor3 = on and ac or C.pHdr, TextColor3 = on and Color3.new(1,1,1) or C.dim},.15)
        end
    end
    local function mkBtn(name, host)
        local b = Instance.new("TextButton"); b.BackgroundColor3 = C.pHdr; b.BorderSizePixel = 0; b.AutoButtonColor = false; b.Text = tostring(name)
        b.Font = GB; b.TextSize = 11; b.TextColor3 = C.dim; b.Parent = host; corner(6,b)
        btns[name] = b
        b.MouseButton1Click:Connect(function()
            if cur == name then return end
            cur = name; paint()
            if obj.reveal then obj.reveal(name) end
            if onChange then onChange(name) end
        end)
        return b
    end
    if mode == "Rows" then
        local GAP, BH = 4, 26
        local n = #options; local c = math.max(cols or 3, 1)
        local idx, r = 1, 0
        while idx <= n do
            local k = math.min(c, n - idx + 1) -- последняя строка растягивается на всю ширину
            for j = 1,k do
                local b = mkBtn(options[idx + j - 1], f)
                b.Size = UDim2.new(1 / k, -GAP * (k - 1) / k, 0, BH)
                b.Position = UDim2.new((j - 1) / k, (j - 1) * GAP / k, 0, 2 + r * (BH + GAP))
                b.TextScaled = true
                local tc = Instance.new("UITextSizeConstraint"); tc.MaxTextSize = 11; tc.MinTextSize = 7; tc.Parent = b
            end
            idx = idx + k; r = r + 1
        end
    else
        local sc = Instance.new("ScrollingFrame"); sc.Size = UDim2.new(1,-4,1,-4); sc.Position = UDim2.new(0,2,0,2); sc.BackgroundTransparency = 1; sc.BorderSizePixel = 0
        sc.ScrollBarThickness = 0; sc.ScrollingDirection = Enum.ScrollingDirection.X; sc.CanvasSize = UDim2.new(0,0,0,0)
        sc.ElasticBehavior = Enum.ElasticBehavior.Never; sc.Parent = f
        local lay = Instance.new("UIListLayout"); lay.FillDirection = Enum.FillDirection.Horizontal; lay.Padding = UDim.new(0,4); lay.SortOrder = Enum.SortOrder.LayoutOrder; lay.Parent = sc
        for i,name in ipairs(options) do
            local b = mkBtn(name, sc); b.LayoutOrder = i
            local okm,bm = pcall(function() return TextService:GetTextSize(tostring(name), 11, GB, Vector2.new(240,30)) end)
            b.Size = UDim2.new(0, math.max(52, math.ceil(okm and bm.X or (#tostring(name) * 7)) + 24), 1, 0)
        end
        local function arrow(left)
            local a = Instance.new("TextButton"); a.Size = UDim2.new(0,24,1,-4); a.Position = left and UDim2.new(0,2,0,2) or UDim2.new(1,-26,0,2)
            a.BackgroundColor3 = C.pHdr; a.BorderSizePixel = 0; a.Text = ""; a.AutoButtonColor = false; a.ZIndex = 6; a.Visible = false; a.Parent = f; corner(6,a)
            local g = Instance.new("UIGradient")
            g.Transparency = NumberSequence.new(left
                and {NumberSequenceKeypoint.new(0,0), NumberSequenceKeypoint.new(0.6,0.12), NumberSequenceKeypoint.new(1,1)}
                or {NumberSequenceKeypoint.new(0,1), NumberSequenceKeypoint.new(0.4,0.12), NumberSequenceKeypoint.new(1,0)})
            g.Parent = a
            for k = 1,2 do -- шеврон рисуется фреймами
                local ln = Instance.new("Frame"); ln.AnchorPoint = Vector2.new(0.5,0.5); ln.Size = UDim2.new(0,7,0,2); ln.BackgroundColor3 = C.txt; ln.BorderSizePixel = 0; ln.ZIndex = 7
                ln.Position = UDim2.new(0.5, left and -3 or 3, 0.5, (k == 1) and -3 or 3)
                ln.Rotation = ((k == 1) == (not left)) and 45 or -45; ln.Parent = a; corner(1,ln)
            end
            return a
        end
        local aL, aR = arrow(true), arrow(false)
        local function win() return unscale(sc.AbsoluteWindowSize.X) end
        local function total() return unscale(lay.AbsoluteContentSize.X) end
        local function upd()
            sc.CanvasSize = UDim2.new(0, total(), 0, 0)
            local x = sc.CanvasPosition.X
            aL.Visible = x > 2; aR.Visible = x + win() < total() - 2
        end
        local function scrollTo(x)
            x = math.clamp(x, 0, math.max(0, total() - win()))
            createTween(sc, TweenInfo.new(.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), {CanvasPosition = Vector2.new(x,0)}):Play()
        end
        lay:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(upd)
        sc:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(upd)
        sc:GetPropertyChangedSignal("CanvasPosition"):Connect(upd)
        aL.MouseButton1Click:Connect(function() scrollTo(sc.CanvasPosition.X - 120) end)
        aR.MouseButton1Click:Connect(function() scrollTo(sc.CanvasPosition.X + 120) end)
        sc.InputChanged:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseWheel then scrollTo(sc.CanvasPosition.X - i.Position.Z * 80) end
        end)
        function obj.reveal(name) -- активная страница всегда в центре ленты
            local b = btns[name]; if not b then return end
            local rel = unscale(b.AbsolutePosition.X - sc.AbsolutePosition.X) + sc.CanvasPosition.X
            scrollTo(rel - win() / 2 + unscale(b.AbsoluteSize.X) / 2)
        end
        trackedDefer(upd)
    end
    paint()
    function obj.Set(v,silent) if btns[v] then cur = v; paint(); if obj.reveal then obj.reveal(v) end; if not silent and onChange then onChange(v) end end end
    function obj.Get() return cur end
    return obj
end
local function attachLockHidden(row,o)
    o = o or {}
    if o.Hidden then row.Visible = false end
    local locked = false
    local overlay
    local function build()
        if overlay then return end
        overlay = Instance.new("Frame"); overlay.Size = UDim2.new(1,0,1,0); overlay.BackgroundColor3 = Color3.new(0,0,0)
        overlay.BackgroundTransparency = 0.5; overlay.BorderSizePixel = 0; overlay.ZIndex = 50; overlay.Visible = false; overlay.Parent = row
        corner(7,overlay)
        local blocker = Instance.new("TextButton"); blocker.Size = UDim2.new(1,0,1,0); blocker.BackgroundTransparency = 1; blocker.Text = ""; blocker.ZIndex = 51; blocker.Parent = overlay
        blocker.MouseButton1Click:Connect(function()
            local msg = o.LockedMessage or (o.Requires and ("Requires " .. o.Requires))
            if msg then JL:Notify({Title = o.LockedTitle or "Locked", Desc = msg, Type = "Warn", Duration = 3}) end
            if o.Requires and o.OpenStore ~= false and JL.OpenSubscriptions then JL:OpenSubscriptions() end
        end)
        local badge = Instance.new("Frame"); badge.Size = UDim2.new(0,22,0,22); badge.AnchorPoint = Vector2.new(1,0.5); badge.Position = UDim2.new(1,-6,0.5,0)
        badge.BackgroundColor3 = Color3.fromRGB(40,40,44); badge.BorderSizePixel = 0; badge.ZIndex = 52; badge.Parent = overlay; corner(11,badge); stroke(Color3.fromRGB(90,90,98),1,badge)
        if JL._iconPack then
            local ic = mkIcon(badge, o.LockIcon or "lock", 13, 53)
            ic.AnchorPoint = Vector2.new(0.5,0.5); ic.Position = UDim2.new(0.5,0,0.5,0)
            if ic:IsA("TextLabel") then ic.TextColor3 = Color3.new(1,1,1) else ic.ImageColor3 = Color3.new(1,1,1) end
        else
            local body = Instance.new("Frame"); body.Size = UDim2.new(0,10,0,8); body.AnchorPoint = Vector2.new(0.5,0.5); body.Position = UDim2.new(0.5,0,0.5,3)
            body.BackgroundColor3 = Color3.new(1,1,1); body.BorderSizePixel = 0; body.ZIndex = 53; body.Parent = badge; corner(2,body)
            local ring = Instance.new("Frame"); ring.Size = UDim2.new(0,7,0,7); ring.AnchorPoint = Vector2.new(0.5,1); ring.Position = UDim2.new(0.5,0,0.5,0)
            ring.BackgroundTransparency = 1; ring.ZIndex = 52; ring.Parent = badge; corner(4,ring); stroke(Color3.new(1,1,1),1.5,ring)
        end
    end
    local function setLocked(v)
        locked = v
        if v then build(); overlay.Visible = true elseif overlay then overlay.Visible = false end
    end
    local function setHidden(v) row.Visible = not v end
    if o.Locked then setLocked(true) end
    if o.Requires or o.HiddenUntil then
        local function evalTier()
            if o.Requires then setLocked(not JL:HasTier(o.Requires)) end
            if o.HiddenUntil then setHidden(not JL:HasTier(o.HiddenUntil)) end
        end
        evalTier(); JL:OnTierChanged(evalTier)
    end
    return {
        SetLocked = function(_,v) setLocked(v) end,
        SetHidden = function(_,v) setHidden(v) end,
        ToggleLocked = function() setLocked(not locked); return locked end,
        ToggleHidden = function() setHidden(row.Visible); return not row.Visible end,
        IsLocked = function() return locked end,
        IsHidden = function() return not row.Visible end,
    }
end
local function keyFromName(n)
    if not n or n == "None" then return nil end
    local ok,k = pcall(function() return Enum.KeyCode[n] end)
    if ok then return k end
    return nil
end
local function shortKey(k)
    if not k then return "None" end
    local n = k.Name
    n = n:gsub("Left","L"):gsub("Right","R"):gsub("Control","Ctrl"):gsub("Return","Enter")
    return n
end
local function mkKeyChip(parent,pos,initName,onSet)
    local key = keyFromName(initName); local capturing = false
    local btn = Instance.new("TextButton"); btn.Size = UDim2.new(0,84,0,22); btn.Position = pos; btn.BackgroundColor3 = C.pHdr; btn.BorderSizePixel = 0
    btn.AutoButtonColor = false; btn.Font = GB; btn.TextSize = 11; btn.TextColor3 = C.txt; btn.Text = shortKey(key); btn.Parent = parent; corner(6,btn)
    local st = stroke(C.border,1,btn)
    btn.MouseButton1Click:Connect(function()
        capturing = true; JL._listening = true; btn.Text = "press a key..."; st.Color = ACCENTS[1]
    end)
    keep(UIS.InputBegan:Connect(function(i)
        if not capturing or i.UserInputType ~= Enum.UserInputType.Keyboard then return end
        capturing = false; st.Color = C.border
        trackedDefer(function() JL._listening = false end)
        if i.KeyCode == Enum.KeyCode.Escape then btn.Text = shortKey(key); return end
        if i.KeyCode == Enum.KeyCode.Backspace then key = nil else key = i.KeyCode end
        btn.Text = shortKey(key); if onSet then onSet(key) end
    end))
    local obj = {Btn = btn}
    function obj.Get() return key end
    function obj.Set(k) key = k; btn.Text = shortKey(k) end
    return obj
end
local _cpSg = nil
local function ensureCpSg(sg)
    if not _cpSg or not _cpSg.Parent then
        _cpSg = Instance.new("Frame"); _cpSg.Size = UDim2.new(1,0,1,0); _cpSg.BackgroundColor3 = Color3.new(0,0,0)
        _cpSg.BackgroundTransparency = 0.5; _cpSg.BorderSizePixel = 0; _cpSg.ZIndex = 200; _cpSg.Active = true; _cpSg.Visible = false; _cpSg.Parent = sg
        local bd = _cpSg
        bd.InputBegan:Connect(function(i)
            if not isPtr(i) then return end
            local card = bd:FindFirstChild("Card"); if not card then bd.Visible = false; return end
            local pos = Vector2.new(i.Position.X, i.Position.Y); local cp = card.AbsolutePosition; local cs = card.AbsoluteSize
            if pos.X < cp.X or pos.X > cp.X + cs.X or pos.Y < cp.Y or pos.Y > cp.Y + cs.Y then bd.Visible = false end
        end)
    end
    return _cpSg
end
local function openColorPicker(sg,currentColor,callback)
    local bd = ensureCpSg(sg); bd.Visible = true
    local old = bd:FindFirstChild("Card"); if old then old:Destroy() end
    local h,s,v = Color3.toHSV(currentColor)
    local card = Instance.new("Frame"); card.Name = "Card"; card.Size = UDim2.new(0,260,0,332); card.Position = UDim2.new(0.5,-130,0.5,-166)
    card.BackgroundColor3 = C.panel; card.BorderSizePixel = 0; card.Active = true; card.Parent = bd; corner(12,card); stroke(C.border,1,card)
    local hdr = Instance.new("Frame"); hdr.Size = UDim2.new(1,0,0,34); hdr.BackgroundColor3 = C.pHdr; hdr.BorderSizePixel = 0; hdr.Parent = card; corner(12,hdr)
    local hfix = Instance.new("Frame"); hfix.Size = UDim2.new(1,0,0.5,0); hfix.Position = UDim2.new(0,0,0.5,0); hfix.BackgroundColor3 = C.pHdr; hfix.BorderSizePixel = 0; hfix.Parent = hdr
    newTxt({Parent=hdr,Text="Color Picker",Font=GB,Size=13,Sz=UDim2.new(1,-90,1,0),Pos=UDim2.new(0,12,0,0)})
    local closeBtn = Instance.new("TextButton"); closeBtn.Size = UDim2.new(0,24,0,24); closeBtn.Position = UDim2.new(1,-30,0.5,-12); closeBtn.BackgroundColor3 = C.danger
    closeBtn.Text = "✕"; closeBtn.Font = GB; closeBtn.TextSize = 12; closeBtn.TextColor3 = Color3.new(1,1,1); closeBtn.ZIndex = 5; closeBtn.Parent = hdr; corner(7,closeBtn)
    closeBtn.MouseButton1Click:Connect(function() bd.Visible = false end)
    draggable(hdr,card)
    local preview = Instance.new("Frame"); preview.Size = UDim2.new(0,28,0,20); preview.Position = UDim2.new(1,-66,0.5,-10); preview.BackgroundColor3 = currentColor; preview.BorderSizePixel = 0; preview.ZIndex = 5; preview.Parent = hdr; corner(5,preview); stroke(C.border,1,preview)
    local svBg = Instance.new("Frame"); svBg.Size = UDim2.new(1,-20,0,130); svBg.Position = UDim2.new(0,10,0,44); svBg.BackgroundColor3 = Color3.fromHSV(h,1,1); svBg.BorderSizePixel = 0; svBg.Parent = card; corner(6,svBg)
    local svSat = Instance.new("Frame"); svSat.Size = UDim2.new(1,0,1,0); svSat.BackgroundColor3 = Color3.new(1,1,1); svSat.BorderSizePixel = 0; svSat.ZIndex = 2; svSat.Parent = svBg; corner(6,svSat)
    local g1 = Instance.new("UIGradient"); g1.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0,0),NumberSequenceKeypoint.new(1,1)}); g1.Parent = svSat
    local svVal = Instance.new("Frame"); svVal.Size = UDim2.new(1,0,1,0); svVal.BackgroundColor3 = Color3.new(0,0,0); svVal.BorderSizePixel = 0; svVal.ZIndex = 3; svVal.Parent = svBg; corner(6,svVal)
    local g2 = Instance.new("UIGradient"); g2.Rotation = 90; g2.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(1,0)}); g2.Parent = svVal
    local svCursor = Instance.new("Frame"); svCursor.Size = UDim2.new(0,12,0,12); svCursor.BackgroundTransparency = 1; svCursor.ZIndex = 4; svCursor.Parent = svBg; corner(6,svCursor); stroke(Color3.new(1,1,1),2,svCursor)
    local svHit = Instance.new("TextButton"); svHit.Size = UDim2.new(1,0,1,0); svHit.BackgroundTransparency = 1; svHit.Text = ""; svHit.ZIndex = 5; svHit.Parent = svBg
    local hueBar = Instance.new("Frame"); hueBar.Size = UDim2.new(1,-20,0,12); hueBar.Position = UDim2.new(0,10,0,184); hueBar.BackgroundColor3 = Color3.new(1,1,1); hueBar.BorderSizePixel = 0; hueBar.Parent = card; corner(5,hueBar)
    local hueG = Instance.new("UIGradient"); hueG.Color = ColorSequence.new({ColorSequenceKeypoint.new(0,Color3.fromRGB(255,0,0)),ColorSequenceKeypoint.new(0.167,Color3.fromRGB(255,255,0)),ColorSequenceKeypoint.new(0.333,Color3.fromRGB(0,255,0)),ColorSequenceKeypoint.new(0.5,Color3.fromRGB(0,255,255)),ColorSequenceKeypoint.new(0.667,Color3.fromRGB(0,0,255)),ColorSequenceKeypoint.new(0.833,Color3.fromRGB(255,0,255)),ColorSequenceKeypoint.new(1,Color3.fromRGB(255,0,0))}); hueG.Parent = hueBar
    local hueCursor = Instance.new("Frame"); hueCursor.Size = UDim2.new(0,8,1,6); hueCursor.BackgroundColor3 = Color3.new(1,1,1); hueCursor.BorderSizePixel = 0; hueCursor.ZIndex = 2; hueCursor.Parent = hueBar; corner(3,hueCursor); stroke(Color3.new(0,0,0),1,hueCursor)
    local hueHit = Instance.new("TextButton"); hueHit.Size = UDim2.new(1,0,1,8); hueHit.Position = UDim2.new(0,0,0,-4); hueHit.BackgroundTransparency = 1; hueHit.Text = ""; hueHit.ZIndex = 3; hueHit.Parent = hueBar
    local rgbBars = {}; local rgbVals = {}
    local hexBox
    local commit
    local chanCols = {Color3.fromRGB(255,90,90), Color3.fromRGB(90,220,120), Color3.fromRGB(90,150,255)}
    local function rgbChanged()
        local col = Color3.fromRGB(rgbBars[1].Get(), rgbBars[2].Get(), rgbBars[3].Get())
        h,s,v = Color3.toHSV(col)
    end
    for idx,lab in ipairs({"R","G","B"}) do
        local row = Instance.new("Frame"); row.Size = UDim2.new(1,-20,0,22); row.Position = UDim2.new(0,10,0,206 + (idx-1)*26); row.BackgroundTransparency = 1; row.Parent = card
        newTxt({Parent=row,Text=lab,Font=GB,Size=11,Color=C.dim,Sz=UDim2.new(0,14,1,0)})
        rgbVals[idx] = newTxt({Parent=row,Text="0",Font=GB,Size=11,XAlign=Enum.TextXAlignment.Right,Sz=UDim2.new(0,34,1,0),Pos=UDim2.new(1,-34,0,0)})
        local col0 = Color3.fromHSV(h,s,v); local ch0 = (idx == 1 and col0.R) or (idx == 2 and col0.G) or col0.B
        rgbBars[idx] = mkSliderBar(row, UDim2.new(0,26,0.5,-3), UDim2.new(1,-72,0,6), chanCols[idx], 0, 255, 1, math.round(ch0 * 255), function()
            rgbChanged(); commit(idx)
        end)
    end
    local hexRow = Instance.new("Frame"); hexRow.Size = UDim2.new(1,-20,0,26); hexRow.Position = UDim2.new(0,10,0,292); hexRow.BackgroundTransparency = 1; hexRow.Parent = card
    newTxt({Parent=hexRow,Text="HEX",Font=GB,Size=11,Color=C.dim,Sz=UDim2.new(0,34,1,0)})
    hexBox = Instance.new("TextBox"); hexBox.Size = UDim2.new(1,-40,1,0); hexBox.Position = UDim2.new(0,40,0,0); hexBox.BackgroundColor3 = C.pHdr; hexBox.BorderSizePixel = 0
    hexBox.Font = GB; hexBox.TextSize = 12; hexBox.TextColor3 = C.txt; hexBox.ClearTextOnFocus = false; hexBox.Text = ""; hexBox.Parent = hexRow; corner(6,hexBox); stroke(C.border,1,hexBox)
    commit = function(srcIdx)
        local col = Color3.fromHSV(h,s,v)
        preview.BackgroundColor3 = col; svBg.BackgroundColor3 = Color3.fromHSV(h,1,1)
        svCursor.Position = UDim2.new(s,-6,1-v,-6); hueCursor.Position = UDim2.new(h,-4,0,-3)
        local chs = {col.R, col.G, col.B}
        for i = 1,3 do
            local n = math.round(chs[i] * 255)
            if i ~= srcIdx then rgbBars[i].Set(n, true) end
            rgbVals[i].Text = tostring(n)
        end
        local okh,hx = pcall(function() return col:ToHex() end)
        if okh and hexBox and not hexBox:IsFocused() then hexBox.Text = "#" .. hx:upper() end
        if callback then callback(col) end
    end
    hexBox.FocusLost:Connect(function()
        local t = hexBox.Text:gsub("#",""):gsub("%s","")
        if #t == 6 then
            local ok,c3 = pcall(function() return Color3.fromHex(t) end)
            if ok and c3 then h,s,v = Color3.toHSV(c3) end
        end
        commit(0)
    end)
    local function svFrom(i)
        local ap,as = svBg.AbsolutePosition, svBg.AbsoluteSize
        s = math.clamp((i.Position.X - ap.X) / as.X, 0, 1); v = math.clamp(1 - (i.Position.Y - ap.Y) / as.Y, 0, 1); commit(0)
    end
    svHit.InputBegan:Connect(function(i) if isPtr(i) then svFrom(i); beginDrag(svFrom) end end)
    local function hueFrom(i)
        local ap,as = hueBar.AbsolutePosition, hueBar.AbsoluteSize
        h = math.clamp((i.Position.X - ap.X) / as.X, 0, 1); commit(0)
    end
    hueHit.InputBegan:Connect(function(i) if isPtr(i) then hueFrom(i); beginDrag(hueFrom) end end)
    local cb0 = callback; callback = nil; commit(0); callback = cb0
end
local function compactWidth(cfg)
    if not cfg then return 0 end
    local t = cfg.Type or "Toggle"
    if t == "Toggle" then return 34
    elseif t == "ColorPicker" then return 30
    elseif t == "Keybind" then return 84
    elseif t == "Button" then return cfg.Width or 78
    elseif t == "Slider" then return cfg.Width or 96
    elseif t == "Segmented" then return cfg.Width or 110
    end
    return 0
end
local function mkCompactControl(parent,x,w,cfg,ac,regFlag,parentSg,cfgGet,cfgSet,cfgHas)
    cfg = cfg or {}
    local t = cfg.Type or "Toggle"
    if t == "Toggle" then
        local had = cfgHas(cfg.Flag); local state = cfgGet(cfg.Flag, cfg.Default or false)
        local sw = mkSwitch(parent, UDim2.new(0,x,0.5,-9), state, ac)
        local hit = Instance.new("TextButton"); hit.Size = UDim2.new(0,34,0,22); hit.Position = UDim2.new(0,x,0.5,-11); hit.BackgroundTransparency = 1; hit.Text = ""; hit.Parent = parent
        hit.MouseButton1Click:Connect(function()
            state = not state; sw.Set(state); cfgSet(cfg.Flag, state)
            if cfg.Callback then pcall(cfg.Callback, state) end
        end)
        if cfg.Callback and had then pcall(cfg.Callback, state) end
        local ret = {Set = function(_,v) state = v; sw.Set(v); cfgSet(cfg.Flag, v) end, Get = function() return state end}
        regFlag(cfg.Flag, ret, cfg.NoSave)
        return ret
    elseif t == "ColorPicker" then
        local had = cfgHas(cfg.Flag)
        local cur = cfgGet(cfg.Flag, cfg.Default or Color3.fromRGB(255,255,255))
        if type(cur) == "table" then cur = Color3.fromRGB(cur[1] or 255, cur[2] or 255, cur[3] or 255) end
        if cfg.Flag then JL.Flags[cfg.Flag] = cur end
        local sw = Instance.new("TextButton"); sw.Size = UDim2.new(0,30,0,20); sw.Position = UDim2.new(0,x,0.5,-10); sw.BackgroundColor3 = cur; sw.AutoButtonColor = false; sw.Text = ""; sw.BorderSizePixel = 0; sw.Parent = parent
        corner(6,sw); stroke(C.border,1,sw); sw:SetAttribute("JLNoRepaint", true)
        sw.MouseButton1Click:Connect(function()
            openColorPicker(parentSg, cur, function(col)
                cur = col; sw.BackgroundColor3 = col
                cfgSet(cfg.Flag, col, {math.round(col.R * 255), math.round(col.G * 255), math.round(col.B * 255)})
                if cfg.Callback then pcall(cfg.Callback, col) end
            end)
        end)
        if cfg.Callback and had then pcall(cfg.Callback, cur) end
        local ret = {Get = function() return cur end, Set = function(_,v) cur = v; sw.BackgroundColor3 = v end}
        regFlag(cfg.Flag, ret, cfg.NoSave)
        return ret
    elseif t == "Keybind" then
        local defName = (typeof(cfg.Default) == "EnumItem" and cfg.Default.Name) or (cfg.Default and tostring(cfg.Default)) or "None"
        local nm = cfgGet(cfg.Flag, defName)
        local chip = mkKeyChip(parent, UDim2.new(0,x,0.5,-11), nm, function(k)
            cfgSet(cfg.Flag, k and k.Name or "None"); if cfg.Callback then pcall(cfg.Callback, k) end
        end)
        local ret = {Get = function() return chip.Get() end, Set = function(_,k) chip.Set(k); cfgSet(cfg.Flag, k and k.Name or "None") end}
        regFlag(cfg.Flag, ret, cfg.NoSave)
        return ret
    elseif t == "Slider" then
        local vmin = cfg.Min or 0; local vmax = cfg.Max or 100; local step = cfg.Step or 1; local dec = decimalsOf(step); local suffix = cfg.Suffix or ""
        local had = cfgHas(cfg.Flag)
        local val = snap(tonumber(cfgGet(cfg.Flag, cfg.Default or vmin)) or vmin, vmin, vmax, step)
        local valL = newTxt({Parent=parent,Text=fmtNum(val,dec) .. suffix,Font=GB,Size=10,Color=C.dim,XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(0,w,0,12),Pos=UDim2.new(0,x,0.5,-17)})
        local bar = mkSliderBar(parent, UDim2.new(0,x,0.5,0), UDim2.new(0,w,0,6), ac, vmin, vmax, step, val, function(v)
            val = v; valL.Text = fmtNum(v,dec) .. suffix; cfgSet(cfg.Flag, v)
            if cfg.Callback then pcall(cfg.Callback, v) end
        end)
        if cfg.Callback and had then pcall(cfg.Callback, val) end
        local ret = {
            Get = function() return val end,
            Set = function(_,v) bar.Set(v, true); val = bar.Get(); valL.Text = fmtNum(val,dec) .. suffix; cfgSet(cfg.Flag, val) end,
        }
        regFlag(cfg.Flag, ret, cfg.NoSave)
        return ret
    elseif t == "Segmented" then
        local opts2 = cfg.Options or {}; local had = cfgHas(cfg.Flag)
        local cur = cfgGet(cfg.Flag, cfg.Default or opts2[1])
        local seg = mkSegmented(parent, UDim2.new(0,x,0.5,-12), UDim2.new(0,w,0,24), opts2, cur, ac, function(v)
            cfgSet(cfg.Flag, v); if cfg.Callback then pcall(cfg.Callback, v) end
        end)
        if cfg.Callback and had then pcall(cfg.Callback, cur) end
        local ret = {Get = seg.Get, Set = function(_,v) seg.Set(v, true); cfgSet(cfg.Flag, v) end}
        regFlag(cfg.Flag, ret, cfg.NoSave)
        return ret
    elseif t == "Button" then
        local b = Instance.new("TextButton"); b.Size = UDim2.new(0,w,0,26); b.Position = UDim2.new(0,x,0.5,-13); b.BackgroundColor3 = C.btnBg; b.BorderSizePixel = 0; b.AutoButtonColor = false
        b.Text = cfg.Name or "Button"; b.Font = GB; b.TextSize = 11; b.TextColor3 = C.txt; b.TextWrapped = true; b.Parent = parent
        corner(6,b); stroke(C.border,1,b)
        b.MouseEnter:Connect(function()
            if touchLast() then return end
            b:SetAttribute("JLHover", true); tw(b,{BackgroundColor3 = C.btnHov},.1)
        end)
        b.MouseLeave:Connect(function() b:SetAttribute("JLHover", false); tw(b,{BackgroundColor3 = C.btnBg},.1) end)
        b.MouseButton1Click:Connect(function()
            local fl = (b:GetAttribute("JLFlash") or 0) + 1; b:SetAttribute("JLFlash", fl)
            tw(b,{BackgroundColor3 = ac},.06)
            trackedDelay(.14, function()
                if b:GetAttribute("JLFlash") ~= fl then return end
                tw(b,{BackgroundColor3 = b:GetAttribute("JLHover") and C.btnHov or C.btnBg},.12)
            end)
            if cfg.Callback then pcall(cfg.Callback) end
        end)
        return {Instance = b}
    end
    return {}
end
local function isDividerOpt(o) return type(o) == "table" and o.Divider ~= nil end
local function dividerHeight(o) return (type(o.Divider) == "string") and 22 or 12 end
local function mkOptDivider(container,order,o,h)
    local row = Instance.new("Frame"); row.Size = UDim2.new(1,0,0,h); row.BackgroundTransparency = 1; row.LayoutOrder = order; row.Parent = container
    local line = Instance.new("Frame"); line.Size = UDim2.new(1,0,0,1); line.Position = UDim2.new(0,0,0.5,0); line.BackgroundColor3 = C.divLine; line.BorderSizePixel = 0; line.Parent = row
    if type(o.Divider) == "string" then
        local lw = math.min(#o.Divider * 6 + 14, 140)
        local chip = Instance.new("Frame"); chip.Size = UDim2.new(0,lw,0,14); chip.Position = UDim2.new(0.5,-lw / 2,0.5,-7); chip.BackgroundColor3 = C.pHdr; chip.BorderSizePixel = 0; chip.Parent = row
        newTxt({Parent=chip,Text=o.Divider,Font=GB,Size=9,Color=C.dim,XAlign=Enum.TextXAlignment.Center})
    end
end
local function attachWidgets(content,INNER,ac,uiScale,parentSg,attachTip,config)
    local cfgGet, cfgSet, cfgHas = config.Get, config.Set, config.Has
    local function unscale(px)
        local s = (uiScale and uiScale.Scale) or 1
        if not s or s <= 0 then s = 1 end
        return px / s
    end
    local iOrd = 0
    local Sec = {}
    local ICONW = 22
    local function iconAtLabel(holder,icon,topH)
        if not icon then return 0 end
        local ic = mkIcon(holder, icon, 15, 5); ic.Position = UDim2.new(0,4,0,math.floor((topH - 15) / 2)); ic.Size = UDim2.new(0,15,0,15)
        if ic:IsA("TextLabel") then ic.TextColor3 = ac else ic.ImageColor3 = ac end
        return ICONW
    end
    local function edgeIcon(holder,icon,left,y)
        if not icon then return 0 end
        local ic = mkIcon(holder, icon, 14, 5); ic.Size = UDim2.new(0,14,0,14)
        ic.Position = left and UDim2.new(0,5,0,y) or UDim2.new(1,-19,0,y)
        if ic:IsA("TextLabel") then ic.TextColor3 = C.dim else ic.ImageColor3 = C.dim end
        return 20
    end
    local function iconSlot(holder,icon)
        if not icon then return 0 end
        local ic = mkIcon(holder, icon, 15, 5); ic.Position = UDim2.new(0,10,0.5,-7); ic.Size = UDim2.new(0,15,0,15)
        if ic:IsA("TextLabel") then ic.TextColor3 = ac else ic.ImageColor3 = ac end
        return ICONW
    end
    local function tip(guiObject,text) if attachTip then attachTip(guiObject, text) end end
    JL._metaButtons = JL._metaButtons or {}
    local function openMetaPanel(title, meta, settingsMode)
        local overlay = Instance.new("Frame")
        overlay.Name = "JLMetaOverlay"; overlay.Size = UDim2.new(1,0,1,0)
        overlay.BackgroundColor3 = C.backdrop; overlay.BackgroundTransparency = 0.28
        overlay.BorderSizePixel = 0; overlay.ZIndex = 90; overlay.Parent = parentSg
        local panel = Instance.new("Frame")
        panel.Name = "JLMetaPanel"; panel.Size = UDim2.new(0.68,0,0.52,0)
        panel.Position = UDim2.new(0.5,0,0.5,0); panel.AnchorPoint = Vector2.new(0.5,0.5)
        panel.BackgroundColor3 = C.panel; panel.BorderSizePixel = 0
        panel.ClipsDescendants = true; panel.ZIndex = 91; panel.Parent = overlay
        corner(12,panel); stroke(C.border,1,panel)
        local limit = Instance.new("UISizeConstraint")
        limit.MinSize = Vector2.new(190,150); limit.MaxSize = Vector2.new(300,340); limit.Parent = panel
        local accentBar = Instance.new("Frame")
        accentBar.Size = UDim2.new(1,0,0,3); accentBar.BackgroundColor3 = ac
        accentBar.BorderSizePixel = 0; accentBar.ZIndex = 94; accentBar.Parent = panel
        local head = Instance.new("Frame")
        head.Size = UDim2.new(1,0,0,42); head.Position = UDim2.new(0,0,0,3)
        head.BackgroundColor3 = C.pHdr; head.BorderSizePixel = 0; head.ZIndex = 92; head.Parent = panel
        local iconTile = Instance.new("Frame")
        iconTile.Size = UDim2.new(0,25,0,25); iconTile.Position = UDim2.new(0,10,0,8)
        iconTile.BackgroundColor3 = C.badgeHi; iconTile.BorderSizePixel = 0; iconTile.ZIndex = 93; iconTile.Parent = head
        corner(10,iconTile)
        newTxt({Parent=iconTile,Text=settingsMode and "⚙" or "ⓘ",Font=GB,Size=13,Color=ac,XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(1,0,1,0),Z=94})
        newTxt({Parent=head,Text=tostring(title or (settingsMode and "Settings" or "Information")),Font=GB,Size=11,Color=C.txt,Sz=UDim2.new(1,-76,0,16),Pos=UDim2.new(0,43,0,6),Z=94})
        newTxt({Parent=head,Text=settingsMode and "Customize this item" or "Item information and details",Font=GM,Size=8,Color=C.dim,Sz=UDim2.new(1,-76,0,12),Pos=UDim2.new(0,43,0,22),Z=94})
        local close = Instance.new("TextButton")
        close.Size = UDim2.new(0,22,0,22); close.Position = UDim2.new(1,-30,0,8)
        close.BackgroundColor3 = C.btnBg; close.BorderSizePixel = 0; close.AutoButtonColor = false
        close.Text = "×"; close.Font = GB; close.TextSize = 18; close.TextColor3 = C.txt
        close.ZIndex = 95; close.Parent = head; corner(9,close); stroke(C.border,1,close)
        close.MouseEnter:Connect(function() if not touchLast() then tw(close,{BackgroundColor3=C.btnHov},0.1) end end)
        close.MouseLeave:Connect(function() tw(close,{BackgroundColor3=C.btnBg},0.1) end)
        close.MouseButton1Click:Connect(function() overlay:Destroy() end)
        local body = Instance.new("ScrollingFrame")
        body.Size = UDim2.new(1,-14,1,-51); body.Position = UDim2.new(0,7,0,48)
        body.BackgroundTransparency = 1; body.BorderSizePixel = 0
        body.ScrollBarThickness = 3; body.ScrollBarImageColor3 = ac
        body.ScrollingDirection = Enum.ScrollingDirection.Y; body.Active = true
        body.AutomaticCanvasSize = Enum.AutomaticSize.Y; body.CanvasSize = UDim2.new(0,0,0,0)
        body.ZIndex = 92; body.Parent = panel
        if settingsMode then
            local layout = Instance.new("UIListLayout")
            layout.SortOrder = Enum.SortOrder.LayoutOrder; layout.Padding = UDim.new(0,6); layout.Parent = body
            pad(2,2,3,6,body)
            local innerWidth = math.max(170, math.min(264, panel.AbsoluteSize.X - 28))
            local nested = attachWidgets(body,innerWidth,ac,uiScale,parentSg,attachTip,config)
            local count = 0
            for _,definition in ipairs(type(meta) == "table" and meta or {}) do
                if type(definition) == "table" then
                    count = count + 1
                    local kind = tostring(definition.Type or "Toggle")
                    if kind == "Textbox" or kind == "TextBox" then kind = "Input" end
                    local create = nested[kind]
                    if type(create) == "function" then
                        local config = {}
                        for k,v in pairs(definition) do config[k] = v end
                        config.Flag = config.Flag or ("JLMeta_" .. tostring(title) .. "_" .. tostring(config.Name or kind))
                        create(nested,config)
                    else
                        newTxt({Parent=body,Text="Unsupported setting: " .. kind,Font=GM,Size=10,Color=C.dim,Sz=UDim2.new(1,-8,0,20),Z=93})
                    end
                end
            end
            if count == 0 then newTxt({Parent=body,Text="No settings are available for this item.",Font=GM,Size=11,Color=C.dim,Sz=UDim2.new(1,-8,0,24),Pos=UDim2.new(0,4,0,4),Z=93}) end
        else
            local info = type(meta) == "table" and meta or {Description=tostring(meta or "")}
            local blocks = {
                {Title=info.Title or "Overview",Text=info.Description or info.Desc or info.Text,Kind="main"},
                {Title=info.DetailsTitle or "Additional details",Text=info.Details,Kind="detail"},
                {Title=info.Warning and (info.WarningTitle or "Important") or nil,Text=info.Warning,Kind="warning"},
            }
            local y, count = 4, 0
            for _,item in ipairs(blocks) do
                if item.Text and tostring(item.Text) ~= "" then
                    count = count + 1
                    local headingText = item.Title and tostring(item.Title) or ""
                    local cardWidth = math.max(140,panel.AbsoluteSize.X - 36)
                    local titleHeight = headingText ~= "" and fitH(headingText,11,GB,cardWidth,16,4) or 0
                    local descHeight = fitH(tostring(item.Text),10,GM,cardWidth,18,9)
                    local card = Instance.new("Frame")
                    card.Size = UDim2.new(1,-6,0,titleHeight + descHeight + (titleHeight > 0 and 5 or 0) + 18)
                    card.Position = UDim2.new(0,2,0,y)
                    card.BackgroundColor3 = item.Kind == "warning" and C.pHdr or C.btnBg
                    card.BorderSizePixel = 0; card.ZIndex = 93; card.Parent = body
                    corner(9,card)
                    local accent = Instance.new("Frame")
                    accent.Size = UDim2.new(0,3,1,-18); accent.Position = UDim2.new(0,0,0,9)
                    accent.BackgroundColor3 = item.Kind == "warning" and C.danger or ac
                    accent.BorderSizePixel = 0; accent.ZIndex = 94; accent.Parent = card; corner(2,accent)
                    local content = Instance.new("Frame")
                    content.Size = UDim2.new(1,-22,1,-12); content.Position = UDim2.new(0,12,0,6)
                    content.BackgroundTransparency = 1; content.ZIndex = 94; content.Parent = card
                    if titleHeight > 0 then
                        newTxt({Parent=content,Text=headingText,Font=GB,Size=11,Color=item.Kind == "warning" and C.danger or ac,Wrap=true,Sz=UDim2.new(1,0,0,titleHeight),Z=95})
                    end
                    local desc = newTxt({Parent=content,Text=tostring(item.Text),Font=GM,Size=10,Color=C.txt,Wrap=true,Sz=UDim2.new(1,0,0,descHeight),Pos=UDim2.new(0,0,0,titleHeight > 0 and titleHeight + 5 or 0),Z=95})
                    desc.TextYAlignment = Enum.TextYAlignment.Top
                    y = y + card.Size.Y.Offset + 6
                end
            end
            if count == 0 then newTxt({Parent=body,Text="No additional information has been provided.",Font=GM,Size=11,Color=C.dim,Sz=UDim2.new(1,-8,0,24),Pos=UDim2.new(0,4,0,4),Z=93}) end
            body.CanvasSize = UDim2.new(0,0,0,y + 6)
        end
    end
    local function addMetaButtons(row, definition)
        if type(definition) ~= "table" or not row then return end
        local settings = type(definition.Settings) == "table" and #definition.Settings > 0
        local info = definition.Info ~= nil and definition.Info ~= false and definition.Info ~= ""
        if not settings and not info then return end

        -- Metadata actions use a separate wrapper. The control row and its
        -- internal GUI hierarchy are not resized or repositioned.
        local parent = row.Parent
        if not parent then return end
        local wrapper = Instance.new("Frame")
        wrapper.Name = "JLMetaRow"
        wrapper.Size = UDim2.new(1,0,0,0)
        wrapper.AutomaticSize = Enum.AutomaticSize.Y
        wrapper.BackgroundTransparency = 1
        wrapper.BorderSizePixel = 0
        wrapper.ClipsDescendants = false
        wrapper.LayoutOrder = row.LayoutOrder
        wrapper.Parent = parent

        local originalSize = row.Size
        row.Parent = wrapper
        row.Position = UDim2.new(0,0,0,18)
        row.Size = originalSize

        local capsule = Instance.new("Frame")
        capsule.Name = "JLMetaActions"
        capsule.Size = UDim2.new(0,(settings and info) and 38 or 19,0,16)
        capsule.Position = UDim2.new(1,-4,0,1)
        capsule.AnchorPoint = Vector2.new(1,0)
        capsule.BackgroundColor3 = C.pHdr
        capsule.BorderSizePixel = 0
        capsule.ZIndex = 56
        capsule.Parent = wrapper
        corner(7,capsule)

        local function make(iconName,help,order,action)
            local button = Instance.new("TextButton")
            button.Name = iconName == "settings" and "JLSettingsAction" or "JLInfoAction"
            button.Size = UDim2.new(0,17,0,16)
            button.Position = UDim2.new(0,(order-1)*19,0,0)
            button.BackgroundTransparency = 1
            button.BorderSizePixel = 0
            button.AutoButtonColor = false
            button.Text = ""
            button.ZIndex = 57
            button.Parent = capsule
            local icon = mkIcon(button,iconName,11,58)
            icon.AnchorPoint = Vector2.new(0.5,0.5)
            icon.Position = UDim2.new(0.5,0,0.5,0)
            icon.Size = UDim2.new(0,11,0,11)
            if icon:IsA("TextLabel") then icon.TextColor3 = ac else icon.ImageColor3 = ac end
            button.MouseEnter:Connect(function()
                if touchLast() then return end
                tw(capsule,{BackgroundColor3=C.btnHov},0.1)
            end)
            button.MouseLeave:Connect(function()
                tw(capsule,{BackgroundColor3=C.pHdr},0.1)
            end)
            tip(button,help)
            button.MouseButton1Click:Connect(action)
            JL._metaButtons[#JL._metaButtons + 1] = button
            button.Visible = not JL._remoteEditActive
        end

        local order = 1
        if settings then
            make("settings","Settings",order,function()
                openMetaPanel((definition.Name or "Control") .. " · Settings",definition.Settings,true)
            end)
            order = order + 1
        end
        if info then
            make("info","More information",order,function()
                openMetaPanel((definition.Name or "Control") .. " · Info",definition.Info,false)
            end)
        end
    end
    local function newRow(h2)
        iOrd = iOrd + 1
        local r = Instance.new("Frame"); r.Size = UDim2.new(1,0,0,h2); r.BackgroundTransparency = 1; r.BorderSizePixel = 0; r.LayoutOrder = iOrd; r.Parent = content
        JL._newRows[#JL._newRows + 1] = r
        return r
    end
    local function hover(b,base,hov)
        b.MouseEnter:Connect(function()
            if touchLast() then return end
            b:SetAttribute("JLHover", true); tw(b,{BackgroundColor3 = C.btnHov},.1)
        end)
        b.MouseLeave:Connect(function()
            b:SetAttribute("JLHover", false); tw(b,{BackgroundColor3 = C.btnBg},.1)
        end)
    end
    local function regFlag(flag,ctrl,noSave)
        if not flag then return end
        JL._registry[flag] = ctrl
        if noSave then JL._noSave[flag] = true else JL._noSave[flag] = nil end
    end
    local function mergeLock(ret,row,o)
        local lh = attachLockHidden(row, o)
        ret.SetLocked = lh.SetLocked; ret.SetHidden = lh.SetHidden; ret.IsLocked = lh.IsLocked; ret.IsHidden = lh.IsHidden
        ret.ToggleLocked = lh.ToggleLocked; ret.ToggleHidden = lh.ToggleHidden
        ret.Row = row
        return ret
    end
    function Sec:Toggle(o)
        o = o or {}
        local had = cfgHas(o.Flag); local state = cfgGet(o.Flag, o.Default or false)
        local name = o.Name or "Toggle"; local iconW = o.Icon and ICONW or 0; local labW = INNER - 10 - 48 - iconW
        local row = newRow(fitH(name, 12, GB, labW, 32, 14))
        local bg = Instance.new("TextButton"); bg.Size = UDim2.new(1,0,1,0); bg.BackgroundColor3 = C.btnBg; bg.Text = ""; bg.AutoButtonColor = false; bg.BorderSizePixel = 0; bg.Parent = row
        corner(7,bg); stroke(C.border,1,bg); hover(bg, C.btnBg, C.btnHov); tip(bg, o.Tooltip)
        iconSlot(bg, o.Icon)
        local titleLabel = newTxt({Parent=bg,Text=name,Font=GB,Size=12,Wrap=true,Sz=UDim2.new(0,labW,1,0),Pos=UDim2.new(0,10 + iconW,0,0)})
        local sw = mkSwitch(bg, UDim2.new(1,-44,0.5,-9), state, ac)
        local ret
        local watchers = {}
        local function notifyW(v) for _,w in ipairs(watchers) do pcall(w, v) end end
        local function commitState(v)
            state = v; sw.Set(v); cfgSet(o.Flag, v)
            if o.Callback then pcall(o.Callback, v) end
            notifyW(v)
        end
        local function click()
            local nxt = not state
            local when = o.NeedsWhen or "On"
            if o.Needs and (when == "Both" or (when == "On") == nxt) and GUIDE.block(o, row, function() commitState(nxt) end) then return end
            commitState(nxt)
        end
        bg.MouseButton1Click:Connect(click)
        if o.Callback and had then pcall(o.Callback, state) end
        ret = {
            Set = function(_,v) state = v; sw.Set(v); cfgSet(o.Flag, v); notifyW(v) end, Get = function() return state end,
            Click = function() click() end, Watch = function(_,fn) watchers[#watchers + 1] = fn end,
        }
        -- Keep the Remote edit layout inside this Toggle's scope so it can resize
        -- the real label and switch instances instead of relying on out-of-scope locals.
        ret._remoteEditLayout = function(editing)
            local reserve = editing and 32 or 0
            bg.Size = UDim2.new(1,-reserve,bg.Size.Y.Scale,bg.Size.Y.Offset)
            bg.ClipsDescendants = true
            titleLabel.Size = UDim2.new(0,math.max(0,labW - reserve - (editing and 8 or 0)),1,0)
            titleLabel.ClipsDescendants = true
            sw.Frame.Position = UDim2.new(1,editing and -76 or -44,0.5,-9)
        end
        regFlag(o.Flag, ret, o.NoSave)
        local out = mergeLock(ret, row, o)
        if o.Remote then JL._remoteAttach("Toggle", o, out) end
        return out
    end
    function Sec:ToggleGroup(o)
        o = o or {}
        local mode = (o.Mode == "Move") and "Move" or "Lock"
        local clearOthers = o.ClearOthers ~= false
        local maxActive = tonumber(o.MaxActive)
        local order, defs, items, state, mset, fifo = {}, {}, {}, {}, {}, {}
        for _,it in ipairs(o.Options or {}) do
            local d = type(it) == "table" and it or {Name = tostring(it)}
            local n = d.Name or "Item"
            order[#order + 1] = n; defs[n] = d
        end
        if #order == 0 then return nil end
        local masterList = {}
        local ml = o.Masters
        if type(ml) == "string" then ml = {ml} end
        for _,m in ipairs(ml or {order[1]}) do if defs[m] and not mset[m] then mset[m] = true; masterList[#masterList + 1] = m end end
        local defaults = {}
        if type(o.Default) == "string" then defaults[o.Default] = true
        elseif type(o.Default) == "table" then for _,n in ipairs(o.Default) do defaults[n] = true end end
        local msg = o.LockedMessage or ("Turn off " .. table.concat(masterList, " / ") .. " first")
        local building = true
        local function anyMaster() for _,m in ipairs(masterList) do if state[m] then return true end end return false end
        local function activeList() local t = {}; for _,n in ipairs(order) do if state[n] then t[#t + 1] = n end end; return t end
        local function refreshLocks()
            local lock = mode == "Lock" and anyMaster()
            for _,n in ipairs(order) do if not mset[n] then items[n]:SetLocked(lock) end end
        end
        local function fire(n,v,quiet)
            if quiet then return end
            local d = defs[n]
            if d.Callback then pcall(d.Callback, v) end
            if o.Callback then pcall(o.Callback, n, v, activeList()) end
        end
        local function dropFifo(n)
            for i = #fifo,1,-1 do if fifo[i] == n then table.remove(fifo,i) end end
        end
        local function setQuiet(n,v)
            state[n] = v; items[n]:Set(v)
            dropFifo(n)
            if v and not mset[n] then fifo[#fifo + 1] = n end
        end
        local function onChange(n,v,quiet)
            state[n] = v
            dropFifo(n)
            if v and not mset[n] then fifo[#fifo + 1] = n end
            if v then
                if mset[n] then
                    if clearOthers then
                        for _,x in ipairs(order) do
                            if not mset[x] and state[x] then setQuiet(x,false); fire(x,false,quiet) end
                        end
                    end
                else
                    if mode == "Move" then
                        for _,m in ipairs(masterList) do
                            if state[m] then setQuiet(m,false); fire(m,false,quiet) end
                        end
                    end
                    if maxActive and maxActive >= 1 then
                        while #fifo > maxActive do
                            local old = table.remove(fifo,1)
                            if old == n then break end
                            setQuiet(old,false); fire(old,false,quiet)
                        end
                    end
                end
            end
            refreshLocks()
            fire(n,v,quiet)
        end
        if o.Name then self:Divider({Label = o.Name}) end
        local hadSaved = false
        for _,n in ipairs(order) do
            local d = defs[n]
            local flag = d.Flag or (o.Flag and (o.Flag .. "_" .. n) or nil)
            if cfgHas(flag) then hadSaved = true end
            items[n] = self:Toggle({
                Name = n, Flag = flag, Default = d.Default or defaults[n] or false, Icon = d.Icon, Tooltip = d.Tooltip, NoSave = o.NoSave,
                Background = d.Background or o.Background, LockedTitle = o.LockedTitle or "Locked", LockedMessage = msg, LockIcon = o.LockIcon,
                Callback = function(v) if building then state[n] = v else onChange(n,v) end end,
            })
            state[n] = items[n]:Get()
        end
        building = false
        if anyMaster() and clearOthers then
            for _,x in ipairs(order) do if not mset[x] and state[x] then setQuiet(x,false) end end
        end
        for _,n in ipairs(order) do if state[n] and not mset[n] then fifo[#fifo + 1] = n end end
        if maxActive and maxActive >= 1 then
            while #fifo > maxActive do setQuiet(table.remove(fifo,1),false) end
        end
        refreshLocks()
        if hadSaved then for _,n in ipairs(order) do fire(n,state[n]) end end
        local ret = {Items = items}
        function ret.Get() local t = {}; for k,v in pairs(state) do t[k] = v end; return t end
        function ret.GetActive() return activeList() end
        function ret.GetMode() return mode end
        function ret.SetMode(_,m) mode = (m == "Move") and "Move" or "Lock"; refreshLocks() end
        function ret.Set(_,n,v,fireCallbacks)
            if items[n] == nil then return false end
            v = v and true or false
            if state[n] == v then return true end
            if mode == "Lock" and v and not mset[n] and anyMaster() then return false end
            items[n]:Set(v)
            onChange(n,v,fireCallbacks ~= true)
            return true
        end
        return ret
    end
    function Sec:Slider(o)
        o = o or {}
        local vmin = o.Min or 0; local vmax = o.Max or 100; local step = o.Step or o.Increment or 1
        local dec = decimalsOf(step); local suffix = o.Suffix or ""
        local had = cfgHas(o.Flag)
        local val = snap(tonumber(cfgGet(o.Flag, o.Default or vmin)) or vmin, vmin, vmax, step)
        local name = o.Name or "Slider"; local iconW = o.Icon and ICONW or 0
        local topH = fitH(name, 12, GB, INNER - 4 - 66 - iconW, 18, 2)
        local row = newRow(topH + 24)
        tip(row, o.Tooltip)
        iconAtLabel(row, o.Icon, topH)
        local eL = edgeIcon(row, o.IconLeft, true, topH + 5)
        local eR = edgeIcon(row, o.IconRight, false, topH + 5)
        newTxt({Parent=row,Text=name,Font=GB,Size=12,Wrap=true,Sz=UDim2.new(1,-66 - iconW,0,topH),Pos=UDim2.new(0,4 + iconW,0,0)})
        local box = Instance.new("TextBox"); box.Size = UDim2.new(0,58,0,18); box.Position = UDim2.new(1,-58,0,math.floor((topH - 18) / 2))
        box.BackgroundColor3 = C.pHdr; box.BorderSizePixel = 0; box.Font = GB; box.TextSize = 11; box.TextColor3 = C.dim; box.ClearTextOnFocus = false
        box.Text = fmtNum(val, dec) .. suffix; box.Parent = row; corner(5,box)
        local bar
        bar = mkSliderBar(row, UDim2.new(0,6 + eL,0,topH + 9), UDim2.new(1,-12 - eL - eR,0,6), ac, vmin, vmax, step, val, function(v)
            val = v; box.Text = fmtNum(v, dec) .. suffix; cfgSet(o.Flag, v)
            if o.Callback then pcall(o.Callback, v) end
        end)
        box.Focused:Connect(function() box.Text = fmtNum(val, dec); box.TextColor3 = C.txt end)
        box.FocusLost:Connect(function()
            box.TextColor3 = C.dim
            local n = tonumber(box.Text); if n then bar.Set(n, false) end
            box.Text = fmtNum(val, dec) .. suffix
        end)
        if o.Callback and had then pcall(o.Callback, val) end
        local ret = {
            Set = function(_,v) bar.Set(v, true); val = bar.Get(); box.Text = fmtNum(val, dec) .. suffix; cfgSet(o.Flag, val) end,
            Get = function() return val end,
        }
        regFlag(o.Flag, ret, o.NoSave)
        return mergeLock(ret, row, o)
    end
    function Sec:Button(o)
        o = o or {}
        local iconW = o.Icon and ICONW or 0
        local row = newRow(fitH(o.Name or "Button", 12, GB, INNER - 20 - iconW, 32, 14))
        local btn = Instance.new("TextButton"); btn.Size = UDim2.new(1,0,1,0); btn.BackgroundColor3 = C.btnBg; btn.BorderSizePixel = 0; btn.AutoButtonColor = false
        btn.Text = ""; btn.Font = GB; btn.TextSize = 12; btn.TextColor3 = C.txt; btn.Parent = row
        corner(7,btn); stroke(C.border,1,btn); hover(btn, C.btnBg, C.btnHov); tip(btn, o.Tooltip)
        iconSlot(btn, o.Icon)
        newTxt({Parent=btn,Text=o.Name or "Button",Font=GB,Size=12,Wrap=true,XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(1,-10 - iconW,1,0),Pos=UDim2.new(0,iconW,0,0)})
        local presses = 0
        local function press()
            presses = presses + 1
            local fl = (btn:GetAttribute("JLFlash") or 0) + 1; btn:SetAttribute("JLFlash", fl)
            tw(btn,{BackgroundColor3 = ac},.06)
            trackedDelay(.14, function()
                if btn:GetAttribute("JLFlash") ~= fl then return end
                tw(btn,{BackgroundColor3 = btn:GetAttribute("JLHover") and C.btnHov or C.btnBg},.12)
            end)
            if o.Callback then pcall(o.Callback) end
        end
        local function activate()
            if o.Needs and GUIDE.block(o, row, press) then return end
            press()
        end
        btn.MouseButton1Click:Connect(activate)
        local bret = {Instance = btn, Get = function() return presses end, Click = function() activate() end}
        regFlag(o.Flag, bret, true)
        local out = mergeLock(bret, row, o)
        if o.Remote then JL._remoteAttach("Button", o, out) end
        return out
    end
    function Sec:Hold(o)
        o = o or {}
        local holdTime = math.max(0, tonumber(o.HoldTime) or 0)
        local name = o.Name or "Hold"
        local hasKeybind = o.Keybind ~= nil or o.Default ~= nil
        local defaultKey = o.Keybind or o.Default
        local defaultName = (typeof(defaultKey) == "EnumItem" and defaultKey.Name) or (defaultKey and tostring(defaultKey)) or "None"
        local keyName = hasKeybind and (cfgGet(o.Flag, defaultName) or defaultName) or "None"
        local keybind = (keyName ~= "None" and Enum.KeyCode[keyName]) or nil
        local reserve = hasKeybind and 88 or 0
        local row = newRow(fitH(name, 12, GB, INNER - 20 - reserve, 32, 14))
        local btn = Instance.new("TextButton")
        btn.Size = UDim2.new(1, -reserve, 1, 0)
        btn.BackgroundColor3 = C.btnBg
        btn.BorderSizePixel = 0
        btn.AutoButtonColor = false
        btn.Text = ""
        btn.ClipsDescendants = true
        btn.Font = GB
        btn.TextSize = 12
        btn.TextColor3 = C.txt
        btn.Parent = row
        corner(7,btn); stroke(C.border,1,btn); hover(btn,C.btnBg,C.btnHov); tip(btn,o.Tooltip)
        local progress = Instance.new("Frame")
        progress.Name = "HoldProgress"
        progress.Size = UDim2.new(0,0,1,0)
        progress.Position = UDim2.new(0,0,0,0)
        progress.BackgroundColor3 = ac:Lerp(Color3.new(1,1,1),0.32)
        progress.BackgroundTransparency = 0.08
        progress.BorderSizePixel = 0
        progress.ZIndex = btn.ZIndex
        progress.Parent = btn
        corner(7,progress)
        local iconW = iconSlot(btn,o.Icon)
        newTxt({Parent=btn,Text=name,Font=GB,Size=12,Wrap=true,XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(1,-10-iconW,1,0),Pos=UDim2.new(0,iconW,0,0)})
        local chip
        if hasKeybind then
            chip = mkKeyChip(row,UDim2.new(1,-78,0.5,-11),keyName,function(k)
                keybind = k
                cfgSet(o.Flag,k and k.Name or "None")
                if o.OnKeybindChanged then pcall(o.OnKeybindChanged,k) end
            end)
        end
        local active = false
        local completed = false
        local startedAt = 0
        local generation = 0
        local activeInput
        local activeSource
        local function elapsed()
            return active and math.max(0,os.clock()-startedAt) or 0
        end
        local function fire()
            local duration = math.max(holdTime,os.clock()-startedAt)
            local function invoke()
                if o.Callback then pcall(o.Callback,duration) end
            end
            if o.Needs and GUIDE.block(o,row,invoke) then return end
            invoke()
        end
        local progressTween
        local finish
        local function start(source,input)
            if active then return end
            active = true
            completed = false
            activeSource = source
            activeInput = input
            startedAt = os.clock()
            generation = generation + 1
            local token = generation
            tw(btn,{BackgroundColor3=C.btnHov},0.08)

            -- The callback is driven by the exact tween that fills the progress bar.
            -- This keeps the visual completion and Hold completion on the same clock.
            progressTween = createTween(progress,TweenInfo.new(holdTime,Enum.EasingStyle.Quart,Enum.EasingDirection.Out),{Size=UDim2.new(1,0,1,0)})
            keep(progressTween.Completed:Connect(function(playbackState)
                if playbackState ~= Enum.PlaybackState.Completed then return end
                if not active or generation ~= token or completed then return end
                completed = true
                fire()
                -- A completed hold is one-shot: reset immediately, even while
                -- the initiating input is still physically held. A fresh
                -- InputBegan is required before another hold can start.
                finish(activeSource,activeInput)
            end))
            progressTween:Play()
            if o.OnStart then pcall(o.OnStart,source) end
        end
        finish = function(source,input)
            if not active then return end
            if activeSource == "pointer" then
                if activeInput and activeInput.UserInputType == Enum.UserInputType.Touch and input ~= activeInput then return end
                if activeInput and activeInput.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
            elseif activeSource == "key" then
                if not keybind or input.KeyCode ~= keybind then return end
            end
            local held = math.max(0,os.clock()-startedAt)
            local wasCompleted = completed
            active = false
            activeInput = nil
            activeSource = nil
            generation = generation + 1
            if progressTween and not wasCompleted then
                pcall(function() progressTween:Cancel() end)
            end
            progressTween = nil
            tw(btn,{BackgroundColor3=btn:GetAttribute("JLHover") and C.btnHov or C.btnBg},0.1)
            tw(progress,{Size=UDim2.new(0,0,1,0)},0.12)
            if o.OnRelease then pcall(o.OnRelease,held,wasCompleted) end
        end
        if holdTime <= 0 then
            btn.Activated:Connect(function()
                if o.Needs and GUIDE.block(o,row,function() if o.Callback then pcall(o.Callback,0) end end) then return end
                if o.Callback then pcall(o.Callback,0) end
            end)
        else
            btn.InputBegan:Connect(function(input)
                local inputType = input.UserInputType
                if inputType == Enum.UserInputType.MouseButton1 or inputType == Enum.UserInputType.Touch then
                    start("pointer",input)
                end
            end)
            keep(UIS.InputEnded:Connect(function(input)
                if activeSource == "pointer" then finish("pointer",input) end
            end))
        end
        if hasKeybind then
            keep(UIS.InputBegan:Connect(function(input,gp)
                if gp or JL._listening or not keybind then return end
                if input.KeyCode == keybind then
                    if holdTime <= 0 then
                        if o.Needs and GUIDE.block(o,row,function() if o.Callback then pcall(o.Callback,0) end end) then return end
                        if o.Callback then pcall(o.Callback,0) end
                    else
                        start("key",input)
                    end
                end
            end))
            if holdTime > 0 then
                keep(UIS.InputEnded:Connect(function(input)
                    if activeSource == "key" then finish("key",input) end
                end))
            end
        end
        local ret = {
            Instance = btn,
            Get = function() return active end,
            IsHolding = function() return active end,
            GetElapsed = elapsed,
            GetKeybind = function() return keybind end,
            SetKeybind = function(_,value)
                keybind = (typeof(value) == "EnumItem" and value.EnumType == Enum.KeyCode and value) or (type(value) == "string" and Enum.KeyCode[value]) or nil
                if chip then chip.Set(keybind) end
                cfgSet(o.Flag,keybind and keybind.Name or "None")
            end,
            Press = function()
                if o.Needs and GUIDE.block(o,row,function() if o.Callback then pcall(o.Callback,holdTime) end end) then return end
                if o.Callback then pcall(o.Callback,holdTime) end
            end,
        }
        regFlag(o.Flag,ret,o.NoSave)
        local out = mergeLock(ret,row,o)
        return out
    end
    function Sec:Input(o)
        o = o or {}
        local iconW = o.Icon and ICONW or 0
        local row = newRow(o.MultiLine and 64 or 32)
        local bg = Instance.new("Frame"); bg.Size = UDim2.new(1,0,1,0); bg.BackgroundColor3 = C.input; bg.BorderSizePixel = 0; bg.Parent = row; corner(7,bg); stroke(C.border,1,bg)
        tip(bg, o.Tooltip); iconSlot(bg, o.Icon)
        local box = Instance.new("TextBox"); box.Size = UDim2.new(1,-16 - iconW,1,0); box.Position = UDim2.new(0,8 + iconW,0,0); box.BackgroundTransparency = 1
        box.PlaceholderText = o.Placeholder or (o.Name or "Input"); box.PlaceholderColor3 = C.dim; box.Text = cfgGet(o.Flag, "") or ""
        box.Font = GB; box.TextSize = 12; box.TextColor3 = C.txt; box.ClearTextOnFocus = false; box.MultiLine = o.MultiLine or false; box.TextWrapped = o.MultiLine or false
        box.TextXAlignment = Enum.TextXAlignment.Left; box.Parent = bg
        box.FocusLost:Connect(function(enter)
            if enter or o.OnChange then cfgSet(o.Flag, box.Text); if o.Callback then pcall(o.Callback, box.Text) end end
        end)
        if o.OnChange then box:GetPropertyChangedSignal("Text"):Connect(function() cfgSet(o.Flag, box.Text); if o.Callback then pcall(o.Callback, box.Text) end end) end
        local ret = {Get = function() return box.Text end, Set = function(_,v) box.Text = v end}
        regFlag(o.Flag, ret, o.NoSave)
        return mergeLock(ret, row, o)
    end
    local function getDropdownOptionIcon(optionName,o)
        local custom = o.OptionIcons and o.OptionIcons[optionName]
        if custom ~= nil then return custom, nil end
        if o.Icons == true then
            local players = game:GetService("Players")
            for _,player in ipairs(players:GetPlayers()) do
                if player.Name == tostring(optionName) or player.DisplayName == tostring(optionName) then
                    return nil, player
                end
            end
        end
        return nil, nil
    end
    local function addDropdownOptionIcon(parent,optionName,o,height)
        local custom,player = getDropdownOptionIcon(optionName,o)
        if player then
            local img = Instance.new("ImageLabel")
            img.Size = UDim2.new(0,20,0,20)
            img.Position = UDim2.new(0,7,0,math.floor((height - 20) / 2))
            img.BackgroundColor3 = C.pHdr
            img.BorderSizePixel = 0
            img.ScaleType = Enum.ScaleType.Crop
            img.Parent = parent
            corner(10,img)
            img:SetAttribute("JLNoRepaint", true)
            trackedSpawn(function()
                local ok,content = pcall(function()
                    return game:GetService("Players"):GetUserThumbnailAsync(player.UserId,Enum.ThumbnailType.HeadShot,Enum.ThumbnailSize.Size100x100)
                end)
                if ok and img.Parent then img.Image = content end
            end)
            return 24
        elseif custom ~= nil then
            local ic = mkIcon(parent,custom,20,5)
            ic.Position = UDim2.new(0,7,0,math.floor((height - 20) / 2))
            ic.Size = UDim2.new(0,20,0,20)
            if ic:IsA("TextLabel") then
                ic.TextColor3 = ac
            elseif tostring(custom):match("^%d+$") or tostring(custom):match("^rbxassetid://") then
                ic.ImageColor3 = Color3.new(1,1,1)
                ic.ScaleType = Enum.ScaleType.Fit
            else
                ic.ImageColor3 = ac
            end
            return 24
        end
        return 0
    end
    function Sec:Dropdown(o)
        o = o or {}
        local rawOptions = o.Options or {}
        local options, optionMeta, optionLabels = {}, {}, {}
        for _,entry in ipairs(rawOptions) do
            if isDividerOpt(entry) then options[#options + 1] = entry
            elseif type(entry) == "table" then
                local value = entry.Value
                if value == nil then value = entry.Name end
                if value ~= nil then options[#options + 1] = value; optionMeta[value] = entry; optionLabels[value] = tostring(entry.Name or value) end
            else options[#options + 1] = entry; optionLabels[entry] = tostring(entry) end
        end
        local multi = o.MultiSelect; local maxSel = o.MaxSelect or (multi and math.max(#options,1) or 1)
        local selected = {}
        local had = cfgHas(o.Flag)
        local saved = cfgGet(o.Flag, o.Default)
        if saved then
            if type(saved) == "table" then for _,v in ipairs(saved) do selected[v] = true end
            elseif saved ~= "" then selected[saved] = true end
        end
        local baseName = o.Name or "Dropdown"; local iconW = o.Icon and ICONW or 0; local labW = INNER - 10 - 30 - iconW
        local function labelText()
            if o.Static then return baseName end
            local picked = {}
            for _,opt in ipairs(options) do if not isDividerOpt(opt) and selected[opt] then picked[#picked + 1] = optionLabels[opt] or tostring(opt) end end
            if #picked == 0 then return baseName end
            return baseName .. ": " .. table.concat(picked, ", ")
        end
        local bgH = fitH(labelText(), 12, GB, labW, 32, 14)
        local row = newRow(bgH)
        local bg = Instance.new("TextButton"); bg.Size = UDim2.new(1,0,0,bgH); bg.BackgroundColor3 = C.btnBg; bg.Text = ""; bg.AutoButtonColor = false; bg.BorderSizePixel = 0; bg.Parent = row
        corner(7,bg); stroke(C.border,1,bg); hover(bg, C.btnBg, C.btnHov); tip(bg, o.Tooltip)
        iconSlot(bg, o.Icon)
        local lbl = newTxt({Parent=bg,Text=labelText(),Font=GB,Size=12,Wrap=true,Sz=UDim2.new(0,labW,1,0),Pos=UDim2.new(0,10 + iconW,0,0)})
        local darr = newTxt({Parent=bg,Text="▼",Font=GB,Size=9,Color=C.dim,XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(0,28,1,0),Pos=UDim2.new(1,-28,0,0)})
        local optW = INNER - 8 - 16; local heights = {}; local total = 8
        for i,optName in ipairs(options) do
            local meta = optionMeta[optName]
            local label = optionLabels[optName] or tostring(optName)
            local actionsWidth = meta and ((meta.Info and 22 or 0) + (type(meta.Settings) == "table" and #meta.Settings > 0 and 22 or 0)) or 0
            heights[i] = isDividerOpt(optName) and dividerHeight(optName) or fitH(label, 11, GB, optW - actionsWidth, 30, 12)
            total = total + heights[i] + 2
        end
        if o.Search then total = total + 28 end
        local TOTAL = math.min(total, 180); local dropOpen = false
        local container = Instance.new("ScrollingFrame"); container.Size = UDim2.new(1,0,0,0); container.Position = UDim2.new(0,0,0,bgH + 4); container.BackgroundColor3 = C.pHdr
        container.BorderSizePixel = 0; container.Visible = false; container.ClipsDescendants = true; container.ScrollBarThickness = 3; container.ScrollBarImageColor3 = C.border
        container.CanvasSize = UDim2.new(0,0,0,0); container.Parent = row; corner(7,container); stroke(C.border,1,container)
        local cStack = Instance.new("UIListLayout"); cStack.SortOrder = Enum.SortOrder.LayoutOrder; cStack.Padding = UDim.new(0,2); cStack.Parent = container; pad(4,4,4,4,container)
        cStack:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function() container.CanvasSize = UDim2.new(0,0,0,unscale(cStack.AbsoluteContentSize.Y) + 8) end)
        local optRefs = {}
        local sBox
        if o.Search then
            local sHold = Instance.new("Frame"); sHold.Size = UDim2.new(1,0,0,24); sHold.BackgroundTransparency = 1; sHold.LayoutOrder = 0; sHold.Parent = container
            sBox = Instance.new("TextBox"); sBox.Size = UDim2.new(1,0,1,0); sBox.BackgroundColor3 = C.input; sBox.BorderSizePixel = 0
            sBox.PlaceholderText = "Search..."; sBox.PlaceholderColor3 = C.dim; sBox.Font = GB; sBox.TextSize = 11; sBox.TextColor3 = C.txt
            sBox.ClearTextOnFocus = false; sBox.Text = ""; sBox.Parent = sHold; corner(5,sBox); stroke(C.border,1,sBox)
            sBox:GetPropertyChangedSignal("Text"):Connect(function()
                local q = sBox.Text:lower()
                for nm,ref in pairs(optRefs) do
                    ref.opt.Visible = (q == "") or tostring(nm):lower():find(q,1,true) ~= nil
                end
            end)
        end
        local function refreshLabel()
            local t = labelText(); lbl.Text = t
            bgH = fitH(t, 12, GB, labW, 32, 14)
            bg.Size = UDim2.new(1,0,0,bgH); container.Position = UDim2.new(0,0,0,bgH + 4)
            row.Size = UDim2.new(1,0,0,(dropOpen and (bgH + 4 + TOTAL) or bgH))
        end
        local function mark(ref,on) ref.mark.Visible = on; ref.label.TextColor3 = on and ac or C.txt end
        local rules = multi and groupRules(o) or nil
        local function masterOn()
            if not rules then return false end
            for _,m in ipairs(rules.list) do if selected[m] then return true end end
            return false
        end
        local function refreshBlocked()
            if not rules then return end
            local lock = (not rules.move) and masterOn()
            for nm,ref in pairs(optRefs) do ref.label.TextTransparency = (lock and not rules.set[nm]) and 0.6 or 0 end
        end
        local function normalize()
            if rules and rules.clear and masterOn() then
                for nm in pairs(selected) do if not rules.set[nm] then selected[nm] = nil end end
            end
        end
        normalize()
        for i,optName in ipairs(options) do
            if isDividerOpt(optName) then
                mkOptDivider(container, i, optName, heights[i])
            else
            local meta = optionMeta[optName]
            local labelText = optionLabels[optName] or tostring(optName)
            local actionCount = meta and ((meta.Info and 1 or 0) + (type(meta.Settings) == "table" and #meta.Settings > 0 and 1 or 0)) or 0
            local actionWidth = actionCount * 25
            local opt = Instance.new("Frame"); opt.Size = UDim2.new(1,0,0,heights[i]); opt.BackgroundColor3 = C.btnBg
            opt.BorderSizePixel = 0; opt.LayoutOrder = i; opt.Parent = container; corner(6,opt)
            local selectButton = Instance.new("TextButton")
            selectButton.Name = "JLDropdownOptionSelect"; selectButton.Size = UDim2.new(1,-actionWidth,1,0)
            selectButton.BackgroundTransparency = 1; selectButton.BorderSizePixel = 0
            selectButton.AutoButtonColor = false; selectButton.Text = ""; selectButton.Parent = opt
            local optIconW = addDropdownOptionIcon(selectButton,optName,o,heights[i])
            local optLbl = newTxt({Parent=selectButton,Text=labelText,Font=GB,Size=11,Wrap=true,Sz=UDim2.new(1,-16-optIconW,1,0),Pos=UDim2.new(0,10+optIconW,0,0)})
            local mk = Instance.new("Frame"); mk.Size = UDim2.new(0,3,0.6,0); mk.Position = UDim2.new(0,2,0.2,0)
            mk.BackgroundColor3 = ac; mk.BorderSizePixel = 0; mk.Parent = selectButton; corner(2,mk)
            optRefs[optName] = {opt = opt, button = selectButton, mark = mk, label = optLbl}
            mark(optRefs[optName], selected[optName] or false)
            hover(opt, C.btnBg, C.btnHov)
            if o.OptionTooltips then tip(selectButton, o.OptionTooltips[optName]) end
            if meta then
                local actionIndex = 0
                local function addOptionAction(iconName,caption,callback)
                    actionIndex = actionIndex + 1
                    local button = Instance.new("TextButton")
                    button.Name = iconName == "info" and "JLOptionInfo" or "JLOptionSettings"
                    button.Size = UDim2.new(0,22,0,22); button.Position = UDim2.new(1,-(actionIndex * 25) + 1,0.5,-11)
                    button.BackgroundColor3 = C.pHdr; button.BorderSizePixel = 0
                    button.AutoButtonColor = false; button.Text = ""; button.ZIndex = 16; button.Parent = opt
                    corner(6,button)
                    local glyph = mkIcon(button,iconName,12,17)
                    glyph.AnchorPoint = Vector2.new(0.5,0.5); glyph.Position = UDim2.new(0.5,0,0.5,0)
                    glyph.Size = UDim2.new(0,12,0,12)
                    if glyph:IsA("TextLabel") then glyph.TextColor3 = ac else glyph.ImageColor3 = ac end
                    tip(button,caption)
                    button.MouseButton1Click:Connect(callback)
                    JL._metaButtons[#JL._metaButtons + 1] = button
                    button.Visible = not JL._remoteEditActive
                end
                if type(meta.Settings) == "table" and #meta.Settings > 0 then
                    addOptionAction("settings","Item settings",function() openMetaPanel(labelText .. " · Settings",meta.Settings,true) end)
                end
                if meta.Info then
                    addOptionAction("info","Item information",function() openMetaPanel(labelText .. " · Info",meta.Info,false) end)
                end
            end
            if o.OptionLocked or o.OptionHidden or o.OptionRequires or o.OptionHiddenUntil then
                attachLockHidden(opt, {
                    Locked = o.OptionLocked and o.OptionLocked[optName],
                    Hidden = o.OptionHidden and o.OptionHidden[optName],
                    Requires = o.OptionRequires and o.OptionRequires[optName],
                    HiddenUntil = o.OptionHiddenUntil and o.OptionHiddenUntil[optName],
                    LockedMessage = o.LockedMessage, LockedTitle = o.LockedTitle,
                })
            end
            selectButton.MouseButton1Click:Connect(function()
                if multi then
                    local willSelect = not selected[optName]
                    if rules and willSelect and not rules.move and not rules.set[optName] and masterOn() then
                        JL:Notify({Title = "Locked", Desc = "Turn off " .. table.concat(rules.list, " / ") .. " first", Type = "Warn", Duration = 2.5})
                        return
                    end
                    local cnt = 0; for _ in pairs(selected) do cnt = cnt + 1 end
                    if rules and willSelect then
                        local drop = {}
                        if rules.set[optName] then
                            if rules.clear then for nm in pairs(selected) do if not rules.set[nm] then drop[#drop + 1] = nm end end end
                        elseif rules.move then
                            for _,m in ipairs(rules.list) do if selected[m] then drop[#drop + 1] = m end end
                        end
                        if cnt - #drop >= maxSel then return end
                        for _,nm in ipairs(drop) do selected[nm] = nil; if optRefs[nm] then mark(optRefs[nm], false) end end
                        selected[optName] = true; mark(optRefs[optName], true)
                    elseif selected[optName] then selected[optName] = nil; mark(optRefs[optName], false)
                    elseif cnt < maxSel then selected[optName] = true; mark(optRefs[optName], true)
                    else return end
                    refreshBlocked()
                    local sel = {}; for _,nm in ipairs(options) do if not isDividerOpt(nm) and selected[nm] then sel[#sel + 1] = nm end end
                    cfgSet(o.Flag, sel); refreshLabel(); if o.Callback then pcall(o.Callback, sel) end
                else
                    for _,ref in pairs(optRefs) do mark(ref, false) end
                    if selected[optName] then
                        selected = {}
                        cfgSet(o.Flag, nil)
                        refreshLabel()
                        if o.Callback then pcall(o.Callback, nil) end
                    else
                        selected = {}; selected[optName] = true; mark(optRefs[optName], true)
                        cfgSet(o.Flag, optName); refreshLabel()
                        if o.Callback then pcall(o.Callback, optName) end
                    end
                end
            end)
            end
        end
        refreshBlocked()
        bg.MouseButton1Click:Connect(function()
            dropOpen = not dropOpen; container.Visible = true
            tw(container,{Size = UDim2.new(1,0,0,dropOpen and TOTAL or 0)},.2)
            tw(row,{Size = UDim2.new(1,0,0,(dropOpen and (bgH + 4 + TOTAL) or bgH))},.2)
            darr.Text = dropOpen and "▲" or "▼"
            if not dropOpen then trackedDelay(.21, function() if not dropOpen then container.Visible = false end end) end
        end)
        if o.Callback and had then
            if multi then local sel = {}; for _,nm in ipairs(options) do if not isDividerOpt(nm) and selected[nm] then sel[#sel + 1] = nm end end; pcall(o.Callback, sel)
            else for k in pairs(selected) do pcall(o.Callback, k) end end
        end
        ret = {
            _searchTargetRows = searchTargetRows,
            _searchOptionRows = optRefs,
            Open = function()
                if not dropOpen then
                    dropOpen = true; container.Visible = true
                    tw(container,{Size = UDim2.new(1,0,0,TOTAL)},.2)
                    tw(row,{Size = UDim2.new(1,0,0,bgH + 4 + TOTAL)},.2)
                    darr.Text = "▲"
                end
            end,
            Get = function() return selected end,
            Set = function(_,v)
                selected = {}
                if type(v) == "table" then for _,x in ipairs(v) do selected[x] = true end elseif v then selected[v] = true end
                normalize()
                for nm,ref in pairs(optRefs) do mark(ref, selected[nm] or false) end
                refreshBlocked()
                refreshLabel()
            end,
            GetDynamicState = function()
                return {Open = dropOpen, Search = sBox and sBox.Text or nil, CanvasPosition = container.CanvasPosition}
            end,
            RestoreDynamicState = function(_,state)
                if type(state) ~= "table" then return end
                if sBox and state.Search ~= nil then sBox.Text = state.Search end
                if state.Open then
                    dropOpen = true
                    container.Visible = true
                    container.Size = UDim2.new(1,0,0,TOTAL)
                    row.Size = UDim2.new(1,0,0,bgH + 4 + TOTAL)
                    darr.Text = "▲"
                end
                if state.CanvasPosition then
                    trackedDefer(function()
                        if container.Parent then container.CanvasPosition = state.CanvasPosition end
                    end)
                end
            end,
        }
        regFlag(o.Flag, ret, o.NoSave)
        local control = mergeLock(ret, row, o)
        addMetaButtons(row,o)
        return control
    end
    function Sec:TextSlider(o)
        o = o or {}
        local steps
        if o.Options then
            steps = {}
            for i,l in ipairs(o.Options) do steps[i] = {label = tostring(l), value = l} end
        else
            steps = buildSteps(o)
        end
        if #steps == 0 then steps = {{label = "-", value = 0}} end
        local n = #steps
        local had = cfgHas(o.Flag)
        local function idxOf(v)
            if v == nil then return nil end
            for i,s in ipairs(steps) do if s.value == v or s.label == tostring(v) then return i end end
        end
        local init = idxOf(cfgGet(o.Flag, o.Default)) or idxOf(o.Default) or 1
        local name = o.Name or "Level"; local iconW = o.Icon and ICONW or 0
        local widest = 0
        for _,s in ipairs(steps) do widest = math.max(widest, TextService:GetTextSize(s.label, 11, GB, Vector2.new(300,20)).X) end
        local chipW = math.clamp(math.ceil(widest) + 20, 58, 130)
        local topH = fitH(name, 12, GB, INNER - 14 - chipW - iconW, 18, 2)
        local ticks = n > 1 and n <= 12 and o.Ticks ~= false
        local row = newRow(topH + 24 + (ticks and 8 or 0))
        tip(row, o.Tooltip); iconAtLabel(row, o.Icon, topH)
        local eL = edgeIcon(row, o.IconLeft, true, topH + 5)
        local eR = edgeIcon(row, o.IconRight, false, topH + 5)
        newTxt({Parent=row,Text=name,Font=GB,Size=12,Wrap=true,Sz=UDim2.new(1,-chipW - 10 - iconW,0,topH),Pos=UDim2.new(0,4 + iconW,0,0)})
        local chip = Instance.new("TextLabel"); chip.Size = UDim2.new(0,chipW,0,18); chip.Position = UDim2.new(1,-chipW,0,math.floor((topH - 18) / 2)); chip.BackgroundColor3 = C.pHdr; chip.BorderSizePixel = 0
        chip.Font = GB; chip.TextSize = 11; chip.TextColor3 = ac; chip.Text = steps[init].label; chip.Parent = row; corner(5,chip)
        local cur = init
        local bar = mkSliderBar(row, UDim2.new(0,6 + eL,0,topH + 9), UDim2.new(1,-12 - eL - eR,0,6), ac, 1, n, 1, init, function(v)
            cur = v; chip.Text = steps[v].label; cfgSet(o.Flag, steps[v].value)
            if o.Callback then pcall(o.Callback, steps[v].value, v, steps[v].label) end
        end)
        if ticks then
            local holder = Instance.new("Frame"); holder.Size = UDim2.new(1,-12 - eL - eR,0,4); holder.Position = UDim2.new(0,6 + eL,0,topH + 22); holder.BackgroundTransparency = 1; holder.Parent = row
            for i = 1,n do
                local t = Instance.new("Frame"); t.Size = UDim2.new(0,2,1,0); t.Position = UDim2.new((i - 1) / (n - 1),-1,0,0); t.BackgroundColor3 = C.border; t.BackgroundTransparency = 0.35; t.BorderSizePixel = 0; t.Parent = holder
            end
        end
        if o.Callback and had then pcall(o.Callback, steps[init].value, init, steps[init].label) end
        local ret = {
            Get = function() return steps[cur].value, cur, steps[cur].label end,
            Set = function(_,v)
                local i = idxOf(v) or (type(v) == "number" and math.clamp(math.floor(v), 1, n)) or cur
                bar.Set(i, true); cur = i; chip.Text = steps[i].label; cfgSet(o.Flag, steps[i].value)
            end,
        }
        regFlag(o.Flag, ret, o.NoSave)
        return mergeLock(ret, row, o)
    end
    Sec.NumberTextSlider = Sec.TextSlider
    function Sec:ColorPicker(o)
        o = o or {}
        local had = cfgHas(o.Flag)
        local cur = cfgGet(o.Flag, o.Default or Color3.fromRGB(255,255,255))
        if type(cur) == "table" then cur = Color3.fromRGB(cur[1] or 255, cur[2] or 255, cur[3] or 255) end
        if o.Flag then JL.Flags[o.Flag] = cur end
        local name = o.Name or "Color"; local iconW = o.Icon and ICONW or 0; local labW = INNER - 10 - 52 - iconW
        local row = newRow(fitH(name, 12, GB, labW, 32, 14))
        local bg = Instance.new("TextButton"); bg.Size = UDim2.new(1,0,1,0); bg.BackgroundColor3 = C.btnBg; bg.Text = ""; bg.AutoButtonColor = false; bg.BorderSizePixel = 0; bg.Parent = row
        corner(7,bg); stroke(C.border,1,bg); hover(bg, C.btnBg, C.btnHov); tip(bg, o.Tooltip)
        iconSlot(bg, o.Icon)
        newTxt({Parent=bg,Text=name,Font=GB,Size=12,Wrap=true,Sz=UDim2.new(0,labW,1,0),Pos=UDim2.new(0,10 + iconW,0,0)})
        local sw = Instance.new("Frame"); sw.Size = UDim2.new(0,34,0,18); sw.Position = UDim2.new(1,-44,0.5,-9); sw.BackgroundColor3 = cur; sw.BorderSizePixel = 0; sw.Parent = bg; corner(5,sw); stroke(C.border,1,sw)
        sw:SetAttribute("JLNoRepaint", true)
        bg.MouseButton1Click:Connect(function()
            openColorPicker(parentSg, cur, function(col)
                cur = col; sw.BackgroundColor3 = col
                cfgSet(o.Flag, col, {math.round(col.R * 255), math.round(col.G * 255), math.round(col.B * 255)})
                if o.Callback then pcall(o.Callback, col) end
            end)
        end)
        if o.Callback and had then pcall(o.Callback, cur) end
        local ret = {Get = function() return cur end, Set = function(_,v) cur = v; sw.BackgroundColor3 = v end}
        regFlag(o.Flag, ret, o.NoSave)
        return mergeLock(ret, row, o)
    end
    function Sec:Keybind(o)
        o = o or {}
        local defName = (typeof(o.Default) == "EnumItem" and o.Default.Name) or (o.Default and tostring(o.Default)) or "None"
        local nm = cfgGet(o.Flag, defName)
        local name = o.Name or "Keybind"; local iconW = o.Icon and ICONW or 0; local labW = INNER - 10 - 96 - iconW
        local row = newRow(fitH(name, 12, GB, labW, 32, 14))
        local bg = Instance.new("Frame"); bg.Size = UDim2.new(1,0,1,0); bg.BackgroundColor3 = C.btnBg; bg.BorderSizePixel = 0; bg.Parent = row; corner(7,bg); stroke(C.border,1,bg)
        tip(bg, o.Tooltip); iconSlot(bg, o.Icon)
        newTxt({Parent=bg,Text=name,Font=GB,Size=12,Wrap=true,Sz=UDim2.new(0,labW,1,0),Pos=UDim2.new(0,10 + iconW,0,0)})
        local kw, pw = {}, {}
        local chip = mkKeyChip(bg, UDim2.new(1,-94,0.5,-11), nm, function(k)
            cfgSet(o.Flag, k and k.Name or "None"); if o.Callback then pcall(o.Callback, k) end
            for _,w in ipairs(kw) do pcall(w, k) end
        end)
        keep(UIS.InputBegan:Connect(function(i,gp)
            if gp or JL._listening then return end
            local k = chip.Get()
            if k and i.KeyCode == k then
                if o.OnPress then pcall(o.OnPress) end
                for _,w in ipairs(pw) do pcall(w) end
            end
        end))
        local ret = {
            Get = function() return chip.Get() end,
            Set = function(_,k) chip.Set(k); cfgSet(o.Flag, k and k.Name or "None"); for _,w in ipairs(kw) do pcall(w, k) end end,
            Press = function() if o.OnPress then pcall(o.OnPress) end; for _,w in ipairs(pw) do pcall(w) end end,
            Watch = function(_,fn) kw[#kw + 1] = fn end, OnPulse = function(_,fn) pw[#pw + 1] = fn end,
        }
        regFlag(o.Flag, ret, o.NoSave)
        local out = mergeLock(ret, row, o)
        if o.Remote then JL._remoteAttach("Keybind", o, out) end
        return out
    end
    function Sec:Segmented(o)
        o = o or {}
        local opts2 = o.Options or {}; local had = cfgHas(o.Flag)
        local cur = cfgGet(o.Flag, o.Default or opts2[1])
        local nameH = o.Name and fitH(o.Name, 12, GB, INNER - 8, 16, 2) or 0
        local yOff = (nameH > 0) and (nameH + 4) or 0
        local row = newRow(yOff + 28)
        tip(row, o.Tooltip)
        if o.Name then newTxt({Parent=row,Text=o.Name,Font=GB,Size=12,Wrap=true,Sz=UDim2.new(1,-8,0,nameH),Pos=UDim2.new(0,4,0,0)}) end
        local seg = mkSegmented(row, UDim2.new(0,0,0,yOff), UDim2.new(1,0,0,28), opts2, cur, ac, function(v)
            cfgSet(o.Flag, v); if o.Callback then pcall(o.Callback, v) end
        end)
        if o.Callback and had then pcall(o.Callback, cur) end
        local ret = {Get = seg.Get, Set = function(_,v) seg.Set(v, true); cfgSet(o.Flag, v) end}
        regFlag(o.Flag, ret, o.NoSave)
        return mergeLock(ret, row, o)
    end
    function Sec:Group(o)
        o = o or {}
        local wA, wB = compactWidth(o.A), compactWidth(o.B)
        local gap = (o.A and o.B) and 14 or 0
        local totalW = wA + wB + gap
        local startX = math.max(10, INNER - totalW - 10)
        local labW = math.max(30, startX - 14)
        local name = o.Name or ""
        local h = math.max(36, fitH(name, 12, GB, labW, 0, 14))
        local row = newRow(h)
        tip(row, o.Tooltip)
        newTxt({Parent=row,Text=name,Font=GB,Size=12,Wrap=true,Sz=UDim2.new(0,labW,1,0),Pos=UDim2.new(0,10,0,0)})
        local ctrls = {}
        local x = startX
        if o.A then ctrls.A = mkCompactControl(row, x, wA, o.A, ac, regFlag, parentSg, cfgGet, cfgSet, cfgHas); x = x + wA + gap end
        if o.B then ctrls.B = mkCompactControl(row, x, wB, o.B, ac, regFlag, parentSg, cfgGet, cfgSet, cfgHas) end
        return mergeLock(ctrls, row, o)
    end
    function Sec:Text(o)
        o = o or {}
        local sz = o.Size or 15
        local fnt = (o.Bold == false) and GM or GB
        local iconW = o.Icon and (ICONW + 4) or 0
        local h0 = fitH(o.Text or "", sz, fnt, INNER - 8 - iconW, 16, 6)
        local row = newRow(math.max(h0, iconW > 0 and 20 or 0))
        tip(row, o.Tooltip)
        if o.Icon then local ic = mkIcon(row,o.Icon,16,5); ic.Position = UDim2.new(0,4,0,1); ic.Size = UDim2.new(0,16,0,16); if ic:IsA("TextLabel") then ic.TextColor3 = o.Color or ac else ic.ImageColor3 = o.Color or ac end end
        local l = newTxt({Parent=row,Text=o.Text or "",Size=sz,Color=o.Color or C.txt,Wrap=true,XAlign=o.Align or Enum.TextXAlignment.Left,Sz=UDim2.new(1,-8 - iconW,1,0),Pos=UDim2.new(0,4 + iconW,0,0)})
        l.Font = fnt
        if o.RichText then l.RichText = true end
        return mergeLock({Set = function(_,t) l.Text = t; row.Size = UDim2.new(1,0,0,fitH(t, sz, fnt, INNER - 8 - iconW, 16, 6)) end}, row, o)
    end
    function Sec:Screen(o)
        o = o or {}
        local h = o.Height or 120
        local yOff = 0
        local row
        if o.Name then
            row = newRow(h + 22)
            newTxt({Parent=row,Text=o.Name,Font=GB,Size=12,Sz=UDim2.new(1,-8,0,18),Pos=UDim2.new(0,4,0,0)})
            yOff = 22
        else
            row = newRow(h)
        end
        local box = Instance.new("Frame"); box.Size = UDim2.new(1,0,0,h); box.Position = UDim2.new(0,0,0,yOff); box.BackgroundColor3 = C.pHdr; box.BorderSizePixel = 0; box.ClipsDescendants = true; box.Parent = row
        corner(8,box); stroke(C.border,1,box); tip(box, o.Tooltip)
        local img = Instance.new("ImageLabel"); img.Size = UDim2.new(1,-12,1,-12); img.Position = UDim2.new(0,6,0,6); img.BackgroundTransparency = 1
        img.ScaleType = o.ScaleType or Enum.ScaleType.Fit; img.Parent = box
        img:SetAttribute("JLNoRepaint", true)
        local status = newTxt({Parent=box,Text="",Font=GM,Size=11,Color=C.dim,XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(1,0,1,0)})
        local function setId(id)
            local s = tostring(id)
            img.Image = s:match("^%d+$") and ("rbxassetid://" .. s) or s
        end
        local function setPlayer(plr)
            status.Text = "loading..."
            trackedSpawn(function()
                local userId = (typeof(plr) == "Instance") and plr.UserId or tonumber(plr)
                if not userId then status.Text = "invalid player"; return end
                local ok,content = pcall(function()
                    return game:GetService("Players"):GetUserThumbnailAsync(userId, Enum.ThumbnailType.HeadShot, o.ThumbSize or Enum.ThumbnailSize.Size180x180)
                end)
                if ok then img.Image = content; status.Text = "" else status.Text = "failed to load" end
            end)
        end
        if o.Player then setPlayer(o.Player) elseif o.Image then setId(o.Image) end
        return mergeLock({SetImage = function(_,id) setId(id) end, SetPlayer = function(_,plr) setPlayer(plr) end}, row, o)
    end
    function Sec:Label(o)
        o = o or {}
        local iconW = o.Icon and (ICONW + 2) or 0
        local h0 = fitH(o.Text or "", 11, G, INNER - 8 - iconW, 18, 4)
        local row = newRow(h0)
        tip(row, o.Tooltip)
        if o.Icon then local ic = mkIcon(row,o.Icon,13,5); ic.Position = UDim2.new(0,4,0,2); ic.Size = UDim2.new(0,13,0,13); if ic:IsA("TextLabel") then ic.TextColor3 = C.dim else ic.ImageColor3 = C.dim end end
        local l = newTxt({Parent=row,Text=o.Text or "",Size=11,Color=o.Color or C.dim,Wrap=true,Sz=UDim2.new(1,-8 - iconW,1,0),Pos=UDim2.new(0,4 + iconW,0,0)})
        if o.RichText then l.RichText = true end
        return mergeLock({Set = function(_,t) l.Text = t; row.Size = UDim2.new(1,0,0,fitH(t, 11, G, INNER - 8 - iconW, 18, 4)) end}, row, o)
    end
    function Sec:Divider(o)
        local row = newRow(16)
        local line = Instance.new("Frame"); line.Size = UDim2.new(1,0,0,1); line.Position = UDim2.new(0,0,0.5,0); line.BackgroundColor3 = C.divLine; line.BorderSizePixel = 0; line.Parent = row
        if o and o.Label then
            local LW = math.min(#o.Label * 7 + 14, INNER)
            local bg = Instance.new("Frame"); bg.Size = UDim2.new(0,LW,0,14); bg.Position = UDim2.new(0.5,-LW/2,0.5,-7); bg.BackgroundColor3 = C.panel; bg.BorderSizePixel = 0; bg.Parent = row
            newTxt({Parent=bg,Text=o.Label,Font=GB,Size=9,Color=C.dim,XAlign=Enum.TextXAlignment.Center})
        end
    end
    -- ===== Preview UI: открытие из кнопки / тогла / дропдауна =====
    local function pvResolve(o)
        local pv = (o and o.Preview) or JL._preview
        if type(pv) == "table" and rawget(pv, "IsStub") then return nil end
        return pv
    end
    local function pvMissing()
        JL:Notify({Title = "Preview UI", Desc = "Create it first: local Preview = JL:Preview({...})", Type = "Warn", Duration = 3})
    end
    local function pvCopy(o) local t = {}; for k,v in pairs(o or {}) do t[k] = v end; return t end
    function Sec:PreviewButton(o)
        o = o or {}; local o2 = pvCopy(o); local cb = o.Callback
        o2.Name = o.Name or "Open Preview"
        o2.Callback = function()
            local pv = pvResolve(o)
            if pv then pv:Open(o.Target) else pvMissing() end
            if cb then pcall(cb, pv) end
        end
        return self:Button(o2)
    end
    function Sec:PreviewToggle(o)
        o = o or {}; local o2 = pvCopy(o); local cb = o.Callback
        o2.Name = o.Name or "Preview Window"
        o2.Callback = function(v)
            local pv = pvResolve(o)
            if not pv then pvMissing(); return end
            if v then pv:Open(o.Target) else pv:Close() end
            if cb then pcall(cb, v) end
        end
        local ctrl = self:Toggle(o2)
        local pv0 = pvResolve(o)
        if pv0 and pv0.OnClosed then
            pv0:OnClosed(function() if ctrl and ctrl.Set then pcall(function() ctrl:Set(false) end) end end)
        end
        return ctrl
    end
    function Sec:PreviewDropdown(o)
        o = o or {}; local o2 = pvCopy(o); local cb = o.Callback
        o2.Name = o.Name or "Open Preview tab"
        o2.Options = function()
            local p = pvResolve(o)
            local names = {}
            if p then
                for _,t in ipairs(p:GetTabs()) do names[#names + 1] = t.Name end
            end
            return names
        end
        o2.Static = true; o2.MultiSelect = nil
        o2.Callback = function(sel)
            local p = pvResolve(o)
            if not p then pvMissing(); return end
            if sel and sel ~= "" then p:Open(sel) end
            if cb then pcall(cb, sel) end
        end
        return self:Dropdown(o2)
    end
    function Sec:Custom(height,setupFn)
        iOrd = iOrd + 1
        local f = Instance.new("Frame"); f.Size = UDim2.new(1,0,0,height); f.BackgroundTransparency = 1; f.LayoutOrder = iOrd; f.ClipsDescendants = true; f.Parent = content
        if setupFn then setupFn(f) end
        return f
    end
    for _,kind in ipairs({"Toggle","Slider","Button","Input","Dropdown","TextSlider","Segmented","Keybind","ColorPicker","Group","Screen"}) do
        local orig = Sec[kind]
        if orig then
            Sec[kind] = function(self,o)
                local from = #JL._newRows
                local ret = orig(self,o)
                local own = type(o) == "table" and o.Background or nil
                local rows = JL._newRows
                for i = from + 1, #rows do
                    BG.register(kind, BG.face(rows[i]), 7, own, true)
                    if type(o) == "table" and (kind == "Toggle" or kind == "Slider" or kind == "Button" or kind == "Input") then addMetaButtons(rows[i],o) end
                end
                if from == 0 then JL._newRows = {} end
                return ret
            end
        end
    end
    -- ===== Dynamic Dropdown options =====
    -- Options and Values accept tables or provider functions.
    -- AutoUpdate polls the providers; Refresh() remains available for manual updates.
    local function copyDropdownOptions(src)
        local out = {}
        for k,v in pairs(src or {}) do out[k] = v end
        return out
    end
    local function cloneDropdownData(value,seen)
        if type(value) ~= "table" then return value end
        seen = seen or {}
        if seen[value] then return seen[value] end
        local out = {}
        seen[value] = out
        for k,v in pairs(value) do
            out[cloneDropdownData(k,seen)] = cloneDropdownData(v,seen)
        end
        return out
    end
    local function sameDropdownData(a,b,seen)
        if a == b then return true end
        if type(a) ~= type(b) then return false end
        if type(a) ~= "table" then return false end
        seen = seen or {}
        if seen[a] == b then return true end
        seen[a] = b
        for k,v in pairs(a) do
            if not sameDropdownData(v,b[k],seen) then return false end
        end
        for k in pairs(b) do
            if a[k] == nil then return false end
        end
        return true
    end
    local function resolveDropdownOptions(source,fallback)
        if type(source) == "function" then
            local ok,result = pcall(source)
            if ok and type(result) == "table" then return result end
            return fallback or {}
        end
        if type(source) == "table" then return source end
        return {}
    end
    do
        local create = Sec.Dropdown
        Sec.Dropdown = function(self,o)
            o = o or {}
            local optionsSource = o.Options
            local lastOptions = cloneDropdownData(resolveDropdownOptions(optionsSource,{}))
            local buildOpts = copyDropdownOptions(o)
            buildOpts.Options = lastOptions
            local stable = create(self,buildOpts)
            if type(stable) ~= "table" then return stable end
            local refreshing = false
            local overrideOptions
            local refreshFn
            local function refresh()
                if refreshing then return false end
                local oldRow = stable.Row
                if not oldRow or not oldRow.Parent then return false end
                local oldWrapper = oldRow.Parent.Name == "JLMetaRow" and oldRow.Parent or nil
                local oldRoot = oldWrapper or oldRow
                refreshing = true
                local nextOptions = cloneDropdownData(resolveDropdownOptions(overrideOptions or optionsSource,lastOptions))
                if sameDropdownData(lastOptions,nextOptions) then
                    refreshing = false
                    return true
                end
                local previous
                if stable.Get then
                    local ok,value = pcall(stable.Get)
                    if ok then previous = value end
                end
                local uiState
                if stable.GetDynamicState then
                    local ok,value = pcall(stable.GetDynamicState,stable)
                    if ok then uiState = value end
                end
                local nextOpts = copyDropdownOptions(o)
                nextOpts.Options = nextOptions
                nextOpts._DynamicState = uiState
                nextOpts.Callback = nil
                local oldLayout = oldRoot.LayoutOrder
                local oldLocked = stable.IsLocked and stable.IsLocked() or false
                local oldHidden = stable.IsHidden and stable.IsHidden() or false
                local ok,newControl = pcall(create,self,nextOpts)
                if not ok or type(newControl) ~= "table" then
                    refreshing = false
                    return false
                end
                local selectedList = {}
                if type(previous) == "table" then
                    for _,item in ipairs(nextOptions) do
                        if not isDividerOpt(item) then
                            local value = type(item) == "table" and (item.Value or item.Name) or item
                            if value ~= nil and previous[value] then selectedList[#selectedList + 1] = value end
                        end
                    end
                elseif previous ~= nil then
                    for _,item in ipairs(nextOptions) do
                        if not isDividerOpt(item) then
                            local value = type(item) == "table" and (item.Value or item.Name) or item
                            if value == previous then selectedList[1] = value; break end
                        end
                    end
                end
                if not o.MultiSelect and #selectedList > 1 then
                    selectedList = {selectedList[1]}
                end
                if newControl.Set then
                    pcall(newControl.Set,newControl,o.MultiSelect and selectedList or selectedList[1])
                end
                if o.Flag then
                    cfgSet(o.Flag,o.MultiSelect and selectedList or selectedList[1])
                end
                if uiState and newControl.RestoreDynamicState then
                    pcall(newControl.RestoreDynamicState,newControl,uiState)
                end
                if newControl.Row then
                    local newWrapper = newControl.Row.Parent and newControl.Row.Parent.Name == "JLMetaRow" and newControl.Row.Parent or nil
                    (newWrapper or newControl.Row).LayoutOrder = oldLayout
                end
                if oldLocked and newControl.SetLocked then pcall(newControl.SetLocked,newControl,true) end
                if oldHidden and newControl.SetHidden then pcall(newControl.SetHidden,newControl,true) end
                if oldWrapper then oldWrapper:Destroy() else oldRow:Destroy() end
                for i = #(JL._metaButtons or {}), 1, -1 do
                    local button = JL._metaButtons[i]
                    if not button or not button.Parent then table.remove(JL._metaButtons, i) end
                end
                for k in pairs(stable) do stable[k] = nil end
                for k,v in pairs(newControl) do stable[k] = v end
                lastOptions = nextOptions
                stable.Refresh = refreshFn
                stable.SetOptions = function(_,list)
                    if type(list) ~= "table" then return false end
                    overrideOptions = list
                    return refreshFn()
                end
                if o.Flag then JL._registry[o.Flag] = stable end
                refreshing = false
                return true
            end
            refreshFn = refresh
            stable.Refresh = refreshFn
            stable.SetOptions = function(_,list)
                if type(list) ~= "table" then return false end
                overrideOptions = list
                return refreshFn()
            end
            local interval
            if o.AutoUpdate == true then
                interval = tonumber(o.Interval) or 5
            elseif o.RefreshInterval ~= nil then
                interval = tonumber(o.RefreshInterval)
            end
            if interval and interval > 0 then
                trackedSpawn(function()
                    while stable.Row and stable.Row.Parent do
                        task.wait(math.max(interval,0.1))
                        if stable.Row and stable.Row.Parent then refreshFn() end
                    end
                end)
            end
            return stable
        end
    end
    local searchMethods = {
        Toggle = true, ToggleGroup = true, Slider = true, Button = true, Input = true,
        Dropdown = true, TextSlider = true, NumberTextSlider = true, ColorPicker = true,
        Keybind = true, Hold = true, Segmented = true, Group = true, Text = true, Screen = true,
        Label = true, PreviewButton = true, PreviewToggle = true, PreviewDropdown = true,
    }
    for methodName in pairs(searchMethods) do
        local original = Sec[methodName]
        if type(original) == "function" then
            Sec[methodName] = function(self, o, ...)
                local result = original(self, o, ...)
                if type(result) == "table" and result.Row and type(o) == "table" and JL._searchRegister then
                    JL._searchRegister({Name = o.Name or methodName, Kind = methodName, Row = result.Row, Control = result})
                    if methodName == "Dropdown" and type(o.Options) == "table" then
                        for _, optionName in ipairs(o.Options) do
                            if not isDividerOpt(optionName) then
                                local optionKey = type(optionName) == "table" and (optionName.Value or optionName.Name) or optionName
                                JL._searchRegister({
                                    Name = tostring(optionKey), Kind = "Option",
                                    ParentName = o.Name or methodName, Row = result.Row, Control = result,
                                    TargetResolver = function()
                                        local refs = result._searchOptionRows
                                        local ref = refs and refs[optionKey]
                                        return ref and ref.opt or nil
                                    end,
                                })
                            end
                        end
                    end
                end
                return result
            end
        end
    end
    return Sec
end
local function makeSectionDivider(parentFrame, options, layoutOrder, width)
    options = options or {}
    if type(options) == "string" then options = {Title = options} end
    local title = tostring(options.Title or options.Name or "")
    local alignment = tostring(options.Alignment or options.Align or "Left"):lower()
    if alignment ~= "center" and alignment ~= "right" then alignment = "left" end
    local accent = options.LineColor or nxAc()
    local textSize = tonumber(options.TextSize) or 12
    local height = math.max(28, tonumber(options.Height) or 32)
    local availableW = math.max(80, tonumber(width) or 300)

    local wrap = Instance.new("Frame")
    wrap.Name = "JLSectionDivider"
    wrap.Size = UDim2.new(1, 0, 0, height)
    wrap.BackgroundTransparency = 1
    wrap.BorderSizePixel = 0
    wrap.LayoutOrder = layoutOrder or 1
    wrap.Parent = parentFrame

    local lineY = math.floor((height - 1) / 2)
    local lineColor = C.dim
    local function makeLine(name, x, w)
        if w <= 2 then return end
        local line = Instance.new("Frame")
        line.Name = name
        line.Position = UDim2.new(0, x, 0, lineY)
        line.Size = UDim2.new(0, w, 0, 1)
        line.BackgroundColor3 = lineColor
        line.BackgroundTransparency = 0.08
        line.BorderSizePixel = 0
        line.Parent = wrap
    end

    if title == "" then
        makeLine("Track", 0, availableW)
        return wrap
    end

    local maxTextW = math.max(36, availableW - 42)
    local bounds = TextService:GetTextSize(title, textSize, Enum.Font.GothamBold, Vector2.new(maxTextW, height))
    local labelW = math.min(maxTextW, math.max(20, bounds.X + 2))
    local dotSize, gap, lineGap = 5, 9, 12
    local groupW = dotSize + gap + labelW
    local groupX
    if alignment == "center" then
        groupX = math.floor((availableW - groupW) / 2)
    elseif alignment == "right" then
        groupX = availableW - groupW
    else
        groupX = 0
    end
    groupX = math.max(0, groupX)

    local dot = Instance.new("Frame")
    dot.Name = "AccentDot"
    dot.Size = UDim2.new(0, dotSize, 0, dotSize)
    dot.Position = UDim2.new(0, groupX, 0, math.floor((height - dotSize) / 2))
    dot.BackgroundColor3 = accent
    dot.BorderSizePixel = 0
    dot.Parent = wrap
    corner(1, dot)

    local label = Instance.new("TextLabel")
    label.Name = "Title"
    label.Position = UDim2.new(0, groupX + dotSize + gap, 0, 0)
    label.Size = UDim2.new(0, labelW, 1, 0)
    label.BackgroundTransparency = 1
    label.BorderSizePixel = 0
    label.Text = title
    label.Font = Enum.Font.GothamBold
    label.TextSize = textSize
    label.TextColor3 = options.Color or C.txt
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextYAlignment = Enum.TextYAlignment.Center
    label.TextTruncate = Enum.TextTruncate.AtEnd
    label.Parent = wrap

    if alignment == "center" then
        local leftW = groupX - lineGap
        local rightX = groupX + groupW + lineGap
        makeLine("LeftTrack", 0, leftW)
        makeLine("RightTrack", rightX, availableW - rightX)
    elseif alignment == "right" then
        makeLine("Track", 0, math.max(0, groupX - lineGap))
    else
        local rightX = groupW + lineGap
        makeLine("Track", rightX, availableW - rightX)
    end
    return wrap
end
local function makeSection(parentFrame,title,parentSg,layoutOrder,colW,so,uiScale,attachTip,config)
    so = so or {}
    local ac = resolveColor(so.Color) or nxAc()
    if so.Color ~= nil and not resolveColor(so.Color) then
        warn("[JustLib] Unknown section color: " .. tostring(so.Color) .. "; using automatic accent")
    end
    local iconW = so.Icon and 22 or 0
    local INNER = colW - 16
    local HH = math.max(34, fitH(title, 13, GB, colW - 54 - iconW, 0, 0) + 16)
    local function unscale(px)
        local s = (uiScale and uiScale.Scale) or 1
        if not s or s <= 0 then s = 1 end
        return px / s
    end
    local panel = Instance.new("Frame"); panel.Size = UDim2.new(1,0,0,HH); panel.BackgroundColor3 = C.panel; panel.BorderSizePixel = 0
    panel:SetAttribute("JLSearchSection", tostring(title or "Section"))
    panel.LayoutOrder = layoutOrder or 1; panel.ClipsDescendants = true; panel.Parent = parentFrame
    corner(10,panel); stroke(C.border,1,panel)
    BG.register("Section", panel, 10, so.Background)
    local hdr = Instance.new("Frame"); hdr.Size = UDim2.new(1,0,0,HH); hdr.BackgroundColor3 = C.pHdr; hdr.BorderSizePixel = 0; hdr.Parent = panel; corner(10,hdr)
    local hfix = Instance.new("Frame"); hfix.Size = UDim2.new(1,-20,0.5,0); hfix.Position = UDim2.new(0,10,0.5,0); hfix.BackgroundColor3 = C.pHdr; hfix.BorderSizePixel = 0; hfix.Parent = hdr
    local pill = Instance.new("Frame"); pill.Size = UDim2.new(0,3,0,14); pill.Position = UDim2.new(0,10,0.5,-7); pill.BackgroundColor3 = ac; pill.BorderSizePixel = 0; pill.ZIndex = 3; pill.Parent = hdr; corner(2,pill)
    if so.Icon then local ic = mkIcon(hdr, so.Icon, 15, 3); ic.Position = UDim2.new(0,22,0.5,-7); ic.Size = UDim2.new(0,15,0,15); if ic:IsA("TextLabel") then ic.TextColor3 = ac else ic.ImageColor3 = ac end end
    newTxt({Parent=hdr,Text=title,Font=GB,Size=13,Wrap=true,Sz=UDim2.new(1,-54 - iconW,1,0),Pos=UDim2.new(0,22 + iconW,0,0),Z=3})
    local arrow = newTxt({Parent=hdr,Text="▼",Font=GB,Size=9,Color=C.dim,XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(0,30,1,0),Pos=UDim2.new(1,-30,0,0),Z=3})
    local secBtn = Instance.new("TextButton"); secBtn.Size = UDim2.new(1,0,1,0); secBtn.BackgroundTransparency = 1; secBtn.Text = ""; secBtn.ZIndex = 4; secBtn.Parent = hdr
    if attachTip and so.Tooltip then attachTip(hdr, so.Tooltip) end
    local hline = Instance.new("Frame"); hline.Size = UDim2.new(1,0,0,1); hline.Position = UDim2.new(0,0,0,HH); hline.BackgroundColor3 = ac; hline.BackgroundTransparency = 0.55; hline.BorderSizePixel = 0; hline.Parent = panel
    local content = Instance.new("Frame"); content.Size = UDim2.new(1,0,0,0); content.Position = UDim2.new(0,0,0,HH + 1); content.BackgroundTransparency = 1; content.ClipsDescendants = true; content.Parent = panel
    local list = Instance.new("UIListLayout"); list.FillDirection = Enum.FillDirection.Vertical; list.Padding = UDim.new(0,6); list.SortOrder = Enum.SortOrder.LayoutOrder; list.Parent = content
    pad(8,8,8,8,content)
    local collapsed = so.Collapsed or false; local storedH = 0; local animating = false
    local function fullH() return HH + 1 + storedH end
    local function updatePanel()
        local ch = list.AbsoluteContentSize.Y
        storedH = (ch > 0) and (unscale(ch) + 16) or 0
        content.Size = UDim2.new(1,0,0,storedH)
        hfix.Size = (storedH > 0) and UDim2.new(1,0,0.5,0) or UDim2.new(1,-20,0.5,0)
        hfix.Position = (storedH > 0) and UDim2.new(0,0,0.5,0) or UDim2.new(0,10,0.5,0)
        hline.Visible = not collapsed and storedH > 0
        if not collapsed and not animating then panel.Size = UDim2.new(1,0,0,fullH()) end
    end
    list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updatePanel)
    local function setCollapsed(c)
        collapsed = c; animating = true
        hfix.Visible = not c; hline.Visible = not c and storedH > 0
        tw(arrow,{Rotation = c and 180 or 0},.2)
        if c then
            tw(panel,{Size = UDim2.new(1,0,0,HH)},.18)
            trackedDelay(.2, function() animating = false; if collapsed then content.Visible = false end end)
        else
            content.Visible = true; tw(panel,{Size = UDim2.new(1,0,0,fullH())},.18)
            trackedDelay(.2, function() animating = false; updatePanel() end)
        end
    end
    secBtn.MouseButton1Click:Connect(function() setCollapsed(not collapsed) end)
    if collapsed then content.Visible = false; arrow.Rotation = 180; hfix.Visible = false; hline.Visible = false end
    local Sec = attachWidgets(content, INNER, ac, uiScale, parentSg, attachTip, config)
    Sec.Panel = panel
    function Sec:SetCollapsed(c) if c ~= collapsed then setCollapsed(c) end end
    JL._secPanels[panel] = Sec
    function Sec:ToggleCollapsed() setCollapsed(not collapsed); return collapsed end
    function Sec:IsCollapsed() return collapsed end
    local secLock = attachLockHidden(panel, so)
    Sec.SetLocked = secLock.SetLocked; Sec.SetHidden = secLock.SetHidden
    Sec.IsLocked = secLock.IsLocked; Sec.IsHidden = secLock.IsHidden
    Sec.ToggleLocked = secLock.ToggleLocked; Sec.ToggleHidden = secLock.ToggleHidden
    return Sec
end
local function makeMultiSection(parentFrame,sopts,parentSg,layoutOrder,colW,uiScale,attachTip,config)
    sopts = sopts or {}
    local ac = resolveColor(sopts.Color) or nxAc()
    if sopts.Color ~= nil and not resolveColor(sopts.Color) then
        warn("[JustLib] Unknown MultiSection color: " .. tostring(sopts.Color) .. "; using automatic accent")
    end
    local INNER = colW - 16
    local pages = sopts.Pages or {"Page 1","Page 2"}
    if #pages > 9 then -- максимум 9 страниц
        warn("[JustLib] MultiSection supports up to 9 pages; extra pages were ignored")
        local cut = {}; for i = 1,9 do cut[i] = pages[i] end; pages = cut
    end
    local iconW = sopts.Icon and 22 or 0
    local titleH = sopts.Title and 20 or 0
    -- Layout: "Auto" (до 3 страниц - одна полоса, больше - строки), "Segmented", "Scroll" (лента) или "Rows" (строки по Columns штук)
    local mode = tostring(sopts.Layout or "Auto")
    if mode == "Auto" then mode = (#pages <= 3) and "Segmented" or "Rows" end
    if mode ~= "Scroll" and mode ~= "Rows" then mode = "Segmented" end
    local cols = math.clamp(math.floor(tonumber(sopts.Columns) or 3), 2, 5)
    local swH = 28
    if mode == "Rows" then local rowsN = math.ceil(#pages / cols); swH = rowsN * 26 + (rowsN - 1) * 4 + 4 end
    local HH = 12 + swH + titleH
    local function unscale(px)
        local s = (uiScale and uiScale.Scale) or 1
        if not s or s <= 0 then s = 1 end
        return px / s
    end
    local panel = Instance.new("Frame"); panel.Size = UDim2.new(1,0,0,HH); panel.BackgroundColor3 = C.panel; panel.BorderSizePixel = 0
    panel:SetAttribute("JLSearchSection", tostring(sopts.Title or "MultiSection"))
    panel.LayoutOrder = layoutOrder or 1; panel.ClipsDescendants = true; panel.Parent = parentFrame
    corner(10,panel); stroke(C.border,1,panel)
    BG.register("Section", panel, 10)
    local hdr = Instance.new("Frame"); hdr.Size = UDim2.new(1,0,0,HH); hdr.BackgroundColor3 = C.pHdr; hdr.BorderSizePixel = 0; hdr.Parent = panel; corner(10,hdr)
    local hfix = Instance.new("Frame"); hfix.Size = UDim2.new(1,-20,0.5,0); hfix.Position = UDim2.new(0,10,0.5,0); hfix.BackgroundColor3 = C.pHdr; hfix.BorderSizePixel = 0; hfix.Parent = hdr
    if sopts.Title then newTxt({Parent=hdr,Text=sopts.Title,Font=GB,Size=12,Color=C.dim,XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(1,-16,0,16),Pos=UDim2.new(0,8,0,3),Z=3}) end
    if sopts.Icon then local ic = mkIcon(hdr, sopts.Icon, 16, 3); ic.Position = UDim2.new(0,8,0,titleH + 12); ic.Size = UDim2.new(0,16,0,16); if ic:IsA("TextLabel") then ic.TextColor3 = ac else ic.ImageColor3 = ac end end
    if attachTip and sopts.Tooltip then attachTip(hdr, sopts.Tooltip) end
    local hline = Instance.new("Frame"); hline.Size = UDim2.new(1,0,0,1); hline.Position = UDim2.new(0,0,0,HH); hline.BackgroundColor3 = ac; hline.BackgroundTransparency = 0.55; hline.BorderSizePixel = 0; hline.Parent = panel
    local activePage = pages[1]
    local contents = {}; local storedH = {}
    local sharedH = 0 -- высота блока общих элементов (Shared = true): он всегда сверху, на любой странице
    local function contentY() return HH + 1 + sharedH + ((sharedH > 0) and 1 or 0) end
    local function repaint()
        panel.Size = UDim2.new(1,0,0, contentY() + (storedH[activePage] or 0))
        for nm,c in pairs(contents) do c.Visible = (nm == activePage); c.Position = UDim2.new(0,0,0,contentY()) end
    end
    local switcher = mkPageTabs(hdr, UDim2.new(0,8 + iconW,0,6 + titleH), UDim2.new(1,-16 - iconW,0,swH), pages, activePage, ac, function(v)
        activePage = v; repaint()
    end, mode, cols, unscale)
    local sharedHost = Instance.new("Frame"); sharedHost.Size = UDim2.new(1,0,0,0); sharedHost.Position = UDim2.new(0,0,0,HH + 1)
    sharedHost:SetAttribute("JLSearchPage", "Shared")
    sharedHost.BackgroundTransparency = 1; sharedHost.BorderSizePixel = 0; sharedHost.ClipsDescendants = true; sharedHost.Parent = panel
    local sharedList = Instance.new("UIListLayout"); sharedList.Padding = UDim.new(0,6); sharedList.SortOrder = Enum.SortOrder.LayoutOrder; sharedList.Parent = sharedHost
    pad(8,8,8,8,sharedHost)
    local sharedLine = Instance.new("Frame"); sharedLine.Size = UDim2.new(1,-16,0,1); sharedLine.BackgroundColor3 = C.divLine; sharedLine.BorderSizePixel = 0
    sharedLine.Visible = false; sharedLine.Parent = panel
    sharedList:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        local ch = sharedList.AbsoluteContentSize.Y
        sharedH = (ch > 0) and (unscale(ch) + 16) or 0
        sharedHost.Size = UDim2.new(1,0,0,sharedH)
        sharedLine.Visible = sharedH > 0; sharedLine.Position = UDim2.new(0,8,0,HH + 1 + sharedH)
        repaint()
    end)
    local sharedSec = attachWidgets(sharedHost, INNER, ac, uiScale, parentSg, attachTip, config)
    -- любой элемент страницы с Shared = true (или Pinned = true) создаётся в общем блоке сверху
    local function redirect(sec)
        for k,fn in pairs(sec) do
            if type(fn) == "function" and type(k) == "string" and k:match("^%u") and type(sharedSec[k]) == "function" then
                sec[k] = function(self, o, ...)
                    if type(o) == "table" and (o.Shared or o.Pinned) then return sharedSec[k](sharedSec, o, ...) end
                    return fn(self, o, ...)
                end
            end
        end
    end
    local pageSecs = {}
    for _,name in ipairs(pages) do
        local content = Instance.new("Frame"); content.Size = UDim2.new(1,0,0,0); content.Position = UDim2.new(0,0,0,contentY())
        content:SetAttribute("JLSearchPage", tostring(name))
        content.BackgroundTransparency = 1; content.ClipsDescendants = true; content.Visible = (name == activePage); content.Parent = panel
        local list = Instance.new("UIListLayout"); list.Padding = UDim.new(0,6); list.SortOrder = Enum.SortOrder.LayoutOrder; list.Parent = content
        pad(8,8,8,8,content)
        storedH[name] = 0
        list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
            local ch = list.AbsoluteContentSize.Y
            storedH[name] = (ch > 0) and (unscale(ch) + 16) or 0
            content.Size = UDim2.new(1,0,0,storedH[name])
            if name == activePage then repaint() end
        end)
        contents[name] = content
        pageSecs[name] = attachWidgets(content, INNER, ac, uiScale, parentSg, attachTip, config)
        redirect(pageSecs[name])
    end
    local MS = {Panel = panel}
    function MS:Page(name) return pageSecs[name] end
    function MS:Shared() return sharedSec end -- общий блок напрямую: MS:Shared():Toggle({...})
    function MS:SetPage(name) if contents[name] and name ~= activePage then activePage = name; switcher.Set(name, true); repaint() end end
    function MS:GetPage() return activePage end
    for pageName,pageFrame in pairs(contents) do
        JL._searchPageTargets[pageFrame] = function()
            if activePage == pageName then return false end
            MS:SetPage(pageName)
            return true
        end
    end
    local msLock = attachLockHidden(panel, sopts)
    MS.SetLocked = msLock.SetLocked; MS.SetHidden = msLock.SetHidden
    MS.IsLocked = msLock.IsLocked; MS.IsHidden = msLock.IsHidden
    MS.ToggleLocked = msLock.ToggleLocked; MS.ToggleHidden = msLock.ToggleHidden
    return MS
end
-- ===== Preview UI loader =====
JL.PreviewSource = "https://raw.githubusercontent.com/JustUser-ALT/JustXLibrary/main/PreviewUI.lua"
-- Если файл не нашёлся или сломан, показываем, ЧТО именно пришло (строка с ошибкой, размер, начало файла)
local function previewDiag(body, err)
    local info = ""
    local ln = tonumber(tostring(err):match(":(%d+):"))
    if ln then
        local i = 0
        for line in (body .. "\n"):gmatch("([^\n]*)\n") do
            i = i + 1
            if i == ln then info = " | line " .. ln .. ": " .. line:sub(1, 70); break end
        end
    end
    return tostring(err) .. info .. " | " .. #body .. " bytes, starts with: " .. body:sub(1, 40):gsub("%s+", " ")
end
local function loadPreviewModule(src)
    if type(src) == "table" then return src end
    if type(src) == "function" then local ok,m = pcall(src); if ok then return m end return nil, tostring(m) end
    local body, how
    if type(src) == "string" then
        if src:match("^https?://") then
            how = "url"
            local ok,r = pcall(function() return game:HttpGet(src) end)
            if ok then body = r else return nil, "download failed (" .. tostring(r) .. "). Check JL.PreviewSource: " .. src end
        elseif readfile then
            how = "file"
            local ok,r = pcall(readfile, src); if ok then body = r else return nil, "file not found: " .. src end
        end
    end
    if not body or body == "" then return nil, "empty source: " .. tostring(src) end
    body = body:gsub("^\239\187\191", "")
    local head = body:sub(1, 200):lower()
    if body:sub(1, 1) == "<" or head:match("^404") or head:match("not found") then
        return nil, "the server returned a web page / 404 instead of PreviewUI.lua. Check JL.PreviewSource: " .. tostring(src)
    end
    local fn,err = loadstring(body)
    if not fn then return nil, previewDiag(body, err) end
    local ok,mod = pcall(fn)
    if not ok or type(mod) ~= "table" then return nil, tostring(mod) end
    return mod
end
-- Заглушка: если Preview не загрузился, остальной скрипт продолжает работать (вызовы просто ничего не делают)
local function previewStub()
    local function ghost()
        local t = {}
        setmetatable(t, {__index = function() return ghost() end, __call = function() return ghost() end})
        return t
    end
    local stub = ghost()
    rawset(stub, "IsStub", true); rawset(stub, "alive", false)
    return stub
end
function JL:Preview(popts)
    popts = popts or {}
    if JL._preview and JL._preview.alive then return JL._preview end
    local mod,err = loadPreviewModule(popts.Source or JL.PreviewSource)
    if not mod or not mod.new then
        warn("[JustLib] Could not load PreviewUI: " .. tostring(err))
        JL:Notify({Title = "Preview UI", Desc = "Could not load PreviewUI: " .. tostring(err), Type = "Error", Duration = 9})
        return previewStub()
    end
    local ok,obj = pcall(mod.new, JL._bridge, popts)
    if not ok then
        warn("[JustLib] PreviewUI init failed: " .. tostring(obj))
        JL:Notify({Title = "Preview UI", Desc = "Init failed: " .. tostring(obj), Type = "Error", Duration = 9})
        return previewStub()
    end
    JL._preview = obj
    return obj
end
function JL:GetPreview() return JL._preview end
local function hubGuiName(hubId, remote)
    return scopedGuiName(remote and "Remote" or "Main", hubId)
end
local function removeOrphanedHubGuis(hubId)
    -- Only clean roots belonging to this identity; never remove another hub's UI.
    local prefix = "JL_" .. safeFileName(hubId) .. "_"
    local names = {
        [hubGuiName(hubId, false)] = true,
        [hubGuiName(hubId, true)] = true
    }
    if hubId == "JustLib" then
        names.JustLib = true
        names.JLRemote = true
    end
    local containers = {}
    local okCore, core = pcall(function() return game:GetService("CoreGui") end)
    if okCore and core then containers[#containers + 1] = core end
    if PG then containers[#containers + 1] = PG end
    for _, container in ipairs(containers) do
        pcall(function()
            for _, child in ipairs(container:GetChildren()) do
                if child:IsA("ScreenGui") and (names[child.Name] or child.Name:sub(1, #prefix) == prefix) then
                    child:Destroy()
                end
            end
        end)
    end
end
local refreshWorkspaceTabs
local function showWorkspaceCloseDialog()
    refreshWorkspaceTabs()
    local gui = _workspace.HubTabsGui
    if not gui or not gui.Parent then return false end
    local activeId = _workspace.ActiveHubId
    local activeEntry = activeId and _workspace.Hubs[activeId]
    if not activeEntry or not activeEntry.alive then return false end
    local old = _workspace.CloseDialogFrame
    if old then pcall(function() old:Destroy() end) end

    local overlay = Instance.new("Frame")
    overlay.Name = "CloseHubDialog"
    overlay.Size = UDim2.new(1, 0, 1, 0)
    overlay.BackgroundColor3 = Color3.new(0, 0, 0)
    overlay.BackgroundTransparency = 0.42
    overlay.BorderSizePixel = 0
    overlay.ZIndex = 20
    overlay.Parent = gui
    _workspace.CloseDialogFrame = overlay

    local panel = Instance.new("Frame")
    panel.AnchorPoint = Vector2.new(0.5, 0.5)
    panel.Position = UDim2.new(0.5, 0, 0.5, 0)
    panel.Size = UDim2.new(0, 300, 0, 166)
    panel.BackgroundColor3 = Color3.fromRGB(34, 36, 43)
    panel.BorderSizePixel = 0
    panel.ZIndex = 21
    panel.Parent = overlay
    local panelCorner = Instance.new("UICorner")
    panelCorner.CornerRadius = UDim.new(0, 12)
    panelCorner.Parent = panel
    local panelStroke = Instance.new("UIStroke")
    panelStroke.Color = Color3.fromRGB(75, 80, 94)
    panelStroke.Parent = panel

    local heading = Instance.new("TextLabel")
    heading.BackgroundTransparency = 1
    heading.Position = UDim2.new(0, 14, 0, 13)
    heading.Size = UDim2.new(1, -28, 0, 24)
    heading.Font = Enum.Font.GothamBold
    heading.Text = "Close Library"
    heading.TextSize = 16
    heading.TextColor3 = Color3.fromRGB(245, 246, 250)
    heading.TextXAlignment = Enum.TextXAlignment.Left
    heading.ZIndex = 22
    heading.Parent = panel

    local description = Instance.new("TextLabel")
    description.BackgroundTransparency = 1
    description.Position = UDim2.new(0, 14, 0, 42)
    description.Size = UDim2.new(1, -28, 0, 38)
    description.Font = Enum.Font.Gotham
    description.Text = "Choose what you want to close."
    description.TextSize = 12
    description.TextColor3 = Color3.fromRGB(170, 175, 187)
    description.TextWrapped = true
    description.TextXAlignment = Enum.TextXAlignment.Left
    description.ZIndex = 22
    description.Parent = panel

    local function makeChoice(name, textValue, x, width, color, callback)
        local button = Instance.new("TextButton")
        button.Name = name
        button.Position = UDim2.new(0, x, 1, -48)
        button.Size = UDim2.new(0, width, 0, 34)
        button.BackgroundColor3 = color
        button.BorderSizePixel = 0
        button.Text = textValue
        button.Font = Enum.Font.GothamSemibold
        button.TextSize = 11
        button.TextColor3 = Color3.fromRGB(245, 246, 250)
        button.ZIndex = 22
        button.Parent = panel
        local buttonCorner = Instance.new("UICorner")
        buttonCorner.CornerRadius = UDim.new(0, 8)
        buttonCorner.Parent = button
        button.MouseButton1Click:Connect(function()
            if _workspace.CloseDialogFrame == overlay then
                _workspace.CloseDialogFrame = nil
            end
            overlay:Destroy()
            callback()
        end)
    end

    makeChoice("CloseCurrent", "This Hub", 12, 84, Color3.fromRGB(62, 105, 174), function()
        if activeEntry.alive and type(activeEntry.destroy) == "function" then
            pcall(activeEntry.destroy)
        end
        refreshWorkspaceTabs()
    end)
    makeChoice("CloseAll", "All Hubs", 108, 84, Color3.fromRGB(165, 62, 70), function()
        local snapshot = {}
        for _, item in pairs(_workspace.Hubs) do
            if item and item.alive then snapshot[#snapshot + 1] = item end
        end
        for _, item in ipairs(snapshot) do
            if item.alive and type(item.destroy) == "function" then pcall(item.destroy) end
        end
        refreshWorkspaceTabs()
    end)
    makeChoice("Cancel", "Cancel", 204, 84, Color3.fromRGB(58, 61, 70), function() end)
    return true
end

refreshWorkspaceTabs = function()
    local entries = {}
    for id, entry in pairs(_workspace.Hubs) do
        if entry and entry.alive then
            entries[#entries + 1] = {Id = id, Entry = entry}
        end
    end
    table.sort(entries, function(a, b)
        return tostring(a.Entry.Title or a.Id):lower() < tostring(b.Entry.Title or b.Id):lower()
    end)

    local gui = _workspace.HubTabsGui
    if #entries < 1 then
        if gui then pcall(function() gui:Destroy() end) end
        _workspace.HubTabsGui = nil
        _workspace.HubTabsFrame = nil
        _workspace.CloseDialogFrame = nil
        return
    end

    local existingBar = _workspace.HubTabsFrame
    if gui and gui.Parent and (not existingBar or not existingBar.Parent) then
        pcall(function() gui:Destroy() end)
        gui = nil
        _workspace.HubTabsGui = nil
        _workspace.HubTabsFrame = nil
    end

    if not gui or not gui.Parent then
        gui = Instance.new("ScreenGui")
        gui.Name = "JL_WorkspaceTabs"
        gui.ResetOnSpawn = false
        gui.IgnoreGuiInset = true
        gui.DisplayOrder = 10000
        gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
        local okCore, core = pcall(function() return game:GetService("CoreGui") end)
        if okCore and core then
            local okParent = pcall(function() gui.Parent = core end)
            if not okParent or not gui.Parent then gui.Parent = PG end
        else
            gui.Parent = PG
        end

        local bar = Instance.new("Frame")
        bar.Name = "HubTabs"
        bar.AnchorPoint = Vector2.new(0.5, 1)
        bar.Position = UDim2.new(0.5, 0, 0, -7)
        bar.Size = UDim2.new(0, 300, 0, 32)
        bar.BackgroundColor3 = Color3.fromRGB(24, 26, 32)
        bar.BackgroundTransparency = 0.08
        bar.BorderSizePixel = 0
        bar.ClipsDescendants = true
        bar.ZIndex = 90
        bar.Parent = gui
        local barCorner = Instance.new("UICorner")
        barCorner.CornerRadius = UDim.new(0, 9)
        barCorner.Parent = bar
        local barStroke = Instance.new("UIStroke")
        barStroke.Color = Color3.fromRGB(78, 86, 105)
        barStroke.Transparency = 0.32
        barStroke.Thickness = 1
        barStroke.Parent = bar

        local scroll = Instance.new("ScrollingFrame")
        scroll.Name = "HubList"
        scroll.Position = UDim2.new(0, 5, 0, 4)
        scroll.Size = UDim2.new(1, -10, 1, -8)
        scroll.BackgroundTransparency = 1
        scroll.BorderSizePixel = 0
        scroll.ScrollBarThickness = 2
        scroll.ScrollBarImageColor3 = Color3.fromRGB(105, 137, 190)
        scroll.ScrollingDirection = Enum.ScrollingDirection.X
        scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
        scroll.AutomaticCanvasSize = Enum.AutomaticSize.X
        scroll.ElasticBehavior = Enum.ElasticBehavior.WhenScrollable
        scroll.ZIndex = 91
        scroll.Parent = bar
        local layout = Instance.new("UIListLayout")
        layout.FillDirection = Enum.FillDirection.Horizontal
        layout.SortOrder = Enum.SortOrder.LayoutOrder
        layout.Padding = UDim.new(0, 4)
        layout.Parent = scroll
        local listPadding = Instance.new("UIPadding")
        listPadding.PaddingLeft = UDim.new(0, 1)
        listPadding.PaddingRight = UDim.new(0, 1)
        listPadding.Parent = scroll

        _workspace.HubTabsGui = gui
        _workspace.HubTabsFrame = bar
    end

    local bar = _workspace.HubTabsFrame
    if not bar or not bar.Parent then return end
    local activeEntry = _workspace.ActiveHubId and _workspace.Hubs[_workspace.ActiveHubId]
    local activeWindow = activeEntry and activeEntry.win
    local activeOpen = activeEntry and type(activeEntry.isOpen) == "function" and activeEntry.isOpen() == true
    if activeWindow and activeWindow.Parent then
        bar.Parent = activeWindow
        local windowWidth = activeWindow.Size.X.Offset
        bar.Size = UDim2.new(0, math.clamp(windowWidth - 24, 210, 340), 0, 32)
        bar.Position = UDim2.new(0.5, 0, 0, -7)
    else
        bar.Parent = gui
    end
    bar.Visible = #entries >= 2 and activeWindow ~= nil and activeOpen
    local scroll = bar:FindFirstChild("HubList")
    if not scroll then return end
    for _, child in ipairs(scroll:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end

    for index, item in ipairs(entries) do
        local entry = item.Entry
        local active = item.Id == _workspace.ActiveHubId
        local title = tostring(entry.Title or item.Id)
        local button = Instance.new("TextButton")
        button.Name = "Hub_" .. tostring(index)
        button.LayoutOrder = index
        button.Size = UDim2.new(0, math.clamp(#title * 6 + 24, 82, 142), 1, -1)
        button.BackgroundColor3 = active and Color3.fromRGB(48, 67, 101) or Color3.fromRGB(35, 38, 46)
        button.BackgroundTransparency = active and 0 or 0.18
        button.BorderSizePixel = 0
        button.Text = title
        button.Font = Enum.Font.GothamSemibold
        button.TextSize = 11
        button.TextColor3 = active and Color3.fromRGB(225, 236, 255) or Color3.fromRGB(180, 185, 198)
        button.TextTruncate = Enum.TextTruncate.AtEnd
        button.ZIndex = 92
        button.Parent = scroll
        local buttonCorner = Instance.new("UICorner")
        buttonCorner.CornerRadius = UDim.new(0, 7)
        buttonCorner.Parent = button
        if active then
            local activeStroke = Instance.new("UIStroke")
            activeStroke.Color = Color3.fromRGB(104, 151, 224)
            activeStroke.Transparency = 0.35
            activeStroke.Thickness = 1
            activeStroke.Parent = button
        end
        button.MouseButton1Click:Connect(function()
            if _workspace.ActiveHubId == item.Id then return end
            if _workspace.Hubs[item.Id] and _workspace.Hubs[item.Id].alive then
                _workspace.SetActiveHub(item.Id, true)
                refreshWorkspaceTabs()
            end
        end)
    end
end
function JL:Window(opts)
    opts = opts or {}
    if opts.LoadIcons ~= nil then
        warn("[JustLib] Window option 'LoadIcons' is unsupported and ignored; icon loading is always enabled")
    end
    local hubConfig = Config.Fork()
    local _cfgData = hubConfig.Data
    local _memData = hubConfig.MemoryData
    local _globalSettingsData = hubConfig.GlobalSettingsData
    local _presetSettingsOverrides = hubConfig.PresetSettingsOverrides
    local cfgLoad = function(name) return hubConfig.Load(name) end
    local cfgSave = function() return hubConfig.Save() end
    local cfgHas = function(flag) return hubConfig.Has(flag) end
    local cfgSet = function(flag, value, store) return hubConfig.Set(flag, value, store) end
    local cfgGet = function(flag, default) return hubConfig.Get(flag, default) end
    local cfgFlush = function() return hubConfig.Flush() end
    local hubId = resolveHubIdentity(opts)
    local hubTitle = tostring(opts.Title or hubId)
    Workspace.SetCurrentHubId(hubId)
    local hubEntry
    _disposed = false
    JL._perfEnabled = opts.DebugPerformance == true
    local hubStartTick = tick()
    local windowBuildStarted = os.clock()
    local iconLoadStarted = os.clock()
    if not JL._iconPack then
        JL._iconPackURL = opts.IconPackURL
        JL._preferredIconProvider = tostring(opts.IconProvider or "lucide")
        local iconProvider = tostring(opts.IconProvider or "lucide")
        local iconThread = trackedSpawn(function()
            local ok, result = pcall(function()
                return self:LoadIconPack(opts.IconPackURL, iconProvider)
            end)
            if not ok then
                warn("[JustLib Icons] Loader crashed: " .. tostring(result))
            end
            if JL._perfEnabled then
                warn("[JustLib Perf] Icon pack: " .. string.format("%.3f s", os.clock() - iconLoadStarted) .. " (loaded=" .. tostring(ok and result == true) .. ")")
            end
        end)
        if not iconThread then
            warn("[JustLib Icons] Startup: trackedSpawn returned nil")
        end
    end
    -- Resolve reloads by HubId. Different hubs coexist only while Multi-Hub Tabs is enabled.
    local sameHub = _workspace.Hubs[hubId]
    if sameHub and sameHub.alive then
        local reload = restartPrompt(
            "Tab Already Running",
            "Looks like \"" .. hubTitle .. "\" is already running. Are you sure you want to reload it?",
            "Reload Tab"
        )
        if not reload then return nil end
        if type(sameHub.destroy) == "function" then
            local ok, err = pcall(sameHub.destroy)
            if not ok then warn("[JustLib] Previous hub cleanup failed: " .. tostring(err)) end
        end
    elseif _workspace.MultiHubTabsEnabled == false then
        local previousHubs = {}
        local previousTitle = "another hub"
        for _, entry in pairs(_workspace.Hubs) do
            if entry and entry.alive and type(entry.destroy) == "function" then
                previousHubs[#previousHubs + 1] = entry
                if previousTitle == "another hub" then
                    previousTitle = tostring(entry.Title or entry.HubId or previousTitle)
                end
            end
        end
        if #previousHubs > 0 then
            local replace = restartPrompt(
                "Hub Already Running",
                "Since the \"Multi-Hub Tabs\" toggle is disabled, \"" .. previousTitle .. "\" will be overwritten by \"" .. hubTitle .. "\".",
                "Replace Hub"
            )
            if not replace then return nil end
            for _, entry in ipairs(previousHubs) do
                pcall(entry.destroy)
            end
        end
    end
    -- Remove leftover UI roots if an older build stopped partway through cleanup.
    -- This also prevents orphaned Remote panels from stacking after Restart Hub.
    removeOrphanedHubGuis(hubId)
    if opts.Config then cfgLoad(opts.Config) else loadGlobalSettings() end
    JL._activeCfgSet = cfgSet
    if type(opts.Backgrounds) == "table" then for k,v in pairs(opts.Backgrounds) do JL._bgs[k] = v end end
    if opts.Background ~= nil then JL._bgs.Window = opts.Background end
    do
        local savedTheme = tostring(cfgGet("_theme", JL._userTheme or "Midnight"))
        local th = JL._themes[savedTheme]
        if th then
            for k,v in pairs(th) do if k ~= "accents" then C[k] = v end end
            if th.accents then for i,v in ipairs(th.accents) do ACCENTS[i] = v end end
            JL._currentTheme = savedTheme; JL._userTheme = savedTheme
        end
    end
    local configKey = safeFileName(opts.Config or "JustLib")
    local profFolder = opts.ConfigFolder or ("JustX/Presets/" .. configKey)
    local legacyProfFolder = tostring(opts.Config or "JustLib") .. "_Presets"
    local legacyProfilesChecked = false
    local function fsReady() return writefile and readfile and listfiles and isfile and delfile end
    local function ensureProfFolder()
        ensureFolder(profFolder)
        if legacyProfilesChecked then return end
        legacyProfilesChecked = true
        if not (listfiles and readfile and writefile) then return end
        local ok, files = pcall(listfiles, legacyProfFolder)
        if not ok or type(files) ~= "table" then return end
        for _, oldPath in ipairs(files) do
            local nm = tostring(oldPath):match("([^\\/]+)%.json$")
            if nm then
                local target = profFolder .. "/" .. safeFileName(nm) .. ".json"
                local exists = false
                if isfile then local existsOk, result = pcall(isfile, target); exists = existsOk and result == true end
                if not exists then
                    local readOk, raw = pcall(readfile, oldPath)
                    if readOk and type(raw) == "string" and raw ~= "" then pcall(writefile, target, raw) end
                end
            end
        end
    end
    local function listProfiles()
        local out = {}
        if not fsReady() then return out end
        ensureProfFolder()
        local ok,files = pcall(listfiles, profFolder)
        if not ok or type(files) ~= "table" then return out end
        for _,p in ipairs(files) do
            local nm = tostring(p):match("([^\\/]+)%.json$")
            if nm then out[#out + 1] = nm end
        end
        table.sort(out)
        return out
    end
    local function snapshotFlags()
        local out = {}
        for flag,val in pairs(_cfgData) do
            if not tostring(flag):match("^_") and not tostring(flag):match("^addon%.") and not JL._noSave[flag] then out[flag] = val end
        end
        for flag,val in pairs(_memData) do
            if not tostring(flag):match("^_") and not tostring(flag):match("^addon%.") and not JL._noSave[flag] then out[flag] = val end
        end
        if cfgGet("_preset_save_settings", false) then
            for flag,val in pairs(_cfgData) do if isLibrarySetting(flag) then out[flag] = val end end
            for flag,val in pairs(_memData) do if isLibrarySetting(flag) then out[flag] = val end end
            if _workspace.GlobalSettingsEnabled then
                for flag,val in pairs(_globalSettingsData) do if isLibrarySetting(flag) then out[flag] = val end end
            end
            for flag,val in pairs(_presetSettingsOverrides) do if isLibrarySetting(flag) then out[flag] = val end end
        end
        return out
    end
    local function saveProfile(name)
        if not fsReady() then return false end
        ensureProfFolder()
        local fileName = safeFileName(name)
        local ok = pcall(writefile, profFolder .. "/" .. fileName .. ".json", HTTP:JSONEncode(snapshotFlags()))
        return ok
    end
    local function loadProfile(name)
        if not fsReady() then return false end
        ensureProfFolder()
        local path = profFolder .. "/" .. safeFileName(name) .. ".json"
        local ok,raw = pcall(readfile, path)
        if not ok or not raw or raw == "" then return false end
        local ok2,data = pcall(HTTP.JSONDecode, HTTP, raw)
        if not ok2 or type(data) ~= "table" then return false end
        hubConfig.ClearPresetSettingsOverrides()
        hubConfig.SetApplyingPreset(true)
        for flag,val in pairs(data) do
            if isLibrarySetting(flag) and flag == "_theme" then
                pcall(function() JL:SetTheme(val) end)
            else
                local ctrl = JL._registry[flag]
                if ctrl and ctrl.Set then
                    pcall(function() ctrl:Set(val) end)
                else
                    pcall(function() cfgSet(flag, val) end)
                end
            end
        end
        hubConfig.SetApplyingPreset(false)
        if JL._notifyReposition then pcall(JL._notifyReposition) end
        if JL._remoteRefresh then pcall(JL._remoteRefresh) end
        if JL._remoteRestorePos then pcall(JL._remoteRestorePos) end
        return true
    end
    local function deleteProfile(name)
        if not fsReady() then return false end
        ensureProfFolder()
        local path = profFolder .. "/" .. safeFileName(name) .. ".json"
        if isfile(path) then return (pcall(delfile, path)) end
        return false
    end
    local sg = registerHubGui(Instance.new("ScreenGui"), "Main"); sg.ResetOnSpawn = false; sg.IgnoreGuiInset = true
    sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; sg.DisplayOrder = 999
    local ok = pcall(function() sg.Parent = game:GetService("CoreGui") end); if not ok then sg.Parent = PG end
    local _dead = false
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(1280,720)
    local labelsOn = cfgGet("_sidebar_labels", opts.SidebarLabels == true)
    local SBW, GAP, PADIN, COLGAP = (labelsOn and 64 or 42), 10, 8, 8
    local sectionsMode = tostring(cfgGet("_sections_per_page", "Auto"))
    if sectionsMode ~= "2" and sectionsMode ~= "3" and sectionsMode ~= "4" then sectionsMode = "Auto" end
    local VIS = sectionsMode == "Auto"
        and (vp.X - SBW - GAP - 30 >= (150 * 4 + COLGAP * 3 + PADIN * 2 + 8) and 4 or 2)
        or tonumber(sectionsMode)
    local CWW = VIS >= 3
        and math.max(340, vp.X - SBW - GAP - 30)
        or math.clamp(math.max(opts.Width or 640,
            VIS * 150 + (VIS - 1) * COLGAP + PADIN * 2 + 8),
            340, math.max(340, vp.X - SBW - GAP - 30))
    local WH  = math.clamp(opts.Height or 420, 240, math.max(240, vp.Y - 30))
    local WW  = SBW + GAP + CWW
    local IW  = CWW - 2 * PADIN
    local usable = IW - 8
    local colW = math.floor((usable - (VIS - 1) * COLGAP) / VIS)
    local listW = usable
    local animOn    = cfgGet("_anim", true)
    local userScale = (tonumber(cfgGet("_uiscale", 100)) or 100) / 100
    local blurPct   = tonumber(cfgGet("_blur", 0)) or 0
    local backdropV = tonumber(cfgGet("_backdrop", 65)) or 65
    local hotkey    = keyFromName(cfgGet("_hotkey", opts.Hotkey and opts.Hotkey.Name or "RightShift"))
    local showFps   = cfgGet("_showfps", true)
    local function measureTextW(text,size,font,maxW)
        local ok,b = pcall(function() return TextService:GetTextSize(tostring(text), size, font, Vector2.new(maxW, 30)) end)
        return ok and b.X or (#tostring(text) * (size * 0.6))
    end
    local badgeTitle = opts.Title or "JustLib"
    local badgeOffX = opts.Icon and 32 or 10
    local badgeTitleW = math.clamp(math.ceil(measureTextW(badgeTitle, 12, GB, 260)) + 10, 30, 220)
    local badgeFpsW = 46
    local badgeW = badgeOffX + badgeTitleW + 10 + 1 + 10 + badgeFpsW + 12
    local BPOS = {
        top    = UDim2.new(0.5,-badgeW / 2,0,14),
        center = UDim2.new(0.5,-badgeW / 2,0.5,-15),
        bottom = UDim2.new(0.5,-badgeW / 2,1,-44),
    }
    local badge2 = Instance.new("Frame"); badge2.Size = UDim2.new(0,badgeW,0,30); badge2.Position = _workspace.BadgePosition or BPOS[tostring(cfgGet("_badgepos","Top")):lower()] or BPOS.top
    badge2.BackgroundColor3 = C.badge; badge2.BorderSizePixel = 0; badge2.ZIndex = 60; badge2.Parent = sg; corner(8,badge2); stroke(C.border,1,badge2)
    BG.register("Badge", badge2, 8)
    JL._activeBadge = badge2
    if opts.Icon then local ic = mkIcon(badge2,opts.Icon,18,61); ic.Position = UDim2.new(0,8,0.5,-9) end
    local badgeTitleL = newTxt({Parent=badge2,Text=badgeTitle,Font=GB,Size=12,Sz=UDim2.new(0,badgeTitleW,1,0),Pos=UDim2.new(0,badgeOffX,0,0),Z=61})
    badgeTitleL.TextTruncate = Enum.TextTruncate.None
    local divF = Instance.new("Frame"); divF.Size = UDim2.new(0,1,0,16); divF.Position = UDim2.new(0,badgeOffX + badgeTitleW + 10,0.5,-8); divF.BackgroundColor3 = C.border; divF.BorderSizePixel = 0; divF.ZIndex = 61; divF.Parent = badge2
    local fpsL = newTxt({Parent=badge2,Text="60 FPS",Font=GB,Size=12,Color=C.fpsGrn,XAlign=Enum.TextXAlignment.Right,Sz=UDim2.new(0,badgeFpsW,1,0),Pos=UDim2.new(0,badgeOffX + badgeTitleW + 20,0,0),Z=61})
    fpsL.Visible = showFps
    -- подгоняем ширину бейджа под реальный размер текста (TextService в некоторых клиентах занижает ширину)
    do
        local t0 = os.clock()
        local function fitBadge()
            local need = math.ceil(badgeTitleL.TextBounds.X) + 10
            if need <= badgeTitleW or need > 320 then return end
            badgeTitleW = need
            badgeW = badgeOffX + badgeTitleW + 10 + 1 + 10 + badgeFpsW + 12
            BPOS.top = UDim2.new(0.5,-badgeW / 2,0,14); BPOS.center = UDim2.new(0.5,-badgeW / 2,0.5,-15); BPOS.bottom = UDim2.new(0.5,-badgeW / 2,1,-44)
            badge2.Size = UDim2.new(0,badgeW,0,30)
            badgeTitleL.Size = UDim2.new(0,badgeTitleW,1,0)
            divF.Position = UDim2.new(0,badgeOffX + badgeTitleW + 10,0.5,-8)
            fpsL.Position = UDim2.new(0,badgeOffX + badgeTitleW + 20,0,0)
            if not _workspace.BadgePosition and os.clock() - t0 < 2 then badge2.Position = BPOS[tostring(cfgGet("_badgepos","Top")):lower()] or BPOS.top end
        end
        fitBadge()
        badgeTitleL:GetPropertyChangedSignal("TextBounds"):Connect(fitBadge)
    end
    local homeFpsLabel
    local fpsConn
    do
        local _lt = tick(); local _fr = 0
        fpsConn = keep(RunSvc.Heartbeat:Connect(function()
            _fr = _fr + 1; local n = tick()
            if n - _lt >= 0.5 then
                local fps = math.round(_fr / (n - _lt)); fpsL.Text = fps .. " FPS"
                fpsL.TextColor3 = fps >= 50 and C.fpsGrn or (fps >= 30 and Color3.fromRGB(255,200,72) or Color3.fromRGB(255,82,82))
                if homeFpsLabel then homeFpsLabel.Text = tostring(fps) end
                _fr = 0; _lt = n
            end
        end))
    end
    local badgeTap = Instance.new("TextButton"); badgeTap.Size = UDim2.new(1,0,1,0); badgeTap.BackgroundTransparency = 1; badgeTap.Text = ""; badgeTap.ZIndex = 62; badgeTap.Parent = badge2
    local win = Instance.new("Frame"); win.Size = UDim2.new(0,WW,0,WH); win.AnchorPoint = Vector2.new(0.5,0.5); win.Position = UDim2.new(0.5,0,0.5,0)
    win.BackgroundTransparency = 1; win.BorderSizePixel = 0; win.Visible = false; win.ClipsDescendants = false; win.Parent = sg
    JL._activeWin = win
    local winBg = Instance.new("Frame"); winBg.Name = "JLWindowBg"; winBg.Size = UDim2.new(1,0,1,0); winBg.BackgroundTransparency = 1; winBg.BorderSizePixel = 0; winBg.ZIndex = 0; winBg.Parent = win
    BG.register("Window", winBg, 12)
    local uiScale = Instance.new("UIScale"); uiScale.Scale = userScale; uiScale.Parent = win
    local function unscaleWin(px)
        local s = uiScale.Scale; if not s or s <= 0 then s = 1 end
        return px / s
    end
    local backdrop = Instance.new("Frame"); backdrop.Size = UDim2.new(0,CWW,0,WH); backdrop.Position = UDim2.new(0,SBW + GAP,0,0)
    backdrop.BackgroundColor3 = C.backdrop; backdrop.BackgroundTransparency = (opts.Backdrop == false) and 1 or (1 - backdropV / 100); backdrop.BorderSizePixel = 0; backdrop.Parent = win
    corner(12,backdrop); local bdStroke = stroke(C.border,1,backdrop); bdStroke.Transparency = 0.35
    local SBMODE = (opts.SidebarOverflow == "Columns") and "Columns" or "Scroll"
    local SBMAX = math.max(1, math.floor(tonumber(opts.MaxTabsPerColumn) or 5))
    local COLSP = 6
    local sbCols = {}
    local sbBtns = {}
    local sbQueued = false
    local function placeCol(col,x,animate)
        local h = col.frame.Size.Y.Offset
        local target = UDim2.new(0,x,0.5,-h / 2)
        col.x = x
        if animate then tw(col.frame,{Position = target},.28,Enum.EasingStyle.Quart,Enum.EasingDirection.Out) else col.frame.Position = target end
    end
    local function newSbColumn()
        local f = Instance.new("Frame"); f.Size = UDim2.new(0,SBW,0,0); f.Position = UDim2.new(0,0,0.5,0); f.BackgroundColor3 = C.sidebar; f.BorderSizePixel = 0; f.Parent = win
        corner(12,f); stroke(C.border,1,f)
        BG.register("Sidebar", f, 12)
        local sc = Instance.new("ScrollingFrame"); sc.Size = UDim2.new(1,0,1,0); sc.BackgroundTransparency = 1; sc.BorderSizePixel = 0; sc.ScrollBarThickness = 0
        sc.ScrollingDirection = Enum.ScrollingDirection.Y; sc.CanvasSize = UDim2.new(0,0,0,0); sc.ClipsDescendants = true; sc.Parent = f
        local ls = Instance.new("UIListLayout"); ls.FillDirection = Enum.FillDirection.Vertical; ls.HorizontalAlignment = Enum.HorizontalAlignment.Center
        ls.VerticalAlignment = Enum.VerticalAlignment.Top; ls.Padding = UDim.new(0,8); ls.SortOrder = Enum.SortOrder.LayoutOrder; ls.Parent = sc; pad(0,0,10,10,sc)
        local col = {frame = f, scroll = sc, list = ls, x = nil}
        local function stepScroll(dir)
            local vh = unscaleWin(sc.AbsoluteWindowSize.Y)
            local maxY = math.max(0, unscaleWin(sc.AbsoluteCanvasSize.Y) - vh)
            local step = (labelsOn and 54 or 38) * 2
            local target = math.clamp(sc.CanvasPosition.Y + dir * step, 0, maxY)
            tw(sc,{CanvasPosition = Vector2.new(0,target)},.22)
        end
        local function mkArrow(up)
            local a = Instance.new("Frame"); a.Size = UDim2.new(1,-2,0,24); a.Position = up and UDim2.new(0,1,0,1) or UDim2.new(0,1,1,-25)
            a.BackgroundColor3 = C.sidebar; a.BorderSizePixel = 0; a.ZIndex = 20; a.Visible = false; a.Parent = f
            local g = Instance.new("UIGradient"); g.Rotation = 90
            g.Transparency = NumberSequence.new(up and {NumberSequenceKeypoint.new(0,0),NumberSequenceKeypoint.new(0.6,0.15),NumberSequenceKeypoint.new(1,1)} or {NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(0.4,0.15),NumberSequenceKeypoint.new(1,0)})
            g.Parent = a; corner(11, a) -- те же скругления, что у рамки сайдбара
            local b = Instance.new("TextButton"); b.Size = UDim2.new(1,0,0,16); b.Position = up and UDim2.new(0,0,0,0) or UDim2.new(0,0,1,-16)
            b.BackgroundTransparency = 1; b.Text = ""; b.AutoButtonColor = false; b.ZIndex = 21; b.Parent = a
            local gi
            if JL._iconPack then
                gi = mkIcon(b, up and "chevron-up" or "chevron-down", 12, 22)
                if gi:IsA("TextLabel") then gi:Destroy(); gi = nil end
            end
            if gi then
                gi.ImageColor3 = C.dim; gi.AnchorPoint = Vector2.new(0.5,0.5); gi.Position = UDim2.new(0.5,0,0.5,0)
            else
                newTxt({Parent=b,Text = up and "^" or "v",Font=GB,Size=12,Color=C.dim,XAlign=Enum.TextXAlignment.Center,Z=22})
            end
            b.MouseButton1Click:Connect(function() stepScroll(up and -1 or 1) end)
            return a
        end
        col.up = mkArrow(true); col.down = mkArrow(false)
        local function updArrows()
            -- стрелка показывается только если за краем есть вкладки (отступ 10px сверху и снизу не считается)
            local vh = unscaleWin(sc.AbsoluteWindowSize.Y); local y = sc.CanvasPosition.Y
            local bottom = unscaleWin(ls.AbsoluteContentSize.Y) + 10
            col.up.Visible = y > 10
            col.down.Visible = y + vh < bottom - 2
        end
        local function fit()
            local ch = unscaleWin(ls.AbsoluteContentSize.Y) + 20
            local h = math.min(ch, WH)
            sc.CanvasSize = UDim2.new(0,0,0,ch)
            f.Size = UDim2.new(0,SBW,0,h)
            f.Position = UDim2.new(0,col.x or 0,0.5,-h / 2)
            updArrows()
        end
        ls:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(fit)
        sc:GetPropertyChangedSignal("CanvasPosition"):Connect(updArrows)
        sc:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(updArrows)
        sc:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(updArrows)
        return col
    end
    local function relayoutSidebar()
        local vis = {}
        for id,b in pairs(sbBtns) do if b.Visible then vis[#vis + 1] = id end end
        table.sort(vis)
        local n = #vis
        local cap, ncol = math.huge, 1
        if SBMODE == "Columns" and n > 0 then
            local camV = workspace.CurrentCamera
            local vw = camV and camV.ViewportSize.X or 1280
            local leftRoom = (vw / math.max(userScale, 0.1) - WW) / 2 - 6
            local maxCols = math.max(1, 1 + math.floor(leftRoom / (SBW + COLSP)))
            cap = math.max(SBMAX, math.ceil(n / maxCols))
            ncol = math.max(1, math.ceil(n / cap))
        end
        while #sbCols < ncol do sbCols[#sbCols + 1] = newSbColumn() end
        for i,col in ipairs(sbCols) do
            col.frame.Visible = i <= ncol
            local x = -(ncol - i) * (SBW + COLSP)
            if col.x == nil then placeCol(col, x, false) elseif col.x ~= x then placeCol(col, x, true) end
        end
        for k,id in ipairs(vis) do
            local ci = (cap == math.huge) and 1 or math.ceil(k / cap)
            sbBtns[id].Parent = sbCols[ci].scroll
        end
    end
    local function queueSidebar()
        if sbQueued then return end
        sbQueued = true
        trackedDefer(function()
            sbQueued = false
            if not _dead then relayoutSidebar() end
        end)
    end
    local function revealTab(id)
        local b = sbBtns[id]; if not b then return end
        local sc = b.Parent; if not (sc and sc:IsA("ScrollingFrame")) then return end
        local rel = unscaleWin(b.AbsolutePosition.Y - sc.AbsolutePosition.Y)
        local bh = unscaleWin(b.AbsoluteSize.Y); local vh = unscaleWin(sc.AbsoluteWindowSize.Y)
        local y = sc.CanvasPosition.Y; local target = y
        if rel < 24 then target = y + rel - 24 elseif rel + bh > vh - 24 then target = y + rel + bh - vh + 24 end
        local maxY = math.max(0, unscaleWin(sc.AbsoluteCanvasSize.Y) - vh)
        target = math.clamp(target, 0, maxY)
        if math.abs(target - y) > 0.5 then tw(sc,{CanvasPosition = Vector2.new(0,target)},.2) end
    end
    relayoutSidebar()
    local content = Instance.new("Frame"); content.Size = UDim2.new(0,CWW,0,WH); content.Position = UDim2.new(0,SBW + GAP,0,0)
    content.BackgroundTransparency = 1; content.ClipsDescendants = true; content.Parent = win
    local tip = Instance.new("Frame"); tip.BackgroundColor3 = Color3.fromRGB(18,18,20); tip.BorderSizePixel = 0; tip.Visible = false; tip.ZIndex = 200; tip.Parent = win
    corner(6,tip); stroke(C.border,1,tip); pad(9,9,5,5,tip)
    local tipL = newTxt({Parent=tip,Text="",Font=GB,Size=11,Wrap=true,XAlign=Enum.TextXAlignment.Center,Z=201})
    local function showTip(guiObject,text)
        local maxW = 240
        local sz = TextService:GetTextSize(text, 11, GB, Vector2.new(maxW,200))
        local w = math.min(sz.X + 18, maxW + 18); local h = math.min(sz.Y + 10, 90)
        local rel = (guiObject.AbsolutePosition - win.AbsolutePosition) / uiScale.Scale
        local osz = guiObject.AbsoluteSize / uiScale.Scale
        local side = tostring(cfgGet("_tooltip_side","Right"))
        local x,y
        if side == "Left" then x = rel.X - w - 8; y = rel.Y + osz.Y / 2 - h / 2
        elseif side == "Top" then x = rel.X + osz.X / 2 - w / 2; y = rel.Y - h - 8
        elseif side == "Bottom" then x = rel.X + osz.X / 2 - w / 2; y = rel.Y + osz.Y + 8
        else x = rel.X + osz.X + 8; y = rel.Y + osz.Y / 2 - h / 2 end
        tip.Size = UDim2.new(0,w,0,h); tip.Position = UDim2.new(0, x, 0, y); tipL.Text = text; tip.Visible = true
    end
    local function hideTip() tip.Visible = false end
    local function attachTip(guiObject,text)
        if not text or text == "" then return end
        guiObject.MouseEnter:Connect(function() showTip(guiObject, text) end)
        guiObject.MouseLeave:Connect(hideTip)
    end
    local TABPOS = UDim2.new(0,PADIN,0,PADIN + 36)
    local function offPos(dir) return UDim2.new(dir,PADIN,0,PADIN) end
    local tabFrames = {}; local tabUI = {}; local tabScrollers = {}; local activeTabId = nil; local settingsTabId = nil; local _tabCount = 0; local homeTabInstance = nil
    local function styleTab(id,active)
        local u = tabUI[id]; if not u then return end
        tw(u.btn,{BackgroundColor3 = active and Color3.fromRGB(24,44,74) or Color3.fromRGB(34,34,40)},.15)
        local col = active and ACCENTS[1] or C.dim
        if u.icon:IsA("TextLabel") then
            u.icon.TextColor3 = col
            local image = u.icon:FindFirstChild("JLIconAsset")
            if image and image:IsA("ImageLabel") then image.ImageColor3 = col end
        else
            u.icon.ImageColor3 = col
        end
        if u.label then u.label.TextColor3 = col end
        u.ind.Visible = active
    end
    local _closeSecondaryView
    local function switchToTab(id)
        local closedSecondary = _closeSecondaryView and _closeSecondaryView()
        local prev = activeTabId
        if prev == id then
            if closedSecondary and tabFrames[id] then
                tabFrames[id].Visible = true
                tabFrames[id].Position = TABPOS
                styleTab(id,true)
            end
            return
        end
        local dir = (prev and id > prev) and 1 or -1
        for tid,fr in pairs(tabFrames) do
            if tid == id then
                fr.Visible = true
                if prev and animOn then fr.Position = offPos(dir); tw(fr,{Position = TABPOS},.22) else fr.Position = TABPOS end
            elseif tid == prev and animOn then
                tw(fr,{Position = offPos(-dir)},.22)
                trackedDelay(.23, function() if activeTabId ~= tid then fr.Visible = false end end)
            else
                fr.Visible = false
            end
        end
        for tid in pairs(tabUI) do styleTab(tid, tid == id) end
        activeTabId = id
        revealTab(id)
    end
    local blurObj
    local function applyBlur()
        if blurPct > 0 and JL._winOpen then
            if not blurObj or not blurObj.Parent then blurObj = Instance.new("BlurEffect"); blurObj.Name = "JLBlur"; blurObj.Parent = game:GetService("Lighting") end
            blurObj.Size = math.round(blurPct * 56 / 100); blurObj.Enabled = true
        elseif blurObj then blurObj.Enabled = false end
    end
    local isOpen = false
    local workspaceVisible = true
    local function setWorkspaceVisible(visible)
        if _dead then return false end
        workspaceVisible = visible == true
        win.Visible = workspaceVisible and isOpen
        badge2.Visible = workspaceVisible and not isOpen
        JL._winOpen = workspaceVisible and isOpen
        if hubEntry and hubEntry.alive and _workspace.Hubs[hubId] == hubEntry and _workspace.HubTabsFrame and _workspace.ActiveHubId == hubId then
            _workspace.HubTabsFrame.Visible = workspaceVisible and isOpen and _workspace.HubTabsFrame.Parent == win
        end
        applyBlur()
        return true
    end
    local function openW()
        if _dead then return end
        isOpen = true; JL._winOpen = workspaceVisible; win.Visible = workspaceVisible; badge2.Visible = false
        if hubEntry and hubEntry.alive and _workspace.Hubs[hubId] == hubEntry and _workspace.HubTabsFrame and _workspace.ActiveHubId == hubId then
            _workspace.HubTabsFrame.Visible = workspaceVisible and _workspace.HubTabsFrame.Parent == win
        end
        if animOn then uiScale.Scale = userScale * 0.88; tw(uiScale,{Scale = userScale},.28,Enum.EasingStyle.Back,Enum.EasingDirection.Out) else uiScale.Scale = userScale end
        tw(badge2,{BackgroundColor3 = C.badgeHi},.15); applyBlur(); pcall(refreshWorkspaceTabs)
    end
    local function closeW()
        if _dead then return end
        isOpen = false; JL._winOpen = false; badge2.Visible = workspaceVisible
        if hubEntry and hubEntry.alive and _workspace.Hubs[hubId] == hubEntry and _workspace.HubTabsFrame and _workspace.ActiveHubId == hubId then
            _workspace.HubTabsFrame.Visible = false
        end
        if animOn then
            tw(uiScale,{Scale = userScale * 0.88},.18,Enum.EasingStyle.Quart,Enum.EasingDirection.In)
            trackedDelay(.19, function() if not isOpen or not workspaceVisible then win.Visible = false end end)
        else win.Visible = false end
        tw(badge2,{BackgroundColor3 = C.badge},.15); applyBlur(); pcall(refreshWorkspaceTabs)
    end
    draggable(badgeTap, badge2, function() if isOpen then closeW() else openW() end end, function(position)
        _workspace.BadgePosition = position
    end)
    keep(UIS.InputBegan:Connect(function(i,gp)
        if gp or JL._listening then return end
        if hotkey and i.KeyCode == hotkey then if isOpen then closeW() else openW() end end
    end))
    keep(UIS.InputChanged:Connect(function(i)
        if i.UserInputType ~= Enum.UserInputType.MouseWheel or not JL._winOpen or not UIS:IsKeyDown(Enum.KeyCode.LeftShift) then return end
        local t = tabScrollers[activeTabId]; if not t then return end
        local m = UIS:GetMouseLocation(); local ap,as = content.AbsolutePosition, content.AbsoluteSize
        if m.X < ap.X or m.X > ap.X + as.X or m.Y < ap.Y or m.Y > ap.Y + as.Y then return end
        t.go(t.cur() + (i.Position.Z > 0 and -1 or 1))
    end))
    local function destroyHub()
        if _dead then return end
        _dead = true; isOpen = false; JL._winOpen = false
        if hubEntry then hubEntry.alive = false end
        if hubEntry and _workspace.Hubs[hubId] == hubEntry then
            _workspace.Hubs[hubId] = nil
            if _workspace.ActiveHubId == hubId then
                _workspace.ActiveHubId = nil
                for otherId, otherEntry in pairs(_workspace.Hubs) do
                    if otherEntry and otherEntry.alive then
                        _workspace.ActiveHubId = otherId
                        break
                    end
                end
                if _workspace.ActiveHubId and _workspace.SetActiveHub then
                    _workspace.SetActiveHub(_workspace.ActiveHubId, true)
                end
            end
        end
        refreshWorkspaceTabs()
        JL._searchRegister = nil
        if JL._searchEntries then for k in pairs(JL._searchEntries) do JL._searchEntries[k] = nil end end
        if JL._searchPageTargets then for k in pairs(JL._searchPageTargets) do JL._searchPageTargets[k] = nil end end
        _disposed = true
        if shared._JLActive and shared._JLActive.destroy == destroyHub then
            shared._JLActive = nil
            local activeId = _workspace.ActiveHubId
            local activeEntry = activeId and _workspace.Hubs[activeId]
            if activeEntry and activeEntry.alive then shared._JLActive = activeEntry end
        end
        pcall(function() fpsConn:Disconnect() end)
        for _,c in ipairs(_conns) do pcall(function() c:Disconnect() end) end
        _conns = {}
        -- Cleanup must never abort the final GUI destruction.
        pcall(cleanupResources)
        pcall(function() if blurObj then blurObj:Destroy() end end)
        local hooks = {}
        for k,fn in ipairs(JL._unloadHooks) do hooks[k] = fn end
        for k = #JL._unloadHooks, 1, -1 do JL._unloadHooks[k] = nil end
        for _,fn in ipairs(hooks) do pcall(fn) end
        for k = #JL._themeHooks, 1, -1 do JL._themeHooks[k] = nil end
        for k = #JL._extraRoots, 1, -1 do
            local root = JL._extraRoots[k]
            if root then pcall(cleanupResource, root) end
            JL._extraRoots[k] = nil
        end
        JL._preview = nil
        for i = #_hubGuiRoots, 1, -1 do
            local root = _hubGuiRoots[i]
            _hubGuiRoots[i] = nil
            if root then pcall(function() root:Destroy() end) end
        end
        pcall(function() if sg and sg.Parent then sg:Destroy() end end)
        _cpSg = nil
        if JL._destroyActive == destroyHub then JL._destroyActive = nil end
        if JL._activeWin == win then JL._activeWin = nil end
        if JL._activeBadge == badge2 then JL._activeBadge = nil end
    end
    local Win = {}
    JL._gridLayouts = {}
    do
        local pages, current, previous, pageCount = {}, nil, nil, 0
        local host = Instance.new("Frame")
        host.Name = "JLSecondaryHost"; host.Size = UDim2.new(0,CWW,0,WH); host.Position = UDim2.new(0,SBW+GAP,0,0); host.BackgroundTransparency = 1
        host.Visible = false; host.ClipsDescendants = true; host.Parent = win
        JL._secondaryHost = host

        -- Secondary pages are revealed by the animated tools rail in the top bar.
        local navFrame = Instance.new("Frame")
        navFrame.Name = "JLSecondaryNav"
        navFrame.Size = UDim2.new(0,0,0,30)
        navFrame.Position = UDim2.new(0,0,0,44)
        navFrame.BackgroundColor3 = C.sidebar; navFrame.BackgroundTransparency = 0.08; navFrame.BorderSizePixel = 0
        navFrame.Visible = false; navFrame.ZIndex = 84; navFrame.Parent = win
        navFrame.ClipsDescendants = true
        corner(9,navFrame); stroke(C.border,1,navFrame)
        JL._secondaryNavFrame = navFrame
        JL._secondaryPageCount = 0
        local navLayout = Instance.new("UIListLayout")
        navLayout.FillDirection = Enum.FillDirection.Horizontal
        navLayout.VerticalAlignment = Enum.VerticalAlignment.Center
        navLayout.Padding = UDim.new(0,6)
        navLayout.SortOrder = Enum.SortOrder.LayoutOrder
        navLayout.Parent = navFrame
        pad(8,8,0,0,navFrame)

        -- No side close button: selecting the active destination again closes it.
        local back = {Visible = false}

        local body = Instance.new("Frame")
        body.Name = "SecondaryContent"
        body.Size = UDim2.new(1,-2*PADIN,1,-(PADIN+36))
        body.Position = TABPOS; body.BackgroundTransparency = 1
        body.ClipsDescendants = true; body.Parent = host
        JL._secondaryRelayout = function(shift)
            tw(body,{
                Position = UDim2.new(0,PADIN,0,PADIN + 36 + (tonumber(shift) or 0)),
                Size = UDim2.new(1,-2*PADIN,1,-(2*PADIN + 36 + (tonumber(shift) or 0)))
            },.28,Enum.EasingStyle.Quint)
        end

        local function updateMenu()
            -- Re-sync if a secondary page registers after the rail was opened.
            if JL._setToolsRail then
                pcall(JL._setToolsRail, JL._toolsRailOpen == true)
            end
        end
        local function openPage(name)
            local page = pages[name]; if not page then return false end
            if not host.Visible then previous = activeTabId end
            current = name; host.Visible = true; back.Visible = true
            for _,frame in pairs(tabFrames) do frame.Visible = false end
            for id in pairs(tabUI) do styleTab(id,false) end
            for key,item in pairs(pages) do
                local selected = key == name
                item.Frame.Visible = selected
                if item.Button then
                    item.Button.BackgroundColor3 = selected and Color3.fromRGB(24,44,74) or C.btnBg
                    item.Button.TextColor3 = selected and ACCENTS[1] or C.txt
                end
            end
            if pageCount > 0 and JL._setToolsRail then JL._setToolsRail(true) end
            navFrame.Visible = pageCount > 0 and JL._toolsRailOpen == true
            return true
        end
        local function closePage()
            if not host.Visible then return false end
            if previous and tabFrames[previous] then
                switchToTab(previous)
            else
                host.Visible = false; back.Visible = false; current = nil
            end
            return true
        end
        _closeSecondaryView = function()
            if not host.Visible then return false end
            host.Visible = false; back.Visible = false; current = nil
            return true
        end
        function Win:Secondary(options)
            options = options or {}
            local name = tostring(options.Name or options.Title or ("Page " .. tostring(pageCount+1)))
            if pages[name] then return pages[name].Object end
            local showInMenu = options.Menu ~= false
            local button
            if showInMenu then
                pageCount = pageCount + 1
                JL._secondaryPageCount = pageCount
                button = Instance.new("TextButton")
                button.Name = "Secondary_" .. name:gsub("[^%w_]", "")
                button.Size = UDim2.new(0,184,0,28)
                button.BackgroundColor3 = C.btnBg; button.BorderSizePixel = 0
                button.AutoButtonColor = false; button.Text = ""
                button.LayoutOrder = pageCount; button.ZIndex = 93; button.Parent = navFrame
                corner(8,button); stroke(C.border,0.8,button)
                local iconName = tostring(options.Icon or "")
                local glyph = mkIcon(button,iconName ~= "" and iconName or "circle",15,95)
                glyph.Position = UDim2.new(0,8,0.5,-7)
                glyph.Size = UDim2.new(0,14,0,14)
                glyph.ZIndex = 95
                if glyph:FindFirstChild("JLIconAsset") then
                    glyph.TextTransparency = 1
                else
                    local fallbacks = {eye="◉",gem="◆",box="▣",house="⌂",settings="⚙",blocks="▦",info="ⓘ",puzzle="◇"}
                    glyph.Text = fallbacks[iconName] or "◆"
                    glyph.TextTransparency = 0; glyph.TextColor3 = ACCENTS[1]
                    glyph.TextScaled = false; glyph.TextSize = 17
                end
                local label = Instance.new("TextLabel")
                label.Name = "SecondaryPageLabel"
                label.BackgroundTransparency = 1; label.BorderSizePixel = 0
                label.Position = UDim2.new(0,28,0,0); label.Size = UDim2.new(1,-34,1,0)
                label.Font = GB; label.TextSize = 10; label.TextColor3 = C.txt
                label.TextXAlignment = Enum.TextXAlignment.Left
                label.TextYAlignment = Enum.TextYAlignment.Center
                label.Text = name; label.TextTruncate = Enum.TextTruncate.AtEnd
                label.ZIndex = 95; label.Parent = button
                newTxt({Parent=button,Text="OPEN",Font=GB,Size=8,Color=ACCENTS[1],
                    XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(0,36,0,18),
                    Pos=UDim2.new(1,-42,0.5,-9),Z=96})
                button.MouseEnter:Connect(function()
                    if not touchLast() then button.BackgroundColor3 = C.btnHov end
                end)
                button.MouseLeave:Connect(function()
                    button.BackgroundColor3 = (current == name) and Color3.fromRGB(24,44,74) or C.btnBg
                end)
            end
            local frame = Instance.new("Frame")
            frame.Name = "SecondaryPage_" .. name:gsub("[^%w_]", "")
            frame.Size = UDim2.new(1,0,1,0); frame.BackgroundTransparency = 1
            frame.Visible = false; frame.Parent = body
            local object = {Frame=frame,Name=name,MenuButton=button}
            function object:Select() return openPage(name) end
            function object:IsSelected() return current == name end
            function object:Remove()
                if not pages[name] then return end
                if current == name then closePage() end
                pages[name] = nil
                if button then
                    pageCount = math.max(0,pageCount-1)
                    JL._secondaryPageCount = pageCount
                    button:Destroy()
                end
                frame:Destroy()
                updateMenu()
            end
            pages[name] = {Button=button,Frame=frame,Object=object}
            updateMenu()
            if type(options.Content) == "function" then
                local ok,err = pcall(options.Content,frame,object)
                if not ok then warn("[JustLib Secondary] " .. name .. ": " .. tostring(err)) end
            end
            if button then button.MouseButton1Click:Connect(function()
                if current == name and host.Visible then
                    closePage()
                else
                    openPage(name)
                end
            end) end
            return object
        end
        function Win:OpenSecondary(name) return openPage(tostring(name)) end
        function Win:CloseSecondary() return closePage() end
        function Win:GetSecondary(name) return pages[tostring(name)] and pages[tostring(name)].Object or nil end
    end
    function Win:Open() if not isOpen then openW() end end
    function Win:Close() if isOpen then closeW() end end
    function Win:Toggle() if isOpen then closeW() else openW() end end
    function Win:Destroy() destroyHub() end
    function Win:Unload() destroyHub() end
    function Win:IsOpen() return isOpen end
    function Win:SetWorkspaceVisible(visible) return setWorkspaceVisible(visible) end
    function Win:IsWorkspaceVisible() return workspaceVisible end
    function Win:Track(resource, cleanup) return JL:Track(resource, cleanup) end
    function Win:Connect(signal, callback) return JL:Connect(signal, callback) end
    function Win:Spawn(callback, ...) return JL:Spawn(callback, ...) end
    function Win:Delay(seconds, callback, ...) return JL:Delay(seconds, callback, ...) end
    function Win:Defer(callback, ...) return JL:Defer(callback, ...) end
    function Win:OnUnload(callback) return JL:OnUnload(callback) end
    function Win:IsAlive() return JL:IsAlive() end
    JL._win = Win
    JL._bridge.getWin = function() if _dead then return nil end return Win end
    JL._bridge.getScale = function() return uiScale.Scale end
    JL._bridge.getContentSize = function() return CWW - 2 * PADIN, WH - 2 * PADIN end
    function Win:Notify(c) return JL:Notify(c) end
    function Win:SetBackground(kind,cfg) JL:SetBackground(kind,cfg) end
    function Win:ClearBackground(kind) JL:SetBackground(kind,nil) end
    GUIDE.nav = function(row)
        if not (row and row.Parent) then return end
        if not isOpen then openW(); task.wait(.3) end
        local tabId, p = nil, row
        while p and p ~= win do
            for tid,fr in pairs(tabFrames) do if fr == p then tabId = tid end end
            if tabId then break end
            p = p.Parent
        end
        if tabId and tabId ~= activeTabId then switchToTab(tabId); task.wait(.35) end
        local q, expanded = row.Parent, false
        while q and q ~= win do
            local pageSelect = JL._searchPageTargets[q]
            if pageSelect and pageSelect() then expanded = true end
            local sec = JL._secPanels[q]
            if sec and sec:IsCollapsed() then sec:SetCollapsed(false); expanded = true end
            q = q.Parent
        end
        if expanded then task.wait(.35) end
        local sc, panel
        q = row.Parent
        while q and q ~= win do
            if not panel and JL._secPanels[q] then panel = q end
            if q:IsA("ScrollingFrame") then sc = q; break end
            q = q.Parent
        end
        if not sc then return end
        local scale = math.max(uiScale.Scale, 0.01)
        local rowTop = (row.AbsolutePosition.Y - sc.AbsolutePosition.Y) / scale
        local rowH = row.AbsoluteSize.Y / scale
        local viewH = sc.AbsoluteWindowSize.Y / scale
        local maxY = math.max(0, sc.AbsoluteCanvasSize.Y / scale - viewH)
        local ty = math.clamp(sc.CanvasPosition.Y + rowTop - (viewH - rowH) / 2, 0, maxY)
        local tx = sc.CanvasPosition.X
        if panel and sc.ScrollingDirection ~= Enum.ScrollingDirection.Y then
            local viewW = sc.AbsoluteWindowSize.X / scale
            local maxX = math.max(0, sc.AbsoluteCanvasSize.X / scale - viewW)
            tx = math.clamp(sc.CanvasPosition.X + (panel.AbsolutePosition.X - sc.AbsolutePosition.X) / scale, 0, maxX)
        end
        tw(sc,{CanvasPosition = Vector2.new(tx,ty)},.45)
        task.wait(.5)
    end
    local searchEntries = {}
    JL._searchEntries = searchEntries
    local topBar = Instance.new("Frame")
    topBar.Name = "JLTopBar"
    topBar.Size = UDim2.new(0,CWW,0,42)
    topBar.Position = UDim2.new(0,SBW + GAP,0,0)
    topBar.BackgroundColor3 = C.sidebar
    topBar.BorderSizePixel = 0
    topBar.Parent = win
    topBar.ZIndex = 70
    corner(12,topBar)
    local topBarDivider = Instance.new("Frame")
    topBarDivider.Name = "JLTopBarDivider"
    topBarDivider.Size = UDim2.new(1,0,1,0)
    topBarDivider.Position = UDim2.new(0,0,0,0)
    topBarDivider.BackgroundTransparency = 1
    topBarDivider.BorderSizePixel = 0
    topBarDivider.Parent = topBar
    topBarDivider.ZIndex = 71
    corner(12,topBarDivider)
    local topBarDividerStroke = Instance.new("UIStroke")
    topBarDividerStroke.Color = C.border
    topBarDividerStroke.Thickness = 1
    topBarDividerStroke.Parent = topBarDivider
    local topBarDividerMask = Instance.new("Frame")
    topBarDividerMask.Name = "JLTopBarDividerMask"
    topBarDividerMask.Size = UDim2.new(1,0,0,30)
    topBarDividerMask.Position = UDim2.new(0,0,0,0)
    topBarDividerMask.BackgroundColor3 = C.sidebar
    topBarDividerMask.BorderSizePixel = 0
    topBarDividerMask.Parent = topBar
    topBarDividerMask.ZIndex = 72
    corner(12,topBarDividerMask)
    local topBarVersion = newTxt({Parent=topBar,Text="v" .. JL.Version,Font=GM,Size=9,Color=C.dim,Sz=UDim2.new(0,36,0,18),Pos=UDim2.new(0,10,0,12),Z=80})
    topBarVersion.TextTruncate = Enum.TextTruncate.AtEnd
    local subscriptionBadge = Instance.new("TextButton")
    subscriptionBadge.Name = "JLSubscriptionBadge"
    subscriptionBadge.Size = UDim2.new(0,38,0,20)
    subscriptionBadge.Position = UDim2.new(0,52,0,11)
    subscriptionBadge.BackgroundColor3 = C.panel
    subscriptionBadge.BorderSizePixel = 0
    subscriptionBadge.AutoButtonColor = false
    subscriptionBadge.Text = "Free"
    subscriptionBadge.Font = GB
    subscriptionBadge.TextSize = 9
    subscriptionBadge.TextColor3 = C.dim
    subscriptionBadge.TextTruncate = Enum.TextTruncate.AtEnd
    subscriptionBadge.Parent = topBar
    subscriptionBadge.ZIndex = 80
    corner(7,subscriptionBadge)
    local subscriptionBadgeStroke = stroke(C.border,1,subscriptionBadge)
    local toolsButton
    local function refreshSubscriptionBadge()
        local info = JL:GetSubscriptionInfo()
        local label = info.Name or "Free"
        local tierColor = info.Tier and info.Tier.Color or C.dim
        local maxWidth = math.clamp(CWW - 248 - 52 - 8,38,72)
        local textWidth = math.ceil(measureTextW(label,9,GB,120)) + 12
        subscriptionBadge.Size = UDim2.new(0,math.min(maxWidth,math.max(38,textWidth)),0,20)
        subscriptionBadge.Text = label
        subscriptionBadge.TextColor3 = tierColor
        subscriptionBadgeStroke.Color = info.Tier and tierColor or C.border
        if toolsButton then toolsButton.Position = UDim2.new(0,52 + subscriptionBadge.Size.X.Offset + 8,0,5) end
    end
    refreshSubscriptionBadge()
    JL:OnTierChanged(refreshSubscriptionBadge)

    -- Animated tools rail: the wrench is kept in its own reserved header slot,
    -- separate from search, minimize, unload and addon top-bar buttons.
    toolsButton = Instance.new("TextButton")
    toolsButton.Name = "JLToolsRailButton"
    toolsButton.Size = UDim2.new(0,28,0,28)
    toolsButton.Position = UDim2.new(0,52 + subscriptionBadge.Size.X.Offset + 8,0,5)
    toolsButton.BackgroundColor3 = C.panel
    toolsButton.BorderSizePixel = 0
    toolsButton.AutoButtonColor = false
    toolsButton.Text = ""
    toolsButton.Parent = topBar
    toolsButton.ZIndex = 83
    corner(8,toolsButton); stroke(C.border,1,toolsButton)
    local toolsIcon = mkIcon(toolsButton,"wrench",16,84)
    toolsIcon.AnchorPoint = Vector2.new(.5,.5)
    toolsIcon.Position = UDim2.new(.5,0,.5,0)
    toolsIcon.Size = UDim2.new(0,16,0,16)
    if toolsIcon:IsA("TextLabel") then toolsIcon.TextColor3 = C.dim end
    local toolsDot = Instance.new("Frame")
    toolsDot.Name = "JLToolsRailDot"
    toolsDot.Size = UDim2.new(0,6,0,6)
    toolsDot.Position = UDim2.new(0,toolsButton.Position.X.Offset + 10,0,54)
    toolsDot.BackgroundColor3 = ACCENTS[1]
    toolsDot.BorderSizePixel = 0
    toolsDot.Visible = false
    toolsDot.ZIndex = 85
    toolsDot.Parent = topBar
    corner(3,toolsDot)
    local toolsDivider = Instance.new("Frame")
    toolsDivider.Name = "JLToolsRailDivider"
    toolsDivider.Size = UDim2.new(0,1,0,20)
    toolsDivider.Position = UDim2.new(0,toolsButton.Position.X.Offset + 35,0,49)
    toolsDivider.BackgroundColor3 = C.border
    toolsDivider.BorderSizePixel = 0
    toolsDivider.Visible = false
    toolsDivider.ZIndex = 84
    toolsDivider.Parent = topBar
    local toolsRailOpen = false
    local railTween
    local function setToolsRail(open)
        local navFrame = JL._secondaryNavFrame
        open = open == true
        if not navFrame then return end
        local stateChanged = toolsRailOpen ~= open
        toolsRailOpen = open
        JL._toolsRailOpen = open
        local railX = toolsButton.Position.X.Offset + 42
        local railWidth = math.min(
            math.max(0,CWW - railX - PADIN - 8),
            16 + (tonumber(JL._secondaryPageCount) or 0) * 184
                + math.max(0,(tonumber(JL._secondaryPageCount) or 0) - 1) * 6
        )
        navFrame.Parent = topBar
        navFrame.Position = UDim2.new(0,railX,0,43)
        navFrame.ZIndex = 84
        if stateChanged then
            if railTween then pcall(function() railTween:Cancel() end) end
            navFrame.Visible = (tonumber(JL._secondaryPageCount) or 0) > 0
            if open then
                navFrame.Size = UDim2.new(0,railWidth,0,0)
                navFrame.BackgroundTransparency = 1
                local navStroke = navFrame:FindFirstChildOfClass("UIStroke")
                if navStroke then navStroke.Transparency = 1 end
            end
            railTween = TS:Create(navFrame,TweenInfo.new(.38,Enum.EasingStyle.Quint,Enum.EasingDirection.Out),{
                Size = UDim2.new(0,railWidth,0,open and 32 or 0),
                Position = UDim2.new(0,railX,0,43),
                BackgroundTransparency = open and 0.08 or 1
            })
            local navStroke = navFrame:FindFirstChildOfClass("UIStroke")
            if navStroke then
                tw(navStroke,{Transparency = open and 0 or 1},.24,Enum.EasingStyle.Quint)
            end
            for _,item in ipairs(navFrame:GetChildren()) do
                if item:IsA("TextButton") then
                    if open then item.BackgroundTransparency = 1 end
                    tw(item,{BackgroundTransparency = open and 0 or 1},.26,Enum.EasingStyle.Quint)
                    for _,part in ipairs(item:GetDescendants()) do
                        if part:IsA("TextLabel") then
                            -- Icon labels carry an image child; keep their glyph hidden.
                            if part:FindFirstChild("JLIconAsset") then
                                part.TextTransparency = 1
                            else
                                if open then part.TextTransparency = 1 end
                                tw(part,{TextTransparency = open and 0 or 1},.28,Enum.EasingStyle.Quint)
                            end
                        elseif part:IsA("ImageLabel") then
                            if open then part.ImageTransparency = 1 end
                            tw(part,{ImageTransparency = open and 0 or 1},.28,Enum.EasingStyle.Quint)
                        end
                    end
                end
            end
            railTween.Completed:Connect(function()
                if not toolsRailOpen then navFrame.Visible = false end
            end)
            railTween:Play()
        else
            -- A repeated sync must not snap the active animation to its end state.
            if open then navFrame.Visible = (tonumber(JL._secondaryPageCount) or 0) > 0 end
        end
        toolsDot.Visible = open
        toolsDivider.Visible = open
        local shift = open and 38 or 0
        local targetPos = UDim2.new(0,PADIN,0,PADIN + 36 + shift)
        TABPOS = targetPos
        for _,frame in pairs(tabFrames) do
            tw(frame,{
                Position = targetPos,
                Size = UDim2.new(1,-2*PADIN,1,-2*PADIN-36-shift)
            },.38,Enum.EasingStyle.Quint)
        end
        if JL._secondaryRelayout then pcall(JL._secondaryRelayout,shift) end
        tw(topBar,{Size = UDim2.new(0,CWW,0,open and 80 or 42)},.38,Enum.EasingStyle.Quint)
        tw(toolsIcon,{Rotation = open and 45 or 0},.32,Enum.EasingStyle.Back)
        tw(toolsButton,{Position = UDim2.new(0,52 + subscriptionBadge.Size.X.Offset + (open and 10 or 8),0,open and 7 or 5)},.32,Enum.EasingStyle.Quint)
        tw(toolsDot,{Position = UDim2.new(0,toolsButton.Position.X.Offset - (open and 5 or 0),0,open and 55 or 54),BackgroundTransparency = open and 0 or 1},.28,Enum.EasingStyle.Quint)
        tw(toolsDivider,{Position = UDim2.new(0,railX - 8,0,49),BackgroundTransparency = open and 0 or 1},.28,Enum.EasingStyle.Quint)
        if JL._toolsSearchPanel then
            tw(JL._toolsSearchPanel,{Position = UDim2.new(1,-(PADIN + 102 + math.max(160,math.min(260,CWW - 2*PADIN))),0,open and 80 or 38)},.38,Enum.EasingStyle.Quint)
        end
    end
    toolsButton.MouseEnter:Connect(function() if not touchLast() then tw(toolsButton,{BackgroundColor3=C.btnHov},.12) end end)
    toolsButton.MouseLeave:Connect(function() tw(toolsButton,{BackgroundColor3=C.panel},.12) end)
    toolsButton.MouseButton1Click:Connect(function() setToolsRail(not toolsRailOpen) end)
    JL._setToolsRail = setToolsRail

    subscriptionBadge.MouseEnter:Connect(function()
        if not touchLast() then tw(subscriptionBadge,{BackgroundColor3 = C.btnHov},.1) end
    end)
    subscriptionBadge.MouseLeave:Connect(function()
        tw(subscriptionBadge,{BackgroundColor3 = C.panel},.1)
    end)
    subscriptionBadge.MouseButton1Click:Connect(function()
        JL:OpenSubscriptions()
    end)
    local searchButton = Instance.new("Frame")
    searchButton.Name = "JLGlobalSearchButton"
    searchButton.Size = UDim2.new(0,132,0,28)
    searchButton.Position = UDim2.new(1,-(PADIN + 102 + 132),0,5)
    searchButton.BackgroundColor3 = C.panel
    searchButton.BorderSizePixel = 0
    searchButton.Parent = win
    searchButton.ZIndex = 80
    corner(9,searchButton); stroke(C.border,1,searchButton)
    local searchButtonIcon = mkIcon(searchButton,"search",15,81)
    searchButtonIcon.Position = UDim2.new(0,10,0.5,-7)
    searchButtonIcon.Size = UDim2.new(0,15,0,14)
    if searchButtonIcon:IsA("TextLabel") then searchButtonIcon.TextColor3 = C.dim end
    local searchBox = Instance.new("TextBox")
    searchBox.Name = "JLGlobalSearchInput"
    searchBox.Size = UDim2.new(1,-42,1,0)
    searchBox.Position = UDim2.new(0,34,0,0)
    searchBox.BackgroundTransparency = 1
    searchBox.BorderSizePixel = 0
    searchBox.ClearTextOnFocus = false
    searchBox.PlaceholderText = "Search controls"
    searchBox.PlaceholderColor3 = C.dim
    searchBox.Text = ""
    searchBox.TextColor3 = C.txt
    searchBox.TextSize = 11
    searchBox.Font = GM
    searchBox.TextXAlignment = Enum.TextXAlignment.Left
    searchBox.Parent = searchButton
    searchBox.ZIndex = 82
    local function windowActionButton(name,label,x,color,callback)
        local button = Instance.new("TextButton")
        button.Name = name
        button.Size = UDim2.new(0,26,0,28)
        button.Position = UDim2.new(1,-(PADIN + x + 26),0,5)
        button.BackgroundColor3 = C.panel
        button.BorderSizePixel = 0
        button.AutoButtonColor = false
        button.Text = label
        button.Font = GB
        button.TextSize = 16
        button.TextColor3 = color or C.txt
        button.Parent = win
        button.ZIndex = 80
        corner(8,button); stroke(C.border,1,button)
        button.MouseEnter:Connect(function() if not touchLast() then tw(button,{BackgroundColor3 = C.btnHov},.1) end end)
        button.MouseLeave:Connect(function() tw(button,{BackgroundColor3 = C.panel},.1) end)
        button.MouseButton1Click:Connect(callback)
        return button
    end
    windowActionButton("JLMinimizeButton","—",40,C.txt,function()
        closeW()
    end)
    windowActionButton("JLUnloadButton","X",0,Color3.fromRGB(255,255,255),function()
        if not showWorkspaceCloseDialog() and unloadDialog() then destroyHub() end
    end)
    local searchWidth = math.max(160,math.min(260,CWW - 2 * PADIN))
    local searchPanel = Instance.new("Frame")
    searchPanel.Name = "JLGlobalSearchPanel"
    searchPanel.Size = UDim2.new(0,searchWidth,0,0)
    searchPanel.Position = UDim2.new(1,-(PADIN + 102 + searchWidth),0,toolsRailOpen and 80 or 38)
    JL._toolsSearchPanel = searchPanel
    searchPanel.BackgroundColor3 = C.panel
    searchPanel.BorderSizePixel = 0
    searchPanel.Visible = false
    searchPanel.ClipsDescendants = true
    searchPanel.Parent = win
    searchPanel.ZIndex = 81
    corner(10,searchPanel); stroke(C.border,1,searchPanel)
    local searchResults = Instance.new("ScrollingFrame")
    searchResults.Name = "JLGlobalSearchResults"
    searchResults.Size = UDim2.new(1,-10,1,-10)
    searchResults.Position = UDim2.new(0,5,0,5)
    searchResults.BackgroundTransparency = 1
    searchResults.BorderSizePixel = 0
    searchResults.ScrollBarThickness = 3
    searchResults.ScrollBarImageColor3 = C.border
    searchResults.CanvasSize = UDim2.new(0,0,0,0)
    searchResults.Parent = searchPanel
    searchResults.ZIndex = 82
    local resultLayout = Instance.new("UIListLayout")
    resultLayout.Padding = UDim.new(0,4)
    resultLayout.SortOrder = Enum.SortOrder.LayoutOrder
    resultLayout.Parent = searchResults
    resultLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        searchResults.CanvasSize = UDim2.new(0,0,0,resultLayout.AbsoluteContentSize.Y + 4)
    end)
    local function searchPath(row)
        local tabName, sectionName, pageName
        local p = row
        while p and p ~= win do
            local page = p:GetAttribute("JLSearchPage")
            if page then pageName = page end
            local section = p:GetAttribute("JLSearchSection")
            if section then sectionName = section end
            for id,frame in pairs(tabFrames) do
                if frame == p then
                    local ui = tabUI[id]
                    tabName = ui and ui.name or ("Tab " .. tostring(id))
                    break
                end
            end
            p = p.Parent
        end
        local parts = {}
        if tabName then parts[#parts + 1] = tabName end
        if sectionName then parts[#parts + 1] = sectionName end
        if pageName then parts[#parts + 1] = pageName end
        return table.concat(parts,"  ›  ")
    end
    local function addSearchEntry(entry)
        if not entry or not entry.Row then return end
        entry.Path = searchPath(entry.Row)
        entry.SearchText = (tostring(entry.Name or "") .. " " .. tostring(entry.Kind or "") .. " " .. tostring(entry.ParentName or "") .. " " .. tostring(entry.Path or "")):lower()
        searchEntries[#searchEntries + 1] = entry
        return entry
    end
    JL._searchRegister = addSearchEntry
    local function clearSearchResults()
        for _,child in ipairs(searchResults:GetChildren()) do
            if child ~= resultLayout then child:Destroy() end
        end
    end
    local function refreshSearch()
        clearSearchResults()
        local query = searchBox.Text:lower():gsub("^%s+",""):gsub("%s+$","")
        if query == "" then
            searchPanel.Visible = false
            searchPanel.Size = UDim2.new(0,searchWidth,0,0)
            return
        end
        local matches = {}
        local indexedRows = {}
        for _,entry in ipairs(searchEntries) do
            local currentRow = entry.Control and entry.Control.Row or entry.Row
            if currentRow then indexedRows[currentRow] = true end
            if currentRow and currentRow.Parent and entry.SearchText:find(query,1,true) then
                entry.Row = currentRow
                matches[#matches + 1] = entry
            end
        end
        local function insideIndexedControl(object,tabFrame)
            local parent = object
            while parent and parent ~= tabFrame do
                if indexedRows[parent] then return true end
                parent = parent.Parent
            end
            return false
        end
        for _,tabFrame in pairs(tabFrames) do
            for _,object in ipairs(tabFrame:GetDescendants()) do
                if (object:IsA("TextButton") or object:IsA("TextBox")) and not insideIndexedControl(object,tabFrame) then
                    local label = object:IsA("TextBox") and object.PlaceholderText or object.Text
                    if not label or label == "" then
                        local childLabel = object:FindFirstChildWhichIsA("TextLabel",true)
                        label = childLabel and childLabel.Text or ""
                    end
                    label = tostring(label or "")
                    if label ~= "" then
                        local kind = object:IsA("TextBox") and "Input" or "Button"
                        local path = searchPath(object)
                        local searchText = (label .. " " .. kind .. " " .. path):lower()
                        if searchText:find(query,1,true) then
                            matches[#matches + 1] = {Name = label, Kind = kind, Path = path, SearchText = searchText, Row = object}
                        end
                    end
                end
            end
        end
        table.sort(matches,function(a,b)
            local an, bn = tostring(a.Name):lower(), tostring(b.Name):lower()
            if an ~= bn then return an < bn end
            return a.Path < b.Path
        end)
        for i = 1,math.min(#matches,60) do
            local entry = matches[i]
            local item = Instance.new("TextButton")
            item.Name = "JLSearchResult"
            item.Size = UDim2.new(1,-2,0,50)
            item.BackgroundColor3 = C.btnBg
            item.BorderSizePixel = 0
            item.AutoButtonColor = false
            item.Text = ""
            item.LayoutOrder = i
            item.Parent = searchResults
            item.ZIndex = 83
            corner(8,item); stroke(C.border,1,item)
            local resultDot = Instance.new("Frame")
            resultDot.Size = UDim2.new(0,3,0,24)
            resultDot.Position = UDim2.new(0,0,0.5,-12)
            resultDot.BackgroundColor3 = ACCENTS[1]
            resultDot.BorderSizePixel = 0
            resultDot.Parent = item
            resultDot.ZIndex = 84
            corner(2,resultDot)
            newTxt({Parent=item,Text=tostring(entry.Name),Font=GB,Size=12,Color=C.txt,Sz=UDim2.new(1,-28,0,17),Pos=UDim2.new(0,12,0,6),Z=84})
            newTxt({Parent=item,Text=(entry.Path ~= "" and entry.Path or "General") .. (entry.ParentName and ("  ›  " .. entry.ParentName) or "") .. "   ·   " .. tostring(entry.Kind),Font=GM,Size=9,Color=C.dim,Sz=UDim2.new(1,-28,0,14),Pos=UDim2.new(0,12,0,27),Z=84})
            item.MouseEnter:Connect(function() if not touchLast() then tw(item,{BackgroundColor3=C.btnHov},.1) end end)
            item.MouseLeave:Connect(function() tw(item,{BackgroundColor3=C.btnBg},.1) end)
            item.MouseButton1Click:Connect(function()
                searchPanel.Visible = false
                searchButton.Visible = true
                entry.Row = entry.Control and entry.Control.Row or entry.Row
                if entry.OpenValue and entry.Control and entry.Control.OpenValue then
                    pcall(entry.Control.OpenValue,entry.Control,entry.OpenValue)
                elseif entry.Control and entry.Control.Open then
                    pcall(entry.Control.Open,entry.Control)
                end
                trackedSpawn(function()
                    task.wait(.28)
                    local navRow = entry.Control and entry.Control.Row or entry.Row
                    if navRow and navRow.Parent then
                        GUIDE.nav(navRow)
                        local pulseRow = entry.TargetResolver and entry.TargetResolver() or entry.TargetRow
                        if entry.NestedIndex then
                            if pulseRow and pulseRow.Parent then GUIDE.pulse(pulseRow,2.6) end
                        else
                            GUIDE.pulse(pulseRow and pulseRow.Parent and pulseRow or navRow,2.6)
                        end
                    end
                end)
            end)
        end
        if #matches == 0 then
            newTxt({Parent=searchResults,Text="No results found",Font=GM,Size=11,Color=C.dim,Sz=UDim2.new(1,-12,0,24),Pos=UDim2.new(0,6,0,6),Z=84})
        end
        local visibleCount = math.min(#matches,4)
        local panelHeight = #matches == 0 and 42 or (visibleCount * 54 + 10)
        searchPanel.Visible = true
        searchPanel.Size = UDim2.new(0,searchWidth,0,panelHeight)
    end
    searchBox:GetPropertyChangedSignal("Text"):Connect(refreshSearch)
    local function openSearch(capture)
        refreshSearch()
        if capture then trackedDefer(function() pcall(function() searchBox:CaptureFocus() end) end) end
    end
    searchBox.Focused:Connect(function()
        openSearch(false)
    end)
    searchBox.FocusLost:Connect(function(enterPressed)
        if enterPressed then
            pcall(function() searchBox:ReleaseFocus() end)
        end
    end)
    local function pointInside(guiObject,point)
        if not guiObject or not guiObject.Visible then return false end
        local pos,size = guiObject.AbsolutePosition,guiObject.AbsoluteSize
        return point.X >= pos.X and point.X <= pos.X + size.X and point.Y >= pos.Y and point.Y <= pos.Y + size.Y
    end
    keep(UIS.InputBegan:Connect(function(input)
        if not searchPanel.Visible then return end
        local inputType = input.UserInputType
        if inputType ~= Enum.UserInputType.Touch and inputType ~= Enum.UserInputType.MouseButton1 then return end
        local point = Vector2.new(input.Position.X,input.Position.Y)
        if pointInside(searchButton,point) or pointInside(searchPanel,point) then return end
        searchPanel.Visible = false
        searchPanel.Size = UDim2.new(0,searchWidth,0,0)
    end))
    function Win:Search(query)
        if query ~= nil then searchBox.Text = tostring(query) end
        openSearch(true)
        return true
    end
    function Win:GoTo(target)
        local el = type(target) == "string" and JL._registry[target] or target
        local row = (typeof(target) == "Instance") and target or (type(el) == "table" and el.Row)
        if not row then return false end
        trackedSpawn(function() GUIDE.nav(row); GUIDE.pulse(row, 2.4) end)
        return true
    end
    function Win:Tab(topts)
        topts = topts or {}; local typ = topts.Type or "Grid"; _tabCount = _tabCount + 1; local id = _tabCount
        local isSettingsTab = topts._SettingsTab == true
        local btn = Instance.new("TextButton"); btn.Size = labelsOn and UDim2.new(0,SBW - 12,0,46) or UDim2.new(0,30,0,30); btn.BackgroundColor3 = Color3.fromRGB(34,34,40); btn.Text = ""; btn.AutoButtonColor = false
        btn.BorderSizePixel = 0; btn.LayoutOrder = isSettingsTab and 1000000 or id; btn.Parent = sbCols[1].scroll; corner(8,btn)
        sbBtns[id] = btn; btn:GetPropertyChangedSignal("Visible"):Connect(queueSidebar); queueSidebar()
        local ic, tabLabel
        local tabText = tostring(topts.Text or topts.Name or ("Tab" .. tostring(id)))
        if topts.Icon ~= nil and tostring(topts.Icon) ~= "" then
            ic = mkIcon(btn, topts.Icon, 16, 14)
            ic.Position = labelsOn and UDim2.new(0.5,-8,0,8) or UDim2.new(0.5,-8,0.5,-8)
            ic.Size = UDim2.new(0,16,0,16)
            if labelsOn then tabLabel = newTxt({Parent=btn,Text=tabText,Font=GB,Size=9,Color=C.dim,XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(1,-4,0,12),Pos=UDim2.new(0,2,0,28),Z=14}) end
            if ic:IsA("TextLabel") then ic.TextColor3 = C.dim else ic.ImageColor3 = C.dim end
        else
            tabLabel = newTxt({Parent=btn,Text=tabText,Font=GB,Size=labelsOn and 9 or 8,Color=C.dim,XAlign=Enum.TextXAlignment.Center,YAlign=Enum.TextYAlignment.Center,Wrap=true,Sz=UDim2.new(1,-4,1,-4),Pos=UDim2.new(0,2,0,2),Z=14})
        end
        local ind = Instance.new("Frame"); ind.Size = UDim2.new(0,3,0,14); ind.Position = UDim2.new(0,-5,0.5,-7); ind.BackgroundColor3 = ACCENTS[1]; ind.BorderSizePixel = 0; ind.Visible = false; ind.Parent = btn; corner(2,ind)
        tabUI[id] = {btn = btn, icon = ic, ind = ind, label = tabLabel, name = tabText}
        if isSettingsTab then settingsTabId = id end
        attachTip(btn, topts.Tooltip or topts.Name)
        local tabLock = attachLockHidden(btn, {Locked = topts.Locked, Hidden = topts.Hidden, LockedMessage = topts.LockedMessage, LockedTitle = topts.LockedTitle, Requires = topts.Requires, HiddenUntil = topts.HiddenUntil, OpenStore = topts.OpenStore})
        local tabFrame = Instance.new("Frame"); tabFrame.Size = UDim2.new(1,-2 * PADIN,1,-2 * PADIN - 36); tabFrame.Position = TABPOS
        tabFrame.BackgroundTransparency = 1; tabFrame.Visible = false; tabFrame.Parent = content
        tabFrames[id] = tabFrame
        btn.MouseButton1Click:Connect(function() switchToTab(id) end)
        if not activeTabId and not topts.Hidden and not isSettingsTab then activeTabId = id; tabFrame.Visible = true; styleTab(id,true) end
        local Tab = {Frame = tabFrame, Id = id}
        function Tab:SetLocked(v) tabLock.SetLocked(nil, v) end
        function Tab:SetHidden(v)
            tabLock.SetHidden(nil, v)
            if v and activeTabId == id then
                for otherId,fr in pairs(tabFrames) do
                    if otherId ~= id and tabUI[otherId] and tabUI[otherId].btn.Visible then switchToTab(otherId); break end
                end
            end
        end
        function Tab:IsLocked() return tabLock.IsLocked() end
        function Tab:IsHidden() return tabLock.IsHidden() end
        function Tab:ToggleLocked() return tabLock.ToggleLocked() end
        function Tab:ToggleHidden() local v = not tabLock.IsHidden(); self:SetHidden(v); return v end
        -- вкладку можно выбрать и удалить из кода (Preview UI использует это: крестик удаляет вкладку)
        function Tab:Select() if tabFrames[id] then switchToTab(id) end end
        function Tab:IsRemoved() return Tab._removed == true end
        function Tab:Remove()
            if Tab._removed then return end
            Tab._removed = true
            local wasActive = (activeTabId == id)
            tabFrames[id] = nil; tabUI[id] = nil; tabScrollers[id] = nil; sbBtns[id] = nil
            pcall(hideTip)
            pcall(function() btn:Destroy() end)
            pcall(function() tabFrame:Destroy() end)
            queueSidebar()
            if wasActive then
                activeTabId = nil
                local pick
                for oid,u in pairs(tabUI) do
                    if u.btn.Visible and oid < id and (not pick or oid > pick) then pick = oid end
                end
                if not pick then
                    for oid,u in pairs(tabUI) do
                        if u.btn.Visible and (not pick or oid < pick) then pick = oid end
                    end
                end
                if pick then switchToTab(pick) end
            end
            if topts.OnClose then pcall(topts.OnClose, Tab) end
        end
        local function mkScroll(dir)
            local sc = Instance.new("ScrollingFrame"); sc.Size = UDim2.new(1,0,1,0); sc.BackgroundTransparency = 1; sc.BorderSizePixel = 0
            sc.ScrollBarThickness = 4; sc.ScrollBarImageColor3 = ACCENTS[1]; sc.CanvasSize = UDim2.new(0,0,0,0); sc.ScrollingDirection = dir; sc.Parent = tabFrame
            return sc
        end
        if typ == "Grid" then
            JL._gridLayouts = JL._gridLayouts or {}
            -- Grid pages are independent, overlapping viewports. Pagination switches
            -- visibility instead of horizontally scrolling a shared canvas.
            local scroll = mkScroll(Enum.ScrollingDirection.Y)
            scroll.ScrollingDirection = Enum.ScrollingDirection.Y
            scroll.ScrollingEnabled = true
            scroll.ElasticBehavior = Enum.ElasticBehavior.Never

            local colCon = Instance.new("Frame")
            colCon.Name = "JLGridPages"
            colCon.Size = UDim2.new(1,-6,0,0)
            colCon.Position = UDim2.new(0,3,0,3)
            colCon.BackgroundTransparency = 1
            colCon.Parent = scroll

            local pager = Instance.new("Frame")
            pager.Name = "GridPager"
            pager.Size = UDim2.new(1,0,0,26)
            pager.Position = UDim2.new(0,0,1,-26)
            pager.BackgroundTransparency = 1
            pager.Visible = false
            pager.Parent = tabFrame
            local pl = Instance.new("UIListLayout")
            pl.FillDirection = Enum.FillDirection.Horizontal
            pl.HorizontalAlignment = Enum.HorizontalAlignment.Center
            pl.VerticalAlignment = Enum.VerticalAlignment.Center
            pl.Padding = UDim.new(0,5)
            pl.SortOrder = Enum.SortOrder.LayoutOrder
            pl.Parent = pager

            local groups, currentGroup = {}, nil
            local currentPage, relayoutQueued = 1, false
            local pageW = math.max(1,unscaleWin(scroll.AbsoluteSize.X)-6)
            local colW = math.max(1,math.floor((pageW-8-math.max(VIS-1,0)*COLGAP)/VIS))
            local chips, pageStatus = {}, nil

            local function numPages() return math.max(1,#groups) end
            local function paintPager()
                for i,ch in ipairs(chips) do
                    local on = i == currentPage
                    ch.BackgroundColor3 = on and ACCENTS[1] or C.btnBg
                    ch.TextColor3 = on and Color3.new(1,1,1) or C.dim
                end
            end
            local function goPage(p)
                local previousPage = currentPage
                local nextPage = math.clamp(math.floor(tonumber(p) or 1),1,numPages())
                if nextPage == previousPage then
                    for i,g in ipairs(groups) do g.frame.Visible = (i == currentPage) end
                    paintPager()
                    return
                end
                currentPage = nextPage
                local oldFrame = groups[previousPage] and groups[previousPage].frame
                local newFrame = groups[nextPage] and groups[nextPage].frame
                if oldFrame and newFrame and animOn then
                    local direction = nextPage > previousPage and 1 or -1
                    local offset = math.clamp(pageW * 0.045, 18, 42) * direction
                    newFrame.Position = UDim2.new(0,offset,0,0)
                    newFrame.Visible = true
                    tw(newFrame,{Position=UDim2.new(0,0,0,0)},.22,Enum.EasingStyle.Quart,Enum.EasingDirection.Out)
                    tw(oldFrame,{Position=UDim2.new(0,-offset,0,0)},.18,Enum.EasingStyle.Quart,Enum.EasingDirection.In)
                    task.delay(.19,function()
                        if currentPage == nextPage and oldFrame.Parent then
                            oldFrame.Visible = false
                            oldFrame.Position = UDim2.new(0,0,0,0)
                        end
                    end)
                else
                    for i,g in ipairs(groups) do
                        g.frame.Visible = (i == currentPage)
                        g.frame.Position = UDim2.new(0,0,0,0)
                    end
                end
                scroll.CanvasPosition = Vector2.new(0,0)
                paintPager()
            end
            local function mkPagerButton(txt,order,fn,wide)
                local b = Instance.new("TextButton")
                b.Size = UDim2.new(0,wide or 24,0,20)
                b.BackgroundColor3 = C.btnBg
                b.BorderSizePixel = 0
                b.AutoButtonColor = false
                b.Text = txt
                b.Font = GB
                b.TextSize = 12
                b.TextColor3 = C.dim
                b.LayoutOrder = order
                b.Parent = pager
                corner(5,b)
                b.MouseButton1Click:Connect(fn)
                return b
            end
            local function rebuildPager()
                for _,c in ipairs(pager:GetChildren()) do
                    if c:IsA("GuiObject") and c ~= pl then c:Destroy() end
                end
                chips = {}
                local np = numPages()
                pager.Visible = #groups > 1
                scroll.Size = pager.Visible and UDim2.new(1,0,1,-30) or UDim2.new(1,0,1,0)
                if not pager.Visible then
                    pageStatus = nil
                    return
                end
                mkPagerButton("‹",0,function() goPage(currentPage-1) end,25)
                for i=1,np do
                    chips[i] = mkPagerButton(tostring(i),i,function() goPage(i) end,22)
                end
                mkPagerButton("›",np+1,function() goPage(currentPage+1) end,25)
                paintPager()
            end
            local function requestRelayout()
                if relayoutQueued then return end
                relayoutQueued = true
                task.defer(function()
                    relayoutQueued = false
                    if tabFrame and tabFrame.Parent then
                        local viewportW = unscaleWin(scroll.AbsoluteSize.X)
                        local nextPageW = math.max(1,viewportW-6)
                        local nextColW = math.max(1,math.floor((nextPageW-8-math.max(VIS-1,0)*COLGAP)/VIS))
                        pageW,colW = nextPageW,nextColW
                        local maxH = 0
                        for index,g in ipairs(groups) do
                            local groupH = 0
                            for ci=1,4 do
                                local col = g.cols[ci]
                                col.F.Visible = ci <= VIS
                                col.F.Size = UDim2.new(0,colW,0,col.F.Size.Y.Offset)
                                col.F.Position = UDim2.new(0,(ci-1)*(colW+COLGAP),0,0)
                                local h = unscaleWin(col.L.AbsoluteContentSize.Y)
                                col.F.Size = UDim2.new(0,colW,0,h)
                                groupH = math.max(groupH,h)
                            end
                            local headerH = g.divider and g.divider.Size.Y.Offset or 0
                            if g.divider then g.divider.Size = UDim2.new(1,0,0,headerH) end
                            g.row.Position = UDim2.new(0,0,0,headerH+(g.divider and 9 or 0))
                            g.row.Size = UDim2.new(1,0,0,groupH)
                            local totalGroupH = headerH+(g.divider and 9 or 0)+groupH
                            g.frame.Size = UDim2.new(1,0,0,totalGroupH)
                            g.frame.Position = UDim2.new(0,0,0,0)
                            maxH = math.max(maxH,totalGroupH)
                        end
                        colCon.Size = UDim2.new(1,-6,0,maxH)
                        scroll.CanvasSize = UDim2.new(0,0,0,maxH+14)
                        rebuildPager()
                        goPage(currentPage)
                    end
                end)
            end
            local function newGroup(options)
                local frame = Instance.new("Frame")
                frame.Name = "JLGridPage"
                frame.Size = UDim2.new(1,0,0,0)
                frame.Position = UDim2.new(0,0,0,0)
                frame.BackgroundTransparency = 1
                frame.Visible = (#groups+1 == currentPage)
                frame.Parent = colCon
                local divider
                if options then
                    divider = makeSectionDivider(frame,options,1,pageW)
                    divider.Position = UDim2.new(0,0,0,0)
                end
                local row = Instance.new("Frame")
                row.Name = "Sections"
                row.Size = UDim2.new(1,0,0,0)
                row.Position = UDim2.new(0,0,0,divider and (divider.Size.Y.Offset+9) or 0)
                row.BackgroundTransparency = 1
                row.Parent = frame
                local g = {frame=frame,divider=divider,row=row,cols={},entries={}}
                for ci=1,4 do
                    local colFrame = Instance.new("CanvasGroup")
                    colFrame.Name = "Column"..ci
                    colFrame.GroupTransparency = 0
                    colFrame.Size = UDim2.new(0,colW,0,0)
                    colFrame.Position = UDim2.new(0,(ci-1)*(colW+COLGAP),0,0)
                    colFrame.BackgroundTransparency = 1
                    colFrame.Parent = row
                    colFrame.Visible = ci <= VIS
                    local layout = Instance.new("UIListLayout")
                    layout.FillDirection = Enum.FillDirection.Vertical
                    layout.Padding = UDim.new(0,8)
                    layout.SortOrder = Enum.SortOrder.LayoutOrder
                    layout.Parent = colFrame
                    layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(requestRelayout)
                    g.cols[ci] = {F=colFrame,L=layout,count=0}
                end
                groups[#groups+1] = g
                currentGroup = g
                requestRelayout()
                return g
            end
            scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(requestRelayout)
            local function ensureGroup()
                if not currentGroup then return newGroup(nil) end
                return currentGroup
            end
            local function resolveCol(c,g)
                local NAMES = {left=1,mid=2,middle=2,center=2,right=VIS}
                if type(c)=="number" then return math.clamp(math.floor(c),1,VIS) end
                if type(c)=="string" then
                    local key=c:lower()
                    return math.clamp(math.floor(tonumber(c) or NAMES[key] or 1),1,VIS)
                end
                local best,bestCount=1,math.huge
                for i=1,VIS do
                    local n=g.cols[i].count
                    if n<bestCount then best,bestCount=i,n end
                end
                return best
            end
            local function addSection(sopts,isMulti)
                sopts=sopts or {}
                local g=ensureGroup()
                local ci=resolveCol(sopts.Column,g)
                local col=g.cols[ci]
                col.count=col.count+1
                local result
                if isMulti then
                    result=makeMultiSection(col.F,sopts,sg,col.count,colW,uiScale,attachTip,hubConfig)
                else
                    result=makeSection(col.F,sopts.Title or "Section",sg,col.count,colW,sopts,uiScale,attachTip,hubConfig)
                end
                if result and result.Panel then
                    local scaler = Instance.new("UIScale")
                    scaler.Scale = 1
                    scaler.Parent = result.Panel
                    g.entries[#g.entries+1] = {Panel=result.Panel,Requested=sopts.Column,Scale=scaler,BaseWidth=colW,BaseHeight=result.Panel.Size.Y.Offset}
                end
                requestRelayout()
                return result
            end
            function Tab:Section(sopts) return addSection(sopts,false) end
            function Tab:MultiSection(sopts) return addSection(sopts,true) end
            function Tab:SectionDivider(options)
                if type(options)=="string" then options={Title=options} end
                return newGroup(options or {})
            end
            JL._gridLayouts[#JL._gridLayouts+1] = function(nextVis,nextColW)
                local previousVis = VIS
                VIS = nextVis
                colW = nextColW
                for _,g in ipairs(groups) do
                    for ci=1,4 do g.cols[ci].count = 0 end
                    for _,entry in ipairs(g.entries) do
                        local panel = entry.Panel
                        if panel and panel.Parent then
                            local oldScale = entry.Scale.Scale
                            if oldScale <= 0 then oldScale = 1 end
                            entry.BaseHeight = panel.Size.Y.Offset / oldScale
                            local target = resolveCol(entry.Requested,g)
                            local col = g.cols[target]
                            col.count = col.count + 1
                            panel.Parent = col.F
                            panel.LayoutOrder = col.count
                            local factor = nextColW / math.max(1,entry.BaseWidth)
                            entry.Scale.Scale = factor
                            panel.Size = UDim2.new(1,0,0,entry.BaseHeight * factor)
                            entry.BaseWidth = nextColW
                        end
                    end
                end
                requestRelayout()
                if nextVis > previousVis then
                    task.delay(.04,function()
                        if not tabFrame or not tabFrame.Parent then return end
                        for _,g in ipairs(groups) do
                            for ci=previousVis+1,nextVis do
                                local col = g.cols[ci]
                                if col and col.F then
                                    local targetX = (ci-1)*(nextColW+COLGAP)
                                    col.F.Visible = true
                                    col.F.GroupTransparency = 1
                                    col.F.Position = UDim2.new(0,targetX+22,0,0)
                                    tw(col.F,{Position=UDim2.new(0,targetX,0,0),GroupTransparency=0},.26,Enum.EasingStyle.Quart,Enum.EasingDirection.Out)
                                end
                            end
                        end
                    end)
                end
            end
            tabScrollers[id] = {cur=function() return currentPage end,go=goPage}
                elseif typ == "Custom" then
        else
            local scroll = mkScroll(Enum.ScrollingDirection.Y)
            local listCon = Instance.new("Frame"); listCon.Size = UDim2.new(0,listW,0,0); listCon.Position = UDim2.new(0,3,0,3); listCon.BackgroundTransparency = 1; listCon.Parent = scroll
            local listL = Instance.new("UIListLayout"); listL.FillDirection = Enum.FillDirection.Vertical; listL.Padding = UDim.new(0,8); listL.SortOrder = Enum.SortOrder.LayoutOrder; listL.Parent = listCon
            listL:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
                local h = listL.AbsoluteContentSize.Y
                listCon.Size = UDim2.new(0,listW,0,h); scroll.CanvasSize = UDim2.new(0,0,0,h + 14)
            end)
            local _sOrd = 0
            function Tab:Section(sopts)
                sopts = sopts or {}; _sOrd = _sOrd + 1
                return makeSection(listCon, sopts.Title or "Section", sg, _sOrd, listW, sopts, uiScale, attachTip, hubConfig)
            end
            function Tab:MultiSection(sopts)
                sopts = sopts or {}; _sOrd = _sOrd + 1
                return makeMultiSection(listCon, sopts, sg, _sOrd, listW, uiScale, attachTip, hubConfig)
            end
            function Tab:SectionDivider(options)
                options = options or {}; _sOrd = _sOrd + 1
                return makeSectionDivider(listCon, options, _sOrd, listW)
            end
        end
        return Tab
    end
    -- ===== Addons: файлы .lua / .txt из папки. Секции и контролы создаются автоматически по пометкам в комментариях =====
    local AM = {list = {}, tab = nil, building = false, booted = false}
    AM.dir = opts.AddonsFolder or "JustLib/Addons"
    -- Addon activation is stored separately from the optional hub config.
    -- This keeps restoration reliable even when Window() is called without opts.Config.
    local AM_STATE_FILE = "JustLib/AddonState.lua"
    AM.savedState = {ManagerEnabled = false, Addons = {}}
    local function amLoadSavedState()
        local state
        if readfile and loadstring then
            local ok, raw = pcall(readfile, AM_STATE_FILE)
            if ok and type(raw) == "string" and raw ~= "" then
                local okFn, fn = pcall(loadstring, raw)
                if okFn and type(fn) == "function" then
                    local okData, data = pcall(fn)
                    if okData and type(data) == "table" then state = data end
                end
            end
        end
        if type(state) == "table" then
            AM.savedState = {
                ManagerEnabled = state.ManagerEnabled == true,
                Addons = type(state.Addons) == "table" and state.Addons or {}
            }
        end
        return AM.savedState
    end
    local function amSaveSavedState()
        if not writefile then return false end
        local ok = pcall(function()
            if makefolder then
                local folderOk, exists = pcall(isfolder, "JustLib")
                if not folderOk or not exists then pcall(makefolder, "JustLib") end
            end
            local entries = {}
            for id, enabled in pairs(AM.savedState.Addons or {}) do
                if type(id) == "string" and enabled == true then
                    entries[#entries + 1] = "[" .. string.format("%q", id) .. "]=true"
                end
            end
            local source = "return {ManagerEnabled=" .. tostring(AM.savedState.ManagerEnabled == true)
                .. ",Addons={" .. table.concat(entries, ",") .. "}}"
            writefile(AM_STATE_FILE, source)
        end)
        return ok
    end
    local function amSetSavedAddon(id, enabled)
        if type(id) ~= "string" or id == "" then return end
        AM.savedState.Addons[id] = enabled == true and true or nil
        amSaveSavedState()
    end
    local ADDON_EXT = {lua = true, txt = true, luau = true}
    local WARN_COL = Color3.fromRGB(255,190,80)
    local ERR_COL = Color3.fromRGB(255,82,82)
    local function amWarnOn() return cfgGet("_addons_warn", true) ~= false end
    local function amFsOK() return readfile and listfiles and isfolder and makefolder end
    local function amEnsureDir()
        if not (isfolder and makefolder) then return false end
        local path = ""
        for part in string.gmatch(AM.dir, "[^/\\]+") do
            path = (path == "") and part or (path .. "/" .. part)
            local ok,ex = pcall(isfolder, path)
            if ok and not ex then pcall(makefolder, path) end
        end
        local ok,ex = pcall(isfolder, AM.dir)
        return ok and ex == true
    end
    local function amTrim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
    local function amCoerce(v)
        if v == "true" then return true elseif v == "false" then return false end
        return tonumber(v) or v
    end
    local function amVerParts(s)
        local t = {}
        for n in tostring(s or ""):gmatch("%d+") do t[#t + 1] = tonumber(n) end
        return t
    end
    local function amVerCmp(a, b) -- >0: a новее b
        local x, y = amVerParts(a), amVerParts(b)
        for i = 1, 2 do -- сравниваем только major.minor: патч-версия (4.0.1) не считается новой
            local p, q = x[i] or 0, y[i] or 0
            if p ~= q then return p > q and 1 or -1 end
        end
        return 0
    end
    local function amShowVer(s) return "v" .. (tostring(s):gsub("^[vV]%s*", "")) end
    -- "Имя" tip="..." notify="..." default=true  /  Имя key=value
    local function amArgs(s)
        s = amTrim(s)
        local o, name = {}, nil
        local q, rest = s:match('^"([^"]*)"%s*(.*)$')
        if not q then q, rest = s:match("^'([^']*)'%s*(.*)$") end
        if q then name = q; s = rest
        elseif s:match("^[%w_]+%s*=") then name = nil
        else
            local pos = s:find("%s[%w_]+%s*=")
            if pos then name = s:sub(1, pos - 1); s = s:sub(pos + 1) else name = s; s = "" end
        end
        s = s:gsub('([%w_]+)%s*=%s*"([^"]*)"', function(k, v) o[k:lower()] = v; return "" end)
        s = s:gsub("([%w_]+)%s*=%s*'([^']*)'", function(k, v) o[k:lower()] = v; return "" end)
        for k, v in s:gmatch("([%w_]+)%s*=%s*([^%s]+)") do o[k:lower()] = amCoerce(v) end
        if name and name ~= "" then o.name = amTrim(name) end
        return o
    end
    local CTRL_KINDS = {toggle = true, button = true, slider = true, dropdown = true, input = true, label = true, divider = true}
    local NUMERIC_MODS = {default = true, min = true, max = true, step = true}
    local function amModernMeta(src, fallback)
        local info = src:match("Info%s*=%s*{(.-)}") or ""
        local function field(key)
            return info:match(key .. "%s*=%s*[\"']([^\"']*)[\"']")
        end
        return {
            name = field("Name") or fallback or "Addon",
            author = field("Author"),
            version = field("Version"),
            desc = field("Description"),
            image = field("Image") or field("Thumbnail") or field("IconAsset"),
            lib = field("Library"),
        }
    end
    local function amParse(src)
        local meta, ctrls, notes = {}, {}, {}
        local pending, libLine
        local n = 0
        for line in (src .. "\n"):gmatch("([^\n]*)\n") do
            n = n + 1
            line = line:gsub("\r$", "")
            local key, rest = line:match("^%s*%-%-@([%w_]+)%s*(.-)%s*$")
            if key then
                key = key:lower()
                if key == "name" then meta.name = rest
                elseif key == "author" then meta.author = rest
                elseif key == "version" then meta.version = rest
                elseif key == "lib" or key == "requires" or key == "target" or key == "jl" then meta.lib = rest
                elseif key == "description" or key == "desc" then meta.desc = rest
                elseif key == "image" or key == "thumbnail" or key == "iconasset" then meta.image = rest
                elseif CTRL_KINDS[key] then
                    if pending then notes[#notes + 1] = "line " .. pending.line .. ": --@" .. pending.kind .. " has no function below it"; pending = nil end
                    local isStatic = (key == "label" or key == "divider")
                    local c = {kind = key, o = isStatic and {name = rest} or amArgs(rest), line = n}
                    if isStatic then ctrls[#ctrls + 1] = c else pending = c end
                elseif pending then
                    if key == "tooltip" then key = "tip" end
                    if NUMERIC_MODS[key] then pending.o[key] = amCoerce(rest) else pending.o[key] = rest end
                end
            else
                local v = line:match('^%s*local%s+Version%s*=%s*["\']([^"\']+)["\']') or line:match('^%s*Version%s*=%s*["\']([^"\']+)["\']')
                if v and not libLine then libLine = v end
                if pending then
                    local fname = line:match("^%s*local%s+function%s+([%w_]+)") or line:match("^%s*function%s+([%w_]+)%s*%(")
                        or line:match("^%s*local%s+([%w_]+)%s*=%s*function") or line:match("^%s*([%w_]+)%s*=%s*function")
                    if fname then
                        pending.fn = fname
                        if not pending.o.name then pending.o.name = fname end
                        ctrls[#ctrls + 1] = pending; pending = nil
                    elseif line:match("%S") and not line:match("^%s*%-%-") then
                        notes[#notes + 1] = "line " .. pending.line .. ": --@" .. pending.kind .. " must be followed by a function"
                        pending = nil
                    end
                end
            end
        end
        if pending then notes[#notes + 1] = "line " .. pending.line .. ": --@" .. pending.kind .. " has no function below it" end
        meta.lib = (meta.lib and meta.lib ~= "") and meta.lib or libLine
        return meta, ctrls, notes
    end
    -- добавляем в конец файла строки, которые отдают отмеченные функции библиотеке (работает и для local function)
    local function amBuildCode(src, ctrls)
        local names, seen = {}, {}
        for _, c in ipairs(ctrls) do
            if c.fn and not seen[c.fn] then seen[c.fn] = true; names[#names + 1] = string.format("__JLA.fn[%q] = %s", c.fn, c.fn) end
        end
        local body = src
        if #names > 0 then
            local lines = {}
            for line in (src .. "\n"):gmatch("([^\n]*)\n") do lines[#lines + 1] = line end
            local at
            for i = #lines, 1, -1 do
                local l = lines[i]
                if l:match("%S") and not l:match("^%s*%-%-") then
                    if l:match("^%s*return[%s%(%{\"'%[]") or l:match("^%s*return%s*$") then at = i end
                    break
                end
            end
            local footer = table.concat(names, "\n")
            if at then table.insert(lines, at, footer); body = table.concat(lines, "\n")
            else body = src .. "\n" .. footer .. "\n" end
        end
        return "local Addon, __JLA = ...; " .. body
    end

    function AM.scan()
        AM.list = {}; AM.fsNote = nil
        if not amFsOK() then AM.fsNote = "Your executor does not support the file functions needed for Addons"; return end
        if not amEnsureDir() then AM.fsNote = "Could not open the folder " .. AM.dir; return end
        local ok,files = pcall(listfiles, AM.dir)
        if not ok or type(files) ~= "table" then AM.fsNote = "Could not read the folder " .. AM.dir; return end
        table.sort(files, function(x, y) return tostring(x):lower() < tostring(y):lower() end)
        local used = {}
        for _, p in ipairs(files) do
            local base, ext = tostring(p):match("([^\\/]+)%.(%w+)$")
            if base and ext and ADDON_EXT[ext:lower()] then
                local okr, src = pcall(readfile, p)
                if okr and type(src) == "string" and #src > 0 and #src < 600000 then
                    local id = base:lower():gsub("[^%w]+", "_")
                    local baseId, k = id, 1
                    while used[id] do k = k + 1; id = baseId .. k end
                    used[id] = true
                    src = src:gsub("^\239\187\191", "")
                    local packageSource = src:gsub("^\239\187\191", "")
                    local firstCode = packageSource:gsub("^%s*%-%-%[%[.-%]%]%s*", "", 1)
                    local modern = firstCode:match("^%s*return%s*{") ~= nil
                    local meta, ctrls, notes
                    if modern then meta, ctrls, notes = amModernMeta(src, base), {}, {}
                    else meta, ctrls, notes = amParse(src) end
                    if not meta.name or meta.name == "" then meta.name = base end
                    local a = {id = id, file = base .. "." .. ext, src = src, meta = meta, ctrls = ctrls, notes = notes, modern = modern, loaded = false, keeps = {}, unload = {}}
                    for _, entry in ipairs(AM.catalog or {}) do
                        if entry.file and tostring(entry.file):lower() == tostring(a.file):lower() then
                            a.catalogId = entry.id
                            a.builtin = entry.builtin == true
                            break
                        end
                    end
                    if meta.lib and meta.lib ~= "" then
                        local cmp = amVerCmp(JL.Version, meta.lib)
                        a.outdated = cmp > 0; a.needsNewer = cmp < 0
                    end
                    AM.list[#AM.list + 1] = a
                end
            end
        end
    end

    local function amSetErr(a, msg)
        a.err = msg
        JL:Notify({Title = a.meta.name, Desc = msg, Type = "Error", Duration = 5})
        if a.sec then
            pcall(function()
                if not a.errCtl then a.errCtl = a.sec:Label({Text = "", Color = ERR_COL}) end
                a.errCtl:Set("⚠ " .. msg); a.errCtl:SetHidden(false)
            end)
        end
    end
    local function amClearErr(a)
        a.err = nil
        if a.errCtl then pcall(function() a.errCtl:SetHidden(true) end) end
    end
    local function amFire(a, c, value)
        local n = c.o.notify
        if n == nil or n == false or c.kind == "slider" then return end
        local text
        if n == true then
            text = (c.kind == "toggle") and (c.name .. (value and " enabled" or " disabled")) or c.name
        else
            text = tostring(n)
            text = text:gsub("{state}", function() return value and "On" or "Off" end)
            text = text:gsub("{value}", function() return tostring(value) end)
            text = text:gsub("{name}", function() return c.name end)
        end
        local t = tostring(c.o.ntype or "Info"); t = t:sub(1, 1):upper() .. t:sub(2):lower()
        if t ~= "Success" and t ~= "Warn" and t ~= "Error" then t = "Info" end
        JL:Notify({Title = a.meta.name, Desc = text, Type = t, Duration = 3})
    end
    local function amCall(a, c, ...)
        local f = a.store and a.store.fn and a.store.fn[c.fn]
        if type(f) ~= "function" then
            amSetErr(a, "Function '" .. tostring(c.fn) .. "' was not found (define it at the top level of the file)")
            return false
        end
        local ok, err = pcall(f, ...)
        if not ok then amSetErr(a, tostring(c.name) .. ": " .. tostring(err)); return false end
        return true
    end
    local function amClean(a)
        for i = #a.keeps, 1, -1 do
            local x = a.keeps[i]
            pcall(function()
                local t = typeof(x)
                if t == "RBXScriptConnection" then x:Disconnect()
                elseif t == "Instance" then x:Destroy()
                elseif t == "function" then x()
                elseif t == "thread" then pcall(task.cancel, x)
                elseif t == "table" then
                    if x.Destroy then x:Destroy() elseif x.Disconnect then x:Disconnect() end
                end
            end)
        end
        a.keeps = {}
    end
    -- объект Addon, доступный коду аддона
    local function amApi(a)
        local api = {Name = a.meta.name, Id = a.id, Library = JL, LibVersion = JL.Version, Window = Win}
        local function dual(f) return function(x, ...) if x == api then return f(...) end return f(x, ...) end end
        api.Notify = dual(function(msg, typ, title)
            if type(msg) == "table" then JL:Notify(msg)
            else JL:Notify({Title = title or a.meta.name, Desc = tostring(msg), Type = typ or "Info", Duration = 3}) end
        end)
        api.Keep = dual(function(x) a.keeps[#a.keeps + 1] = x; return x end)
        api.OnUnload = dual(function(fn) if type(fn) == "function" then a.unload[#a.unload + 1] = fn end end)
        api.Save = dual(function(k, v) cfgSet("addon." .. a.id .. ".data." .. tostring(k), v) end)
        api.Load = dual(function(k, d) return cfgGet("addon." .. a.id .. ".data." .. tostring(k), d) end)
        local function addControl(kind, options)
            options = type(options) == "table" and options or {Name = tostring(options or "")}
            a.modernControlIndex = (a.modernControlIndex or 0) + 1
            local index = a.modernControlIndex
            local c = a.ctrls[index]
            if c then
                c.o = options
                c.name = tostring(options.Name or options.Title or kind)
                if c.ui then return c.ui end
            else
                local name = tostring(options.Name or options.Title or kind)
                c = {kind = kind:lower(), name = name, o = options, state = options.Default}
                a.ctrls[index] = c
            end
            -- Init may run before the addon details panel creates its widget section.
            -- Keep the control definition and build its UI when that section becomes available.
            if not a.sec then return nil end
            local name = c.name
            local b = {
                Name = name, Tooltip = options.Tooltip, Flag = "addon." .. a.id .. "." .. tostring(index),
                Default = options.Default, NoSave = true, Locked = not a.loaded,
                LockedTitle = a.meta.name, LockedMessage = "Enable the addon first",
                Callback = function(value)
                    c.state = value
                    if not a.loaded or type(c.o.Callback) ~= "function" then return end
                    local ok, err = pcall(c.o.Callback, value)
                    if not ok then amSetErr(a, name .. ": " .. tostring(err)) end
                end
            }
            if options.Icon then b.Icon = options.Icon end
            if kind == "Toggle" then
                c.ui = a.sec:Toggle(b)
            elseif kind == "Button" then
                b.Callback = function()
                    if not a.loaded or type(c.o.Callback) ~= "function" then return end
                    local ok, err = pcall(c.o.Callback)
                    if not ok then amSetErr(a, name .. ": " .. tostring(err)) end
                end
                c.ui = a.sec:Button(b)
            elseif kind == "Slider" then
                b.Min = tonumber(options.Min) or 0; b.Max = tonumber(options.Max) or 100
                b.Step = tonumber(options.Step) or 1
                c.ui = a.sec:Slider(b)
            elseif kind == "Dropdown" then
                b.Options = options.Values or options.Options or {}
                b.MultiSelect = options.MultiSelect == true
                c.ui = a.sec:Dropdown(b)
            elseif kind == "Input" then
                b.Placeholder = options.Placeholder
                c.ui = a.sec:Input(b)
            elseif kind == "Label" then
                c.ui = a.sec:Label({Text = tostring(options.Text or options.Name or "")})
            elseif kind == "Divider" then
                c.ui = a.sec:Divider({Label = tostring(options.Text or options.Name or "")})
            end
            return c.ui
        end
        api.Toggle = dual(function(o) return addControl("Toggle", o) end)
        api.Button = dual(function(o) return addControl("Button", o) end)
        api.Slider = dual(function(o) return addControl("Slider", o) end)
        api.Dropdown = dual(function(o) return addControl("Dropdown", o) end)
        api.Input = dual(function(o) return addControl("Input", o) end)
        api.Label = dual(function(o) return addControl("Label", o) end)
        api.Divider = dual(function(o) return addControl("Divider", o) end)
        api.TopbarButton = dual(function(options)
            options = type(options) == "table" and options or {}
            local button = Instance.new("TextButton")
            button.Name = "JLAddonTopbar_" .. tostring(a.id)
            button.Size = UDim2.new(0,28,0,28)
            button.Position = UDim2.new(1,-(PADIN + 102 + 132 + 34),0,5)
            button.BackgroundColor3 = C.panel
            button.BorderSizePixel = 0
            button.AutoButtonColor = false
            button.Text = tostring(options.Text or ">_")
            button.Font = GB
            button.TextSize = 12
            button.TextColor3 = C.txt
            button.Parent = win
            button.Visible = not (AM.panel and AM.panel.Visible)
            button.ZIndex = 80
            corner(8,button); stroke(C.border,1,button)
            button.MouseEnter:Connect(function() if not touchLast() then tw(button,{BackgroundColor3=C.btnHov},.1) end end)
            button.MouseLeave:Connect(function() tw(button,{BackgroundColor3=C.panel},.1) end)
            local connection = button.MouseButton1Click:Connect(function()
                if not a.loaded then return end
                if type(options.Callback) == "function" then
                    local ok, err = pcall(options.Callback, button)
                    if not ok then amSetErr(a, tostring(err)) end
                end
            end)
            a.keeps[#a.keeps + 1] = connection
            a.keeps[#a.keeps + 1] = button
            return button
        end)
        return api
    end

    local amSetCardState

    function AM.enable(a)
        if a.loaded then return true end
        local fn, err = loadstring(amBuildCode(a.src, a.ctrls), "=Addon_" .. a.id)
        if not fn then amSetErr(a, "Syntax error: " .. tostring(err)); return false end
        amClearErr(a)
        a.keeps = {}; a.unload = {}; a.store = {fn = {}}
        local api = amApi(a)
        a.api = api
        if a.modern then
            local ok, definition = pcall(fn, api, a.store)
            if not ok then amClean(a); a.store = nil; amSetErr(a, tostring(definition)); return false end
            if type(definition) ~= "table" then amClean(a); a.store = nil; amSetErr(a, "Addon file must return a table"); return false end
            local info = type(definition.Info) == "table" and definition.Info or {}
            a.meta.name = tostring(info.Name or a.meta.name)
            a.meta.author = info.Author and tostring(info.Author) or nil
            a.meta.version = info.Version and tostring(info.Version) or nil
            a.meta.desc = info.Description and tostring(info.Description) or nil
            a.meta.lib = info.Library and tostring(info.Library) or nil
            api.Name = a.meta.name
            if a.meta.author or a.meta.version then
                local details = {}
                if a.meta.author then details[#details + 1] = "by " .. a.meta.author end
                if a.meta.version then details[#details + 1] = amShowVer(a.meta.version) end
                pcall(function() a.sec:Label({Text = table.concat(details, "  ·  ")}) end)
            end
            if type(definition.Init) ~= "function" then amClean(a); a.store = nil; amSetErr(a, "Addon table must contain an Init function"); return false end
            a.loaded = true
            a.modernControlIndex = 0
            local initOk, initErr = pcall(definition.Init, api)
            if not initOk then
                a.loaded = false; amClean(a); a.store = nil
                amSetErr(a, "Init: " .. tostring(initErr)); return false
            end
            if a.meta.desc and a.meta.desc ~= "" then pcall(function() a.sec:Label({Text = a.meta.desc, Color = C.txt}) end) end
        else
            local runErr
            a.thread = trackedSpawn(function()
                local ok, e = pcall(fn, api, a.store)
                if not ok then runErr = tostring(e) end
            end)
            if runErr then
                amClean(a); a.store = nil; a.thread = nil
                amSetErr(a, runErr)
                return false
            end
            a.loaded = true
        end
        for _, c in ipairs(a.ctrls) do
            if c.ui and c.ui.SetLocked then pcall(function() c.ui:SetLocked(false) end) end
        end
        -- применяем текущие значения (включённые тоглы, слайдеры, списки)
        for _, c in ipairs(a.ctrls) do
            if c.fn then
                if c.kind == "toggle" then if c.state then amCall(a, c, true) end
                elseif c.kind == "slider" or c.kind == "dropdown" then if c.state ~= nil then amCall(a, c, c.state) end
                elseif c.kind == "input" then if c.state and c.state ~= "" then amCall(a, c, c.state) end end
            end
        end
        if amWarnOn() and (a.outdated or a.needsNewer) then
            local msg = a.outdated
                and ("Made for JustLib " .. amShowVer(a.meta.lib) .. ", you have " .. amShowVer(JL.Version) .. ". It may not work correctly.")
                or ("Needs JustLib " .. amShowVer(a.meta.lib) .. " or newer, you have " .. amShowVer(JL.Version) .. ". It may not work correctly.")
            JL:Notify({Title = a.meta.name, Desc = msg, Type = "Warn", Duration = 5})
        end
        amSetCardState(a, true)
        -- Every successfully enabled addon must survive a hub restart.
        cfgSet("_addon_enabled_" .. a.id, true)
        AM.savedState.ManagerEnabled = true
        amSetSavedAddon(a.id, true)
        amSaveSavedState()
        return true
    end

    function AM.disable(a, skipUI)
        if not a.loaded then return end
        a.loaded = false
        amSetCardState(a, false)
        for _, c in ipairs(a.ctrls) do
            if c.fn and c.kind == "toggle" and c.state then
                local f = a.store and a.store.fn and a.store.fn[c.fn]
                if type(f) == "function" then pcall(f, false) end
            elseif a.modern and c.kind == "toggle" and c.state and c.o and type(c.o.Callback) == "function" then
                pcall(c.o.Callback, false)
                c.state = false
                pcall(function() if c.ui then c.ui:Set(false) end end)
            end
        end
        for i = #a.unload, 1, -1 do pcall(a.unload[i]) end
        a.unload = {}
        amClean(a)
        if a.thread then pcall(task.cancel, a.thread); a.thread = nil end
        a.store = nil
        if skipUI then return end
        for _, c in ipairs(a.ctrls) do
            pcall(function()
                if c.kind == "toggle" and c.ui and c.state then c.ui:Set(false); c.state = false end
                if c.ui and c.ui.SetLocked then c.ui:SetLocked(true) end
            end)
        end
    end

    function AM.disableAll(skipUI)
        for _, a in ipairs(AM.list) do
            if a.loaded then
                if a.enableCtl and not skipUI then pcall(function() a.enableCtl:Set(false) end) end
                AM.disable(a, skipUI)
            end
        end
    end

    local function amBuildControl(a, sec, c)
        local o = c.o
        local nm = tostring(o.name or c.fn or c.kind)
        c.name = nm
        if c.kind == "label" then c.ui = sec:Label({Text = nm, Tooltip = o.tip and tostring(o.tip) or nil}); return end
        if c.kind == "divider" then c.ui = sec:Divider({Label = (nm ~= "" and nm or nil)}); return end
        local flag = "addon." .. a.id .. "." .. tostring(c.fn or (c.kind .. c.line))
        local b = {
            Name = nm, Tooltip = o.tip and tostring(o.tip) or nil, NoSave = true,
            Locked = true, LockedTitle = a.meta.name, LockedMessage = "Enable the addon first",
        }
        if o.icon then b.Icon = tostring(o.icon) end
        local function run(...)
            if AM.building or not a.loaded then return false end
            return amCall(a, c, ...)
        end
        if c.kind == "toggle" then
            b.Flag = flag; b.Default = (o.default == true)
            c.state = cfgGet(flag, b.Default) == true
            b.Callback = function(v) c.state = v; if run(v) then amFire(a, c, v) end end
            c.ui = sec:Toggle(b)
        elseif c.kind == "button" then
            b.Callback = function() if run() then amFire(a, c, true) end end
            c.ui = sec:Button(b)
        elseif c.kind == "slider" then
            b.Flag = flag
            b.Min = tonumber(o.min) or 0; b.Max = tonumber(o.max) or 100; b.Step = tonumber(o.step) or 1
            b.Default = tonumber(o.default) or b.Min
            if o.suffix then b.Suffix = tostring(o.suffix) end
            c.state = tonumber(cfgGet(flag, b.Default)) or b.Default
            b.Callback = function(v) c.state = v; run(v) end
            c.ui = sec:Slider(b)
        elseif c.kind == "dropdown" then
            local list = {}
            for part in tostring(o.options or ""):gmatch("[^,]+") do list[#list + 1] = amTrim(part) end
            b.Flag = flag; b.Options = list; b.MultiSelect = (o.multi == true)
            if o.default ~= nil then b.Default = tostring(o.default) end
            c.state = cfgGet(flag, b.Default)
            b.Callback = function(v) c.state = v; if run(v) then amFire(a, c, v) end end
            c.ui = sec:Dropdown(b)
        elseif c.kind == "input" then
            b.Flag = flag
            if o.placeholder then b.Placeholder = tostring(o.placeholder) end
            c.state = tostring(cfgGet(flag, o.default ~= nil and tostring(o.default) or "") or "")
            b.Callback = function(v) c.state = v; if run(v) then amFire(a, c, v) end end
            c.ui = sec:Input(b)
        end
    end

    local function amSafeFileName(name)
        local s = tostring(name or "Addon"):gsub("[^%w%-%_ ]", ""):gsub("%s+", "_"):gsub("_+", "_")
        s = s:gsub("^[_%-]+", ""):gsub("[_%-]+$", "")
        if s == "" then s = "Addon" end
        return s:sub(1, 48)
    end

    local function amOpenImport()
        if not AM.panel or AM.importGui then return end
        local overlay = Instance.new("TextButton")
        overlay.Name = "AddonImportOverlay"; overlay.Size = UDim2.new(1,0,1,0)
        overlay.BackgroundColor3 = Color3.new(0,0,0); overlay.BackgroundTransparency = 0.35
        overlay.BorderSizePixel = 0; overlay.Text = ""; overlay.AutoButtonColor = false
        overlay.ZIndex = 120; overlay.Parent = AM.panel
        local panel = Instance.new("Frame")
        panel.Name = "AddonImportPanel"; panel.AnchorPoint = Vector2.new(0.5,0.5)
        panel.Position = UDim2.new(0.5,0,0.5,0); panel.Size = UDim2.new(1,-24,0,360)
        panel.BackgroundColor3 = C.panel; panel.BorderSizePixel = 0; panel.ZIndex = 121; panel.Parent = overlay
        corner(10,panel); stroke(C.border,1,panel)
        newTxt({Parent=panel,Text="Install Addon",Font=GB,Size=15,Color=C.txt,Sz=UDim2.new(1,-56,0,24),Pos=UDim2.new(0,14,0,12),Z=123})
        newTxt({Parent=panel,Text="Paste one complete Lua addon file below",Font=GM,Size=10,Color=C.dim,Sz=UDim2.new(1,-28,0,18),Pos=UDim2.new(0,14,0,38),Z=123})
        local close = Instance.new("TextButton")
        close.Size = UDim2.new(0,30,0,30); close.Position = UDim2.new(1,-40,0,8)
        close.BackgroundColor3 = C.btnBg; close.BorderSizePixel = 0; close.Text = "×"
        close.Font = GB; close.TextSize = 20; close.TextColor3 = C.txt; close.ZIndex = 124; close.Parent = panel
        corner(7,close)
        local editor = Instance.new("TextBox")
        editor.Name = "AddonCode"; editor.Size = UDim2.new(1,-28,1,-112)
        editor.Position = UDim2.new(0,14,0,66); editor.BackgroundColor3 = C.pHdr
        editor.BorderSizePixel = 0; editor.ClearTextOnFocus = false; editor.MultiLine = true
        editor.TextWrapped = false; editor.TextXAlignment = Enum.TextXAlignment.Left
        editor.TextYAlignment = Enum.TextYAlignment.Top; editor.Font = Enum.Font.Code
        editor.TextSize = 12; editor.TextColor3 = C.txt; editor.PlaceholderColor3 = C.dim
        editor.PlaceholderText = "return {\n    Info = {\n        Name = \"My Addon\",\n        Author = \"Your name\",\n        Version = \"1.0\",\n        Description = \"Addon description\"\n    },\n    Init = function(Addon)\n        Addon:Toggle({\n            Name = \"Example toggle\",\n            Default = false,\n            Callback = function(value)\n                print(value)\n            end\n        })\n    end\n}"
        editor.Text = ""; editor.ZIndex = 123; editor.Parent = panel
        corner(7,editor); stroke(C.border,1,editor)
        local status = newTxt({Parent=panel,Text="Only install code from authors you trust.",Font=GM,Size=10,Color=WARN_COL,Sz=UDim2.new(1,-150,0,26),Pos=UDim2.new(0,14,1,-38),Z=123})
        local install = Instance.new("TextButton")
        install.Size = UDim2.new(0,116,0,30); install.Position = UDim2.new(1,-130,1,-42)
        install.BackgroundColor3 = ACCENTS[1]; install.BorderSizePixel = 0; install.Text = "Install"
        install.Font = GB; install.TextSize = 12; install.TextColor3 = Color3.new(1,1,1)
        install.ZIndex = 84; install.Parent = panel; corner(7,install)
        local function closeImport()
            AM.importGui = nil
            if overlay then overlay:Destroy() end
        end
        close.MouseButton1Click:Connect(closeImport)
        overlay.MouseButton1Click:Connect(function() end)
        install.MouseButton1Click:Connect(function()
            local code = editor.Text or ""
            if code:gsub("%s","") == "" then
                status.Text = "Paste the addon source first."; status.TextColor3 = ERR_COL
                return
            end
            if not (writefile and loadstring and amFsOK() and amEnsureDir()) then
                status.Text = "Executor file or compiler support is missing."; status.TextColor3 = ERR_COL
                return
            end
            local modern = code:match("^%s*return%s*{") ~= nil
            local meta, ctrls, notes
            if modern then meta, ctrls, notes = amModernMeta(code, "New Addon"), {}, {}
            else meta, ctrls, notes = amParse(code) end
            if not modern and (not meta.name or amTrim(meta.name) == "") then
                status.Text = "Missing required metadata: --@name"; status.TextColor3 = ERR_COL
                return
            end
            if #notes > 0 then
                status.Text = "Fix addon directives: " .. tostring(notes[1]); status.TextColor3 = ERR_COL
                return
            end
            local compile, syntaxErr = loadstring(amBuildCode(code, ctrls), "=Addon_Import_Check")
            if not compile then
                status.Text = "Lua syntax error: " .. tostring(syntaxErr); status.TextColor3 = ERR_COL
                return
            end
            local base = amSafeFileName(meta.name)
            local path, suffix = AM.dir .. "/" .. base .. ".lua", 1
            while isfile and isfile(path) do
                suffix = suffix + 1
                path = AM.dir .. "/" .. base .. "_" .. tostring(suffix) .. ".lua"
            end
            if not isfile then
                local listedOk, listed = pcall(listfiles, AM.dir)
                if not listedOk or type(listed) ~= "table" then
                    status.Text = "Could not check for an existing filename."; status.TextColor3 = ERR_COL
                    return
                end
                local taken = {}
                for _, item in ipairs(listed) do taken[tostring(item):lower()] = true end
                while taken[path:lower()] do
                    suffix = suffix + 1
                    path = AM.dir .. "/" .. base .. "_" .. tostring(suffix) .. ".lua"
                end
            end
            local wrote, writeErr = pcall(writefile, path, code)
            if not wrote then
                status.Text = "Could not save addon: " .. tostring(writeErr); status.TextColor3 = ERR_COL
                return
            end
            closeImport()
            AM.refresh()
            JL:Notify({Title="Addon Installed",Desc=meta.name .. " was added to your library.",Type="Success",Duration=4})
        end)
        AM.importGui = overlay
    end

    amSetCardState = function(a, enabled)
        if not a then return end
        local badge = a.cardBadge
        if badge and badge.Parent then
            badge.Text = enabled and "ENABLED" or "DISABLED"
            badge.TextColor3 = enabled and Color3.fromRGB(110,220,160) or C.dim
            badge.BackgroundColor3 = enabled and Color3.fromRGB(35,75,58) or C.btnBg
        end
        local cardAccent = a.cardAccent
        if cardAccent and cardAccent.Parent then
            cardAccent.BackgroundColor3 = enabled and Color3.fromRGB(95,205,145) or ACCENTS[1]
        end
        local cardAccent = a.cardAccent
        if cardAccent and cardAccent.Parent then
            cardAccent.BackgroundColor3 = enabled and Color3.fromRGB(95,205,145) or ACCENTS[1]
        end
        local toggle = a.enableButton
        if toggle and toggle.Parent then
            toggle.Text = enabled and "●  Enabled" or "○  Enable Addon"
            toggle.BackgroundColor3 = enabled and Color3.fromRGB(35,75,58) or C.btnBg
            toggle.TextColor3 = enabled and Color3.fromRGB(125,230,170) or C.txt
        end
    end

    local function amUiText(parent, text, size, color, height, order, font)
        local label = Instance.new("TextLabel")
        label.BackgroundTransparency = 1
        label.BorderSizePixel = 0
        label.Size = UDim2.new(1,0,0,height or 18)
        label.Font = font or GM
        label.Text = tostring(text or "")
        label.TextSize = size or 10
        label.TextColor3 = color or C.txt
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.TextYAlignment = Enum.TextYAlignment.Center
        label.TextWrapped = true
        label.LayoutOrder = order or 1
        label.Parent = parent
        return label
    end

    local function amUiButton(parent, text, order, callback, accent)
        local b = Instance.new("TextButton")
        b.Size = UDim2.new(1,0,0,34)
        b.BackgroundColor3 = accent or C.btnBg
        b.BorderSizePixel = 0
        b.AutoButtonColor = false
        b.Text = tostring(text or "")
        b.Font = GB
        b.TextSize = 10
        b.TextColor3 = C.txt
        b.LayoutOrder = order or 1
        b.Parent = parent
        corner(8,b)
        stroke(C.border,1,b)
        b.MouseEnter:Connect(function()
            if not touchLast() then tw(b,{BackgroundColor3=C.btnHov},0.1) end
        end)
        b.MouseLeave:Connect(function()
            if not b.Parent then return end
            local restoreColor = accent or C.btnBg
            local restoreText = C.txt
            if b.Name == "DiscoverTab" then
                local active = AM.activeView == "Discover"
                restoreColor = active and ACCENTS[1] or C.pHdr
                restoreText = active and Color3.new(1,1,1) or C.dim
            elseif b.Name == "InstalledTab" then
                local active = AM.activeView == "Installed"
                restoreColor = active and ACCENTS[1] or C.pHdr
                restoreText = active and Color3.new(1,1,1) or C.dim
            end
            tw(b,{BackgroundColor3=restoreColor,TextColor3=restoreText},0.1)
        end)
        b.MouseButton1Click:Connect(function()
            if callback then callback() end
        end)
        return b
    end

    local function amUiCard(parent, order, accent)
        local card = Instance.new("Frame")
        card.Name = "AddonCard"
        card.Size = UDim2.new(1,-16,0,0)
        card.AutomaticSize = Enum.AutomaticSize.Y
        card.BackgroundColor3 = C.pHdr
        card.BorderSizePixel = 0
        card.LayoutOrder = order or 1
        card.Parent = parent
        corner(12,card)
        stroke(C.border,1,card)
        local body = Instance.new("Frame")
        body.Name = "CardContent"
        body.Size = UDim2.new(1,-32,0,0)
        body.Position = UDim2.new(0,16,0,10)
        body.AutomaticSize = Enum.AutomaticSize.Y
        body.BackgroundTransparency = 1
        body.Parent = card
        local layout = Instance.new("UIListLayout")
        layout.FillDirection = Enum.FillDirection.Vertical
        layout.SortOrder = Enum.SortOrder.LayoutOrder
        layout.Padding = UDim.new(0,7)
        layout.Parent = body
        local padding = Instance.new("UIPadding")
        padding.PaddingBottom = UDim.new(0,10)
        padding.Parent = body
        return card, body, nil
    end

    local function amBuildCard(a, parent, order)
        local card, body = amUiCard(parent, order, ACCENTS[1])
        a.card = card
        local head = Instance.new("Frame")
        head.Name = "AddonHeader"
        head.Size = UDim2.new(1,0,0,34)
        head.BackgroundTransparency = 1
        head.LayoutOrder = 1
        head.Parent = body

        local title = Instance.new("TextLabel")
        title.Name = "AddonName"
        title.BackgroundTransparency = 1
        title.Size = UDim2.new(1,-104,1,0)
        title.Font = GB
        title.Text = tostring(a.meta.name or a.file)
        title.TextSize = 14
        title.TextColor3 = C.txt
        title.TextXAlignment = Enum.TextXAlignment.Left
        title.TextYAlignment = Enum.TextYAlignment.Center
        title.TextTruncate = Enum.TextTruncate.AtEnd
        title.Parent = head

        local badge = Instance.new("TextLabel")
        badge.Name = "AddonStatus"
        badge.AnchorPoint = Vector2.new(1,0.5)
        badge.Position = UDim2.new(1,0,0.5,0)
        badge.Size = UDim2.new(0,94,0,22)
        badge.BackgroundColor3 = C.btnBg
        badge.BorderSizePixel = 0
        badge.Font = GB
        badge.Text = "DISABLED"
        badge.TextSize = 8
        badge.TextColor3 = C.dim
        badge.Parent = head
        corner(7,badge)
        a.cardBadge = badge
        a.cardAccent = nil

        local meta = {}
        if a.meta.author and a.meta.author ~= "" then meta[#meta+1] = "by " .. tostring(a.meta.author) end
        if a.meta.version and a.meta.version ~= "" then meta[#meta+1] = amShowVer(a.meta.version) end
        meta[#meta+1] = tostring(a.file)
        local metaLabel = amUiText(body,table.concat(meta,"   ·   "),9,C.dim,16,2,GM)
        metaLabel.Name = "AddonMetadata"

        if a.meta.desc and a.meta.desc ~= "" then
            local desc = tostring(a.meta.desc)
            local h = math.max(28,fitH(desc,10,GM,math.max(180,parent.AbsoluteSize.X-58),18,8))
            local descLabel = amUiText(body,desc,10,C.txt,h,3,GM)
            descLabel.Name = "AddonDescription"
            descLabel.TextYAlignment = Enum.TextYAlignment.Top
        end

        if amWarnOn() then
            local warning
            if a.outdated then
                warning = "Made for JustLib " .. amShowVer(a.meta.lib) .. " (you have " .. amShowVer(JL.Version) .. "). It may not work correctly."
            elseif a.needsNewer then
                warning = "Needs JustLib " .. amShowVer(a.meta.lib) .. " or newer (you have " .. amShowVer(JL.Version) .. ")."
            end
            if warning then
                local w = amUiText(body,"⚠  "..warning,9,WARN_COL,fitH(warning,9,GM,math.max(180,parent.AbsoluteSize.X-58),16,8),4,GM)
                w.TextYAlignment = Enum.TextYAlignment.Top
            end
        end
        for _,note in ipairs(a.notes) do
            local w = amUiText(body,"⚠  "..tostring(note),9,WARN_COL,fitH(note,9,GM,math.max(180,parent.AbsoluteSize.X-58),16,8),5,GM)
            w.TextYAlignment = Enum.TextYAlignment.Top
        end

        local settingsHead = Instance.new("Frame")
        settingsHead.Name = "SettingsHeader"
        settingsHead.Size = UDim2.new(1,0,0,20)
        settingsHead.BackgroundTransparency = 1
        settingsHead.LayoutOrder = 6
        settingsHead.Parent = body
        local settingsTitle = Instance.new("TextLabel")
        settingsTitle.BackgroundTransparency = 1
        settingsTitle.Size = UDim2.new(1,0,1,0)
        settingsTitle.Font = GB
        settingsTitle.Text = "ADDON CONTROLS"
        settingsTitle.TextSize = 8
        settingsTitle.TextColor3 = C.dim
        settingsTitle.TextXAlignment = Enum.TextXAlignment.Left
        settingsTitle.Parent = settingsHead
        settingsTitle.Text = "CONTROLS & OPTIONS"
        settingsTitle.TextColor3 = ACCENTS[1]
        settingsTitle.TextSize = 8

        local controlsHost = Instance.new("Frame")
        controlsHost.Name = "AddonControls"
        controlsHost.Size = UDim2.new(1,0,0,0)
        controlsHost.AutomaticSize = Enum.AutomaticSize.Y
        controlsHost.BackgroundTransparency = 1
        controlsHost.LayoutOrder = 7
        controlsHost.Parent = body
        local controlsLayout = Instance.new("UIListLayout")
        controlsLayout.FillDirection = Enum.FillDirection.Vertical
        controlsLayout.SortOrder = Enum.SortOrder.LayoutOrder
        controlsLayout.Padding = UDim.new(0,6)
        controlsLayout.Parent = controlsHost
        local controlsPad = Instance.new("UIPadding")
        controlsPad.PaddingLeft = UDim.new(0,2)
        controlsPad.PaddingRight = UDim.new(0,2)
        controlsPad.Parent = controlsHost

        local innerWidth = math.max(180,parent.AbsoluteSize.X-52)
        local sec = attachWidgets(controlsHost,innerWidth,ACCENTS[1],uiScale,sg,attachTip,hubConfig)
        a.sec = sec
        -- Modern addons can initialize before this details panel exists. Re-run their
        -- registered control declarations now that the section is available.
        if a.modern and a.api then
            a.modernControlIndex = 0
            for _, c in ipairs(a.ctrls) do
                local method = ({toggle="Toggle", slider="Slider", button="Button", dropdown="Dropdown", input="Input", label="Label", divider="Divider"})[c.kind]
                if method and type(a.api[method]) == "function" then
                    pcall(a.api[method], c.o)
                end
            end
        end
        local hasControls = #a.ctrls > 0
        if not hasControls then
            amUiText(controlsHost,"This addon does not expose any controls.",9,C.dim,20,1,GM)
        elseif not a.modern then
            for _,c in ipairs(a.ctrls) do
                local ok,e = pcall(amBuildControl,a,sec,c)
                if not ok then
                    amUiText(controlsHost,"⚠ "..tostring(c.o.name or c.fn)..": "..tostring(e),9,ERR_COL,28,999,GM)
                end
            end
        end

        local actions = Instance.new("Frame")
        actions.Name = "AddonActions"
        actions.Size = UDim2.new(1,0,0,36)
        actions.BackgroundTransparency = 1
        actions.LayoutOrder = 8
        actions.Parent = body
        local actionLayout = Instance.new("UIListLayout")
        actionLayout.FillDirection = Enum.FillDirection.Horizontal
        actionLayout.SortOrder = Enum.SortOrder.LayoutOrder
        actionLayout.Padding = UDim.new(0,8)
        actionLayout.Parent = actions

        local enable = amUiButton(actions,"○  Enable Addon",1,function()
            if a.loaded then
                AM.disable(a)
                amSetSavedAddon(a.id, false)
            else
                if not AM.enable(a) then amSetCardState(a,false) end
            end
            cfgSet("_addon_enabled_"..a.id, a.loaded); if JL._addonAutoSave then cfgSet("addon."..a.id..".enabled",a.loaded); cfgFlush() end
            amSetCardState(a,a.loaded)
        end)
        enable.Name = "AddonEnable"
        enable.Size = UDim2.new(0.62,-4,0,36)
        a.enableButton = enable
        local remove = amUiButton(actions,"Remove",2,function()
            if not delfile then
                JL:Notify({Title="Addons",Desc="This executor does not support deleting files.",Type="Error",Duration=4})
                return
            end
            local filePath = AM.dir .. "/" .. a.file
            local ok,err = pcall(delfile,filePath)
            if not ok then
                JL:Notify({Title="Addons",Desc="Could not delete addon: "..tostring(err),Type="Error",Duration=4})
                return
            end
            AM.refresh()
            JL:Notify({Title="Addon Removed",Desc=a.meta.name.." was deleted.",Type="Success",Duration=3})
        end)
        remove.Name = "AddonRemove"
        remove.Size = UDim2.new(0.38,-4,0,36)
        remove.BackgroundColor3 = C.pHdr
        remove.TextColor3 = C.dim

        -- Existing addon lifecycle code expects a control with Set().
        a.enableCtl = {
            Set = function(_,v)
                if v then
                    if not AM.enable(a) then amSetCardState(a,false) end
                else
                    AM.disable(a)
                    amSetSavedAddon(a.id, false)
                end
                cfgSet("_addon_enabled_"..a.id, a.loaded)
                if JL._addonAutoSave then cfgSet("addon."..a.id..".enabled",a.loaded); cfgFlush() end
                amSetCardState(a,a.loaded)
            end
        }
        -- Restore the saved enabled state only after the addon section and controls exist.
        -- Modern addons (including Console) need a valid section before Init can create UI.
        local savedEnabled = AM.savedState.Addons[a.id] == true
            or cfgGet("_addon_enabled_" .. a.id, cfgGet("addon." .. a.id .. ".enabled", false)) == true
        if savedEnabled and not a.loaded then
            local restoreOk, restoreResult = pcall(AM.enable, a)
            if not restoreOk or restoreResult ~= true then
                a.loaded = false
                amSetErr(a, "Could not restore addon after hub restart: " .. tostring(a.err or restoreResult))
            end
        end
        amSetCardState(a,a.loaded)
        return card
    end

    AM.catalog = AM.catalog or {
        {id="console",name="Console",author="JustXLibrary",version="1.1.0",category="UTILITY",icon="terminal",desc="A compact Lua console in the top bar for executing commands and inspecting results.",accent=1,file="Console.lua",url="https://raw.githubusercontent.com/JustUser-ALT/JustXLibrary/main/Addons/Console.lua",builtin=true},
        {id="server-finder",name="Server Finder",author="JustX Team",version="1.0.0",category="UTILITY",icon="globe",desc="Explore available servers and find a session that fits your needs.",accent=2,builtin=true},
        {id="player-toolkit",name="Player Toolkit",author="JustX Team",version="1.0.0",category="PLAYER",icon="users",desc="A collection of quick player lookups and useful session actions.",accent=2,builtin=true},
        {id="ui-themes",name="UI Themes",author="JustX Team",version="1.0.0",category="APPEARANCE",icon="palette",desc="Give JustX Library a different visual style with curated themes.",accent=3,builtin=true},
        {id="session-monitor",name="Session Monitor",author="JustX Team",version="1.0.0",category="UTILITY",icon="activity",desc="Keep important session information visible while you play.",accent=4,builtin=true},
    }
    -- Keep repository-hosted addon packages discoverable even when AM.catalog
    -- was retained from an earlier library initialization in this executor.
    do
        local foundFreeCam = false
        for _, entry in ipairs(AM.catalog) do
            if entry.id == "freecam" then
                foundFreeCam = true
                break
            end
        end
        if not foundFreeCam then
            table.insert(AM.catalog, {
                id="freecam", name="FreeCam", author="JustXLibrary", version="1.0.0",
                category="PLAYER", icon="camera",
                desc="Universal free camera with keyboard, mouse and touch controls.",
                accent=2, file="FreeCam.lua",
                url="https://raw.githubusercontent.com/JustUser-ALT/JustXLibrary/main/Addons/FreeCam.lua",
                builtin=true,
            })
        end
    end
    AM.catalogInstalled = AM.catalogInstalled or {}
    AM.catalogDeleted = AM.catalogDeleted or {}
    AM.activeView = AM.activeView or "Discover"

    local function amFindCatalogAddon(entry)
        local wanted = tostring(entry and entry.file or ""):lower()
        if wanted == "" then return nil end
        for _, addon in ipairs(AM.list or {}) do
            if tostring(addon.file or ""):lower() == wanted then return addon end
        end
        return nil
    end

    local function amCatalogIsInstalled(entry)
        return (entry and entry.id and AM.catalogInstalled[entry.id] == true)
            or amFindCatalogAddon(entry) ~= nil
    end

    local function amSyncHomeCatalogCards()
        if not (win and win.GetDescendants) then return end
        for _, node in ipairs(win:GetDescendants()) do
            if node:IsA("GuiObject") and node:GetAttribute("AddonCatalogId") then
                local id = node:GetAttribute("AddonCatalogId")
                local installed = AM.catalogInstalled[id] == true
                if not installed then
                    for _, entry in ipairs(AM.catalog or {}) do
                        if entry.id == id then
                            installed = amCatalogIsInstalled(entry)
                            break
                        end
                    end
                end
                node.Visible = not installed and not AM.catalogDeleted[id]
            end
        end
    end

    local function amRegisterCatalogAddon(entry, source)
        local base = tostring(entry.file):match("([^\\/]+)%.%w+$") or tostring(entry.id or "addon")
        local id = base:lower():gsub("[^%w]+", "_")
        local baseId, suffix = id, 1
        local used = {}
        for _, addon in ipairs(AM.list or {}) do used[addon.id] = true end
        while used[id] do
            suffix = suffix + 1
            id = baseId .. suffix
        end
        local meta = amModernMeta(source, entry.name)
        local addon = {
            id = id, file = entry.file, src = source, meta = meta,
            ctrls = {}, notes = {}, modern = true, loaded = false,
            keeps = {}, unload = {},
            catalogId = entry.id,
            builtin = entry.builtin == true,
        }
        if meta.lib and meta.lib ~= "" then
            local cmp = amVerCmp(JL.Version, meta.lib)
            addon.outdated = cmp > 0
            addon.needsNewer = cmp < 0
        end
        AM.list = AM.list or {}
        AM.list[#AM.list + 1] = addon
        return addon
    end

    local function amValidateCatalogSource(entry, source)
        if type(source) ~= "string" or #source == 0 then
            return false, "The addon source is empty."
        end
        local compile, compileErr = loadstring(source, "=Addon_Catalog_" .. tostring(entry.id))
        if not compile then return false, "Invalid addon source: " .. tostring(compileErr) end
        local packageSource = source:gsub("^\239\187\191", "")
        local firstCode = packageSource:gsub("^%s*%-%-%[%[.-%]%]%s*", "", 1)
        if firstCode:match("^%s*return%s*{") == nil then
            return false, "The catalogue source is not a modern addon package."
        end
        return true
    end

    local function amInstallCatalogEntry(entry)
        if type(entry) ~= "table" or type(entry.url) ~= "string" or type(entry.file) ~= "string" then
            return false, "This catalogue item does not have an installable source."
        end
        local existing = amFindCatalogAddon(entry)
        if existing then
            local enabled = existing.loaded
            if not enabled then
                local callOk, result = pcall(AM.enable, existing)
                enabled = callOk and result == true
                if not enabled then return false, existing.err or tostring(result or "Could not enable the installed addon.") end
            end
            AM.activeView = "Installed"
            if AM.panel then AM.applySearch() end
            amSyncHomeCatalogCards()
            return true, existing, "already"
        end
        if not (game and game.HttpGet and writefile and loadstring and amFsOK() and amEnsureDir()) then
            return false, "HTTP, compiler, or file-system support is missing."
        end
        local okFetch, source = pcall(function() return game:HttpGet(entry.url) end)
        if not okFetch or type(source) ~= "string" or #source == 0 then
            return false, "Could not download the addon source."
        end
        local valid, validationErr = amValidateCatalogSource(entry, source)
        if not valid then return false, validationErr end

        local path = AM.dir .. "/" .. entry.file
        if isfile then
            local checkOk, exists = pcall(isfile, path)
            if checkOk and exists then return false, "A file with this addon name already exists." end
        end
        local okWrite, writeErr = pcall(writefile, path, source)
        if not okWrite then return false, "Could not save addon: " .. tostring(writeErr) end

        local installed = amRegisterCatalogAddon(entry, source)
        local callOk, enabled = pcall(AM.enable, installed)
        if not callOk or enabled ~= true then
            if installed.loaded then pcall(AM.disable, installed, true) end
            for index = #(AM.list or {}), 1, -1 do
                if AM.list[index] == installed then table.remove(AM.list, index); break end
            end
            if delfile then pcall(delfile, path) end
            amSyncHomeCatalogCards()
            return false, installed.err or tostring(enabled or "Addon failed to initialize.")
        end

        AM.activeView = "Installed"
        if AM.panel then AM.applySearch() end
        amSyncHomeCatalogCards()
        return true, installed, "installed"
    end

    local function amUpdateCatalogEntry(entry, addon)
        if not (entry and entry.builtin == true and entry.url and entry.file and addon and addon.builtin) then
            return false, "Updates are only available for built-in catalogue addons."
        end
        if not (game and game.HttpGet and writefile and loadstring and amFsOK() and amEnsureDir()) then
            return false, "HTTP, compiler, or file-system support is missing."
        end
        local okFetch, source = pcall(function() return game:HttpGet(entry.url) end)
        if not okFetch or type(source) ~= "string" or #source == 0 then
            return false, "Could not download the latest addon source."
        end
        local valid, validationErr = amValidateCatalogSource(entry, source)
        if not valid then return false, validationErr end

        local path = AM.dir .. "/" .. tostring(addon.file)
        local oldSource, oldMeta, wasLoaded = addon.src, addon.meta, addon.loaded
        if wasLoaded then
            local disabled, disableErr = pcall(AM.disable, addon)
            if not disabled then return false, "Could not stop the current addon: " .. tostring(disableErr) end
        end
        local wrote, writeErr = pcall(writefile, path, source)
        if not wrote then
            if wasLoaded then pcall(AM.enable, addon) end
            return false, "Could not replace the addon file: " .. tostring(writeErr)
        end

        addon.src = source
        addon.meta = amModernMeta(source, entry.name)
        addon.builtin = true
        addon.catalogId = entry.id
        addon.outdated, addon.needsNewer = false, false
        if addon.meta.lib and addon.meta.lib ~= "" then
            local cmp = amVerCmp(JL.Version, addon.meta.lib)
            addon.outdated, addon.needsNewer = cmp > 0, cmp < 0
        end

        if wasLoaded then
            local callOk, enabled = pcall(AM.enable, addon)
            if not callOk or enabled ~= true then
                pcall(writefile, path, oldSource)
                addon.src, addon.meta = oldSource, oldMeta
                if oldMeta and oldMeta.lib then
                    local cmp = amVerCmp(JL.Version, oldMeta.lib)
                    addon.outdated, addon.needsNewer = cmp > 0, cmp < 0
                end
                pcall(AM.enable, addon)
                return false, "The updated addon failed to start; the previous version was restored. " .. tostring(addon.err or enabled)
            end
        end
        entry.version = addon.meta.version or entry.version
        entry.desc = addon.meta.desc or entry.desc
        if AM.panel then AM.applySearch() end
        amSyncHomeCatalogCards()
        return true
    end

    local function amRemoveFileAddon(addon)
        if not addon then return false end
        if not delfile then
            JL:Notify({Title="Addon Manager",Desc="This executor does not support deleting addon files.",Type="Error",Duration=4})
            return false
        end
        if addon.loaded then
            local disabled, disableErr = pcall(AM.disable, addon)
            if not disabled then
                JL:Notify({Title="Addon Manager",Desc="Could not stop addon: "..tostring(disableErr),Type="Error",Duration=4})
                return false
            end
        end
        local path = AM.dir .. "/" .. tostring(addon.file)
        local okDelete, deleteResult = pcall(delfile, path)
        if not okDelete or deleteResult == false then
            JL:Notify({Title="Addon Manager",Desc="Could not delete addon: "..tostring(deleteResult),Type="Error",Duration=4})
            return false
        end
        for index = #(AM.list or {}), 1, -1 do
            if AM.list[index] == addon then table.remove(AM.list, index); break end
        end
        if addon.catalogId then AM.catalogInstalled[addon.catalogId] = nil end
        if AM.panel then AM.applySearch() end
        amSyncHomeCatalogCards()
        JL:Notify({Title="Addon Removed",Desc=tostring(addon.meta and addon.meta.name or addon.file).." was uninstalled.",Type="Success",Duration=3})
        return true
    end

    local function amShowInfo(entry)
        if AM.infoLayer then AM.infoLayer:Destroy(); AM.infoLayer=nil end
        local host=(AM.panel and AM.panel.Visible) and AM.panel or win
        if not host then return end
        local layer=Instance.new("Frame"); layer.Name="AddonInfoLayer"; layer.Size=UDim2.new(1,0,1,0); layer.BackgroundColor3=Color3.fromRGB(0,0,0); layer.BackgroundTransparency=0.35; layer.ZIndex=110; layer.Parent=host
        local box=Instance.new("Frame"); box.Name="AddonInfo"; box.Size=UDim2.new(1,-34,0,220); box.AnchorPoint=Vector2.new(0.5,0.5); box.Position=UDim2.new(0.5,0,0.5,0); box.BackgroundColor3=C.panel; box.BorderSizePixel=0; box.ZIndex=111; box.Parent=layer; corner(12,box); stroke(C.border,1,box)
        newTxt({Parent=box,Text="ADDON DETAILS",Font=GB,Size=8,Color=ACCENTS[1],Sz=UDim2.new(1,-52,0,14),Pos=UDim2.new(0,16,0,14),Z=112})
        local close=amUiButton(box,"×",1,function() layer:Destroy(); AM.infoLayer=nil end); close.Size=UDim2.new(0,28,0,26); close.Position=UDim2.new(1,-40,0,8); close.ZIndex=113
        newTxt({Parent=box,Text=tostring(entry.name or "Addon"),Font=GB,Size=17,Color=C.txt,Sz=UDim2.new(1,-32,0,28),Pos=UDim2.new(0,16,0,39),Z=112})
        newTxt({Parent=box,Text="BY "..string.upper(tostring(entry.author or "COMMUNITY")).."   ·   "..amShowVer(entry.version or "1.0"),Font=GM,Size=8,Color=C.dim,Sz=UDim2.new(1,-32,0,16),Pos=UDim2.new(0,16,0,70),Z=112})
        local desc= newTxt({Parent=box,Text=tostring(entry.desc or "No description provided."),Font=GM,Size=10,Color=C.txt,Wrap=true,Sz=UDim2.new(1,-32,0,54),Pos=UDim2.new(0,16,0,96),Z=112}); desc.TextYAlignment=Enum.TextYAlignment.Top
        newTxt({Parent=box,Text="CATEGORY   /   "..string.upper(tostring(entry.category or "ADDON")),Font=GB,Size=8,Color=ACCENTS[1],Sz=UDim2.new(1,-32,0,16),Pos=UDim2.new(0,16,0,162),Z=112})
        local footer = (entry.url and entry.file)
            and "This addon downloads into your Addons folder and can be managed from the Installed view."
            or "This is a catalogue preview. Addon functionality will be connected later."
        newTxt({Parent=box,Text=footer,Font=GM,Size=8,Color=C.dim,Wrap=true,Sz=UDim2.new(1,-32,0,28),Pos=UDim2.new(0,16,0,181),Z=112})
        AM.infoLayer=layer
    end

    local function amShowAddonSettings(a)
        if AM.settingsLayer then pcall(function() AM.settingsLayer:Destroy() end); AM.settingsLayer=nil end
        local host=(AM.panel and AM.panel.Visible) and AM.panel or win
        if not host or not a then return end

        local layer=Instance.new("Frame")
        layer.Name="AddonSettingsLayer"
        layer.Size=UDim2.new(1,0,1,0)
        layer.BackgroundColor3=Color3.fromRGB(0,0,0)
        layer.BackgroundTransparency=0.35
        layer.ZIndex=120
        layer.Parent=host

        local box=Instance.new("Frame")
        box.Name="AddonSettings"
        box.Size=UDim2.new(1,-28,0,260)
        box.AnchorPoint=Vector2.new(0.5,0.5)
        box.Position=UDim2.new(0.5,0,0.5,0)
        box.BackgroundColor3=C.panel
        box.BorderSizePixel=0
        box.ZIndex=121
        box.Parent=layer
        corner(12,box)
        stroke(C.border,1,box)

        newTxt({Parent=box,Text="ADDON SETTINGS",Font=GB,Size=8,Color=ACCENTS[1],Sz=UDim2.new(1,-58,0,14),Pos=UDim2.new(0,16,0,12),Z=122})
        newTxt({Parent=box,Text=tostring(a.meta.name or a.file),Font=GB,Size=15,Color=C.txt,Sz=UDim2.new(1,-58,0,24),Pos=UDim2.new(0,16,0,29),Z=122})
        local close=amUiButton(box,"×",1,function()
            if AM.settingsLayer then AM.settingsLayer:Destroy(); AM.settingsLayer=nil end
            a.sec=nil
            for _,control in ipairs(a.ctrls or {}) do control.ui=nil end
        end)
        close.Size=UDim2.new(0,28,0,26)
        close.Position=UDim2.new(1,-40,0,8)
        close.ZIndex=123

        local controlsHost=Instance.new("Frame")
        controlsHost.Name="AddonSettingsControls"
        controlsHost.Size=UDim2.new(1,-28,0,0)
        controlsHost.Position=UDim2.new(0,14,0,62)
        controlsHost.AutomaticSize=Enum.AutomaticSize.Y
        controlsHost.BackgroundTransparency=1
        controlsHost.ZIndex=122
        controlsHost.Parent=box
        local layout=Instance.new("UIListLayout")
        layout.FillDirection=Enum.FillDirection.Vertical
        layout.SortOrder=Enum.SortOrder.LayoutOrder
        layout.Padding=UDim.new(0,8)
        layout.Parent=controlsHost

        if not a.loaded then
            amUiText(controlsHost,"Enable this addon to access its settings.",10,C.dim,30,1,GM)
        elseif not a.modern or not a.api or #a.ctrls==0 then
            amUiText(controlsHost,"This addon does not expose configurable settings.",10,C.dim,30,1,GM)
        else
            local innerWidth=math.max(180,box.AbsoluteSize.X-56)
            local sec=attachWidgets(controlsHost,innerWidth,ACCENTS[1],uiScale,sg,attachTip,hubConfig)
            a.sec=sec
            a.modernControlIndex=0
            for _,control in ipairs(a.ctrls) do control.ui=nil end
            for _,control in ipairs(a.ctrls) do
                local method=({toggle="Toggle",slider="Slider",button="Button",dropdown="Dropdown",input="Input",label="Label",divider="Divider"})[control.kind]
                if method and type(a.api[method])=="function" then
                    local ok,err=pcall(a.api[method],control.o)
                    if not ok then
                        amUiText(controlsHost,"Could not create "..tostring(control.name)..": "..tostring(err),9,ERR_COL,28,999,GM)
                    end
                end
            end
        end
        AM.settingsLayer=layer
    end

    function AM.buildPanel()
        if AM.panel then return end
        AM.building=true
        local panelW=math.min(math.max(300,CWW-8),440)
        local panel=Instance.new("Frame"); panel.Name="JLAddonLibrary"; panel.Size=UDim2.new(0,panelW,1,0); panel.Position=UDim2.new(0,SBW+GAP+CWW-panelW,0,0); panel.BackgroundColor3=C.sidebar; panel.BorderSizePixel=0; panel.ZIndex=70; panel.Parent=win; corner(13,panel); stroke(C.border,1,panel); AM.panel=panel
        local header=Instance.new("Frame"); header.Size=UDim2.new(1,-24,0,48); header.Position=UDim2.new(0,12,0,10); header.BackgroundTransparency=1; header.ZIndex=72; header.Parent=panel
        newTxt({Parent=header,Text="ADDON LIBRARY",Font=GB,Size=13,Color=C.txt,Sz=UDim2.new(1,-50,0,19),Pos=UDim2.new(0,0,0,0),Z=73})
        newTxt({Parent=header,Text="EXPAND YOUR JUSTX EXPERIENCE",Font=GM,Size=8,Color=C.dim,Sz=UDim2.new(1,-50,0,14),Pos=UDim2.new(0,0,0,23),Z=73})
        local plus=amUiButton(header,"+",1,amOpenImport,ACCENTS[1]); plus.Name="AddonAddSource"; plus.Size=UDim2.new(0,32,0,30); plus.Position=UDim2.new(1,-68,0,3); plus.TextSize=17
        local close=amUiButton(header,"×",2,function() AM.closeLibrary() end); close.Name="CloseAddonLibrary"; close.Size=UDim2.new(0,30,0,30); close.Position=UDim2.new(1,-32,0,3); close.TextSize=17
        local tabs=Instance.new("Frame"); tabs.Name="AddonViews"; tabs.Size=UDim2.new(1,-24,0,36); tabs.Position=UDim2.new(0,12,0,66); tabs.BackgroundColor3=C.pHdr; tabs.BorderSizePixel=0; tabs.ZIndex=72; tabs.Parent=panel; corner(9,tabs)
        local discover=amUiButton(tabs,"DISCOVER",1,function() AM.activeView="Discover"; AM.applySearch() end); discover.Size=UDim2.new(0.5,-3,1,-6); discover.Position=UDim2.new(0,3,0,3); discover.Name="DiscoverTab"
        local installed=amUiButton(tabs,"INSTALLED",2,function() AM.activeView="Installed"; AM.applySearch() end); installed.Size=UDim2.new(0.5,-3,1,-6); installed.Position=UDim2.new(0.5,0,0,3); installed.Name="InstalledTab"
        local searchWrap=Instance.new("Frame"); searchWrap.Size=UDim2.new(1,-24,0,32); searchWrap.Position=UDim2.new(0,12,0,110); searchWrap.BackgroundColor3=C.pHdr; searchWrap.BorderSizePixel=0; searchWrap.ZIndex=72; searchWrap.Parent=panel; corner(8,searchWrap)
        local search=Instance.new("TextBox"); search.Name="AddonSearch"; search.Size=UDim2.new(1,-18,1,0); search.Position=UDim2.new(0,9,0,0); search.BackgroundTransparency=1; search.BorderSizePixel=0; search.ClearTextOnFocus=false; search.Text=""; search.PlaceholderText="Search addons..."; search.Font=GM; search.TextSize=10; search.TextColor3=C.txt; search.PlaceholderColor3=C.dim; search.TextXAlignment=Enum.TextXAlignment.Left; search.ZIndex=73; search.Parent=searchWrap
        local summary=newTxt({Parent=panel,Text="",Font=GB,Size=8,Color=C.dim,Sz=UDim2.new(1,-24,0,14),Pos=UDim2.new(0,12,0,150),Z=72}); summary.Name="AddonCount"
        local scroll=Instance.new("ScrollingFrame"); scroll.Name="AddonLibraryScroll"; scroll.Size=UDim2.new(1,-16,1,-178); scroll.Position=UDim2.new(0,8,0,170); scroll.BackgroundTransparency=1; scroll.BorderSizePixel=0; scroll.ScrollBarThickness=3; scroll.ScrollBarImageColor3=ACCENTS[1]; scroll.ScrollingDirection=Enum.ScrollingDirection.Y; scroll.Active=true; scroll.AutomaticCanvasSize=Enum.AutomaticSize.Y; scroll.CanvasSize=UDim2.new(0,0,0,0); scroll.ZIndex=72; scroll.Parent=panel
        local layout=Instance.new("UIListLayout"); layout.FillDirection=Enum.FillDirection.Vertical; layout.SortOrder=Enum.SortOrder.LayoutOrder; layout.Padding=UDim.new(0,9); layout.Parent=scroll
        local pad=Instance.new("UIPadding"); pad.PaddingTop=UDim.new(0,4); pad.PaddingBottom=UDim.new(0,10); pad.PaddingLeft=UDim.new(0,2); pad.PaddingRight=UDim.new(0,5); pad.Parent=scroll
        AM.searchBox=search; AM.resultLabel=summary; AM.cardScroll=scroll; AM.discoverButton=discover; AM.installedButton=installed
        search:GetPropertyChangedSignal("Text"):Connect(function() AM.applySearch() end)
        AM.building=false
        AM.applySearch()
    end

    function AM.applySearch()
        if not AM.panel or not AM.cardScroll then return end
        for _,child in ipairs(AM.cardScroll:GetChildren()) do if child:IsA("GuiObject") and child.Name~="UIListLayout" and child.Name~="UIPadding" then child:Destroy() end end
        local query=tostring(AM.searchBox and AM.searchBox.Text or ""):lower():gsub("^%s+",""):gsub("%s+$","")
        local isDiscover=AM.activeView~="Installed"
        local shown=0
        local function amImageSource(value)
            local raw=tostring(value or ""):gsub("^%s+",""):gsub("%s+$","")
            if raw=="" then return nil end
            if raw:match("^%d+$") then return "rbxassetid://"..raw end
            if raw:match("^rbxassetid://%d+$") then return raw end
            return nil
        end
        local function makeCard(entry,order,isInstalled,isFile,sourceAddon)
            local accent=ACCENTS[((order-1)%#ACCENTS)+1]
            local card=Instance.new("Frame"); card.Name="AddonShowcaseCard"; card.Size=UDim2.new(1,-16,0,144); card.BackgroundColor3=C.pHdr; card.BorderSizePixel=0; card.LayoutOrder=order; card.Parent=AM.cardScroll; corner(12,card); stroke(C.border,1,card)
            local art=Instance.new("Frame"); art.Name="AddonArtwork"; art.Size=UDim2.new(0,88,0,88); art.Position=UDim2.new(0,16,0,12); art.BackgroundColor3=C.panel; art.BorderSizePixel=0; art.ClipsDescendants=true; art.Parent=card; corner(10,art)
            local imageSource=amImageSource(entry.image)
            if imageSource then
                local image=Instance.new("ImageLabel"); image.Name="AddonImage"; image.Size=UDim2.new(1,0,1,0); image.BackgroundTransparency=1; image.BorderSizePixel=0; image.Image=imageSource; image.ScaleType=Enum.ScaleType.Crop; image.Parent=art
            else
                local glyph=mkIcon(art,entry.icon or "puzzle",30,74); glyph.AnchorPoint=Vector2.new(0.5,0.5); glyph.Position=UDim2.new(0.5,0,0.5,0); glyph.Size=UDim2.new(0,34,0,34)
                if glyph:IsA("TextLabel") then glyph.TextColor3=accent end
            end
            local content=Instance.new("Frame"); content.Name="AddonCardContent"; content.Size=UDim2.new(1,-126,1,-24); content.Position=UDim2.new(0,118,0,12); content.BackgroundTransparency=1; content.Parent=card
            local title=newTxt({Parent=content,Text=tostring(entry.name or "Addon"),Font=GB,Size=13,Color=C.txt,Sz=UDim2.new(1,-2,0,20),Pos=UDim2.new(0,0,0,0),Z=74}); title.TextTruncate=Enum.TextTruncate.AtEnd
            local meta={}; if entry.author and entry.author~="" then meta[#meta+1]="by "..tostring(entry.author) end; if entry.version then meta[#meta+1]=amShowVer(entry.version) end
            local metaLabel=newTxt({Parent=content,Text=table.concat(meta,"  ·  "),Font=GM,Size=8,Color=C.dim,Sz=UDim2.new(1,-2,0,14),Pos=UDim2.new(0,0,0,22),Z=74}); metaLabel.TextTruncate=Enum.TextTruncate.AtEnd
            local chip=newTxt({Parent=content,Text=isInstalled and "INSTALLED" or tostring(entry.category or "ADDON"),Font=GB,Size=7,Color=isInstalled and Color3.fromRGB(115,220,160) or accent,Sz=UDim2.new(0,82,0,16),Pos=UDim2.new(0,0,0,39),Z=74}); chip.BackgroundColor3=C.btnBg; chip.BackgroundTransparency=0; chip.TextXAlignment=Enum.TextXAlignment.Center; corner(5,chip)
            local desc=newTxt({Parent=content,Text=tostring(entry.desc or "A JustX Library extension preview."),Font=GM,Size=8,Color=C.dim,Sz=UDim2.new(1,-2,0,26),Pos=UDim2.new(0,0,0,58),Z=74}); desc.TextYAlignment=Enum.TextYAlignment.Top; desc.TextTruncate=Enum.TextTruncate.AtEnd
            local actions=Instance.new("Frame"); actions.Name="AddonCardActions"; actions.Size=UDim2.new(1,-32,0,30); actions.Position=UDim2.new(0,16,1,-42); actions.BackgroundTransparency=1; actions.Parent=card
            local info=amUiButton(actions,"INFO",1,function() amShowInfo(entry) end); info.Size=UDim2.new(0.30,-4,1,0); info.Name="AddonInfoButton"
            if isInstalled and isFile and sourceAddon then
                local settings=amUiButton(actions,"SETTINGS",2,function() amShowAddonSettings(sourceAddon) end,ACCENTS[1])
                settings.Name="AddonSettingsButton"
                settings.Size=UDim2.new(0.24,-4,1,0)
                settings.Position=UDim2.new(0.24,4,0,0)
                info.Size=UDim2.new(0.22,-4,1,0)
            end
            local main
            if isInstalled then
                local canUpdate = isFile and sourceAddon and entry.builtin == true and entry.url and entry.file
                if canUpdate then
                    local update = amUiButton(actions,"UPDATE",2,function()
                        local ok, err = amUpdateCatalogEntry(entry, sourceAddon)
                        if not ok then
                            JL:Notify({Title="Addon Update",Desc=tostring(err),Type="Error",Duration=5})
                        else
                            JL:Notify({Title="Addon Updated",Desc=tostring(entry.name).." was updated successfully.",Type="Success",Duration=4})
                        end
                    end,ACCENTS[1])
                    update.Size=UDim2.new(0.32,-4,1,0)
                    update.Position=UDim2.new(0.33,4,0,0)
                    update.Name="AddonUpdate"
                end
                main=amUiButton(actions,"UNINSTALL",canUpdate and 3 or 2,function()
                    if isFile and sourceAddon then
                        amRemoveFileAddon(sourceAddon)
                    else
                        AM.catalogInstalled[entry.id]=nil
                        AM.applySearch()
                        amSyncHomeCatalogCards()
                    end
                end,C.btnBg)
                if canUpdate then
                    main.Size=UDim2.new(0.34,-4,1,0)
                    main.Position=UDim2.new(0.66,4,0,0)
                else
                    main.Size=UDim2.new(isFile and 0.66 or 0.34,isFile and -8 or -4,1,0)
                    main.Position=UDim2.new(isFile and 0.34 or 0.33,isFile and 8 or 4,0,0)
                end
                main.Name="AddonUninstall"
                local del=amUiButton(actions,"DELETE",4,function()
                    AM.catalogInstalled[entry.id]=nil
                    AM.catalogDeleted[entry.id]=true
                    AM.applySearch()
                    amSyncHomeCatalogCards()
                    JL:Notify({Title="Addon Manager",Desc=entry.name.." removed from the showcase.",Type="Success",Duration=3})
                end)
                del.Size=UDim2.new(0.34,-4,1,0)
                del.Position=UDim2.new(0.67,8,0,0)
                del.BackgroundColor3=C.pHdr
                del.TextColor3=C.dim
                del.Name="AddonDelete"
                if isFile then del.Visible=false end
                if isFile and sourceAddon then
                    local infoButton=actions:FindFirstChild("AddonInfoButton")
                    local settingsButton=actions:FindFirstChild("AddonSettingsButton")
                    local updateButton=actions:FindFirstChild("AddonUpdate")
                    local uninstallButton=actions:FindFirstChild("AddonUninstall")
                    if infoButton then infoButton.Size=UDim2.new(0.22,-5,1,0); infoButton.Position=UDim2.new(0,0,0,0) end
                    if settingsButton then settingsButton.Size=UDim2.new(0.24,-5,1,0); settingsButton.Position=UDim2.new(0.24,3,0,0) end
                    if updateButton then updateButton.Size=UDim2.new(0.24,-5,1,0); updateButton.Position=UDim2.new(0.48,6,0,0) end
                    if uninstallButton then uninstallButton.Size=UDim2.new(0.28,-5,1,0); uninstallButton.Position=UDim2.new(0.72,9,0,0) end
                end
            else
                main=amUiButton(actions,"INSTALL",2,function()
                    if entry.url and entry.file then
                        local ok, addon, state = amInstallCatalogEntry(entry)
                        if not ok then
                            JL:Notify({Title="Addon Install",Desc=tostring(addon),Type="Error",Duration=5})
                        elseif state == "start-failed" then
                            JL:Notify({Title="Addon Saved",Desc=entry.name.." was saved, but failed to start. Check the Installed view.",Type="Warn",Duration=5})
                        elseif state == "already" then
                            JL:Notify({Title="Addon",Desc=entry.name.." is already installed.",Type="Info",Duration=3})
                        else
                            JL:Notify({Title="Addon Installed",Desc=entry.name.." was installed and enabled.",Type="Success",Duration=4})
                        end
                    else
                        AM.catalogInstalled[entry.id]=true
                        AM.activeView="Installed"
                        AM.applySearch()
                        JL:Notify({Title="Addon Added",Desc=entry.name.." moved to Installed (visual preview).",Type="Success",Duration=3})
                    end
                end,accent)
                main.Size=UDim2.new(0.66,-8,1,0); main.Position=UDim2.new(0.34,8,0,0); main.Name="AddonInstall"
            end
        end
        if isDiscover then
            for i,entry in ipairs(AM.catalog) do
                local hay=(entry.name.." "..entry.author.." "..entry.desc.." "..entry.category):lower()
                if (query=="" or hay:find(query,1,true)) and not amCatalogIsInstalled(entry) and not AM.catalogDeleted[entry.id] then shown=shown+1; makeCard(entry,shown,false,false) end
            end
            if shown==0 then local _,body=amUiCard(AM.cardScroll,1,C.dim); amUiText(body,"No addons found",12,C.txt,22,1,GB); amUiText(body,"Try a different search term.",9,C.dim,18,2,GM) end
            if AM.resultLabel then AM.resultLabel.Text=tostring(shown).." AVAILABLE ADDONS" end
        else
            local catalogFiles = {}
            for i,entry in ipairs(AM.catalog) do
                local sourceAddon = amFindCatalogAddon(entry)
                if (sourceAddon or AM.catalogInstalled[entry.id]) and not AM.catalogDeleted[entry.id] then
                    local hay=(entry.name.." "..entry.author.." "..entry.desc.." "..entry.category):lower()
                    if query=="" or hay:find(query,1,true) then
                        shown=shown+1
                        makeCard(entry,shown,true,sourceAddon~=nil,sourceAddon)
                    end
                    if sourceAddon then catalogFiles[sourceAddon] = true end
                end
            end
            for _,a in ipairs(AM.list or {}) do
                if not catalogFiles[a] then
                    local entry={id=a.id,name=a.meta.name or a.file,author=a.meta.author,version=a.meta.version,desc=a.meta.desc or "Imported addon source.",category="IMPORTED",icon="file-code",image=a.meta.image}
                    local hay=(entry.name.." "..tostring(entry.author or "").." "..entry.desc):lower()
                    if query=="" or hay:find(query,1,true) then shown=shown+1; makeCard(entry,shown,true,true,a) end
                end
            end
            if shown==0 then local _,body=amUiCard(AM.cardScroll,1,C.dim); amUiText(body,"Nothing installed yet",12,C.txt,22,1,GB); amUiText(body,"Explore the catalogue or use + to add an addon source.",9,C.dim,24,2,GM) end
            if AM.resultLabel then AM.resultLabel.Text=tostring(shown).." INSTALLED ADDONS" end
        end
        amSyncHomeCatalogCards()
        if AM.discoverButton and AM.installedButton then
            local active=AM.activeView=="Installed"
            AM.discoverButton.BackgroundColor3=active and C.pHdr or ACCENTS[1]; AM.discoverButton.TextColor3=active and C.dim or Color3.new(1,1,1)
            AM.installedButton.BackgroundColor3=active and ACCENTS[1] or C.pHdr; AM.installedButton.TextColor3=active and Color3.new(1,1,1) or C.dim
        end
    end

    local function amSetMainChromeVisible(visible)
        if not win then return end
        for _,name in ipairs({"JLGlobalSearchButton","JLMinimizeButton","JLUnloadButton","JLGlobalSearchPanel"}) do
            local obj=win:FindFirstChild(name)
            if obj and obj:IsA("GuiObject") then obj.Visible=visible end
        end
        -- Addon topbar buttons must not float above the Addon Library overlay.
        local prefix = "JLAddonTopbar_"
        for _,obj in ipairs(win:GetDescendants()) do
            if obj:IsA("GuiObject") and obj.Name:sub(1,#prefix)==prefix then
                obj.Visible = visible
            end
        end
    end

    function AM.openLibrary()
        if not AM.panel then
            if type(AM.list) ~= "table" or #AM.list == 0 then AM.scan() end
            AM.buildPanel()
        end
        amSetMainChromeVisible(false)
        if AM.panel then AM.panel.Visible = true end
        return AM.panel
    end

    function AM.closeLibrary()
        if AM.importGui then pcall(function() AM.importGui:Destroy() end); AM.importGui = nil end
        if AM.panel then AM.panel.Visible = false end
        amSetMainChromeVisible(true)
    end

    function AM.removePanel()
        AM.closeLibrary()
        if AM.panel then pcall(function() AM.panel:Destroy() end); AM.panel = nil end
        AM.searchBox = nil
        AM.resultLabel = nil
        AM.cardScroll = nil
    end

    function AM.refresh()
        if not AM.panel then return end
        local keep = {}
        for _, a in ipairs(AM.list) do if a.loaded then keep[a.id] = true end end
        AM.disableAll()
        AM.removePanel()
        AM.scan()
        AM.buildPanel()
        for _, a in ipairs(AM.list) do
            if keep[a.id] and not a.loaded then
                if AM.enable(a) then pcall(function() a.enableCtl:Set(true) end) end
            end
        end
        if AM.panel then AM.panel.Visible = true end
    end

    local function amRestoreEnabledAddons()
        amLoadSavedState()
        AM.scan()

        -- The current catalogue UI no longer calls amBuildCard(), so restoration
        -- cannot live inside that legacy card builder. Start saved addons directly.
        local found, restored, attempted = {}, 0, 0
        for _, addon in ipairs(AM.list or {}) do
            found[addon.id] = true
            local savedEnabled = AM.savedState.Addons[addon.id] == true
                or cfgGet("_addon_enabled_" .. addon.id,
                    cfgGet("addon." .. addon.id .. ".enabled", false)) == true
            if savedEnabled and not addon.loaded then
                attempted = attempted + 1
                local restoreOk, restoreResult = pcall(AM.enable, addon)
                if restoreOk and restoreResult == true then
                    restored = restored + 1
                elseif warn then
                    warn("[JustX Addons Persistence] Failed to restore '" .. tostring(addon.id)
                        .. "': " .. tostring(addon.err or restoreResult))
                end
            end
        end

        local missing = {}
        for id, enabled in pairs(AM.savedState.Addons or {}) do
            if enabled == true and not found[id] then missing[#missing + 1] = tostring(id) end
        end
        table.sort(missing)
        if #missing > 0 and warn then
            warn("[JustX Addons Persistence] Saved addon file(s) not found in '" .. tostring(AM.dir)
                .. "': " .. table.concat(missing, ", "))
        end
        if warn then
            local saved = {}
            for id, enabled in pairs(AM.savedState.Addons or {}) do
                if enabled == true then saved[#saved + 1] = tostring(id) end
            end
            table.sort(saved)
            warn("[JustX Addons Persistence] Startup restore: ManagerEnabled="
                .. tostring(AM.savedState.ManagerEnabled)
                .. ", saved={" .. table.concat(saved, ", ")
                .. "}, scanned=" .. tostring(#(AM.list or {}))
                .. ", restored=" .. tostring(restored) .. "/" .. tostring(attempted))
            if AM.fsNote then
                warn("[JustX Addons Persistence] Scan note: " .. tostring(AM.fsNote))
            end
        end

        -- Build the catalogue overlay after addon code has started.
        AM.activeView = "Installed"
        AM.buildPanel()
        AM.applySearch()
        if AM.panel then AM.panel.Visible = false end
        amSetMainChromeVisible(true)
        AM.activeView = "Discover"
        AM.applySearch()
    end

    function AM.setEnabled(on)
        AM.savedState.ManagerEnabled = on == true
        amSaveSavedState()
        if on then
            amRestoreEnabledAddons()
        else
            AM.disableAll()
            AM.closeLibrary()
        end
    end
    function AM.boot()
        if AM.booted then return end
        AM.booted = true
        amLoadSavedState()
        local hasSavedAddon = false
        for _, enabled in pairs(AM.savedState.Addons or {}) do
            if enabled == true then hasSavedAddon = true; break end
        end
        if AM.savedState.ManagerEnabled == true or hasSavedAddon or cfgGet("_addons_on", false) == true then
            AM.savedState.ManagerEnabled = true
            amSaveSavedState()
            amRestoreEnabledAddons()
        end
    end
    table.insert(JL._unloadHooks, function() AM.disableAll(true) end)
    function Win:Addons() AM.boot(); return AM end
    JL._addons = AM
    -- ===== Remote: плавающая панель быстрого доступа (тоглы, кнопки и кейбинды под рукой; удобно на телефоне) =====
    -- Игрок сам выбирает, какие разрешённые разработчиком Toggle / Button / Keybind закреплять в Remote UI.
    local RM = {items = {}, available = {}, built = false, open = false, editMode = false, opts = {}, idCounts = {}}
    local RM_W, RM_HDR, RM_ROW, RM_GAP, RM_MAXROWS, RM_PILL = 208, 36, 32, 4, 7, 46
    local RM_KEYS = {LeftShift="LShift",RightShift="RShift",LeftControl="LCtrl",RightControl="RCtrl",LeftAlt="LAlt",RightAlt="RAlt",
        Return="Enter",Backspace="Back",Escape="Esc",Space="Space",Tab="Tab",CapsLock="Caps",Insert="Ins",Delete="Del",
        PageUp="PgUp",PageDown="PgDn",MouseButton1="LMB",MouseButton2="RMB",MouseButton3="MMB"}
    local function rmKeyName(k)
        if not k then return "None" end
        local n = (typeof(k) == "EnumItem") and k.Name or tostring(k)
        return RM_KEYS[n] or n
    end
    local function rmViewport()
        local cam = workspace.CurrentCamera
        return cam and cam.ViewportSize or Vector2.new(1280,720)
    end
    function RM.fit()
        local v = rmViewport()
        local base = math.clamp(math.min(v.X / 900, v.Y / 520), 0.8, 1.15)
        return base * (tonumber(cfgGet("_remote_scale", 100)) or 100) / 100
    end
    function RM.clamp()
        if not RM.holder then return end
        local v = rmViewport()
        local sz = RM.holder.Size
        local x = math.clamp(RM.px or 0, 0, math.max(0, v.X - sz.X.Offset))
        local y = math.clamp(RM.py or 0, 0, math.max(0, v.Y - sz.Y.Offset))
        RM.px, RM.py = x, y
        RM.holder.Position = UDim2.new(0,x,0,y)
    end
    function RM.savePos()
        local v = rmViewport()
        cfgSet("_remote_x", (RM.px or 0) / math.max(v.X, 1)); cfgSet("_remote_y", (RM.py or 0) / math.max(v.Y, 1))
    end
    function RM.restorePos()
        local v = rmViewport()
        RM.px = (tonumber(cfgGet("_remote_x", 0.012)) or 0.012) * v.X
        RM.py = (tonumber(cfgGet("_remote_y", 0.30)) or 0.30) * v.Y
        RM.clamp()
    end
    JL._remoteRestorePos = function() RM.restorePos() end
    function RM.setLogical(lw, lh)
        RM.lw, RM.lh = lw, lh
        local s = RM.s or 1
        RM.canvas.Size = UDim2.new(0,lw,0,lh)
        RM.holder.Size = UDim2.new(0,lw * s,0,lh * s)
        RM.clamp()
    end
    function RM.applyScale()
        if not RM.built then return end
        RM.s = RM.fit(); RM.scale.Scale = RM.s
        RM.setLogical(RM.lw or RM_PILL, RM.lh or RM_PILL)
    end
    function RM.applyOpacity()
        if not RM.built then return end
        local t = 1 - (tonumber(cfgGet("_remote_opacity", 94)) or 94) / 100
        RM.panel.BackgroundTransparency = t; RM.hdr.BackgroundTransparency = t; RM.hdrFix.BackgroundTransparency = t; RM.pill.BackgroundTransparency = t
    end
    local function rmCount()
        local n = 0
        for _,it in ipairs(RM.items) do
            if it.kind == "toggle" then local ok,v = pcall(it.ret.Get, it.ret); if ok and v then n = n + 1 end end
        end
        return n
    end
    function RM.updateBadge()
        if not RM.built then return end
        local n = rmCount()
        RM.hdrBadge.Visible = n > 0; RM.hdrBadgeTxt.Text = n .. " on"
        RM.pillBadge.Visible = n > 0; RM.pillBadgeTxt.Text = tostring(n)
    end
    function RM.layout(animate)
        if not RM.built then return end
        local n = #RM.items
        local shown = math.min(n, RM_MAXROWS)
        local bodyH = (n == 0) and 36 or (shown * (RM_ROW + RM_GAP) - RM_GAP)
        RM.panelH = RM_HDR + 6 + bodyH + 8
        RM.list.Position = UDim2.new(0,6,0,RM_HDR + 6); RM.list.Size = UDim2.new(1,-12,0,bodyH)
        RM.list.CanvasSize = UDim2.new(0,0,0,n * (RM_ROW + RM_GAP))
        RM.empty.Visible = (n == 0)
        if RM.open then
            RM.setLogical(RM_W, RM.panelH)
            if animate then tw(RM.panel,{Size = UDim2.new(1,0,0,RM.panelH)},.3,Enum.EasingStyle.Quint)
            else RM.panel.Size = UDim2.new(1,0,0,RM.panelH) end
        end
    end
    function RM.setOpen(open, instant)
        open = open and true or false
        RM.open = open; cfgSet("_remote_open", open)
        if not RM.built then return end
        local anim = (not instant) and cfgGet("_anim", true) ~= false
        RM.tok = (RM.tok or 0) + 1; local tok = RM.tok
        if open then
            RM.setLogical(RM_W, RM.panelH)
            RM.panel.Visible = true
            if anim then
                RM.panel.Size = UDim2.new(1,0,0,RM_PILL)
                tw(RM.panel,{Size = UDim2.new(1,0,0,RM.panelH)},.36,Enum.EasingStyle.Quint)
                tw(RM.pillScale,{Scale = 0},.14)
                trackedDelay(.15, function() if RM.tok == tok and RM.pill then RM.pill.Visible = false end end)
            else
                RM.panel.Size = UDim2.new(1,0,0,RM.panelH); RM.pill.Visible = false
            end
        else
            if anim then
                tw(RM.panel,{Size = UDim2.new(1,0,0,RM_PILL)},.26,Enum.EasingStyle.Quint)
                trackedDelay(.27, function()
                    if RM.tok ~= tok or not RM.pill then return end
                    RM.panel.Visible = false; RM.setLogical(RM_PILL, RM_PILL)
                    RM.pill.Visible = true; RM.pillScale.Scale = 0.5
                    tw(RM.pillScale,{Scale = 1},.32,Enum.EasingStyle.Back)
                end)
            else
                RM.panel.Visible = false; RM.setLogical(RM_PILL, RM_PILL); RM.pill.Visible = true; RM.pillScale.Scale = 1
            end
        end
        RM.updateBadge()
    end
    -- перетаскивание: за шапку или за кружок; короткое касание без движения считается нажатием
    local function rmDrag(handle, onTap)
        handle.InputBegan:Connect(function(i)
            if i.UserInputType ~= Enum.UserInputType.MouseButton1 and i.UserInputType ~= Enum.UserInputType.Touch then return end
            local startIn = Vector2.new(i.Position.X, i.Position.Y)
            local sx, sy = RM.px or 0, RM.py or 0
            local moved = false
            local c1, c2
            c1 = keep(UIS.InputChanged:Connect(function(m)
                if m.UserInputType == Enum.UserInputType.MouseMovement or m.UserInputType == Enum.UserInputType.Touch then
                    local d = Vector2.new(m.Position.X, m.Position.Y) - startIn
                    if not moved and d.Magnitude > 6 then moved = true end
                    if moved then RM.px, RM.py = sx + d.X, sy + d.Y; RM.clamp() end
                end
            end))
            c2 = keep(UIS.InputEnded:Connect(function(e)
                if e.UserInputType == Enum.UserInputType.MouseButton1 or e.UserInputType == Enum.UserInputType.Touch then
                    c1:Disconnect(); c2:Disconnect()
                    if moved then RM.savePos() elseif onTap then onTap() end
                end
            end))
        end)
    end
    local function rmFlash(row, strokeObj)
        tw(row,{BackgroundColor3 = ACCENTS[1]},.07)
        tw(strokeObj,{Color = ACCENTS[1]},.07)
        trackedDelay(.16, function()
            if row.Parent then
                local on = row:GetAttribute("on")
                tw(row,{BackgroundColor3 = on and C.badgeHi or C.btnBg},.24); tw(strokeObj,{Color = C.border},.24)
            end
        end)
    end
    local function rmMakeRow(item)
        local row = Instance.new("TextButton"); row.Size = UDim2.new(0,RM_W - 16 - 4,0,RM_ROW); row.BackgroundColor3 = C.btnBg; row.BorderSizePixel = 0
        row.AutoButtonColor = false; row.Text = ""; row.LayoutOrder = item.order; row.Parent = RM.list
        corner(8, row); local st = stroke(C.border, 1, row)
        local label = newTxt({Parent=row,Text=item.name,Font=GB,Size=11,Sz=UDim2.new(1,-66,1,0),Pos=UDim2.new(0,10,0,0),Z=3})
        item.row = row
        local function pressFx() rmFlash(row, st) end
        if item.kind == "toggle" then
            local sw = mkSwitch(row, UDim2.new(1,-44,0.5,-9), item.ret:Get() and true or false, ACCENTS[1])
            item.refresh = function()
                local on = item.ret:Get() and true or false
                row:SetAttribute("on", on); sw.Set(on)
                tw(row,{BackgroundColor3 = on and C.badgeHi or C.btnBg},.2)
                tw(label,{TextColor3 = on and C.txt or C.dim},.2)
            end
            item.refresh()
            item.ret:Watch(function() item.refresh(); RM.updateBadge() end)
            row.MouseButton1Click:Connect(function() item.ret:Click() end)
        elseif item.kind == "button" then
            local ch = spChev(row, "right", C.dim, 4); ch.Position = UDim2.new(1,-16,0.5,0)
            row.MouseButton1Click:Connect(function() pressFx(); item.ret:Click() end)
        elseif item.kind == "keybind" then
            local chip = Instance.new("Frame"); chip.Size = UDim2.new(0,48,0,20); chip.AnchorPoint = Vector2.new(1,0.5); chip.Position = UDim2.new(1,-8,0.5,0)
            chip.BackgroundColor3 = C.input; chip.BorderSizePixel = 0; chip.Parent = row; corner(6, chip); stroke(C.border, 1, chip)
            local kt = newTxt({Parent=chip,Text=rmKeyName(item.ret:Get()),Font=GB,Size=10,Color=C.dim,XAlign=Enum.TextXAlignment.Center,Z=4})
            item.ret:Watch(function(k) kt.Text = rmKeyName(k) end)
            if item.ret.OnPulse then item.ret:OnPulse(pressFx) end
            row.MouseButton1Click:Connect(function() pressFx(); item.ret:Press() end)
        end
        row.MouseEnter:Connect(function()
            if touchLast() then return end
            if not row:GetAttribute("on") then tw(row,{BackgroundColor3 = C.btnHov},.12) end
        end)
        row.MouseLeave:Connect(function()
            tw(row,{BackgroundColor3 = row:GetAttribute("on") and C.badgeHi or C.btnBg},.12)
        end)
        -- появление строки
        row.BackgroundTransparency = 1; label.TextTransparency = 1
        tw(row,{BackgroundTransparency = 0},.25); tw(label,{TextTransparency = 0},.25)
    end

    function RM.build()
        if RM.built then return end
        RM.built = true
        local gui = registerHubGui(Instance.new("ScreenGui"), "Remote"); gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 998
        local okp = pcall(function() gui.Parent = game:GetService("CoreGui") end); if not okp or not gui.Parent then gui.Parent = PG end
        RM.gui = gui
        table.insert(JL._extraRoots, gui)
        -- holder: размер в пикселях (его двигаем), canvas: логический размер + UIScale
        local holder = Instance.new("Frame"); holder.BackgroundTransparency = 1; holder.BorderSizePixel = 0; holder.Size = UDim2.new(0,RM_PILL,0,RM_PILL); holder.Parent = gui
        local canvas = Instance.new("Frame"); canvas.BackgroundTransparency = 1; canvas.BorderSizePixel = 0; canvas.Size = UDim2.new(0,RM_PILL,0,RM_PILL); canvas.Parent = holder
        local sc = Instance.new("UIScale"); sc.Parent = canvas
        RM.holder, RM.canvas, RM.scale = holder, canvas, sc

        -- развёрнутая панель
        local panel = Instance.new("Frame"); panel.Size = UDim2.new(1,0,0,RM_HDR); panel.BackgroundColor3 = C.panel; panel.BorderSizePixel = 0
        panel.ClipsDescendants = true; panel.Visible = false; panel.Parent = canvas; corner(12, panel); stroke(C.border, 1, panel)
        RM.panel = panel
        local hdr = Instance.new("Frame"); hdr.Size = UDim2.new(1,0,0,RM_HDR); hdr.BackgroundColor3 = C.pHdr; hdr.BorderSizePixel = 0; hdr.Parent = panel; corner(12, hdr)
        local hfix = Instance.new("Frame"); hfix.Size = UDim2.new(1,0,0,12); hfix.Position = UDim2.new(0,0,1,-12); hfix.BackgroundColor3 = C.pHdr; hfix.BorderSizePixel = 0; hfix.Parent = hdr
        local hline = Instance.new("Frame"); hline.Size = UDim2.new(1,0,0,1); hline.Position = UDim2.new(0,0,1,0); hline.BackgroundColor3 = C.divLine; hline.BorderSizePixel = 0; hline.Parent = hdr
        RM.hdr, RM.hdrFix = hdr, hfix
        for i = 0,2 do -- «ручка» для перетаскивания
            local d = Instance.new("Frame"); d.Size = UDim2.new(0,3,0,3); d.Position = UDim2.new(0,10 + i * 5,0.5,-1); d.BackgroundColor3 = C.dim; d.BorderSizePixel = 0; d.ZIndex = 3; d.Parent = hdr; corner(2, d)
        end
        local title = newTxt({Parent=hdr,Text=RM.opts.Title or "Remote",Font=GB,Size=12,Sz=UDim2.new(0,70,1,0),Pos=UDim2.new(0,30,0,0),Z=3})
        RM.title = title
        local bdg = Instance.new("Frame"); bdg.Size = UDim2.new(0,40,0,16); bdg.Position = UDim2.new(0,92,0.5,-8); bdg.BackgroundColor3 = ACCENTS[1]; bdg.BackgroundTransparency = 0.8; bdg.BorderSizePixel = 0
        bdg.Visible = false; bdg.ZIndex = 3; bdg.Parent = hdr; corner(8, bdg)
        RM.hdrBadge = bdg
        RM.hdrBadgeTxt = newTxt({Parent=bdg,Text="0 on",Font=GB,Size=10,Color=ACCENTS[1],XAlign=Enum.TextXAlignment.Center,Z=4})
        local drag = Instance.new("TextButton"); drag.Size = UDim2.new(1,-70,1,0); drag.BackgroundTransparency = 1; drag.Text = ""; drag.AutoButtonColor = false; drag.ZIndex = 2; drag.Parent = hdr
        rmDrag(drag, nil)
        local function hdrBtn(x, kind, fn)
            local b = Instance.new("TextButton"); b.Size = UDim2.new(0,26,0,26); b.Position = UDim2.new(1,x,0.5,-13); b.BackgroundColor3 = C.btnBg; b.BorderSizePixel = 0; b.Text = ""
            b.AutoButtonColor = false; b.ZIndex = 4; b.Parent = hdr; corner(7, b); stroke(C.border, 1, b)
            local ic = spIcon(kind, b, 14, C.dim, 5); ic.Position = UDim2.new(0.5,-7,0.5,-7)
            b.MouseEnter:Connect(function() if not touchLast() then tw(b,{BackgroundColor3 = C.btnHov},.12) end end)
            b.MouseLeave:Connect(function() tw(b,{BackgroundColor3 = C.btnBg},.12) end)
            b.MouseButton1Click:Connect(fn)
            return b
        end
        hdrBtn(-62, "window", function() Win:Toggle() end)
        hdrBtn(-32, "minus", function() RM.setOpen(false) end)

        local list = Instance.new("ScrollingFrame"); list.BackgroundTransparency = 1; list.BorderSizePixel = 0; list.ScrollBarThickness = 2; list.ScrollBarImageColor3 = ACCENTS[1]
        list.CanvasSize = UDim2.new(0,0,0,0); list.Parent = panel
        local ll = Instance.new("UIListLayout"); ll.Padding = UDim.new(0,RM_GAP); ll.SortOrder = Enum.SortOrder.LayoutOrder; ll.Parent = list
        RM.list = list
        RM.empty = newTxt({Parent=panel,Text="Use Edit Remote Items to choose toggles, buttons and keybinds",Font=GM,Size=10,Color=C.dim,Wrap=true,XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(1,-24,0,30),Pos=UDim2.new(0,12,0,RM_HDR + 10)})

        -- свёрнутая «таблетка»
        local pill = Instance.new("TextButton"); pill.Size = UDim2.new(0,RM_PILL,0,RM_PILL); pill.BackgroundColor3 = C.panel; pill.BorderSizePixel = 0; pill.Text = ""
        pill.AutoButtonColor = false; pill.Parent = canvas; corner(RM_PILL / 2, pill); stroke(ACCENTS[1], 1.5, pill)
        RM.pill = pill
        RM.pillScale = Instance.new("UIScale"); RM.pillScale.Parent = pill
        local mi = spIcon("menu", pill, 20, ACCENTS[1], 3); mi.Position = UDim2.new(0.5,-10,0.5,-10)
        local pb = Instance.new("Frame"); pb.Size = UDim2.new(0,18,0,18); pb.Position = UDim2.new(1,-16,0,-2); pb.BackgroundColor3 = C.togOn; pb.BorderSizePixel = 0
        pb.Visible = false; pb.ZIndex = 6; pb.Parent = pill; corner(9, pb)
        RM.pillBadge = pb
        RM.pillBadgeTxt = newTxt({Parent=pb,Text="0",Font=GB,Size=10,Color=Color3.new(1,1,1),XAlign=Enum.TextXAlignment.Center,Z=7})
        rmDrag(pill, function() RM.setOpen(true) end)

        RM.s = RM.fit(); sc.Scale = RM.s
        RM.restorePos()
        RM.applyOpacity()
        for _,it in ipairs(RM.items) do rmMakeRow(it) end
        RM.layout(false)
        RM.open = cfgGet("_remote_open", not touchLast()) == true
        RM.setLogical(RM_PILL, RM_PILL)
        RM.setOpen(RM.open, true)
        keep(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function() RM.applyScale(); RM.restorePos() end))
    end

    local function rmPinnedMap()
        local map = cfgGet("_remote_pins", {})
        return type(map) == "table" and map or {}
    end
    function RM.isPinned(id)
        return rmPinnedMap()[id] == true
    end
    function RM.savePins(map)
        cfgSet("_remote_pins", map)
    end
    function RM.findItem(id)
        for i,item in ipairs(RM.items) do if item.id == id then return i,item end end
    end
    function RM.removeItem(id)
        local index = RM.findItem(id)
        if not index then return end
        table.remove(RM.items, index)
        for i,item in ipairs(RM.items) do item.order = i end
        if RM.built then RM.layout(true); RM.updateBadge() end
        RM.refresh()
    end
    function RM.refresh()
        local on = cfgGet("_remote_on", true) ~= false
        if on and #RM.items > 0 then
            RM.build()
            if RM.gui then RM.gui.Enabled = true end
        elseif RM.gui then
            RM.gui:Destroy()
            RM.gui, RM.built = nil, false
        end
    end
    JL._remoteRefresh = function() RM.refresh() end
    function RM.addItem(item)
        if item.id then
            local _,existing = RM.findItem(item.id)
            if existing then existing.ret = item.ret; existing.name = item.name; return existing end
        end
        item.order = #RM.items + 1
        RM.items[#RM.items + 1] = item
        if RM.built then
            rmMakeRow(item); RM.layout(true); RM.updateBadge()
        end
        RM.refresh()
        return item
    end
    function RM.setEditMode(enabled)
        RM.editMode = enabled == true
        JL._remoteEditActive = RM.editMode
        for _,button in ipairs(JL._metaButtons or {}) do
            if button and button.Parent then button.Visible = not RM.editMode end
        end
        for _,entry in ipairs(RM.available) do
            if entry.setEditLayout then entry.setEditLayout(RM.editMode) end
            if entry.pinButton then
                entry.pinButton.Visible = RM.editMode
                entry.pinButton.Text = RM.isPinned(entry.id) and "✓" or "+"
                entry.pinButton.BackgroundColor3 = RM.isPinned(entry.id) and ACCENTS[1] or C.btnBg
            end
        end
        if RM.editMode then
            JL:Notify({Title = "Remote Edit Mode", Desc = "Browse the tabs and tap + beside a supported control to pin it. Tap ✓ to remove it.", Type = "Info", Duration = 5})
        else
            JL:Notify({Title = "Remote Edit Mode", Desc = "Editing finished.", Type = "Success", Duration = 2})
        end
        return RM.editMode
    end
    function RM.togglePin(entry)
        local map = {}; for id,value in pairs(rmPinnedMap()) do map[id] = value end
        if map[entry.id] then
            map[entry.id] = nil
            RM.savePins(map)
            RM.removeItem(entry.id)
        else
            map[entry.id] = true
            RM.savePins(map)
            RM.addItem({id = entry.id, kind = entry.kind, name = entry.name, ret = entry.ret})
        end
        if entry.pinButton then
            entry.pinButton.Text = RM.isPinned(entry.id) and "✓" or "+"
            entry.pinButton.BackgroundColor3 = RM.isPinned(entry.id) and ACCENTS[1] or C.btnBg
        end
        return RM.isPinned(entry.id)
    end
    function RM.clearPins()
        RM.savePins({})
        RM.items = {}
        for _,entry in ipairs(RM.available) do
            if entry.pinButton then
                entry.pinButton.Text = "+"
                entry.pinButton.BackgroundColor3 = C.btnBg
            end
        end
        RM.refresh()
    end
    function RM.destroy()
        if RM.gui then pcall(function() RM.gui:Destroy() end) end
        for _,entry in ipairs(RM.available) do
            if entry.pinButton then pcall(function() entry.pinButton:Destroy() end) end
        end
        RM.gui, RM.built, RM.items, RM.available = nil, false, {}, {}
        RM.editMode = false
        JL._remoteEditActive = false
        for _,button in ipairs(JL._metaButtons or {}) do
            if button and button.Parent then button.Visible = true end
        end
        JL._remote = nil
    end
    -- Remote = true разрешает игроку закреплять функцию, но не добавляет её автоматически.
    JL._remoteAttach = function(kind, o, ret)
        if not o or not o.Remote or type(ret) ~= "table" or not ret.Row then return end
        local nm = (type(o.Remote) == "table" and o.Remote.Name) or o.Name or kind
        local baseId = tostring(o.Flag or (kind:lower() .. ":" .. tostring(nm)))
        RM.idCounts[baseId] = (RM.idCounts[baseId] or 0) + 1
        local id = baseId .. ":" .. tostring(RM.idCounts[baseId])
        local entry = {id = id, kind = kind:lower(), name = tostring(nm), ret = ret}
        -- Toggle owns its layout closure; this keeps the label and switch in sync.
        if entry.kind == "toggle" and type(ret._remoteEditLayout) == "function" then
            entry.setEditLayout = ret._remoteEditLayout
        end
        local pin = Instance.new("TextButton")
        pin.Name = "JLRemotePin"; pin.Size = UDim2.new(0,22,0,22); pin.AnchorPoint = Vector2.new(1,0.5)
        pin.Position = UDim2.new(1,-4,0.5,0); pin.BackgroundColor3 = C.btnBg; pin.BorderSizePixel = 0
        pin.AutoButtonColor = false; pin.Text = RM.isPinned(id) and "✓" or "+"; pin.Font = GB; pin.TextSize = 15
        pin.TextColor3 = Color3.new(1,1,1); pin.Visible = RM.editMode; pin.ZIndex = 20; pin.Parent = ret.Row
        if entry.setEditLayout then entry.setEditLayout(RM.editMode) end
        corner(6,pin); stroke(C.border,1,pin)
        pin.MouseButton1Click:Connect(function()
            if RM.editMode then RM.togglePin(entry) end
        end)
        entry.pinButton = pin
        RM.available[#RM.available + 1] = entry
        if RM.isPinned(id) then RM.addItem({id=id,kind=entry.kind,name=entry.name,ret=ret}) end
    end

    -- публичный объект: Win:Remote(...)
    local RemoteAPI = {}
    function RemoteAPI:Toggle(o)
        o = o or {}
        local state = cfgGet(o.Flag, o.Default or false) == true
        local watchers, ret = {}, {}
        local function fire(v) for _,w in ipairs(watchers) do pcall(w, v) end end
        ret.Get = function() return state end
        ret.Click = function()
            state = not state; cfgSet(o.Flag, state)
            if o.Callback then pcall(o.Callback, state) end
            fire(state)
        end
        ret.Set = function(_, v) state = v and true or false; cfgSet(o.Flag, state); fire(state) end
        ret.Watch = function(_, fn) watchers[#watchers + 1] = fn end
        if o.Key then keep(UIS.InputBegan:Connect(function(i,gp) if not gp and not JL._listening and i.KeyCode == o.Key then ret.Click() end end)) end
        RM.addItem({kind = "toggle", name = o.Name or "Toggle", ret = ret})
        return ret
    end
    function RemoteAPI:Button(o)
        o = o or {}
        local ret = {Click = function() if o.Callback then pcall(o.Callback) end end}
        if o.Key then keep(UIS.InputBegan:Connect(function(i,gp) if not gp and not JL._listening and i.KeyCode == o.Key then ret.Click() end end)) end
        RM.addItem({kind = "button", name = o.Name or "Button", ret = ret})
        return ret
    end
    function RemoteAPI:Keybind(o)
        o = o or {}
        local key = o.Key or o.Default
        local pulses, ret = {}, {}
        local function run() if o.Callback then pcall(o.Callback) end end
        ret.Get = function() return key end
        ret.Press = function() run() end
        ret.Watch = function() end
        ret.OnPulse = function(_, fn) pulses[#pulses + 1] = fn end
        if key then keep(UIS.InputBegan:Connect(function(i,gp)
            if not gp and not JL._listening and i.KeyCode == key then run(); for _,p in ipairs(pulses) do pcall(p) end end
        end)) end
        RM.addItem({kind = "keybind", name = o.Name or "Keybind", ret = ret})
        return ret
    end
    function RemoteAPI:Show() cfgSet("_remote_on", true); RM.refresh() end
    function RemoteAPI:Hide() if RM.gui then RM.gui.Enabled = false end end
    function RemoteAPI:SetOpen(v) RM.refresh(); if RM.built then RM.setOpen(v) end end
    function RemoteAPI:Edit(enabled)
        if enabled == nil then enabled = not RM.editMode end
        return RM.setEditMode(enabled)
    end
    function RemoteAPI:IsOpen() return RM.open end
    function RemoteAPI:SetPosition(ud)
        RM.refresh()
        if RM.built and ud then
            local v = rmViewport()
            RM.px = ud.X.Scale * v.X + ud.X.Offset; RM.py = ud.Y.Scale * v.Y + ud.Y.Offset
            RM.clamp(); RM.savePos()
        end
    end
    function RemoteAPI:Destroy() RM.destroy() end
    function RM.resetPos() cfgSet("_remote_x", 0.012); cfgSet("_remote_y", 0.30); RM.restorePos() end
    function Win:Remote(ropts)
        RM.opts = ropts or RM.opts or {}
        if RM.title and RM.opts.Title then RM.title.Text = RM.opts.Title end
        if RM.opts.Open ~= nil and not cfgHas("_remote_open") then cfgSet("_remote_open", RM.opts.Open) end
        if RM.opts.Key then
            keep(UIS.InputBegan:Connect(function(i,gp)
                if gp or JL._listening then return end
                if i.KeyCode == RM.opts.Key and RM.built then RM.setOpen(not RM.open) end
            end))
        end
        RM.refresh()
        JL._remote = RemoteAPI
        return RemoteAPI
    end
    table.insert(JL._unloadHooks, function() RM.destroy() end)
    table.insert(JL._themeHooks, function()
        if RM.built then
            pcall(function() RM.list.ScrollBarImageColor3 = ACCENTS[1] end)
            pcall(function() RM.hdrBadge.BackgroundColor3 = ACCENTS[1]; RM.hdrBadgeTxt.TextColor3 = ACCENTS[1] end)
        end
    end)
    function Win:Settings()
        local sTab = self:Tab({Icon = "settings", Type = "Custom", Name = "Settings", _SettingsTab = true})
        local root = sTab.Frame
        local ACC = ACCENTS[1]
        local navW = 146
        local PW = IW - navW - 8
        local nav = Instance.new("Frame"); nav.Size = UDim2.new(0,navW,1,0); nav.BackgroundColor3 = C.panel; nav.BorderSizePixel = 0; nav.Parent = root; corner(10,nav); stroke(C.border,1,nav)
        newTxt({Parent=nav,Text=opts.Title or "JustLib",Font=GB,Size=15,Sz=UDim2.new(1,-28,0,20),Pos=UDim2.new(0,14,0,14)})
        newTxt({Parent=nav,Text="Settings · v" .. JL.Version,Font=GM,Size=10,Color=C.dim,Sz=UDim2.new(1,-28,0,14),Pos=UDim2.new(0,14,0,35)})
        local nl = Instance.new("Frame"); nl.Size = UDim2.new(1,-28,0,1); nl.Position = UDim2.new(0,14,0,58); nl.BackgroundColor3 = C.divLine; nl.BackgroundTransparency = 0.4; nl.BorderSizePixel = 0; nl.Parent = nav
        local navList = Instance.new("ScrollingFrame"); navList.Name = "SettingsNavigation"; navList.Size = UDim2.new(1,-16,1,-74); navList.Position = UDim2.new(0,8,0,68)
        navList.BackgroundTransparency = 1; navList.BorderSizePixel = 0; navList.ClipsDescendants = true
        navList.ScrollBarThickness = 3; navList.ScrollBarImageColor3 = ACC; navList.ScrollingDirection = Enum.ScrollingDirection.Y
        navList.Active = true; navList.ScrollingEnabled = true
        navList.CanvasSize = UDim2.new(0,0,0,0); navList.AutomaticCanvasSize = Enum.AutomaticSize.Y; navList.Parent = nav
        local nlay = Instance.new("UIListLayout"); nlay.Padding = UDim.new(0,4); nlay.SortOrder = Enum.SortOrder.LayoutOrder; nlay.Parent = navList
        local navPadding = Instance.new("UIPadding"); navPadding.PaddingBottom = UDim.new(0,16); navPadding.Parent = navList
        local card = Instance.new("Frame"); card.Size = UDim2.new(1,-(navW + 8),1,0); card.Position = UDim2.new(0,navW + 8,0,0); card.BackgroundColor3 = C.panel; card.BorderSizePixel = 0; card.Parent = root; corner(10,card); stroke(C.border,1,card)
        local pgTitle = newTxt({Parent=card,Text="",Font=GB,Size=16,Sz=UDim2.new(1,-32,0,20),Pos=UDim2.new(0,16,0,12)})
        local pgSub = newTxt({Parent=card,Text="",Font=GM,Size=10,Color=C.dim,Sz=UDim2.new(1,-32,0,14),Pos=UDim2.new(0,16,0,34)})
        local cl = Instance.new("Frame"); cl.Size = UDim2.new(1,-32,0,1); cl.Position = UDim2.new(0,16,0,56); cl.BackgroundColor3 = C.divLine; cl.BackgroundTransparency = 0.4; cl.BorderSizePixel = 0; cl.Parent = card
        local holder = Instance.new("Frame"); holder.Size = UDim2.new(1,0,1,-60); holder.Position = UDim2.new(0,0,0,60); holder.BackgroundTransparency = 1; holder.ClipsDescendants = true; holder.Parent = card
        local pages = {}; local pOrd = 0
        local function showPage(name)
            for n,p in pairs(pages) do
                local on = (n == name)
                p.sf.Visible = on; p.bar.Visible = on
                p.btn.BackgroundTransparency = on and 0.86 or 1; p.lbl.TextColor3 = on and ACC or C.dim
            end
            pgTitle.Text = name; pgSub.Text = pages[name].sub
        end
        local function newPage(name,sub)
            pOrd = pOrd + 1
            local sf = Instance.new("ScrollingFrame"); sf.Name = "JLSettingsPage_" .. tostring(name); sf:SetAttribute("JLSearchPage", tostring(name)); sf.Size = UDim2.new(1,0,1,0); sf.BackgroundTransparency = 1; sf.BorderSizePixel = 0; sf.ScrollBarThickness = 3
            sf.ScrollBarImageColor3 = ACC; sf.CanvasSize = UDim2.new(0,0,0,0); sf.Visible = false; sf.Parent = holder
            local L = Instance.new("UIListLayout"); L.SortOrder = Enum.SortOrder.LayoutOrder; L.Parent = sf; pad(3,5,3,0,sf)
            L:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function() sf.CanvasSize = UDim2.new(0,0,0,unscaleWin(L.AbsoluteContentSize.Y) + 8) end)
            local nb = Instance.new("TextButton"); nb.Size = UDim2.new(1,0,0,32); nb.BackgroundColor3 = ACC; nb.BackgroundTransparency = 1; nb.BorderSizePixel = 0; nb.AutoButtonColor = false
            nb.Text = ""; nb.LayoutOrder = pOrd; nb.Parent = navList; corner(7,nb)
            local lbl = newTxt({Parent=nb,Text=name,Font=GB,Size=12,Color=C.dim,Sz=UDim2.new(1,-20,1,0),Pos=UDim2.new(0,14,0,0)})
            local bar = Instance.new("Frame"); bar.Size = UDim2.new(0,3,0,16); bar.Position = UDim2.new(0,0,0.5,-8); bar.BackgroundColor3 = ACC; bar.BorderSizePixel = 0; bar.Visible = false; bar.Parent = nb; corner(2,bar)
            pages[name] = {sf = sf, btn = nb, lbl = lbl, bar = bar, sub = sub}
            JL._searchPageTargets[sf] = function()
                if pages[name].sf.Visible then return false end
                showPage(name)
                return true
            end
            nb.MouseButton1Click:Connect(function() showPage(name) end)
            return sf
        end
        local rowOrd = 0
        local function mkRow(sf,title,desc,ctrlW)
            rowOrd = rowOrd + 1
            local labW = PW - 32 - ctrlW - 14
            local th = fitH(title, 13, GB, labW, 0, 0); local dh = desc and fitH(desc, 10, GM, labW, 0, 0) or 0
            local h = math.max(48, th + dh + (desc and 24 or 22))
            local row = Instance.new("Frame"); row.Name = "JLSettingsRow"; row:SetAttribute("JLSearchSection", tostring(title)); row.Size = UDim2.new(1,0,0,h); row.BackgroundTransparency = 1; row.BorderSizePixel = 0; row.LayoutOrder = rowOrd; row.Parent = sf
            if JL._searchRegister then JL._searchRegister({Name = title, Kind = "Settings", Row = row}) end
            newTxt({Parent=row,Text=title,Font=GB,Size=13,Wrap=true,Sz=UDim2.new(0,labW,0,th),Pos=UDim2.new(0,16,0,desc and 10 or math.floor((h - th) / 2))})
            if desc then newTxt({Parent=row,Text=desc,Font=GM,Size=10,Color=C.dim,Wrap=true,Sz=UDim2.new(0,labW,0,dh),Pos=UDim2.new(0,16,0,10 + th + 3)}) end
            local sep = Instance.new("Frame"); sep.Size = UDim2.new(1,-32,0,1); sep.Position = UDim2.new(0,16,1,-1); sep.BackgroundColor3 = C.divLine; sep.BackgroundTransparency = 0.6; sep.BorderSizePixel = 0; sep.Parent = row
            local ctrl = Instance.new("Frame"); ctrl.Size = UDim2.new(0,ctrlW,0,28); ctrl.AnchorPoint = Vector2.new(1,0.5); ctrl.Position = UDim2.new(1,-16,0.5,0); ctrl.BackgroundTransparency = 1; ctrl.Parent = row
            return row, ctrl
        end
        local resetters = {}
        local function addSwitch(sf,title,desc,flag,default,onChange)
            local _,ctrl = mkRow(sf, title, desc, 34)
            local state = cfgGet(flag, default)
            local sw = mkSwitch(ctrl, UDim2.new(0,0,0.5,-9), state, ACC)
            local function setState(value)
                state = value == true
                sw.Set(state)
                cfgSet(flag, state)
                if onChange then onChange(state) end
            end
            local hit = Instance.new("TextButton"); hit.Size = UDim2.new(1,0,1,0); hit.BackgroundTransparency = 1; hit.Text = ""; hit.Parent = ctrl
            hit.MouseButton1Click:Connect(function() setState(not state) end)
            resetters[#resetters + 1] = function() setState(default) end
            JL._registry[flag] = {Set = function(_,value) setState(value) end, Get = function() return state end}
            JL._noSave[flag] = nil
        end
        local function addSlider(sf,title,desc,flag,default,vmin,vmax,step,suffix,onChange)
            local _,ctrl = mkRow(sf, title, desc, 210)
            local cur = tonumber(cfgGet(flag, default)) or default
            local vl = newTxt({Parent=ctrl,Text=fmtNum(cur,0) .. suffix,Font=GB,Size=11,Color=C.dim,XAlign=Enum.TextXAlignment.Right,Sz=UDim2.new(0,46,1,0),Pos=UDim2.new(1,-46,0,0)})
            local bar
            local function setValue(value)
                cur = snap(tonumber(value) or default, vmin, vmax, step)
                if bar then bar.Set(cur, true) end
                vl.Text = fmtNum(cur,0) .. suffix
                cfgSet(flag, cur)
                if onChange then onChange(cur) end
            end
            bar = mkSliderBar(ctrl, UDim2.new(0,7,0.5,-3), UDim2.new(1,-68,0,6), ACC, vmin, vmax, step, cur, function(v)
                cur = v
                vl.Text = fmtNum(v,0) .. suffix
                cfgSet(flag, v)
                if onChange then onChange(v) end
            end)
            resetters[#resetters + 1] = function() setValue(default) end
            JL._registry[flag] = {Set = function(_,value) setValue(value) end, Get = function() return cur end}
            JL._noSave[flag] = nil
        end
        local function addButton(sf,title,desc,text,danger,fn)
            local _,ctrl = mkRow(sf, title, desc, 100)
            local b = Instance.new("TextButton"); b.Size = UDim2.new(1,0,1,0); b.BackgroundColor3 = danger and C.danger or C.btnBg; b.BorderSizePixel = 0; b.Text = text
            b.Font = GB; b.TextSize = 12; b.TextColor3 = Color3.new(1,1,1); b.Parent = ctrl; corner(7,b)
            if not danger then stroke(C.border,1,b) end
            b.MouseButton1Click:Connect(fn)
        end
        local function addValue(sf,title,desc,text)
            local _,ctrl = mkRow(sf, title, desc, 170)
            newTxt({Parent=ctrl,Text=text,Font=GB,Size=11,Color=C.dim,XAlign=Enum.TextXAlignment.Right})
        end
        local pA = newPage("Interface", "Appearance, themes and interface controls")
        addSlider(pA, "UI Scale", "Enlarges or shrinks the whole window", "_uiscale", 100, 70, 130, 5, "%", function(v)
            userScale = v / 100; uiScale.Scale = userScale
        end)
        addSlider(pA, "Background Blur", "Blurs the game behind the hub while it is open", "_blur", 0, 0, 100, 1, "%", function(v)
            blurPct = v; applyBlur()
        end)
        addSlider(pA, "Window Backdrop", "Opacity of the dark panel behind the sections", "_backdrop", 65, 0, 100, 1, "%", function(v)
            backdropV = v; if opts.Backdrop ~= false then backdrop.BackgroundTransparency = 1 - v / 100 end
        end)
        local function addSectionsPerPage(sf)
            local _,ctrl = mkRow(sf, "Sections per Page", "Auto uses 4 columns on wide screens and 2 on narrow screens. Fixed 2, 3 or 4 expands the library to fit where the screen allows. Changes apply instantly.", 210)
            local modes = {"Auto","2","3","4"}
            local currentMode = tostring(cfgGet("_sections_per_page", "Auto"))
            if currentMode ~= "2" and currentMode ~= "3" and currentMode ~= "4" then currentMode = "Auto" end
            local pick = Instance.new("TextButton")
            pick.Size = UDim2.new(1,0,0,28)
            pick.BackgroundColor3 = C.btnBg
            pick.BorderSizePixel = 0
            pick.AutoButtonColor = false
            pick.Font = GB
            pick.TextSize = 11
            pick.TextColor3 = C.txt
            pick.Parent = ctrl
            corner(7,pick); stroke(C.border,1,pick)
            local function paintMode()
                pick.Text = currentMode == "Auto" and "  Auto   ·   Click to change" or ("  " .. currentMode .. " sections   ·   Click to change")
            end
            local function setMode(value)
                currentMode = tostring(value)
                if currentMode ~= "2" and currentMode ~= "3" and currentMode ~= "4" then currentMode = "Auto" end
                paintMode()
                cfgSet("_sections_per_page", currentMode)
                local nextVis = currentMode == "Auto"
                    and (vp.X - SBW - GAP - 30 >= (150 * 4 + COLGAP * 3 + PADIN * 2 + 8) and 4 or 2)
                    or tonumber(currentMode)
                local nextCWW = nextVis >= 3
                    and math.max(340,vp.X - SBW - GAP - 30)
                    or math.clamp(math.max(opts.Width or 640,nextVis * 150 + (nextVis - 1) * COLGAP + PADIN * 2 + 8),340,math.max(340,vp.X - SBW - GAP - 30))
                local nextIW = nextCWW - 2 * PADIN
                local nextUsable = nextIW - 8
                local nextColW = math.floor((nextUsable - (nextVis - 1) * COLGAP) / nextVis)
                if nextVis ~= VIS or nextCWW ~= CWW then
                    VIS, CWW, WW, IW, usable = nextVis, nextCWW, SBW + GAP + nextCWW, nextIW, nextUsable
                    colW, listW = nextColW, nextUsable
                    local targetSize = UDim2.new(0,WW,0,WH)
                    if animOn then
                        tw(win,{Size=targetSize},.38,Enum.EasingStyle.Quint,Enum.EasingDirection.Out)
                        tw(backdrop,{Size=UDim2.new(0,CWW,0,WH)},.38,Enum.EasingStyle.Quint,Enum.EasingDirection.Out)
                        tw(content,{Size=UDim2.new(0,CWW,0,WH)},.38,Enum.EasingStyle.Quint,Enum.EasingDirection.Out)
                        if JL._secondaryHost then tw(JL._secondaryHost,{Size=UDim2.new(0,CWW,0,WH)},.38,Enum.EasingStyle.Quint,Enum.EasingDirection.Out) end
                        if topBar then tw(topBar,{Size=UDim2.new(0,CWW,0,topBar.Size.Y.Offset)},.38,Enum.EasingStyle.Quint,Enum.EasingDirection.Out) end
                    else
                        win.Size = targetSize
                        backdrop.Size = UDim2.new(0,CWW,0,WH)
                        content.Size = UDim2.new(0,CWW,0,WH)
                        if JL._secondaryHost then JL._secondaryHost.Size = UDim2.new(0,CWW,0,WH) end
                        if topBar then topBar.Size = UDim2.new(0,CWW,0,topBar.Size.Y.Offset) end
                    end
                    for _,reflow in ipairs(JL._gridLayouts or {}) do pcall(reflow,nextVis,nextColW) end
                    if JL._setToolsRail then pcall(JL._setToolsRail,JL._toolsRailOpen == true) end
                    if AM and AM.panel then
                        local panelW = math.min(math.max(300,CWW-8),440)
                        AM.panel.Size = UDim2.new(0,panelW,1,0)
                        AM.panel.Position = UDim2.new(0,SBW+GAP+CWW-panelW,0,0)
                    end
                end
            end
            pick.MouseButton1Click:Connect(function()
                local index = table.find(modes,currentMode) or 1
                setMode(modes[index % #modes + 1])
            end)
            paintMode()
            resetters[#resetters + 1] = function() setMode("Auto") end
            JL._registry["_sections_per_page"] = {Set = function(_,value) setMode(value) end, Get = function() return currentMode end}
            JL._noSave["_sections_per_page"] = nil
        end
        addSectionsPerPage(pA)
        addSwitch(pA, "Show FPS", "FPS counter on the badge", "_showfps", true, function(v) fpsL.Visible = v end)
        addSwitch(pA, "Animations", "Tab slide and open/close animations", "_anim", true, function(v) animOn = v end)
        addSwitch(pA, "Sidebar Labels", "Tab names under the sidebar icons. Takes effect the next time the hub starts", "_sidebar_labels", opts.SidebarLabels == true, function()
            JL:Notify({Title = "Sidebar", Desc = "Restart the hub to apply", Type = "Info", Duration = 3})
        end)
        cfgSet("_multihub_tabs", _workspace.MultiHubTabsEnabled ~= false)
        addSwitch(pA, "Multi-Hub Tabs", "Allows different HubIds to stay open together as separate tabs. When disabled, a new hub replaces the currently running hub.", "_multihub_tabs", _workspace.MultiHubTabsEnabled ~= false, function(v)
            _workspace.MultiHubTabsEnabled = v == true
            saveWorkspaceSettings()
        end)
        local pT = pA
        rowOrd = rowOrd + 1
        local themeIntro = Instance.new("Frame"); themeIntro.Size = UDim2.new(1,0,0,26); themeIntro.BackgroundTransparency = 1; themeIntro.LayoutOrder = rowOrd; themeIntro.Parent = pT
        newTxt({Parent=themeIntro,Text="Pick a palette — everything on screen repaints live",Font=GM,Size=11,Color=C.dim,Sz=UDim2.new(1,-32,1,0),Pos=UDim2.new(0,16,0,0)})
        rowOrd = rowOrd + 1
        local themeCols = math.max(1, math.floor((PW - 32 + 8) / 136))
        local themeRows = math.ceil(#JL._themeOrder / themeCols)
        local themeGridH = themeRows > 0 and (themeRows * 74 + (themeRows - 1) * 8) or 0
        local themeGrid = Instance.new("Frame"); themeGrid.Size = UDim2.new(1,-32,0,themeGridH); themeGrid.Position = UDim2.new(0,16,0,0); themeGrid.BackgroundTransparency = 1; themeGrid.LayoutOrder = rowOrd; themeGrid.Parent = pT
        local tgl = Instance.new("UIGridLayout"); tgl.CellSize = UDim2.new(0,128,0,74); tgl.CellPadding = UDim2.new(0,8,0,8); tgl.SortOrder = Enum.SortOrder.LayoutOrder; tgl.Parent = themeGrid
        table.insert(JL._noRepaintRoots, themeGrid)
        local themeCards = {}
        local function paintCards()
            for nm,ref in pairs(themeCards) do
                local on = (nm == JL._currentTheme)
                ref.sub.Text = on and "Active" or ""
                ref.ring.Thickness = on and 2 or 1
            end
        end
        for i,nm in ipairs(JL._themeOrder) do
            local th = JL._themes[nm]
            local card = Instance.new("Frame"); card.Size = UDim2.new(0,128,0,74); card.BackgroundColor3 = th.panel; card.BorderSizePixel = 0; card.LayoutOrder = i; card.Parent = themeGrid
            corner(9,card); local ring = stroke(th.accents[1],1,card)
            local prevBar = Instance.new("Frame"); prevBar.Size = UDim2.new(1,-12,0,28); prevBar.Position = UDim2.new(0,6,0,6); prevBar.BackgroundColor3 = th.pHdr; prevBar.BorderSizePixel = 0; prevBar.Parent = card; corner(6,prevBar)
            local dotsHolder = Instance.new("Frame"); dotsHolder.Size = UDim2.new(0,0,0,10); dotsHolder.Position = UDim2.new(0.5,0,0.5,-5); dotsHolder.AnchorPoint = Vector2.new(0.5,0); dotsHolder.BackgroundTransparency = 1; dotsHolder.Parent = prevBar
            local dl = Instance.new("UIListLayout"); dl.FillDirection = Enum.FillDirection.Horizontal; dl.Padding = UDim.new(0,4); dl.SortOrder = Enum.SortOrder.LayoutOrder; dl.Parent = dotsHolder
            dl:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function() dotsHolder.Size = UDim2.new(0,dl.AbsoluteContentSize.X,0,10) end)
            for k = 1,4 do
                local dot = Instance.new("Frame"); dot.Size = UDim2.new(0,10,0,10); dot.BackgroundColor3 = th.accents[k] or th.accents[1]; dot.BorderSizePixel = 0; dot.LayoutOrder = k; dot.Parent = dotsHolder; corner(5,dot)
            end
            newTxt({Parent=card,Text=nm,Font=GB,Size=12,Color=th.txt,XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(1,-8,0,16),Pos=UDim2.new(0,4,0,40)})
            local sub = newTxt({Parent=card,Text="",Font=GM,Size=9,Color=th.accents[1],XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(1,-8,0,12),Pos=UDim2.new(0,4,0,57)})
            local btn = Instance.new("TextButton"); btn.Size = UDim2.new(1,0,1,0); btn.BackgroundTransparency = 1; btn.Text = ""; btn.Parent = card
            themeCards[nm] = {card = card, ring = ring, sub = sub}
            btn.MouseButton1Click:Connect(function() JL:SetTheme(nm); paintCards() end)
        end
        paintCards()
        local pI = pA
        do
            local _,ctrl = mkRow(pI, "Menu Key", "Click, then press a key. Esc cancels, Backspace clears", 84)
            local chip = mkKeyChip(ctrl, UDim2.new(0,0,0.5,-11), hotkey and hotkey.Name or "None", function(k)
                hotkey = k; cfgSet("_hotkey", k and k.Name or "None")
            end)
            JL._registry["_hotkey"] = {Set = function(_,value)
                local key = keyFromName(tostring(value or "None"))
                hotkey = key
                chip.Set(key)
                cfgSet("_hotkey", key and key.Name or "None")
            end, Get = function() return hotkey and hotkey.Name or "None" end}
            JL._noSave["_hotkey"] = nil
            resetters[#resetters + 1] = function() local k = keyFromName(opts.Hotkey and opts.Hotkey.Name or "RightShift"); hotkey = k; chip.Set(k); cfgSet("_hotkey", k and k.Name or "None") end
        end
        do
            local _,ctrl = mkRow(pI, "Badge Position", "Where the small FPS badge sits on screen", 190)
            local function apply(name)
                local p = BPOS[name:lower()]
                if p then
                    _workspace.BadgePosition = p
                    tw(badge2,{Position = p},.3,Enum.EasingStyle.Back,Enum.EasingDirection.Out)
                end
                cfgSet("_badgepos", name)
            end
            local seg = mkSegmented(ctrl, UDim2.new(0,0,0,0), UDim2.new(1,0,1,0), {"Top","Center","Bottom"}, tostring(cfgGet("_badgepos","Top")), ACC, apply)
            JL._registry["_badgepos"] = {Set = function(_,value) seg.Set(value, true); apply(value) end, Get = function() return cfgGet("_badgepos","Top") end}
            JL._noSave["_badgepos"] = nil
            resetters[#resetters + 1] = function() seg.Set("Top", true); apply("Top") end
        end
        do
            local _,ctrl = mkRow(pI, "Tooltip Position", "Which side of a control its hover tooltip appears on", 260)
            local function applyTooltipSide(value) cfgSet("_tooltip_side", value) end
            local seg = mkSegmented(ctrl, UDim2.new(0,0,0,0), UDim2.new(1,0,1,0), {"Top","Bottom","Left","Right"}, tostring(cfgGet("_tooltip_side","Right")), ACC, applyTooltipSide)
            JL._registry["_tooltip_side"] = {Set = function(_,value) seg.Set(value, true); applyTooltipSide(value) end, Get = function() return cfgGet("_tooltip_side","Right") end}
            JL._noSave["_tooltip_side"] = nil
            resetters[#resetters + 1] = function() seg.Set("Right", true); applyTooltipSide("Right") end
        end
        local pPrivacy = newPage("Privacy", "Hide your identity on your screen while recording")
        addSwitch(pPrivacy, "Streamer Mode", "Locally masks your username and display name in visible UI text, including the hub, player list and overhead labels", "_streamer_mode", false, function(v)
            JL:SetStreamerMode(v)
        end)
        JL:SetStreamerMode(cfgGet("_streamer_mode", false) == true)
        local pN = newPage("Notifications", "What shows, where, and for how long")
        addSwitch(pN, "Show Regular", "Info / success notifications", "_notify_show_regular", true, function() end)
        addSwitch(pN, "Show Warnings", "Yellow warning notifications", "_notify_show_warning", true, function() end)
        addSwitch(pN, "Show Errors", "Red error notifications", "_notify_show_error", true, function() end)
        addSlider(pN, "Default Duration", "How long a notification stays, unless it sets its own Duration", "_notify_duration", 5, 2, 15, 1, "s", function() end)
        do
            local _,ctrl = mkRow(pN, "Notify Side", "Which corner of the screen notifications appear in", 260)
            local function applyNotifySide(value)
                cfgSet("_notify_side", value)
                if JL._notifyReposition then JL._notifyReposition() end
            end
            local seg = mkSegmented(ctrl, UDim2.new(0,0,0,0), UDim2.new(1,0,1,0), {"TopLeft","TopRight","BottomLeft","BottomRight"}, tostring(cfgGet("_notify_side","TopRight")), ACC, applyNotifySide)
            JL._registry["_notify_side"] = {Set = function(_,value) seg.Set(value, true); applyNotifySide(value) end, Get = function() return cfgGet("_notify_side","TopRight") end}
            JL._noSave["_notify_side"] = nil
            resetters[#resetters + 1] = function() seg.Set("TopRight", true); applyNotifySide("TopRight") end
        end
        addSwitch(pN, "Hide On Click", "Close a notification when its body is clicked", "_notify_hide_on_click", false, function() end)
        addSwitch(pN, "Notify Stack", "Repeated notifications with the same text pile into one, shown as x1, x2...", "_notify_stack", false, function() end)
        addButton(pN, "Test Notification", "Sends a sample notification with your current settings", "Send", false, function()
            JL:Notify({Title = "Test Notification", Desc = "This is what your notifications look like.", Type = "Info"})
        end)
        local pV = newPage("Preview UI", "Settings for the Preview tab")
        local function pvApply() if JL._preview and JL._preview.ApplySettings then JL._preview:ApplySettings() end end
        addSwitch(pV, "Auto Rotate", "Spins the model on the Preview page. Drag to rotate by hand, scroll or pinch to zoom", "_pv_autorotate", true, function() pvApply() end)
        addSlider(pV, "Rotate Speed", "Degrees per second for Auto Rotate", "_pv_rotspeed", 40, 5, 180, 5, "°/s", function() pvApply() end)
        addSlider(pV, "Card Size", "Minimum width of the cards in the grid", "_pv_card", 140, 100, 240, 10, "px", function() pvApply() end)
        addSwitch(pV, "Animations", "Modal and asset card animations", "_pv_anim", true, function() end)
        addSwitch(pV, "Remember Last Tab", "Reopens the Preview tab on the tab and page you used last", "_pv_remember", true, function() end)
        addButton(pV, "Open Preview", "Creates the Preview tab if it does not exist and switches to it", "Open", false, function()
            if JL._preview then JL._preview:Open() else JL:Notify({Title = "Preview UI", Desc = "No Preview created. Use JL:Preview()", Type = "Warn", Duration = 3}) end
        end)
        local pD = newPage("Addons", "Extensions loaded from the Addons folder")
        addSwitch(pD, "Enable Addons", "Allows addon files to be loaded. Open the Utility Sidebar from Home to manage them. Addons execute with full access: only use trusted code.", "_addons_on", false, function(v) AM.setEnabled(v) end)
        -- Run boot after the addon manager and its UI dependencies are fully defined.
        AM.boot()
        addSwitch(pD, "Version Warnings", "Warns when an addon was made for a different JustLib version", "_addons_warn", true, function() end)
        addButton(pD, "Reload Addons", "Re-reads the folder and restarts running addons", "Reload", false, function()
            AM.scan(); if AM.panel then AM.refresh() else AM.openLibrary() end
        end)
        addValue(pD, "Folder", "Put .lua / .txt files here. Mark functions with --@toggle / --@button / --@slider / --@dropdown above them", AM.dir)
        local pR = newPage("Remote", "Floating quick-access panel for toggles, buttons and keybinds")
        addButton(pR, "Edit Remote Items", "Enter edit mode, browse your tabs and pin supported controls with the + button beside them", "Edit", false, function()
            RM.setEditMode(not RM.editMode)
        end)
        addButton(pR, "Clear All Pins", "Removes every function from Remote UI", "Clear", false, function()
            if confirmDialog("Clear Remote UI", "Remove all pinned functions from Remote UI?", {Danger = true, ConfirmText = "Clear"}) then
                RM.clearPins()
            end
        end)
        addSwitch(pR, "Show Remote", "Shows the floating panel only when at least one function is pinned", "_remote_on", true, function() RM.refresh() end)
        addSlider(pR, "Remote Scale", "Size of the floating panel", "_remote_scale", 100, 70, 150, 5, "%", function() RM.applyScale() end)
        addSlider(pR, "Remote Opacity", "How solid the panel and its button are", "_remote_opacity", 94, 40, 100, 2, "%", function() RM.applyOpacity() end)
        addButton(pR, "Expand / Collapse", "Opens the panel or folds it into a small button", "Toggle", false, function()
            RM.refresh(); if RM.built then RM.setOpen(not RM.open) end
        end)
        addButton(pR, "Reset Position", "Moves the panel back to its default place", "Reset", false, function() RM.resetPos() end)
        local pP = newPage("Presets", "Save and load snapshots of your enabled features")
        addSwitch(pP, "Auto Save", "Remembers this hub's toggles and values between launches. Library settings are managed separately below", "_autosave", true, function(v)
            JL._autoSave = v
            if v then cfgFlush() end
        end)
        addSwitch(pP, "Save Settings", "Includes JustXLibrary interface settings when you create or rewrite a preset", "_preset_save_settings", false, function() end)
        addSwitch(pP, "Global Settings", "Shares JustXLibrary interface settings with other hubs using this library. Game toggles remain separate", "_global_settings", _workspace.GlobalSettingsEnabled, function(v)
            if v then
                hubConfig.ClearPresetSettingsOverrides()
                for flag,val in pairs(_globalSettingsData) do
                    if isLibrarySetting(flag) then
                        if flag == "_theme" then
                            pcall(function() JL:SetTheme(val) end)
                        else
                            local ctrl = JL._registry[flag]
                            if ctrl and ctrl.Set then pcall(function() ctrl:Set(val) end) end
                        end
                    end
                end
                if JL._notifyReposition then pcall(JL._notifyReposition) end
                if JL._remoteRefresh then pcall(JL._remoteRefresh) end
                if JL._remoteRestorePos then pcall(JL._remoteRestorePos) end
            end
        end)
        local profileNameBox
        do
            local _,ctrl = mkRow(pP, "Preset Name", "Used by \"Save As New\" below", 180)
            profileNameBox = Instance.new("TextBox"); profileNameBox.Size = UDim2.new(1,0,0,26); profileNameBox.BackgroundColor3 = C.pHdr
            profileNameBox.BorderSizePixel = 0; profileNameBox.Font = GB; profileNameBox.TextSize = 12; profileNameBox.TextColor3 = C.txt
            profileNameBox.PlaceholderText = "my-preset"; profileNameBox.PlaceholderColor3 = C.dim; profileNameBox.ClearTextOnFocus = false
            profileNameBox.Text = ""; profileNameBox.Parent = ctrl; corner(6,profileNameBox); stroke(C.border,1,profileNameBox)
        end
        rowOrd = rowOrd + 1
        local selRow = Instance.new("Frame"); selRow.Size = UDim2.new(1,0,0,48); selRow.BackgroundTransparency = 1; selRow.LayoutOrder = rowOrd; selRow.Parent = pP
        newTxt({Parent=selRow,Text="Saved Presets",Font=GB,Size=13,Sz=UDim2.new(0,PW - 220,0,20),Pos=UDim2.new(0,16,0,14)})
        local selCtrl = Instance.new("Frame"); selCtrl.Size = UDim2.new(0,170,0,26); selCtrl.Position = UDim2.new(1,-186,0,11); selCtrl.BackgroundTransparency = 1; selCtrl.Parent = selRow
        local selBtn = Instance.new("TextButton"); selBtn.Size = UDim2.new(1,0,1,0); selBtn.BackgroundColor3 = C.btnBg; selBtn.AutoButtonColor = false; selBtn.BorderSizePixel = 0; selBtn.Text = ""; selBtn.Parent = selCtrl; corner(6,selBtn); stroke(C.border,1,selBtn)
        local selLbl = newTxt({Parent=selBtn,Text="— none —",Font=GB,Size=11,Sz=UDim2.new(1,-24,1,0),Pos=UDim2.new(0,8,0,0)})
        local selArr = newTxt({Parent=selBtn,Text="▼",Font=GB,Size=9,Color=C.dim,XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(0,20,1,0),Pos=UDim2.new(1,-20,0,0)})
        local sep2 = Instance.new("Frame"); sep2.Size = UDim2.new(1,-32,0,1); sep2.Position = UDim2.new(0,16,1,-1); sep2.BackgroundColor3 = C.divLine; sep2.BackgroundTransparency = 0.6; sep2.BorderSizePixel = 0; sep2.Parent = selRow
        local list2 = Instance.new("ScrollingFrame"); list2.Size = UDim2.new(1,-32,0,0); list2.Position = UDim2.new(0,16,0,44); list2.BackgroundColor3 = C.pHdr; list2.BorderSizePixel = 0
        list2.ClipsDescendants = true; list2.ScrollBarThickness = 3; list2.ScrollBarImageColor3 = C.border; list2.CanvasSize = UDim2.new(0,0,0,0); list2.Visible = false; list2.Parent = selRow; corner(6,list2); stroke(C.border,1,list2)
        local lay2 = Instance.new("UIListLayout"); lay2.SortOrder = Enum.SortOrder.LayoutOrder; lay2.Padding = UDim.new(0,2); lay2.Parent = list2; pad(4,4,4,4,list2)
        lay2:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function() list2.CanvasSize = UDim2.new(0,0,0,unscaleWin(lay2.AbsoluteContentSize.Y) + 8) end)
        local selectedProfile = (tostring(cfgGet("_autoload_name","")) ~= "") and cfgGet("_autoload_name","") or nil
        local open2 = false
        local function closeList2()
            open2 = false; selArr.Text = "▼"
            tw(list2,{Size = UDim2.new(1,-32,0,0)},.15); selRow.Size = UDim2.new(1,0,0,48)
            trackedDelay(.16, function() if not open2 then list2.Visible = false end end)
        end
        local function refreshProfiles()
            for _,c in ipairs(list2:GetChildren()) do if c:IsA("TextButton") then c:Destroy() end end
            local names = listProfiles()
            if selectedProfile and not table.find(names, selectedProfile) then selectedProfile = nil end
            selLbl.Text = selectedProfile or "— none —"
            for i,nm in ipairs(names) do
                local b = Instance.new("TextButton"); b.Size = UDim2.new(1,0,0,24); b.BackgroundColor3 = C.btnBg; b.BorderSizePixel = 0; b.AutoButtonColor = false
                b.Text = nm; b.Font = GB; b.TextSize = 11; b.TextColor3 = (nm == selectedProfile) and ACC or C.txt; b.LayoutOrder = i; b.Parent = list2; corner(5,b)
                b.MouseEnter:Connect(function() if touchLast() then return end tw(b,{BackgroundColor3 = C.btnHov},.1) end)
                b.MouseLeave:Connect(function() tw(b,{BackgroundColor3 = C.btnBg},.1) end)
                b.MouseButton1Click:Connect(function() selectedProfile = nm; selLbl.Text = nm; closeList2() end)
            end
        end
        selBtn.MouseButton1Click:Connect(function()
            open2 = not open2
            if open2 then
                refreshProfiles(); list2.Visible = true
                local h = math.min(#listProfiles() * 26 + 8, 130)
                selArr.Text = "▲"; tw(list2,{Size = UDim2.new(1,-32,0,h)},.18); selRow.Size = UDim2.new(1,0,0,48 + 4 + h)
            else closeList2() end
        end)
        refreshProfiles()
        addButton(pP, "Save As New", "Saves your currently enabled features under the name typed above", "Save", false, function()
            local nm = profileNameBox.Text:gsub("^%s+",""):gsub("%s+$","")
            if nm == "" then JL:Notify({Title = "Presets", Desc = "Type a name first", Type = "Warn", Duration = 3}); return end
            if saveProfile(nm) then
                JL:Notify({Title = "Preset Saved", Desc = "Saved \"" .. nm .. "\"", Type = "Success", Duration = 3})
                selectedProfile = safeFileName(nm); refreshProfiles()
            else
                JL:Notify({Title = "Presets", Desc = "Could not save — unsupported executor", Type = "Error", Duration = 4})
            end
        end)
        addButton(pP, "Load Selected", "Applies the selected preset's toggles immediately", "Load", false, function()
            if not selectedProfile then JL:Notify({Title = "Presets", Desc = "Pick a preset first", Type = "Warn", Duration = 3}); return end
            if loadProfile(selectedProfile) then
                JL:Notify({Title = "Preset Loaded", Desc = "Applied \"" .. selectedProfile .. "\"", Type = "Success", Duration = 3})
            else
                JL:Notify({Title = "Presets", Desc = "Could not load that preset", Type = "Error", Duration = 4})
            end
        end)
        addButton(pP, "Rewrite Selected", "Overwrites the selected preset with your current toggles", "Rewrite", false, function()
            if not selectedProfile then JL:Notify({Title = "Presets", Desc = "Pick a preset first", Type = "Warn", Duration = 3}); return end
            if saveProfile(selectedProfile) then
                JL:Notify({Title = "Preset Rewritten", Desc = "\"" .. selectedProfile .. "\" updated", Type = "Success", Duration = 3})
            end
        end)
        addButton(pP, "Delete Selected", "Permanently deletes the selected preset", "Delete", true, function()
            if not selectedProfile then JL:Notify({Title = "Presets", Desc = "Pick a preset first", Type = "Warn", Duration = 3}); return end
            local nm = selectedProfile
            if confirmDialog("Delete Preset", "Permanently delete \"" .. nm .. "\"?", {Danger = true, ConfirmText = "Delete", CancelText = "Cancel"}) then
                deleteProfile(nm)
                if cfgGet("_autoload_name","") == nm then cfgSet("_autoload_name","") end
                selectedProfile = nil; refreshProfiles()
            end
        end)
        addSwitch(pP, "Auto Load On Start", "Loads the selected preset automatically every time the hub starts", "_autoload", false, function(v)
            if v then
                if not selectedProfile then
                    JL:Notify({Title = "Presets", Desc = "Pick a preset to auto-load first", Type = "Warn", Duration = 3})
                end
                cfgSet("_autoload_name", selectedProfile or "")
            end
        end)
        addValue(pP, "Config File", "Interface settings always save. Toggles and values save while Auto Save is on", _cfgFile or "not set (nothing is saved)")
        addButton(pP, "Copy Config", "Copies the whole saved config (interface + toggles) as JSON to the clipboard", "Copy", false, function()
            if setclipboard then
                setclipboard(HTTP:JSONEncode(_cfgData)); JL:Notify({Title = "Config", Desc = "Copied to clipboard", Type = "Success", Duration = 3})
            else JL:Notify({Title = "Config", Desc = "Clipboard is not supported by your executor", Type = "Error", Duration = 4}) end
        end)
        local importBox
        do
            rowOrd = rowOrd + 1
            local row = Instance.new("Frame"); row.Size = UDim2.new(1,0,0,72); row.BackgroundTransparency = 1; row.LayoutOrder = rowOrd; row.Parent = pP
            newTxt({Parent=row,Text="Import Config",Font=GB,Size=13,Sz=UDim2.new(1,-32,0,16),Pos=UDim2.new(0,16,0,8)})
            newTxt({Parent=row,Text="Paste a copied config below, then Import",Font=GM,Size=10,Color=C.dim,Sz=UDim2.new(1,-32,0,12),Pos=UDim2.new(0,16,0,24)})
            local pasteBg = Instance.new("Frame"); pasteBg.Size = UDim2.new(1,-32,0,28); pasteBg.Position = UDim2.new(0,16,0,40); pasteBg.BackgroundColor3 = C.pHdr; pasteBg.BorderSizePixel = 0; pasteBg.Parent = row; corner(6,pasteBg); stroke(C.border,1,pasteBg)
            importBox = Instance.new("TextBox"); importBox.Size = UDim2.new(1,-16,1,0); importBox.Position = UDim2.new(0,8,0,0); importBox.BackgroundTransparency = 1
            importBox.PlaceholderText = "Paste JSON here..."; importBox.PlaceholderColor3 = C.dim; importBox.Font = GB; importBox.TextSize = 11; importBox.TextColor3 = C.txt
            importBox.ClearTextOnFocus = false; importBox.Text = ""; importBox.Parent = pasteBg
            local sep = Instance.new("Frame"); sep.Size = UDim2.new(1,-32,0,1); sep.Position = UDim2.new(0,16,1,-1); sep.BackgroundColor3 = C.divLine; sep.BackgroundTransparency = 0.6; sep.BorderSizePixel = 0; sep.Parent = row
        end
        addButton(pP, "Import Pasted Config", "Applies any matching feature toggles found in the pasted text above", "Import", false, function()
            local raw = importBox.Text
            if not raw or raw:gsub("%s","") == "" then JL:Notify({Title = "Presets", Desc = "Paste a config first", Type = "Warn", Duration = 3}); return end
            local ok,data = pcall(HTTP.JSONDecode, HTTP, raw)
            if not ok or type(data) ~= "table" then JL:Notify({Title = "Presets", Desc = "That doesn't look like valid config JSON", Type = "Error", Duration = 4}); return end
            local applied = 0
            for flag,val in pairs(data) do
                local ctrl = JL._registry[flag]
                if ctrl and ctrl.Set then pcall(function() ctrl:Set(val) end); applied = applied + 1 end
            end
            JL:Notify({Title = "Config Imported", Desc = applied .. " setting(s) applied", Type = (applied > 0) and "Success" or "Warn", Duration = 4})
        end)
        local pDebug = newPage("Debug", "Library information and recovery tools")
        addButton(pDebug, "Reset interface", "Restores every setting on the Interface page", "Reset", true, function()
            if confirmDialog("Reset Settings", "Restore all interface settings to their defaults?", {Danger = true, ConfirmText = "Reset"}) then
                for _,fn in ipairs(resetters) do pcall(fn) end
            end
        end)
        addValue(pDebug, "Version", nil, "JustLib v" .. JL.Version)
        addValue(pDebug, "Tabs loaded", nil, tostring(_tabCount))
        addValue(pDebug, "Columns", "Visible at once. Left Shift + wheel scrolls sideways", tostring(VIS))
        addButton(pDebug, "Close Hub", "Fully unloads the hub", "Unload", true, function()
            if unloadDialog() then destroyHub() end
        end)
        showPage("Interface")
        AM.boot()
        RM.refresh()
        return sTab
    end
    trackedDefer(function()
        if _dead then return end
        if cfgGet("_autoload", false) then
            local nm = cfgGet("_autoload_name", "")
            if nm and nm ~= "" then pcall(loadProfile, nm) end
        end
    end)
    function Win:HomeTab(hopts)
        if homeTabInstance and not homeTabInstance:IsRemoved() then return homeTabInstance end
        hopts = hopts or {}
        local T = self:Tab({Name = hopts.Name or "Home", Icon = hopts.Icon or "house", Tooltip = hopts.Tooltip, Type = "Custom"})
        homeTabInstance = T
        local id = T.Id
        if tabUI[id] then tabUI[id].btn.LayoutOrder = -1000 end
        switchToTab(id)
        local root = T.Frame
        local scroll = Instance.new("ScrollingFrame"); scroll.Size = UDim2.new(1,0,1,0); scroll.BackgroundTransparency = 1; scroll.BorderSizePixel = 0
        scroll.ScrollBarThickness = 4; scroll.ScrollBarImageColor3 = ACCENTS[1]; scroll.CanvasSize = UDim2.new(0,0,0,0); scroll.Parent = root
        local listCon = Instance.new("Frame"); listCon.Size = UDim2.new(1,-6,0,0); listCon.Position = UDim2.new(0,3,0,3); listCon.BackgroundTransparency = 1; listCon.Parent = scroll
        local list = Instance.new("UIListLayout"); list.Padding = UDim.new(0,10); list.SortOrder = Enum.SortOrder.LayoutOrder; list.Parent = listCon
        list:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
            local h = unscaleWin(list.AbsoluteContentSize.Y)
            listCon.Size = UDim2.new(1,-6,0,h); scroll.CanvasSize = UDim2.new(0,0,0,h + 14)
        end)
        local ord = 0
        local function newCard(h)
            ord = ord + 1
            local c = Instance.new("Frame"); c.Size = UDim2.new(1,0,0,h); c.BackgroundColor3 = C.panel; c.BorderSizePixel = 0; c.LayoutOrder = ord; c.Parent = listCon
            corner(10,c); stroke(C.border,1,c)
            return c
        end
        do
            ord = ord + 1
            local row = Instance.new("Frame"); row.Size = UDim2.new(1,0,0,26); row.BackgroundTransparency = 1; row.LayoutOrder = ord; row.Parent = listCon
            newTxt({Parent=row,Text="Welcome to " .. (hopts.WelcomeTitle or opts.Title or "the Hub") .. "!",Font=GB,Size=17,Sz=UDim2.new(1,0,1,0),Pos=UDim2.new(0,2,0,0)})
        end
        do
            local card = newCard(50)
            local iconButton = Instance.new("ImageButton"); iconButton.Name = "PlaceActionsButton"; iconButton.Size = UDim2.new(0,36,0,36); iconButton.Position = UDim2.new(0,8,0,7); iconButton.BackgroundColor3 = C.pHdr; iconButton.BorderSizePixel = 0; iconButton.AutoButtonColor = false; iconButton.Parent = card; corner(8,iconButton)
            iconButton:SetAttribute("JLNoRepaint", true)
            local icon = Instance.new("ImageLabel"); icon.Size = UDim2.new(1,0,1,0); icon.BackgroundTransparency = 1; icon.BorderSizePixel = 0; icon.Parent = iconButton; corner(8,icon)
            icon:SetAttribute("JLNoRepaint", true)
            local actionGlyph = mkIcon(iconButton, "ellipsis", 15, 4); actionGlyph.AnchorPoint = Vector2.new(1,1); actionGlyph.Position = UDim2.new(1,-2,1,-2); actionGlyph.Size = UDim2.new(0,16,0,16); actionGlyph.BackgroundColor3 = C.panel; actionGlyph.BackgroundTransparency = 0.1
            local nameL = newTxt({Parent=card,Text="Loading place...",Font=GB,Size=12,Sz=UDim2.new(1,-112,0,18),Pos=UDim2.new(0,54,0,7)})
            local byL = newTxt({Parent=card,Text="Current experience",Font=GM,Size=9,Color=C.dim,Sz=UDim2.new(1,-112,0,14),Pos=UDim2.new(0,54,0,27)})
            local placeMeta = newTxt({Parent=card,Text="PLACE  " .. tostring(game.PlaceId),Font=GM,Size=9,Color=C.dim,Sz=UDim2.new(0,110,0,14),Pos=UDim2.new(1,-118,0,18)})
            placeMeta.TextXAlignment = Enum.TextXAlignment.Right
            trackedSpawn(function()
                local ok,info = pcall(function() return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId, Enum.InfoType.Asset) end)
                if ok and info then
                    nameL.Text = info.Name or "Unknown"
                    byL.Text = "by " .. ((info.Creator and info.Creator.Name) or "Unknown")
                    if info.IconImageAssetId and info.IconImageAssetId ~= 0 then icon.Image = "rbxassetid://" .. info.IconImageAssetId end
                end
            end)
            local actionOverlay
            local function closePlaceActions() if actionOverlay then actionOverlay:Destroy(); actionOverlay = nil end end
            local function openPlaceActions()
                closePlaceActions()
                actionOverlay = Instance.new("Frame"); actionOverlay.Name = "PlaceActionsMenu"; actionOverlay.Size = UDim2.new(1,0,1,0); actionOverlay.BackgroundColor3 = Color3.fromRGB(3,5,9); actionOverlay.BackgroundTransparency = 0.25; actionOverlay.BorderSizePixel = 0; actionOverlay.ZIndex = 90; actionOverlay.Parent = root
                local panel = Instance.new("Frame"); panel.Size = UDim2.new(0,270,0,220); panel.AnchorPoint = Vector2.new(0.5,0.5); panel.Position = UDim2.new(0.5,0,0.5,0); panel.BackgroundColor3 = C.panel; panel.BorderSizePixel = 0; panel.ZIndex = 91; panel.Parent = actionOverlay; corner(10,panel); stroke(C.border,1,panel)
                newTxt({Parent=panel,Text="PLACE ACTIONS",Font=GB,Size=10,Color=C.dim,Sz=UDim2.new(1,-48,0,14),Pos=UDim2.new(0,14,0,12),Z=92})
                local close = Instance.new("TextButton"); close.Size = UDim2.new(0,26,0,24); close.Position = UDim2.new(1,-36,0,6); close.Text = "×"; close.Font = GB; close.TextSize = 17; close.TextColor3 = C.txt; close.BackgroundColor3 = C.pHdr; close.BorderSizePixel = 0; close.ZIndex = 92; close.Parent = panel; corner(6,close); close.MouseButton1Click:Connect(closePlaceActions)
                local function action(label,iconName,y,callback)
                    local b = Instance.new("TextButton"); b.Size = UDim2.new(1,-24,0,28); b.Position = UDim2.new(0,12,0,y); b.BackgroundColor3 = C.btnBg; b.BorderSizePixel = 0; b.AutoButtonColor = false; b.Text = ""; b.ZIndex = 92; b.Parent = panel; corner(6,b); stroke(C.border,1,b)
                    local glyph = mkIcon(b,iconName,15,93); glyph.Position = UDim2.new(0,9,0.5,-7); glyph.Size = UDim2.new(0,15,0,15)
                    newTxt({Parent=b,Text=label,Font=GB,Size=11,Color=C.txt,Sz=UDim2.new(1,-42,1,0),Pos=UDim2.new(0,32,0,0),Z=93})
                    b.MouseButton1Click:Connect(function() closePlaceActions(); callback() end)
                    return b
                end
                action("Rejoin","refresh-cw",42,function() pcall(function() game:GetService("TeleportService"):TeleportToPlaceInstance(game.PlaceId,game.JobId,LP) end) end)
                action("Server hop","shuffle",76,function() pcall(function() game:GetService("TeleportService"):Teleport(game.PlaceId,LP) end) end)
                action("Join Lowest Server","users",110,function() joinLowestServer(game.PlaceId,function(msg) JL:Notify({Title="Server Hop",Desc=msg,Type="Error",Duration=4}) end) end)
                action("Open sub-places","layers",144,function() openSubPlaces(game.GameId) end)
                action("Copy Place ID","copy",178,function() if setclipboard then setclipboard(tostring(game.PlaceId)); JL:Notify({Title="Copied",Desc="Place ID copied",Type="Success",Duration=3}) end end)
            end
            iconButton.MouseButton1Click:Connect(openPlaceActions)
        end
        do
            pcall(function() AM.scan() end)
            ord = ord + 1
            local heading = Instance.new("Frame"); heading.Size = UDim2.new(1,0,0,20); heading.BackgroundTransparency = 1; heading.LayoutOrder = 9000; heading.Parent = listCon
            newTxt({Parent=heading,Text="ADDONS",Font=GB,Size=11,Color=C.txt,Sz=UDim2.new(0.6,0,1,0),Pos=UDim2.new(0,2,0,0)})
            local countText = newTxt({Parent=heading,Text="DISCOVER  ·  IMPORTED",Font=GM,Size=8,Color=C.dim,Sz=UDim2.new(0.4,0,1,0),Pos=UDim2.new(0.6,0,0,0)})
            countText.TextXAlignment = Enum.TextXAlignment.Right
            local browse = Instance.new("TextButton")
            browse.Name = "BrowseAllAddons"
            browse.Size = UDim2.new(0,76,0,20)
            browse.Position = UDim2.new(1,-78,0,0)
            browse.BackgroundColor3 = C.btnBg
            browse.BorderSizePixel = 0
            browse.AutoButtonColor = false
            browse.Text = "VIEW ALL  ›"
            browse.Font = GB
            browse.TextSize = 8
            browse.TextColor3 = ACCENTS[1]
            browse.Parent = heading
            corner(5,browse)
            countText.Size = UDim2.new(0.4,-82,1,0)
            browse.MouseButton1Click:Connect(function() AM.openLibrary() end)

            local gridHost = Instance.new("Frame"); gridHost.Name = "HomeAddonGrid"; gridHost.Size = UDim2.new(1,0,0,176); gridHost.BackgroundTransparency = 1; gridHost.LayoutOrder = 9001; gridHost.Parent = listCon
            local grid = Instance.new("UIGridLayout"); grid.CellSize = UDim2.new(0.5,-5,0,76); grid.CellPadding = UDim2.new(0,6,0,6); grid.SortOrder = Enum.SortOrder.LayoutOrder; grid.Parent = gridHost

            local function addonCard(data, order, isUser)
                local card = Instance.new("Frame"); card.Name = isUser and "UserAddonCard" or "BuiltinAddonCard"; if data.id then card:SetAttribute("AddonCatalogId",data.id) end; card.BackgroundColor3 = C.panel; card.BorderSizePixel = 0; card.LayoutOrder = order; card.Parent = gridHost; corner(9,card); stroke(C.border,1,card)
                local accent = Instance.new("Frame"); accent.Size = UDim2.new(0,3,1,-16); accent.Position = UDim2.new(0,0,0,8); accent.BackgroundColor3 = data.accent or ACCENTS[((order-1)%#ACCENTS)+1]; accent.BorderSizePixel = 0; accent.Parent = card; corner(2,accent)
                local glyph = mkIcon(card,data.icon or "puzzle",16,3); glyph.Position = UDim2.new(0,9,0,8); glyph.Size = UDim2.new(0,16,0,16)
                local title = newTxt({Parent=card,Text=tostring(data.name or "Addon"),Font=GB,Size=10,Color=C.txt,Sz=UDim2.new(1,-34,0,16),Pos=UDim2.new(0,31,0,8)})
                title.TextTruncate = Enum.TextTruncate.AtEnd
                local tag = newTxt({Parent=card,Text=isUser and (data.loaded and "ENABLED" or "USER ADDON") or "BUILT-IN PREVIEW",Font=GB,Size=6,Color=isUser and (data.loaded and Color3.fromRGB(110,220,160) or C.dim) or ACCENTS[1],Sz=UDim2.new(1,-18,0,10),Pos=UDim2.new(0,9,0,27)})
                local desc = newTxt({Parent=card,Text=tostring(data.desc or "Addon preview"),Font=GM,Size=8,Color=C.dim,Sz=UDim2.new(1,-18,0,12),Pos=UDim2.new(0,9,0,40)})
                desc.TextYAlignment = Enum.TextYAlignment.Top
                if isUser then
                    local action = Instance.new("TextButton"); action.Size = UDim2.new(1,-18,0,15); action.Position = UDim2.new(0,9,1,-18); action.BackgroundColor3 = C.btnBg; action.BorderSizePixel = 0; action.AutoButtonColor = false; action.Text = "MANAGE ADDON"; action.Font = GB; action.TextSize = 8; action.TextColor3 = C.txt; action.Parent = card; corner(5,action)
                    action.MouseButton1Click:Connect(function() AM.openLibrary() end)
                else
                    local info = Instance.new("TextButton"); info.Name="HomeAddonInfo"; info.Size=UDim2.new(0.5,-11,0,15); info.Position=UDim2.new(0,9,1,-18); info.BackgroundColor3=C.btnBg; info.BorderSizePixel=0; info.AutoButtonColor=false; info.Text="INFO"; info.Font=GB; info.TextSize=8; info.TextColor3=C.txt; info.Parent=card; corner(5,info)
                    local install = Instance.new("TextButton"); install.Name="HomeAddonInstall"; install.Size=UDim2.new(0.5,-11,0,15); install.Position=UDim2.new(0.5,2,1,-18); install.BackgroundColor3=data.accent or ACCENTS[1]; install.BorderSizePixel=0; install.AutoButtonColor=false; install.Text="INSTALL"; install.Font=GB; install.TextSize=8; install.TextColor3=Color3.new(1,1,1); install.Parent=card; corner(5,install)
                    info.MouseButton1Click:Connect(function()
                        local entry=data
                        for _,catalogEntry in ipairs(AM.catalog or {}) do
                            if catalogEntry.id==data.id then entry=catalogEntry; break end
                        end
                        amShowInfo(entry)
                    end)
                    install.MouseButton1Click:Connect(function()
                        if not data.id or AM.catalogDeleted[data.id] then return end
                        if data.url and data.file then
                            local ok, addon, state = amInstallCatalogEntry(data)
                            if not ok then
                                JL:Notify({Title="Addon Install",Desc=tostring(addon),Type="Error",Duration=5})
                                return
                            end
                            card.Visible=false
                            if AM.panel then AM.applySearch() end
                            if state == "start-failed" then
                                JL:Notify({Title="Addon Saved",Desc=tostring(data.name).." was saved, but failed to start. Check Installed.",Type="Warn",Duration=5})
                            elseif state == "already" then
                                JL:Notify({Title="Addon",Desc=tostring(data.name).." is already installed.",Type="Info",Duration=3})
                            else
                                JL:Notify({Title="Addon Installed",Desc=tostring(data.name).." was installed and enabled.",Type="Success",Duration=4})
                            end
                            return
                        end
                        AM.catalogInstalled[data.id]=true
                        card.Visible=false
                        if AM.applySearch and AM.panel then AM.applySearch() end
                        JL:Notify({Title="Addon Added",Desc=tostring(data.name).." moved to Installed (visual preview).",Type="Success",Duration=3})
                    end)
                end
            end

            -- Home shows only a small featured selection. The full catalogue lives behind View All.
            local samples = {
                {id="console",name="Console",icon="terminal",desc="A compact Lua console in the top bar.",author="JustXLibrary",version="1.1.0",category="UTILITY",file="Console.lua",url="https://raw.githubusercontent.com/JustUser-ALT/JustXLibrary/main/Addons/Console.lua",builtin=true},
                {id="server-finder",name="Server Finder",icon="globe",desc="Explore available servers and find a session.",builtin=true},
                {id="player-toolkit",name="Player Toolkit",icon="users",desc="Quick player lookups and useful actions.",builtin=true},
                {id="ui-themes",name="UI Themes",icon="palette",desc="Customize the look of your hub.",builtin=true}
            }
            local cardOrder = 1
            -- Keep featured cards in the Home tree even while installed.
            -- This lets amSyncHomeCatalogCards reveal them immediately after uninstall.
            for _,sample in ipairs(samples) do
                if not AM.catalogDeleted[sample.id] then
                    addonCard(sample,cardOrder,false)
                    cardOrder = cardOrder + 1
                end
            end
            gridHost.Size = UDim2.new(1,0,0,math.max(76,math.ceil((cardOrder-1)/2)*82))
            amSyncHomeCatalogCards()
            ord = ord + 1
        end
        do
            local h = 180
            local card = newCard(h)
            card.BackgroundTransparency = 1
            for _,child in ipairs(card:GetChildren()) do
                if child:IsA("UIStroke") then child.Transparency = 1 end
            end

            local playerCard = Instance.new("Frame")
            playerCard.Name = "PlayerCard"
            playerCard.Size = UDim2.new(1,-194,0,180)
            playerCard.Position = UDim2.new(0,0,0,0)
            playerCard.BackgroundColor3 = C.panel
            playerCard.BorderSizePixel = 0
            playerCard.ClipsDescendants = true
            playerCard.Parent = card
            corner(10,playerCard)
            stroke(C.border,1,playerCard)

            local profileAccent = Instance.new("Frame")
            profileAccent.Size = UDim2.new(0,3,1,-20)
            profileAccent.Position = UDim2.new(0,0,0,10)
            profileAccent.BackgroundColor3 = ACCENTS[1]
            profileAccent.BorderSizePixel = 0
            profileAccent.Parent = playerCard
            corner(2,profileAccent)

            newTxt({Parent=playerCard,Text="PLAYER PROFILE",Font=GB,Size=10,Color=C.dim,Sz=UDim2.new(1,-104,0,14),Pos=UDim2.new(0,14,0,10)})

            local statusChip = Instance.new("Frame")
            statusChip.Name = "PlayerStatus"
            statusChip.Size = UDim2.new(0,78,0,22)
            statusChip.Position = UDim2.new(1,-90,0,7)
            statusChip.BackgroundColor3 = C.pHdr
            statusChip.BorderSizePixel = 0
            statusChip.Parent = playerCard
            corner(7,statusChip)
            local statusDot = Instance.new("Frame")
            statusDot.Size = UDim2.new(0,6,0,6)
            statusDot.Position = UDim2.new(0,8,0.5,-3)
            statusDot.BackgroundColor3 = C.fpsGrn
            statusDot.BorderSizePixel = 0
            statusDot.Parent = statusChip
            corner(3,statusDot)
            newTxt({Parent=statusChip,Text="ONLINE",Font=GB,Size=9,Color=C.fpsGrn,Sz=UDim2.new(1,-20,1,0),Pos=UDim2.new(0,18,0,0)})

            local avatar = Instance.new("ImageLabel")
            avatar.Size = UDim2.new(0,64,0,64)
            avatar.Position = UDim2.new(0,14,0,48)
            avatar.BackgroundColor3 = C.pHdr
            avatar.BorderSizePixel = 0
            avatar.Parent = playerCard
            avatar:SetAttribute("JLNoRepaint", true)
            corner(32,avatar)
            trackedSpawn(function()
                local ok,content = pcall(function()
                    return game:GetService("Players"):GetUserThumbnailAsync(LP.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
                end)
                if ok then avatar.Image = content end
            end)

            newTxt({Parent=playerCard,Text="Welcome back,",Font=GM,Size=10,Color=C.dim,Sz=UDim2.new(1,-104,0,13),Pos=UDim2.new(0,90,0,48)})
            newTxt({Parent=playerCard,Text=LP.DisplayName,Font=GB,Size=16,Sz=UDim2.new(1,-104,0,22),Pos=UDim2.new(0,90,0,63)})
            newTxt({Parent=playerCard,Text="@" .. LP.Name,Font=GM,Size=10,Color=C.dim,Sz=UDim2.new(1,-104,0,14),Pos=UDim2.new(0,90,0,86)})

            local profileDivider = Instance.new("Frame")
            profileDivider.Size = UDim2.new(1,-28,0,1)
            profileDivider.Position = UDim2.new(0,14,0,122)
            profileDivider.BackgroundColor3 = C.border
            profileDivider.BorderSizePixel = 0
            profileDivider.Parent = playerCard

            local execName,execVer = detectExecutor()
            local executorText = execName or "Unknown"
            if execVer and execVer ~= "" then executorText = executorText .. " " .. tostring(execVer) end
            newTxt({Parent=playerCard,Text="EXECUTOR",Font=GB,Size=9,Color=C.dim,Sz=UDim2.new(0.48,-18,0,12),Pos=UDim2.new(0,14,0,132)})
            newTxt({Parent=playerCard,Text=executorText,Font=GB,Size=11,Color=execName and C.txt or C.dim,Sz=UDim2.new(0.48,-18,0,16),Pos=UDim2.new(0,14,0,148)})
            newTxt({Parent=playerCard,Text="ACCOUNT AGE",Font=GB,Size=9,Color=C.dim,Sz=UDim2.new(0.48,-18,0,12),Pos=UDim2.new(0.52,4,0,132)})
            newTxt({Parent=playerCard,Text=tostring(LP.AccountAge) .. " days",Font=GB,Size=11,Sz=UDim2.new(0.48,-18,0,16),Pos=UDim2.new(0.52,4,0,148)})

            local changelogFrame = Instance.new("Frame")
            changelogFrame.Name = "ChangelogFrame"
            changelogFrame.Size = UDim2.new(0,180,0,180)
            changelogFrame.Position = UDim2.new(1,-180,0,0)
            changelogFrame.BackgroundColor3 = C.panel
            changelogFrame.BorderSizePixel = 0
            changelogFrame.ClipsDescendants = true
            changelogFrame.Parent = card
            corner(9,changelogFrame)
            stroke(C.border,1,changelogFrame)

            local changelogAccent = Instance.new("Frame")
            changelogAccent.Size = UDim2.new(1,-20,0,2)
            changelogAccent.Position = UDim2.new(0,10,0,0)
            changelogAccent.BackgroundColor3 = ACCENTS[1]
            changelogAccent.BorderSizePixel = 0
            changelogAccent.Parent = changelogFrame
            corner(1,changelogAccent)

            newTxt({Parent=changelogFrame,Text="JUSTLIB  /  UPDATES",Font=GB,Size=8,Color=C.dim,Sz=UDim2.new(1,-72,0,12),Pos=UDim2.new(0,10,0,8)})
            newTxt({Parent=changelogFrame,Text="RELEASE HISTORY",Font=GB,Size=9,Color=C.txt,Sz=UDim2.new(1,-20,0,14),Pos=UDim2.new(0,10,0,20)})
            local changelogCount = # (type(hopts.Changelog) == "table" and hopts.Changelog or {})
            newTxt({Parent=changelogFrame,Text=tostring(changelogCount) .. " VERSIONS",Font=GB,Size=7,Color=ACCENTS[1],XAlign=Enum.TextXAlignment.Right,Sz=UDim2.new(0,64,0,12),Pos=UDim2.new(1,-74,0,9)})

            local changelogScroll = Instance.new("ScrollingFrame")
            changelogScroll.Name = "ChangelogList"
            changelogScroll.Size = UDim2.new(1,-12,1,-48)
            changelogScroll.Position = UDim2.new(0,6,0,42)
            changelogScroll.BackgroundTransparency = 1
            changelogScroll.BorderSizePixel = 0
            changelogScroll.ScrollBarThickness = 2
            changelogScroll.ScrollBarImageColor3 = ACCENTS[1]
            changelogScroll.ScrollingDirection = Enum.ScrollingDirection.Y
            changelogScroll.CanvasSize = UDim2.new(0,0,0,0)
            changelogScroll.Parent = changelogFrame

            changelogScroll.Active = true
            local changelogLayout = Instance.new("UIListLayout")
            changelogLayout.Padding = UDim.new(0,5)
            changelogLayout.SortOrder = Enum.SortOrder.LayoutOrder
            changelogLayout.Parent = changelogScroll

            local function refreshChangelogCanvas()
                changelogScroll.CanvasSize = UDim2.new(0,0,0,changelogLayout.AbsoluteContentSize.Y + 6)
            end
            changelogLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(refreshChangelogCanvas)

            local entries = type(hopts.Changelog) == "table" and hopts.Changelog or {}
            local entryCount = 0
            local function entryText(entry)
                local heading,description,version,changes
                if type(entry) == "table" then
                    heading = entry.Title or entry.Version or entry.Name
                    version = entry.Version
                    description = entry.Description or entry.Desc or entry.Text
                    changes = type(entry.Changes) == "table" and entry.Changes or {}
                else
                    description = entry
                    changes = {}
                end
                heading = heading ~= nil and tostring(heading) or nil
                version = version ~= nil and tostring(version) or nil
                description = description ~= nil and tostring(description) or ""
                return heading,description,version,changes
            end
            local function showChangelogDetails(entry,entryIndex)
                local heading,description,version,changes = entryText(entry)
                if not entryIndex then
                    for i,candidate in ipairs(entries) do
                        if candidate == entry then entryIndex = i; break end
                    end
                end
                entryIndex = entryIndex or 1
                local navigableCount = 0
                for _,candidate in ipairs(entries) do
                    local h,d = entryText(candidate)
                    if (h and h ~= "") or d ~= "" then navigableCount = navigableCount + 1 end
                end
                local existing = root:FindFirstChild("ChangelogDetailOverlay")
                if existing then existing:Destroy() end
                local camera = workspace.CurrentCamera
                local viewport = camera and camera.ViewportSize or Vector2.new(800,600)
                local panelW = math.min(320,math.max(250,viewport.X - 34))
                local panelH = math.min(280,math.max(215,viewport.Y - 100))
                local overlay = Instance.new("Frame")
                overlay.Name = "ChangelogDetailOverlay"
                overlay.Size = UDim2.new(1,0,1,0)
                overlay.BackgroundColor3 = Color3.fromRGB(3,5,9)
                overlay.BackgroundTransparency = 0.28
                overlay.BorderSizePixel = 0
                overlay.ZIndex = 80
                overlay.Parent = root
                local panel = Instance.new("Frame")
                panel.Name = "ChangelogDetailPanel"
                panel.Size = UDim2.new(0,panelW,0,panelH)
                panel.Position = UDim2.new(0.5,0,0.5,0)
                panel.AnchorPoint = Vector2.new(0.5,0.5)
                panel.BackgroundColor3 = C.panel
                panel.BorderSizePixel = 0
                panel.ClipsDescendants = true
                panel.ZIndex = 81
                panel.Parent = overlay
                corner(10,panel)
                stroke(C.border,1,panel)
                local rail = Instance.new("Frame")
                rail.Size = UDim2.new(0,3,1,-22)
                rail.Position = UDim2.new(0,0,0,11)
                rail.BackgroundColor3 = ACCENTS[1]
                rail.BorderSizePixel = 0
                rail.ZIndex = 82
                rail.Parent = panel
                corner(2,rail)
                newTxt({Parent=panel,Text="JUSTLIB  /  RELEASE ARCHIVE",Font=GB,Size=8,Color=C.dim,Sz=UDim2.new(1,-66,0,12),Pos=UDim2.new(0,15,0,12),Z=82})
                local close = Instance.new("TextButton")
                close.Name = "CloseChangelog"
                close.Size = UDim2.new(0,24,0,24)
                close.Position = UDim2.new(1,-34,0,7)
                close.BackgroundColor3 = C.pHdr
                close.BorderSizePixel = 0
                close.AutoButtonColor = false
                close.Text = "×"
                close.Font = GB
                close.TextSize = 17
                close.TextColor3 = C.txt
                close.ZIndex = 83
                close.Parent = panel
                corner(6,close)
                close.MouseButton1Click:Connect(function() overlay:Destroy() end)
                local titleText = heading and heading ~= "" and heading or "Update"
                local title = newTxt({Parent=panel,Text=titleText,Font=GB,Size=15,Sz=UDim2.new(1,-30,0,22),Pos=UDim2.new(0,15,0,35),Z=82})
                title.TextTruncate = Enum.TextTruncate.AtEnd
                if version and version ~= "" then
                    newTxt({Parent=panel,Text="VERSION  " .. version,Font=GB,Size=8,Color=ACCENTS[1],Sz=UDim2.new(1,-30,0,12),Pos=UDim2.new(0,15,0,59),Z=82})
                end
                local bodyY = version and 78 or 72
                local detailScroll = Instance.new("ScrollingFrame")
                detailScroll.Name = "ChangelogFullText"
                detailScroll.Size = UDim2.new(1,-30,1,-(bodyY + 54))
                detailScroll.Position = UDim2.new(0,15,0,bodyY)
                detailScroll.BackgroundTransparency = 1
                detailScroll.BorderSizePixel = 0
                detailScroll.ScrollBarThickness = 2
                detailScroll.ScrollBarImageColor3 = ACCENTS[1]
                detailScroll.ScrollingDirection = Enum.ScrollingDirection.Y
                detailScroll.Active = true
                detailScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
                detailScroll.CanvasSize = UDim2.new(0,0,0,0)
                detailScroll.ZIndex = 82
                detailScroll.Parent = panel
                local content = Instance.new("Frame")
                content.Name = "ChangelogContent"
                content.Size = UDim2.new(1,-6,0,0)
                content.BackgroundTransparency = 1
                content.AutomaticSize = Enum.AutomaticSize.Y
                content.Parent = detailScroll
                local layout = Instance.new("UIListLayout")
                layout.Padding = UDim.new(0,7)
                layout.SortOrder = Enum.SortOrder.LayoutOrder
                layout.Parent = content
                local desc = newTxt({Parent=content,Text=description ~= "" and description or "No description provided.",Font=GM,Size=10,Color=C.txt,Wrap=true,Sz=UDim2.new(1,-4,0,0),Pos=UDim2.new(0,2,0,0),Z=83})
                desc.AutomaticSize = Enum.AutomaticSize.Y
                desc.TextYAlignment = Enum.TextYAlignment.Top
                if #changes > 0 then
                    local label = newTxt({Parent=content,Text="IN THIS RELEASE",Font=GB,Size=8,Color=ACCENTS[1],Sz=UDim2.new(1,-4,0,12),Z=83})
                    label.LayoutOrder = 2
                    for i,change in ipairs(changes) do
                        local line = newTxt({Parent=content,Text="—  " .. tostring(change),Font=GM,Size=9,Color=C.dim,Wrap=true,Sz=UDim2.new(1,-8,0,0),Pos=UDim2.new(0,4,0,0),Z=83})
                        line.AutomaticSize = Enum.AutomaticSize.Y
                        line.TextYAlignment = Enum.TextYAlignment.Top
                        line.LayoutOrder = i + 2
                    end
                end
                local navY = panelH - 39
                local function navButton(name,label,x,enabled,callback)
                    local button = Instance.new("TextButton")
                    button.Name = name
                    button.Size = UDim2.new(0,34,0,26)
                    button.Position = UDim2.new(0,x,0,navY)
                    button.BackgroundColor3 = C.pHdr
                    button.BackgroundTransparency = enabled and 0 or 0.55
                    button.BorderSizePixel = 0
                    button.AutoButtonColor = false
                    button.Text = label
                    button.Font = GB
                    button.TextSize = 15
                    button.TextColor3 = enabled and C.txt or C.dim
                    button.TextTransparency = enabled and 0 or 0.45
                    button.ZIndex = 83
                    button.Parent = panel
                    corner(6,button)
                    if enabled then button.Activated:Connect(callback) end
                    return button
                end
                local hasNewer = entryIndex > 1
                local hasOlder = entryIndex < #entries
                navButton("NewerVersion","‹",15,hasNewer,function()
                    local nextIndex = entryIndex - 1
                    while nextIndex >= 1 do
                        local h,d = entryText(entries[nextIndex])
                        if (h and h ~= "") or d ~= "" then
                            showChangelogDetails(entries[nextIndex],nextIndex)
                            return
                        end
                        nextIndex = nextIndex - 1
                    end
                end)
                newTxt({Parent=panel,Text=tostring(entryIndex) .. " / " .. tostring(navigableCount),Font=GB,Size=8,Color=C.dim,XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(1,-112,0,26),Pos=UDim2.new(0,56,0,navY),Z=83})
                navButton("OlderVersion","›",panelW - 49,hasOlder,function()
                    local nextIndex = entryIndex + 1
                    while nextIndex <= #entries do
                        local h,d = entryText(entries[nextIndex])
                        if (h and h ~= "") or d ~= "" then
                            showChangelogDetails(entries[nextIndex],nextIndex)
                            return
                        end
                        nextIndex = nextIndex + 1
                    end
                end)
            end
            local latestEntry,latestVersion
            for _,entry in ipairs(entries) do
                local _,_,version = entryText(entry)
                if version and version ~= "" then latestEntry = entry; latestVersion = version; break end
            end
            local function readSeenVersion()
                local path = "JustLib_UpdateState.json"
                if isfile and readfile then
                    local okExists,exists = pcall(isfile,path)
                    if okExists and exists then
                        local okRead,raw = pcall(readfile,path)
                        if okRead and raw and raw ~= "" then
                            local okDecode,data = pcall(HTTP.JSONDecode,HTTP,raw)
                            if okDecode and type(data) == "table" and data.Version then return tostring(data.Version) end
                        end
                    end
                end
                local configured = tostring(cfgGet("_jl_changelog_seen_version","") or "")
                if configured ~= "" then return configured end
                return tostring(shared._JLChangelogSeenVersion or "")
            end
            local function saveSeenVersion(version)
                local saved = false
                local path = "JustLib_UpdateState.json"
                if writefile and readfile and isfile then
                    local ok = pcall(function() writefile(path,HTTP:JSONEncode({Version=version})) end)
                    saved = ok
                end
                shared._JLChangelogSeenVersion = version
                if not saved then cfgSet("_jl_changelog_seen_version",version) end
            end
            local function showLatestUpdate()
                if not latestEntry or not latestVersion then return end
                local _,description,version,changes = entryText(latestEntry)
                local updateGui = registerHubGui(Instance.new("ScreenGui"), "Update")
                updateGui.ResetOnSpawn = false
                updateGui.IgnoreGuiInset = true
                updateGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
                updateGui.DisplayOrder = (sg.DisplayOrder or 999) + 1
                local guiParent = sg.Parent
                if not guiParent then
                    local okCore,core = pcall(function() return game:GetService("CoreGui") end)
                    guiParent = okCore and core or PG
                end
                updateGui.Parent = guiParent
                JL:Track(updateGui)
                local camera = workspace.CurrentCamera
                local viewport = camera and camera.ViewportSize or Vector2.new(800,600)
                local panelW = math.min(310,math.max(250,viewport.X - 30))
                local panelH = math.min(238,math.max(210,viewport.Y - 70))
                local overlay = Instance.new("Frame")
                overlay.Name = "Backdrop"
                overlay.Size = UDim2.new(1,0,1,0)
                overlay.BackgroundColor3 = Color3.fromRGB(2,4,8)
                overlay.BackgroundTransparency = 0.34
                overlay.BorderSizePixel = 0
                overlay.ZIndex = 1
                overlay.Parent = updateGui
                local panel = Instance.new("Frame")
                panel.Name = "ReleasePanel"
                panel.Size = UDim2.new(0,panelW,0,panelH)
                panel.Position = UDim2.new(0.5,0,0.5,0)
                panel.AnchorPoint = Vector2.new(0.5,0.5)
                panel.BackgroundColor3 = C.panel
                panel.BorderSizePixel = 0
                panel.ClipsDescendants = true
                panel.ZIndex = 2
                panel.Parent = overlay
                corner(11,panel)
                stroke(C.border,1,panel)
                local rail = Instance.new("Frame")
                rail.Size = UDim2.new(0,3,1,-22)
                rail.Position = UDim2.new(0,0,0,11)
                rail.BackgroundColor3 = ACCENTS[1]
                rail.BorderSizePixel = 0
                rail.ZIndex = 3
                rail.Parent = panel
                corner(2,rail)
                newTxt({Parent=panel,Text="JUSTLIB  /  UPDATE",Font=GB,Size=8,Color=C.dim,Sz=UDim2.new(1,-66,0,12),Pos=UDim2.new(0,14,0,11),Z=3})
                local release = newTxt({Parent=panel,Text="NEW VERSION",Font=GB,Size=7,Color=ACCENTS[1],XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(0,82,0,18),Pos=UDim2.new(1,-112,0,8),Z=3})
                release.BackgroundColor3 = C.pHdr
                release.BackgroundTransparency = 0
                corner(5,release)
                local title = newTxt({Parent=panel,Text=(select(1,entryText(latestEntry)) or "A new update"),Font=GB,Size=15,Sz=UDim2.new(1,-28,0,22),Pos=UDim2.new(0,14,0,35),Z=3})
                title.TextTruncate = Enum.TextTruncate.AtEnd
                newTxt({Parent=panel,Text="VERSION  " .. version,Font=GB,Size=8,Color=ACCENTS[1],Sz=UDim2.new(1,-28,0,12),Pos=UDim2.new(0,14,0,59),Z=3})
                local descText = description ~= "" and description or "A new version of JustLib is ready."
                local desc = newTxt({Parent=panel,Text=descText,Font=GM,Size=9,Color=C.dim,Wrap=true,Sz=UDim2.new(1,-28,0,27),Pos=UDim2.new(0,14,0,78),Z=3})
                desc.TextYAlignment = Enum.TextYAlignment.Top
                local listY = 112
                if #changes > 0 then
                    newTxt({Parent=panel,Text="WHAT'S CHANGED",Font=GB,Size=8,Color=C.txt,Sz=UDim2.new(1,-28,0,12),Pos=UDim2.new(0,14,0,listY),Z=3})
                    listY = listY + 16
                    local list = Instance.new("ScrollingFrame")
                    list.Name = "ReleaseHighlights"
                    list.Size = UDim2.new(1,-28,1,-(listY + 48))
                    list.Position = UDim2.new(0,14,0,listY)
                    list.BackgroundColor3 = C.pHdr
                    list.BackgroundTransparency = 0.15
                    list.BorderSizePixel = 0
                    list.ScrollBarThickness = 2
                    list.ScrollBarImageColor3 = ACCENTS[1]
                    list.AutomaticCanvasSize = Enum.AutomaticSize.Y
                    list.CanvasSize = UDim2.new(0,0,0,0)
                    list.ScrollingDirection = Enum.ScrollingDirection.Y
                    list.Active = true
                    list.ZIndex = 3
                    list.Parent = panel
                    corner(6,list)
                    local padding = Instance.new("UIPadding")
                    padding.PaddingTop = UDim.new(0,7)
                    padding.PaddingBottom = UDim.new(0,7)
                    padding.PaddingLeft = UDim.new(0,8)
                    padding.PaddingRight = UDim.new(0,7)
                    padding.Parent = list
                    local ll = Instance.new("UIListLayout")
                    ll.Padding = UDim.new(0,5)
                    ll.SortOrder = Enum.SortOrder.LayoutOrder
                    ll.Parent = list
                    for i,change in ipairs(changes) do
                        local line = newTxt({Parent=list,Text="›   " .. tostring(change),Font=GM,Size=9,Color=C.txt,Wrap=true,Sz=UDim2.new(1,-8,0,0),Pos=UDim2.new(0,0,0,0),Z=4})
                        line.AutomaticSize = Enum.AutomaticSize.Y
                        line.TextYAlignment = Enum.TextYAlignment.Top
                        line.LayoutOrder = i
                    end
                end
                local divider = Instance.new("Frame")
                divider.Size = UDim2.new(1,-28,0,1)
                divider.Position = UDim2.new(0,14,1,-43)
                divider.BackgroundColor3 = C.border
                divider.BorderSizePixel = 0
                divider.ZIndex = 3
                divider.Parent = panel
                local continue = Instance.new("TextButton")
                continue.Name = "DismissUpdate"
                continue.Size = UDim2.new(1,-28,0,27)
                continue.Position = UDim2.new(0,14,1,-35)
                continue.BackgroundColor3 = ACCENTS[1]
                continue.BorderSizePixel = 0
                continue.AutoButtonColor = false
                continue.Text = "CONTINUE"
                continue.Font = GB
                continue.TextSize = 9
                continue.TextColor3 = Color3.new(1,1,1)
                continue.ZIndex = 4
                continue.Parent = panel
                corner(6,continue)
                local function closeUpdate()
                    saveSeenVersion(version)
                    updateGui:Destroy()
                end
                continue.MouseButton1Click:Connect(closeUpdate)
                local close = Instance.new("TextButton")
                close.Name = "CloseUpdate"
                close.Size = UDim2.new(0,20,0,20)
                close.Position = UDim2.new(1,-24,0,7)
                close.BackgroundTransparency = 1
                close.BorderSizePixel = 0
                close.AutoButtonColor = false
                close.Text = "×"
                close.Font = GB
                close.TextSize = 17
                close.TextColor3 = C.dim
                close.ZIndex = 5
                close.Parent = panel
                close.MouseButton1Click:Connect(closeUpdate)
            end
            for index,entry in ipairs(entries) do
                local heading,description,version = entryText(entry)
                if (heading and heading ~= "") or description ~= "" then
                    entryCount = entryCount + 1
                    local titleText = heading and heading ~= "" and heading or "UPDATE"
                    local item = Instance.new("Frame")
                    item.Name = "ChangelogEntry"
                    item.Size = UDim2.new(1,-4,0,34)
                    item.BackgroundColor3 = C.pHdr
                    item.BorderSizePixel = 0
                    item.LayoutOrder = index
                    item.Parent = changelogScroll
                    corner(6,item)
                    local marker = Instance.new("Frame")
                    marker.Size = UDim2.new(0,2,1,-10)
                    marker.Position = UDim2.new(0,0,0,5)
                    marker.BackgroundColor3 = ACCENTS[1]
                    marker.BorderSizePixel = 0
                    marker.Parent = item
                    corner(1,marker)
                    newTxt({Parent=item,Text=version and ("V" .. version) or titleText,Font=GB,Size=9,Color=ACCENTS[1],Sz=UDim2.new(1,-28,0,12),Pos=UDim2.new(0,8,0,4)})
                    local preview = description
                    if #preview > 78 then preview = preview:sub(1,75) .. "..." end
                    local descHeight = description ~= "" and fitH(preview,9,GM,146,11,2) or 11
                    local desc = newTxt({Parent=item,Text=preview ~= "" and preview or titleText,Font=GM,Size=9,Color=C.dim,Wrap=true,Sz=UDim2.new(1,-28,0,descHeight),Pos=UDim2.new(0,8,0,17)})
                    desc.TextYAlignment = Enum.TextYAlignment.Top
                    local openHint = newTxt({Parent=item,Text="›",Font=GB,Size=18,Color=C.dim,XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(0,16,1,0),Pos=UDim2.new(1,-20,0,0)})
                    openHint.ZIndex = 2
                    local click = Instance.new("TextButton")
                    click.Name = "OpenChangelogEntry"
                    click.Size = UDim2.new(1,0,1,0)
                    click.BackgroundTransparency = 1
                    click.BorderSizePixel = 0
                    click.AutoButtonColor = false
                    click.Text = ""
                    click.ZIndex = 5
                    click.Parent = item
                    click.MouseButton1Click:Connect(function() showChangelogDetails(entry,index) end)
                    item.Size = UDim2.new(1,-4,0,math.max(34,17 + math.min(descHeight,22) + 5))
                end
            end
            if entryCount == 0 then
                newTxt({Parent=changelogScroll,Text="No updates yet.",Font=GM,Size=10,Color=C.dim,Sz=UDim2.new(1,-8,0,18),Pos=UDim2.new(0,4,0,4)})
            end
            refreshChangelogCanvas()
            if latestEntry and latestVersion and readSeenVersion() ~= latestVersion then
                showLatestUpdate()
            end
            if hopts.Tier or #SUB.order > 0 then
                local chip = Instance.new("TextButton")
                chip.AutoButtonColor = false
                chip.Text = ""
                chip.BackgroundColor3 = C.badgeHi
                chip.BorderSizePixel = 0
                chip.Parent = changelogFrame
                corner(7,chip)
                local chipStroke = stroke(ACCENTS[1],1,chip)
                local chipTxt = newTxt({Parent=chip,Text="",Font=GB,Size=10,Color=ACCENTS[1],XAlign=Enum.TextXAlignment.Center})
                local timeTxt = newTxt({Parent=changelogFrame,Text="",Font=GM,Size=9,Color=C.dim,XAlign=Enum.TextXAlignment.Right,Sz=UDim2.new(0,86,0,10),Pos=UDim2.new(1,-94,0,25)})
                changelogScroll.Position = UDim2.new(0,6,0,48)
                changelogScroll.Size = UDim2.new(1,-12,1,-54)
                local function refreshChip()
                    local info = JL:GetSubscriptionInfo()
                    local label = info.Subscribed and info.Name or (hopts.Tier or info.Name)
                    local custom = info.Tier and info.Tier.Color
                    local col = custom or ACCENTS[1]
                    local w = math.max(58, math.min(86, math.floor(TextService:GetTextSize(label, 10, GB, Vector2.new(120,20)).X) + 18))
                    chip.Size = UDim2.new(0,w,0,18)
                    chip.Position = UDim2.new(0,8,0,25)
                    chipTxt.Text = label
                    chipTxt.TextColor3 = col
                    chipStroke.Color = col
                    chipTxt:SetAttribute("JLNoRepaint", custom ~= nil)
                    chipStroke:SetAttribute("JLNoRepaint", custom ~= nil)
                    timeTxt.Text = info.TimeText or ""
                end
                refreshChip()
                JL:OnTierChanged(refreshChip)
                chip.MouseButton1Click:Connect(function()
                    JL:OpenSubscriptions()
                end)
            end
        end
        do
            local h = 60
            local card = newCard(h)
            local row = Instance.new("Frame"); row.Size = UDim2.new(1,-16,1,-16); row.Position = UDim2.new(0,8,0,8); row.BackgroundTransparency = 1; row.Parent = card
            local rl = Instance.new("UIListLayout"); rl.FillDirection = Enum.FillDirection.Horizontal; rl.Padding = UDim.new(0,6); rl.SortOrder = Enum.SortOrder.LayoutOrder; rl.Parent = row
            local statW = 96
            local function stat(order,label,initial)
                local box = Instance.new("Frame"); box.Size = UDim2.new(0,statW,1,0); box.BackgroundTransparency = 1; box.LayoutOrder = order; box.Parent = row
                newTxt({Parent=box,Text=label,Font=GM,Size=10,Color=C.dim,Sz=UDim2.new(1,0,0,14),Pos=UDim2.new(0,0,0,2)})
                local v = newTxt({Parent=box,Text=initial,Font=GB,Size=16,Sz=UDim2.new(1,0,0,22),Pos=UDim2.new(0,0,0,18)})
                return v
            end
            local playersV = stat(1, "Players", "0/0")
            local fpsV = stat(2, "FPS", "60")
            homeFpsLabel = fpsV
            local pingV = stat(3, "Ping", "0ms")
            local sessV = stat(4, "Session", "0m 0s")
            local execV, friendsV
            if hopts.GetExecs then execV = stat(5, "Execs", "0") end
            if hopts.ShowFriends then friendsV = stat(hopts.GetExecs and 6 or 5, "Friends", "...") end
            local function refreshPlayers()
                local max = game.Players.MaxPlayers
                playersV.Text = #game.Players:GetPlayers() .. "/" .. max
            end
            refreshPlayers()
            keep(game.Players.PlayerAdded:Connect(refreshPlayers)); keep(game.Players.PlayerRemoving:Connect(refreshPlayers))
            trackedSpawn(function()
                while root.Parent do
                    local ok,ping = pcall(function() return LP:GetNetworkPing() end)
                    if ok then pingV.Text = math.round(ping * 1000) .. "ms" end
                    local secs = math.floor(tick() - hubStartTick)
                    sessV.Text = math.floor(secs / 60) .. "m " .. (secs % 60) .. "s"
                    if execV and hopts.GetExecs then local ok2,n = pcall(hopts.GetExecs); if ok2 and n then execV.Text = tostring(n) end end
                    task.wait(1)
                end
            end)
            if friendsV then
                trackedSpawn(function()
                    local ok,list2 = pcall(function()
                        local pages = LP:GetFriendsOnline(50)
                        return pages:GetCurrentPage()
                    end)
                    friendsV.Text = (ok and list2) and tostring(#list2) or "0"
                end)
            end
        end

        if hopts.DiscordInvite or hopts.Website then
            local h = 60
            local card = newCard(h)
            local half = hopts.DiscordInvite and hopts.Website
            if hopts.DiscordInvite then
                local w = half and 0.5 or 1
                local box = Instance.new("Frame"); box.Size = UDim2.new(w,half and -20 or -16,1,-16); box.Position = UDim2.new(0,8,0,8); box.BackgroundTransparency = 1; box.Parent = card
                mkIcon(box, "message-circle", 20, 5).Position = UDim2.new(0,0,0,2)
                newTxt({Parent=box,Text="Join the community",Font=GB,Size=12,Sz=UDim2.new(1,-30,0,16),Pos=UDim2.new(0,28,0,0)})
                local sub = newTxt({Parent=box,Text=hopts.DiscordInvite,Font=GM,Size=10,Color=C.dim,Sz=UDim2.new(1,-30,0,14),Pos=UDim2.new(0,28,0,18)})
                fetchDiscordInfo(hopts.DiscordInvite, function(info)
                    local bits = {}
                    if info.members then bits[#bits+1] = info.members .. " members" end
                    if info.online then bits[#bits+1] = info.online .. " online" end
                    if #bits > 0 then sub.Text = table.concat(bits, " · ") end
                end)
                local cbtn = Instance.new("TextButton"); cbtn.Size = UDim2.new(0,70,0,24); cbtn.Position = UDim2.new(1,-70,0,4); cbtn.BackgroundColor3 = C.btnBg; cbtn.BorderSizePixel = 0; cbtn.Text = "Copy"; cbtn.Font = GB; cbtn.TextSize = 11; cbtn.TextColor3 = C.txt; cbtn.Parent = box; corner(6,cbtn); stroke(C.border,1,cbtn)
                cbtn.MouseButton1Click:Connect(function()
                    if setclipboard then setclipboard(hopts.DiscordInvite); JL:Notify({Title="Copied",Desc="Invite link copied",Type="Success",Duration=3}) end
                end)
            end
            if hopts.Website then
                local box = Instance.new("Frame"); box.Size = UDim2.new(half and 0.5 or 1,half and -20 or -16,1,-16); box.Position = UDim2.new(half and 0.5 or 0,half and 12 or 8,0,8); box.BackgroundTransparency = 1; box.Parent = card
                mkIcon(box, "globe", 20, 5).Position = UDim2.new(0,0,0,2)
                newTxt({Parent=box,Text="Website",Font=GB,Size=12,Sz=UDim2.new(1,-30,0,16),Pos=UDim2.new(0,28,0,0)})
                newTxt({Parent=box,Text=hopts.Website,Font=GM,Size=10,Color=C.dim,Sz=UDim2.new(1,-30,0,14),Pos=UDim2.new(0,28,0,18)})
                local cbtn = Instance.new("TextButton"); cbtn.Size = UDim2.new(0,70,0,24); cbtn.Position = UDim2.new(1,-70,0,4); cbtn.BackgroundColor3 = C.btnBg; cbtn.BorderSizePixel = 0; cbtn.Text = "Copy"; cbtn.Font = GB; cbtn.TextSize = 11; cbtn.TextColor3 = C.txt; cbtn.Parent = box; corner(6,cbtn); stroke(C.border,1,cbtn)
                cbtn.MouseButton1Click:Connect(function()
                    if setclipboard then setclipboard(hopts.Website); JL:Notify({Title="Copied",Desc="Website link copied",Type="Success",Duration=3}) end
                end)
            end
        end
        if hopts.Announcement then
            local h = fitH(hopts.Announcement, 11, GM, IW - 48, 40, 16)
            local card = newCard(h)
            newTxt({Parent=card,Text=hopts.Announcement,Font=GM,Size=11,Color=C.dim,Wrap=true,Sz=UDim2.new(1,-24,1,-16),Pos=UDim2.new(0,12,0,8)})
        end
        return T
    end
    hubEntry = {
        HubId = hubId,
        Config = opts.Config,
        Title = hubTitle,
        alive = true,
        destroy = destroyHub,
        win = win,
        badge = badge2,
        setWorkspaceVisible = setWorkspaceVisible,
        openWindow = openW,
        isOpen = function() return isOpen end,
        GuiName = hubGuiName(hubId, false),
        RemoteGuiName = hubGuiName(hubId, true)
    }
    _workspace.Hubs[hubId] = hubEntry
    _workspace.SetActiveHub(hubId)
    refreshWorkspaceTabs()
    JL._destroyActive = destroyHub
    if JL._perfEnabled then
        warn("[JustLib Perf] Window build: " .. string.format("%.3f s", os.clock() - windowBuildStarted))
    end
    -- Home and Settings are built-in tabs and are always created.
    -- Home is created first and selected as the startup tab.
    Win:HomeTab(type(opts.HomeTab) == "table" and opts.HomeTab or nil)
    Win:Settings()
    -- Keep the subscription page in its own Lua function to avoid exhausting
    -- JL:Window() local registers (Luau/Lua has a 200-register function limit).
    local function buildSubscriptionUi()
        -- Membership is an internal library page, not a separate ScreenGui or popup.
        local subTab = Win:Secondary({Name = "Membership", Icon = "gem", Menu = false})
        local subFrame = subTab.Frame
        local subHeader = Instance.new("Frame")
        subHeader.Name = "JLSubscriptionHeader"
        subHeader.Size = UDim2.new(1,0,0,48)
        subHeader.BackgroundTransparency = 1
        subHeader.Parent = subFrame
        local backBtn = Instance.new("TextButton")
        backBtn.Name = "JLSubscriptionBack"
        backBtn.Size = UDim2.new(0,30,0,30)
        backBtn.Position = UDim2.new(0,0,0,7)
        backBtn.BackgroundColor3 = C.panel
        backBtn.BorderSizePixel = 0
        backBtn.AutoButtonColor = false
        backBtn.Text = "‹"
        backBtn.Font = GB
        backBtn.TextSize = 22
        backBtn.TextColor3 = C.txt
        backBtn.Parent = subHeader
        corner(8,backBtn); stroke(C.border,1,backBtn)
        local subEyebrow = newTxt({Parent=subHeader,Text="ACCOUNT",Font=GB,Size=9,Color=ACCENTS[1],Sz=UDim2.new(1,-46,0,12),Pos=UDim2.new(0,42,0,3)})
        local subTitle = newTxt({Parent=subHeader,Text="Membership",Font=GB,Size=19,Color=C.txt,Sz=UDim2.new(1,-46,0,24),Pos=UDim2.new(0,42,0,15)})
        local subStatus = Instance.new("Frame")
        subStatus.Name = "JLSubscriptionStatus"
        subStatus.Size = UDim2.new(1,0,0,54)
        subStatus.Position = UDim2.new(0,0,0,52)
        subStatus.BackgroundColor3 = C.pHdr
        subStatus.BorderSizePixel = 0
        subStatus.Parent = subFrame
        corner(9,subStatus); stroke(C.border,1,subStatus)
        local statusDot = Instance.new("Frame")
        statusDot.Size = UDim2.new(0,7,0,7)
        statusDot.Position = UDim2.new(0,14,0,15)
        statusDot.BackgroundColor3 = ACCENTS[1]
        statusDot.BorderSizePixel = 0
        statusDot.Parent = subStatus
        corner(4,statusDot)
        local statusTitle = newTxt({Parent=subStatus,Text="Current plan",Font=GM,Size=9,Color=C.dim,Sz=UDim2.new(1,-38,0,13),Pos=UDim2.new(0,29,0,7)})
        local statusValue = newTxt({Parent=subStatus,Text="Free",Font=GB,Size=13,Color=C.txt,Sz=UDim2.new(1,-38,0,18),Pos=UDim2.new(0,29,0,24)})
        local planScroll = Instance.new("ScrollingFrame")
        planScroll.Name = "JLSubscriptionPlans"
        planScroll.Size = UDim2.new(1,0,1,-116)
        planScroll.Position = UDim2.new(0,0,0,116)
        planScroll.BackgroundTransparency = 1
        planScroll.BorderSizePixel = 0
        planScroll.ScrollBarThickness = 3
        planScroll.ScrollBarImageColor3 = C.border
        planScroll.ScrollingDirection = Enum.ScrollingDirection.X
        planScroll.CanvasSize = UDim2.new(0,0,0,0)
        planScroll.AutomaticCanvasSize = Enum.AutomaticSize.X
        planScroll.Parent = subFrame
        local planLayout = Instance.new("UIListLayout")
        planLayout.FillDirection = Enum.FillDirection.Horizontal
        planLayout.Padding = UDim.new(0,12)
        planLayout.SortOrder = Enum.SortOrder.LayoutOrder
        planLayout.Parent = planScroll
        pad(0,0,0,10,planScroll)
        local previousSubscriptionTab
        local function returnFromSubscriptions()
            if previousSubscriptionTab and tabFrames[previousSubscriptionTab] then
                switchToTab(previousSubscriptionTab)
            else
                for id,ui in pairs(tabUI) do
                    if id ~= subTab.Id and ui.btn.Visible then switchToTab(id); break end
                end
            end
        end
        backBtn.MouseButton1Click:Connect(returnFromSubscriptions)
        local function buildSubscriptionPage()
            for _,child in ipairs(planScroll:GetChildren()) do
                if child ~= planLayout and not child:IsA("UIPadding") then child:Destroy() end
            end
            local info = JL:GetSubscriptionInfo()
            statusValue.Text = info.Name .. (info.TimeText and ("   ·   " .. info.TimeText) or "")
            local freeCfg = type(SUB.opts.Free) == "table" and SUB.opts.Free or {}
            local plans = {{
                Name = SUB.opts.FreeName or freeCfg.Name or "Free",
                Description = freeCfg.Description or SUB.opts.FreeDescription or "Core library features, available to everyone.",
                Perks = freeCfg.Perks or SUB.opts.FreePerks,
                IsFree = true
            }}
            for _,tier in ipairs(SUB.order) do plans[#plans + 1] = tier end
            for index,tier in ipairs(plans) do
                local isFree = tier.IsFree == true
                local color = isFree and C.dim or (tier.Color or ACCENTS[((index - 2) % #ACCENTS) + 1])
                local active = not isFree and info.Name == tier.Name
                local included = not isFree and not active and JL:HasTier(tier.Name)
                local card = Instance.new("Frame")
                card.Name = isFree and "FreePlan" or ("Plan_" .. tostring(tier.Name))
                card.Size = UDim2.new(0,208,1,-6)
                card.BackgroundColor3 = C.pHdr
                card.BorderSizePixel = 0
                card.LayoutOrder = index
                card.Parent = planScroll
                corner(12,card)
                stroke(active and color or C.border,active and 2 or 1,card)
                local art = Instance.new("Frame")
                art.Size = UDim2.new(1,0,0,108)
                art.BackgroundColor3 = color
                art.BorderSizePixel = 0
                art.Parent = card
                art:SetAttribute("JLNoRepaint",true)
                corner(12,art)
                local artGradient = Instance.new("UIGradient")
                artGradient.Color = ColorSequence.new(color,color:Lerp(Color3.new(0,0,0),0.55))
                artGradient.Rotation = 90
                artGradient.Parent = art
                if tier.Image then
                    local image = Instance.new("ImageLabel")
                    image.Size = UDim2.new(1,0,1,0)
                    image.BackgroundTransparency = 1
                    image.ScaleType = Enum.ScaleType.Crop
                    image.Parent = art
                    local imageId = tostring(tier.Image)
                    if imageId:match("^%d+$") then imageId = "rbxassetid://" .. imageId end
                    image.Image = imageId
                    image:SetAttribute("JLNoRepaint",true)
                else
                    local artLetter = newTxt({Parent=art,Text=tostring(tier.Name or "P"):sub(1,1):upper(),Font=GB,Size=44,Color=Color3.new(1,1,1),XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(1,0,1,0)})
                    artLetter:SetAttribute("JLNoRepaint",true)
                end
                local name = newTxt({Parent=card,Text=tostring(tier.Name or "Plan"),Font=GB,Size=21,Color=color,Sz=UDim2.new(1,-20,0,26),Pos=UDim2.new(0,12,0,116)})
                local tagline = tier.Tagline
                if tagline and tagline ~= "" then
                    newTxt({Parent=card,Text=tostring(tagline),Font=GM,Size=10,Color=C.dim,Sz=UDim2.new(1,-20,0,14),Pos=UDim2.new(0,12,0,143)})
                end
                local description = tier.Description
                if tier.Perks then
                    local perkLines = {}
                    for _,perk in ipairs(tier.Perks) do perkLines[#perkLines + 1] = "• " .. tostring(perk) end
                    description = table.concat(perkLines,"\\n")
                end
                if isFree and not description then description = "Core library features, available to everyone." end
                if description and description ~= "" then
                    local desc = newTxt({Parent=card,Text=tostring(description),Font=GM,Size=11,Color=C.txt,Wrap=true,XAlign=Enum.TextXAlignment.Left,Sz=UDim2.new(1,-24,0,74),Pos=UDim2.new(0,12,0,164)})
                    desc.TextYAlignment = Enum.TextYAlignment.Top
                end
                local action = Instance.new("Frame")
                action.Name = "PlanAction"
                action.Size = UDim2.new(1,-24,0,64)
                action.Position = UDim2.new(0,12,1,-74)
                action.BackgroundTransparency = 1
                action.Parent = card
                local function actionButton(label,callback,primary)
                    local button = Instance.new("TextButton")
                    button.Size = UDim2.new(1,0,0,36)
                    button.Position = UDim2.new(0,0,0,14)
                    button.BackgroundColor3 = primary and color or C.btnBg
                    button.BorderSizePixel = 0
                    button.AutoButtonColor = false
                    button.Text = label
                    button.Font = GB
                    button.TextSize = 10
                    button.TextColor3 = primary and Color3.new(1,1,1) or C.txt
                    button.Parent = action
                    corner(7,button)
                    if primary then button:SetAttribute("JLNoRepaint",true) else stroke(C.border,1,button) end
                    button.MouseButton1Click:Connect(callback)
                    return button
                end
                if isFree then
                    newTxt({Parent=action,Text=info.Name == tier.Name and "YOUR PLAN" or "INCLUDED",Font=GB,Size=9,Color=C.dim,XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(1,0,0,14),Pos=UDim2.new(0,0,0,20)})
                elseif active then
                    newTxt({Parent=action,Text="ACTIVE",Font=GB,Size=10,Color=C.fpsGrn,XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(1,0,0,14),Pos=UDim2.new(0,0,0,0)})
                    actionButton("Deactivate",function()
                        if confirmDialog("Deactivate " .. tier.Name,"Remove this subscription from this account?",{Danger=true,ConfirmText="Deactivate",CancelText="Cancel"}) then
                            JL:DeactivateSubscription()
                        end
                    end,false)
                elseif included then
                    newTxt({Parent=action,Text="INCLUDED",Font=GB,Size=10,Color=C.dim,XAlign=Enum.TextXAlignment.Center,Sz=UDim2.new(1,0,0,14),Pos=UDim2.new(0,0,0,20)})
                else
                    local function showKeyInput()
                        for _,obj in ipairs(action:GetChildren()) do obj:Destroy() end
                        local boxBg = Instance.new("Frame")
                        boxBg.Size = UDim2.new(1,0,0,28)
                        boxBg.BackgroundColor3 = C.input
                        boxBg.BorderSizePixel = 0
                        boxBg.Parent = action
                        corner(7,boxBg); stroke(C.border,1,boxBg)
                        local box = Instance.new("TextBox")
                        box.Size = UDim2.new(1,-12,1,0)
                        box.Position = UDim2.new(0,6,0,0)
                        box.BackgroundTransparency = 1
                        box.BorderSizePixel = 0
                        box.ClearTextOnFocus = false
                        box.PlaceholderText = "Paste your key"
                        box.PlaceholderColor3 = C.dim
                        box.Text = ""
                        box.TextColor3 = C.txt
                        box.Font = GB
                        box.TextSize = 10
                        box.Parent = boxBg
                        local redeem = Instance.new("TextButton")
                        redeem.Size = UDim2.new(1,0,0,25)
                        redeem.Position = UDim2.new(0,0,0,33)
                        redeem.BackgroundColor3 = color
                        redeem.BorderSizePixel = 0
                        redeem.AutoButtonColor = false
                        redeem.Text = "Redeem key"
                        redeem.Font = GB
                        redeem.TextSize = 10
                        redeem.TextColor3 = Color3.new(1,1,1)
                        redeem.Parent = action
                        corner(7,redeem); redeem:SetAttribute("JLNoRepaint",true)
                        redeem.MouseButton1Click:Connect(function()
                            local ok,reason = JL:RedeemKey(box.Text,tier.Name)
                            if ok then
                                JL:Notify({Title=tier.Name,Desc="Subscription activated",Type="Success",Duration=4})
                            else
                                JL:Notify({Title="Subscriptions",Desc=reason or "Invalid key",Type="Error",Duration=4})
                            end
                        end)
                    end
                    actionButton(tier.ButtonText or "Activate",showKeyInput,true)
                end
            end
        end
        local subWatcher = JL:OnTierChanged(buildSubscriptionPage)
        JL:OnUnload(function()
            JL:OffTierChanged(subWatcher)
            if JL._openSubscriptionPage then JL._openSubscriptionPage = nil end
        end)
        buildSubscriptionPage()
        JL._openSubscriptionPage = function()
            if _dead then return false end
            if not isOpen then openW() end
            previousSubscriptionTab = activeTabId
            local opened = Win:OpenSecondary("Membership")
            if not opened then subTab:Select() end
            return opened ~= false
        end
    end
    buildSubscriptionUi()
    -- Preview may be created before JL:Window(). In that order its module
    -- cannot register a Secondary page yet, so attach it now that Win and
    -- the tools rail are fully initialized.
    if JL._preview and JL._preview.alive and not JL._preview._tab
        and type(JL._preview._build) == "function" then
        if not pcall(JL._preview._build, JL._preview) then
            warn("[JustLib] Deferred Preview registration failed")
        end
    end
    trackedDefer(function()
        if _dead or activeTabId then return end
        local id = settingsTabId
        if id and tabFrames[id] and tabUI[id] and tabUI[id].btn.Visible then switchToTab(id) end
    end)
    -- Preview is a built-in secondary destination. Initialize it for every
    -- window, even when the host script never explicitly calls JL:Preview().
    trackedDefer(function()
        if not _dead and (not JL._preview or not JL._preview.alive) then
            JL:Preview()
        end
    end)
    return Win
end
function JL:Unload()
    if self._destroyActive then self._destroyActive()
    else
        _disposed = true
        cleanupResources()
        for i = #_conns, 1, -1 do pcall(function() _conns[i]:Disconnect() end); _conns[i] = nil end
        local hooks = {}
        for i,fn in ipairs(self._unloadHooks or {}) do hooks[i] = fn end
        for i = #(self._unloadHooks or {}), 1, -1 do self._unloadHooks[i] = nil end
        for _,fn in ipairs(hooks) do pcall(fn) end
    end
end
function JL:Cleanup() return self:Unload() end
return JL
