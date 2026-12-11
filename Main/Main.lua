--[[
    Ink Game Hub  |  UI: WindUI (Footagesus)
    Categories: one tab per game mode + Player / Visuals / Misc
    Game-specific features scan the map by NAME keywords (I can't see the game's
    internals), so use "Scan Map" in the Misc tab and edit KEYS below if needed.
]]

local WindUI = loadstring(game:HttpGet("https://github.com/Footagesus/WindUI/releases/latest/download/main.lua"))()

local Players      = game:GetService("Players")
local RunService   = game:GetService("RunService")
local UIS          = game:GetService("UserInputService")
local Lighting     = game:GetService("Lighting")
local RS           = game:GetService("ReplicatedStorage")
local VIM          = game:GetService("VirtualInputManager")
local VirtualUser  = game:GetService("VirtualUser")
local TeleportSvc  = game:GetService("TeleportService")
local HttpService  = game:GetService("HttpService")
local LP           = Players.LocalPlayer

---------------------------------------------------------------- helpers
local function char() return LP.Character end
local function hum()  local c = char(); return c and c:FindFirstChildOfClass("Humanoid") end
local function hrp()  local c = char(); return c and c:FindFirstChild("HumanoidRootPart") end

local function notify(t, c, d)
    pcall(function() WindUI:Notify({ Title = t, Content = c or "", Duration = d or 3 }) end)
end

-- keywords used to locate each game's parts in workspace (lowercase)
local KEYS = {
    ["Red Light, Green Light"] = { start = {"rlgl_start","startline","spawn"}, finish = {"finish","finishline","goal","end"} },
    ["Honeycomb"]              = { finish = {"honeycomb","dalgona","cookie"} },
    ["Tug of War"]             = { finish = {"tugofwar","tug","rope"} },
    ["Marbles"]                = { finish = {"marble"} },
    ["Glass Bridge"]           = { start = {"bridgestart","glassstart"}, finish = {"bridgeend","glassend","finish"}, panels = {"glass","panel","tile"} },
    ["Mingle"]                 = { finish = {"mingle","room","carousel"} },
    ["Lights Out"]             = { finish = {"lightsout","lights_out"} },
    ["Hide and Seek"]          = { finish = {"hideandseek","hide","exit"} },
    ["Jump Rope"]              = { finish = {"jumprope","jump_rope","rope"} },
    ["Sky Squid Game"]         = { finish = {"sky","skysquid"} },
    ["Final Round"]            = { finish = {"final","squidgame","arena"} },
}

local function findByKeys(keys)
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("BasePart") or d:IsA("Model") then
            local n = d.Name:lower()
            for _, k in ipairs(keys) do
                if n:find(k, 1, true) then return d end
            end
        end
    end
end

local function tpTo(inst)
    local root = hrp()
    if not (root and inst) then return false end
    local cf = inst:IsA("Model") and inst:GetPivot() or inst.CFrame
    root.CFrame = cf + Vector3.new(0, 6, 0)
    return true
end

local function tpGame(gameName, which)
    local keys = KEYS[gameName] and KEYS[gameName][which]
    if not keys then return notify(gameName, "No keywords set", 3) end
    local target = findByKeys(keys)
    if target and tpTo(target) then
        notify(gameName, "Teleported to " .. target.Name, 3)
    else
        notify(gameName, "Not found. This round may not be loaded yet.", 4)
    end
end

---------------------------------------------------------------- state
local S = {
    speed = 16, jump = 50, infJump = false, noclip = false, fly = false, flySpeed = 60,
    espPlayers = false, espGlass = false, autoClick = false, clickKey = "E", clickRate = 0.05,
    redLightFreeze = false, antiAfk = true,
}
local conns = {}
local function bind(name, c) if conns[name] then conns[name]:Disconnect() end conns[name] = c end

---------------------------------------------------------------- features
-- WalkSpeed / Jump (re-applied each frame so the game can't reset them)
bind("stats", RunService.Heartbeat:Connect(function()
    local h = hum()
    if not h then return end
    if S.redLightFreeze and S._red then
        h.WalkSpeed = 0
    else
        if h.WalkSpeed ~= S.speed then h.WalkSpeed = S.speed end
    end
    h.UseJumpPower = true
    if h.JumpPower ~= S.jump then h.JumpPower = S.jump end
end))

-- Infinite jump
bind("infjump", UIS.JumpRequest:Connect(function()
    if S.infJump then local h = hum(); if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end end
end))

-- Noclip
bind("noclip", RunService.Stepped:Connect(function()
    if not S.noclip then return end
    local c = char()
    if c then for _, p in ipairs(c:GetDescendants()) do if p:IsA("BasePart") then p.CanCollide = false end end end
end))

-- Fly
local flyBV, flyBG
local function stopFly()
    if flyBV then flyBV:Destroy() flyBV = nil end
    if flyBG then flyBG:Destroy() flyBG = nil end
    local h = hum(); if h then h.PlatformStand = false end
end
local function startFly()
    local root, h = hrp(), hum()
    if not (root and h) then return end
    stopFly()
    flyBV = Instance.new("BodyVelocity"); flyBV.MaxForce = Vector3.one * 1e6; flyBV.Velocity = Vector3.zero; flyBV.Parent = root
    flyBG = Instance.new("BodyGyro"); flyBG.MaxTorque = Vector3.one * 1e6; flyBG.P = 1e4; flyBG.Parent = root
    h.PlatformStand = true
end
bind("fly", RunService.RenderStepped:Connect(function()
    if not S.fly then return end
    local root, h, cam = hrp(), hum(), workspace.CurrentCamera
    if not (root and h and flyBV and flyBG) then return end
    flyBG.CFrame = cam.CFrame
    local dir = h.MoveDirection
    local v = Vector3.zero
    if dir.Magnitude > 0 then
        -- forward/back follows camera look (so you can fly up/down), strafe follows right vector
        local look = cam.CFrame.LookVector
        local right = cam.CFrame.RightVector
        local f = dir:Dot(Vector3.new(look.X, 0, look.Z).Unit)
        local r = dir:Dot(Vector3.new(right.X, 0, right.Z).Unit)
        v = look * f + right * r
    end
    if UIS:IsKeyDown(Enum.KeyCode.Space) then v += Vector3.yAxis end
    if UIS:IsKeyDown(Enum.KeyCode.LeftShift) then v -= Vector3.yAxis end
    flyBV.Velocity = v * S.flySpeed
end))

-- ESP helper
local espFolder = Instance.new("Folder"); espFolder.Name = "InkHubESP"
pcall(function() espFolder.Parent = (gethui and gethui()) or game:GetService("CoreGui") end)
if not espFolder.Parent then espFolder.Parent = LP:WaitForChild("PlayerGui") end

local function addHighlight(adornee, color, tag)
    if not adornee or adornee:FindFirstChild("InkHL_" .. tag) then return end
    local hl = Instance.new("Highlight")
    hl.Name = "InkHL_" .. tag
    hl.Adornee = adornee
    hl.FillColor = color; hl.OutlineColor = Color3.new(1, 1, 1)
    hl.FillTransparency = 0.5
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Parent = espFolder
    hl:SetAttribute("tag", tag)
end
local function clearHighlights(tag)
    for _, h in ipairs(espFolder:GetChildren()) do if h:GetAttribute("tag") == tag then h:Destroy() end end
end

-- Player ESP: pink = guard-looking (name/team contains guard), green = everyone else
local function isGuard(p)
    local t = p.Team and p.Team.Name:lower() or ""
    return t:find("guard") or t:find("worker") or t:find("front")
end
task.spawn(function()
    while task.wait(1) do
        clearHighlights("plr")
        if S.espPlayers then
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= LP and p.Character then
                    addHighlight(p.Character, isGuard(p) and Color3.fromRGB(255, 40, 120) or Color3.fromRGB(60, 255, 120), "plr")
                end
            end
        end
    end
end)

-- Glass Bridge ESP: uses attributes if the game exposes them, else highlights all panels
local function glassColor(p)
    for _, a in ipairs({"Safe","IsSafe","Real","Strong","Tempered"}) do
        local v = p:GetAttribute(a)
        if v ~= nil then return v and Color3.fromRGB(60,255,120) or Color3.fromRGB(255,60,60), true end
    end
    for _, a in ipairs({"Fake","Breakable","Weak","Kill"}) do
        local v = p:GetAttribute(a)
        if v ~= nil then return v and Color3.fromRGB(255,60,60) or Color3.fromRGB(60,255,120), true end
    end
    return Color3.fromRGB(255,255,255), false
end
local glassWarned = false
task.spawn(function()
    while task.wait(1.5) do
        clearHighlights("glass")
        if S.espGlass then
            local anyKnown = false
            for _, d in ipairs(workspace:GetDescendants()) do
                if d:IsA("BasePart") then
                    local n = d.Name:lower()
                    for _, k in ipairs(KEYS["Glass Bridge"].panels) do
                        if n:find(k, 1, true) then
                            local col, known = glassColor(d)
                            anyKnown = anyKnown or known
                            addHighlight(d, col, "glass")
                            break
                        end
                    end
                end
            end
            if not anyKnown and not glassWarned then
                glassWarned = true
                notify("Glass Bridge", "Panels highlighted, but the game doesn't expose which are safe (server decides). Green/red only shows if attributes exist.", 6)
            end
        end
    end
end)

-- Red Light detection (experimental): looks for a Value/attribute named like "light"
local function isRed(v)
    if typeof(v) == "string" then v = v:lower(); return v:find("red") ~= nil or v:find("stop") ~= nil end
    if typeof(v) == "boolean" then return v end -- adjust if inverted in this game
    return false
end
task.spawn(function()
    while task.wait(0.1) do
        if S.redLightFreeze then
            local red = false
            for _, root in ipairs({RS, workspace}) do
                for _, d in ipairs(root:GetDescendants()) do
                    if d:IsA("ValueBase") and d.Name:lower():find("light") then red = isRed(d.Value) break end
                end
            end
            for _, a in ipairs({"Light","RedLight","State"}) do
                local v = workspace:GetAttribute(a) or RS:GetAttribute(a)
                if v ~= nil then red = isRed(v) end
            end
            S._red = red
        else
            S._red = false
        end
    end
end)

-- Auto click / key spam (Tug of War, Honeycomb tapping, etc.)
task.spawn(function()
    while true do
        if S.autoClick then
            pcall(function()
                local kc = Enum.KeyCode[S.clickKey]
                VIM:SendKeyEvent(true, kc, false, game)
                VIM:SendKeyEvent(false, kc, false, game)
            end)
            task.wait(S.clickRate)
        else
            task.wait(0.25)
        end
    end
end)

-- Anti AFK
LP.Idled:Connect(function()
    if S.antiAfk then
        VirtualUser:CaptureController()
        VirtualUser:ClickButton2(Vector2.new())
    end
end)

-- Fullbright
local origLight = { Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime, FogEnd = Lighting.FogEnd, Ambient = Lighting.Ambient }
local function fullbright(on)
    if on then
        Lighting.Brightness = 2; Lighting.ClockTime = 14; Lighting.FogEnd = 1e6; Lighting.Ambient = Color3.new(1, 1, 1)
    else
        for k, v in pairs(origLight) do Lighting[k] = v end
    end
end

---------------------------------------------------------------- UI
local Window = WindUI:CreateWindow({
    Title = "Ink Game Hub",
    Icon = "skull",
    Author = "all games in one",
    Folder = "InkGameHub",
    Size = UDim2.fromOffset(600, 460),
    Theme = "Dark",
    Transparent = true,
    SideBarWidth = 190,
})
pcall(function() Window:EditOpenButton({ Title = "Ink Hub", Icon = "skull", Draggable = true }) end)

local function group(title, icon)
    local ok, g = pcall(function() return Window:Section({ Title = title, Icon = icon, Opened = true }) end)
    return ok and g or Window
end
local function sec(tab, title) pcall(function() tab:Section({ Title = title }) end) end

local General = group("General", "settings")
local Games   = group("Games", "gamepad-2")

-- Player
local Player = General:Tab({ Title = "Player", Icon = "user" })
sec(Player, "Movement")
Player:Slider({ Title = "Walk Speed", Step = 1, Value = { Min = 16, Max = 200, Default = 16 }, Callback = function(v) S.speed = v end })
Player:Slider({ Title = "Jump Power", Step = 1, Value = { Min = 50, Max = 300, Default = 50 }, Callback = function(v) S.jump = v end })
Player:Toggle({ Title = "Infinite Jump", Default = false, Callback = function(v) S.infJump = v end })
Player:Toggle({ Title = "Noclip", Default = false, Callback = function(v) S.noclip = v end })
Player:Toggle({ Title = "Fly", Desc = "Space = up, Shift = down (mobile: look up/down + joystick)", Default = false,
    Callback = function(v) S.fly = v if v then startFly() else stopFly() end end })
Player:Slider({ Title = "Fly Speed", Step = 1, Value = { Min = 20, Max = 200, Default = 60 }, Callback = function(v) S.flySpeed = v end })
Player:Button({ Title = "Reset Character", Callback = function() local h = hum() if h then h.Health = 0 end end })

-- Visuals
local Visuals = General:Tab({ Title = "Visuals", Icon = "eye" })
Visuals:Toggle({ Title = "Player ESP", Desc = "Green = players, pink = guards/workers", Default = false, Callback = function(v) S.espPlayers = v end })
Visuals:Toggle({ Title = "Fullbright", Default = false, Callback = fullbright })

-- Per-game tabs
local function gameTab(name, icon, builder)
    local tab = Games:Tab({ Title = name, Icon = icon })
    tab:Button({ Title = "Teleport to Start", Callback = function() tpGame(name, "start") end })
    tab:Button({ Title = "Teleport to Finish / Zone", Callback = function() tpGame(name, "finish") end })
    if builder then builder(tab) end
    return tab
end

gameTab("Red Light, Green Light", "traffic-cone", function(t)
    sec(t, "Helpers")
    t:Toggle({ Title = "Freeze on Red Light (experimental)", Desc = "Sets speed to 0 when a 'light' value says red", Default = false,
        Callback = function(v) S.redLightFreeze = v end })
    t:Slider({ Title = "Run Speed", Step = 1, Value = { Min = 16, Max = 120, Default = 16 }, Callback = function(v) S.speed = v end })
end)

gameTab("Honeycomb", "hexagon", function(t)
    t:Toggle({ Title = "Auto Click (tap key)", Default = false, Callback = function(v) S.autoClick = v end })
end)

gameTab("Tug of War", "swords", function(t)
    sec(t, "Auto Pull")
    t:Toggle({ Title = "Auto Pull (spam key)", Default = false, Callback = function(v) S.autoClick = v end })
    t:Dropdown({ Title = "Pull Key", Values = {"E","F","Space","R","Q"}, Value = "E", Callback = function(v) S.clickKey = v end })
    t:Slider({ Title = "Delay (ms)", Step = 5, Value = { Min = 10, Max = 300, Default = 50 }, Callback = function(v) S.clickRate = v / 1000 end })
end)

gameTab("Marbles", "circle-dot")

gameTab("Glass Bridge", "square", function(t)
    sec(t, "Bridge")
    t:Toggle({ Title = "Glass Panel ESP", Default = false, Callback = function(v) S.espGlass = v end })
    t:Toggle({ Title = "Fly Across (use Player tab speed)", Default = false,
        Callback = function(v) S.fly = v if v then startFly() else stopFly() end end })
end)

gameTab("Mingle", "users")
gameTab("Lights Out", "lightbulb-off", function(t)
    t:Toggle({ Title = "Player ESP", Default = false, Callback = function(v) S.espPlayers = v end })
end)
gameTab("Hide and Seek", "search", function(t)
    t:Toggle({ Title = "Player ESP", Default = false, Callback = function(v) S.espPlayers = v end })
    t:Toggle({ Title = "Noclip", Default = false, Callback = function(v) S.noclip = v end })
end)
gameTab("Jump Rope", "footprints", function(t)
    t:Toggle({ Title = "Infinite Jump", Default = false, Callback = function(v) S.infJump = v end })
end)
gameTab("Sky Squid Game", "cloud", function(t)
    t:Toggle({ Title = "Fly", Default = false, Callback = function(v) S.fly = v if v then startFly() else stopFly() end end })
end)
gameTab("Final Round", "trophy")

-- Teleport to players
local TP = General:Tab({ Title = "Teleport", Icon = "map-pin" })
local selected
local function names()
    local t = {}
    for _, p in ipairs(Players:GetPlayers()) do if p ~= LP then table.insert(t, p.Name) end end
    return t
end
local dd = TP:Dropdown({ Title = "Player", Values = names(), Callback = function(v) selected = v end })
TP:Button({ Title = "Teleport to Player", Callback = function()
    local p = selected and Players:FindFirstChild(selected)
    if p and p.Character and hrp() then hrp().CFrame = p.Character:GetPivot() + Vector3.new(0, 3, 0) end
end })
TP:Button({ Title = "Refresh Player List", Callback = function() pcall(function() dd:Refresh(names()) end) end })

-- Misc
local Misc = General:Tab({ Title = "Misc", Icon = "wrench" })
Misc:Toggle({ Title = "Anti AFK", Default = true, Callback = function(v) S.antiAfk = v end })
Misc:Button({ Title = "Scan Map (print names to console)", Desc = "Shows which parts exist so you can tune KEYS at the top", Callback = function()
    local seen, out = {}, {}
    for _, d in ipairs(workspace:GetChildren()) do
        if not seen[d.Name] then seen[d.Name] = true table.insert(out, d.Name .. " [" .. d.ClassName .. "]") end
    end
    print("=== Ink Hub map scan ===\n" .. table.concat(out, "\n"))
    notify("Scan Map", #out .. " top-level objects printed to console (F9)", 4)
end })
Misc:Button({ Title = "Rejoin", Callback = function() TeleportSvc:Teleport(game.PlaceId, LP) end })
Misc:Button({ Title = "Server Hop", Callback = function()
    pcall(function()
        local data = HttpService:JSONDecode(game:HttpGet("https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100"))
        for _, s in ipairs(data.data) do
            if s.playing < s.maxPlayers and s.id ~= game.JobId then TeleportSvc:TeleportToPlaceInstance(game.PlaceId, s.id, LP) return end
        end
    end)
end })
Misc:Button({ Title = "Unload Hub", Callback = function()
    S.fly = false stopFly()
    for _, c in pairs(conns) do c:Disconnect() end
    espFolder:Destroy()
    fullbright(false)
    pcall(function() Window:Destroy() end)
end })

Window:SelectTab(1)
notify("Ink Game Hub", "Loaded. Pick a game category on the left.", 4)

