--[[
  siah lua v2 by itsjsiah
  universal executor compat layer
]]

-- safe env
local function safe_getgenv()
    local ok, g = pcall(function()
        if type(getgenv) == "function" then
            return getgenv()
        end
    end)
    if ok and type(g) == "table" then return g end
    if type(_G) == "table" then return _G end
    return {}
end
local GENV = safe_getgenv()
-- do NOT overwrite global getgenv; use helper everywhere we need it
local function GEnv()
    return safe_getgenv()
end

-- prevent hard crash on missing UNC
local function stub() end
local function identity(x) return x end

cloneref = cloneref or clonereference or identity
clonefunction = clonefunction or copyfunction or identity
newcclosure = newcclosure or protect_function or identity
setreadonly = setreadonly or function(t, r) pcall(function() if table.freeze then table.freeze(t) end end) end
getrawmetatable = getrawmetatable or (type(debug) == "table" and debug.getmetatable) or getmetatable
setrawmetatable = setrawmetatable or (type(debug) == "table" and debug.setmetatable) or setmetatable
getnamecallmethod = getnamecallmethod or get_namecall_method or function() return "" end
checkcaller = checkcaller or function() return true end
islclosure = islclosure or is_l_closure or function() return true end
getgc = getgc or function() return {} end
getrenv = getrenv or function() return _G end
isfile = isfile or function() return false end
isfolder = isfolder or function() return false end
writefile = writefile or function() end
readfile = readfile or function() return "" end
delfile = delfile or function() end
makefolder = makefolder or function() end
listfiles = listfiles or function() return {} end
appendfile = appendfile or function() end
setclipboard = setclipboard or toclipboard or function() end

-- hookfunction / hookmetamethod soft fallbacks
if not hookfunction then
    hookfunction = function(old, new)
        -- last resort: just return new, may not actually hook on weak execs
        return new
    end
end
if not hookmetamethod then
    hookmetamethod = function(obj, method, fn)
        local ok, mt = pcall(getrawmetatable, obj)
        if not ok or not mt then return fn end
        local old = mt[method]
        pcall(function()
            setreadonly(mt, false)
            mt[method] = newcclosure(fn)
            setreadonly(mt, true)
        end)
        return old
    end
end

-- Drawing polyfill (Real / weak UNC)
if not Drawing or not Drawing.new then
    local DrawingAPI = {}
    DrawingAPI.Fonts = { UI = 0, System = 0, Plex = 0, Monospace = 0 }
    function DrawingAPI.new(class)
        local proxy = {
            Visible = false,
            Transparency = 1,
            Color = Color3.new(1,1,1),
            Thickness = 1,
            From = Vector2.new(),
            To = Vector2.new(),
            Size = 0,
            Position = Vector2.new(),
            Text = "",
            Center = false,
            Outline = false,
            OutlineColor = Color3.new(),
            Font = 0,
            Filled = false,
            ZIndex = 0,
            Remove = function(self) self.Visible = false end,
            Destroy = function(self) self.Visible = false end,
        }
        return proxy
    end
    Drawing = DrawingAPI
end

-- queue_on_teleport polyfill already handled later

-- safe HttpGet for loadstring deps
local function safeHttpGet(url)
    local ok, res = pcall(function()
        return game:HttpGet(url)
    end)
    if ok then return res end
    ok, res = pcall(function()
        return game:HttpGetAsync(url)
    end)
    if ok then return res end
    return nil
end


local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer
local function getHRP()
    local c = player.Character; return c and c:FindFirstChild("HumanoidRootPart")
end
local function getHum()
    local c = player.Character; return c and c:FindFirstChildOfClass("Humanoid")
end
local advancedSpeedConn, advancedNoclipConn, advancedIJConn
local function applyAdvancedSpeed()
    if advancedSpeedConn then advancedSpeedConn:Disconnect(); advancedSpeedConn=nil end
    local h=getHum(); if h then pcall(function() h.WalkSpeed=CFG.SPEED_ENABLED and CFG.WALK_SPEED or 16 end) end
    if not CFG.SPEED_ENABLED then return end
    advancedSpeedConn=RunService.Heartbeat:Connect(function()
        if not CFG.SPEED_ENABLED then advancedSpeedConn:Disconnect(); advancedSpeedConn=nil; return end
        local hum=getHum(); if hum and hum.WalkSpeed~=CFG.WALK_SPEED then pcall(function() hum.WalkSpeed=CFG.WALK_SPEED end) end
    end)
end
local function startAdvancedNoclip()
    if advancedNoclipConn then advancedNoclipConn:Disconnect(); advancedNoclipConn=nil end
    advancedNoclipConn=RunService.Stepped:Connect(function()
        if not CFG.NOCLIP then advancedNoclipConn:Disconnect(); advancedNoclipConn=nil; return end
        local c=player.Character; if not c then return end
        for _,p in ipairs(c:GetDescendants()) do
            if p:IsA("BasePart") then pcall(function() p.CanCollide=false end) end
        end
    end)
end
local function startAdvancedIJ()
    if advancedIJConn then advancedIJConn:Disconnect(); advancedIJConn=nil end
    advancedIJConn=UserInputService.JumpRequest:Connect(function()
        if not CFG.INF_JUMP then advancedIJConn:Disconnect(); advancedIJConn=nil; return end
        local h=getHum(); if h then pcall(function() h:ChangeState(Enum.HumanoidStateType.Jumping) end) end
    end)
end
local function applyAdvancedGravity()
    pcall(function() workspace.Gravity=CFG.LOW_GRAVITY and CFG.GRAVITY_VAL or 196.2 end)
end
local function applyAdvancedFPSBoost()
    pcall(function()
        local l=game:GetService("Lighting")
        l.GlobalShadows=false; l.FogEnd=9e9; l.Brightness=0
        workspace.Terrain.WaterWaveSize=0; workspace.Terrain.WaterWaveSpeed=0
        for _,v in ipairs(l:GetChildren()) do
            if v:IsA("BlurEffect") or v:IsA("SunRaysEffect") or v:IsA("ColorCorrectionEffect") or v:IsA("BloomEffect") then v.Enabled=false end
        end
        for _,v in ipairs(workspace:GetDescendants()) do
            pcall(function()
                if v:IsA("ParticleEmitter") or v:IsA("Trail") then v.Lifetime=NumberRange.new(0)
                elseif v:IsA("Fire") or v:IsA("SpotLight") or v:IsA("Smoke") then v.Enabled=false end
            end)
        end
    end)
end
local player = Players.LocalPlayer
if autoload == nil then autoload = true end
if autoleave == nil then autoleave = true end
local rapidFireEnabled = false
local oldInputFunc = nil
local function StartRapidFire()
    if rapidFireEnabled then return end
    rapidFireEnabled = true
    pcall(function()
        local ps = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerScripts")
        if not ps then return end
        local mod = ps:FindFirstChild("Modules")
        if not mod then return end
        local path = mod:FindFirstChild("ClientReplicatedClasses")
        path = path and path:FindFirstChild("ClientFighter")
        path = path and path:FindFirstChild("ClientItem")
        if not path then return end
        local clientItemModule = require(path)
        if not clientItemModule or not clientItemModule.Input then return end
        local inputFunc = clientItemModule.Input
        oldInputFunc = hookfunction(inputFunc, function(...)
            local args = {...}
            if type(args[1]) == "table" and args[1].Info then
                pcall(function()
                    args[1].Info.ShootRecoil = 0
                    args[1].Info.ShootSpread = 0
                    args[1].Info.ProjectileSpeed = 99999999
                    args[1].Info.ShootCooldown = 0
                    args[1].Info.QuickShotCooldown = 0
                end)
            end
            if oldInputFunc then return oldInputFunc(...) end
        end)
    end)
end
local function StopRapidFire()
    if not rapidFireEnabled then return end
    rapidFireEnabled = false
    pcall(function()
        if not oldInputFunc then return end
        local ps = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerScripts")
        local path = ps and ps:FindFirstChild("Modules")
        path = path and path:FindFirstChild("ClientReplicatedClasses")
        path = path and path:FindFirstChild("ClientFighter")
        path = path and path:FindFirstChild("ClientItem")
        if path then
            local clientItemModule = require(path)
            if clientItemModule and clientItemModule.Input then
                hookfunction(clientItemModule.Input, oldInputFunc)
            end
        end
        oldInputFunc = nil
    end)
end
local Wallbang = {Enabled = false, HitPart = "Head"}
local __a1b2c3 = setmetatable({}, {
    __index = function(__d4e5f6, __g7h8i9)
        local __j0k1l2, __m3n4o5 = pcall(function()
            return game:GetService(__g7h8i9)
        end)
        if __m3n4o5 then
            return (cloneref or function(x) return x end)(__m3n4o5)
        end
        return nil
    end
})
local __p6q7r8 = GEnv()
if __p6q7r8.__s9t0u1 then
    __p6q7r8.__s9t0u1:Shutdown()
end
local __v2w3x4 = __a1b2c3.Players
local __y5z6a7 = __a1b2c3.RunService
local __b8c9d0 = __a1b2c3.ReplicatedStorage
local __e1f2g3 = __a1b2c3.Workspace
local __h4i5j6 = __a1b2c3.UserInputService
local __k7l8m9 = __v2w3x4.LocalPlayer
local __n0o1p2 = __e1f2g3.CurrentCamera
local __q3r4s5 = __k7l8m9.PlayerScripts
local __t6u7v8, __w9x0y1
pcall(function() __t6u7v8 = require(__q3r4s5.Modules.ItemTypes.Gun) end)
pcall(function() __w9x0y1 = require(__b8c9d0.Modules.Utility) end)
local __z2a3b4 = setmetatable({}, {
    __index = function(_, __c5d6e7)
        local __f8g9h0 = __k7l8m9.Character
        if not __f8g9h0 then return nil end
        if __c5d6e7 == "__root" then
            return __f8g9h0:FindFirstChild("HumanoidRootPart")
        elseif __c5d6e7 == "__head" then
            return __f8g9h0:FindFirstChild("Head")
        end
        return nil
    end
})
__p6q7r8.__s9t0u1 = {}
do
    local __i1j2k3 = __p6q7r8.__s9t0u1
    function __i1j2k3:__init()
        self.__active = false
        self.__target = nil
        self.__desync = false
        self.__conn1 = nil
        self.__conn2 = nil
        self.__task1 = nil
        self.__oldfunc = nil
        self.__autoshootConnection = nil
    end
    function __i1j2k3:__find()
        local __s7t8u9 = nil
        local __v0w1x2 = math.huge
        for _, __b6c7d8 in next, __v2w3x4:GetPlayers() do
            if __b6c7d8 == __k7l8m9 then continue end
            if __b6c7d8:GetAttribute("TeamID") == __k7l8m9:GetAttribute("TeamID") then continue end
            local __e9f0g1 = __b6c7d8.Character
            if not __e9f0g1 then continue end
            local Tete = __e9f0g1:FindFirstChild("Head")
            local __n8o9p0 = __e9f0g1:FindFirstChildWhichIsA("Humanoid")
            if not (Tete and __n8o9p0 and __n8o9p0.Health > 0) then continue end
            local Distance = (__n0o1p2.CFrame.Position - Tete.Position).Magnitude
            if Distance < __v0w1x2 then
                __v0w1x2 = Distance
                __s7t8u9 = __b6c7d8
            end
        end
        return __s7t8u9
    end
    function __i1j2k3:__getHitPart(char)
        if Wallbang.HitPart == "Head" then
            return char:FindFirstChild("Head")
        else
            return char:FindFirstChild("UpperTorso")
                or char:FindFirstChild("Torso")
                or char:FindFirstChild("HumanoidRootPart")
        end
    end
    function __i1j2k3:__startAutoShoot()
        if self.__autoshootConnection then
            self.__autoshootConnection:Disconnect()
        end
        self.__autoshootConnection = __y5z6a7.Heartbeat:Connect(function()
            if not self.__active then return end
            if not self.__target then return end
            local target = self.__target
            local targetChar = target.Character
            if not targetChar then return end
            local targetHumanoid = targetChar:FindFirstChildWhichIsA("Humanoid")
            if not targetHumanoid or targetHumanoid.Health <= 0 then return end
            local aimPart = self:__getHitPart(targetChar)
            if not aimPart then return end
            __n0o1p2.CFrame = CFrame.new(__n0o1p2.CFrame.Position, aimPart.Position)
            local character = __k7l8m9.Character
            if not character then return end
            local currentTool = character:FindFirstChildWhichIsA("Tool")
            if not currentTool then return end
            local remote = __b8c9d0:FindFirstChild("ShootEvent") or __b8c9d0:FindFirstChild("FireEvent")
            if remote and remote:IsA("RemoteEvent") then
                remote:FireServer()
            end
            local VirtualUser = game:GetService("VirtualUser")
            pcall(function()
                VirtualUser:CaptureController()
                VirtualUser:ClickButton1(Vector2.new(0, 0))
            end)
            pcall(function()
                if currentTool:FindFirstChild("GunModule") then
                    local gun = require(currentTool.GunModule)
                    if gun and gun.Shoot then
                        gun:Shoot()
                    elseif gun and gun.Fire then
                        gun:Fire()
                    end
                end
            end)
        end)
    end
    function __i1j2k3:__setup()
        if self.__conn1 then self.__conn1:Disconnect() end
        self.__conn1 = __y5z6a7.Heartbeat:Connect(function()
            if not self.__active then return end
            self.__target = self:__find()
        end)
        if not __t6u7v8 or not __t6u7v8.StartShooting then
            self:__startAutoShoot()
            return
        end
        local __l4m5n6 = __t6u7v8.StartShooting
        self.__oldfunc = __l4m5n6
        __t6u7v8.StartShooting = function(__o7p8q9, ...)
            local __r0s1t2 = {__l4m5n6(__o7p8q9, ...)}
            if not __o7p8q9.ClientFighter or not __o7p8q9.ClientFighter.IsLocalPlayer then
                return unpack(__r0s1t2)
            end
            local __u3v4w5 = __r0s1t2[3]
            if not __u3v4w5 or typeof(__u3v4w5) ~= "table" then
                return unpack(__r0s1t2)
            end
            __r0s1t2[4] = true
            local __x6y7z8 = self.__target
            if not self.__active or not __x6y7z8 or not __x6y7z8.Character then
                return unpack(__r0s1t2)
            end
            self:__desync_start(__x6y7z8)
            task.wait(0.1)
            if self.__task1 then
                task.cancel(self.__task1)
                self.__task1 = nil
            end
            local TargetPart = self:__getHitPart(__x6y7z8.Character)
            if not TargetPart then
                return unpack(__r0s1t2)
            end
            local TargetPos = TargetPart.Position
            local TargetCF  = TargetPart.CFrame
            local OriginPos = TargetPos - Vector3.new(0, 3, 0)
            if __w9x0y1 and __w9x0y1.EncodeCFrame then
                __u3v4w5[utf8.char(0)] = __w9x0y1:EncodeCFrame(CFrame.new(OriginPos, TargetPos))
                __u3v4w5[utf8.char(1)] = __w9x0y1:EncodeCFrame(CFrame.new(TargetPos))
                __u3v4w5[utf8.char(2)] = TargetPart
                local RandomOffset = TargetCF:ToObjectSpace(
                    CFrame.new(TargetPos + Vector3.new(
                        math.random(-1, 1) * 0.5,
                        math.random(-1, 1) * 0.5,
                        math.random(-1, 1) * 0.5
                    ))
                )
                __u3v4w5[utf8.char(3)] = __w9x0y1:EncodeCFrame(RandomOffset)
            end
            if __u3v4w5.Hitbox then
                __u3v4w5.Hitbox = Wallbang.HitPart == "Head" and "Head" or "Body"
            end
            self.__task1 = task.delay(0.15, function()
                self:__desync_stop()
            end)
            return unpack(__r0s1t2)
        end
        self:__startAutoShoot()
    end
    function __i1j2k3:__desync_start(__c3d4e5)
        if self.__conn2 then self.__conn2:Disconnect() end
        self.__desync = true
        self.__curr = __c3d4e5
        self.__conn2 = __y5z6a7.Heartbeat:Connect(function()
            if not self.__desync then return end
            local __f6g7h8 = __z2a3b4.__root
            if not __f6g7h8 then return end
            local TeteCible = __c3d4e5.Character and __c3d4e5.Character:FindFirstChild("Head")
            if not TeteCible then
                self:__desync_stop()
                return
            end
            local __l2m3n4 = __f6g7h8.CFrame
            local __o5p6q7 = __f6g7h8.Velocity
            local __r8s9t0 = __f6g7h8.RotVelocity
            __f6g7h8.CFrame = TeteCible.CFrame * CFrame.new(0, -5, 0)
            __y5z6a7:BindToRenderStep("__restore", 101, function()
                __f6g7h8.CFrame = __l2m3n4
                __f6g7h8.Velocity = __o5p6q7
                __f6g7h8.RotVelocity = __r8s9t0
                __y5z6a7:UnbindFromRenderStep("__restore")
            end)
        end)
    end
    function __i1j2k3:__desync_stop()
        self.__desync = false
        self.__curr = nil
        if self.__conn2 then
            self.__conn2:Disconnect()
            self.__conn2 = nil
        end
    end
    function __i1j2k3:Start()
        self.__active = true
        self:__setup()
    end
    function __i1j2k3:Shutdown()
        self.__active = false
        if self.__autoshootConnection then
            self.__autoshootConnection:Disconnect()
            self.__autoshootConnection = nil
        end
        if self.__conn1 then self.__conn1:Disconnect() end
        if self.__conn2 then self.__conn2:Disconnect() end
        if self.__task1 then task.cancel(self.__task1) end
        if self.__oldfunc and __t6u7v8 then
            __t6u7v8.StartShooting = self.__oldfunc
        end
    end
end
local AA = {Enabled=false, Speed=50, Connection=nil}
local function StartAntiAim()
    if AA.Connection then AA.Connection:Disconnect() end
    AA.Enabled = true
    local angle = 0
    AA.Connection = RunService.RenderStepped:Connect(function()
        if not AA.Enabled then return end
        local char = player.Character
        if not char then return end
        local hrp = char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        angle = (angle + AA.Speed) % 360
        local currentCF = hrp.CFrame
        local newRotation = CFrame.Angles(0, math.rad(angle), 0)
        local jitter = math.random(-20, 20)
        newRotation = newRotation * CFrame.Angles(math.rad(jitter), 0, math.rad(jitter))
        hrp.CFrame = CFrame.new(currentCF.Position) * newRotation
    end)
end
local function StopAntiAim()
    AA.Enabled = false
    if AA.Connection then AA.Connection:Disconnect(); AA.Connection = nil end
end
local D = {On=false, Device="Touch"}
local spoofThread = nil
local function StartSpoof()
    if spoofThread then task.cancel(spoofThread) end
    spoofThread = task.spawn(function()
        while D.On do
            pcall(function()
                local rs = game:GetService("ReplicatedStorage")
                local remote = rs and rs:FindFirstChild("Remotes")
                if remote then
                    local setControls = remote:FindFirstChild("Replication") and remote.Replication:FindFirstChild("Fighter") and remote.Replication.Fighter:FindFirstChild("SetControls")
                    if setControls then setControls:FireServer(D.Device) end
                end
            end)
            task.wait(5)
        end
    end)
end
local function StopSpoof()
    if spoofThread then task.cancel(spoofThread); spoofThread = nil end
end
local skelIndex = 0
local function getSkelLine(i)
    local pair = SkeletonDrawings[i]
    if not pair then
        local outline = Drawing.new("Line")
        local line = Drawing.new("Line")
        outline.Color = Color3.new(0, 0, 0)
        outline.Thickness = 4
        line.Color = Color3.new(1, 1, 1)
        line.Thickness = 2
        pair = { outline, line }
        SkeletonDrawings[i] = pair
    end
    return pair
end
local function hideSkelFrom(startAt)
    for i = startAt, #SkeletonDrawings do
        local pair = SkeletonDrawings[i]
        if pair then
            pair[1].Visible = false
            pair[2].Visible = false
        end
    end
end
local function UpdateSkeletonESP()
    skelIndex = 0
    local camera = workspace.CurrentCamera
    if not camera then hideSkelFrom(1); return end
    for _, plr in pairs(Players:GetPlayers()) do
        if plr == player then continue end
        local character = plr.Character
        if not character or not character.Parent then continue end
        local humanoid = character:FindFirstChild("Humanoid")
        if not humanoid or humanoid.Health <= 0 then continue end
        local isR15 = IsR15(character)
        local points = isR15 and SkeletonPoints or SkeletonPointsR6
        local parts = GetCharacterParts(character)
        for _, point in pairs(points) do
            local fromPart = parts[point.From]
            local toPart = parts[point.To]
            if fromPart and toPart then
                local fromScreen, fromVis = camera:WorldToViewportPoint(fromPart.Position)
                local toScreen, toVis = camera:WorldToViewportPoint(toPart.Position)
                if fromVis and toVis then
                    skelIndex = skelIndex + 1
                    local pair = getSkelLine(skelIndex)
                    local a = Vector2.new(fromScreen.X, fromScreen.Y)
                    local b = Vector2.new(toScreen.X, toScreen.Y)
                    pair[1].From = a
                    pair[1].To = b
                    pair[1].Visible = true
                    pair[2].From = a
                    pair[2].To = b
                    pair[2].Visible = true
                end
            end
        end
    end
    hideSkelFrom(skelIndex + 1)
end
local TracerDrawings = {}
local TracerColor = Color3.fromRGB(160, 80, 255)
local tracerIndex = 0
local function getTracerLine(i)
    local pair = TracerDrawings[i]
    if not pair then
        local outline = Drawing.new("Line")
        local line = Drawing.new("Line")
        outline.Color = Color3.new(0, 0, 0)
        outline.Thickness = 4
        line.Color = TracerColor
        line.Thickness = 2
        pair = { outline, line }
        TracerDrawings[i] = pair
    end
    return pair
end
local function hideTracersFrom(startAt)
    for i = startAt, #TracerDrawings do
        local pair = TracerDrawings[i]
        if pair then
            pair[1].Visible = false
            pair[2].Visible = false
        end
    end
end
local function UpdateTracers()
    tracerIndex = 0
    local camera = workspace.CurrentCamera
    if not camera then hideTracersFrom(1); return end
    local centerX = camera.ViewportSize.X / 2
    local centerY = camera.ViewportSize.Y
    if centerX <= 0 or centerY <= 0 then hideTracersFrom(1); return end
    for _, plr in pairs(Players:GetPlayers()) do
        if plr == player then continue end
        local character = plr.Character
        if not character or not character.Parent then continue end
        local humanoid = character:FindFirstChild("Humanoid")
        local head = character:FindFirstChild("Head")
        if humanoid and head and humanoid.Health > 0 then
            local headScreen, onScreen = camera:WorldToViewportPoint(head.Position)
            if onScreen then
                tracerIndex = tracerIndex + 1
                local pair = getTracerLine(tracerIndex)
                local from = Vector2.new(centerX, centerY)
                local to = Vector2.new(headScreen.X, headScreen.Y)
                pair[1].From = from
                pair[1].To = to
                pair[1].Visible = true
                pair[2].From = from
                pair[2].To = to
                pair[2].Visible = true
            end
        end
    end
    hideTracersFrom(tracerIndex + 1)
end
local HealthBarDrawings = {}
local WeaponTagDrawings = {}
local gcWeaponNames = {}
local gcWeaponScanAt = 0
local function getGcWeaponName(plr)
    local now = tick()
    if now - gcWeaponScanAt >= 1 then
        gcWeaponScanAt = now
        table.clear(gcWeaponNames)
        pcall(function()
            for _, v in ipairs(getgc(true)) do
                if type(v) == "table" then
                    local owner = rawget(v, "Player")
                    if owner then
                        local name = rawget(v, "WeaponName") or rawget(v, "ItemName")
                        if type(name) == "string" then gcWeaponNames[owner] = name end
                    end
                end
            end
        end)
    end
    return gcWeaponNames[plr]
end
local function getPlayerWeapon(plr)
    local char = plr.Character
    if not char then return "Unknown" end
    local tool = char:FindFirstChildOfClass("Tool")
    if tool then return tool.Name end
    local bp = plr:FindFirstChild("Backpack")
    if bp then
        local equipped = bp:FindFirstChildOfClass("Tool")
        if equipped then return equipped.Name end
    end
    return getGcWeaponName(plr) or "Unknown"
end
local healthSets = {}
local healthSeen = {}
local function getHealthSet(plr)
    local set = healthSets[plr]
    if not set then
        local boxOutline = Drawing.new("Square")
        boxOutline.Filled = false
        boxOutline.Color = Color3.fromRGB(0, 0, 0)
        boxOutline.Thickness = 3
        local box = Drawing.new("Square")
        box.Filled = false
        box.Thickness = 1.5
        local nameTag = Drawing.new("Text")
        nameTag.Size = 12
        nameTag.Font = Drawing.Fonts.UI
        nameTag.Center = true
        nameTag.Outline = true
        local hpBg = Drawing.new("Square")
        hpBg.Filled = true
        hpBg.Color = Color3.fromRGB(0, 0, 0)
        hpBg.Transparency = 0.5
        local hpFill = Drawing.new("Square")
        hpFill.Filled = true
        hpFill.Transparency = 1
        local hpText = Drawing.new("Text")
        hpText.Size = 11
        hpText.Font = Drawing.Fonts.UI
        hpText.Center = true
        hpText.Outline = true
        set = { boxOutline, box, nameTag, hpBg, hpFill, hpText }
        healthSets[plr] = set
        for _, d in ipairs(set) do table.insert(HealthBarDrawings, d) end
    end
    return set
end
local function hideHealthSet(set)
    for i = 1, #set do set[i].Visible = false end
end
local function UpdateHealthWeaponESP()
    table.clear(healthSeen)
    if not SETTINGS.ENABLE_HEALTH_ESP and not SETTINGS.ENABLE_NAME_ESP and not SETTINGS.ENABLE_BOXES_ESP then
        for _, set in pairs(healthSets) do hideHealthSet(set) end
        return
    end
    local camera = workspace.CurrentCamera
    if not camera then
        for _, set in pairs(healthSets) do hideHealthSet(set) end
        return
    end
    local white = Color3.fromRGB(255, 255, 255)
    for _, plr in pairs(Players:GetPlayers()) do
        if plr == player then continue end
        local char = plr.Character
        if not char or not char.Parent then continue end
        local hum = char:FindFirstChild("Humanoid")
        local head = char:FindFirstChild("Head")
        local root = char:FindFirstChild("HumanoidRootPart")
        if not hum or not head or not root or hum.Health <= 0 then continue end
        local headSP, headVis = camera:WorldToViewportPoint(head.Position + Vector3.new(0, 0.7, 0))
        local rootSP, rootVis = camera:WorldToViewportPoint(root.Position)
        local footSP = camera:WorldToViewportPoint(root.Position - Vector3.new(0, 3.2, 0))
        if not headVis and not rootVis then continue end
        local set = getHealthSet(plr)
        healthSeen[plr] = true
        local boxOutline, box, nameTag, hpBg, hpFill, hpText = set[1], set[2], set[3], set[4], set[5], set[6]
        local boxH = math.abs(headSP.Y - footSP.Y)
        local boxW = boxH * 0.5
        local boxX = headSP.X - boxW / 2
        local boxY = headSP.Y
        local hpPct = math.clamp(hum.Health / hum.MaxHealth, 0, 1)
        if SETTINGS.ENABLE_BOXES_ESP then
            boxOutline.Visible = true
            boxOutline.Position = Vector2.new(boxX - 1, boxY - 1)
            boxOutline.Size = Vector2.new(boxW + 2, boxH + 2)
            box.Visible = true
            box.Color = white
            box.Position = Vector2.new(boxX, boxY)
            box.Size = Vector2.new(boxW, boxH)
        else
            boxOutline.Visible = false
            box.Visible = false
        end
        if SETTINGS.ENABLE_NAME_ESP then
            nameTag.Visible = true
            nameTag.Text = plr.Name
            nameTag.Color = white
            nameTag.Position = Vector2.new(headSP.X, boxY - 16)
        else
            nameTag.Visible = false
        end
        if SETTINGS.ENABLE_HEALTH_ESP then
            hpBg.Visible = true
            hpBg.Position = Vector2.new(boxX - 8, boxY)
            hpBg.Size = Vector2.new(5, boxH)
            hpFill.Visible = true
            hpFill.Color = Color3.new(1 - hpPct, hpPct, 0)
            hpFill.Position = Vector2.new(boxX - 8, boxY + boxH - boxH * hpPct)
            hpFill.Size = Vector2.new(5, boxH * hpPct)
            hpText.Visible = true
            hpText.Text = tostring(math.floor(hum.Health)) .. " HP"
            hpText.Color = white
            hpText.Position = Vector2.new(headSP.X, boxY - 14)
        else
            hpBg.Visible = false
            hpFill.Visible = false
            hpText.Visible = false
        end
    end
    for plr, set in pairs(healthSets) do
        if not healthSeen[plr] then hideHealthSet(set) end
    end
end
local highlights = {}
local XRayColor = Color3.fromRGB(160, 80, 255)
local xrayActive = false
local function ApplyXRayToCharacter(character, plr)
    if not xrayActive then return end
    if plr == player then return end
    if not character or not character.Parent then return end
    if highlights[plr] then
        pcall(function() highlights[plr]:Destroy() end)
        highlights[plr] = nil
    end
    local hl = Instance.new("Highlight")
    hl.FillColor = XRayColor
    hl.FillTransparency = 0.5
    hl.OutlineTransparency = 1
    hl.Adornee = character
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Parent = character
    highlights[plr] = hl
end
local function UpdateAllXRay()
    for _, plr in pairs(Players:GetPlayers()) do
        if plr ~= player then
            local character = plr.Character
            if character and character.Parent then
                local humanoid = character:FindFirstChild("Humanoid")
                if humanoid and humanoid.Health > 0 then
                    ApplyXRayToCharacter(character, plr)
                else
                    if highlights[plr] then
                        pcall(function() highlights[plr]:Destroy() end)
                        highlights[plr] = nil
                    end
                end
            else
                if highlights[plr] then
                    pcall(function() highlights[plr]:Destroy() end)
                    highlights[plr] = nil
                end
            end
        end
    end
end
local function SetupXRayWatcher(plr)
    if plr == player then return end
    plr.CharacterAdded:Connect(function(character)
        repeat task.wait() until character and character.Parent
        task.wait(0.3)
        if xrayActive then
            local humanoid = character:FindFirstChild("Humanoid")
            if humanoid and humanoid.Health > 0 then
                ApplyXRayToCharacter(character, plr)
            end
        end
    end)
    if plr.Character then
        local humanoid = plr.Character:FindFirstChild("Humanoid")
        if humanoid then
            humanoid.Died:Connect(function()
                if highlights[plr] then
                    pcall(function() highlights[plr]:Destroy() end)
                    highlights[plr] = nil
                end
            end)
        end
    end
end
local function StartXRay()
    xrayActive = true
    UpdateAllXRay()
end
local function StopXRay()
    xrayActive = false
    for _, plr in pairs(Players:GetPlayers()) do
        if highlights[plr] then
            pcall(function() highlights[plr]:Destroy() end)
            highlights[plr] = nil
        end
    end
end
local noRecoilEnabled = false
local noRecoilConnection = nil
local startPitch, startYaw
local function getAngles()
    local camera = workspace.CurrentCamera
    local lv = camera.CFrame.LookVector
    local pitch = math.asin(-lv.Y)
    local yaw = math.atan2(lv.X, lv.Z)
    return pitch, yaw
end
local function normalize(angle)
    while angle > math.pi do angle = angle - 2 * math.pi end
    while angle < -math.pi do angle = angle + 2 * math.pi end
    return angle
end
local function startNoRecoil()
    if noRecoilEnabled then return end
    if noRecoilConnection then 
        noRecoilConnection:Disconnect()
        noRecoilConnection = nil
    end
    noRecoilEnabled = true
    UserInputService.InputBegan:Connect(function(input, gp)
        if gp or not noRecoilEnabled then return end
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            startPitch, startYaw = getAngles()
            if noRecoilConnection then noRecoilConnection:Disconnect() end
            noRecoilConnection = RunService.RenderStepped:Connect(function()
                if not noRecoilEnabled or not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
                    if noRecoilConnection then 
                        noRecoilConnection:Disconnect()
                        noRecoilConnection = nil
                    end
                    return
                end
                local curPitch, curYaw = getAngles()
                local deltaPitch = curPitch - startPitch
                local deltaYaw = normalize(curYaw - startYaw)
                local newPitch = curPitch - deltaPitch
                local newYaw = curYaw - deltaYaw
                local lv = Vector3.new(
                    math.cos(newPitch) * math.sin(newYaw),
                    -math.sin(newPitch),
                    math.cos(newPitch) * math.cos(newYaw)
                )
                local camera = workspace.CurrentCamera
                camera.CFrame = CFrame.new(camera.CFrame.Position, camera.CFrame.Position + lv)
            end)
        end
    end)
end
local function stopNoRecoil()
    noRecoilEnabled = false
    if noRecoilConnection then
        noRecoilConnection:Disconnect()
        noRecoilConnection = nil
    end
end
local textureColorActive = false
local textureColorConnection = nil
local currentTextureColor = Color3.fromRGB(255, 0, 0)
local function applyTextureColor(color)
    for _, obj in pairs(workspace:GetDescendants()) do
        pcall(function()
            if obj:IsA("BasePart") then
                local parentModel = obj:FindFirstAncestorOfClass("Model")
                if not (parentModel and parentModel:FindFirstChildOfClass("Humanoid")) then
                    obj.Color = color
                end
            end
            if obj:IsA("Decal") or obj:IsA("Texture") then
                obj.Color3 = color
            end
        end)
    end
end
local function startTextureColorChanger(color)
    if textureColorConnection then textureColorConnection:Disconnect() end
    textureColorActive = true
    currentTextureColor = color
    applyTextureColor(color)
    textureColorConnection = workspace.DescendantAdded:Connect(function(desc)
        if textureColorActive then
            task.wait(0.05)
            pcall(function()
                if desc:IsA("BasePart") then
                    local parentModel = desc:FindFirstAncestorOfClass("Model")
                    if not (parentModel and parentModel:FindFirstChildOfClass("Humanoid")) then
                        desc.Color = currentTextureColor
                    end
                end
                if desc:IsA("Decal") or desc:IsA("Texture") then
                    desc.Color3 = currentTextureColor
                end
            end)
        end
    end)
end
local function stopTextureColorChanger()
    textureColorActive = false
    if textureColorConnection then
        textureColorConnection:Disconnect()
        textureColorConnection = nil
    end
end
local function setupGameplayFunctions(ctx)
    local Library = ctx.Library
    local lp = ctx.lp
    local cam = ctx.cam
    local SETTINGS = ctx.SETTINGS
    local Workspace = ctx.Workspace
    local ReplicatedStorage = ctx.ReplicatedStorage
    local Players = ctx.Players
    local RunService = ctx.RunService
    local UserInputService = ctx.UserInputService
    local function cleanupFly()
        if ctx.flyThread then task.cancel(ctx.flyThread); ctx.flyThread = nil end
        if ctx.bodyVelocity then ctx.bodyVelocity:Destroy(); ctx.bodyVelocity = nil end
        if ctx.bodyGyro then ctx.bodyGyro:Destroy(); ctx.bodyGyro = nil end
    end
    ctx.cleanupFly = cleanupFly
    ctx.startFly = function()
        if ctx.followActive then return end
        local char = lp.Character
        if not char then return end
        local root = char:FindFirstChild("HumanoidRootPart")
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not root or not hum then return end
        cleanupFly()
        ctx.bodyVelocity = Instance.new("BodyVelocity", root)
        ctx.bodyVelocity.MaxForce = Vector3.new(1e6, 1e6, 1e6)
        ctx.bodyVelocity.Velocity = Vector3.new(0, 0, 0)
        ctx.bodyGyro = Instance.new("BodyGyro", root)
        ctx.bodyGyro.MaxTorque = Vector3.new(1e6, 1e6, 1e6)
        ctx.bodyGyro.P = 10000
        hum:ChangeState(Enum.HumanoidStateType.Swimming)
        ctx.flyEnabled = true
        ctx.flyThread = task.spawn(function()
            while ctx.flyEnabled and char and char.Parent and root and root.Parent do
                local humCurrent = char:FindFirstChildOfClass("Humanoid")
                if humCurrent then
                    local moveDir = humCurrent.MoveDirection
                    if ctx.bodyVelocity then
                        ctx.bodyVelocity.Velocity = moveDir.Magnitude > 0 and moveDir * ctx.flySpeed or Vector3.new(0, 0, 0)
                    end
                    if ctx.bodyGyro then ctx.bodyGyro.CFrame = cam.CFrame end
                    if humCurrent:GetState() ~= Enum.HumanoidStateType.Swimming then
                        humCurrent:ChangeState(Enum.HumanoidStateType.Swimming)
                    end
                end
                task.wait()
            end
            cleanupFly()
        end)
    end
    ctx.stopFly = function()
        ctx.flyEnabled = false
        cleanupFly()
        local char = lp.Character
        if char then
            local hum = char:FindFirstChildOfClass("Humanoid")
            if hum and hum:GetState() == Enum.HumanoidStateType.Swimming then
                hum:ChangeState(Enum.HumanoidStateType.GettingUp)
            end
        end
    end
    ctx.startNoclip = function()
        if ctx.noclipConnection then ctx.noclipConnection:Disconnect() end
        ctx.noclipActive = true
        ctx.noclipConnection = RunService.Stepped:Connect(function()
            if SETTINGS.ENABLE_NOCLIP and lp.Character and not ctx.followActive then
                for _, part in pairs(lp.Character:GetDescendants()) do
                    if part:IsA("BasePart") then part.CanCollide = false end
                end
            end
        end)
    end
    ctx.stopNoclip = function()
        ctx.noclipActive = false
        if ctx.noclipConnection then ctx.noclipConnection:Disconnect(); ctx.noclipConnection = nil end
        if lp.Character and not ctx.followActive then
            for _, part in pairs(lp.Character:GetDescendants()) do
                if part:IsA("BasePart") then part.CanCollide = true end
            end
        end
    end
    ctx.stopFollow = function()
        ctx.followActive = false
        if ctx.followConnection then ctx.followConnection:Disconnect(); ctx.followConnection = nil end
        ctx.followTarget = nil
    end
    local function isPlayerAliveForTP(plr)
        if not plr.Character then return false end
        local hum = plr.Character:FindFirstChildOfClass("Humanoid")
        return hum and hum.Health > 0
    end
    local function getNearestEnemy()
        local closestDistance = math.huge
        local closestPlr = nil
        local myPos = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart") and lp.Character.HumanoidRootPart.Position
        if not myPos then return nil end
        for _, plr in pairs(Players:GetPlayers()) do
            if plr ~= lp and isPlayerAliveForTP(plr) and plr.Character and plr.Character:FindFirstChild("HumanoidRootPart") then
                local hrp = plr.Character.HumanoidRootPart
                local distance = (myPos - hrp.Position).Magnitude
                if distance < closestDistance then
                    closestDistance = distance
                    closestPlr = plr
                end
            end
        end
        return closestPlr
    end
    ctx.startFollow = function()
        if ctx.followActive then ctx.stopFollow(); return end
        ctx.followActive = true
        ctx.followConnection = RunService.RenderStepped:Connect(function()
            if not ctx.followActive then return end
            local char = lp.Character
            if not char then return end
            local hum = char:FindFirstChildOfClass("Humanoid")
            if not hum then return end
            if hum.Health <= 0 then
                if SETTINGS.AUTO_RETARGET then
                    task.wait(SETTINGS.RETARGET_DELAY)
                    ctx.followTarget = getNearestEnemy()
                end
                return
            end
            if not ctx.followTarget or not isPlayerAliveForTP(ctx.followTarget) then
                ctx.followTarget = getNearestEnemy()
                if not ctx.followTarget then return end
            end
            if ctx.followTarget and ctx.followTarget.Character then
                local targetHrp = ctx.followTarget.Character:FindFirstChild("HumanoidRootPart")
                if targetHrp then
                    local myHrp = char:FindFirstChild("HumanoidRootPart")
                    if myHrp then
                        myHrp.CFrame = targetHrp.CFrame + Vector3.new(0, SETTINGS.FOLLOW_HEIGHT, 0)
                    end
                end
            end
        end)
    end
    local function isMapPart(part)
        if not part:IsA("BasePart") then return false end
        if part:FindFirstAncestorOfClass("Tool") then return false end
        local parentModel = part:FindFirstAncestorOfClass("Model")
        if parentModel and parentModel:FindFirstChildOfClass("Humanoid") then return false end
        if part.Size.Magnitude < 5 then return false end
        if not part.Anchored then return false end
        return true
    end
    ctx.startDarkTexture = function()
        if ctx.darkTextureConnection then ctx.darkTextureConnection:Disconnect() end
        ctx.darkTextureActive = true
        for _, part in pairs(Workspace:GetDescendants()) do
            if isMapPart(part) then
                pcall(function() part.Color = Color3.fromRGB(50,50,50); part.Material = Enum.Material.SmoothPlastic end)
            end
        end
        ctx.darkTextureConnection = Workspace.DescendantAdded:Connect(function(desc)
            if ctx.darkTextureActive and isMapPart(desc) then
                task.wait(0.1)
                pcall(function() desc.Color = Color3.fromRGB(50,50,50); desc.Material = Enum.Material.SmoothPlastic end)
            end
        end)
    end
    ctx.stopDarkTexture = function()
        ctx.darkTextureActive = false
        if ctx.darkTextureConnection then ctx.darkTextureConnection:Disconnect(); ctx.darkTextureConnection = nil end
    end
    ctx.startFPSBoost = function()
        if ctx.fpsBoostConnection then return end
        pcall(function()
            for _, v in pairs(Workspace:GetDescendants()) do
                if v:IsA("Decal") or v:IsA("Texture") then v:Destroy() end
                if v:IsA("ParticleEmitter") or v:IsA("Trail") or v:IsA("Fire") or v:IsA("Smoke") or v:IsA("Sparkles") then v:Destroy() end
                if v:IsA("PointLight") or v:IsA("SpotLight") or v:IsA("SurfaceLight") then v:Destroy() end
                if v:IsA("BloomEffect") or v:IsA("BlurEffect") or v:IsA("SunRaysEffect") then v:Destroy() end
                if v:IsA("Water") then v.Material = Enum.Material.SmoothPlastic end
            end
            local sky = Workspace:FindFirstChildOfClass("Sky")
            if sky then sky:Destroy() end
            ctx.Lighting.ClockTime = 12
            ctx.Lighting.GlobalShadows = false
            ctx.Lighting.Brightness = 1
            ctx.Lighting.Ambient = Color3.fromRGB(80, 80, 80)
        end)
        ctx.fpsBoostConnection = Workspace.DescendantAdded:Connect(function(desc)
            task.wait(0.1)
            pcall(function()
                if desc:IsA("Decal") or desc:IsA("Texture") then desc:Destroy() end
                if desc:IsA("ParticleEmitter") or desc:IsA("Trail") or desc:IsA("Fire") or desc:IsA("Smoke") or desc:IsA("Sparkles") then desc:Destroy() end
                if desc:IsA("PointLight") or desc:IsA("SpotLight") or desc:IsA("SurfaceLight") then desc:Destroy() end
            end)
        end)
    end
    ctx.stopFPSBoost = function()
        if ctx.fpsBoostConnection then ctx.fpsBoostConnection:Disconnect(); ctx.fpsBoostConnection = nil end
    end
    ctx.startStretchRes = function()
        if ctx.stretchConnection then ctx.stretchConnection:Disconnect() end
        if SETTINGS.ENABLE_STRETCH_RES then
            ctx.stretchConnection = RunService.RenderStepped:Connect(function()
                cam.CFrame = cam.CFrame * CFrame.new(0, 0, 0, 1, 0, 0, 0, SETTINGS.STRETCH_AMOUNT, 0, 0, 0, 1)
            end)
        end
    end
    ctx.stopStretchRes = function()
        if ctx.stretchConnection then ctx.stretchConnection:Disconnect(); ctx.stretchConnection = nil end
    end
    local KILL_REPLACEMENT = 8941612531
    local SHOOT_REPLACEMENT = 5043539486
    local WIN_REPLACEMENT = 140314442804013
    local OTHER_REPLACEMENT = 97859770743369
    local soundReplacements = {
        [16530229616]=KILL_REPLACEMENT,[16530229541]=KILL_REPLACEMENT,[16530229695]=KILL_REPLACEMENT,
        [16537337310]=SHOOT_REPLACEMENT,[16537449730]=SHOOT_REPLACEMENT,
        [16810041280]=WIN_REPLACEMENT,[13110130082]=OTHER_REPLACEMENT
    }
    local function replaceSound(obj)
        for oldId, newId in pairs(soundReplacements) do
            local oldFormatted = "rbxassetid://" .. tostring(oldId)
            if obj.SoundId == oldFormatted or obj.SoundId:find(tostring(oldId)) then
                obj.SoundId = "rbxassetid://" .. tostring(newId); break
            end
        end
    end
    ctx.setupSoundReplacer = function()
        if not SETTINGS.ENABLE_SOUND_REPLACER then return end
        for _, obj in ipairs(Workspace:GetDescendants()) do
            if obj:IsA("Sound") then replaceSound(obj) end
        end
        game.DescendantAdded:Connect(function(child)
            if child:IsA("Sound") then replaceSound(child) end
        end)
    end
    ctx.setupSkyChanger = function()
        if SETTINGS.ENABLE_SKY_CHANGER then
            pcall(function() loadstring(game:HttpGet("https://rawscripts.net/raw/Universal-Script-Cosmos-sky-60497"))() end)
        else
            for _, v in pairs(ctx.Lighting:GetChildren()) do if v:IsA("Sky") then v:Destroy() end end
        end
    end
    ctx.setupCustomSky1 = function()
        for _, v in pairs(ctx.Lighting:GetChildren()) do if v:IsA("Sky") then v:Destroy() end end
        local s = Instance.new("Sky")
        s.SkyboxBk="rbxassetid://159454299"; s.SkyboxDn="rbxassetid://159454296"
        s.SkyboxFt="rbxassetid://159454293"; s.SkyboxLf="rbxassetid://159454286"
        s.SkyboxRt="rbxassetid://159454288"; s.SkyboxUp="rbxassetid://159454300"
        s.SunAngularSize=0; s.MoonAngularSize=0; s.Name="CustomSky1"; s.Parent=ctx.Lighting
        ctx.Lighting.Ambient=Color3.fromRGB(150,150,150); ctx.Lighting.OutdoorAmbient=Color3.fromRGB(100,100,100)
    end
    ctx.setupCustomSky2 = function()
        for _, v in pairs(ctx.Lighting:GetChildren()) do if v:IsA("Sky") then v:Destroy() end end
        local sky = Instance.new("Sky")
        sky.SkyboxBk="rbxassetid://678556371"; sky.SkyboxDn="rbxassetid://678556361"
        sky.SkyboxFt="rbxassetid://678556368"; sky.SkyboxLf="rbxassetid://678556373"
        sky.SkyboxRt="rbxassetid://678556360"; sky.SkyboxUp="rbxassetid://678556362"
        sky.Name="CustomSky2"; sky.Parent=ctx.Lighting
    end
    local function getTargetPart(character, boneType)
        boneType = boneType or SETTINGS.HITBOX_TARGET
        return character:FindFirstChild(boneType) or character:FindFirstChild("Head")
    end
    ctx.getTargetPart = getTargetPart
    local function getPredictedPosition(targetPart, targetVelocity)
        if not SETTINGS.ENABLE_PREDICTION then return targetPart.Position end
        local currentPos = targetPart.Position
        local distance = (currentPos - cam.CFrame.Position).Magnitude
        local travelTime = distance / 999999
        return currentPos + (targetVelocity * travelTime * SETTINGS.PREDICTION_STRENGTH)
    end
    ctx.getTargetInFOV = function(useSilentBone)
        local center = Vector2.new(cam.ViewportSize.X/2, cam.ViewportSize.Y/2)
        local bestTarget, bestPos, bestDist, bestScore = nil, nil, SETTINGS.FOV/2, -math.huge
        local boneToUse = useSilentBone and SETTINGS.SILENT_AIM_BONE or SETTINGS.HITBOX_TARGET
        local hitchance = SETTINGS.SILENT_HITCHANCE or 100
        if hitchance < 100 and math.random(1,100) > hitchance then
            return nil, nil
        end
        for _, plr in pairs(Players:GetPlayers()) do
            if plr ~= lp and plr.Character then
                -- team check
                if plr:GetAttribute("TeamID") and lp:GetAttribute("TeamID") and plr:GetAttribute("TeamID") == lp:GetAttribute("TeamID") then
                    continue
                end
                local hum = plr.Character:FindFirstChildOfClass("Humanoid")
                if hum and hum.Health > 0 then
                    local targetPart = getTargetPart(plr.Character, boneToUse)
                    if not targetPart then
                        targetPart = plr.Character:FindFirstChild("Head") or plr.Character:FindFirstChild("HumanoidRootPart")
                    end
                    if targetPart then
                        local rootPart = plr.Character:FindFirstChild("HumanoidRootPart")
                        local velocity = rootPart and (rootPart.AssemblyLinearVelocity or rootPart.Velocity) or Vector3.new(0,0,0)
                        -- stronger prediction for silent
                        local aimPos = getPredictedPosition(targetPart, velocity)
                        if SETTINGS.ENABLE_PREDICTION and SETTINGS.PREDICTION_STRENGTH then
                            local dist = (aimPos - cam.CFrame.Position).Magnitude
                            local lead = math.clamp(dist / 350, 0.05, 0.45) * (SETTINGS.PREDICTION_STRENGTH or 1)
                            aimPos = aimPos + velocity * lead
                        end
                        local screenPos, onScreen = cam:WorldToViewportPoint(aimPos)
                        if onScreen then
                            local rp = RaycastParams.new()
                            rp.FilterType = Enum.RaycastFilterType.Exclude
                            rp.FilterDescendantsInstances = {lp.Character, cam}
                            local origin = cam.CFrame.Position
                            local dir = (aimPos - origin)
                            local ray = Workspace:Raycast(origin, dir.Unit * dir.Magnitude, rp)
                            local visible = true
                            if SETTINGS.VISIBLE_ONLY then
                                visible = (not ray) or ray.Instance:IsDescendantOf(plr.Character)
                            end
                            if visible then
                                local screenDist = (Vector2.new(screenPos.X, screenPos.Y) - center).Magnitude
                                if screenDist < bestDist then
                                    -- score prefers closer 3d distance + head
                                    local worldDist = (aimPos - origin).Magnitude
                                    local score = (1 / math.max(worldDist, 1)) * 1000 - screenDist
                                    if targetPart.Name == "Head" then score = score + 50 end
                                    if score > bestScore then
                                        bestScore = score
                                        bestDist = screenDist
                                        bestTarget = plr
                                        bestPos = aimPos
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        return bestPos, bestTarget
    end
    ctx.startAimbot = function()
        if ctx.aimbotConnection then return end
        ctx.aimbotConnection = RunService:BindToRenderStep("VeytoksProject_Aimbot", Enum.RenderPriority.Camera.Value+1, function()
            if not SETTINGS.ENABLE_AIMBOT then ctx.currentLockTarget = nil; return end
            if ctx.followActive then return end
            if SETTINGS.USE_KEYBIND then
                if not UserInputService:IsKeyDown(Enum.KeyCode[SETTINGS.AIMBOT_KEY]) then
                    ctx.currentLockTarget = nil; return
                end
            end
            if not lp.Character then return end
            local targetPos, targetPlayer = ctx.getTargetInFOV(false)
            if targetPlayer and targetPos then
                ctx.currentLockTarget = targetPlayer
                if SETTINGS.AIMBOT_MODE == "Smooth" then
                    cam.CFrame = cam.CFrame:Lerp(CFrame.new(cam.CFrame.Position, targetPos), SETTINGS.SMOOTHNESS)
                else
                    cam.CFrame = CFrame.new(cam.CFrame.Position, targetPos)
                end
            else
                ctx.currentLockTarget = nil
            end
        end)
    end
    ctx.stopAimbot = function()
        if ctx.aimbotConnection then
            RunService:UnbindFromRenderStep("VeytoksProject_Aimbot")
            ctx.aimbotConnection = nil
        end
        ctx.currentLockTarget = nil
    end
    ctx.setupSilentAim = function()
        if ctx.silentHooked then return end
        for _, module in pairs(ReplicatedStorage:GetDescendants()) do
            if module:IsA("ModuleScript") and module.Name == "Utility" then
                local success, utility = pcall(function() return require(module) end)
                if success and utility and utility.Raycast then
                    ctx.originalRaycast = utility.Raycast
                    ctx.silentUtility = utility
                    utility.Raycast = function(...)
                        local args = {...}
                        if SETTINGS.ENABLE_SILENT_AIM then
                            local targetPos, targetPlayer = ctx.getTargetInFOV(true)
                            if targetPos and targetPlayer and targetPlayer.Character then
                                -- prefer predicted position for accuracy
                                if #args >= 3 then
                                    args[3] = targetPos
                                end
                                if #args >= 4 and typeof(args[4]) == "RaycastParams" then
                                    -- keep params
                                end
                            end
                        end
                        return ctx.originalRaycast(table.unpack(args))
                    end
                    ctx.silentHooked = true
                end
                break
            end
        end
    end
    ctx.stopSilentAim = function()
        if ctx.silentHooked and ctx.silentUtility and ctx.originalRaycast then
            pcall(function()
                ctx.silentUtility.Raycast = ctx.originalRaycast
            end)
            ctx.silentHooked = false
            ctx.originalRaycast = nil
            ctx.silentUtility = nil
        end
    end
    ctx.StartSkeletonESP = function()
        if ctx.skeletonEspConnection then ctx.skeletonEspConnection:Disconnect() end
        local skelLast = 0
        ctx.skeletonEspConnection = RunService.RenderStepped:Connect(function()
            if not SETTINGS.ENABLE_SKELETON_ESP then return end
            local now = os.clock()
            if now - skelLast < 0.05 then return end
            skelLast = now
            pcall(UpdateSkeletonESP)
        end)
    end
    ctx.StopSkeletonESP = function()
        if ctx.skeletonEspConnection then ctx.skeletonEspConnection:Disconnect(); ctx.skeletonEspConnection = nil end
        for _, pair in pairs(SkeletonDrawings) do pcall(function() pair[1]:Remove() pair[2]:Remove() end) end
        SkeletonDrawings = {}; skelIndex = 0
    end
    ctx.StartTracers = function()
        if ctx.tracersConnection then ctx.tracersConnection:Disconnect() end
        local tracersLast = 0
        ctx.tracersConnection = RunService.RenderStepped:Connect(function()
            if not SETTINGS.ENABLE_TRACERS then return end
            local now = os.clock()
            if now - tracersLast < 0.05 then return end
            tracersLast = now
            pcall(UpdateTracers)
        end)
    end
    ctx.StopTracers = function()
        if ctx.tracersConnection then ctx.tracersConnection:Disconnect(); ctx.tracersConnection = nil end
        for _, pair in pairs(TracerDrawings) do pcall(function() pair[1]:Remove() pair[2]:Remove() end) end
        TracerDrawings = {}; tracerIndex = 0
    end
    ctx.StartHealthWeaponESP = function()
        if ctx.healthWeaponConn then ctx.healthWeaponConn:Disconnect() end
        local hwLast = 0
        ctx.healthWeaponConn = RunService.RenderStepped:Connect(function()
            if not (SETTINGS.ENABLE_HEALTH_ESP or SETTINGS.ENABLE_NAME_ESP or SETTINGS.ENABLE_BOXES_ESP) then return end
            local now = os.clock()
            if now - hwLast < 0.05 then return end
            hwLast = now
            pcall(UpdateHealthWeaponESP)
        end)
    end
    ctx.StopHealthWeaponESP = function()
        if ctx.healthWeaponConn then ctx.healthWeaponConn:Disconnect(); ctx.healthWeaponConn = nil end
        for _, d in pairs(HealthBarDrawings) do pcall(function() d:Remove() end) end
        for _, d in pairs(WeaponTagDrawings) do pcall(function() d:Remove() end) end
        HealthBarDrawings = {}; WeaponTagDrawings = {}; healthSets = {}; table.clear(healthSeen)
    end
    ctx.StartXRayPersistant = function()
        xrayActive = true
        UpdateAllXRay()
        if ctx.xrayThread then task.cancel(ctx.xrayThread) end
        ctx.xrayThread = task.spawn(function()
            while xrayActive do
                task.wait(0.5)
                if xrayActive then
                    for _, plr in pairs(Players:GetPlayers()) do
                        if plr ~= lp and plr.Character and plr.Character.Parent then
                            local humanoid = plr.Character:FindFirstChild("Humanoid")
                            if humanoid and humanoid.Health > 0 then
                                if not highlights[plr] or highlights[plr].Adornee ~= plr.Character then
                                    ApplyXRayToCharacter(plr.Character, plr)
                                end
                            end
                        end
                    end
                end
            end
        end)
    end
    ctx.StopXRayPersistant = function()
        xrayActive = false
        if ctx.xrayThread then task.cancel(ctx.xrayThread); ctx.xrayThread = nil end
        for _, plr in pairs(Players:GetPlayers()) do
            if highlights[plr] then
                pcall(function() highlights[plr]:Destroy() end)
                highlights[plr] = nil
            end
        end
    end
    task.spawn(function()
        while true do
            if SETTINGS.ENABLE_TRIGGERBOT then
                local targetPos, _ = ctx.getTargetInFOV(false)
                if targetPos then
                    pcall(function()
                        mouse1press(); task.wait(SETTINGS.TRIGGER_DELAY); mouse1release()
                    end)
                end
            else
                task.wait(0.25)
            end
            task.wait()
        end
    end)
    lp.CharacterAdded:Connect(function(character)
        task.wait(0.5)
        if SETTINGS.ENABLE_FLY then ctx.stopFly(); ctx.startFly() end
    end)
    UserInputService.JumpRequest:Connect(function()
        if SETTINGS.ENABLE_INFJUMP and lp.Character and not SETTINGS.ENABLE_FLY then
            local hum = lp.Character:FindFirstChildOfClass("Humanoid")
            if hum and hum:GetState() ~= Enum.HumanoidStateType.Jumping then
                hum:ChangeState(Enum.HumanoidStateType.Jumping)
            end
        end
    end)
end
local function setupFOVCircle(ctx)
    local SETTINGS = ctx.SETTINGS
    local cam = ctx.cam
    local RunService = ctx.RunService
    local circleGui = Instance.new("ScreenGui", game.CoreGui)
    circleGui.Name = "VeytoksProject_FOVCircle"
    circleGui.ResetOnSpawn = false
    circleGui.IgnoreGuiInset = true
    ctx.circleGui = circleGui
    local circle = Instance.new("Frame", circleGui)
    circle.Size = UDim2.new(0, SETTINGS.FOV, 0, SETTINGS.FOV)
    circle.AnchorPoint = Vector2.new(0.5, 0.5)
    circle.BackgroundTransparency = 1
    circle.Visible = false
    local circleCorner = Instance.new("UICorner", circle)
    circleCorner.CornerRadius = UDim.new(1, 0)
    local circleStroke = Instance.new("UIStroke", circle)
    circleStroke.Thickness = 2
    circleStroke.Color = Color3.fromRGB(160, 80, 255)
    local FOVCircleColor = Color3.fromRGB(160, 80, 255)
    ctx.FOVCircleColor = FOVCircleColor
    local function centerCircle()
        if not circle then return end
        circle.Position = UDim2.new(0.5, 0, 0.5, 0)
    end
    ctx.updateCircleSize = function()
        if circle then circle.Size = UDim2.new(0, SETTINGS.FOV, 0, SETTINGS.FOV) end
    end
    ctx.updateCircleColor = function()
        if circle and circleStroke then circleStroke.Color = ctx.FOVCircleColor end
    end
    ctx.updateCircleVisibility = function()
        if circle then circle.Visible = SETTINGS.ENABLE_FOV_CIRCLE end
    end
    centerCircle()
    cam:GetPropertyChangedSignal("ViewportSize"):Connect(centerCircle)
end
local function setupCleanupAll(ctx)
    ctx.cleanupAll = function()
        ctx.stopFollow()
        ctx.stopFly()
        ctx.stopNoclip()
        ctx.stopDarkTexture()
        ctx.stopStretchRes()
        ctx.stopFPSBoost()
        stopTextureColorChanger()
        ctx.StopSkeletonESP()
        ctx.StopTracers()
        ctx.StopHealthWeaponESP()
        ctx.stopAimbot()
        ctx.StopXRayPersistant()
        stopNoRecoil()
        StopRapidFire()
        if __p6q7r8.__s9t0u1 then __p6q7r8.__s9t0u1:Shutdown() end
        StopAntiAim()
        StopSpoof()
        if ctx.circleGui then ctx.circleGui:Destroy() end
    end
end
local function loadMainScript()
    -- allow re-exec if previous run crashed mid-load
    if GEnv().SIAH_LUA_LOADED == true and GEnv().SIAH_LUA_UI then
        return
    end
    GEnv().SIAH_LUA_LOADED = true
    local repo = "https://raw.githubusercontent.com/mstudio45/LinoriaLib/main/"
    local EMBEDDED_LIB = {
        ["Library.lua"] = [==[local cloneref = (cloneref or clonereference or function(instance: any)
	return instance
end)
local InputService: UserInputService = cloneref(game:GetService("UserInputService"))
local TextService: TextService = cloneref(game:GetService("TextService"))
local CoreGui: CoreGui = cloneref(game:GetService("CoreGui"))
local Teams: Teams = cloneref(game:GetService("Teams"))
local Players: Players = cloneref(game:GetService("Players"))
local RunService: RunService = cloneref(game:GetService("RunService"))
local TweenService: TweenService = cloneref(game:GetService("TweenService"))
local LocalPlayer = Players.LocalPlayer or Players.PlayerAdded:Wait()
local Mouse = cloneref(LocalPlayer:GetMouse())
local DrawingLib = { drawing_replaced = true, new = function(...) error("Drawing is not supported.") end }
local IsBadDrawingLib = false
if typeof(getgenv) == "function" and typeof(getgenv().Drawing) == "table" then
    DrawingLib = getgenv().Drawing
end
local setclipboard = setclipboard or nil
local getgenv = getgenv or function()
	return shared
end
local ProtectGui = protectgui or (syn and syn.protect_gui) or function() end
local GetHUI = gethui or function()
	return CoreGui
end
local assert = function(condition, errorMessage)
	if not condition then
		error(if errorMessage then errorMessage else "assert failed", 3)
	end
end
local function SafeParentUI(Instance: Instance, Parent: Instance | () -> Instance)
	local success, _error = pcall(function()
		if not Parent then
			Parent = CoreGui
		end
		local DestinationParent
		if typeof(Parent) == "function" then
			DestinationParent = Parent()
		else
			DestinationParent = Parent
		end
		Instance.Parent = DestinationParent
	end)
	if not (success and Instance.Parent) then
		Instance.Parent = LocalPlayer:WaitForChild("PlayerGui", math.huge)
	end
end
local function ParentUI(UI: Instance, SkipHiddenUI: boolean?)
	if SkipHiddenUI then
		SafeParentUI(UI, CoreGui)
		return
	end
	pcall(ProtectGui, UI)
	SafeParentUI(UI, GetHUI)
end
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
ScreenGui.DisplayOrder = 999
ScreenGui.ResetOnSpawn = false
ParentUI(ScreenGui)
local ModalElement = Instance.new("TextButton")
ModalElement.BackgroundTransparency = 1
ModalElement.Modal = false
ModalElement.Size = UDim2.fromScale(0, 0)
ModalElement.AnchorPoint = Vector2.zero
ModalElement.Text = ""
ModalElement.ZIndex = -999
ModalElement.Parent = ScreenGui
local LibraryMainOuterFrame = nil
local Toggles = {}
local Options = {}
local Labels = {}
local Buttons = {}
local Tooltips = {}
local Dialogues = {}
local BaseURL = "https://raw.githubusercontent.com/mstudio45/LinoriaLib/refs/heads/main/"
local CustomImageManager = {}
local CustomImageManagerAssets = {
    Cursor = {
        RobloxId = 9619665977,
        Path = "LinoriaLib/assets/Cursor.png",
        URL = BaseURL .. "assets/Cursor.png",
        Id = nil,
    },
    DropdownArrow = {
        RobloxId = 6282522798,
        Path = "LinoriaLib/assets/DropdownArrow.png",
        URL = BaseURL .. "assets/DropdownArrow.png",
        Id = nil,
    },
    Checker = {
        RobloxId = 12977615774,
        Path = "LinoriaLib/assets/Checker.png",
        URL = BaseURL .. "assets/Checker.png",
        Id = nil,
    },
    CheckerLong = {
        RobloxId = 12978095818,
        Path = "LinoriaLib/assets/CheckerLong.png",
        URL = BaseURL .. "assets/CheckerLong.png",
        Id = nil,
    },
    SaturationMap = {
        RobloxId = 4155801252,
        Path = "LinoriaLib/assets/SaturationMap.png",
        URL = BaseURL .. "assets/SaturationMap.png",
        Id = nil,
    }
}
do
    local function RecursiveCreatePath(Path: string, IsFile: boolean?)
        if not isfolder or not makefolder then
            return
        end
        local Segments = Path:split("/")
        local TraversedPath = ""
        if IsFile then
            table.remove(Segments, #Segments)
        end
        for _, Segment in ipairs(Segments) do
            if not isfolder(TraversedPath .. Segment) then
                makefolder(TraversedPath .. Segment)
            end
            TraversedPath = TraversedPath .. Segment .. "/"
        end
        return TraversedPath
    end
    function CustomImageManager.AddAsset(AssetName: string, RobloxAssetId: number, URL: string, ForceRedownload: boolean?)
        if CustomImageManagerAssets[AssetName] ~= nil then
            error(string.format("Asset %q already exists", AssetName))
        end
        assert(typeof(RobloxAssetId) == "number", "RobloxAssetId must be a number")
        CustomImageManagerAssets[AssetName] = {
            RobloxId = RobloxAssetId,
            Path = string.format("Obsidian/custom_assets/%s", AssetName),
            URL = URL,
            Id = nil,
        }
        CustomImageManager.DownloadAsset(AssetName, ForceRedownload)
    end
    function CustomImageManager.GetAsset(AssetName: string)
        if not CustomImageManagerAssets[AssetName] then
            return nil
        end
        local AssetData = CustomImageManagerAssets[AssetName]
        if AssetData.Id then
            return AssetData.Id
        end
        local AssetID = string.format("rbxassetid://%s", AssetData.RobloxId)
        if getcustomasset then
            local Success, NewID = pcall(getcustomasset, AssetData.Path)
            if Success and NewID then
                AssetID = NewID
            end
        end
        AssetData.Id = AssetID
        return AssetID
    end
    function CustomImageManager.DownloadAsset(AssetName: string, ForceRedownload: boolean?)
        if not getcustomasset or not writefile or not isfile then
            return false, "missing functions"
        end
        local AssetData = CustomImageManagerAssets[AssetName]
        RecursiveCreatePath(AssetData.Path, true)
        if ForceRedownload ~= true and isfile(AssetData.Path) then
            return true, nil
        end
        local success, errorMessage = pcall(function()
            writefile(AssetData.Path, game:HttpGet(AssetData.URL))
        end)
        return success, errorMessage
    end
    for AssetName, _ in CustomImageManagerAssets do
        CustomImageManager.DownloadAsset(AssetName)
    end
end
local DPIScale = 1;
local Library = {
    Registry = {};
    RegistryMap = {};
    HudRegistry = {};
    FontColor = Color3.fromRGB(255, 255, 255);
    MainColor = Color3.fromRGB(28, 28, 28);
    BackgroundColor = Color3.fromRGB(20, 20, 20);
    AccentColor = Color3.fromRGB(0, 85, 255);
    DisabledAccentColor = Color3.fromRGB(142, 142, 142);
    OutlineColor = Color3.fromRGB(50, 50, 50);
    DisabledOutlineColor = Color3.fromRGB(70, 70, 70);
    DisabledTextColor = Color3.fromRGB(142, 142, 142);
    RiskColor = Color3.fromRGB(255, 50, 50);
    Black = Color3.new(0, 0, 0);
    Font = Enum.Font.Code,
    OpenedFrames = {};
    DependencyBoxes = {};
    DependencyGroupboxes = {};
    UnloadSignals = {};
    Signals = {};
    ActiveTab = nil;
    TotalTabs = 0;
    ScreenGui = ScreenGui;
    KeybindFrame = nil;
    KeybindContainer = nil;
    Window = { Holder = nil; Tabs = {}; };
    VideoLink = "";
    Toggled = false;
    ToggleKeybind = nil;
    IsMobile = false;
    DevicePlatform = Enum.Platform.None;
    CanDrag = true;
    CantDragForced = false;
    Unloaded = false;
    Notify = nil;
    NotifySide = "Left";
    ShowCustomCursor = true;
    ShowToggleFrameInKeybinds = true;
    NotifyOnError = false;
    SaveManager = nil;
    ThemeManager = nil;
    Toggles = Toggles;
    Options = Options;
    Labels = Labels;
    Buttons = Buttons;
    Dialogues = Dialogues;
    ActiveDialog = nil;
    ImageManager = CustomImageManager;
    ShowCursorBinding = string.sub(tostring({}), 10);
}
if RunService:IsStudio() then
   Library.IsMobile = InputService.TouchEnabled and not InputService.MouseEnabled
else
    pcall(function() Library.DevicePlatform = InputService:GetPlatform() end)
    Library.IsMobile = (Library.DevicePlatform == Enum.Platform.Android or Library.DevicePlatform == Enum.Platform.IOS)
end
Library.MinSize = if Library.IsMobile then Vector2.new(550, 200) else Vector2.new(550, 300)
local function ApplyDPIScale(Position)
    return UDim2.new(Position.X.Scale, Position.X.Offset * DPIScale, Position.Y.Scale, Position.Y.Offset * DPIScale)
end
local function ApplyTextScale(TextSize)
    return TextSize * DPIScale
end
local function GetTableSize(t)
    local n = 0
    for _, _ in pairs(t) do
        n = n + 1
    end
    return n
end
local function GetPlayers(ExcludeLocalPlayer, ReturnInstances)
    local PlayerList = Players:GetPlayers()
    if ExcludeLocalPlayer then
        local Idx = table.find(PlayerList, LocalPlayer)
        if Idx then
            table.remove(PlayerList, Idx)
        end
    end
    table.sort(PlayerList, function(Player1, Player2)
        return Player1.Name:lower() < Player2.Name:lower()
    end)
    if ReturnInstances == true then
        return PlayerList
    end
    local FixedPlayerList = {}
    for _, player in next, PlayerList do
        FixedPlayerList[#FixedPlayerList + 1] = player.Name
    end
    return FixedPlayerList
end
local function GetTeams(ReturnInstances)
    local TeamList = Teams:GetTeams()
    table.sort(TeamList, function(Team1, Team2)
        return Team1.Name:lower() < Team2.Name:lower()
    end)
    if ReturnInstances == true then
        return TeamList
    end
    local FixedTeamList = {}
    for _, team in next, TeamList do
        FixedTeamList[#FixedTeamList + 1] = team.Name
    end
    return FixedTeamList
end
local function Trim(Text: string)
    return Text:match("^%s*(.-)%s*$")
end
type Icon = {
    Url: string,
    Id: number,
    IconName: string,
    ImageRectOffset: Vector2,
    ImageRectSize: Vector2,
}
type IconModule = {
    Icons: { string },
    GetAsset: (Name: string) -> Icon?,
}
local FetchIcons, Icons = false, nil
function IsValidCustomIcon(Icon: string)
    return typeof(Icon) == "string"
        and (Icon:match("rbxasset") or Icon:match("roblox%.com/asset/%?id=") or Icon:match("rbxthumb://type="))
end
function Library:GetIcon(IconName: string)
    if not FetchIcons or not Icons then
        return
    end
    local Success, Icon = pcall(Icons.GetAsset, IconName)
    if not Success then
        return
    end
    return Icon
end
function Library:GetCustomIcon(IconName: string)
    if not IsValidCustomIcon(IconName) then
        return Library:GetIcon(IconName)
    else
        return {
            Url = IconName,
            ImageRectOffset = Vector2.zero,
            ImageRectSize = Vector2.zero,
            Custom = true,
        }
    end
end
function Library:SetIconModule(module: IconModule)
    FetchIcons = true
    Icons = module
end
function Library:GetBetterColor(Color: Color3, Add: number): Color3
    Add = Add * 2
    return Color3.fromRGB(
        math.clamp(Color.R * 255 + Add, 0, 255),
        math.clamp(Color.G * 255 + Add, 0, 255),
        math.clamp(Color.B * 255 + Add, 0, 255)
    )
end
function Library:Validate(Table: { [string]: any }, Template: { [string]: any }): { [string]: any }
    if typeof(Table) ~= "table" then
        return Template
    end
    for k, v in pairs(Template) do
        if typeof(k) == "number" then
            continue
        end
        if typeof(v) == "table" then
            Table[k] = Library:Validate(Table[k], v)
        elseif Table[k] == nil then
            Table[k] = v
        end
    end
    return Table
end
function Library:SetDPIScale(value: number)
    assert(type(value) == "number", "Expected type number for DPI scale but got " .. typeof(value))
    DPIScale = value / 100
    Library.MinSize = (if Library.IsMobile then Vector2.new(550, 200) else Vector2.new(550, 300)) * DPIScale
end
function Library:SafeCallback(Func, ...)
    if not (Func and typeof(Func) == "function") then
        return
    end
    local Result = table.pack(xpcall(Func, function(Error)
        task.defer(error, debug.traceback(Error, 2))
        if Library.NotifyOnError then
            Library:Notify(Error)
        end
        return Error
    end, ...))
    if not Result[1] then
        return nil
    end
    return table.unpack(Result, 2, Result.n)
end
function Library:AttemptSave()
    if (not Library.SaveManager) then return end
    Library.SaveManager:Save()
end
function Library:Create(Class, Properties)
    local _Instance = Class
    if typeof(Class) == "string" then
        _Instance = Instance.new(Class)
    end
    for Property, Value in next, Properties do
        if (Property == "Size" or Property == "Position") then
            Value = ApplyDPIScale(Value)
        elseif Property == "TextSize" then
            Value = ApplyTextScale(Value)
        end
        local success, err = pcall(function()
            _Instance[Property] = Value
        end)
        if (not success) then
            warn(err)
        end
    end
    return _Instance
end
function Library:ApplyTextStroke(Inst)
    Inst.TextStrokeTransparency = 1
    return Library:Create("UIStroke", {
        Color = Color3.new(0, 0, 0);
        Thickness = 1;
        LineJoinMode = Enum.LineJoinMode.Miter;
        Parent = Inst;
    })
end
function Library:CreateLabel(Properties, IsHud)
    local _Instance = Library:Create("TextLabel", {
        BackgroundTransparency = 1;
        Font = Library.Font;
        TextColor3 = Library.FontColor;
        TextSize = 16;
        TextStrokeTransparency = 0;
    })
    Library:ApplyTextStroke(_Instance)
    Library:AddToRegistry(_Instance, {
        TextColor3 = "FontColor";
    }, IsHud)
    return Library:Create(_Instance, Properties)
end
function Library:MakeDraggable(Instance, Cutoff, IsMainWindow)
    Instance.Active = true
    if Library.IsMobile == false then
        Instance.InputBegan:Connect(function(Input)
            if Input.UserInputType == Enum.UserInputType.MouseButton1 then
                if IsMainWindow == true and Library.CantDragForced == true then
                    return
                end
                local ObjPos = Vector2.new(
                    Mouse.X - Instance.AbsolutePosition.X,
                    Mouse.Y - Instance.AbsolutePosition.Y
                )
                if ObjPos.Y > (Cutoff or 40) then
                    return
                end
                while InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) do
                    Instance.Position = UDim2.new(
                        0,
                        Mouse.X - ObjPos.X + (Instance.Size.X.Offset * Instance.AnchorPoint.X),
                        0,
                        Mouse.Y - ObjPos.Y + (Instance.Size.Y.Offset * Instance.AnchorPoint.Y)
                    )
                    RunService.RenderStepped:Wait()
                end
            end
        end)
    else
        local Dragging, DraggingInput, DraggingStart, StartPosition
        InputService.TouchStarted:Connect(function(Input)
            if IsMainWindow == true and Library.CantDragForced == true then
                Dragging = false
                return
            end
            if not Dragging and Library:MouseIsOverFrame(Instance, Input) and (IsMainWindow == true and (Library.CanDrag == true and Library.Window.Holder.Visible == true) or true) then
                DraggingInput = Input
                DraggingStart = Input.Position
                StartPosition = Instance.Position
                local OffsetPos = Input.Position - DraggingStart
                if OffsetPos.Y > (Cutoff or 40) then
                    Dragging = false
                    return
                end
                Dragging = true
            end
        end)
        InputService.TouchMoved:Connect(function(Input)
            if IsMainWindow == true and Library.CantDragForced == true then
                Dragging = false
                return
            end
            if Input == DraggingInput and Dragging and (IsMainWindow == true and (Library.CanDrag == true and Library.Window.Holder.Visible == true) or true) then
                local OffsetPos = Input.Position - DraggingStart
                Instance.Position = UDim2.new(
                    StartPosition.X.Scale,
                    StartPosition.X.Offset + OffsetPos.X,
                    StartPosition.Y.Scale,
                    StartPosition.Y.Offset + OffsetPos.Y
                )
            end
        end)
        InputService.TouchEnded:Connect(function(Input)
            if Input == DraggingInput then
                Dragging = false
            end
        end)
    end
end
function Library:MakeDraggableUsingParent(Instance, Parent, Cutoff, IsMainWindow)
    Instance.Active = true
    if Library.IsMobile == false then
        Instance.InputBegan:Connect(function(Input)
            if Input.UserInputType == Enum.UserInputType.MouseButton1 then
                if IsMainWindow == true and Library.CantDragForced == true then
                    return
                end
                local ObjPos = Vector2.new(
                    Mouse.X - Parent.AbsolutePosition.X,
                    Mouse.Y - Parent.AbsolutePosition.Y
                )
                if ObjPos.Y > (Cutoff or 40) then
                    return
                end
                while InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) do
                    Parent.Position = UDim2.new(
                        0,
                        Mouse.X - ObjPos.X + (Parent.Size.X.Offset * Parent.AnchorPoint.X),
                        0,
                        Mouse.Y - ObjPos.Y + (Parent.Size.Y.Offset * Parent.AnchorPoint.Y)
                    )
                    RunService.RenderStepped:Wait()
                end
            end
        end)
    else
        Library:MakeDraggable(Parent, Cutoff, IsMainWindow)
    end
end
function Library:MakeResizable(Instance, MinSize)
    if Library.IsMobile then
        return
    end
    Instance.Active = true
    local ResizerImage_Size = 25 * DPIScale
    local ResizerImage_HoverTransparency = 0.5
    local Resizer = Library:Create("Frame", {
        SizeConstraint = Enum.SizeConstraint.RelativeXX;
        BackgroundColor3 = Color3.new(0, 0, 0);
        BackgroundTransparency = 1;
        BorderSizePixel = 0;
        Size = UDim2.new(0, 30, 0, 30);
        Position = UDim2.new(1, -30, 1, -30);
        Visible = true;
        ClipsDescendants = true;
        ZIndex = 1;
        Parent = Instance;
    })
    local ResizerImage = Library:Create("ImageButton", {
        BackgroundColor3 = Library.AccentColor;
        BackgroundTransparency = 1;
        BorderSizePixel = 0;
        Size = UDim2.new(2, 0, 2, 0);
        Position = UDim2.new(1, -30, 1, -30);
        ZIndex = 2;
        Parent = Resizer;
    })
    local ResizerImageUICorner = Library:Create("UICorner", {
        CornerRadius = UDim.new(0.5, 0);
        Parent = ResizerImage;
    })
    Library:AddToRegistry(ResizerImage, { BackgroundColor3 = "AccentColor"; })
    Resizer.Size = UDim2.fromOffset(ResizerImage_Size, ResizerImage_Size)
    Resizer.Position = UDim2.new(1, -ResizerImage_Size, 1, -ResizerImage_Size)
    MinSize = MinSize or Library.MinSize
    local OffsetPos
    Resizer.Parent = Instance
    local function FinishResize(Transparency)
        ResizerImage.Position = UDim2.new()
        ResizerImage.Size = UDim2.new(2, 0, 2, 0)
        ResizerImage.Parent = Resizer
        ResizerImage.BackgroundTransparency = Transparency
        ResizerImageUICorner.Parent = ResizerImage
        OffsetPos = nil
    end
    ResizerImage.MouseButton1Down:Connect(function()
        if not OffsetPos then
            OffsetPos = Vector2.new(Mouse.X - (Instance.AbsolutePosition.X + Instance.AbsoluteSize.X), Mouse.Y - (Instance.AbsolutePosition.Y + Instance.AbsoluteSize.Y))
            ResizerImage.BackgroundTransparency = 1
            ResizerImage.Size = UDim2.fromOffset(Library.ScreenGui.AbsoluteSize.X, Library.ScreenGui.AbsoluteSize.Y)
            ResizerImage.Position = UDim2.new()
            ResizerImageUICorner.Parent = nil
            ResizerImage.Parent = Library.ScreenGui
        end
    end)
    ResizerImage.MouseMoved:Connect(function()
        if OffsetPos then
            local MousePos = Vector2.new(Mouse.X - OffsetPos.X, Mouse.Y - OffsetPos.Y)
            local FinalSize = Vector2.new(math.clamp(MousePos.X - Instance.AbsolutePosition.X, MinSize.X, math.huge), math.clamp(MousePos.Y - Instance.AbsolutePosition.Y, MinSize.Y, math.huge))
            Instance.Size = UDim2.fromOffset(FinalSize.X, FinalSize.Y)
        end
    end)
    ResizerImage.MouseEnter:Connect(function()
        FinishResize(ResizerImage_HoverTransparency)
    end)
    ResizerImage.MouseLeave:Connect(function()
        FinishResize(1)
    end)
    ResizerImage.MouseButton1Up:Connect(function()
        FinishResize(ResizerImage_HoverTransparency)
    end)
end
function Library:AddToolTip(InfoStr, DisabledInfoStr, HoverInstance)
    InfoStr = typeof(InfoStr) == "string" and InfoStr or nil
    DisabledInfoStr = typeof(DisabledInfoStr) == "string" and DisabledInfoStr or nil
    local Tooltip = Library:Create("Frame", {
        BackgroundColor3 = Library.MainColor;
        BorderColor3 = Library.OutlineColor;
        ZIndex = 100;
        Parent = Library.ScreenGui;
        Visible = false;
    })
    local Label = Library:CreateLabel({
        Position = UDim2.fromOffset(3, 1);
        TextSize = 14;
        Text = InfoStr;
        TextColor3 = Library.FontColor;
        TextXAlignment = Enum.TextXAlignment.Left;
        ZIndex = Tooltip.ZIndex + 1;
        Parent = Tooltip;
    })
    Library:AddToRegistry(Tooltip, {
        BackgroundColor3 = "MainColor";
        BorderColor3 = "OutlineColor";
    })
    Library:AddToRegistry(Label, {
        TextColor3 = "FontColor",
    })
    local TooltipTable = {
        Tooltip = Tooltip;
        Disabled = false;
        Signals = {};
    }
    local IsHovering = false
    local function UpdateText(Text)
        if Text == nil then return end
        local X, Y = Library:GetTextBounds(Text, Library.Font, 14 * DPIScale)
        Label.Text = Text
        Tooltip.Size = UDim2.fromOffset(X + 5, Y + 4)
        Label.Size = UDim2.fromOffset(X, Y)
    end
    local function GiveSignal(Connection: RBXScriptConnection | RBXScriptSignal)
        local ConnectionType = typeof(Connection)
        if Connection and (ConnectionType == "RBXScriptConnection" or ConnectionType == "RBXScriptSignal") then
            table.insert(TooltipTable.Signals, Connection)
        end
        return Connection
    end
    UpdateText(InfoStr)
    GiveSignal(HoverInstance.MouseEnter:Connect(function()
        if Library:MouseIsOverOpenedFrame() then
            Tooltip.Visible = false
            return
        end
        if not TooltipTable.Disabled then
            if InfoStr == nil or InfoStr == "" then
                Tooltip.Visible = false
                return
            end
            if Label.Text ~= InfoStr then
                UpdateText(InfoStr)
            end
        else
            if DisabledInfoStr == nil or DisabledInfoStr == "" then
                Tooltip.Visible = false
                return
            end
            if Label.Text ~= DisabledInfoStr then
                UpdateText(DisabledInfoStr)
            end
        end
        IsHovering = true
        Tooltip.Position = UDim2.fromOffset(Mouse.X + 15, Mouse.Y + 12)
        Tooltip.Visible = true
        while IsHovering do
            if TooltipTable.Disabled == true and DisabledInfoStr == nil then break end
            RunService.Heartbeat:Wait()
            Tooltip.Position = UDim2.fromOffset(Mouse.X + 15, Mouse.Y + 12)
        end
        IsHovering = false
        Tooltip.Visible = false
    end))
    GiveSignal(HoverInstance.MouseLeave:Connect(function()
        IsHovering = false
        Tooltip.Visible = false
    end))
    if LibraryMainOuterFrame then
        GiveSignal(LibraryMainOuterFrame:GetPropertyChangedSignal("Visible"):Connect(function()
            if LibraryMainOuterFrame.Visible == false then
                IsHovering = false
                Tooltip.Visible = false
            end
        end))
    end
    function TooltipTable:Destroy()
        for Idx = #TooltipTable.Signals, 1, -1 do
            local Connection = table.remove(TooltipTable.Signals, Idx)
            if Connection and Connection.Connected then
                Connection:Disconnect()
            end
        end
        Tooltip:Destroy()
    end
    table.insert(Tooltips, TooltipTable)
    return TooltipTable
end
function Library:MouseIsOverFrame(Frame, Input)
    local Pos = Mouse
    if Library.IsMobile and Input then
        Pos = Input.Position
    end
    local AbsPos, AbsSize = Frame.AbsolutePosition, Frame.AbsoluteSize
    if Pos.X >= AbsPos.X and Pos.X <= AbsPos.X + AbsSize.X
        and Pos.Y >= AbsPos.Y and Pos.Y <= AbsPos.Y + AbsSize.Y then
        return true
    end
    return false
end
function Library:IsFrameInsideDialog(Frame)
    if not Library.ActiveDialog then return false end
    local Pos = Frame.AbsolutePosition
    local AbsPos, AbsSize = Library.ActiveDialog.Container.AbsolutePosition, Library.ActiveDialog.Container.AbsoluteSize
    if Pos.X >= AbsPos.X and Pos.X <= AbsPos.X + AbsSize.X
        and Pos.Y >= AbsPos.Y and Pos.Y <= AbsPos.Y + AbsSize.Y then
        return true
    end
    return false
end
function Library:MouseIsOverOpenedFrame(Input)
    if Library.ActiveDialog then
        if Library:MouseIsOverFrame(Library.ActiveDialog.Container, Input) then
            return false
        end
        return true
    end
    for Frame, _ in next, Library.OpenedFrames do
        if Library:MouseIsOverFrame(Frame, Input) then
            return true
        end
    end
    return false
end
function Library:OnHighlight(HighlightInstance, Instance, Properties, PropertiesDefault, condition)
    local function undoHighlight()
        local Reg = Library.RegistryMap[Instance]
        for Property, ColorIdx in next, PropertiesDefault do
            Instance[Property] = Library[ColorIdx] or ColorIdx
            if Reg and Reg.Properties[Property] then
                Reg.Properties[Property] = ColorIdx
            end
        end
    end
    local function doHighlight()
        if condition and not condition() then
            undoHighlight()
            return
        end
        if Library.ActiveDialog and not Library:IsFrameInsideDialog(Instance) then
            undoHighlight()
            return
        end
        local Reg = Library.RegistryMap[Instance]
        for Property, ColorIdx in next, Properties do
            Instance[Property] = Library[ColorIdx] or ColorIdx
            if Reg and Reg.Properties[Property] then
                Reg.Properties[Property] = ColorIdx
            end
        end
    end
    HighlightInstance.MouseEnter:Connect(doHighlight)
    HighlightInstance.MouseMoved:Connect(doHighlight)
    HighlightInstance.MouseLeave:Connect(undoHighlight)
end
function Library:UpdateDependencyBoxes()
    for _, Depbox in next, Library.DependencyBoxes do
        Depbox:Update()
    end
end
function Library:UpdateDependencyGroupboxes()
    for _, Depbox in next, Library.DependencyGroupboxes do
        Depbox:Update()
    end
end
function Library:MapValue(Value, MinA, MaxA, MinB, MaxB)
    return (1 - ((Value - MinA) / (MaxA - MinA))) * MinB + ((Value - MinA) / (MaxA - MinA)) * MaxB
end
function Library:GetTextBounds(Text, Font, Size, Resolution)
    if typeof(Resolution) == "number" then
        Resolution = Vector2.new(Resolution, 10000)
    end
    local Bounds = TextService:GetTextSize(Text:gsub("<%/?[%w:]+[^>]*>", ""), Size, Font, Resolution or Vector2.new(1920, 1080))
    return Bounds.X, Bounds.Y
end
function Library:GetDarkerColor(Color)
    local H, S, V = Color3.toHSV(Color)
    return Color3.fromHSV(H, S, V / 1.5)
end
Library.AccentColorDark = Library:GetDarkerColor(Library.AccentColor)
function Library:AddToRegistry(Instance, Properties, IsHud)
    local Idx = #Library.Registry + 1
    local Data = {
        Instance = Instance;
        Properties = Properties;
        Idx = Idx;
    }
    table.insert(Library.Registry, Data)
    Library.RegistryMap[Instance] = Data
    if IsHud then
        table.insert(Library.HudRegistry, Data)
    end
end
function Library:RemoveFromRegistry(Instance)
    local Data = Library.RegistryMap[Instance]
    if Data then
        for Idx = #Library.Registry, 1, -1 do
            if Library.Registry[Idx] == Data then
                table.remove(Library.Registry, Idx)
            end
        end
        for Idx = #Library.HudRegistry, 1, -1 do
            if Library.HudRegistry[Idx] == Data then
                table.remove(Library.HudRegistry, Idx)
            end
        end
        Library.RegistryMap[Instance] = nil
    end
end
function Library:UpdateColorsUsingRegistry()
    for Idx, Object in next, Library.Registry do
        for Property, ColorIdx in next, Object.Properties do
            if typeof(ColorIdx) == "string" then
                Object.Instance[Property] = Library[ColorIdx]
            elseif typeof(ColorIdx) == "function" then
                Object.Instance[Property] = ColorIdx()
            end
        end
    end
end
function Library:GiveSignal(Connection: RBXScriptConnection | RBXScriptSignal)
    local ConnectionType = typeof(Connection)
    if Connection and (ConnectionType == "RBXScriptConnection" or ConnectionType == "RBXScriptSignal") then
        table.insert(Library.Signals, Connection)
    end
    return Connection
end
function Library:Unload()
    for Idx = #Library.Signals, 1, -1 do
        local Connection = table.remove(Library.Signals, Idx)
        if Connection and Connection.Connected then
            Connection:Disconnect()
        end
    end
    for _, UnloadCallback in Library.UnloadSignals do
        Library:SafeCallback(UnloadCallback)
    end
    for _, Tooltip in Tooltips do
        Library:SafeCallback(Tooltip.Destroy, Tooltip)
    end
    Library.Unloaded = true
    ScreenGui:Destroy()
    getgenv().Linoria = nil
end
function Library:OnUnload(Callback)
    table.insert(Library.UnloadSignals, Callback)
end
Library:GiveSignal(ScreenGui.DescendantRemoving:Connect(function(Instance)
    if Library.Unloaded then
        return
    end
    if Library.RegistryMap[Instance] then
        Library:RemoveFromRegistry(Instance)
    end
end))
local Templates = {
    Window = {
        Title = "No Title",
        AutoShow = false,
        Position = UDim2.fromOffset(175, 50),
        Size = UDim2.fromOffset(0, 0),
        AnchorPoint = Vector2.zero,
        TabPadding = 1,
        MenuFadeTime = 0.2,
        NotifySide = "Left",
        ShowCustomCursor = true,
        UnlockMouseWhileOpen = true,
        Center = false
    },
    Video = {
        Video = "",
        Looped = false,
        Playing = false,
        Volume = 1,
        Height = 200,
        Visible = true,
    },
    UIPassthrough = {
        Instance = nil,
        Height = 24,
        Visible = true,
    }
}
local BaseAddons = {}
do
    local BaseAddonsFuncs = {}
        function BaseAddonsFuncs:AddKeyPicker(Idx, Info)
        local ParentObj = self
        local ToggleLabel = self.TextLabel
        assert(Info.Default, string.format("AddKeyPicker (IDX: %s): Missing default value.", tostring(Idx)))
        local KeyPicker = {
            Value = nil;
            Modifiers = {};
            DisplayValue = nil;
            Toggled = false;
            Mode = Info.Mode or "Toggle";
            Type = "KeyPicker";
            Callback = Info.Callback or function(Value) end;
            ChangedCallback = Info.ChangedCallback or function(New) end;
            SyncToggleState = Info.SyncToggleState or false;
        }
        if KeyPicker.Mode == "Press" then
            assert(ParentObj.Type == "Label", "KeyPicker with the mode \"Press\" can be only applied on Labels.")
            KeyPicker.SyncToggleState = false
            Info.Modes = { "Press" }
            Info.Mode = "Press"
        end
        if KeyPicker.SyncToggleState then
            Info.Modes = { "Toggle", "Hold" }
            if not table.find(Info.Modes, Info.Mode) then
                Info.Mode = "Toggle"
            end
        end
        local Picking = false
        local SpecialKeys = {
            ["MB1"] = Enum.UserInputType.MouseButton1,
            ["MB2"] = Enum.UserInputType.MouseButton2,
            ["MB3"] = Enum.UserInputType.MouseButton3
        }
        local SpecialKeysInput = {
            [Enum.UserInputType.MouseButton1] = "MB1",
            [Enum.UserInputType.MouseButton2] = "MB2",
            [Enum.UserInputType.MouseButton3] = "MB3"
        }
        local Modifiers = {
            ["LAlt"] = Enum.KeyCode.LeftAlt,
            ["RAlt"] = Enum.KeyCode.RightAlt,
            ["LCtrl"] = Enum.KeyCode.LeftControl,
            ["RCtrl"] = Enum.KeyCode.RightControl,
            ["LShift"] = Enum.KeyCode.LeftShift,
            ["RShift"] = Enum.KeyCode.RightShift,
            ["Tab"] = Enum.KeyCode.Tab,
            ["CapsLock"] = Enum.KeyCode.CapsLock
        }
        local ModifiersInput = {
            [Enum.KeyCode.LeftAlt] = "LAlt",
            [Enum.KeyCode.RightAlt] = "RAlt",
            [Enum.KeyCode.LeftControl] = "LCtrl",
            [Enum.KeyCode.RightControl] = "RCtrl",
            [Enum.KeyCode.LeftShift] = "LShift",
            [Enum.KeyCode.RightShift] = "RShift",
            [Enum.KeyCode.Tab] = "Tab",
            [Enum.KeyCode.CapsLock] = "CapsLock"
        }
        local IsModifierInput = function(Input)
            return Input.UserInputType == Enum.UserInputType.Keyboard and ModifiersInput[Input.KeyCode] ~= nil
        end
        local GetActiveModifiers = function()
            local ActiveModifiers = {}
            for Name, Input in Modifiers do
                if table.find(ActiveModifiers, Name) then continue end
                if not InputService:IsKeyDown(Input) then continue end
                table.insert(ActiveModifiers, Name)
            end
            return ActiveModifiers
        end
        local AreModifiersHeld = function(Required)
            if not (typeof(Required) == "table" and GetTableSize(Required) > 0) then
                return true
            end
            local ActiveModifiers = GetActiveModifiers()
            local Holding = true
            for _, Name in Required do
                if table.find(ActiveModifiers, Name) then continue end
                Holding = false
                break
            end
            return Holding
        end
        local IsInputDown = function(Input)
            if not Input then
                return false
            end
            if SpecialKeysInput[Input.UserInputType] ~= nil then
                return InputService:IsMouseButtonPressed(Input.UserInputType) and not InputService:GetFocusedTextBox()
            elseif Input.UserInputType == Enum.UserInputType.Keyboard then
                return InputService:IsKeyDown(Input.KeyCode) and not InputService:GetFocusedTextBox()
            else
                return false
            end
        end
        local ConvertToInputModifiers = function(CurrentModifiers)
            local InputModifiers = {}
            for _, name in CurrentModifiers do
                table.insert(InputModifiers, Modifiers[name])
            end
            return InputModifiers
        end
        local VerifyModifiers = function(CurrentModifiers)
            if typeof(CurrentModifiers) ~= "table" then
                return {}
            end
            local ValidModifiers = {}
            for _, name in CurrentModifiers do
                if not Modifiers[name] then continue end
                table.insert(ValidModifiers, name)
            end
            return ValidModifiers
        end
        local PickOuter = Library:Create("Frame", {
            BackgroundColor3 = Color3.new(0, 0, 0);
            BorderColor3 = Color3.new(0, 0, 0);
            Size = UDim2.new(0, 28, 0, 15);
            ZIndex = 6;
            Parent = ToggleLabel;
        })
        local PickInner = Library:Create("Frame", {
            BackgroundColor3 = Library.BackgroundColor;
            BorderColor3 = Library.OutlineColor;
            BorderMode = Enum.BorderMode.Inset;
            Size = UDim2.new(1, 0, 1, 0);
            ZIndex = 7;
            Parent = PickOuter;
        })
        Library:AddToRegistry(PickInner, {
            BackgroundColor3 = "BackgroundColor";
            BorderColor3 = "OutlineColor";
        })
        local DisplayLabel = Library:CreateLabel({
            Size = UDim2.new(1, 0, 1, 0);
            TextSize = 13;
            Text = Info.Default;
            TextWrapped = true;
            ZIndex = 8;
            Parent = PickInner;
        })
        local KeybindsToggle = {}
        do
            local KeybindsToggleContainer = Library:Create("Frame", {
                BackgroundTransparency = 1;
                Size = UDim2.new(1, 0, 0, 18);
                Visible = false;
                ZIndex = 110;
                Parent = Library.KeybindContainer;
            })
            local KeybindsToggleOuter = Library:Create("Frame", {
                BackgroundColor3 = Color3.new(0, 0, 0);
                BorderColor3 = Color3.new(0, 0, 0);
                Size = UDim2.new(0, 13, 0, 13);
                Position = UDim2.new(0, 0, 0, 6);
                Visible = true;
                ZIndex = 110;
                Parent = KeybindsToggleContainer;
            })
            Library:AddToRegistry(KeybindsToggleOuter, {
                BorderColor3 = "Black";
            })
            local KeybindsToggleInner = Library:Create("Frame", {
                BackgroundColor3 = Library.MainColor;
                BorderColor3 = Library.OutlineColor;
                BorderMode = Enum.BorderMode.Inset;
                Size = UDim2.new(1, 0, 1, 0);
                ZIndex = 111;
                Parent = KeybindsToggleOuter;
            })
            Library:AddToRegistry(KeybindsToggleInner, {
                BackgroundColor3 = "MainColor";
                BorderColor3 = "OutlineColor";
            })
            local KeybindsToggleLabel = Library:CreateLabel({
                BackgroundTransparency = 1;
                Size = UDim2.new(0, 216, 1, 0);
                Position = UDim2.new(1, 6, 0, -1);
                TextSize = 14;
                Text = "";
                TextXAlignment = Enum.TextXAlignment.Left;
                ZIndex = 111;
                Parent = KeybindsToggleInner;
            })
            Library:Create("UIListLayout", {
                Padding = UDim.new(0, 4);
                FillDirection = Enum.FillDirection.Horizontal;
                HorizontalAlignment = Enum.HorizontalAlignment.Right;
                VerticalAlignment = Enum.VerticalAlignment.Center;
                SortOrder = Enum.SortOrder.LayoutOrder;
                Parent = KeybindsToggleLabel;
            })
            local KeybindsToggleRegion = Library:Create("Frame", {
                BackgroundTransparency = 1;
                Size = UDim2.new(0, 170, 1, 0);
                ZIndex = 113;
                Parent = KeybindsToggleOuter;
            })
            Library:OnHighlight(KeybindsToggleRegion, KeybindsToggleOuter,
                { BorderColor3 = "AccentColor" },
                { BorderColor3 = "Black" },
                function()
                    return true
                end
            )
            function KeybindsToggle:Display(State)
                KeybindsToggleInner.BackgroundColor3 = State and Library.AccentColor or Library.MainColor
                KeybindsToggleInner.BorderColor3 = State and Library.AccentColorDark or Library.OutlineColor
                KeybindsToggleLabel.TextColor3 = State and Library.AccentColor or Library.FontColor
                Library.RegistryMap[KeybindsToggleInner].Properties.BackgroundColor3 = State and "AccentColor" or "MainColor"
                Library.RegistryMap[KeybindsToggleInner].Properties.BorderColor3 = State and "AccentColorDark" or "OutlineColor"
                Library.RegistryMap[KeybindsToggleLabel].Properties.TextColor3 = State and "AccentColor" or "FontColor"
            end
            function KeybindsToggle:SetText(Text)
                KeybindsToggleLabel.Text = Text
            end
            function KeybindsToggle:SetVisibility(bool)
                KeybindsToggleContainer.Visible = bool
            end
            function KeybindsToggle:SetNormal(bool)
                KeybindsToggle.Normal = bool
                KeybindsToggleOuter.BackgroundTransparency = if KeybindsToggle.Normal then 1 else 0
                KeybindsToggleInner.BackgroundTransparency = if KeybindsToggle.Normal then 1 else 0
                KeybindsToggleInner.BorderSizePixel = if KeybindsToggle.Normal then 0 else 1
                KeybindsToggleLabel.Position = if KeybindsToggle.Normal then UDim2.new(1, -13, 0, -1) else UDim2.new(1, 6, 0, -1)
            end
            KeyPicker.DoClick = function(...) end
            Library:GiveSignal(KeybindsToggleRegion.InputBegan:Connect(function(Input)
                if Library.Unloaded then
                    return
                end
                if KeybindsToggle.Normal then return end
                if (Input.UserInputType == Enum.UserInputType.MouseButton1 and not Library:MouseIsOverOpenedFrame()) or Input.UserInputType == Enum.UserInputType.Touch then
                    KeyPicker.Toggled = not KeyPicker.Toggled
                    KeyPicker:DoClick()
                end
            end))
            KeybindsToggle.Loaded = true
        end
        local ModeSelectOuter = Library:Create("Frame", {
            BorderColor3 = Color3.new(0, 0, 0);
            BackgroundTransparency = 1;
            Size = UDim2.new(0, 80, 0, 0);
            Visible = false;
            ZIndex = 14;
            Parent = ScreenGui;
        })
        local function UpdateMenuOuterPos()
            ModeSelectOuter.Position = UDim2.fromOffset(ToggleLabel.AbsolutePosition.X + ToggleLabel.AbsoluteSize.X + 4, ToggleLabel.AbsolutePosition.Y)
        end
        UpdateMenuOuterPos()
        ToggleLabel:GetPropertyChangedSignal("AbsolutePosition"):Connect(UpdateMenuOuterPos)
        local ModeSelectInner = Library:Create("Frame", {
            BackgroundColor3 = Library.BackgroundColor;
            BorderColor3 = Library.OutlineColor;
            BorderMode = Enum.BorderMode.Inset;
            Size = UDim2.new(1, 0, 0, 3);
            ZIndex = 15;
            Parent = ModeSelectOuter;
        })
        Library:AddToRegistry(ModeSelectInner, {
            BackgroundColor3 = "BackgroundColor";
            BorderColor3 = "OutlineColor";
        })
        Library:Create("UIListLayout", {
            FillDirection = Enum.FillDirection.Vertical;
            SortOrder = Enum.SortOrder.LayoutOrder;
            Parent = ModeSelectInner;
        })
        local Modes = Info.Modes or { "Always", "Toggle", "Hold" }
        local ModeButtons = {}
        local UnbindButton = {}
        for Idx, Mode in next, Modes do
            local ModeButton = {}
            local Label = Library:CreateLabel({
                Active = false;
                Size = UDim2.new(1, 0, 0, 15);
                TextSize = 13;
                Text = Mode;
                ZIndex = 16;
                Parent = ModeSelectInner;
            })
            ModeSelectInner.Size = ModeSelectInner.Size + UDim2.new(0, 0, 0, 15)
            ModeSelectOuter.Size = ModeSelectOuter.Size + UDim2.new(0, 0, 0, 18)
            function ModeButton:Select()
                for _, Button in next, ModeButtons do
                    Button:Deselect()
                end
                KeyPicker.Mode = Mode
                Label.TextColor3 = Library.AccentColor
                Library.RegistryMap[Label].Properties.TextColor3 = "AccentColor"
                ModeSelectOuter.Visible = false
            end
            function ModeButton:Deselect()
                KeyPicker.Mode = nil
                Label.TextColor3 = Library.FontColor
                Library.RegistryMap[Label].Properties.TextColor3 = "FontColor"
            end
            Label.InputBegan:Connect(function(Input)
                if Input.UserInputType == Enum.UserInputType.MouseButton1 then
                    ModeButton:Select()
                end
            end)
            if Mode == KeyPicker.Mode then
                ModeButton:Select()
            end
            ModeButtons[Mode] = ModeButton
        end
        do
            local UnbindInner = Library:Create("Frame", {
                BackgroundColor3 = Library.BackgroundColor;
                BorderColor3 = Library.OutlineColor;
                BorderMode = Enum.BorderMode.Inset;
                Position = UDim2.new(0, 0, 0, ModeSelectInner.Size.Y.Offset + 3);
                Size = UDim2.new(1, 0, 0, 18);
                ZIndex = 15;
                Parent = ModeSelectOuter;
            })
            ModeSelectOuter.Size = ModeSelectOuter.Size + UDim2.new(0, 0, 0, 18)
            Library:AddToRegistry(UnbindInner, {
                BackgroundColor3 = "BackgroundColor";
                BorderColor3 = "OutlineColor";
            })
            local UnbindLabel = Library:CreateLabel({
                Active = false;
                Size = UDim2.new(1, 0, 0, 15);
                TextSize = 13;
                Text = "Unbind Key";
                ZIndex = 16;
                Parent = UnbindInner;
            })
            KeyPicker.SetValue = function(...) end
            function UnbindButton:UnbindKey()
                KeyPicker:SetValue({ nil, KeyPicker.Mode, {} })
                ModeSelectOuter.Visible = false
            end
            UnbindLabel.InputBegan:Connect(function(Input)
                if Input.UserInputType == Enum.UserInputType.MouseButton1 then
                    UnbindButton:UnbindKey()
                end
            end)
        end
        function KeyPicker:Display(Text)
            DisplayLabel.Text = Text or KeyPicker.DisplayValue
            PickOuter.Size = UDim2.new(0, 999999, 0, 18)
            RunService.RenderStepped:Wait()
            PickOuter.Size = UDim2.new(0, math.max(28, DisplayLabel.TextBounds.X + 8), 0, 18)
        end
        function KeyPicker:Update()
            if Info.NoUI then
                return
            end
            local State = KeyPicker:GetState()
            local ShowToggle = Library.ShowToggleFrameInKeybinds and KeyPicker.Mode == "Toggle"
            if KeyPicker.SyncToggleState and ParentObj.Value ~= State then
                ParentObj:SetValue(State)
            end
            if KeybindsToggle.Loaded then
                KeybindsToggle:SetNormal(not ShowToggle)
                KeybindsToggle:SetVisibility(true)
                KeybindsToggle:SetText(string.format("[%s] %s (%s)", tostring(KeyPicker.DisplayValue), Info.Text, KeyPicker.Mode))
                KeybindsToggle:Display(State)
            end
            local YSize = 0
            local XSize = 0
            for _, Frame in next, Library.KeybindContainer:GetChildren() do
                if Frame:IsA("Frame") and Frame.Visible then
                    YSize = YSize + 18
                    local Label = Frame:FindFirstChild("TextLabel", true)
                    if not Label then continue end
                    local LabelSize = Label.TextBounds.X + 20
                    if (LabelSize > XSize) then
                        XSize = LabelSize
                    end
                end
            end
            Library.KeybindFrame.Size = UDim2.new(0, math.max(XSize + 10, 220), 0, (YSize + 23 + 6) * DPIScale)
            UpdateMenuOuterPos()
        end
        function KeyPicker:GetState()
            if KeyPicker.Mode == "Always" then
                return true
            elseif KeyPicker.Mode == "Hold" then
                local Key = KeyPicker.Value
                if Key == "None" then
                    return false
                end
                if not AreModifiersHeld(KeyPicker.Modifiers) then
                    return false
                end
                if SpecialKeys[Key] ~= nil then
                    return InputService:IsMouseButtonPressed(SpecialKeys[Key]) and not InputService:GetFocusedTextBox()
                else
                    return InputService:IsKeyDown(Enum.KeyCode[Key]) and not InputService:GetFocusedTextBox()
                end
            else
                return KeyPicker.Toggled
            end
        end
        function KeyPicker:SetValue(Data, SkipCallback)
            local Key, Mode, Modifiers = Data[1], Data[2], Data[3]
            local IsKeyValid, UserInputType = pcall(function()
                if Key == "None" then
                    Key = nil
                    return nil
                end
                if SpecialKeys[Key] == nil then
                    return Enum.KeyCode[Key]
                end
                return SpecialKeys[Key]
            end)
            if Key == nil then
                KeyPicker.Value = "None"
            elseif IsKeyValid then
                KeyPicker.Value = Key
            else
                KeyPicker.Value = "Unknown"
            end
            KeyPicker.Modifiers = VerifyModifiers(if typeof(Modifiers) == "table" then Modifiers else KeyPicker.Modifiers)
            KeyPicker.DisplayValue = if GetTableSize(KeyPicker.Modifiers) > 0 then (table.concat(KeyPicker.Modifiers, " + ") .. " + " .. KeyPicker.Value) else KeyPicker.Value
            DisplayLabel.Text = KeyPicker.DisplayValue
            if Mode ~= nil and ModeButtons[Mode] ~= nil then
                ModeButtons[Mode]:Select()
            end
            KeyPicker:Display()
            KeyPicker:Update()
            if SkipCallback == true then return end
            local NewModifiers = ConvertToInputModifiers(KeyPicker.Modifiers)
            Library:SafeCallback(KeyPicker.ChangedCallback, UserInputType, NewModifiers)
            Library:SafeCallback(KeyPicker.Changed, UserInputType, NewModifiers)
        end
        function KeyPicker:OnClick(Callback)
            KeyPicker.Clicked = Callback
        end
        function KeyPicker:OnChanged(Callback)
            KeyPicker.Changed = Callback
        end
        if ParentObj.Addons then
            table.insert(ParentObj.Addons, KeyPicker)
        end
        function KeyPicker:DoClick()
            if KeyPicker.Mode == "Press" then
                if KeyPicker.Toggled and Info.WaitForCallback == true then
                    return
                end
                KeyPicker.Toggled = true
            end
            Library:SafeCallback(KeyPicker.Callback, KeyPicker.Toggled)
            Library:SafeCallback(KeyPicker.Clicked, KeyPicker.Toggled)
            if KeyPicker.Mode == "Press" then
                KeyPicker.Toggled = false
            end
        end
        function KeyPicker:SetModePickerVisibility(bool)
            ModeSelectOuter.Visible = bool
        end
        function KeyPicker:GetModePickerVisibility()
            return ModeSelectOuter.Visible
        end
        PickOuter.InputBegan:Connect(function(PickerInput)
            if PickerInput.UserInputType == Enum.UserInputType.MouseButton1 and not Library:MouseIsOverOpenedFrame() then
                Picking = true
                KeyPicker:Display("...")
                local Input
                local ActiveModifiers = {}
                local GetInput = function()
                    Input = InputService.InputBegan:Wait()
                    if InputService:GetFocusedTextBox() then
                        return true
                    end
                    return false
                end
                repeat
                    task.wait()
                    KeyPicker:Display("...")
                    if GetInput() then
                        Picking = false
                        KeyPicker:Update()
                        return
                    end
                    if Input.KeyCode == Enum.KeyCode.Escape then
                        break
                    end
                    if IsModifierInput(Input) then
                        local StopLoop = false
                        repeat
                            task.wait()
                            if InputService:IsKeyDown(Input.KeyCode) then
                                task.wait(0.075)
                                if InputService:IsKeyDown(Input.KeyCode) then
                                    if not table.find(ActiveModifiers, ModifiersInput[Input.KeyCode]) then
                                        ActiveModifiers[#ActiveModifiers + 1] = ModifiersInput[Input.KeyCode]
                                        KeyPicker:Display(table.concat(ActiveModifiers, " + ") .. " + ...")
                                    end
                                    if GetInput() then
                                        StopLoop = true
                                        break
                                    end
                                    if Input.KeyCode == Enum.KeyCode.Escape then
                                        break
                                    end
                                    if not IsModifierInput(Input) then
                                        break
                                    end
                                else
                                    if not table.find(ActiveModifiers, ModifiersInput[Input.KeyCode]) then
                                        break
                                    end
                                end
                            end
                        until false
                        if StopLoop then
                            Picking = false
                            KeyPicker:Update()
                            return
                        end
                    end
                    break
                until false
                local Key = "Unknown"
                if SpecialKeysInput[Input.UserInputType] ~= nil then
                    Key = SpecialKeysInput[Input.UserInputType]
                elseif Input.UserInputType == Enum.UserInputType.Keyboard then
                    Key = Input.KeyCode == Enum.KeyCode.Escape and "None" or Input.KeyCode.Name
                end
                ActiveModifiers = if Input.KeyCode == Enum.KeyCode.Escape or Key == "Unknown" then {} else ActiveModifiers
                KeyPicker.Toggled = false
                KeyPicker:SetValue({ Key, KeyPicker.Mode, ActiveModifiers })
                repeat task.wait() until not IsInputDown(Input) or InputService:GetFocusedTextBox()
                Picking = false
            elseif PickerInput.UserInputType == Enum.UserInputType.MouseButton2 and not Library:MouseIsOverOpenedFrame() then
                local visible = KeyPicker:GetModePickerVisibility()
                if visible == false then
                    for _, option in next, Options do
                        if option.Type == "KeyPicker" then
                            option:SetModePickerVisibility(false)
                        end
                    end
                end
                KeyPicker:SetModePickerVisibility(not visible)
            end
        end)
        Library:GiveSignal(InputService.InputBegan:Connect(function(Input)
            if Library.Unloaded then
                return
            end
            if KeyPicker.Value == "Unknown" then return end
            if (not Picking) and (not InputService:GetFocusedTextBox()) then
                local Key = KeyPicker.Value
                local HoldingModifiers = AreModifiersHeld(KeyPicker.Modifiers)
                local HoldingKey = false
                if HoldingModifiers then
                    if Input.UserInputType == Enum.UserInputType.Keyboard then
                        if Input.KeyCode.Name == Key then
                            HoldingKey = true
                        end
                    elseif SpecialKeysInput[Input.UserInputType] == Key then
                        HoldingKey = true
                    end
                end
                if KeyPicker.Mode == "Toggle" then
                    if HoldingKey then
                        KeyPicker.Toggled = not KeyPicker.Toggled
                        KeyPicker:DoClick()
                    end
                elseif KeyPicker.Mode == "Press" then
                    if HoldingKey then
                        KeyPicker:DoClick()
                    end
                end
                KeyPicker:Update()
            end
            if Input.UserInputType == Enum.UserInputType.MouseButton1 then
                local AbsPos, AbsSize = ModeSelectOuter.AbsolutePosition, ModeSelectOuter.AbsoluteSize
                if Mouse.X < AbsPos.X or Mouse.X > AbsPos.X + AbsSize.X
                    or Mouse.Y < (AbsPos.Y - 20 - 1) or Mouse.Y > AbsPos.Y + AbsSize.Y then
                    KeyPicker:SetModePickerVisibility(false)
                end
            end
        end))
        Library:GiveSignal(InputService.InputEnded:Connect(function(Input)
            if Library.Unloaded then
                return
            end
            if (not Picking) then
                KeyPicker:Update()
            end
        end))
        KeyPicker:SetValue({ Info.Default, Info.Mode or "Toggle", Info.DefaultModifiers }, true)
        KeyPicker.DisplayFrame = PickOuter
        KeyPicker.Default = KeyPicker.Value
        KeyPicker.DefaultModifiers = table.clone(KeyPicker.Modifiers or {})
        Options[Idx] = KeyPicker
        return self
    end
    function BaseAddonsFuncs:AddColorPicker(Idx, Info)
        local ParentObj = self
        local ToggleLabel = self.TextLabel
        assert(Info.Default, string.format("AddColorPicker (IDX: %s): Missing default value.", tostring(Idx)))
        local ColorPicker = {
            Value = Info.Default;
            Transparency = Info.Transparency or 0;
            Type = "ColorPicker";
            Title = typeof(Info.Title) == "string" and Info.Title or "Color picker",
            Callback = Info.Callback or function(Color) end;
            Changed = nil,
        }
        local PreviousValues = {
            Value = nil,
            Transparency = nil
        }
        local function RunCallback()
            local NewValue = ColorPicker.Value
            local NewTransparency = ColorPicker.Transparency
            if NewValue == PreviousValues.Value and NewTransparency == PreviousValues.Transparency then
                return
            end
            PreviousValues.Value = ColorPicker.Value
            PreviousValues.Transparency = ColorPicker.Transparency
            Library:SafeCallback(ColorPicker.Callback, ColorPicker.Value, ColorPicker.Transparency)
            Library:SafeCallback(ColorPicker.Changed, ColorPicker.Value, ColorPicker.Transparency)
        end
        function ColorPicker:SetHSVFromRGB(Color)
            local H, S, V = Color:ToHSV()
            ColorPicker.Hue = H
            ColorPicker.Sat = S
            ColorPicker.Vib = V
        end
        ColorPicker:SetHSVFromRGB(ColorPicker.Value)
        local DisplayFrame = Library:Create("Frame", {
            BackgroundColor3 = ColorPicker.Value;
            BorderColor3 = Library:GetDarkerColor(ColorPicker.Value);
            BorderMode = Enum.BorderMode.Inset;
            Size = UDim2.new(0, 28, 0, 15);
            ZIndex = 6;
            Parent = ToggleLabel;
        })
        Library:Create("ImageLabel", {
            BorderSizePixel = 0;
            Size = UDim2.new(0, 27, 0, 13);
            ZIndex = 5;
            Image = CustomImageManager.GetAsset("Checker");
            Visible = not not Info.Transparency;
            Parent = DisplayFrame;
        })
        local PickerFrameOuter = Library:Create("Frame", {
            Name = "Color";
            BackgroundColor3 = Color3.new(1, 1, 1);
            BorderColor3 = Color3.new(0, 0, 0);
            Position = UDim2.fromOffset(DisplayFrame.AbsolutePosition.X, DisplayFrame.AbsolutePosition.Y + 18),
            Size = UDim2.fromOffset(230, Info.Transparency and 271 or 253);
            Visible = false;
            ZIndex = 15;
            Parent = ScreenGui,
        })
        DisplayFrame:GetPropertyChangedSignal("AbsolutePosition"):Connect(function()
            PickerFrameOuter.Position = UDim2.fromOffset(DisplayFrame.AbsolutePosition.X, DisplayFrame.AbsolutePosition.Y + 18)
        end)
        local PickerFrameInner = Library:Create("Frame", {
            BackgroundColor3 = Library.BackgroundColor;
            BorderColor3 = Library.OutlineColor;
            BorderMode = Enum.BorderMode.Inset;
            Size = UDim2.new(1, 0, 1, 0);
            ZIndex = 16;
            Parent = PickerFrameOuter;
        })
        local Highlight = Library:Create("Frame", {
            BackgroundColor3 = Library.AccentColor;
            BorderSizePixel = 0;
            Size = UDim2.new(1, 0, 0, 2);
            ZIndex = 17;
            Parent = PickerFrameInner;
        })
        local SatVibMapOuter = Library:Create("Frame", {
            BorderColor3 = Color3.new(0, 0, 0);
            Position = UDim2.new(0, 4, 0, 25);
            Size = UDim2.new(0, 200, 0, 200);
            ZIndex = 17;
            Parent = PickerFrameInner;
        })
        local SatVibMapInner = Library:Create("Frame", {
            BackgroundColor3 = Library.BackgroundColor;
            BorderColor3 = Library.OutlineColor;
            BorderMode = Enum.BorderMode.Inset;
            Size = UDim2.new(1, 0, 1, 0);
            ZIndex = 18;
            Parent = SatVibMapOuter;
        })
        local SatVibMap = Library:Create("ImageLabel", {
            BorderSizePixel = 0;
            Size = UDim2.new(1, 0, 1, 0);
            ZIndex = 18;
            Image = CustomImageManager.GetAsset("SaturationMap");
            Parent = SatVibMapInner;
        })
        local CursorOuter = Library:Create("ImageLabel", {
            AnchorPoint = Vector2.new(0.5, 0.5);
            Size = UDim2.new(0, 6, 0, 6);
            BackgroundTransparency = 1;
            Image = CustomImageManager.GetAsset("Cursor");
            ImageColor3 = Color3.new(0, 0, 0);
            ZIndex = 19;
            Parent = SatVibMap;
        })
        Library:Create("ImageLabel", {
            Size = UDim2.new(0, CursorOuter.Size.X.Offset - 2, 0, CursorOuter.Size.Y.Offset - 2);
            Position = UDim2.new(0, 1, 0, 1);
            BackgroundTransparency = 1;
            Image = CustomImageManager.GetAsset("Cursor");
            ZIndex = 20;
            Parent = CursorOuter;
        })
        local HueSelectorOuter = Library:Create("Frame", {
            BorderColor3 = Color3.new(0, 0, 0);
            Position = UDim2.new(0, 208, 0, 25);
            Size = UDim2.new(0, 15, 0, 200);
            ZIndex = 17;
            Parent = PickerFrameInner;
        })
        local HueSelectorInner = Library:Create("Frame", {
            BackgroundColor3 = Color3.new(1, 1, 1);
            BorderSizePixel = 0;
            Size = UDim2.new(1, 0, 1, 0);
            ZIndex = 18;
            Parent = HueSelectorOuter;
        })
        local HueCursor = Library:Create("Frame", {
            BackgroundColor3 = Color3.new(1, 1, 1);
            AnchorPoint = Vector2.new(0, 0.5);
            BorderColor3 = Color3.new(0, 0, 0);
            Size = UDim2.new(1, 0, 0, 1);
            ZIndex = 18;
            Parent = HueSelectorInner;
        })
        local HueBoxOuter = Library:Create("Frame", {
            BorderColor3 = Color3.new(0, 0, 0);
            Position = UDim2.fromOffset(4, 228),
            Size = UDim2.new(0.5, -6, 0, 20),
            ZIndex = 18,
            Parent = PickerFrameInner;
        })
        local HueBoxInner = Library:Create("Frame", {
            BackgroundColor3 = Library.MainColor;
            BorderColor3 = Library.OutlineColor;
            BorderMode = Enum.BorderMode.Inset;
            Size = UDim2.new(1, 0, 1, 0);
            ZIndex = 18,
            Parent = HueBoxOuter;
        })
        Library:Create("UIGradient", {
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(212, 212, 212))
            });
            Rotation = 90;
            Parent = HueBoxInner;
        })
        local HueBox = Library:Create("TextBox", {
            BackgroundTransparency = 1;
            Position = UDim2.new(0, 5, 0, 0);
            Size = UDim2.new(1, -5, 1, 0);
            Font = Library.Font;
            PlaceholderColor3 = Color3.fromRGB(190, 190, 190);
            PlaceholderText = "Hex color",
            Text = "#FFFFFF",
            TextColor3 = Library.FontColor;
            TextSize = 14;
            TextStrokeTransparency = 0;
            TextXAlignment = Enum.TextXAlignment.Left;
            ZIndex = 20,
            Parent = HueBoxInner;
        })
        Library:ApplyTextStroke(HueBox)
        local RgbBoxBase = Library:Create(HueBoxOuter:Clone(), {
            Position = UDim2.new(0.5, 2, 0, 228),
            Size = UDim2.new(0.5, -6, 0, 20),
            Parent = PickerFrameInner
        })
        local RgbBox = Library:Create(RgbBoxBase.Frame:FindFirstChild("TextBox"), {
            Text = "255, 255, 255",
            PlaceholderText = "RGB color",
            TextColor3 = Library.FontColor
        })
        local TransparencyBoxOuter, TransparencyBoxInner, TransparencyCursor
        if Info.Transparency then
            TransparencyBoxOuter = Library:Create("Frame", {
                BorderColor3 = Color3.new(0, 0, 0);
                Position = UDim2.fromOffset(4, 251);
                Size = UDim2.new(1, -8, 0, 15);
                ZIndex = 19;
                Parent = PickerFrameInner;
            })
            TransparencyBoxInner = Library:Create("Frame", {
                BackgroundColor3 = ColorPicker.Value;
                BorderColor3 = Library.OutlineColor;
                BorderMode = Enum.BorderMode.Inset;
                Size = UDim2.new(1, 0, 1, 0);
                ZIndex = 19;
                Parent = TransparencyBoxOuter;
            })
            Library:AddToRegistry(TransparencyBoxInner, { BorderColor3 = "OutlineColor" })
            Library:Create("ImageLabel", {
                BackgroundTransparency = 1;
                Size = UDim2.new(1, 0, 1, 0);
                Image = CustomImageManager.GetAsset("CheckerLong");
                ZIndex = 20;
                Parent = TransparencyBoxInner;
            })
            TransparencyCursor = Library:Create("Frame", {
                BackgroundColor3 = Color3.new(1, 1, 1);
                AnchorPoint = Vector2.new(0.5, 0);
                BorderColor3 = Color3.new(0, 0, 0);
                Size = UDim2.new(0, 1, 1, 0);
                ZIndex = 21;
                Parent = TransparencyBoxInner;
            })
        end
        Library:CreateLabel({
            Size = UDim2.new(1, 0, 0, 14);
            Position = UDim2.fromOffset(5, 5);
            TextXAlignment = Enum.TextXAlignment.Left;
            TextSize = 14;
            Text = ColorPicker.Title,
            TextWrapped = false;
            ZIndex = 16;
            Parent = PickerFrameInner;
        })
        local ContextMenu = {}
        do
            ContextMenu.Options = {}
            ContextMenu.Container = Library:Create("Frame", {
                BorderColor3 = Color3.new(),
                ZIndex = 14,
                Visible = false,
                Parent = ScreenGui
            })
            ContextMenu.Inner = Library:Create("Frame", {
                BackgroundColor3 = Library.BackgroundColor;
                BorderColor3 = Library.OutlineColor;
                BorderMode = Enum.BorderMode.Inset;
                Size = UDim2.fromScale(1, 1);
                ZIndex = 15;
                Parent = ContextMenu.Container;
            })
            Library:Create("UIListLayout", {
                Name = "Layout",
                FillDirection = Enum.FillDirection.Vertical;
                SortOrder = Enum.SortOrder.LayoutOrder;
                Parent = ContextMenu.Inner;
            })
            Library:Create("UIPadding", {
                Name = "Padding",
                PaddingLeft = UDim.new(0, 4),
                Parent = ContextMenu.Inner,
            })
            local function updateMenuPosition()
                ContextMenu.Container.Position = UDim2.fromOffset(
                    (DisplayFrame.AbsolutePosition.X + DisplayFrame.AbsoluteSize.X) + 4,
                    DisplayFrame.AbsolutePosition.Y + 1
                )
            end
            local function updateMenuSize()
                local menuWidth = 60
                for i, label in next, ContextMenu.Inner:GetChildren() do
                    if label:IsA("TextLabel") then
                        menuWidth = math.max(menuWidth, label.TextBounds.X)
                    end
                end
                ContextMenu.Container.Size = UDim2.fromOffset(
                    menuWidth + 8,
                    ContextMenu.Inner.Layout.AbsoluteContentSize.Y + 4
                )
            end
            DisplayFrame:GetPropertyChangedSignal("AbsolutePosition"):Connect(updateMenuPosition)
            ContextMenu.Inner.Layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(updateMenuSize)
            task.spawn(updateMenuPosition)
            task.spawn(updateMenuSize)
            Library:AddToRegistry(ContextMenu.Inner, {
                BackgroundColor3 = "BackgroundColor";
                BorderColor3 = "OutlineColor";
            })
            function ContextMenu:Show()
                if Library.IsMobile then
                    Library.CanDrag = false
                end
                self.Container.Visible = true
            end
            function ContextMenu:Hide()
                if Library.IsMobile then
                    Library.CanDrag = true
                end
                self.Container.Visible = false
            end
            function ContextMenu:AddOption(Str, Callback)
                if typeof(Callback) ~= "function" then
                    Callback = function() end
                end
                local Button = Library:CreateLabel({
                    Active = false;
                    Size = UDim2.new(1, 0, 0, 15);
                    TextSize = 13;
                    Text = Str;
                    ZIndex = 16;
                    Parent = self.Inner;
                    TextXAlignment = Enum.TextXAlignment.Left,
                })
                Library:OnHighlight(Button, Button,
                    { TextColor3 = "AccentColor" },
                    { TextColor3 = "FontColor" }
                )
                Button.InputBegan:Connect(function(Input)
                    if Input.UserInputType ~= Enum.UserInputType.MouseButton1 or Input.UserInputType ~= Enum.UserInputType.Touch then
                        return
                    end
                    Callback()
                end)
            end
            ContextMenu:AddOption("Copy color", function()
                Library.ColorClipboard = ColorPicker.Value
                Library:Notify("Copied color!", 2)
            end)
            ColorPicker.SetValueRGB = function(...) end
            ContextMenu:AddOption("Paste color", function()
                if not Library.ColorClipboard then
                    Library:Notify("You have not copied a color!", 2)
                    return
                end
                ColorPicker:SetValueRGB(Library.ColorClipboard)
            end)
            ContextMenu:AddOption("Copy HEX", function()
                pcall(setclipboard, ColorPicker.Value:ToHex())
                Library:Notify("Copied hex code to clipboard!", 2)
            end)
            ContextMenu:AddOption("Copy RGB", function()
                pcall(setclipboard, table.concat({ math.floor(ColorPicker.Value.R * 255), math.floor(ColorPicker.Value.G * 255), math.floor(ColorPicker.Value.B * 255) }, ", "))
                Library:Notify("Copied RGB values to clipboard!", 2)
            end)
        end
        ColorPicker.ContextMenu = ContextMenu
        Library:AddToRegistry(PickerFrameInner, { BackgroundColor3 = "BackgroundColor"; BorderColor3 = "OutlineColor"; })
        Library:AddToRegistry(Highlight, { BackgroundColor3 = "AccentColor"; })
        Library:AddToRegistry(SatVibMapInner, { BackgroundColor3 = "BackgroundColor"; BorderColor3 = "OutlineColor"; })
        Library:AddToRegistry(HueBoxInner, { BackgroundColor3 = "MainColor"; BorderColor3 = "OutlineColor"; })
        Library:AddToRegistry(RgbBoxBase.Frame, { BackgroundColor3 = "MainColor"; BorderColor3 = "OutlineColor"; })
        Library:AddToRegistry(RgbBox, { TextColor3 = "FontColor", })
        Library:AddToRegistry(HueBox, { TextColor3 = "FontColor", })
        local SequenceTable = {}
        for Hue = 0, 1, 0.1 do
            table.insert(SequenceTable, ColorSequenceKeypoint.new(Hue, Color3.fromHSV(Hue, 1, 1)))
        end
        Library:Create("UIGradient", {
            Color = ColorSequence.new(SequenceTable);
            Rotation = 90;
            Parent = HueSelectorInner;
        })
        function ColorPicker:Display()
            ColorPicker.Value = Color3.fromHSV(ColorPicker.Hue, ColorPicker.Sat, ColorPicker.Vib)
            SatVibMap.BackgroundColor3 = Color3.fromHSV(ColorPicker.Hue, 1, 1)
            Library:Create(DisplayFrame, {
                BackgroundColor3 = ColorPicker.Value;
                BackgroundTransparency = ColorPicker.Transparency;
                BorderColor3 = Library:GetDarkerColor(ColorPicker.Value);
            })
            if TransparencyBoxInner then
                TransparencyBoxInner.BackgroundColor3 = ColorPicker.Value
                TransparencyCursor.Position = UDim2.new(1 - ColorPicker.Transparency, 0, 0, 0)
            end
            CursorOuter.Position = UDim2.new(ColorPicker.Sat, 0, 1 - ColorPicker.Vib, 0)
            HueCursor.Position = UDim2.new(0, 0, ColorPicker.Hue, 0)
            HueBox.Text = "#" .. ColorPicker.Value:ToHex()
            RgbBox.Text = table.concat({ math.floor(ColorPicker.Value.R * 255), math.floor(ColorPicker.Value.G * 255), math.floor(ColorPicker.Value.B * 255) }, ", ")
        end
        function ColorPicker:OnChanged(Func)
            ColorPicker.Changed = Func
        end
        if ParentObj.Addons then
            table.insert(ParentObj.Addons, ColorPicker)
        end
        function ColorPicker:Show()
            for Frame, Val in next, Library.OpenedFrames do
                if Frame.Name == "Color" then
                    Frame.Visible = false
                    Library.OpenedFrames[Frame] = nil
                end
            end
            PickerFrameOuter.Visible = true
            Library.OpenedFrames[PickerFrameOuter] = true
        end
        function ColorPicker:Hide()
            PickerFrameOuter.Visible = false
            Library.OpenedFrames[PickerFrameOuter] = nil
        end
        function ColorPicker:SetValue(HSV, Transparency)
            if typeof(HSV) == "Color3" then
                ColorPicker:SetValueRGB(HSV, Transparency)
                return
            end
            local Color = Color3.fromHSV(HSV[1], HSV[2], HSV[3])
            ColorPicker.Transparency = Transparency or 0
            ColorPicker:SetHSVFromRGB(Color)
            ColorPicker:Display()
            RunCallback()
        end
        function ColorPicker:SetValueRGB(Color, Transparency)
            ColorPicker.Transparency = Transparency or 0
            ColorPicker:SetHSVFromRGB(Color)
            ColorPicker:Display()
            RunCallback()
        end
        HueBox.FocusLost:Connect(function(enter)
            if enter then
                local success, result = pcall(Color3.fromHex, HueBox.Text)
                if success and typeof(result) == "Color3" then
                    ColorPicker.Hue, ColorPicker.Sat, ColorPicker.Vib = Color3.toHSV(result)
                end
            end
            ColorPicker:Display()
        end)
        RgbBox.FocusLost:Connect(function(enter)
            if enter then
                local r, g, b = RgbBox.Text:match("(%d+),%s*(%d+),%s*(%d+)")
                if r and g and b then
                    ColorPicker.Hue, ColorPicker.Sat, ColorPicker.Vib = Color3.toHSV(Color3.fromRGB(r, g, b))
                end
            end
            ColorPicker:Display()
        end)
        SatVibMap.InputBegan:Connect(function(Input)
            if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
                while InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1 or Enum.UserInputType.Touch) do
                    local MinX = SatVibMap.AbsolutePosition.X
                    local MaxX = MinX + SatVibMap.AbsoluteSize.X
                    local MouseX = math.clamp(Mouse.X, MinX, MaxX)
                    local MinY = SatVibMap.AbsolutePosition.Y
                    local MaxY = MinY + SatVibMap.AbsoluteSize.Y
                    local MouseY = math.clamp(Mouse.Y, MinY, MaxY)
                    ColorPicker.Sat = (MouseX - MinX) / (MaxX - MinX)
                    ColorPicker.Vib = 1 - ((MouseY - MinY) / (MaxY - MinY))
                    ColorPicker:Display()
                    RunCallback()
                    RunService.RenderStepped:Wait()
                end
                Library:AttemptSave()
            end
        end)
        HueSelectorInner.InputBegan:Connect(function(Input)
            if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
                while InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1 or Enum.UserInputType.Touch) do
                    local MinY = HueSelectorInner.AbsolutePosition.Y
                    local MaxY = MinY + HueSelectorInner.AbsoluteSize.Y
                    local MouseY = math.clamp(Mouse.Y, MinY, MaxY)
                    ColorPicker.Hue = ((MouseY - MinY) / (MaxY - MinY))
                    ColorPicker:Display()
                    RunCallback()
                    RunService.RenderStepped:Wait()
                end
                Library:AttemptSave()
            end
        end)
        DisplayFrame.InputBegan:Connect(function(Input)
            if Library:MouseIsOverOpenedFrame(Input) then
                return
            end
            if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
                if PickerFrameOuter.Visible then
                    ColorPicker:Hide()
                else
                    ContextMenu:Hide()
                    ColorPicker:Show()
                end
            elseif Input.UserInputType == Enum.UserInputType.MouseButton2 then
                ContextMenu:Show()
                ColorPicker:Hide()
            end
        end)
        if TransparencyBoxInner then
            TransparencyBoxInner.InputBegan:Connect(function(Input)
                if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
                    while InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1 or Enum.UserInputType.Touch) do
                        local MinX = TransparencyBoxInner.AbsolutePosition.X
                        local MaxX = MinX + TransparencyBoxInner.AbsoluteSize.X
                        local MouseX = math.clamp(Mouse.X, MinX, MaxX)
                        ColorPicker.Transparency = 1 - ((MouseX - MinX) / (MaxX - MinX))
                        ColorPicker:Display()
                        RunCallback()
                        RunService.RenderStepped:Wait()
                    end
                    Library:AttemptSave()
                end
            end)
        end
        Library:GiveSignal(InputService.InputBegan:Connect(function(Input)
            if Library.Unloaded then
                return
            end
            if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
                local AbsPos, AbsSize = PickerFrameOuter.AbsolutePosition, PickerFrameOuter.AbsoluteSize
                if Mouse.X < AbsPos.X or Mouse.X > AbsPos.X + AbsSize.X
                    or Mouse.Y < (AbsPos.Y - 20 - 1) or Mouse.Y > AbsPos.Y + AbsSize.Y then
                    ColorPicker:Hide()
                end
                if not Library:MouseIsOverFrame(ContextMenu.Container) then
                    ContextMenu:Hide()
                end
            end
            if Input.UserInputType == Enum.UserInputType.MouseButton2 and ContextMenu.Container.Visible then
                if not Library:MouseIsOverFrame(ContextMenu.Container) and not Library:MouseIsOverFrame(DisplayFrame) then
                    ContextMenu:Hide()
                end
            end
        end))
        ColorPicker:Display()
        ColorPicker.DisplayFrame = DisplayFrame
        ColorPicker.Default = ColorPicker.Value
        Options[Idx] = ColorPicker
        return self
    end
    function BaseAddonsFuncs:AddDropdown(Idx, Info)
        Info.ReturnInstanceInstead = if typeof(Info.ReturnInstanceInstead) == "boolean" then Info.ReturnInstanceInstead else false
        if Info.SpecialType == "Player" then
            Info.ExcludeLocalPlayer = if typeof(Info.ExcludeLocalPlayer) == "boolean" then Info.ExcludeLocalPlayer else false
            Info.Values = GetPlayers(Info.ExcludeLocalPlayer, Info.ReturnInstanceInstead)
            Info.AllowNull = true
        elseif Info.SpecialType == "Team" then
            Info.Values = GetTeams(Info.ReturnInstanceInstead)
            Info.AllowNull = true
        end
        assert(Info.Values, string.format("AddDropdown (IDX: %s): Missing dropdown value list.", tostring(Idx)))
        if not (Info.AllowNull or Info.Default) then
            Info.Default = 1
            warn(string.format("AddDropdown (IDX: %s): Missing default value, selected the first index instead. Pass `AllowNull` as true if this was intentional.", tostring(Idx)))
        end
        Info.Searchable = if typeof(Info.Searchable) == "boolean" then Info.Searchable else false
        Info.FormatDisplayValue = if typeof(Info.FormatDisplayValue) == "function" then Info.FormatDisplayValue else nil
        Info.FormatListValue = if typeof(Info.FormatListValue) == "function" then Info.FormatListValue else nil
        local Dropdown = {
            Values = Info.Values;
            Value = Info.Multi and {};
            DisabledValues = Info.DisabledValues or {};
            Multi = Info.Multi;
            Type = "Dropdown";
            SpecialType = Info.SpecialType;
            Visible = if typeof(Info.Visible) == "boolean" then Info.Visible else true;
            Disabled = if typeof(Info.Disabled) == "boolean" then Info.Disabled else false;
            Callback = Info.Callback or function(Value) end;
            Changed = Info.Changed or function(Value) end;
            OriginalText = Info.Text; Text = Info.Text;
            ExcludeLocalPlayer = Info.ExcludeLocalPlayer;
            ReturnInstanceInstead = Info.ReturnInstanceInstead;
        }
        local Tooltip
        local ParentObj = self
        local ToggleLabel = self.TextLabel
        local Container = self.Container
        local RelativeOffset = 0
        for _, Element in next, Container:GetChildren() do
            if not Element:IsA("UIListLayout") then
                RelativeOffset = RelativeOffset + Element.Size.Y.Offset
            end
        end
        local DropdownOuter = Library:Create("Frame", {
            BackgroundColor3 = Color3.new(0, 0, 0);
            BorderColor3 = Color3.new(0, 0, 0);
            Size = UDim2.new(0, 60, 0, 18);
            Visible = Dropdown.Visible;
            ZIndex = 6;
            Parent = ToggleLabel;
        })
        Library:AddToRegistry(DropdownOuter, {
            BorderColor3 = "Black";
        })
        local DropdownInner = Library:Create("Frame", {
            BackgroundColor3 = Library.MainColor;
            BorderColor3 = Library.OutlineColor;
            BorderMode = Enum.BorderMode.Inset;
            Size = UDim2.new(1, 0, 1, 0);
            ZIndex = 6;
            Parent = DropdownOuter;
        })
        Library:AddToRegistry(DropdownInner, {
            BackgroundColor3 = "MainColor";
            BorderColor3 = "OutlineColor";
        })
        Library:Create("UIGradient", {
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(212, 212, 212))
            });
            Rotation = 90;
            Parent = DropdownInner;
        })
        local DropdownInnerSearch
        if Info.Searchable then
            DropdownInnerSearch = Library:Create("TextBox", {
                BackgroundTransparency = 1;
                Visible = false;
                Position = UDim2.new(0, 5, 0, 0);
                Size = UDim2.new(0.9, -5, 1, 0);
                Font = Library.Font;
                PlaceholderColor3 = Color3.fromRGB(190, 190, 190);
                PlaceholderText = "Search...";
                Text = "";
                TextColor3 = Library.FontColor;
                TextSize = 14;
                TextStrokeTransparency = 0;
                TextXAlignment = Enum.TextXAlignment.Left;
                ClearTextOnFocus = false;
                ZIndex = 7;
                Parent = DropdownOuter;
            })
            Library:ApplyTextStroke(DropdownInnerSearch)
            Library:AddToRegistry(DropdownInnerSearch, {
                TextColor3 = "FontColor";
            })
        end
        local DropdownArrow = Library:Create("ImageLabel", {
            AnchorPoint = Vector2.new(0, 0.5);
            BackgroundTransparency = 1;
            Position = UDim2.new(1, -16, 0.5, 0);
            Size = UDim2.new(0, 12, 0, 12);
            Image = CustomImageManager.GetAsset("DropdownArrow");
            ZIndex = 8;
            Parent = DropdownInner;
        })
        local ItemList = Library:CreateLabel({
            Position = UDim2.new(0, 5, 0, 0);
            Size = UDim2.new(1, -5, 1, 0);
            TextSize = 14;
            Text = "--";
            TextXAlignment = Enum.TextXAlignment.Left;
            TextWrapped = false;
            TextTruncate = Enum.TextTruncate.AtEnd;
            RichText = true;
            ZIndex = 7;
            Parent = DropdownInner;
        })
        Library:OnHighlight(DropdownOuter, DropdownOuter,
            { BorderColor3 = "AccentColor" },
            { BorderColor3 = "Black" },
            function()
                return not Dropdown.Disabled
            end
        )
        if typeof(Info.Tooltip) == "string" or typeof(Info.DisabledTooltip) == "string" then
            Tooltip = Library:AddToolTip(Info.Tooltip, Info.DisabledTooltip, DropdownOuter)
            Tooltip.Disabled = Dropdown.Disabled
        end
        local MAX_DROPDOWN_ITEMS = if typeof(Info.MaxVisibleDropdownItems) == "number" then math.clamp(Info.MaxVisibleDropdownItems, 4, 16) else 8
        local ListOuter = Library:Create("Frame", {
            BackgroundColor3 = Color3.new(0, 0, 0);
            BorderColor3 = Color3.new(0, 0, 0);
            ZIndex = 20;
            Visible = false;
            Parent = ScreenGui;
        })
        local OpenedXSizeForList = 0
        local function RecalculateListPosition()
            ListOuter.Position = UDim2.fromOffset(DropdownOuter.AbsolutePosition.X, DropdownOuter.AbsolutePosition.Y + DropdownOuter.Size.Y.Offset + 1)
        end
        local function RecalculateListSize(YSize)
            local Y = YSize or math.clamp(GetTableSize(Dropdown.Values) * (20 * DPIScale), 0, MAX_DROPDOWN_ITEMS * (20 * DPIScale)) + 1
            ListOuter.Size = UDim2.fromOffset(ListOuter.Visible and OpenedXSizeForList or DropdownOuter.AbsoluteSize.X + 0.5, Y)
        end
        RecalculateListPosition()
        RecalculateListSize()
        DropdownOuter:GetPropertyChangedSignal("AbsolutePosition"):Connect(RecalculateListPosition)
        DropdownOuter:GetPropertyChangedSignal("AbsoluteSize"):Connect(RecalculateListSize)
        local ListInner = Library:Create("Frame", {
            BackgroundColor3 = Library.MainColor;
            BorderColor3 = Library.OutlineColor;
            BorderMode = Enum.BorderMode.Inset;
            BorderSizePixel = 0;
            Size = UDim2.new(1, 0, 1, 0);
            ZIndex = 21;
            Parent = ListOuter;
        })
        Library:AddToRegistry(ListInner, {
            BackgroundColor3 = "MainColor";
            BorderColor3 = "OutlineColor";
        })
        local Scrolling = Library:Create("ScrollingFrame", {
            BackgroundTransparency = 1;
            BorderSizePixel = 0;
            CanvasSize = UDim2.new(0, 0, 0, 0);
            Size = UDim2.new(1, 0, 1, 0);
            ZIndex = 21;
            Parent = ListInner;
            TopImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
            BottomImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
            ScrollBarThickness = 3,
            ScrollBarImageColor3 = Library.AccentColor,
        })
        Library:AddToRegistry(Scrolling, {
            ScrollBarImageColor3 = "AccentColor"
        })
        Library:Create("UIListLayout", {
            Padding = UDim.new(0, 0);
            FillDirection = Enum.FillDirection.Vertical;
            SortOrder = Enum.SortOrder.LayoutOrder;
            Parent = Scrolling;
        })
        function Dropdown:UpdateColors()
            ItemList.TextColor3 = Dropdown.Disabled and Library.DisabledAccentColor or Color3.new(1, 1, 1)
            DropdownArrow.ImageColor3 = Dropdown.Disabled and Library.DisabledAccentColor or Color3.new(1, 1, 1)
        end
        function Dropdown:GenerateDisplayText(SelectedValue)
            local Str = ""
            if Info.Multi and typeof(SelectedValue) == "table" then
                for Idx, Value in next, Dropdown.Values do
                    if SelectedValue[Value] then
                        Str = Str .. tostring(Info.FormatDisplayValue and Info.FormatDisplayValue(Value) or Value) .. ", "
                    end
                end
                Str = Str:sub(1, #Str - 2)
                Str = (Str == "" and "--" or Str)
            else
                if not SelectedValue then
                    return "--"
                end
                Str = tostring(Info.FormatDisplayValue and Info.FormatDisplayValue(SelectedValue) or SelectedValue)
            end
            return Str
        end
        function Dropdown:Display()
            local Str = Dropdown:GenerateDisplayText(Dropdown.Value)
            ItemList.Text = Str
            local X = ListOuter.Visible and OpenedXSizeForList or Library:GetTextBounds(ItemList.Text, Library.Font, ItemList.TextSize, Vector2.new(ToggleLabel.AbsoluteSize.X, math.huge)) + 26
            DropdownOuter.Size = UDim2.new(0, X, 0, 18)
        end
        function Dropdown:GetActiveValues()
            if Info.Multi then
                local T = {}
                for Value, Bool in next, Dropdown.Value do
                    table.insert(T, Value)
                end
                return T
            else
                return Dropdown.Value and 1 or 0
            end
        end
        function Dropdown:BuildDropdownList()
            local Values = Dropdown.Values
            local DisabledValues = Dropdown.DisabledValues
            local Buttons = {}
            for _, Element in next, Scrolling:GetChildren() do
                if not Element:IsA("UIListLayout") then
                    Element:Destroy()
                end
            end
            local Count = 0
            OpenedXSizeForList = DropdownOuter.AbsoluteSize.X + 0.5
            for Idx, Value in next, Values do
                local StringValue = tostring(Info.FormatListValue and Info.FormatListValue(Value) or Value)
                if Info.Searchable and not string.lower(StringValue):match(string.lower(DropdownInnerSearch.Text)) then
                    continue
                end
                local IsDisabled = table.find(DisabledValues, StringValue)
                local Table = {}
                Count = Count + 1
                local Button = Library:Create("TextButton", {
                    AutoButtonColor = false,
                    BackgroundColor3 = Library.MainColor;
                    BorderColor3 = Library.OutlineColor;
                    BorderMode = Enum.BorderMode.Middle;
                    Size = UDim2.new(1, -1, 0, 20);
                    Text = "";
                    ZIndex = 23;
                    Parent = Scrolling;
                })
                Library:AddToRegistry(Button, {
                    BackgroundColor3 = "MainColor";
                    BorderColor3 = "OutlineColor";
                })
                local ButtonLabel = Library:CreateLabel({
                    Active = false;
                    Size = UDim2.new(1, -6, 1, 0);
                    Position = UDim2.new(0, 6, 0, 0);
                    TextSize = 14;
                    Text = Info.FormatDisplayValue and tostring(Info.FormatDisplayValue(StringValue)) or StringValue;
                    TextXAlignment = Enum.TextXAlignment.Left;
                    RichText = true;
                    ZIndex = 25;
                    Parent = Button;
                })
                Library:OnHighlight(Button, Button,
                    { BorderColor3 = IsDisabled and "DisabledAccentColor" or "AccentColor", ZIndex = 24 },
                    { BorderColor3 = "OutlineColor", ZIndex = 23 }
                )
                local Selected
                if Info.Multi then
                    Selected = Dropdown.Value[Value]
                else
                    Selected = Dropdown.Value == Value
                end
                function Table:UpdateButton()
                    if Info.Multi then
                        Selected = Dropdown.Value[Value]
                    else
                        Selected = Dropdown.Value == Value
                    end
                    ButtonLabel.TextColor3 = Selected and Library.AccentColor or (IsDisabled and Library.DisabledAccentColor or Library.FontColor)
                    Library.RegistryMap[ButtonLabel].Properties.TextColor3 = Selected and "AccentColor" or (IsDisabled and "DisabledAccentColor" or "FontColor")
                end
                if not IsDisabled then
                    Button.MouseButton1Click:Connect(function(Input)
                        local Try = not Selected
                        if Dropdown:GetActiveValues() == 1 and (not Try) and (not Info.AllowNull) then
                        else
                            if Info.Multi then
                                Selected = Try
                                if Selected then
                                    Dropdown.Value[Value] = true
                                else
                                    Dropdown.Value[Value] = nil
                                end
                            else
                                Selected = Try
                                if Selected then
                                    Dropdown.Value = Value
                                else
                                    Dropdown.Value = nil
                                end
                                for _, OtherButton in next, Buttons do
                                    OtherButton:UpdateButton()
                                end
                            end
                            Table:UpdateButton()
                            Dropdown:Display()
                            Library:UpdateDependencyBoxes()
                            Library:UpdateDependencyGroupboxes()
                            Library:SafeCallback(Dropdown.Callback, Dropdown.Value)
                            Library:SafeCallback(Dropdown.Changed, Dropdown.Value)
                            Library:AttemptSave()
                        end
                    end)
                end
                Table:UpdateButton()
                Dropdown:Display()
                local Str = Dropdown:GenerateDisplayText(Value)
                local X = Library:GetTextBounds(Str, Library.Font, ItemList.TextSize, Vector2.new(ToggleLabel.AbsoluteSize.X, math.huge)) + 26
                if X > OpenedXSizeForList then
                    OpenedXSizeForList = X
                end
                Buttons[Button] = Table
            end
            Scrolling.CanvasSize = UDim2.fromOffset(0, (Count * (20 * DPIScale)) + 1)
            Scrolling.Visible = false
            Scrolling.Visible = true
            local Y = math.clamp(Count * (20 * DPIScale), 0, MAX_DROPDOWN_ITEMS * (20 * DPIScale)) + 1
            RecalculateListSize(Y)
        end
        function Dropdown:SetValues(NewValues)
            if NewValues then
                Dropdown.Values = NewValues
            end
            Dropdown:BuildDropdownList()
        end
        function Dropdown:AddValues(NewValues)
            if typeof(NewValues) == "table" then
                for _, val in pairs(NewValues) do
                    table.insert(Dropdown.Values, val)
                end
            elseif typeof(NewValues) == "string" then
                table.insert(Dropdown.Values, NewValues)
            else
                return
            end
            Dropdown:BuildDropdownList()
        end
        function Dropdown:SetDisabledValues(NewValues)
            if NewValues then
                Dropdown.DisabledValues = NewValues
            end
            Dropdown:BuildDropdownList()
        end
        function Dropdown:AddDisabledValues(DisabledValues)
            if typeof(DisabledValues) == "table" then
                for _, val in pairs(DisabledValues) do
                    table.insert(Dropdown.DisabledValues, val)
                end
            elseif typeof(DisabledValues) == "string" then
                table.insert(Dropdown.DisabledValues, DisabledValues)
            else
                return
            end
            Dropdown:BuildDropdownList()
        end
        function Dropdown:SetVisible(Visibility)
            Dropdown.Visible = Visibility
            DropdownOuter.Visible = Dropdown.Visible
            if not Dropdown.Visible then
                Dropdown:CloseDropdown()
            end
        end
        function Dropdown:SetDisabled(Disabled)
            Dropdown.Disabled = Disabled
            if Tooltip then
                Tooltip.Disabled = Disabled
            end
            if Disabled then
                Dropdown:CloseDropdown()
            end
            Dropdown:Display()
            Dropdown:UpdateColors()
        end
        function Dropdown:OpenDropdown()
            if Dropdown.Disabled then
                return
            end
            if Library.IsMobile then
                Library.CanDrag = false
            end
            if Info.Searchable then
                ItemList.Visible = false
                DropdownInnerSearch.Text = ""
                DropdownInnerSearch.Visible = true
            end
            ListOuter.Visible = true
            Library.OpenedFrames[ListOuter] = true
            DropdownArrow.Rotation = 180
            Dropdown:Display()
            RecalculateListSize()
        end
        function Dropdown:CloseDropdown()
            if Library.IsMobile then
                Library.CanDrag = true
            end
            if Info.Searchable then
                DropdownInnerSearch.Text = ""
                DropdownInnerSearch.Visible = false
                ItemList.Visible = true
            end
            ListOuter.Visible = false
            Library.OpenedFrames[ListOuter] = nil
            DropdownArrow.Rotation = 0
            Dropdown:Display()
            RecalculateListSize()
        end
        function Dropdown:OnChanged(Func)
            Dropdown.Changed = Func
        end
        function Dropdown:SetValue(Value)
            if Dropdown.Multi then
                local Table = {}
                for Val, Active in pairs(Value or {}) do
                    if typeof(Active) ~= "boolean" then
                        Table[Active] = true
                    elseif Active and table.find(Dropdown.Values, Val) then
                        Table[Val] = true
                    end
                end
                Dropdown.Value = Table
            else
                if table.find(Dropdown.Values, Value) then
                    Dropdown.Value = Value
                elseif not Value then
                    Dropdown.Value = nil
                end
            end
            Dropdown:BuildDropdownList()
            if not Dropdown.Disabled then
                Library:SafeCallback(Dropdown.Callback, Dropdown.Value)
                Library:SafeCallback(Dropdown.Changed, Dropdown.Value)
            end
        end
        function Dropdown:SetText(...)
            return
        end
        DropdownOuter.InputBegan:Connect(function(Input)
            if Dropdown.Disabled then
                return
            end
            if (Input.UserInputType == Enum.UserInputType.MouseButton1 and not Library:MouseIsOverOpenedFrame()) or Input.UserInputType == Enum.UserInputType.Touch then
                if ListOuter.Visible then
                    Dropdown:CloseDropdown()
                else
                    Dropdown:OpenDropdown()
                end
            end
        end)
        if Info.Searchable then
            DropdownInnerSearch:GetPropertyChangedSignal("Text"):Connect(function()
                Dropdown:BuildDropdownList()
            end)
        end
        InputService.InputBegan:Connect(function(Input)
            if Dropdown.Disabled then
                return
            end
            if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
                local AbsPos, AbsSize = ListOuter.AbsolutePosition, ListOuter.AbsoluteSize
                if Mouse.X < AbsPos.X or Mouse.X > AbsPos.X + AbsSize.X
                    or Mouse.Y < (AbsPos.Y - (20 * DPIScale) - 1) or Mouse.Y > AbsPos.Y + AbsSize.Y then
                    Dropdown:CloseDropdown()
                end
            end
        end)
        Dropdown:BuildDropdownList()
        Dropdown:Display()
        local Defaults = {}
        if typeof(Info.Default) == "string" then
            local DefaultIdx = table.find(Dropdown.Values, Info.Default)
            if DefaultIdx then
                table.insert(Defaults, DefaultIdx)
            end
        elseif typeof(Info.Default) == "table" then
            for _, Value in next, Info.Default do
                local DefaultIdx = table.find(Dropdown.Values, Value)
                if DefaultIdx then
                    table.insert(Defaults, DefaultIdx)
                end
            end
        elseif typeof(Info.Default) == "number" and Dropdown.Values[Info.Default] ~= nil then
            table.insert(Defaults, Info.Default)
        end
        if next(Defaults) then
            for i = 1, #Defaults do
                local Index = Defaults[i]
                if Info.Multi then
                    Dropdown.Value[Dropdown.Values[Index]] = true
                else
                    Dropdown.Value = Dropdown.Values[Index]
                end
                if (not Info.Multi) then break end
            end
            Dropdown:BuildDropdownList()
            Dropdown:Display()
        end
        task.delay(0.1, Dropdown.UpdateColors, Dropdown)
        Dropdown.DisplayFrame = DropdownOuter
        if ParentObj.Addons then
            table.insert(ParentObj.Addons, Dropdown)
        end
        Dropdown.Default = Defaults
        Dropdown.DefaultValues = Dropdown.Values
        Options[Idx] = Dropdown
        return self
    end
    BaseAddons.__index = BaseAddonsFuncs
    BaseAddons.__namecall = function(Table, Key, ...)
        return BaseAddonsFuncs[Key](...)
    end
end
local BaseGroupbox = {}
do
    local BaseGroupboxFuncs = {}
    function BaseGroupboxFuncs:AddBlank(Size, Visible)
        local Groupbox = self
        local Container = Groupbox.Container
        return Library:Create("Frame", {
            BackgroundTransparency = 1;
            Size = UDim2.new(1, 0, 0, Size);
            Visible = if typeof(Visible) == "boolean" then Visible else true;
            ZIndex = 1;
            Parent = Container;
        })
    end
    function BaseGroupboxFuncs:AddDivider(...)
        local Params = select(1, ...)
        local Text
        local MarginTop = 2
        local MarginBottom = 9
        if typeof(Params) == "table" then
            Text = Params.Text
            MarginTop = Params.MarginTop or Params.Margin or 2
            MarginBottom = Params.MarginBottom or Params.Margin or 9
        elseif typeof(Params) == "string" then
            Text = Params
        end
        local Groupbox = self
        local Container = self.Container
        Groupbox:AddBlank(MarginTop)
        local DividerOuter
        if Text then
            DividerOuter = Library:Create("Frame", {
                BackgroundTransparency = 1;
                Size = UDim2.new(1, -4, 0, 14);
                ZIndex = 5;
                Parent = Container;
            })
            Library:CreateLabel({
                AutomaticSize = Enum.AutomaticSize.X;
                BackgroundTransparency = 1;
                Position = UDim2.fromScale(0.5, 0.5);
                AnchorPoint = Vector2.new(0.5, 0.5);
                Size = UDim2.fromScale(1, 0);
                Text = Text;
                TextSize = 14;
                TextTransparency = 0.5;
                TextXAlignment = Enum.TextXAlignment.Center;
                ZIndex = 6;
                Parent = DividerOuter;
                RichText = true;
            })
            local X = select(1, Library:GetTextBounds(Text, Library.Font, 14 * DPIScale))
            local SizeX = math.floor(X / 2) + (10 * DPIScale)
            local LeftOuter = Library:Create("Frame", {
                AnchorPoint = Vector2.new(0, 0.5);
                BackgroundColor3 = Color3.new(0, 0, 0);
                BorderColor3 = Color3.new(0, 0, 0);
                Position = UDim2.fromScale(0, 0.5);
                Size = UDim2.new(0.5, -SizeX, 0, 5);
                ZIndex = 5;
                Parent = DividerOuter;
            })
            local LeftInner = Library:Create("Frame", {
                BackgroundColor3 = Library.MainColor;
                BorderColor3 = Library.OutlineColor;
                BorderMode = Enum.BorderMode.Inset;
                Size = UDim2.new(1, 0, 1, 0);
                ZIndex = 6;
                Parent = LeftOuter;
            })
            local RightOuter = Library:Create("Frame", {
                AnchorPoint = Vector2.new(1, 0.5);
                BackgroundColor3 = Color3.new(0, 0, 0);
                BorderColor3 = Color3.new(0, 0, 0);
                Position = UDim2.fromScale(1, 0.5);
                Size = UDim2.new(0.5, -SizeX, 0, 5);
                ZIndex = 5;
                Parent = DividerOuter;
            })
            local RightInner = Library:Create("Frame", {
                BackgroundColor3 = Library.MainColor;
                BorderColor3 = Library.OutlineColor;
                BorderMode = Enum.BorderMode.Inset;
                Size = UDim2.new(1, 0, 1, 0);
                ZIndex = 6;
                Parent = RightOuter;
            })
            Library:AddToRegistry(LeftOuter, { BorderColor3 = "Black"; })
            Library:AddToRegistry(LeftInner, { BackgroundColor3 = "MainColor"; BorderColor3 = "OutlineColor"; })
            Library:AddToRegistry(RightOuter, { BorderColor3 = "Black"; })
            Library:AddToRegistry(RightInner, { BackgroundColor3 = "MainColor"; BorderColor3 = "OutlineColor"; })
        else
            DividerOuter = Library:Create("Frame", {
                BackgroundColor3 = Color3.new(0, 0, 0);
                BorderColor3 = Color3.new(0, 0, 0);
                Size = UDim2.new(1, -4, 0, 5);
                ZIndex = 5;
                Parent = Container;
            })
            local DividerInner = Library:Create("Frame", {
                BackgroundColor3 = Library.MainColor;
                BorderColor3 = Library.OutlineColor;
                BorderMode = Enum.BorderMode.Inset;
                Size = UDim2.new(1, 0, 1, 0);
                ZIndex = 6;
                Parent = DividerOuter;
            })
            Library:AddToRegistry(DividerOuter, {
                BorderColor3 = "Black";
            })
            Library:AddToRegistry(DividerInner, {
                BackgroundColor3 = "MainColor";
                BorderColor3 = "OutlineColor";
            })
        end
        Groupbox:AddBlank(MarginBottom)
        Groupbox:Resize()
        table.insert(Groupbox.Elements, {
            Holder = DividerOuter,
            Type = "Divider",
        })
    end
    function BaseGroupboxFuncs:AddLabel(...)
        local Data = {}
        if select(2, ...) ~= nil and typeof(select(2, ...)) == "table" then
            if select(1, ...) ~= nil then
                assert(typeof(select(1, ...)) == "string", "Expected string for Idx, got " .. typeof(select(1, ...)))
            end
            local Params = select(2, ...)
            Data.Text = Params.Text or ""
            Data.DoesWrap = Params.DoesWrap or false
            Data.Idx = select(1, ...)
        else
            Data.Text = select(1, ...) or ""
            Data.DoesWrap = select(2, ...) or false
            Data.Idx = select(3, ...) or nil
        end
        Data.OriginalText = Data.Text
        local Label = {
            Type = "Label"
        }
        local Groupbox = self
        local Container = Groupbox.Container
        local TextLabel = Library:CreateLabel({
            Size = UDim2.new(1, -4, 0, 15);
            TextSize = 14;
            Text = Data.Text;
            TextWrapped = Data.DoesWrap or false,
            TextXAlignment = Enum.TextXAlignment.Left;
            ZIndex = 5;
            Parent = Container;
            RichText = true;
        })
        if Data.DoesWrap then
            local Y = select(2, Library:GetTextBounds(Data.Text, Library.Font, 14 * DPIScale, Vector2.new(TextLabel.AbsoluteSize.X, math.huge)))
            TextLabel.Size = UDim2.new(1, -4, 0, Y)
        else
            Library:Create("UIListLayout", {
                Padding = UDim.new(0, 4 * DPIScale);
                FillDirection = Enum.FillDirection.Horizontal;
                HorizontalAlignment = Enum.HorizontalAlignment.Right;
                SortOrder = Enum.SortOrder.LayoutOrder;
                Parent = TextLabel;
            })
        end
        Label.TextLabel = TextLabel
        Label.Container = Container
        function Label:SetText(Text)
            TextLabel.Text = Text
            if Data.DoesWrap then
                local Y = select(2, Library:GetTextBounds(Text, Library.Font, 14 * DPIScale, Vector2.new(TextLabel.AbsoluteSize.X, math.huge)))
                TextLabel.Size = UDim2.new(1, -4, 0, Y)
            end
            Groupbox:Resize()
        end
        if (not Data.DoesWrap) then
            setmetatable(Label, BaseAddons)
        end
        Groupbox:AddBlank(5)
        Groupbox:Resize()
        table.insert(Groupbox.Elements, Label)
        if Data.Idx then
            Labels[Data.Idx] = Label
        else
            table.insert(Labels, Label)
        end
        return Label
    end
    function BaseGroupboxFuncs:AddButton(...)
        local Button = typeof(select(1, ...)) == "table" and select(1, ...) or {
            Text = select(1, ...),
            Func = select(2, ...)
        }
        Button.OriginalText = Button.Text
        Button.Func = Button.Func or Button.Callback
        assert(typeof(Button.Func) == "function", "AddButton: `Func` callback is missing.")
        local Blank = nil
        local Groupbox = self
        local Container = Groupbox.Container
        local IsVisible = if typeof(Button.Visible) == "boolean" then Button.Visible else true
        local function CreateBaseButton(Button)
            local Outer = Library:Create("Frame", {
                BackgroundColor3 = Color3.new(0, 0, 0);
                BorderColor3 = Color3.new(0, 0, 0);
                Size = UDim2.new(1, -4, 0, 20);
                Visible = IsVisible;
                ZIndex = 5;
            })
            local Inner = Library:Create("Frame", {
                BackgroundColor3 = Library.MainColor;
                BorderColor3 = Library.OutlineColor;
                BorderMode = Enum.BorderMode.Inset;
                Size = UDim2.new(1, 0, 1, 0);
                ZIndex = 6;
                Parent = Outer;
            })
            local Label = Library:CreateLabel({
                Size = UDim2.new(1, 0, 1, 0);
                TextSize = 14;
                Text = Button.Text;
                ZIndex = 6;
                Parent = Inner;
                RichText = true;
            })
            Library:Create("UIGradient", {
                Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
                    ColorSequenceKeypoint.new(1, Color3.fromRGB(212, 212, 212))
                });
                Rotation = 90;
                Parent = Inner;
            })
            Library:AddToRegistry(Outer, {
                BorderColor3 = "Black";
            })
            Library:AddToRegistry(Inner, {
                BackgroundColor3 = "MainColor";
                BorderColor3 = "OutlineColor";
            })
            Library:OnHighlight(Outer, Outer,
                { BorderColor3 = "AccentColor" },
                { BorderColor3 = "Black" }
            )
            return Outer, Inner, Label
        end
        local function InitEvents(Button)
            local function WaitForEvent(event, timeout, validator)
                local bindable = Instance.new("BindableEvent")
                local connection = event:Once(function(...)
                    if typeof(validator) == "function" and validator(...) then
                        bindable:Fire(true)
                    else
                        bindable:Fire(false)
                    end
                end)
                task.delay(timeout, function()
                    connection:disconnect()
                    bindable:Fire(false)
                end)
                return bindable.Event:Wait()
            end
            local function ValidateClick(Input)
                if Library:MouseIsOverOpenedFrame(Input) then
                    return false
                end
                if Input.UserInputType == Enum.UserInputType.MouseButton1 then
                    return true
                elseif Input.UserInputType == Enum.UserInputType.Touch then
                    return true
                else
                    return false
                end
            end
            Button.Outer.InputBegan:Connect(function(Input)
                if Button.Disabled then
                    return
                end
                if not ValidateClick(Input) then return end
                if Button.Locked then return end
                if Button.DoubleClick then
                    Library:RemoveFromRegistry(Button.Label)
                    Library:AddToRegistry(Button.Label, { TextColor3 = "AccentColor" })
                    Button.Label.TextColor3 = Library.AccentColor
                    Button.Label.Text = "Are you sure?"
                    Button.Locked = true
                    local clicked = WaitForEvent(Button.Outer.InputBegan, 0.5, ValidateClick)
                    Library:RemoveFromRegistry(Button.Label)
                    Library:AddToRegistry(Button.Label, { TextColor3 = "FontColor" })
                    Button.Label.TextColor3 = Library.FontColor
                    Button.Label.Text = Button.Text
                    task.defer(rawset, Button, "Locked", false)
                    if clicked then
                        Library:SafeCallback(Button.Func)
                    end
                    return
                end
                Library:SafeCallback(Button.Func)
            end)
        end
        Button.Outer, Button.Inner, Button.Label = CreateBaseButton(Button)
        Button.Outer.Parent = Container
        InitEvents(Button)
        function Button:AddButton(...)
            local SubButton = typeof(select(1, ...)) == "table" and select(1, ...) or {
                Text = select(1, ...),
                Func = select(2, ...)
            }
            SubButton.OriginalText = SubButton.Text
            SubButton.Func = SubButton.Func or SubButton.Callback
            assert(typeof(SubButton.Func) == "function", "AddButton: `Func` callback is missing.")
            self.Outer.Size = UDim2.new(0.5, -2, 0, 20 * DPIScale)
            SubButton.Outer, SubButton.Inner, SubButton.Label = CreateBaseButton(SubButton)
            SubButton.Outer.Position = UDim2.new(1, 3, 0, 0)
            SubButton.Outer.Size = UDim2.new(1, -3, 0, self.Outer.AbsoluteSize.Y)
            SubButton.Outer.Parent = self.Outer
            function SubButton:UpdateColors()
                SubButton.Label.TextColor3 = SubButton.Disabled and Library.DisabledAccentColor or Color3.new(1, 1, 1)
            end
            function SubButton:AddToolTip(tooltip, disabledTooltip)
                if typeof(tooltip) == "string" or typeof(disabledTooltip) == "string" then
                    if SubButton.TooltipTable then
                        SubButton.TooltipTable:Destroy()
                    end
                    SubButton.TooltipTable = Library:AddToolTip(tooltip, disabledTooltip, self.Outer)
                    SubButton.TooltipTable.Disabled = SubButton.Disabled
                end
                return SubButton
            end
            function SubButton:SetDisabled(Disabled)
                SubButton.Disabled = Disabled
                if SubButton.TooltipTable then
                    SubButton.TooltipTable.Disabled = Disabled
                end
                SubButton:UpdateColors()
            end
            function SubButton:SetText(Text)
                if typeof(Text) == "string" then
                    SubButton.Text = Text
                    SubButton.Label.Text = SubButton.Text
                end
            end
            if typeof(SubButton.Tooltip) == "string" or typeof(SubButton.DisabledTooltip) == "string" then
                SubButton.TooltipTable = SubButton:AddToolTip(SubButton.Tooltip, SubButton.DisabledTooltip, SubButton.Outer)
                SubButton.TooltipTable.Disabled = SubButton.Disabled
            end
            task.delay(0.1, SubButton.UpdateColors, SubButton)
            InitEvents(SubButton)
            table.insert(Buttons, SubButton)
            return SubButton
        end
        function Button:UpdateColors()
            Button.Label.TextColor3 = Button.Disabled and Library.DisabledAccentColor or Color3.new(1, 1, 1)
        end
        function Button:AddToolTip(tooltip, disabledTooltip)
            if typeof(tooltip) == "string" or typeof(disabledTooltip) == "string" then
                if Button.TooltipTable then
                    Button.TooltipTable:Destroy()
                end
                Button.TooltipTable = Library:AddToolTip(tooltip, disabledTooltip, self.Outer)
                Button.TooltipTable.Disabled = Button.Disabled
            end
            return Button
        end
        if typeof(Button.Tooltip) == "string" or typeof(Button.DisabledTooltip) == "string" then
            Button.TooltipTable = Button:AddToolTip(Button.Tooltip, Button.DisabledTooltip, Button.Outer)
            Button.TooltipTable.Disabled = Button.Disabled
        end
        function Button:SetVisible(Visibility)
            IsVisible = Visibility
            Button.Outer.Visible = IsVisible
            if Blank then Blank.Visible = IsVisible end
            Groupbox:Resize()
        end
        function Button:SetText(Text)
            if typeof(Text) == "string" then
                Button.Text = Text
                Button.Label.Text = Button.Text
            end
        end
        function Button:SetDisabled(Disabled)
            Button.Disabled = Disabled
            if Button.TooltipTable then
                Button.TooltipTable.Disabled = Disabled
            end
            Button:UpdateColors()
        end
        task.delay(0.1, Button.UpdateColors, Button)
        Blank = Groupbox:AddBlank(5, IsVisible)
        Groupbox:Resize()
        table.insert(Groupbox.Elements, Button)
        table.insert(Buttons, Button)
        return Button
    end
    function BaseGroupboxFuncs:AddInput(Idx, Info)
        assert(Info.Text, string.format("AddInput (IDX: %s): Missing `Text` string.", tostring(Idx)))
        Info.ClearTextOnFocus = if typeof(Info.ClearTextOnFocus) == "boolean" then Info.ClearTextOnFocus else true
        local Textbox = {
            Value = Info.Default or "";
            Numeric = Info.Numeric or false;
            Finished = Info.Finished or false;
            Visible = if typeof(Info.Visible) == "boolean" then Info.Visible else true;
            Disabled = if typeof(Info.Disabled) == "boolean" then Info.Disabled else false;
            AllowEmpty = if typeof(Info.AllowEmpty) == "boolean" then Info.AllowEmpty else true;
            EmptyReset = if typeof(Info.EmptyReset) == "string" then Info.EmptyReset else "---";
            Type = "Input";
            Callback = Info.Callback or function(Value) end;
        }
        local Groupbox = self
        local Container = Groupbox.Container
        local Blank
        local InputLabel = Library:CreateLabel({
            Size = UDim2.new(1, 0, 0, 15);
            TextSize = 14;
            Text = Info.Text;
            TextXAlignment = Enum.TextXAlignment.Left;
            ZIndex = 5;
            Parent = Container;
        })
        Groupbox:AddBlank(1)
        local TextBoxOuter = Library:Create("Frame", {
            BackgroundColor3 = Color3.new(0, 0, 0);
            BorderColor3 = Color3.new(0, 0, 0);
            Size = UDim2.new(1, -4, 0, 20);
            ZIndex = 5;
            Parent = Container;
        })
        local TextBoxInner = Library:Create("Frame", {
            BackgroundColor3 = Library.MainColor;
            BorderColor3 = Library.OutlineColor;
            BorderMode = Enum.BorderMode.Inset;
            Size = UDim2.new(1, 0, 1, 0);
            ZIndex = 6;
            Parent = TextBoxOuter;
        })
        Library:AddToRegistry(TextBoxInner, {
            BackgroundColor3 = "MainColor";
            BorderColor3 = "OutlineColor";
        })
        Library:OnHighlight(TextBoxOuter, TextBoxOuter,
            { BorderColor3 = "AccentColor" },
            { BorderColor3 = "Black" }
        )
        local TooltipTable
        if typeof(Info.Tooltip) == "string" or typeof(Info.DisabledTooltip) == "string" then
            TooltipTable = Library:AddToolTip(Info.Tooltip, Info.DisabledTooltip, TextBoxOuter)
            TooltipTable.Disabled = Textbox.Disabled
        end
        Library:Create("UIGradient", {
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(212, 212, 212))
            });
            Rotation = 90;
            Parent = TextBoxInner;
        })
        local TextBoxContainer = Library:Create("Frame", {
            BackgroundTransparency = 1;
            ClipsDescendants = true;
            Position = UDim2.new(0, 5, 0, 0);
            Size = UDim2.new(1, -5, 1, 0);
            ZIndex = 7;
            Parent = TextBoxInner;
        })
        local Box = Library:Create("TextBox", {
            BackgroundTransparency = 1;
            Position = UDim2.fromOffset(0, 0),
            Size = UDim2.fromScale(5, 1),
            Font = Library.Font;
            PlaceholderColor3 = Color3.fromRGB(190, 190, 190);
            PlaceholderText = Info.Placeholder or "";
            Text = Info.Default or (if Textbox.AllowEmpty == false then Textbox.EmptyReset else "---");
            TextColor3 = Library.FontColor;
            TextSize = 14;
            TextStrokeTransparency = 0;
            TextXAlignment = Enum.TextXAlignment.Left;
            TextEditable = not Textbox.Disabled;
            ClearTextOnFocus = not Textbox.Disabled and Info.ClearTextOnFocus;
            ZIndex = 7;
            Parent = TextBoxContainer;
        })
        Library:ApplyTextStroke(Box)
        Library:AddToRegistry(Box, {
            TextColor3 = "FontColor";
        })
        function Textbox:OnChanged(Func)
            Textbox.Changed = Func
        end
        function Textbox:UpdateColors()
            Box.TextColor3 = Textbox.Disabled and Library.DisabledAccentColor or Library.FontColor
            Library.RegistryMap[Box].Properties.TextColor3 = Textbox.Disabled and "DisabledAccentColor" or "FontColor"
        end
        function Textbox:Display()
            TextBoxOuter.Visible = Textbox.Visible
            InputLabel.Visible = Textbox.Visible
            if Blank then Blank.Visible = Textbox.Visible end
            Groupbox:Resize()
        end
        function Textbox:SetValue(Text)
            if not Textbox.AllowEmpty and Trim(Text) == "" then
                Text = Textbox.EmptyReset
            end
            if Info.MaxLength and #Text > Info.MaxLength then
                Text = Text:sub(1, Info.MaxLength)
            end
            if Textbox.Numeric then
                if #tostring(Text) > 0 and not tonumber(Text) then
                    Text = Textbox.Value
                end
            end
            Textbox.Value = Text
            Box.Text = Text
            if not Textbox.Disabled then
                Library:SafeCallback(Textbox.Callback, Textbox.Value)
                Library:SafeCallback(Textbox.Changed, Textbox.Value)
            end
        end
        function Textbox:SetVisible(Visibility)
            Textbox.Visible = Visibility
            Textbox:Display()
        end
        function Textbox:SetDisabled(Disabled)
            Textbox.Disabled = Disabled
            Box.TextEditable = not Disabled
            Box.ClearTextOnFocus = not Disabled and Info.ClearTextOnFocus
            if TooltipTable then
                TooltipTable.Disabled = Disabled
            end
            Textbox:UpdateColors()
        end
        if Textbox.Finished then
            Box.FocusLost:Connect(function(enter)
                if not enter then return end
                Textbox:SetValue(Box.Text)
                Library:AttemptSave()
            end)
        else
            Box:GetPropertyChangedSignal("Text"):Connect(function()
                Textbox:SetValue(Box.Text)
                Library:AttemptSave()
            end)
        end
        local function Update()
            local PADDING = 2
            local reveal = TextBoxContainer.AbsoluteSize.X
            if not Box:IsFocused() or Box.TextBounds.X <= reveal - 2 * PADDING then
                Box.Position = UDim2.new(0, PADDING, 0, 0)
            else
                local cursor = Box.CursorPosition
                if cursor ~= -1 then
                    local subtext = string.sub(Box.Text, 1, cursor-1)
                    local width = TextService:GetTextSize(subtext, Box.TextSize, Box.Font, Vector2.new(math.huge, math.huge)).X
                    local currentCursorPos = Box.Position.X.Offset + width
                    if currentCursorPos < PADDING then
                        Box.Position = UDim2.fromOffset(PADDING-width, 0)
                    elseif currentCursorPos > reveal - PADDING - 1 then
                        Box.Position = UDim2.fromOffset(reveal-width-PADDING-1, 0)
                    end
                end
            end
        end
        task.spawn(Update)
        Box:GetPropertyChangedSignal("Text"):Connect(Update)
        Box:GetPropertyChangedSignal("CursorPosition"):Connect(Update)
        Box.FocusLost:Connect(Update)
        Box.Focused:Connect(Update)
        Blank = Groupbox:AddBlank(5, Textbox.Visible)
        task.delay(0.1, Textbox.UpdateColors, Textbox)
        Textbox:Display()
        Groupbox:Resize()
        Textbox.Default = Textbox.Value
        table.insert(Groupbox.Elements, Textbox)
        Options[Idx] = Textbox
        return Textbox
    end
    function BaseGroupboxFuncs:AddToggle(Idx, Info)
        assert(Info.Text, string.format("AddInput (IDX: %s): Missing `Text` string.", tostring(Idx)))
        local Toggle = {
            Value = Info.Default or false;
            Type = "Toggle";
            Visible = if typeof(Info.Visible) == "boolean" then Info.Visible else true;
            Disabled = if typeof(Info.Disabled) == "boolean" then Info.Disabled else false;
            Risky = if typeof(Info.Risky) == "boolean" then Info.Risky else false;
            OriginalText = Info.Text; Text = Info.Text;
            Callback = Info.Callback or function(Value) end;
            Addons = {};
        }
        local Blank
        local Tooltip
        local Groupbox = self
        local Container = Groupbox.Container
        local ToggleContainer = Library:Create("Frame", {
            BackgroundTransparency = 1;
            Size = UDim2.new(1, -4, 0, 13);
            Visible = Toggle.Visible;
            ZIndex = 5;
            Parent = Container;
        })
        local ToggleOuter = Library:Create("Frame", {
            BackgroundColor3 = Color3.new(0, 0, 0);
            BorderColor3 = Color3.new(0, 0, 0);
            Size = UDim2.new(0, 13, 0, 13);
            Visible = Toggle.Visible;
            ZIndex = 5;
            Parent = ToggleContainer;
        })
        Library:AddToRegistry(ToggleOuter, {
            BorderColor3 = "Black";
        })
        local ToggleInner = Library:Create("Frame", {
            BackgroundColor3 = Library.MainColor;
            BorderColor3 = Library.OutlineColor;
            BorderMode = Enum.BorderMode.Inset;
            Size = UDim2.new(1, 0, 1, 0);
            ZIndex = 6;
            Parent = ToggleOuter;
        })
        Library:AddToRegistry(ToggleInner, {
            BackgroundColor3 = "MainColor";
            BorderColor3 = "OutlineColor";
        })
        local ToggleLabel = Library:CreateLabel({
            Size = UDim2.new(1, -19, 0, 11);
            Position = UDim2.new(0, 19, 0, 0);
            TextSize = 14;
            Text = Info.Text;
            TextXAlignment = Enum.TextXAlignment.Left;
            ZIndex = 6;
            Parent = ToggleContainer;
            RichText = true;
        })
        Library:Create("UIListLayout", {
            Padding = UDim.new(0, 4);
            FillDirection = Enum.FillDirection.Horizontal;
            HorizontalAlignment = Enum.HorizontalAlignment.Right;
            SortOrder = Enum.SortOrder.LayoutOrder;
            Parent = ToggleLabel;
        })
        local ToggleRegion = Library:Create("Frame", {
            BackgroundTransparency = 1;
            Size = UDim2.new(0, 170, 1, 0);
            ZIndex = 8;
            Parent = ToggleOuter;
        })
        Library:OnHighlight(ToggleRegion, ToggleOuter,
            { BorderColor3 = "AccentColor" },
            { BorderColor3 = "Black" },
            function()
                if Toggle.Disabled then
                    return false
                end
                for _, Addon in next, Toggle.Addons do
                    if Library:MouseIsOverFrame(Addon.DisplayFrame) then return false end
                end
                return true
            end
        )
        function Toggle:UpdateColors()
            Toggle:Display()
        end
        if typeof(Info.Tooltip) == "string" or typeof(Info.DisabledTooltip) == "string" then
            Tooltip = Library:AddToolTip(Info.Tooltip, Info.DisabledTooltip, ToggleRegion)
            Tooltip.Disabled = Toggle.Disabled
        end
        function Toggle:Display()
            if Toggle.Disabled then
                ToggleLabel.TextColor3 = Library.DisabledTextColor
                ToggleInner.BackgroundColor3 = Toggle.Value and Library.DisabledAccentColor or Library.MainColor
                ToggleInner.BorderColor3 = Library.DisabledOutlineColor
                Library.RegistryMap[ToggleInner].Properties.BackgroundColor3 = Toggle.Value and "DisabledAccentColor" or "MainColor"
                Library.RegistryMap[ToggleInner].Properties.BorderColor3 = "DisabledOutlineColor"
                Library.RegistryMap[ToggleLabel].Properties.TextColor3 = "DisabledTextColor"
                return
            end
            ToggleLabel.TextColor3 = Toggle.Risky and Library.RiskColor or Color3.new(1, 1, 1)
            ToggleInner.BackgroundColor3 = Toggle.Value and Library.AccentColor or Library.MainColor
            ToggleInner.BorderColor3 = Toggle.Value and Library.AccentColorDark or Library.OutlineColor
            Library.RegistryMap[ToggleInner].Properties.BackgroundColor3 = Toggle.Value and "AccentColor" or "MainColor"
            Library.RegistryMap[ToggleInner].Properties.BorderColor3 = Toggle.Value and "AccentColorDark" or "OutlineColor"
            Library.RegistryMap[ToggleLabel].Properties.TextColor3 = Toggle.Risky and "RiskColor" or nil
        end
        function Toggle:OnChanged(Func)
            Toggle.Changed = Func
        end
        function Toggle:SetValue(Bool)
            if Toggle.Disabled then
                return
            end
            Bool = (not not Bool)
            Toggle.Value = Bool
            Toggle:Display()
            for _, Addon in next, Toggle.Addons do
                if Addon.Type == "KeyPicker" and Addon.SyncToggleState then
                    Addon.Toggled = Bool
                    Addon:Update()
                end
            end
            if not Toggle.Disabled then
                Library:SafeCallback(Toggle.Callback, Toggle.Value)
                Library:SafeCallback(Toggle.Changed, Toggle.Value)
            end
            Library:UpdateDependencyBoxes()
            Library:UpdateDependencyGroupboxes()
        end
        function Toggle:SetVisible(Visibility)
            Toggle.Visible = Visibility
            ToggleOuter.Visible = Toggle.Visible
            if Blank then Blank.Visible = Toggle.Visible end
            Groupbox:Resize()
        end
        function Toggle:SetDisabled(Disabled)
            Toggle.Disabled = Disabled
            if Tooltip then
                Tooltip.Disabled = Disabled
            end
            Toggle:Display()
        end
        function Toggle:SetText(Text)
            if typeof(Text) == "string" then
                Toggle.Text = Text
                ToggleLabel.Text = Toggle.Text
            end
        end
        ToggleRegion.InputBegan:Connect(function(Input)
            if Toggle.Disabled then
                return
            end
            if (Input.UserInputType == Enum.UserInputType.MouseButton1 and not Library:MouseIsOverOpenedFrame()) or Input.UserInputType == Enum.UserInputType.Touch then
                for _, Addon in next, Toggle.Addons do
                    if Library:MouseIsOverFrame(Addon.DisplayFrame) then return end
                end
                Toggle:SetValue(not Toggle.Value)
                Library:AttemptSave()
            end
        end)
        if Toggle.Risky == true then
            Library:RemoveFromRegistry(ToggleLabel)
            ToggleLabel.TextColor3 = Library.RiskColor
            Library:AddToRegistry(ToggleLabel, { TextColor3 = "RiskColor" })
        end
        Toggle:Display()
        Blank = Groupbox:AddBlank(Info.BlankSize or 5 + 2, Toggle.Visible)
        Groupbox:Resize()
        Toggle.TextLabel = ToggleLabel
        Toggle.Container = Container
        setmetatable(Toggle, BaseAddons)
        Toggle.Default = Toggle.Value
        table.insert(Groupbox.Elements, Toggle)
        Toggles[Idx] = Toggle
        Library:UpdateDependencyBoxes()
        Library:UpdateDependencyGroupboxes()
        return Toggle
    end
    function BaseGroupboxFuncs:AddSlider(Idx, Info)
        assert(Info.Default,    string.format("AddSlider (IDX: %s): Missing default value.", tostring(Idx)))
        assert(Info.Text,       string.format("AddSlider (IDX: %s): Missing slider text.", tostring(Idx)))
        assert(Info.Min,        string.format("AddSlider (IDX: %s): Missing minimum value.", tostring(Idx)))
        assert(Info.Max,        string.format("AddSlider (IDX: %s): Missing maximum value.", tostring(Idx)))
        assert(Info.Rounding,   string.format("AddSlider (IDX: %s): Missing rounding value.", tostring(Idx)))
        local Slider = {
            Value = Info.Default;
            Min = Info.Min;
            Max = Info.Max;
            Rounding = Info.Rounding;
            MaxSize = 232;
            Type = "Slider";
            Visible = if typeof(Info.Visible) == "boolean" then Info.Visible else true;
            Disabled = if typeof(Info.Disabled) == "boolean" then Info.Disabled else false;
            OriginalText = Info.Text; Text = Info.Text;
            Prefix = typeof(Info.Prefix) == "string" and Info.Prefix or "";
            Suffix = typeof(Info.Suffix) == "string" and Info.Suffix or "";
            Callback = Info.Callback or function(Value) end;
        }
        local Blanks = {}
        local SliderText = nil
        local Groupbox = self
        local Container = Groupbox.Container
        local Tooltip
        if not Info.Compact then
            SliderText = Library:CreateLabel({
                Size = UDim2.new(1, 0, 0, 10);
                TextSize = 14;
                Text = Info.Text;
                TextXAlignment = Enum.TextXAlignment.Left;
                TextYAlignment = Enum.TextYAlignment.Bottom;
                Visible = Slider.Visible;
                ZIndex = 5;
                Parent = Container;
                RichText = true;
            })
            table.insert(Blanks, Groupbox:AddBlank(3, Slider.Visible))
        end
        local SliderOuter = Library:Create("Frame", {
            BackgroundColor3 = Color3.new(0, 0, 0);
            BorderColor3 = Color3.new(0, 0, 0);
            Size = UDim2.new(1, -4, 0, 13);
            Visible = Slider.Visible;
            ZIndex = 5;
            Parent = Container;
        })
        SliderOuter:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
            Slider.MaxSize = SliderOuter.AbsoluteSize.X - 2
        end)
        Library:AddToRegistry(SliderOuter, {
            BorderColor3 = "Black";
        })
        local SliderInner = Library:Create("Frame", {
            BackgroundColor3 = Library.MainColor;
            BorderColor3 = Library.OutlineColor;
            BorderMode = Enum.BorderMode.Inset;
            Size = UDim2.new(1, 0, 1, 0);
            ZIndex = 6;
            Parent = SliderOuter;
        })
        Library:AddToRegistry(SliderInner, {
            BackgroundColor3 = "MainColor";
            BorderColor3 = "OutlineColor";
        })
        local Fill = Library:Create("Frame", {
            BackgroundColor3 = Library.AccentColor;
            BorderColor3 = Library.AccentColorDark;
            Size = UDim2.new(0, 0, 1, 0);
            ZIndex = 7;
            Parent = SliderInner;
        })
        Library:AddToRegistry(Fill, {
            BackgroundColor3 = "AccentColor";
            BorderColor3 = "AccentColorDark";
        })
        local HideBorderRight = Library:Create("Frame", {
            BackgroundColor3 = Library.AccentColor;
            BorderSizePixel = 0;
            Position = UDim2.new(1, 0, 0, 0);
            Size = UDim2.new(0, 1, 1, 0);
            ZIndex = 8;
            Parent = Fill;
        })
        Library:AddToRegistry(HideBorderRight, {
            BackgroundColor3 = "AccentColor";
        })
        local DisplayLabel = Library:CreateLabel({
            Size = UDim2.new(1, 0, 1, 0);
            TextSize = 14;
            Text = "Infinite";
            ZIndex = 9;
            Parent = SliderInner;
            RichText = true;
        })
        Library:OnHighlight(SliderOuter, SliderOuter,
            { BorderColor3 = "AccentColor" },
            { BorderColor3 = "Black" },
            function()
                return not Slider.Disabled
            end
        )
        if typeof(Info.Tooltip) == "string" or typeof(Info.DisabledTooltip) == "string" then
            Tooltip = Library:AddToolTip(Info.Tooltip, Info.DisabledTooltip, SliderOuter)
            Tooltip.Disabled = Slider.Disabled
        end
        function Slider:UpdateColors()
            if SliderText then
                SliderText.TextColor3 = Slider.Disabled and Library.DisabledAccentColor or Color3.new(1, 1, 1)
            end
            DisplayLabel.TextColor3 = Slider.Disabled and Library.DisabledAccentColor or Color3.new(1, 1, 1)
            HideBorderRight.BackgroundColor3 = Slider.Disabled and Library.DisabledAccentColor or Library.AccentColor
            Fill.BackgroundColor3 = Slider.Disabled and Library.DisabledAccentColor or Library.AccentColor
            Fill.BorderColor3 = Slider.Disabled and Library.DisabledOutlineColor or Library.AccentColorDark
            Library.RegistryMap[HideBorderRight].Properties.BackgroundColor3 = Slider.Disabled and "DisabledAccentColor" or "AccentColor"
            Library.RegistryMap[Fill].Properties.BackgroundColor3 = Slider.Disabled and "DisabledAccentColor" or "AccentColor"
            Library.RegistryMap[Fill].Properties.BorderColor3 = Slider.Disabled and "DisabledOutlineColor" or "AccentColorDark"
        end
        function Slider:Display()
            local CustomDisplayText = nil
            if Info.FormatDisplayValue then
                CustomDisplayText = Info.FormatDisplayValue(Slider, Slider.Value)
            end
            if CustomDisplayText then
                DisplayLabel.Text = tostring(CustomDisplayText)
            else
                local FormattedValue = (Slider.Value == 0 or Slider.Value == -0) and "0" or tostring(Slider.Value)
                if Info.Compact then
                    DisplayLabel.Text = string.format("%s: %s%s%s", Slider.Text, Slider.Prefix, FormattedValue, Slider.Suffix)
                elseif Info.HideMax then
                    DisplayLabel.Text = string.format("%s%s%s", Slider.Prefix, FormattedValue, Slider.Suffix)
                else
                    DisplayLabel.Text = string.format("%s%s%s/%s%s%s",
                        Slider.Prefix, FormattedValue, Slider.Suffix,
                        Slider.Prefix, tostring(Slider.Max), Slider.Suffix)
                end
            end
            local X = Library:MapValue(Slider.Value, Slider.Min, Slider.Max, 0, 1)
            Fill.Size = UDim2.new(X, 0, 1, 0)
            HideBorderRight.Visible = not (X == 1 or X == 0)
        end
        function Slider:OnChanged(Func)
            Slider.Changed = Func
        end
        local function Round(Value)
            if Slider.Rounding == 0 then
                return math.floor(Value)
            end
            return tonumber(string.format("%." .. Slider.Rounding .. "f", Value))
        end
        function Slider:GetValueFromXScale(X)
            return Round(Library:MapValue(X, 0, 1, Slider.Min, Slider.Max))
        end
        function Slider:SetMax(Value)
            assert(Value > Slider.Min, "Max value cannot be less than the current min value.")
            Slider.Value = math.clamp(Slider.Value, Slider.Min, Value)
            Slider.Max = Value
            Slider:Display()
        end
        function Slider:SetMin(Value)
            assert(Value < Slider.Max, "Min value cannot be greater than the current max value.")
            Slider.Value = math.clamp(Slider.Value, Value, Slider.Max)
            Slider.Min = Value
            Slider:Display()
        end
        function Slider:SetValue(Str)
            if Slider.Disabled then
                return
            end
            local Num = tonumber(Str)
            if (not Num) then
                return
            end
            Num = math.clamp(Num, Slider.Min, Slider.Max)
            Slider.Value = Num
            Slider:Display()
            if not Slider.Disabled then
                Library:SafeCallback(Slider.Callback, Slider.Value)
                Library:SafeCallback(Slider.Changed, Slider.Value)
            end
        end
        function Slider:SetVisible(Visibility)
            Slider.Visible = Visibility
            if SliderText then SliderText.Visible = Slider.Visible end
            SliderOuter.Visible = Slider.Visible
            for _, Blank in pairs(Blanks) do
                Blank.Visible = Slider.Visible
            end
            Groupbox:Resize()
        end
        function Slider:SetDisabled(Disabled)
            Slider.Disabled = Disabled
            if Tooltip then
                Tooltip.Disabled = Disabled
            end
            Slider:UpdateColors()
        end
        function Slider:SetText(Text)
            if typeof(Text) == "string" then
                Slider.Text = Text
                if SliderText then SliderText.Text = Slider.Text end
                Slider:Display()
            end
        end
        function Slider:SetPrefix(Prefix)
            if typeof(Prefix) == "string" then
                Slider.Prefix = Prefix
                Slider:Display()
            end
        end
        function Slider:SetSuffix(Suffix)
            if typeof(Suffix) == "string" then
                Slider.Suffix = Suffix
                Slider:Display()
            end
        end
        SliderInner.InputBegan:Connect(function(Input)
            if Slider.Disabled then
                return
            end
            if (Input.UserInputType == Enum.UserInputType.MouseButton1 and not Library:MouseIsOverOpenedFrame()) or Input.UserInputType == Enum.UserInputType.Touch then
                if Library.IsMobile then
                    Library.CanDrag = false
                end
                local Sides = {}
                if Library.Window then
                    Sides = Library.Window.Tabs[Library.ActiveTab]:GetSides()
                end
                for _, Side in pairs(Sides) do
                    if typeof(Side) == "Instance" then
                        if Side:IsA("ScrollingFrame") then
                            Side.ScrollingEnabled = false
                        end
                    end
                end
                local mPos = Mouse.X
                local gPos = Fill.AbsoluteSize.X
                local Diff = mPos - (Fill.AbsolutePosition.X + gPos)
                while InputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1 or Enum.UserInputType.Touch) do
                    local nMPos = Mouse.X
                    local nXOffset = math.clamp(gPos + (nMPos - mPos) + Diff, 0, Slider.MaxSize)
                    local nXScale = Library:MapValue(nXOffset, 0, Slider.MaxSize, 0, 1)
                    local nValue = Slider:GetValueFromXScale(nXScale)
                    local OldValue = Slider.Value
                    Slider.Value = nValue
                    Slider:Display()
                    if nValue ~= OldValue then
                        Library:SafeCallback(Slider.Callback, Slider.Value)
                        Library:SafeCallback(Slider.Changed, Slider.Value)
                    end
                    RunService.RenderStepped:Wait()
                end
                if Library.IsMobile then
                    Library.CanDrag = true
                end
                for _, Side in pairs(Sides) do
                    if typeof(Side) == "Instance" then
                        if Side:IsA("ScrollingFrame") then
                            Side.ScrollingEnabled = true
                        end
                    end
                end
                Library:AttemptSave()
            end
        end)
        task.delay(0.1, Slider.UpdateColors, Slider)
        Slider:Display()
        table.insert(Blanks, Groupbox:AddBlank(Info.BlankSize or 6, Slider.Visible))
        Groupbox:Resize()
        Slider.Default = Slider.Value
        table.insert(Groupbox.Elements, Slider)
        Options[Idx] = Slider
        return Slider
    end
    function BaseGroupboxFuncs:AddDropdown(Idx, Info)
        Info.ReturnInstanceInstead = if typeof(Info.ReturnInstanceInstead) == "boolean" then Info.ReturnInstanceInstead else false
        if Info.SpecialType == "Player" then
            Info.ExcludeLocalPlayer = if typeof(Info.ExcludeLocalPlayer) == "boolean" then Info.ExcludeLocalPlayer else false
            Info.Values = GetPlayers(Info.ExcludeLocalPlayer, Info.ReturnInstanceInstead)
            Info.AllowNull = true
        elseif Info.SpecialType == "Team" then
            Info.Values = GetTeams(Info.ReturnInstanceInstead)
            Info.AllowNull = true
        end
        assert(Info.Values, string.format("AddDropdown (IDX: %s): Missing dropdown value list.", tostring(Idx)))
        if not (Info.AllowNull or Info.Default) then
            Info.Default = 1
            warn(string.format("AddDropdown (IDX: %s): Missing default value, selected the first index instead. Pass `AllowNull` as true if this was intentional.", tostring(Idx)))
        end
        Info.Searchable = if typeof(Info.Searchable) == "boolean" then Info.Searchable else false
        Info.FormatDisplayValue = if typeof(Info.FormatDisplayValue) == "function" then Info.FormatDisplayValue else nil
        Info.FormatListValue = if typeof(Info.FormatListValue) == "function" then Info.FormatListValue else nil
        if (not Info.Text) then
            Info.Compact = true
        end
        local Dropdown = {
            Values = Info.Values;
            Value = Info.Multi and {};
            DisabledValues = Info.DisabledValues or {};
            Multi = Info.Multi;
            Type = "Dropdown";
            SpecialType = Info.SpecialType;
            Visible = if typeof(Info.Visible) == "boolean" then Info.Visible else true;
            Disabled = if typeof(Info.Disabled) == "boolean" then Info.Disabled else false;
            Callback = Info.Callback or function(Value) end;
            Changed = Info.Changed or function(Value) end;
            OriginalText = Info.Text; Text = Info.Text;
            ExcludeLocalPlayer = Info.ExcludeLocalPlayer;
            ReturnInstanceInstead = Info.ReturnInstanceInstead;
        }
        local DropdownLabel
        local Blank
        local CompactBlank
        local Tooltip
        local Groupbox = self
        local Container = Groupbox.Container
        local RelativeOffset = 0
        if not Info.Compact then
            DropdownLabel = Library:CreateLabel({
                Size = UDim2.new(1, 0, 0, 10);
                TextSize = 14;
                Text = Info.Text;
                TextXAlignment = Enum.TextXAlignment.Left;
                TextYAlignment = Enum.TextYAlignment.Bottom;
                Visible = Dropdown.Visible;
                ZIndex = 5;
                Parent = Container;
                RichText = true;
            })
            CompactBlank = Groupbox:AddBlank(3, Dropdown.Visible)
        end
        for _, Element in next, Container:GetChildren() do
            if not Element:IsA("UIListLayout") then
                RelativeOffset = RelativeOffset + Element.Size.Y.Offset
            end
        end
        local DropdownOuter = Library:Create("Frame", {
            BackgroundColor3 = Color3.new(0, 0, 0);
            BorderColor3 = Color3.new(0, 0, 0);
            Size = UDim2.new(1, -4, 0, 20);
            Visible = Dropdown.Visible;
            ZIndex = 5;
            Parent = Container;
        })
        Library:AddToRegistry(DropdownOuter, {
            BorderColor3 = "Black";
        })
        local DropdownInner = Library:Create("Frame", {
            BackgroundColor3 = Library.MainColor;
            BorderColor3 = Library.OutlineColor;
            BorderMode = Enum.BorderMode.Inset;
            Size = UDim2.new(1, 0, 1, 0);
            ZIndex = 6;
            Parent = DropdownOuter;
        })
        Library:AddToRegistry(DropdownInner, {
            BackgroundColor3 = "MainColor";
            BorderColor3 = "OutlineColor";
        })
        Library:Create("UIGradient", {
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
                ColorSequenceKeypoint.new(1, Color3.fromRGB(212, 212, 212))
            });
            Rotation = 90;
            Parent = DropdownInner;
        })
        local DropdownInnerSearch
        if Info.Searchable then
            DropdownInnerSearch = Library:Create("TextBox", {
                BackgroundTransparency = 1;
                Visible = false;
                Position = UDim2.new(0, 5, 0, 0);
                Size = UDim2.new(0.9, -5, 1, 0);
                Font = Library.Font;
                PlaceholderColor3 = Color3.fromRGB(190, 190, 190);
                PlaceholderText = "Search...";
                Text = "";
                TextColor3 = Library.FontColor;
                TextSize = 14;
                TextStrokeTransparency = 0;
                TextXAlignment = Enum.TextXAlignment.Left;
                ClearTextOnFocus = false;
                ZIndex = 7;
                Parent = DropdownOuter;
            })
            Library:ApplyTextStroke(DropdownInnerSearch)
            Library:AddToRegistry(DropdownInnerSearch, {
                TextColor3 = "FontColor";
            })
        end
        local DropdownArrow = Library:Create("ImageLabel", {
            AnchorPoint = Vector2.new(0, 0.5);
            BackgroundTransparency = 1;
            Position = UDim2.new(1, -16, 0.5, 0);
            Size = UDim2.new(0, 12, 0, 12);
            Image = CustomImageManager.GetAsset("DropdownArrow");
            ZIndex = 8;
            Parent = DropdownInner;
        })
        local ItemList = Library:CreateLabel({
            Position = UDim2.new(0, 5, 0, 0);
            Size = UDim2.new(1, -5, 1, 0);
            TextSize = 14;
            Text = "--";
            TextXAlignment = Enum.TextXAlignment.Left;
            TextWrapped = false;
            TextTruncate = Enum.TextTruncate.AtEnd;
            RichText = true;
            ZIndex = 7;
            Parent = DropdownInner;
        })
        Library:OnHighlight(DropdownOuter, DropdownOuter,
            { BorderColor3 = "AccentColor" },
            { BorderColor3 = "Black" },
            function()
                return not Dropdown.Disabled
            end
        )
        if typeof(Info.Tooltip) == "string" or typeof(Info.DisabledTooltip) == "string" then
            Tooltip = Library:AddToolTip(Info.Tooltip, Info.DisabledTooltip, DropdownOuter)
            Tooltip.Disabled = Dropdown.Disabled
        end
        local MAX_DROPDOWN_ITEMS = if typeof(Info.MaxVisibleDropdownItems) == "number" then math.clamp(Info.MaxVisibleDropdownItems, 4, 16) else 8
        local ListOuter = Library:Create("Frame", {
            BackgroundColor3 = Color3.new(0, 0, 0);
            BorderColor3 = Color3.new(0, 0, 0);
            ZIndex = 20;
            Visible = false;
            Parent = ScreenGui;
        })
        local function RecalculateListPosition()
            ListOuter.Position = UDim2.fromOffset(DropdownOuter.AbsolutePosition.X, DropdownOuter.AbsolutePosition.Y + DropdownOuter.Size.Y.Offset + 1)
        end
        local function RecalculateListSize(YSize)
            local Y = YSize or math.clamp(GetTableSize(Dropdown.Values) * (20 * DPIScale), 0, MAX_DROPDOWN_ITEMS * (20 * DPIScale)) + 1
            ListOuter.Size = UDim2.fromOffset(DropdownOuter.AbsoluteSize.X + 0.5, Y)
        end
        RecalculateListPosition()
        RecalculateListSize()
        DropdownOuter:GetPropertyChangedSignal("AbsolutePosition"):Connect(RecalculateListPosition)
        local ListInner = Library:Create("Frame", {
            BackgroundColor3 = Library.MainColor;
            BorderColor3 = Library.OutlineColor;
            BorderMode = Enum.BorderMode.Inset;
            BorderSizePixel = 0;
            Size = UDim2.new(1, 0, 1, 0);
            ZIndex = 21;
            Parent = ListOuter;
        })
        Library:AddToRegistry(ListInner, {
            BackgroundColor3 = "MainColor";
            BorderColor3 = "OutlineColor";
        })
        local Scrolling = Library:Create("ScrollingFrame", {
            BackgroundTransparency = 1;
            BorderSizePixel = 0;
            CanvasSize = UDim2.new(0, 0, 0, 0);
            Size = UDim2.new(1, 0, 1, 0);
            ZIndex = 21;
            Parent = ListInner;
            TopImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
            BottomImage = "rbxasset://textures/ui/Scroll/scroll-middle.png",
            ScrollBarThickness = 3,
            ScrollBarImageColor3 = Library.AccentColor,
        })
        Library:AddToRegistry(Scrolling, {
            ScrollBarImageColor3 = "AccentColor"
        })
        Library:Create("UIListLayout", {
            Padding = UDim.new(0, 0);
            FillDirection = Enum.FillDirection.Vertical;
            SortOrder = Enum.SortOrder.LayoutOrder;
            Parent = Scrolling;
        })
        function Dropdown:UpdateColors()
            if DropdownLabel then
                DropdownLabel.TextColor3 = Dropdown.Disabled and Library.DisabledAccentColor or Color3.new(1, 1, 1)
            end
            ItemList.TextColor3 = Dropdown.Disabled and Library.DisabledAccentColor or Color3.new(1, 1, 1)
            DropdownArrow.ImageColor3 = Dropdown.Disabled and Library.DisabledAccentColor or Color3.new(1, 1, 1)
        end
        function Dropdown:Display()
            local Values = Dropdown.Values
            local Str = ""
            if Info.Multi then
                for Idx, Value in next, Values do
                    if Dropdown.Value[Value] then
                        Str = Str .. tostring(Info.FormatDisplayValue and Info.FormatDisplayValue(Value) or Value) .. ", "
                    end
                end
                Str = Str:sub(1, #Str - 2)
                ItemList.Text = (Str == "" and "--" or Str)
            else
                if not Dropdown.Value then
                    ItemList.Text = "--"
                    return
                end
                ItemList.Text = tostring(Info.FormatDisplayValue and Info.FormatDisplayValue(Dropdown.Value) or Dropdown.Value)
            end
        end
        function Dropdown:GetActiveValues()
            if Info.Multi then
                local T = {}
                for Value, Bool in next, Dropdown.Value do
                    table.insert(T, Value)
                end
                return T
            else
                return Dropdown.Value and 1 or 0
            end
        end
        function Dropdown:BuildDropdownList()
            local Values = Dropdown.Values
            local DisabledValues = Dropdown.DisabledValues
            local Buttons = {}
            for _, Element in next, Scrolling:GetChildren() do
                if not Element:IsA("UIListLayout") then
                    Element:Destroy()
                end
            end
            local Count = 0
            for Idx, Value in next, Values do
                local StringValue = tostring(Info.FormatListValue and Info.FormatListValue(Value) or Value)
                if Info.Searchable and not string.lower(StringValue):match(string.lower(DropdownInnerSearch.Text)) then
                    continue
                end
                local IsDisabled = table.find(DisabledValues, StringValue)
                local Table = {}
                Count = Count + 1
                local Button = Library:Create("TextButton", {
                    AutoButtonColor = false,
                    BackgroundColor3 = Library.MainColor;
                    BorderColor3 = Library.OutlineColor;
                    BorderMode = Enum.BorderMode.Middle;
                    Size = UDim2.new(1, -1, 0, 20);
                    Text = "";
                    ZIndex = 23;
                    Parent = Scrolling;
                })
                Library:AddToRegistry(Button, {
                    BackgroundColor3 = "MainColor";
                    BorderColor3 = "OutlineColor";
                })
                local ButtonLabel = Library:CreateLabel({
                    Active = false;
                    Size = UDim2.new(1, -6, 1, 0);
                    Position = UDim2.new(0, 6, 0, 0);
                    TextSize = 14;
                    Text = Info.FormatDisplayValue and tostring(Info.FormatDisplayValue(StringValue)) or StringValue;
                    TextXAlignment = Enum.TextXAlignment.Left;
                    RichText = true;
                    ZIndex = 25;
                    Parent = Button;
                })
                Library:OnHighlight(Button, Button,
                    { BorderColor3 = IsDisabled and "DisabledAccentColor" or "AccentColor", ZIndex = 24 },
                    { BorderColor3 = "OutlineColor", ZIndex = 23 }
                )
                local Selected
                if Info.Multi then
                    Selected = Dropdown.Value[Value]
                else
                    Selected = Dropdown.Value == Value
                end
                function Table:UpdateButton()
                    if Info.Multi then
                        Selected = Dropdown.Value[Value]
                    else
                        Selected = Dropdown.Value == Value
                    end
                    ButtonLabel.TextColor3 = Selected and Library.AccentColor or (IsDisabled and Library.DisabledAccentColor or Library.FontColor)
                    Library.RegistryMap[ButtonLabel].Properties.TextColor3 = Selected and "AccentColor" or (IsDisabled and "DisabledAccentColor" or "FontColor")
                end
                if not IsDisabled then
                    Button.MouseButton1Click:Connect(function(Input)
                        local Try = not Selected
                        if Dropdown:GetActiveValues() == 1 and (not Try) and (not Info.AllowNull) then
                        else
                            if Info.Multi then
                                Selected = Try
                                if Selected then
                                    Dropdown.Value[Value] = true
                                else
                                    Dropdown.Value[Value] = nil
                                end
                            else
                                Selected = Try
                                if Selected then
                                    Dropdown.Value = Value
                                else
                                    Dropdown.Value = nil
                                end
                                for _, OtherButton in next, Buttons do
                                    OtherButton:UpdateButton()
                                end
                            end
                            Table:UpdateButton()
                            Dropdown:Display()
                            Library:UpdateDependencyBoxes()
                            Library:UpdateDependencyGroupboxes()
                            Library:SafeCallback(Dropdown.Callback, Dropdown.Value)
                            Library:SafeCallback(Dropdown.Changed, Dropdown.Value)
                            Library:AttemptSave()
                        end
                    end)
                end
                Table:UpdateButton()
                Dropdown:Display()
                Buttons[Button] = Table
            end
            Scrolling.CanvasSize = UDim2.fromOffset(0, (Count * (20 * DPIScale)) + 1)
            Scrolling.Visible = false
            Scrolling.Visible = true
            local Y = math.clamp(Count * (20 * DPIScale), 0, MAX_DROPDOWN_ITEMS * (20 * DPIScale)) + 1
            RecalculateListSize(Y)
        end
        function Dropdown:SetValues(NewValues)
            if NewValues then
                Dropdown.Values = NewValues
            end
            Dropdown:BuildDropdownList()
        end
        function Dropdown:AddValues(NewValues)
            if typeof(NewValues) == "table" then
                for _, val in pairs(NewValues) do
                    table.insert(Dropdown.Values, val)
                end
            elseif typeof(NewValues) == "string" then
                table.insert(Dropdown.Values, NewValues)
            else
                return
            end
            Dropdown:BuildDropdownList()
        end
        function Dropdown:SetDisabledValues(NewValues)
            if NewValues then
                Dropdown.DisabledValues = NewValues
            end
            Dropdown:BuildDropdownList()
        end
        function Dropdown:AddDisabledValues(DisabledValues)
            if typeof(DisabledValues) == "table" then
                for _, val in pairs(DisabledValues) do
                    table.insert(Dropdown.DisabledValues, val)
                end
            elseif typeof(DisabledValues) == "string" then
                table.insert(Dropdown.DisabledValues, DisabledValues)
            else
                return
            end
            Dropdown:BuildDropdownList()
        end
        function Dropdown:SetVisible(Visibility)
            Dropdown.Visible = Visibility
            DropdownOuter.Visible = Dropdown.Visible
            if DropdownLabel then DropdownLabel.Visible = Dropdown.Visible end
            if Blank then Blank.Visible = Dropdown.Visible end
            if CompactBlank then CompactBlank.Visible = Dropdown.Visible end
            if not Dropdown.Visible then Dropdown:CloseDropdown() end
            Groupbox:Resize()
        end
        function Dropdown:SetDisabled(Disabled)
            Dropdown.Disabled = Disabled
            if Tooltip then
                Tooltip.Disabled = Disabled
            end
            if Disabled then
                Dropdown:CloseDropdown()
            end
            Dropdown:Display()
            Dropdown:UpdateColors()
        end
        function Dropdown:OpenDropdown()
            if Dropdown.Disabled then
                return
            end
            if Library.IsMobile then
                Library.CanDrag = false
            end
            if Info.Searchable then
                ItemList.Visible = false
                DropdownInnerSearch.Text = ""
                DropdownInnerSearch.Visible = true
            end
            ListOuter.Visible = true
            Library.OpenedFrames[ListOuter] = true
            DropdownArrow.Rotation = 180
            RecalculateListSize()
        end
        function Dropdown:CloseDropdown()
            if Library.IsMobile then
                Library.CanDrag = true
            end
            if Info.Searchable then
                DropdownInnerSearch.Text = ""
                DropdownInnerSearch.Visible = false
                ItemList.Visible = true
            end
            ListOuter.Visible = false
            Library.OpenedFrames[ListOuter] = nil
            DropdownArrow.Rotation = 0
        end
        function Dropdown:OnChanged(Func)
            Dropdown.Changed = Func
        end
        function Dropdown:SetValue(Value)
            if Dropdown.Multi then
                local Table = {}
                for Val, Active in pairs(Value or {}) do
                    if typeof(Active) ~= "boolean" then
                        Table[Active] = true
                    elseif Active and table.find(Dropdown.Values, Val) then
                        Table[Val] = true
                    end
                end
                Dropdown.Value = Table
            else
                if table.find(Dropdown.Values, Value) then
                    Dropdown.Value = Value
                elseif not Value then
                    Dropdown.Value = nil
                end
            end
            Dropdown:BuildDropdownList()
            if not Dropdown.Disabled then
                Library:SafeCallback(Dropdown.Callback, Dropdown.Value)
                Library:SafeCallback(Dropdown.Changed, Dropdown.Value)
            end
        end
        function Dropdown:SetText(Text)
            if typeof(Text) == "string" then
                if Info.Compact then Info.Compact = false end
                Dropdown.Text = Text
                if DropdownLabel then DropdownLabel.Text = Dropdown.Text end
                Dropdown:Display()
            end
        end
        DropdownOuter.InputBegan:Connect(function(Input)
            if Dropdown.Disabled then
                return
            end
            if (Input.UserInputType == Enum.UserInputType.MouseButton1 and not Library:MouseIsOverOpenedFrame()) or Input.UserInputType == Enum.UserInputType.Touch then
                if ListOuter.Visible then
                    Dropdown:CloseDropdown()
                else
                    Dropdown:OpenDropdown()
                end
            end
        end)
        if Info.Searchable then
            DropdownInnerSearch:GetPropertyChangedSignal("Text"):Connect(function()
                Dropdown:BuildDropdownList()
            end)
        end
        InputService.InputBegan:Connect(function(Input)
            if Dropdown.Disabled then
                return
            end
            if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
                local AbsPos, AbsSize = ListOuter.AbsolutePosition, ListOuter.AbsoluteSize
                if Mouse.X < AbsPos.X or Mouse.X > AbsPos.X + AbsSize.X
                    or Mouse.Y < (AbsPos.Y - (20 * DPIScale) - 1) or Mouse.Y > AbsPos.Y + AbsSize.Y then
                    Dropdown:CloseDropdown()
                end
            end
        end)
        Dropdown:BuildDropdownList()
        Dropdown:Display()
        local Defaults = {}
        if typeof(Info.Default) == "string" then
            local DefaultIdx = table.find(Dropdown.Values, Info.Default)
            if DefaultIdx then
                table.insert(Defaults, DefaultIdx)
            end
        elseif typeof(Info.Default) == "table" then
            for _, Value in next, Info.Default do
                local DefaultIdx = table.find(Dropdown.Values, Value)
                if DefaultIdx then
                    table.insert(Defaults, DefaultIdx)
                end
            end
        elseif typeof(Info.Default) == "number" and Dropdown.Values[Info.Default] ~= nil then
            table.insert(Defaults, Info.Default)
        end
        if next(Defaults) then
            for i = 1, #Defaults do
                local Index = Defaults[i]
                if Info.Multi then
                    Dropdown.Value[Dropdown.Values[Index]] = true
                else
                    Dropdown.Value = Dropdown.Values[Index]
                end
                if (not Info.Multi) then break end
            end
            Dropdown:BuildDropdownList()
            Dropdown:Display()
        end
        task.delay(0.1, Dropdown.UpdateColors, Dropdown)
        Blank = Groupbox:AddBlank(Info.BlankSize or 5, Dropdown.Visible)
        Groupbox:Resize()
        Dropdown.Default = Defaults
        Dropdown.DefaultValues = Dropdown.Values
        table.insert(Groupbox.Elements, Dropdown)
        Options[Idx] = Dropdown
        return Dropdown
    end
    function BaseGroupboxFuncs:AddViewport(Idx, Info)
        local Dragging, Pinching = false, false
        local LastMousePos, LastPinchDist = nil, 0
        local Viewport = {
            Object = if Info.Clone then Info.Object:Clone() else Info.Object,
            Camera = if not Info.Camera then Instance.new("Camera") else Info.Camera,
            Interactive = Info.Interactive,
            AutoFocus = Info.AutoFocus,
            Height = if typeof(Info.Height) == "number" and Info.Height > 0 then Info.Height else 200,
            Visible = Info.Visible,
            Type = "Viewport",
        }
        assert(
            typeof(Viewport.Object) == "Instance" and (Viewport.Object:IsA("BasePart") or Viewport.Object:IsA("Model")),
            "Instance must be a BasePart or Model."
        )
        assert(
            typeof(Viewport.Camera) == "Instance" and Viewport.Camera:IsA("Camera"),
            "Camera must be a valid Camera instance."
        )
        local function GetModelSize(model)
            if model:IsA("BasePart") then
                return model.Size
            end
            return select(2, model:GetBoundingBox())
        end
        local function FocusCamera()
            local ModelSize = GetModelSize(Viewport.Object)
            local MaxExtent = math.max(ModelSize.X, ModelSize.Y, ModelSize.Z)
            local CameraDistance = MaxExtent * 2
            local ModelPosition = Viewport.Object:GetPivot().Position
            Viewport.Camera.CFrame =
                CFrame.new(ModelPosition + Vector3.new(0, MaxExtent / 2, CameraDistance), ModelPosition)
        end
        local Blank = nil
        local Groupbox = self
        local Container = Groupbox.Container
        local Holder = Library:Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, -4, 0, Info.Height),
            Visible = Viewport.Visible,
            Parent = Container,
        })
        local Box = Library:Create("Frame", {
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            BorderSizePixel = 1,
            BorderMode = Enum.BorderMode.Inset,
            Size = UDim2.fromScale(1, 1),
            ZIndex = 6,
            Parent = Holder,
        })
        Library:AddToRegistry(Box, {
            BackgroundColor3 = "MainColor";
            BorderColor3 = "OutlineColor";
        })
        Library:Create("UIPadding", {
            PaddingBottom = UDim.new(0, 3),
            PaddingLeft = UDim.new(0, 8),
            PaddingRight = UDim.new(0, 8),
            PaddingTop = UDim.new(0, 4),
            Parent = Box,
        })
        local ViewportFrame = Library:Create("ViewportFrame", {
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            Parent = Box,
            CurrentCamera = Viewport.Camera,
            Active = Viewport.Interactive,
            ZIndex = 7
        })
        ViewportFrame.MouseEnter:Connect(function()
            if not Viewport.Interactive then
                return
            end
            for _, Side in pairs(Library.Window.Tabs[Library.ActiveTab]:GetSides()) do
                if typeof(Side) == "Instance" then
                    if Side:IsA("ScrollingFrame") then
                        Side.ScrollingEnabled = false
                    end
                end
            end
        end)
        ViewportFrame.MouseLeave:Connect(function()
            if not Viewport.Interactive then
                return
            end
            for _, Side in pairs(Library.Window.Tabs[Library.ActiveTab]:GetSides()) do
                if typeof(Side) == "Instance" then
                    if Side:IsA("ScrollingFrame") then
                        Side.ScrollingEnabled = true
                    end
                end
            end
        end)
        ViewportFrame.InputBegan:Connect(function(input)
            if not Viewport.Interactive then
                return
            end
            if input.UserInputType == Enum.UserInputType.MouseButton2 then
                Dragging = true
                LastMousePos = input.Position
            elseif input.UserInputType == Enum.UserInputType.Touch and not Pinching then
                Dragging = true
                LastMousePos = input.Position
            end
        end)
        Library:GiveSignal(InputService.InputEnded:Connect(function(input)
            if Library.Unloaded then
                return
            end
            if not Viewport.Interactive then
                return
            end
            if input.UserInputType == Enum.UserInputType.MouseButton2 then
                Dragging = false
            elseif input.UserInputType == Enum.UserInputType.Touch then
                Dragging = false
            end
        end))
        Library:GiveSignal(InputService.InputChanged:Connect(function(input)
            if Library.Unloaded then
                return
            end
            if not Viewport.Interactive or not Dragging or Pinching then
                return
            end
            if
                input.UserInputType == Enum.UserInputType.MouseMovement
                or input.UserInputType == Enum.UserInputType.Touch
            then
                local MouseDelta = input.Position - LastMousePos
                LastMousePos = input.Position
                local Position = Viewport.Object:GetPivot().Position
                local Camera = Viewport.Camera
                local RotationY = CFrame.fromAxisAngle(Vector3.new(0, 1, 0), -MouseDelta.X * 0.01)
                Camera.CFrame = CFrame.new(Position) * RotationY * CFrame.new(-Position) * Camera.CFrame
                local RotationX = CFrame.fromAxisAngle(Camera.CFrame.RightVector, -MouseDelta.Y * 0.01)
                local PitchedCFrame = CFrame.new(Position) * RotationX * CFrame.new(-Position) * Camera.CFrame
                if PitchedCFrame.UpVector.Y > 0.1 then
                    Camera.CFrame = PitchedCFrame
                end
            end
        end))
        ViewportFrame.InputChanged:Connect(function(input)
            if not Viewport.Interactive then
                return
            end
            if input.UserInputType == Enum.UserInputType.MouseWheel then
                local ZoomAmount = input.Position.Z * 2
                Viewport.Camera.CFrame += Viewport.Camera.CFrame.LookVector * ZoomAmount
            end
        end)
        Library:GiveSignal(InputService.TouchPinch:Connect(function(touchPositions, scale, velocity, state)
            if Library.Unloaded then
                return
            end
            if not Viewport.Interactive or not Library:MouseIsOverFrame(ViewportFrame, touchPositions[1]) then
                return
            end
            if state == Enum.UserInputState.Begin then
                Pinching = true
                Dragging = false
                LastPinchDist = (touchPositions[1] - touchPositions[2]).Magnitude
            elseif state == Enum.UserInputState.Change then
                local currentDist = (touchPositions[1] - touchPositions[2]).Magnitude
                local delta = (currentDist - LastPinchDist) * 0.1
                LastPinchDist = currentDist
                Viewport.Camera.CFrame += Viewport.Camera.CFrame.LookVector * delta
            elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
                Pinching = false
            end
        end))
        Viewport.Object.Parent = ViewportFrame
        if Viewport.AutoFocus then
            FocusCamera()
        end
        function Viewport:SetObject(Object: Instance, Clone: boolean?)
            assert(Object, "Object cannot be nil.")
            if Clone then
                Object = Object:Clone()
            end
            if Viewport.Object then
                Viewport.Object:Destroy()
            end
            Viewport.Object = Object
            Viewport.Object.Parent = ViewportFrame
            Groupbox:Resize()
        end
        function Viewport:SetHeight(Height: number)
            assert(Height > 0, "Height must be greater than 0.")
            Viewport.Height = Height
            Holder.Size = UDim2.new(1, -4, 0, Viewport.Height)
            Groupbox:Resize()
        end
        function Viewport:Focus()
            if not Viewport.Object then
                return
            end
            FocusCamera()
        end
        function Viewport:SetCamera(Camera: Instance)
            assert(
                Camera and typeof(Camera) == "Instance" and Camera:IsA("Camera"),
                "Camera must be a valid Camera instance."
            )
            Viewport.Camera = Camera
            ViewportFrame.CurrentCamera = Camera
        end
        function Viewport:SetInteractive(Interactive: boolean)
            Viewport.Interactive = Interactive
            ViewportFrame.Active = Interactive
        end
        function Viewport:SetVisible(Visible: boolean)
            Viewport.Visible = Visible
            Holder.Visible = Viewport.Visible
            if Blank then Blank.Visible = Viewport.Visible end
            Groupbox:Resize()
        end
        Viewport:SetHeight(Viewport.Height)
        Blank = Groupbox:AddBlank(10, Viewport.Visible)
        Groupbox:Resize()
        Viewport.Holder = Holder
        Viewport.Container = Container
        table.insert(Groupbox.Elements, Viewport)
        Options[Idx] = Viewport
        Library:UpdateDependencyBoxes()
        Library:UpdateDependencyGroupboxes()
        return Viewport
    end
    function BaseGroupboxFuncs:AddImage(Idx, Info)
        local Image = {
            Image = Info.Image,
            Color = Info.Color,
            RectOffset = Info.RectOffset,
            RectSize = Info.RectSize,
            Height = if typeof(Info.Height) == "number" and Info.Height > 0 then Info.Height else 200,
            ScaleType = Info.ScaleType,
            Transparency = Info.Transparency,
            BackgroundTransparency = tonumber(Info.BackgroundTransparency) or 0,
            Visible = Info.Visible,
            Type = "Image",
        }
        local Blank = nil
        local Groupbox = self
        local Container = Groupbox.Container
        local Holder = Library:Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, -4, 0, Info.Height),
            Visible = Image.Visible,
            Parent = Container,
        })
        local Box = Library:Create("Frame", {
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            BorderSizePixel = 1,
            BackgroundTransparency = Image.BackgroundTransparency,
            BorderMode = Enum.BorderMode.Inset,
            Size = UDim2.fromScale(1, 1),
            ZIndex = 6,
            Parent = Holder,
        })
        Library:AddToRegistry(Box, {
            BackgroundColor3 = "MainColor";
            BorderColor3 = "OutlineColor";
        })
        Library:Create("UIPadding", {
            PaddingBottom = UDim.new(0, 3),
            PaddingLeft = UDim.new(0, 8),
            PaddingRight = UDim.new(0, 8),
            PaddingTop = UDim.new(0, 4),
            Parent = Box,
        })
        local ImageProperties = {
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            Image = Image.Image,
            ImageTransparency = Image.Transparency,
            ImageColor3 = Image.Color,
            ImageRectOffset = Image.RectOffset,
            ImageRectSize = Image.RectSize,
            ScaleType = Image.ScaleType,
            ZIndex = 7,
            Parent = Box,
        }
        local Icon = Library:GetCustomIcon(ImageProperties.Image)
        assert(Icon, "Image must be a valid Roblox asset or a valid URL or a valid lucide icon.")
        ImageProperties.Image = Icon.Url
        ImageProperties.ImageRectOffset = Icon.ImageRectOffset
        ImageProperties.ImageRectSize = Icon.ImageRectSize
        local ImageLabel = Library:Create("ImageLabel", ImageProperties)
        function Image:SetHeight(Height: number)
            assert(Height > 0, "Height must be greater than 0.")
            Image.Height = Height
            Holder.Size = UDim2.new(1, -4, 0, Image.Height)
            Groupbox:Resize()
        end
        function Image:SetImage(NewImage: string)
            assert(typeof(NewImage) == "string", "Image must be a string.")
            local Icon = Library:GetCustomIcon(NewImage)
            assert(Icon, "Image must be a valid Roblox asset or a valid URL or a valid lucide icon.")
            NewImage = Icon.Url
            Image.RectOffset = Icon.ImageRectOffset
            Image.RectSize = Icon.ImageRectSize
            ImageLabel.Image = NewImage
            Image.Image = NewImage
        end
        function Image:SetColor(Color: Color3)
            assert(typeof(Color) == "Color3", "Color must be a Color3 value.")
            ImageLabel.ImageColor3 = Color
            Image.Color = Color
        end
        function Image:SetRectOffset(RectOffset: Vector2)
            assert(typeof(RectOffset) == "Vector2", "RectOffset must be a Vector2 value.")
            ImageLabel.ImageRectOffset = RectOffset
            Image.RectOffset = RectOffset
        end
        function Image:SetRectSize(RectSize: Vector2)
            assert(typeof(RectSize) == "Vector2", "RectSize must be a Vector2 value.")
            ImageLabel.ImageRectSize = RectSize
            Image.RectSize = RectSize
        end
        function Image:SetScaleType(ScaleType: Enum.ScaleType)
            assert(
                typeof(ScaleType) == "EnumItem" and ScaleType:IsA("ScaleType"),
                "ScaleType must be a valid Enum.ScaleType."
            )
            ImageLabel.ScaleType = ScaleType
            Image.ScaleType = ScaleType
        end
        function Image:SetTransparency(Transparency: number)
            assert(typeof(Transparency) == "number", "Transparency must be a number between 0 and 1.")
            assert(Transparency >= 0 and Transparency <= 1, "Transparency must be between 0 and 1.")
            ImageLabel.ImageTransparency = Transparency
            Image.Transparency = Transparency
        end
        function Image:SetVisible(Visible: boolean)
            Image.Visible = Visible
            Holder.Visible = Image.Visible
            if Blank then Blank.Visible = Image.Visible end
            Groupbox:Resize()
        end
        Image:SetHeight(Image.Height)
        Blank = Groupbox:AddBlank(10, Image.Visible)
        Groupbox:Resize()
        Image.Holder = Holder
        Image.Container = Container
        table.insert(Groupbox.Elements, Image)
        Options[Idx] = Image
        Library:UpdateDependencyBoxes()
        Library:UpdateDependencyGroupboxes()
        return Image
    end
    function BaseGroupboxFuncs:AddVideo(Idx, Info)
        Info = Library:Validate(Info, Templates.Video)
        local Blank = nil
        local Groupbox = self
        local Container = Groupbox.Container
        local Video = {
            Video = Info.Video,
            Looped = Info.Looped,
            Playing = Info.Playing,
            Volume = Info.Volume,
            Height = Info.Height,
            Visible = Info.Visible,
            Type = "Video",
        }
        local Holder = Library:Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, -4, 0, Info.Height),
            Visible = Video.Visible,
            Parent = Container,
        })
        local Box = Library:Create("Frame", {
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.OutlineColor,
            BorderSizePixel = 1,
            BorderMode = Enum.BorderMode.Inset,
            Size = UDim2.fromScale(1, 1),
            ZIndex = 6,
            Parent = Holder,
        })
        Library:AddToRegistry(Box, {
            BackgroundColor3 = "MainColor";
            BorderColor3 = "OutlineColor";
        })
        Library:Create("UIPadding", {
            PaddingBottom = UDim.new(0, 3),
            PaddingLeft = UDim.new(0, 8),
            PaddingRight = UDim.new(0, 8),
            PaddingTop = UDim.new(0, 4),
            Parent = Box,
        })
        local VideoFrameInstance = Library:Create("VideoFrame", {
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            Video = Video.Video,
            Looped = Video.Looped,
            Volume = Video.Volume,
            ZIndex = 7,
            Parent = Box,
        })
        VideoFrameInstance.Playing = Video.Playing
        function Video:SetHeight(Height: number)
            assert(Height > 0, "Height must be greater than 0.")
            Video.Height = Height
            Holder.Size = UDim2.new(1, -4, 0, Height)
            Groupbox:Resize()
        end
        function Video:SetVideo(NewVideo: string)
            assert(typeof(NewVideo) == "string", "Video must be a string.")
            VideoFrameInstance.Video = NewVideo
            Video.Video = NewVideo
        end
        function Video:SetLooped(Looped: boolean)
            assert(typeof(Looped) == "boolean", "Looped must be a boolean.")
            VideoFrameInstance.Looped = Looped
            Video.Looped = Looped
        end
        function Video:SetVolume(Volume: number)
            assert(typeof(Volume) == "number", "Volume must be a number between 0 and 10.")
            VideoFrameInstance.Volume = Volume
            Video.Volume = Volume
        end
        function Video:SetPlaying(Playing: boolean)
            assert(typeof(Playing) == "boolean", "Playing must be a boolean.")
            VideoFrameInstance.Playing = Playing
            Video.Playing = Playing
        end
        function Video:Play()
            VideoFrameInstance.Playing = true
            Video.Playing = true
        end
        function Video:Pause()
            VideoFrameInstance.Playing = false
            Video.Playing = false
        end
        function Video:SetVisible(Visible: boolean)
            Video.Visible = Visible
            Holder.Visible = Video.Visible
            if Blank then Blank.Visible = Video.Visible end
            Groupbox:Resize()
        end
        Video:SetHeight(Video.Height)
        Blank = Groupbox:AddBlank(10, Video.Visible)
        Groupbox:Resize()
        Video.Holder = Holder
        Video.Container = Container
        Video.VideoFrame = VideoFrameInstance
        table.insert(Groupbox.Elements, Video)
        Options[Idx] = Video
        Library:UpdateDependencyBoxes()
        Library:UpdateDependencyGroupboxes()
        return Video
    end
    function BaseGroupboxFuncs:AddUIPassthrough(Idx, Info)
        Info = Library:Validate(Info, Templates.UIPassthrough)
        local Blank = nil
        local Groupbox = self
        local Container = Groupbox.Container
        assert(Info.Instance, "Instance must be provided.")
        assert(
            typeof(Info.Instance) == "Instance" and Info.Instance:IsA("GuiBase2d"),
            "Instance must inherit from GuiBase2d."
        )
        assert(typeof(Info.Height) == "number" and Info.Height > 0, "Height must be a number greater than 0.")
        local Passthrough = {
            Instance = Info.Instance,
            Height = Info.Height,
            Visible = Info.Visible,
            Type = "UIPassthrough",
        }
        local Holder = Library:Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, -4, 0, Info.Height),
            Visible = Passthrough.Visible,
            Parent = Container,
        })
        Passthrough.Instance.Parent = Holder
        pcall(function() Passthrough.Instance.ZIndex = 7 end)
        function Passthrough:SetHeight(Height: number)
            assert(typeof(Height) == "number" and Height > 0, "Height must be a number greater than 0.")
            Passthrough.Height = Height
            Holder.Size = UDim2.new(1, -4, 0, Height)
            Groupbox:Resize()
        end
        function Passthrough:SetInstance(Instance: Instance)
            assert(Instance, "Instance must be provided.")
            assert(
                typeof(Instance) == "Instance" and Instance:IsA("GuiBase2d"),
                "Instance must inherit from GuiBase2d."
            )
            if Passthrough.Instance then
                Passthrough.Instance.Parent = nil
            end
            Passthrough.Instance = Instance
            Passthrough.Instance.Parent = Holder
            pcall(function() Passthrough.Instance.ZIndex = 7 end)
        end
        function Passthrough:SetVisible(Visible: boolean)
            Passthrough.Visible = Visible
            Holder.Visible = Passthrough.Visible
            if Blank then Blank.Visible = Passthrough.Visible end
            Groupbox:Resize()
        end
        Passthrough:SetHeight(Passthrough.Height)
        Blank = Groupbox:AddBlank(10, Passthrough.Visible)
        Groupbox:Resize()
        Passthrough.Holder = Holder
        Passthrough.Container = Container
        table.insert(Groupbox.Elements, Passthrough)
        Options[Idx] = Passthrough
        Library:UpdateDependencyBoxes()
        Library:UpdateDependencyGroupboxes()
        return Passthrough
    end
    function BaseGroupboxFuncs:AddDependencyBox()
        local Depbox = {
            Elements = {};
            Dependencies = {};
            TableType = "DepBox";
        }
        local Groupbox = self
        local Container = Groupbox.Container
        local Holder = Library:Create("Frame", {
            BackgroundTransparency = 1;
            Size = UDim2.new(1, 0, 0, 0);
            Visible = false;
            Parent = Container;
        })
        local Frame = Library:Create("Frame", {
            BackgroundTransparency = 1;
            Size = UDim2.new(1, 0, 1, 0);
            Visible = true;
            Parent = Holder;
        })
        local Layout = Library:Create("UIListLayout", {
            FillDirection = Enum.FillDirection.Vertical;
            SortOrder = Enum.SortOrder.LayoutOrder;
            Parent = Frame;
        })
        function Depbox:Resize()
            Holder.Size = UDim2.new(1, 0, 0, Layout.AbsoluteContentSize.Y)
            Groupbox:Resize()
        end
        Layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
            Depbox:Resize()
        end)
        Holder:GetPropertyChangedSignal("Visible"):Connect(function()
            Depbox:Resize()
        end)
        function Depbox:Update()
            for _, Dependency in next, Depbox.Dependencies do
                local Elem = Dependency[1]
                local Value = Dependency[2]
                if if Elem.Multi then not table.find(Elem:GetActiveValues(), Value) else Elem.Value ~= Value then
                    Holder.Visible = false
                    Depbox:Resize()
                    return
                end
            end
            Holder.Visible = true
            Depbox:Resize()
        end
        function Depbox:SetupDependencies(Dependencies)
            for _, Dependency in next, Dependencies do
                assert(typeof(Dependency) == "table", "SetupDependencies: Dependency is not of type `table`.")
                assert(Dependency[1], "SetupDependencies: Dependency is missing element argument.")
                assert(Dependency[2] ~= nil, "SetupDependencies: Dependency is missing value argument.")
            end
            Depbox.Dependencies = Dependencies
            Depbox:Update()
        end
        Depbox.Container = Frame
        setmetatable(Depbox, BaseGroupbox)
        table.insert(Groupbox.Elements, Depbox)
        table.insert(Library.DependencyBoxes, Depbox)
        return Depbox
    end
    function BaseGroupboxFuncs:AddDependencyGroupbox()
        local ParentGroupbox = self
        local Tab = ParentGroupbox.Tab
        local DepGroupbox = {
            Elements = {};
            Dependencies = {};
            TableType = "DepGroupbox";
        }
        local BoxOuter = Library:Create("Frame", {
            BackgroundColor3 = Library.BackgroundColor;
            BorderColor3 = Library.OutlineColor;
            BorderMode = Enum.BorderMode.Inset;
            Size = UDim2.new(1, 0, 0, 507 + 2);
            ZIndex = 2;
            Parent = ParentGroupbox.Side == 1 and Tab.LeftSideFrame or Tab.RightSideFrame;
        })
        Library:AddToRegistry(BoxOuter, {
            BackgroundColor3 = "BackgroundColor";
            BorderColor3 = "OutlineColor";
        })
        local BoxInner = Library:Create("Frame", {
            BackgroundColor3 = Library.BackgroundColor;
            BorderColor3 = Color3.new(0, 0, 0);
            Size = UDim2.new(1, -2, 1, -2);
            Position = UDim2.new(0, 1, 0, 1);
            ZIndex = 4;
            Parent = BoxOuter;
        })
        Library:AddToRegistry(BoxInner, {
            BackgroundColor3 = "BackgroundColor";
        })
        local Highlight = Library:Create("Frame", {
            BackgroundColor3 = Library.AccentColor;
            BorderSizePixel = 0;
            Size = UDim2.new(1, 0, 0, 2);
            ZIndex = 5;
            Parent = BoxInner;
        })
        Library:AddToRegistry(Highlight, {
            BackgroundColor3 = "AccentColor";
        })
        local Container = Library:Create("Frame", {
            BackgroundTransparency = 1;
            Position = UDim2.new(0, 4, 0, 10);
            Size = UDim2.new(1, -4, 1, -10);
            ZIndex = 1;
            Parent = BoxInner;
        })
        Library:Create("UIListLayout", {
            FillDirection = Enum.FillDirection.Vertical;
            SortOrder = Enum.SortOrder.LayoutOrder;
            Parent = Container;
        })
        function DepGroupbox:Resize()
            local Size = 0
            for _, Element in next, DepGroupbox.Container:GetChildren() do
                if (not Element:IsA("UIListLayout")) and Element.Visible then
                    Size = Size + Element.Size.Y.Offset
                end
            end
            BoxOuter.Size = UDim2.new(1, 0, 0, (10 * DPIScale + Size) + 2 + 2)
        end
        function DepGroupbox:Update()
            for _, Dependency in next, DepGroupbox.Dependencies do
                local Elem = Dependency[1]
                local Value = Dependency[2]
                if if Elem.Multi then not table.find(Elem:GetActiveValues(), Value) else Elem.Value ~= Value then
                    BoxOuter.Visible = false
                    DepGroupbox:Resize()
                    return
                end
            end
            BoxOuter.Visible = true
            DepGroupbox:Resize()
        end
        function DepGroupbox:SetupDependencies(Dependencies)
            for _, Dependency in pairs(Dependencies) do
                assert(typeof(Dependency) == "table", "Dependency should be a table.")
                assert(Dependency[1] ~= nil, "Dependency is missing element.")
                assert(Dependency[2] ~= nil, "Dependency is missing expected value.")
            end
            DepGroupbox.Dependencies = Dependencies
            DepGroupbox:Update()
        end
        DepGroupbox.Container = Container
        setmetatable(DepGroupbox, BaseGroupbox)
        DepGroupbox:Resize()
        table.insert(Tab.DependencyGroupboxes, DepGroupbox)
        table.insert(Library.DependencyGroupboxes, DepGroupbox)
        return DepGroupbox
    end
    BaseGroupbox.__index = BaseGroupboxFuncs
    BaseGroupbox.__namecall = function(Table, Key, ...)
        return BaseGroupboxFuncs[Key](...)
    end
end
do
    local KeybindOuter = Library:Create("Frame", {
        AnchorPoint = Vector2.new(0, 0.5);
        BorderColor3 = Color3.new(0, 0, 0);
        Position = UDim2.new(0, 10, 0.5, 0);
        Size = UDim2.new(0, 210, 0, 20);
        Visible = false;
        ZIndex = 100;
        Parent = ScreenGui;
    })
    local KeybindInner = Library:Create("Frame", {
        BackgroundColor3 = Library.MainColor;
        BorderColor3 = Library.OutlineColor;
        BorderMode = Enum.BorderMode.Inset;
        Size = UDim2.new(1, 0, 1, 0);
        ZIndex = 101;
        Parent = KeybindOuter;
    })
    Library:AddToRegistry(KeybindInner, {
        BackgroundColor3 = "MainColor";
        BorderColor3 = "OutlineColor";
    }, true)
    local ColorFrame = Library:Create("Frame", {
        BackgroundColor3 = Library.AccentColor;
        BorderSizePixel = 0;
        Size = UDim2.new(1, 0, 0, 2);
        ZIndex = 102;
        Parent = KeybindInner;
    })
    Library:AddToRegistry(ColorFrame, {
        BackgroundColor3 = "AccentColor";
    }, true)
    local _KeybindLabel = Library:CreateLabel({
        Size = UDim2.new(1, 0, 0, 20);
        Position = UDim2.fromOffset(5, 2),
        TextXAlignment = Enum.TextXAlignment.Left,
        Text = "Keybinds";
        ZIndex = 104;
        Parent = KeybindInner;
    })
    Library:MakeDraggable(KeybindOuter)
    local KeybindContainer = Library:Create("Frame", {
        BackgroundTransparency = 1;
        Size = UDim2.new(1, 0, 1, -20);
        Position = UDim2.new(0, 0, 0, 20);
        ZIndex = 1;
        Parent = KeybindInner;
    })
    Library:Create("UIListLayout", {
        FillDirection = Enum.FillDirection.Vertical;
        SortOrder = Enum.SortOrder.LayoutOrder;
        Parent = KeybindContainer;
    })
    Library:Create("UIPadding", {
        PaddingLeft = UDim.new(0, 5),
        Parent = KeybindContainer,
    })
    Library.KeybindFrame = KeybindOuter
    Library.KeybindContainer = KeybindContainer
    Library:MakeDraggable(KeybindOuter)
end
do
    local WatermarkOuter = Library:Create("Frame", {
        BorderColor3 = Color3.new(0, 0, 0);
        Position = UDim2.new(0, 100, 0, -25);
        Size = UDim2.new(0, 213, 0, 20);
        ZIndex = 200;
        Visible = false;
        Parent = ScreenGui;
    })
    local WatermarkInner = Library:Create("Frame", {
        BackgroundColor3 = Library.MainColor;
        BorderColor3 = Library.AccentColor;
        BorderMode = Enum.BorderMode.Inset;
        Size = UDim2.new(1, 0, 1, 0);
        ZIndex = 201;
        Parent = WatermarkOuter;
    })
    Library:AddToRegistry(WatermarkInner, {
        BorderColor3 = "AccentColor";
    })
    local InnerFrame = Library:Create("Frame", {
        BackgroundColor3 = Color3.new(1, 1, 1);
        BorderSizePixel = 0;
        Position = UDim2.new(0, 1, 0, 1);
        Size = UDim2.new(1, -2, 1, -2);
        ZIndex = 202;
        Parent = WatermarkInner;
    })
    local Gradient = Library:Create("UIGradient", {
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
            ColorSequenceKeypoint.new(1, Library.MainColor),
        });
        Rotation = -90;
        Parent = InnerFrame;
    })
    Library:AddToRegistry(Gradient, {
        Color = function()
            return ColorSequence.new({
                ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
                ColorSequenceKeypoint.new(1, Library.MainColor),
            })
        end
    })
    local WatermarkLabel = Library:CreateLabel({
        Position = UDim2.new(0, 5, 0, 0);
        Size = UDim2.new(1, -4, 1, 0);
        TextSize = 14;
        TextXAlignment = Enum.TextXAlignment.Left;
        ZIndex = 203;
        Parent = InnerFrame;
    })
    Library.Watermark = WatermarkOuter
    Library.WatermarkText = WatermarkLabel
    Library:MakeDraggable(Library.Watermark)
    function Library:SetWatermarkVisibility(Bool)
        Library.Watermark.Visible = Bool
    end
    function Library:SetWatermark(Text)
        local X, Y = Library:GetTextBounds(Text, Library.Font, 14)
        Library.Watermark.Size = UDim2.new(0, X + 15, 0, (Y * 1.5) + 3)
        Library:SetWatermarkVisibility(true)
        Library.WatermarkText.Text = Text
    end
end
do
    Library.LeftNotificationArea = Library:Create("Frame", {
        BackgroundTransparency = 1;
        Position = UDim2.new(0, 0, 0, 40);
        Size = UDim2.new(0, 300, 0, 200);
        ZIndex = 11000;
        Parent = ScreenGui;
    })
    Library:Create("UIListLayout", {
        Padding = UDim.new(0, 4);
        FillDirection = Enum.FillDirection.Vertical;
        SortOrder = Enum.SortOrder.LayoutOrder;
        Parent = Library.LeftNotificationArea;
    })
    Library.RightNotificationArea = Library:Create("Frame", {
        AnchorPoint = Vector2.new(1, 0);
        BackgroundTransparency = 1;
        Position = UDim2.new(1, 0, 0, 40);
        Size = UDim2.new(0, 300, 0, 200);
        ZIndex = 11000;
        Parent = ScreenGui;
    })
    Library:Create("UIListLayout", {
        Padding = UDim.new(0, 4);
        FillDirection = Enum.FillDirection.Vertical;
        HorizontalAlignment = Enum.HorizontalAlignment.Right;
        SortOrder = Enum.SortOrder.LayoutOrder;
        Parent = Library.RightNotificationArea;
    })
    function Library:SetNotifySide(Side: string)
        Library.NotifySide = Side
    end
    function Library:Notify(...)
        local Data = {}
        local Info = select(1, ...)
        if typeof(Info) == "table" then
            Data.Title = Info.Title and tostring(Info.Title) or ""
            Data.Description = tostring(Info.Description)
            Data.Time = Info.Time or 5
            Data.SoundId = Info.SoundId
            Data.Steps = Info.Steps
            Data.Persist = Info.Persist
            Data.Icon = Info.Icon
            Data.IconColor = Info.IconColor
        else
            Data.Title = ""
            Data.Description = tostring(Info)
            Data.Time = select(2, ...) or 5
            Data.SoundId = select(3, ...)
        end
        Data.Destroyed = false
        local DeletedInstance = false
        local DeleteConnection = nil
        if typeof(Data.Time) == "Instance" then
            DeleteConnection = Data.Time.Destroying:Connect(function()
                DeletedInstance = true
                DeleteConnection:Disconnect()
                DeleteConnection = nil
            end)
        end
        local Side = string.lower(Library.NotifySide)
        local XSize, YSize = Library:GetTextBounds(Data.Description, Library.Font, 14)
        YSize = YSize + 7
        local NotifyOuter = Library:Create("Frame", {
            BorderColor3 = Color3.new(0, 0, 0);
            Size = UDim2.new(0, 0, 0, YSize);
            ClipsDescendants = true;
            ZIndex = 11000;
            Visible = false;
            Name = "Notif";
            Parent = Side == "left" and Library.LeftNotificationArea or Library.RightNotificationArea;
        })
        local NotifyInner = Library:Create("Frame", {
            BackgroundColor3 = Library.MainColor;
            BorderColor3 = Library.OutlineColor;
            BorderMode = Enum.BorderMode.Inset;
            Size = UDim2.new(1, 0, 1, 0);
            ZIndex = 11001;
            Parent = NotifyOuter;
        })
        Library:AddToRegistry(NotifyInner, {
            BackgroundColor3 = "MainColor";
            BorderColor3 = "OutlineColor";
        }, true)
        local InnerFrame = Library:Create("Frame", {
            BackgroundColor3 = Color3.new(1, 1, 1);
            BorderSizePixel = 0;
            Position = UDim2.new(0, 1, 0, 1);
            Size = UDim2.new(1, -2, 1, -2);
            ZIndex = 11002;
            Parent = NotifyInner;
        })
        local Gradient = Library:Create("UIGradient", {
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
                ColorSequenceKeypoint.new(1, Library.MainColor),
            });
            Rotation = -90;
            Parent = InnerFrame;
        })
        Library:AddToRegistry(Gradient, {
            Color = function()
                return ColorSequence.new({
                    ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
                    ColorSequenceKeypoint.new(1, Library.MainColor),
                })
            end
        })
        local ExtraWidth = 0
        local TextPosition = Side == "left" and UDim2.new(0, 4, 0, 0) or UDim2.new(1, -4, 0, 0)
        local TextSizeOffsetX = -4
        local TextSizeOffsetY = 0
        local IconLabel
        if Data.Icon then
            local ParsedIcon = Library:GetCustomIcon(Data.Icon)
            if ParsedIcon then
                ExtraWidth = ExtraWidth + 20
                TextSizeOffsetX = TextSizeOffsetX - 20
                TextSizeOffsetY = TextSizeOffsetY - 2
                if Side == "left" then
                    TextPosition = UDim2.new(0, 24, 0, 0)
                end
                IconLabel = Library:Create("ImageLabel", {
                    BackgroundTransparency = 1,
                    AnchorPoint = Vector2.new(0, 0.5),
                    Position = if Side == "left" then UDim2.new(0, 6, 0.5, 0) else UDim2.new(0, 4, 0.5, 0),
                    Size = UDim2.fromOffset(14, 14),
                    Image = ParsedIcon.Url,
                    ImageColor3 = Data.IconColor or Library.FontColor,
                    ImageRectOffset = ParsedIcon.ImageRectOffset,
                    ImageRectSize = ParsedIcon.ImageRectSize,
                    ZIndex = 11004,
                    Parent = InnerFrame,
                })
                if not Data.IconColor then
                    Library:AddToRegistry(IconLabel, {
                        ImageColor3 = "FontColor";
                    }, true)
                end
                if Side == "right" then
                    TextPosition = UDim2.new(1, -8, 0, 0)
                end
            end
        end
        local NotifyLabel = Library:CreateLabel({
            AnchorPoint = Side == "left" and Vector2.new(0, 0) or Vector2.new(1, 0);
            Position = TextPosition;
            Size = UDim2.new(1, TextSizeOffsetX, 1, TextSizeOffsetY);
            Text = (Data.Title == "" and "" or "[" .. Data.Title .. "] ") .. tostring(Data.Description);
            TextXAlignment = Side == "left" and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right;
            TextSize = 14;
            ZIndex = 11003;
            RichText = true;
            Parent = InnerFrame;
        })
        local SideColor = Library:Create("Frame", {
            AnchorPoint = Side == "left" and Vector2.new(0, 0) or Vector2.new(1, 0);
            Position = Side == "left" and UDim2.new(0, -1, 0, -1) or UDim2.new(1, -1, 0, -1);
            BackgroundColor3 = Library.AccentColor;
            BorderSizePixel = 0;
            Size = UDim2.new(0, 3, 1, 2);
            ZIndex = 11004;
            Parent = NotifyOuter;
        })
        Library:AddToRegistry(SideColor, {
            BackgroundColor3 = "AccentColor";
        }, true)
        function Data:Resize()
            XSize, YSize = Library:GetTextBounds(NotifyLabel.Text, Library.Font, 14)
            YSize = YSize + 7
            pcall(NotifyOuter.TweenSize, NotifyOuter, UDim2.new(0, XSize * DPIScale + 8 + 4 + ExtraWidth, 0, YSize), "Out", "Quad", 0.4, true)
        end
        function Data:ChangeTitle(NewText)
            NewText = NewText == nil and "" or tostring(NewText)
            Data.Title = NewText
            NotifyLabel.Text = (Data.Title == "" and "" or "[" .. Data.Title .. "] ") .. tostring(Data.Description)
            Data:Resize()
        end
        function Data:ChangeDescription(NewText)
            if NewText == nil then return end
            NewText = tostring(NewText)
            Data.Description = NewText
            NotifyLabel.Text = (Data.Title == "" and "" or "[" .. Data.Title .. "] ") .. tostring(Data.Description)
            Data:Resize()
        end
        function Data:ChangeStep(...)
        end
        function Data:Destroy()
            Data.Destroyed = true
            if typeof(Data.Time) == "Instance" then
                pcall(Data.Time.Destroy, Data.Time)
            end
            if DeleteConnection then
                DeleteConnection:Disconnect()
            end
            pcall(NotifyOuter.TweenSize, NotifyOuter, UDim2.new(0, 0, 0, YSize), "Out", "Quad", 0.4, true)
            task.wait(0.4)
            NotifyOuter:Destroy()
        end
        Data:Resize()
        if Data.SoundId then
            Library:Create("Sound", {
                SoundId = "rbxassetid://" .. tostring(Data.SoundId):gsub("rbxassetid://", "");
                Volume = 3;
                PlayOnRemove = true;
                Parent = game:GetService("SoundService");
            }):Destroy()
        end
        NotifyOuter.Visible = true
        pcall(NotifyOuter.TweenSize, NotifyOuter, UDim2.new(0, XSize * DPIScale + 8 + 4 + ExtraWidth, 0, YSize), "Out", "Quad", 0.4, true)
        task.delay(0.4, function()
            if Data.Persist then
                return
            elseif typeof(Data.Time) == "Instance" then
                repeat
                    task.wait()
                until DeletedInstance or Data.Destroyed
            else
                task.wait(Data.Time or 5)
            end
            if not Data.Destroyed then
                Data:Destroy()
            end
        end)
        return Data
    end
end
function Library:CreateWindow(...)
    local Arguments = { ... }
    local WindowInfo = Templates.Window
    if typeof(Arguments[1]) == "table" then
        WindowInfo = Library:Validate(Arguments[1], Templates.Window)
    else
        WindowInfo = Library:Validate({
            Title = Arguments[1],
            AutoShow = Arguments[2] or false
        }, Templates.Window)
    end
    local ViewportSize: Vector2 = workspace.CurrentCamera.ViewportSize
    if RunService:IsStudio() and ViewportSize.X <= 5 and ViewportSize.Y <= 5 then
        repeat
            ViewportSize = workspace.CurrentCamera.ViewportSize
            task.wait()
        until ViewportSize.X > 5 and ViewportSize.Y > 5
    end
    if WindowInfo.Size == UDim2.fromOffset(0, 0) then
        WindowInfo.Size = if Library.IsMobile then UDim2.fromOffset(550, math.clamp(ViewportSize.Y - 35, 200, 600)) else UDim2.fromOffset(550, 600)
    end
    Library.NotifySide = WindowInfo.NotifySide
    Library.ShowCustomCursor = WindowInfo.ShowCustomCursor
    if WindowInfo.TabPadding <= 0 then WindowInfo.TabPadding = 1 end
    if WindowInfo.Center then WindowInfo.Position = UDim2.new(0.5, -WindowInfo.Size.X.Offset / 2, 0.5, -WindowInfo.Size.Y.Offset / 2) end
    local Window = {
        Tabs = {};
        OriginalTitle = WindowInfo.Title;
        Title = WindowInfo.Title;
    }
    local Outer = Library:Create("Frame", {
        AnchorPoint = WindowInfo.AnchorPoint;
        BackgroundColor3 = Color3.new(0, 0, 0);
        BorderSizePixel = 0;
        Position = WindowInfo.Position;
        Size = WindowInfo.Size;
        Visible = false;
        ZIndex = 1;
        Parent = ScreenGui;
        Name = "Window";
    })
    LibraryMainOuterFrame = Outer
    Library:MakeDraggable(Outer, 25, true)
    if WindowInfo.Resizable then Library:MakeResizable(Outer, Library.MinSize) end
    local Inner = Library:Create("Frame", {
        BackgroundColor3 = Library.MainColor;
        BorderColor3 = Library.AccentColor;
        BorderMode = Enum.BorderMode.Inset;
        Position = UDim2.new(0, 1, 0, 1);
        Size = UDim2.new(1, -2, 1, -2);
        ZIndex = 1;
        Parent = Outer;
    })
    Library:AddToRegistry(Inner, {
        BackgroundColor3 = "MainColor";
        BorderColor3 = "AccentColor";
    })
    local WindowLabel = Library:CreateLabel({
        Position = UDim2.new(0, 7, 0, 0);
        Size = UDim2.new(0, 0, 0, 25);
        Text = WindowInfo.Title or "";
        TextXAlignment = Enum.TextXAlignment.Left;
        ZIndex = 1;
        Parent = Inner;
    })
    local MainSectionOuter = Library:Create("Frame", {
        BackgroundColor3 = Library.BackgroundColor;
        BorderColor3 = Library.OutlineColor;
        Position = UDim2.new(0, 8, 0, 25);
        Size = UDim2.new(1, -16, 1, -33);
        ZIndex = 1;
        Parent = Inner;
    })
    Library:AddToRegistry(MainSectionOuter, {
        BackgroundColor3 = "BackgroundColor";
        BorderColor3 = "OutlineColor";
    })
    local MainSectionInner = Library:Create("Frame", {
        BackgroundColor3 = Library.BackgroundColor;
        BorderColor3 = Color3.new(0, 0, 0);
        BorderMode = Enum.BorderMode.Inset;
        Position = UDim2.new(0, 0, 0, 0);
        Size = UDim2.new(1, 0, 1, 0);
        ZIndex = 1;
        Parent = MainSectionOuter;
    })
    Library:AddToRegistry(MainSectionInner, {
        BackgroundColor3 = "BackgroundColor";
    })
    local TabArea = Library:Create("ScrollingFrame", {
        ScrollingDirection = Enum.ScrollingDirection.X;
        CanvasSize = UDim2.new(0, 0, 2, 0);
        HorizontalScrollBarInset = Enum.ScrollBarInset.Always;
        AutomaticCanvasSize = Enum.AutomaticSize.XY;
        ScrollBarThickness = 0;
        BackgroundTransparency = 1;
        Position = UDim2.new(0, 8 - WindowInfo.TabPadding, 0, 4);
        Size = UDim2.new(1, -10, 0, 26);
        ZIndex = 1;
        Parent = MainSectionInner;
    })
    local TabListLayout = Library:Create("UIListLayout", {
        Padding = UDim.new(0, WindowInfo.TabPadding);
        FillDirection = Enum.FillDirection.Horizontal;
        SortOrder = Enum.SortOrder.LayoutOrder;
        VerticalAlignment = Enum.VerticalAlignment.Center;
        Parent = TabArea;
    })
    Library:Create("Frame", {
        BackgroundColor3 = Library.BackgroundColor;
        BorderColor3 = Library.OutlineColor;
        Size = UDim2.new(0, 0, 0, 0);
        LayoutOrder = -1;
        BackgroundTransparency = 1;
        ZIndex = 1;
        Parent = TabArea;
    })
    Library:Create("Frame", {
        BackgroundColor3 = Library.BackgroundColor;
        BorderColor3 = Library.OutlineColor;
        Size = UDim2.new(0, 0, 0, 0);
        LayoutOrder = 9999999;
        BackgroundTransparency = 1;
        ZIndex = 1;
        Parent = TabArea;
    })
    local TabContainer = Library:Create("Frame", {
        BackgroundColor3 = Library.MainColor;
        BorderColor3 = Library.OutlineColor;
        Position = UDim2.new(0, 8, 0, 30);
        Size = UDim2.new(1, -16, 1, -38);
        ZIndex = 2;
        Parent = MainSectionInner;
    })
    local InnerVideoBackground = Library:Create("VideoFrame", {
        BackgroundColor3 = Library.MainColor;
        BorderMode = Enum.BorderMode.Inset;
        BorderSizePixel = 0;
        Position = UDim2.new(0, 1, 0, 1);
        Size = UDim2.new(1, -2, 1, -2);
        ZIndex = 2;
        Visible = false;
        Volume = 0;
        Looped = true;
        Parent = TabContainer;
    })
    Library.InnerVideoBackground = InnerVideoBackground
    local BackgroundImage = Library:Create("ImageLabel", {
        Image = "";
        Position = UDim2.fromScale(0, 0);
        Size = UDim2.fromScale(1, 1);
        ScaleType = Enum.ScaleType.Stretch;
        ZIndex = 2;
        BackgroundTransparency = 1;
        ImageTransparency = 0.75;
        Parent = TabContainer;
        Visible = false;
    })
    Library:AddToRegistry(TabContainer, {
        BackgroundColor3 = "MainColor";
        BorderColor3 = "OutlineColor";
    })
    function Window:SetWindowTitle(Title)
        if typeof(Title) == "string" then
            Window.Title = Title
            WindowLabel.Text = Window.Title
        end
    end
    function Window:SetBackgroundImage(NewImage)
        if tonumber(NewImage) then
            NewImage = "rbxassetid://" .. NewImage
        end
        assert(typeof(NewImage) == "string", "Image must be a string.")
        local Icon = Library:GetCustomIcon(NewImage)
        if not Icon then
            BackgroundImage.Visible = false
            return
        end
        assert(Icon, "Image must be a valid Roblox asset or a valid URL or a valid lucide icon.")
        BackgroundImage.Image = Icon.Url
        BackgroundImage.ImageRectOffset = Icon.ImageRectOffset
        BackgroundImage.ImageRectSize = Icon.ImageRectSize
        BackgroundImage.Visible = true
    end
    function Window:AddDialog(Idx, Info)
        assert(Info.Title, "AddDialog: Missing `Title` string.")
        assert(Info.Description, "AddDialog: Missing `Description` string.")
        local DialogFrame
        local DialogOverlay
        local DialogContainer
        local ButtonsHolder
        local FooterButtonsList = {}
        DialogOverlay = Library:Create("TextButton", {
            AutoButtonColor = false,
            BackgroundColor3 = Color3.new(0, 0, 0),
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            Text = "",
            Active = false,
            ZIndex = 9000,
            Visible = true,
            Parent = LibraryMainOuterFrame,
        })
        TweenService:Create(DialogOverlay, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            BackgroundTransparency = 0.5,
        }):Play()
        DialogFrame = Library:Create("TextButton", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundColor3 = Library.BackgroundColor,
            BorderColor3 = Color3.new(0, 0, 0),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(300, 0),
            ZIndex = 9001,
            Visible = true,
            Parent = DialogOverlay,
            AutomaticSize = Enum.AutomaticSize.Y,
            Text = "",
            AutoButtonColor = false,
        })
        local DialogInner = Library:Create("Frame", {
            BackgroundColor3 = Library.MainColor,
            BorderColor3 = Library.AccentColor,
            BorderMode = Enum.BorderMode.Inset,
            Size = UDim2.fromScale(1, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            ZIndex = 9002,
            Parent = DialogFrame,
        })
        Library:AddToRegistry(DialogFrame, {
            BackgroundColor3 = "BackgroundColor",
        })
        Library:AddToRegistry(DialogInner, {
            BackgroundColor3 = "MainColor",
            BorderColor3 = "AccentColor",
        })
        local InnerContainer = Library:Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            ZIndex = 9003,
            Parent = DialogInner,
        })
        local DialogScale = Library:Create("UIScale", {
            Scale = 0.95,
            Parent = DialogFrame,
        })
        TweenService:Create(DialogScale, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
            Scale = 1
        }):Play()
        Library:Create("UIPadding", {
            PaddingBottom = UDim.new(0, 10),
            PaddingLeft = UDim.new(0, 15),
            PaddingRight = UDim.new(0, 15),
            PaddingTop = UDim.new(0, 15),
            Parent = InnerContainer,
        })
        local _InnerListLayout = Library:Create("UIListLayout", {
            Padding = UDim.new(0, 10),
            SortOrder = Enum.SortOrder.LayoutOrder,
            Parent = InnerContainer,
        })
        local HeaderContainer = Library:Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            LayoutOrder = 1,
            ZIndex = 9003,
            Parent = InnerContainer,
        })
        Library:Create("UIListLayout", {
            Padding = UDim.new(0, 6),
            SortOrder = Enum.SortOrder.LayoutOrder,
            Parent = HeaderContainer,
        })
        Library:Create("UIPadding", {
            PaddingBottom = UDim.new(0, 5),
            Parent = HeaderContainer,
        })
        local TitleRow = Library:Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 20),
            AutomaticSize = Enum.AutomaticSize.Y,
            LayoutOrder = 1,
            ZIndex = 9003,
            Parent = HeaderContainer,
        })
        Library:Create("UIListLayout", {
            Padding = UDim.new(0, 6),
            FillDirection = Enum.FillDirection.Horizontal,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Parent = TitleRow,
        })
        local TitleLabel = Library:CreateLabel({
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 18),
            AutomaticSize = Enum.AutomaticSize.Y,
            Text = Info.Title or "Dialog",
            TextSize = 18,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 9003,
            Parent = TitleRow,
            RichText = true,
        })
        if Info.TitleColor then
            TitleLabel.TextColor3 = Info.TitleColor
        else
            Library:AddToRegistry(TitleLabel, { TextColor3 = "FontColor" })
        end
        local DescriptionLabel = Library:CreateLabel({
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 14),
            AutomaticSize = Enum.AutomaticSize.Y,
            Text = Info.Description or "Description",
            TextSize = 14,
            TextTransparency = Info.DescriptionColor and 0 or 0.2,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextWrapped = true,
            ZIndex = 9003,
            LayoutOrder = 2,
            Parent = HeaderContainer,
            RichText = true,
        })
        if Info.DescriptionColor then
            DescriptionLabel.TextColor3 = Info.DescriptionColor
        else
            Library:AddToRegistry(DescriptionLabel, { TextColor3 = "FontColor" })
        end
        DialogContainer = Library:Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            LayoutOrder = 4,
            Visible = false,
            ZIndex = 9003,
            Parent = InnerContainer,
        })
        Library:Create("UIListLayout", {
            Padding = UDim.new(0, 1),
            SortOrder = Enum.SortOrder.LayoutOrder,
            Parent = DialogContainer,
        })
        local _Sep2 = Library:Create("Frame", {
            BackgroundColor3 = Library.OutlineColor,
            BackgroundTransparency = 0,
            BorderSizePixel = 0,
            Size = UDim2.new(1, 0, 0, 1),
            LayoutOrder = 5,
            ZIndex = 9003,
            Parent = InnerContainer,
        })
        Library:AddToRegistry(_Sep2, {
            BackgroundColor3 = "OutlineColor",
        })
        ButtonsHolder = Library:Create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            LayoutOrder = 6,
            ZIndex = 9002,
            Parent = InnerContainer,
        })
        Library:Create("UIListLayout", {
            Padding = UDim.new(0, 8),
            FillDirection = Enum.FillDirection.Horizontal,
            HorizontalAlignment = Enum.HorizontalAlignment.Right,
            Wraps = true,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Parent = ButtonsHolder,
        })
        Library:Create("UIPadding", {
            PaddingTop = UDim.new(0, 0),
            Parent = ButtonsHolder,
        })
        local Dialog = {
            Elements = {},
            Container = DialogContainer,
        }
        function Dialog:Resize()
            local MaxWidth = LibraryMainOuterFrame.AbsoluteSize.X * 0.75
            local MinWidth = 400 * DPIScale
            local TotalButtonWidth = 0
            local ButtonCount = 0
            local HasButtons = false
            for _, BtnWrap in pairs(FooterButtonsList) do
                HasButtons = true
                ButtonCount = ButtonCount + 1
                TotalButtonWidth = TotalButtonWidth + BtnWrap.Container.Size.X.Offset
            end
            local TargetWidth = MinWidth
            if HasButtons then
                local RequiredWidth = TotalButtonWidth + ((ButtonCount - 1) * 8 * DPIScale) + (30 * DPIScale)
                TargetWidth = math.max(MinWidth, math.min(RequiredWidth, MaxWidth))
            end
            local DescY = select(2, Library:GetTextBounds(DescriptionLabel.Text, Library.Font, 14 * DPIScale, TargetWidth - (30 * DPIScale)))
            DescriptionLabel.Size = UDim2.new(1, 0, 0, DescY)
            local HasElements = false
            for _, v in pairs(DialogContainer:GetChildren()) do
                if not v:IsA("UIListLayout") and not v:IsA("UIPadding") then
                    HasElements = true
                    break
                end
            end
            if HasElements then
                for _, v in pairs(DialogContainer:GetDescendants()) do
                    if not v:IsA("GuiObject") then continue end
                    if v:GetAttribute("ZIndexApplied") then continue end
                    v:SetAttribute("ZIndexApplied", true)
                    v.ZIndex = v.ZIndex + 9003
                end
            end
            DialogContainer.Visible = HasElements
            ButtonsHolder.Visible = HasButtons
            _Sep2.Visible = HasButtons
            DialogFrame.Size = UDim2.fromOffset(TargetWidth, 0)
        end
        function Dialog:SetTitle(Title)
            TitleLabel.Text = Title
            Dialog:Resize()
        end
        function Dialog:SetDescription(Description)
            DescriptionLabel.Text = Description
            Dialog:Resize()
        end
        function Dialog:Dismiss()
            TweenService:Create(DialogScale, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 0.95 }):Play()
            TweenService:Create(DialogOverlay, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 }):Play()
            task.delay(0.1, function()
                DialogOverlay:Destroy()
            end)
            if Library.Dialogues then Library.Dialogues[Idx] = nil end
            Library.ActiveDialog = nil
        end
        DialogOverlay.MouseButton1Click:Connect(function()
            if Info.OutsideClickDismiss then
                Dialog:Dismiss()
            end
        end)
        function Dialog:RemoveFooterButton(ButtonIdx)
            if FooterButtonsList[ButtonIdx] then
                FooterButtonsList[ButtonIdx].Container:Destroy()
                FooterButtonsList[ButtonIdx] = nil
            end
        end
        function Dialog:SetButtonDisabled(ButtonIdx, Disabled)
            if FooterButtonsList[ButtonIdx] and type(FooterButtonsList[ButtonIdx].SetDisabled) == "function" then
                FooterButtonsList[ButtonIdx]:SetDisabled(Disabled)
            end
        end
        function Dialog:SetButtonOrder(ButtonIdx, Order)
            if FooterButtonsList[ButtonIdx] and FooterButtonsList[ButtonIdx].Container then
                FooterButtonsList[ButtonIdx].Container.LayoutOrder = Order
            end
        end
        function Dialog:AddFooterButton(ButtonIdx, ButtonInfo)
            Dialog:RemoveFooterButton(ButtonIdx)
            local WaitTime = ButtonInfo.WaitTime or 0
            local Variant = ButtonInfo.Variant or "Primary"
            local BtnInnerColor = Library.MainColor
            local BtnBorderColor = Library.OutlineColor
            local DestructiveColor = Color3.fromRGB(220, 38, 38)
            if Variant == "Primary" then
                BtnBorderColor = Library.AccentColor
            elseif Variant == "Secondary" then
                BtnInnerColor = Library.BackgroundColor
                BtnBorderColor = Library.OutlineColor
            elseif Variant == "Destructive" then
                BtnBorderColor = DestructiveColor
            elseif Variant == "Ghost" then
                BtnBorderColor = Library.MainColor
            end
            local LabelX = select(1, Library:GetTextBounds(ButtonInfo.Title or ButtonIdx, Library.Font, 14 * DPIScale))
            local BtnW = LabelX + (24 * DPIScale)
            local BtnH = 20 * DPIScale
            local ButtonContainer = Library:Create("Frame", {
                BackgroundColor3 = Color3.new(0, 0, 0),
                BorderColor3 = Color3.new(0, 0, 0),
                Size = UDim2.fromOffset(BtnW, BtnH),
                LayoutOrder = ButtonInfo.Order or 0,
                ZIndex = 9003,
                Parent = ButtonsHolder,
            })
            Library:AddToRegistry(ButtonContainer, { BorderColor3 = "Black" })
            local TextBtn = Library:Create("TextButton", {
                BackgroundColor3 = BtnInnerColor,
                BorderColor3 = BtnBorderColor,
                BorderMode = Enum.BorderMode.Inset,
                BackgroundTransparency = WaitTime > 0 and 0.5 or 0,
                Size = UDim2.new(1, 0, 1, 0),
                Text = "",
                AutoButtonColor = false,
                ZIndex = 9004,
                Parent = ButtonContainer,
            })
            if Variant == "Primary" then
                Library:AddToRegistry(TextBtn, { BackgroundColor3 = "MainColor", BorderColor3 = "AccentColor" })
            elseif Variant == "Secondary" then
                Library:AddToRegistry(TextBtn, { BackgroundColor3 = "BackgroundColor", BorderColor3 = "OutlineColor" })
            elseif Variant == "Ghost" then
                Library:AddToRegistry(TextBtn, { BackgroundColor3 = "MainColor", BorderColor3 = "MainColor" })
            end
            Library:Create("UIGradient", {
                Color = ColorSequence.new({
                    ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
                    ColorSequenceKeypoint.new(1, Color3.fromRGB(212, 212, 212)),
                }),
                Rotation = 90,
                Parent = TextBtn,
            })
            local HighlightBorderColor = Variant == "Destructive" and DestructiveColor or Library.AccentColor
            ButtonContainer.MouseEnter:Connect(function()
                ButtonContainer.BorderColor3 = HighlightBorderColor
            end)
            ButtonContainer.MouseLeave:Connect(function()
                ButtonContainer.BorderColor3 = Color3.new(0, 0, 0)
            end)
            local TextColor = Library.FontColor
            if Variant == "Destructive" then
                TextColor = Color3.new(1, 1, 1)
            end
            local BtnLabel = Library:CreateLabel({
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                Text = ButtonInfo.Title or ButtonIdx,
                TextColor3 = TextColor,
                TextTransparency = WaitTime > 0 and 0.5 or 0,
                TextSize = 14 * DPIScale,
                ZIndex = 9005,
                Parent = TextBtn,
            })
            if Variant ~= "Destructive" then
                Library:AddToRegistry(BtnLabel, { TextColor3 = "FontColor" })
            end
            local ProgressBar
            if WaitTime > 0 then
                ProgressBar = Library:Create("Frame", {
                    BackgroundColor3 = Library.AccentColor,
                    BorderSizePixel = 0,
                    Position = UDim2.new(0, 0, 1, -2),
                    Size = UDim2.new(0, 0, 0, 2),
                    ZIndex = 2,
                    Parent = TextBtn,
                })
                Library:AddToRegistry(ProgressBar, { BackgroundColor3 = "AccentColor" })
            end
            local IsActive = WaitTime <= 0
            local ButtonWrap = {
                Container = ButtonContainer,
                SetDisabled = function(self, Disabled)
                    IsActive = not Disabled
                    if Disabled then
                        TweenService:Create(TextBtn, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.5 }):Play()
                        TweenService:Create(BtnLabel, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { TextTransparency = 0.5 }):Play()
                    else
                        TweenService:Create(TextBtn, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0 }):Play()
                        TweenService:Create(BtnLabel, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { TextTransparency = 0 }):Play()
                    end
                end
            }
            TextBtn.MouseButton1Click:Connect(function()
                if not IsActive then return end
                if ButtonInfo.Callback then
                    ButtonInfo.Callback(Dialog)
                end
                if Info.AutoDismiss ~= false then
                    Dialog:Dismiss()
                end
            end)
            if WaitTime > 0 then
                TweenService:Create(ProgressBar, TweenInfo.new(WaitTime, Enum.EasingStyle.Linear), {
                    Size = UDim2.new(1, 0, 0, 2)
                }):Play()
                task.delay(WaitTime, function()
                    ButtonWrap:SetDisabled(false)
                    if ProgressBar then
                        TweenService:Create(ProgressBar, TweenInfo.new(0.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
                            BackgroundTransparency = 1
                        }):Play()
                    end
                end)
            end
            FooterButtonsList[ButtonIdx] = ButtonWrap
        end
        if Info.FooterButtons then
            for BIdx, BInfo in pairs(Info.FooterButtons) do
                if type(BIdx) == "number" and BInfo.Id then BIdx = BInfo.Id end
                Dialog:AddFooterButton(BIdx, BInfo)
            end
        end
        setmetatable(Dialog, BaseGroupbox)
        Library.Dialogues[Idx] = Dialog
        Library.ActiveDialog = Dialog
        Dialog:Resize()
        return Dialog
    end
    function Window:AddTab(Name)
        local Tab = {
            Groupboxes = {};
            Tabboxes = {};
            DependencyGroupboxes = {};
            WarningBox = {
                Bottom = false,
                IsNormal = false,
                LockSize = false,
                Visible = false,
                Title = "WARNING",
                Text = ""
            };
            OriginalName = Name;
            Name = Name;
            TableType = "Tab";
        }
        local TabButtonWidth = Library:GetTextBounds(Tab.Name, Library.Font, 16)
        local TabButton = Library:Create("Frame", {
            BackgroundColor3 = Library.BackgroundColor;
            BorderColor3 = Library.OutlineColor;
            Size = UDim2.new(0, TabButtonWidth + 8 + 4, 0.85, 0);
            ZIndex = 1;
            Parent = TabArea;
        })
        Library:AddToRegistry(TabButton, {
            BackgroundColor3 = "BackgroundColor";
            BorderColor3 = "OutlineColor";
        })
        local TabButtonLabel = Library:CreateLabel({
            Position = UDim2.new(0, 0, 0, 0);
            Size = UDim2.new(1, 0, 1, -1);
            Text = Tab.Name;
            ZIndex = 1;
            Parent = TabButton;
        })
        local Blocker = Library:Create("Frame", {
            BackgroundColor3 = Library.MainColor;
            BorderSizePixel = 0;
            Position = UDim2.new(0, 0, 1, 0);
            Size = UDim2.new(1, 0, 0, 1);
            BackgroundTransparency = 1;
            ZIndex = 3;
            Parent = TabButton;
        })
        Library:AddToRegistry(Blocker, {
            BackgroundColor3 = "MainColor";
        })
        local TabFrame = Library:Create("Frame", {
            Name = "TabFrame",
            BackgroundTransparency = 1;
            Position = UDim2.new(0, 0, 0, 0);
            Size = UDim2.new(1, 0, 1, 0);
            Visible = false;
            ZIndex = 2;
            Parent = TabContainer;
        })
        local TopBarLabelStroke
        local TopBarHighlight
        local TopBar, TopBarInner, TopBarLabel, TopBarTextLabel, TopBarScrollingFrame
do
            TopBar = Library:Create("Frame", {
                BackgroundColor3 = Library.BackgroundColor;
                BorderColor3 = Color3.fromRGB(248, 51, 51);
                BorderMode = Enum.BorderMode.Inset;
                Position = UDim2.new(0, 7, 0, 7);
                Size = UDim2.new(1, -13, 0, 0);
                ZIndex = 2;
                Parent = TabFrame;
                Visible = false;
            })
            TopBarInner = Library:Create("Frame", {
                BackgroundColor3 = Color3.fromRGB(117, 22, 17);
                BorderColor3 = Color3.new();
                Size = UDim2.new(1, -2, 1, -2);
                Position = UDim2.new(0, 1, 0, 1);
                ZIndex = 4;
                Parent = TopBar;
            })
            TopBarHighlight = Library:Create("Frame", {
                BackgroundColor3 = Color3.fromRGB(255, 75, 75);
                BorderSizePixel = 0;
                Size = UDim2.new(1, 0, 0, 2);
                ZIndex = 5;
                Parent = TopBarInner;
            })
            TopBarScrollingFrame = Library:Create("ScrollingFrame", {
                BackgroundTransparency = 1;
                BorderSizePixel = 0;
                Size = UDim2.new(1, -8, 1, 0);
                CanvasSize = UDim2.new(0, 0, 0, 0);
                AutomaticCanvasSize = Enum.AutomaticSize.Y;
                ScrollBarThickness = 3;
                ZIndex = 5;
                Parent = TopBarInner;
            })
            TopBarLabel = Library:Create("TextLabel", {
                BackgroundTransparency = 1;
                Font = Library.Font;
                TextStrokeTransparency = 0;
                RichText = true;
                Size = UDim2.new(1, 0, 0, 18);
                Position = UDim2.new(0, 4, 0, 2);
                TextSize = 14;
                Text = "Text";
                TextXAlignment = Enum.TextXAlignment.Left;
                TextColor3 = Color3.fromRGB(255, 55, 55);
                ZIndex = 5;
                Parent = TopBarScrollingFrame;
            })
            TopBarLabelStroke = Library:ApplyTextStroke(TopBarLabel)
            TopBarLabelStroke.Color = Color3.fromRGB(174, 3, 3)
            TopBarTextLabel = Library:CreateLabel({
                RichText = true;
                Position = UDim2.new(0, 4, 0, 20);
                Size = UDim2.new(1, 0, 0, 14);
                TextSize = 14;
                Text = "Text";
                TextWrapped = true,
                TextXAlignment = Enum.TextXAlignment.Left;
                TextYAlignment = Enum.TextYAlignment.Top;
                ZIndex = 5;
                Parent = TopBarScrollingFrame;
            })
            Library:Create("Frame", {
                BackgroundTransparency = 1;
                Size = UDim2.new(1, 0, 0, 5);
                Visible = true;
                ZIndex = 1;
                Parent = TopBarInner;
            })
        end
        local LeftSide = Library:Create("ScrollingFrame", {
            BackgroundTransparency = 1;
            BorderSizePixel = 0;
            Position = UDim2.new(0, 7, 0, 7);
            Size = UDim2.new(0.5, -10, 1, -14);
            CanvasSize = UDim2.new(0, 0, 0, 0);
            BottomImage = "";
            TopImage = "";
            ScrollBarThickness = 0;
            ZIndex = 2;
            Parent = TabFrame;
        })
        local RightSide = Library:Create("ScrollingFrame", {
            BackgroundTransparency = 1;
            BorderSizePixel = 0;
            Position = UDim2.new(0.5, 5, 0, 7);
            Size = UDim2.new(0.5, -10, 1, -14);
            CanvasSize = UDim2.new(0, 0, 0, 0);
            BottomImage = "";
            TopImage = "";
            ScrollBarThickness = 0;
            ZIndex = 2;
            Parent = TabFrame;
        })
        Tab.LeftSideFrame = LeftSide
        Tab.RightSideFrame = RightSide
        Library:Create("UIListLayout", {
            Padding = UDim.new(0, 8);
            FillDirection = Enum.FillDirection.Vertical;
            SortOrder = Enum.SortOrder.LayoutOrder;
            HorizontalAlignment = Enum.HorizontalAlignment.Center;
            Parent = LeftSide;
        })
        Library:Create("UIListLayout", {
            Padding = UDim.new(0, 8);
            FillDirection = Enum.FillDirection.Vertical;
            SortOrder = Enum.SortOrder.LayoutOrder;
            HorizontalAlignment = Enum.HorizontalAlignment.Center;
            Parent = RightSide;
        })
        if Library.IsMobile then
            local SidesValues = {
                ["Left"] = tick(),
                ["Right"] = tick(),
            }
            LeftSide:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
                Library.CanDrag = false
                local ChangeTick = tick()
                SidesValues.Left = ChangeTick
                task.wait(0.15)
                if SidesValues.Left == ChangeTick then
                    Library.CanDrag = true
                end
            end)
            RightSide:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
                Library.CanDrag = false
                local ChangeTick = tick()
                SidesValues.Right = ChangeTick
                task.wait(0.15)
                if SidesValues.Right == ChangeTick then
                    Library.CanDrag = true
                end
            end)
        end
        for _, Side in next, { LeftSide, RightSide } do
            Side:WaitForChild("UIListLayout"):GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
                Side.CanvasSize = UDim2.fromOffset(0, Side.UIListLayout.AbsoluteContentSize.Y)
            end)
        end
        function Tab:Resize()
            if TopBar.Visible == true then
                local MaximumSize = math.floor(TabFrame.AbsoluteSize.Y / 3.25)
                local Size = 27 + select(2, Library:GetTextBounds(TopBarTextLabel.Text, Library.Font, 14, Vector2.new(TopBarTextLabel.AbsoluteSize.X, math.huge)))
                if Tab.WarningBox.LockSize == true and Size >= MaximumSize then
                    Size = MaximumSize
                end
                if Tab.WarningBox.Bottom == true then
                    TopBar.Position = UDim2.new(0, 7, 1, -(Size + 7))
                else
                    TopBar.Position = UDim2.new(0, 7, 0, 7)
                end
                TopBar.Size = UDim2.new(1, -13, 0, Size)
                Size = Size + 10
                if TopBar.Position.Y.Offset > 0 then
                    LeftSide.Position = UDim2.new(0, 7, 0, 7 + Size)
                    LeftSide.Size = UDim2.new(0.5, -10, 1, -14 - Size)
                    RightSide.Position = UDim2.new(0.5, 5, 0, 7 + Size)
                    RightSide.Size = UDim2.new(0.5, -10, 1, -14 - Size)
                else
                    LeftSide.Position = UDim2.new(0, 7, 0, 7)
                    LeftSide.Size = UDim2.new(0.5, -10, 1, -14 - Size)
                    RightSide.Position = UDim2.new(0.5, 5, 0, 7)
                    RightSide.Size = UDim2.new(0.5, -10, 1, -14 - Size)
                end
            else
                LeftSide.Position = UDim2.new(0, 7, 0, 7)
                LeftSide.Size = UDim2.new(0.5, -10, 1, -14)
                RightSide.Position = UDim2.new(0.5, 5, 0, 7)
                RightSide.Size = UDim2.new(0.5, -10, 1, -14)
            end
        end
        function Tab:UpdateWarningBox(Info)
            if typeof(Info.Bottom) == "boolean"     then Tab.WarningBox.Bottom      = Info.Bottom end
            if typeof(Info.IsNormal) == "boolean"   then Tab.WarningBox.IsNormal      = Info.IsNormal end
            if typeof(Info.LockSize) == "boolean"   then Tab.WarningBox.LockSize    = Info.LockSize end
            if typeof(Info.Visible) == "boolean"    then Tab.WarningBox.Visible     = Info.Visible end
            if typeof(Info.Title) == "string"       then Tab.WarningBox.Title       = Info.Title end
            if typeof(Info.Text) == "string"        then Tab.WarningBox.Text        = Info.Text end
            TopBar.Visible = Tab.WarningBox.Visible
            TopBarLabel.Text = Tab.WarningBox.Title
            TopBarTextLabel.Text = Tab.WarningBox.Text
            if TopBar.Visible then Tab:Resize()
end
            TopBar.BorderColor3 = Tab.WarningBox.IsNormal == true and Color3.fromRGB(27, 42, 53) or Color3.fromRGB(248, 51, 51)
            TopBarInner.BorderColor3 = Tab.WarningBox.IsNormal == true and Library.OutlineColor or Color3.fromRGB(0, 0, 0)
            TopBarInner.BackgroundColor3 = Tab.WarningBox.IsNormal == true and Library.BackgroundColor or Color3.fromRGB(117, 22, 17)
            TopBarHighlight.BackgroundColor3 = Tab.WarningBox.IsNormal == true and Library.AccentColor or Color3.fromRGB(255, 75, 75)
            TopBarLabel.TextColor3 = Tab.WarningBox.IsNormal == true and Library.FontColor or Color3.fromRGB(255, 55, 55)
            TopBarLabelStroke.Color = Tab.WarningBox.IsNormal == true and Library.Black or Color3.fromRGB(174, 3, 3)
            if not Library.RegistryMap[TopBarInner] then Library:AddToRegistry(TopBarInner, {}) end
            if not Library.RegistryMap[TopBarHighlight] then Library:AddToRegistry(TopBarHighlight, {}) end
            if not Library.RegistryMap[TopBarLabel] then Library:AddToRegistry(TopBarLabel, {}) end
            if not Library.RegistryMap[TopBarLabelStroke] then Library:AddToRegistry(TopBarLabelStroke, {}) end
            Library.RegistryMap[TopBarInner].Properties.BorderColor3 = Tab.WarningBox.IsNormal == true and "OutlineColor" or nil
            Library.RegistryMap[TopBarInner].Properties.BackgroundColor3 = Tab.WarningBox.IsNormal == true and "BackgroundColor" or nil
            Library.RegistryMap[TopBarHighlight].Properties.BackgroundColor3 = Tab.WarningBox.IsNormal == true and "AccentColor" or nil
            Library.RegistryMap[TopBarLabel].Properties.TextColor3 = Tab.WarningBox.IsNormal == true and "FontColor" or nil
            Library.RegistryMap[TopBarLabelStroke].Properties.Color = Tab.WarningBox.IsNormal == true and "Black" or nil
        end
        function Tab:ShowTab()
            Library.ActiveTab = Name
            for _, Tab in next, Window.Tabs do
                Tab:HideTab()
            end
            Blocker.BackgroundTransparency = 0
            TabButton.BackgroundColor3 = Library.MainColor
            Library.RegistryMap[TabButton].Properties.BackgroundColor3 = "MainColor"
            TabFrame.Visible = true
            Tab:Resize()
        end
        Tab.Show = Tab.ShowTab
        function Tab:HideTab()
            Blocker.BackgroundTransparency = 1
            TabButton.BackgroundColor3 = Library.BackgroundColor
            Library.RegistryMap[TabButton].Properties.BackgroundColor3 = "BackgroundColor"
            TabFrame.Visible = false
        end
        Tab.Hide = Tab.HideTab
        function Tab:SetLayoutOrder(Position)
            TabButton.LayoutOrder = Position
            TabListLayout:ApplyLayout()
        end
        function Tab:GetSides()
            return { ["Left"] = LeftSide, ["Right"] = RightSide }
        end
        function Tab:SetName(Name)
            if typeof(Name) == "string" then
                Tab.Name = Name
                local TabButtonWidth = Library:GetTextBounds(Tab.Name, Library.Font, 16)
                TabButton.Size = UDim2.new(0, TabButtonWidth + 8 + 4, 0.85, 0)
                TabButtonLabel.Text = Tab.Name
            end
        end
        function Tab:AddGroupbox(Info)
            local Groupbox = {
                Elements = {};
                Side = Info.Side;
                Tab = Tab;
                TableType = "Groupbox";
            }
            local BoxOuter = Library:Create("Frame", {
                BackgroundColor3 = Library.BackgroundColor;
                BorderColor3 = Library.OutlineColor;
                BorderMode = Enum.BorderMode.Inset;
                Size = UDim2.new(1, 0, 0, 507 + 2);
                ZIndex = 2;
                Parent = Info.Side == 1 and LeftSide or RightSide;
            })
            Library:AddToRegistry(BoxOuter, {
                BackgroundColor3 = "BackgroundColor";
                BorderColor3 = "OutlineColor";
            })
            local BoxInner = Library:Create("Frame", {
                BackgroundColor3 = Library.BackgroundColor;
                BorderColor3 = Color3.new(0, 0, 0);
                Size = UDim2.new(1, -2, 1, -2);
                Position = UDim2.new(0, 1, 0, 1);
                ZIndex = 4;
                Parent = BoxOuter;
            })
            Library:AddToRegistry(BoxInner, {
                BackgroundColor3 = "BackgroundColor";
            })
            local Highlight = Library:Create("Frame", {
                BackgroundColor3 = Library.AccentColor;
                BorderSizePixel = 0;
                Size = UDim2.new(1, 0, 0, 2);
                ZIndex = 5;
                Parent = BoxInner;
            })
            Library:AddToRegistry(Highlight, {
                BackgroundColor3 = "AccentColor";
            })
            Library:CreateLabel({
                Size = UDim2.new(1, 0, 0, 18);
                Position = UDim2.new(0, 4, 0, 2);
                TextSize = 14;
                Text = Info.Name;
                TextXAlignment = Enum.TextXAlignment.Left;
                ZIndex = 5;
                Parent = BoxInner;
            })
            local Container = Library:Create("Frame", {
                BackgroundTransparency = 1;
                Position = UDim2.new(0, 4, 0, 20);
                Size = UDim2.new(1, -4, 1, -20);
                ZIndex = 1;
                Parent = BoxInner;
            })
            Library:Create("UIListLayout", {
                FillDirection = Enum.FillDirection.Vertical;
                SortOrder = Enum.SortOrder.LayoutOrder;
                Parent = Container;
            })
            function Groupbox:Resize()
                local Size = 0
                for _, Element in next, Groupbox.Container:GetChildren() do
                    if (not Element:IsA("UIListLayout")) and Element.Visible then
                        Size = Size + Element.Size.Y.Offset
                    end
                end
                BoxOuter.Size = UDim2.new(1, 0, 0, (20 * DPIScale + Size) + 2 + 2)
            end
            Groupbox.Container = Container
            setmetatable(Groupbox, BaseGroupbox)
            Groupbox:AddBlank(3)
            Groupbox:Resize()
            Tab.Groupboxes[Info.Name] = Groupbox
            return Groupbox
        end
        function Tab:AddLeftGroupbox(Name)
            return Tab:AddGroupbox({ Side = 1; Name = Name; })
        end
        function Tab:AddRightGroupbox(Name)
            return Tab:AddGroupbox({ Side = 2; Name = Name; })
        end
        function Tab:AddTabbox(Info)
            local Tabbox = {
                Tabs = {};
            }
            local BoxOuter = Library:Create("Frame", {
                BackgroundColor3 = Library.BackgroundColor;
                BorderColor3 = Library.OutlineColor;
                BorderMode = Enum.BorderMode.Inset;
                Size = UDim2.new(1, 0, 0, 0);
                ZIndex = 2;
                Parent = Info.Side == 1 and LeftSide or RightSide;
            })
            Library:AddToRegistry(BoxOuter, {
                BackgroundColor3 = "BackgroundColor";
                BorderColor3 = "OutlineColor";
            })
            local BoxInner = Library:Create("Frame", {
                BackgroundColor3 = Library.BackgroundColor;
                BorderColor3 = Color3.new(0, 0, 0);
                Size = UDim2.new(1, -2, 1, -2);
                Position = UDim2.new(0, 1, 0, 1);
                ZIndex = 4;
                Parent = BoxOuter;
            })
            Library:AddToRegistry(BoxInner, {
                BackgroundColor3 = "BackgroundColor";
            })
            local Highlight = Library:Create("Frame", {
                BackgroundColor3 = Library.AccentColor;
                BorderSizePixel = 0;
                Size = UDim2.new(1, 0, 0, 2);
                ZIndex = 10;
                Parent = BoxInner;
            })
            Library:AddToRegistry(Highlight, {
                BackgroundColor3 = "AccentColor";
            })
            local TabboxButtons = Library:Create("Frame", {
                BackgroundTransparency = 1;
                Position = UDim2.new(0, 0, 0, 1);
                Size = UDim2.new(1, 0, 0, 18);
                ZIndex = 5;
                Parent = BoxInner;
            })
            Library:Create("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal;
                HorizontalAlignment = Enum.HorizontalAlignment.Left;
                SortOrder = Enum.SortOrder.LayoutOrder;
                Parent = TabboxButtons;
            })
            function Tabbox:AddTab(Name)
                local Tab = {
                    Elements = {};
                    Container = nil;
                    TableType = "TabboxTab";
                }
                local Button = Library:Create("Frame", {
                    BackgroundColor3 = Library.MainColor;
                    BorderColor3 = Color3.new(0, 0, 0);
                    Size = UDim2.new(0.5, 0, 1, 0);
                    ZIndex = 6;
                    Parent = TabboxButtons;
                })
                Library:AddToRegistry(Button, {
                    BackgroundColor3 = "MainColor";
                })
                Library:CreateLabel({
                    Size = UDim2.new(1, 0, 1, 0);
                    TextSize = 14;
                    Text = Name;
                    TextXAlignment = Enum.TextXAlignment.Center;
                    ZIndex = 7;
                    Parent = Button;
                    RichText = true;
                })
                local Block = Library:Create("Frame", {
                    BackgroundColor3 = Library.BackgroundColor;
                    BorderSizePixel = 0;
                    Position = UDim2.new(0, 0, 1, 0);
                    Size = UDim2.new(1, 0, 0, 1);
                    Visible = false;
                    ZIndex = 9;
                    Parent = Button;
                })
                Library:AddToRegistry(Block, {
                    BackgroundColor3 = "BackgroundColor";
                })
                local Container = Library:Create("Frame", {
                    BackgroundTransparency = 1;
                    Position = UDim2.new(0, 4, 0, 20);
                    Size = UDim2.new(1, -4, 1, -20);
                    ZIndex = 1;
                    Visible = false;
                    Parent = BoxInner;
                })
                Library:Create("UIListLayout", {
                    FillDirection = Enum.FillDirection.Vertical;
                    SortOrder = Enum.SortOrder.LayoutOrder;
                    Parent = Container;
                })
                function Tab:Show()
                    for _, Tab in next, Tabbox.Tabs do
                        Tab:Hide()
                    end
                    Container.Visible = true
                    Block.Visible = true
                    Button.BackgroundColor3 = Library.BackgroundColor
                    Library.RegistryMap[Button].Properties.BackgroundColor3 = "BackgroundColor"
                    Tab:Resize()
                end
                function Tab:Hide()
                    Container.Visible = false
                    Block.Visible = false
                    Button.BackgroundColor3 = Library.MainColor
                    Library.RegistryMap[Button].Properties.BackgroundColor3 = "MainColor"
                end
                function Tab:Resize()
                    local TabCount = 0
                    for _, Tab in next, Tabbox.Tabs do
                        TabCount = TabCount + 1
                    end
                    for _, Button in next, TabboxButtons:GetChildren() do
                        if not Button:IsA("UIListLayout") then
                            Button.Size = UDim2.new(1 / TabCount, 0, 1, 0)
                        end
                    end
                    if (not Container.Visible) then
                        return
                    end
                    local Size = 0
                    for _, Element in next, Tab.Container:GetChildren() do
                        if (not Element:IsA("UIListLayout")) and Element.Visible then
                            Size = Size + Element.Size.Y.Offset
                        end
                    end
                    BoxOuter.Size = UDim2.new(1, 0, 0, (20 * DPIScale + Size) + 2 + 2)
                end
                Button.InputBegan:Connect(function(Input)
                    if (Input.UserInputType == Enum.UserInputType.MouseButton1 and not Library:MouseIsOverOpenedFrame()) or Input.UserInputType == Enum.UserInputType.Touch then
                        Tab:Show()
                        Tab:Resize()
                    end
                end)
                Tab.Container = Container
                Tabbox.Tabs[Name] = Tab
                setmetatable(Tab, BaseGroupbox)
                Tab:AddBlank(3)
                Tab:Resize()
                if #TabboxButtons:GetChildren() == 2 then
                    Tab:Show()
                end
                return Tab
            end
            Tab.Tabboxes[Info.Name or ""] = Tabbox
            return Tabbox
        end
        function Tab:AddLeftTabbox(Name)
            return Tab:AddTabbox({ Name = Name, Side = 1; })
        end
        function Tab:AddRightTabbox(Name)
            return Tab:AddTabbox({ Name = Name, Side = 2; })
        end
        TabButton.InputBegan:Connect(function(Input)
            if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
                Tab:ShowTab()
            end
        end)
        TopBar:GetPropertyChangedSignal("Visible"):Connect(function()
            Tab:Resize()
        end)
        Library.TotalTabs = Library.TotalTabs + 1
        if Library.TotalTabs == 1 then
            Tab:ShowTab()
        end
        Window.Tabs[Name] = Tab
        return Tab
    end
    local TransparencyCache = {}
    local Toggled = false
    local Fading = false
    function Window:Toggle(Toggling)
        if typeof(Toggling) == "boolean" and Toggling == Toggled then return end
        if Fading then return end
        local FadeTime = WindowInfo.MenuFadeTime
        Fading = true
        Toggled = (not Toggled)
        Library.Toggled = Toggled
        if WindowInfo.UnlockMouseWhileOpen then
            ModalElement.Modal = Library.Toggled
        end
        if Toggled then
            Outer.Visible = true
            if DrawingLib.drawing_replaced ~= true and IsBadDrawingLib ~= true then
                IsBadDrawingLib = not (pcall(function()
                    local Cursor = DrawingLib.new("Triangle")
                    Cursor.Thickness = 1
                    Cursor.Filled = true
                    Cursor.Visible = Library.ShowCustomCursor
                    local CursorOutline = DrawingLib.new("Triangle")
                    CursorOutline.Thickness = 1
                    CursorOutline.Filled = false
                    CursorOutline.Color = Color3.new(0, 0, 0)
                    CursorOutline.Visible = Library.ShowCustomCursor
                    local OldMouseIconState = InputService.MouseIconEnabled
                    local ShowCursorBinding = Library.ShowCursorBinding
                    pcall(function() RunService:UnbindFromRenderStep(ShowCursorBinding) end)
                    RunService:BindToRenderStep(ShowCursorBinding, Enum.RenderPriority.Camera.Value - 1, function()
                        InputService.MouseIconEnabled = not Library.ShowCustomCursor
                        local mPos = InputService:GetMouseLocation()
                        local X, Y = mPos.X, mPos.Y
                        Cursor.Color = Library.AccentColor
                        Cursor.PointA = Vector2.new(X, Y)
                        Cursor.PointB = Vector2.new(X + 16, Y + 6)
                        Cursor.PointC = Vector2.new(X + 6, Y + 16)
                        Cursor.Visible = Library.ShowCustomCursor
                        CursorOutline.PointA = Cursor.PointA
                        CursorOutline.PointB = Cursor.PointB
                        CursorOutline.PointC = Cursor.PointC
                        CursorOutline.Visible = Library.ShowCustomCursor
                        if not Toggled or (not ScreenGui or not ScreenGui.Parent) then
                            InputService.MouseIconEnabled = OldMouseIconState
                            if Cursor then Cursor:Destroy() end
                            if CursorOutline then CursorOutline:Destroy() end
                            RunService:UnbindFromRenderStep(ShowCursorBinding)
                        end
                    end)
                end))
            end
        end
        for _, Option in Options do
            task.spawn(function()
                if Option.Type == "Dropdown" then
                    Option:CloseDropdown()
                elseif Option.Type == "KeyPicker" then
                    Option:SetModePickerVisibility(false)
                elseif Option.Type == "ColorPicker" then
                    Option.ContextMenu:Hide()
                    Option:Hide()
                end
            end)
        end
        for _, Desc in next, Outer:GetDescendants() do
            local Properties = {}
            if Desc:IsA("ImageLabel") then
                table.insert(Properties, "ImageTransparency")
                table.insert(Properties, "BackgroundTransparency")
            elseif Desc:IsA("TextLabel") or Desc:IsA("TextBox") then
                table.insert(Properties, "TextTransparency")
            elseif Desc:IsA("Frame") or Desc:IsA("ScrollingFrame") then
                table.insert(Properties, "BackgroundTransparency")
            elseif Desc:IsA("UIStroke") then
                table.insert(Properties, "Transparency")
            end
            local Cache = TransparencyCache[Desc]
            if (not Cache) then
                Cache = {}
                TransparencyCache[Desc] = Cache
            end
            for _, Prop in next, Properties do
                if not Cache[Prop] then
                    Cache[Prop] = Desc[Prop]
                end
                if Cache[Prop] == 1 then
                    continue
                end
                TweenService:Create(Desc, TweenInfo.new(FadeTime, Enum.EasingStyle.Linear), { [Prop] = Toggled and Cache[Prop] or 1 }):Play()
            end
        end
        task.wait(FadeTime)
        Outer.Visible = Toggled
        Fading = false
    end
    function Library:Toggle(Toggling)
        return Window:Toggle(Toggling)
    end
    Library:GiveSignal(InputService.InputBegan:Connect(function(Input, Processed)
        if Library.Unloaded then
            return
        end
        if typeof(Library.ToggleKeybind) == "table" and Library.ToggleKeybind.Type == "KeyPicker" then
            if Input.UserInputType == Enum.UserInputType.Keyboard and Input.KeyCode.Name == Library.ToggleKeybind.Value then
                task.spawn(Library.Toggle)
            end
        elseif Input.KeyCode == Enum.KeyCode.RightControl or (Input.KeyCode == Enum.KeyCode.RightShift and (not Processed)) then
            task.spawn(Library.Toggle)
        end
    end))
    if Library.IsMobile then
        local ToggleUIOuter = Library:Create("Frame", {
            BorderColor3 = Color3.new(0, 0, 0);
            Position = UDim2.new(0.008, 0, 0.018, 0);
            Size = UDim2.new(0, 77, 0, 30);
            ZIndex = 200;
            Visible = true;
            Parent = ScreenGui;
        })
        local ToggleUIInner = Library:Create("Frame", {
            BackgroundColor3 = Library.MainColor;
            BorderColor3 = Library.AccentColor;
            BorderMode = Enum.BorderMode.Inset;
            Size = UDim2.new(1, 0, 1, 0);
            ZIndex = 201;
            Parent = ToggleUIOuter;
        })
        Library:AddToRegistry(ToggleUIInner, {
            BorderColor3 = "AccentColor";
        })
        local ToggleUIInnerFrame = Library:Create("Frame", {
            BackgroundColor3 = Color3.new(1, 1, 1);
            BorderSizePixel = 0;
            Position = UDim2.new(0, 1, 0, 1);
            Size = UDim2.new(1, -2, 1, -2);
            ZIndex = 202;
            Parent = ToggleUIInner;
        })
        local ToggleUIGradient = Library:Create("UIGradient", {
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
                ColorSequenceKeypoint.new(1, Library.MainColor),
            });
            Rotation = -90;
            Parent = ToggleUIInnerFrame;
        })
        Library:AddToRegistry(ToggleUIGradient, {
            Color = function()
                return ColorSequence.new({
                    ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
                    ColorSequenceKeypoint.new(1, Library.MainColor),
                })
            end
        })
        local ToggleUIButton = Library:Create("TextButton", {
            Position = UDim2.new(0, 5, 0, 0);
            Size = UDim2.new(1, -4, 1, 0);
            BackgroundTransparency = 1;
            Font = Library.Font;
            Text = "Toggle UI";
            TextColor3 = Library.FontColor;
            TextSize = 14;
            TextXAlignment = Enum.TextXAlignment.Left;
            TextStrokeTransparency = 0;
            ZIndex = 203;
            Parent = ToggleUIInnerFrame;
        })
        Library:MakeDraggableUsingParent(ToggleUIButton, ToggleUIOuter)
        ToggleUIButton.MouseButton1Down:Connect(function()
            Library:Toggle()
        end)
        local LockUIOuter = Library:Create("Frame", {
            BorderColor3 = Color3.new(0, 0, 0);
            Position = UDim2.new(0.008, 0, 0.075, 0);
            Size = UDim2.new(0, 77, 0, 30);
            ZIndex = 200;
            Visible = true;
            Parent = ScreenGui;
        })
        local LockUIInner = Library:Create("Frame", {
            BackgroundColor3 = Library.MainColor;
            BorderColor3 = Library.AccentColor;
            BorderMode = Enum.BorderMode.Inset;
            Size = UDim2.new(1, 0, 1, 0);
            ZIndex = 201;
            Parent = LockUIOuter;
        })
        Library:AddToRegistry(LockUIInner, {
            BorderColor3 = "AccentColor";
        })
        local LockUIInnerFrame = Library:Create("Frame", {
            BackgroundColor3 = Color3.new(1, 1, 1);
            BorderSizePixel = 0;
            Position = UDim2.new(0, 1, 0, 1);
            Size = UDim2.new(1, -2, 1, -2);
            ZIndex = 202;
            Parent = LockUIInner;
        })
        local LockUIGradient = Library:Create("UIGradient", {
            Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
                ColorSequenceKeypoint.new(1, Library.MainColor),
            });
            Rotation = -90;
            Parent = LockUIInnerFrame;
        })
        Library:AddToRegistry(LockUIGradient, {
            Color = function()
                return ColorSequence.new({
                    ColorSequenceKeypoint.new(0, Library:GetDarkerColor(Library.MainColor)),
                    ColorSequenceKeypoint.new(1, Library.MainColor),
                })
            end
        })
        local LockUIButton = Library:Create("TextButton", {
            Position = UDim2.new(0, 5, 0, 0);
            Size = UDim2.new(1, -4, 1, 0);
            BackgroundTransparency = 1;
            Font = Library.Font;
            Text = "Lock UI";
            TextColor3 = Library.FontColor;
            TextSize = 14;
            TextXAlignment = Enum.TextXAlignment.Left;
            TextStrokeTransparency = 0;
            ZIndex = 203;
            Parent = LockUIInnerFrame;
        })
        Library:MakeDraggableUsingParent(LockUIButton, LockUIOuter)
        LockUIButton.MouseButton1Down:Connect(function()
            Library.CantDragForced = not Library.CantDragForced
            LockUIButton.Text = Library.CantDragForced and "Unlock UI" or "Lock UI"
        end)
    end
    Window:SetBackgroundImage(WindowInfo.BackgroundImage or "")
    if WindowInfo.AutoShow then task.spawn(Library.Toggle) end
    Window.Holder = Outer
    Library.Window = Window
    return Window
end
local function OnPlayerChange()
    if Library.Unloaded then
        return
    end
    local PlayerList, ExcludedPlayerList = GetPlayers(false, true), GetPlayers(true, true)
    local StringPlayerList, StringExcludedPlayerList = GetPlayers(false, false), GetPlayers(true, false)
    for _, Value in next, Options do
        if Value.SetValues and Value.Type == "Dropdown" and Value.SpecialType == "Player" then
            Value:SetValues(
                if Value.ReturnInstanceInstead then
                    (if Value.ExcludeLocalPlayer then ExcludedPlayerList else PlayerList)
                else
                    (if Value.ExcludeLocalPlayer then StringExcludedPlayerList else StringPlayerList)
            )
        end
    end
end
local function OnTeamChange()
    if Library.Unloaded then
        return
    end
    local TeamList = GetTeams(false)
    local StringTeamList = GetTeams(true)
    for _, Value in next, Options do
        if Value.SetValues and Value.Type == "Dropdown" and Value.SpecialType == "Team" then
            Value:SetValues(if Value.ReturnInstanceInstead then TeamList else StringTeamList)
        end
    end
end
Library:GiveSignal(Players.PlayerAdded:Connect(OnPlayerChange))
Library:GiveSignal(Players.PlayerRemoving:Connect(OnPlayerChange))
Library:GiveSignal(Teams.ChildAdded:Connect(OnTeamChange))
Library:GiveSignal(Teams.ChildRemoved:Connect(OnTeamChange))
local RainbowStep = 0
local Hue = 0
Library:GiveSignal(RunService.RenderStepped:Connect(function(Delta)
    if Library.Unloaded then
        return
    end
    RainbowStep = RainbowStep + Delta
    if RainbowStep >= (1 / 60) then
        RainbowStep = 0
        Hue = Hue + (1 / 400)
        if Hue > 1 then
            Hue = 0
        end
        Library.CurrentRainbowHue = Hue
        Library.CurrentRainbowColor = Color3.fromHSV(Hue, 0.8, 1)
    end
end))
getgenv().Linoria = Library
if getgenv().skip_getgenv_linoria ~= true then getgenv().Library = Library end
return Library]==],
        ["addons/ThemeManager.lua"] = [==[local cloneref = (cloneref or clonereference or function(instance: any)
    return instance
end)
local clonefunction = (clonefunction or copyfunction or function(func)
    return func
end)
local httprequest = request or http_request or (http and http.request)
local getassetfunc = getcustomasset
local HttpService: HttpService = cloneref(game:GetService("HttpService"))
local isfolder, isfile, listfiles = isfolder, isfile, listfiles;
local assert = function(condition, errorMessage)
    if (not condition) then
        error(if errorMessage then errorMessage else "assert failed", 3)
    end
end
if typeof(clonefunction) == "function" then
    local
        isfolder_copy,
        isfile_copy,
        listfiles_copy = clonefunction(isfolder), clonefunction(isfile), clonefunction(listfiles)
    local isfolder_success, isfolder_error = pcall(function()
        return isfolder_copy("test" .. tostring(math.random(1000000, 9999999)))
    end)
    if isfolder_success == false or typeof(isfolder_error) ~= "boolean" then
        isfolder = function(folder)
            local success, data = pcall(isfolder_copy, folder)
            return (if success then data else false)
        end
        isfile = function(file)
            local success, data = pcall(isfile_copy, file)
            return (if success then data else false)
        end
        listfiles = function(folder)
            local success, data = pcall(listfiles_copy, folder)
            return (if success then data else {})
        end
    end
end
local ThemeManager = {} do
	local ThemeFields = { "FontColor", "MainColor", "AccentColor", "BackgroundColor", "OutlineColor", "VideoLink" }
	ThemeManager.Folder = "LinoriaLibSettings"
	ThemeManager.Library = nil
	ThemeManager.BuiltInThemes = {
		['Default']       = { 1, { FontColor = "ffffff", MainColor = "1c1c1c", AccentColor = "0055ff", BackgroundColor = "141414", OutlineColor = "323232" } },
		['BBot']          = { 2, { FontColor = "ffffff", MainColor = "1e1e1e", AccentColor = "7e48a3", BackgroundColor = "232323", OutlineColor = "141414" } },
		['Fatality']      = { 3, { FontColor = "ffffff", MainColor = "1e1842", AccentColor = "c50754", BackgroundColor = "191335", OutlineColor = "3c355d" } },
		['Jester']        = { 4, { FontColor = "ffffff", MainColor = "242424", AccentColor = "db4467", BackgroundColor = "1c1c1c", OutlineColor = "373737" } },
		['Mint']          = { 5, { FontColor = "ffffff", MainColor = "242424", AccentColor = "3db488", BackgroundColor = "1c1c1c", OutlineColor = "373737" } },
		['Tokyo Night']   = { 6, { FontColor = "ffffff", MainColor = "191925", AccentColor = "6759b3", BackgroundColor = "16161f", OutlineColor = "323232" } },
		['Ubuntu']        = { 7, { FontColor = "ffffff", MainColor = "3e3e3e", AccentColor = "e2581e", BackgroundColor = "323232", OutlineColor = "191919" } },
		['Quartz']        = { 8, { FontColor = "ffffff", MainColor = "232330", AccentColor = "426e87", BackgroundColor = "1d1b26", OutlineColor = "27232f" } },
	}
	function ApplyBackgroundVideo(videoLink)
		if
			typeof(videoLink) ~= "string" or
			not (getassetfunc and writefile and readfile and isfile) or
			not (ThemeManager.Library and ThemeManager.Library.InnerVideoBackground)
		then return; end;
		local videoInstance = ThemeManager.Library.InnerVideoBackground;
		local extension = videoLink:match(".*/(.-)?") or videoLink:match(".*/(.-)$"); extension = tostring(extension);
		local filename = string.sub(extension, 0, -6);
		local _, domain = videoLink:match("^(https?://)([^/]+)"); domain = tostring(domain);
		if videoLink == "" then
			videoInstance:Pause();
			videoInstance.Video = "";
			videoInstance.Visible = false;
			return
		end
		if #extension > 5 and string.sub(extension, -5) ~= ".webm" then return; end;
		local videoFile = ThemeManager.Folder .. "/themes/" .. string.gsub(domain .. filename, 0, 249) .. ".webm";
		if not isfile(videoFile) then
			local success, requestRes = pcall(httprequest, { Url = videoLink, Method = 'GET' })
			if not (success and typeof(requestRes) == "table" and typeof(requestRes.Body) == "string") then return; end;
			writefile(videoFile, requestRes.Body)
		end
		videoInstance.Video = getassetfunc(videoFile);
		videoInstance.Visible = true;
		videoInstance:Play();
	end
	function ThemeManager:SetLibrary(library)
		self.Library = library
	end
	function ThemeManager:GetPaths()
	    local paths = {}
		local parts = self.Folder:split('/')
		for idx = 1, #parts do
			paths[#paths + 1] = table.concat(parts, '/', 1, idx)
		end
		paths[#paths + 1] = self.Folder .. '/themes'
		return paths
	end
	function ThemeManager:BuildFolderTree()
		local paths = self:GetPaths()
		for i = 1, #paths do
			local str = paths[i]
			if isfolder(str) then continue end
			makefolder(str)
		end
	end
	function ThemeManager:CheckFolderTree()
		if isfolder(self.Folder) then return end
		self:BuildFolderTree()
		task.wait(0.1)
	end
	function ThemeManager:SetFolder(folder)
		self.Folder = folder;
		self:BuildFolderTree()
	end
	function ThemeManager:ApplyTheme(theme)
		local customThemeData = self:GetCustomTheme(theme)
		local data = customThemeData or self.BuiltInThemes[theme]
		if not data then return end
		if self.Library.InnerVideoBackground ~= nil then
			self.Library.InnerVideoBackground.Visible = false
		end
		local scheme = data[2]
		for idx, col in next, customThemeData or scheme do
			if idx == "VideoLink" then
				self.Library[idx] = col
				if self.Library.Options[idx] then
					self.Library.Options[idx]:SetValue(col)
				end
				ApplyBackgroundVideo(col)
			else
				self.Library[idx] = Color3.fromHex(col)
				if self.Library.Options[idx] then
					self.Library.Options[idx]:SetValueRGB(Color3.fromHex(col))
				end
			end
		end
		self:ThemeUpdate()
	end
	function ThemeManager:ThemeUpdate()
		if self.Library.InnerVideoBackground ~= nil then
			self.Library.InnerVideoBackground.Visible = false
		end
		for i, field in next, ThemeFields do
			if self.Library.Options and self.Library.Options[field] then
				self.Library[field] = self.Library.Options[field].Value
				if field == "VideoLink" then
					ApplyBackgroundVideo(self.Library.Options[field].Value)
				end
			end
		end
		self.Library.AccentColorDark = self.Library:GetDarkerColor(self.Library.AccentColor);
		self.Library:UpdateColorsUsingRegistry()
	end
	function ThemeManager:GetCustomTheme(file)
		local path = self.Folder .. '/themes/' .. file .. '.json'
		if not isfile(path) then
			return nil
		end
		local data = readfile(path)
		local success, decoded = pcall(HttpService.JSONDecode, HttpService, data)
		if not success then
			return nil
		end
		return decoded
	end
	function ThemeManager:LoadDefault()
		local theme = 'Default'
		local content = isfile(self.Folder .. '/themes/default.txt') and readfile(self.Folder .. '/themes/default.txt')
		local isDefault = true
		if content then
			if self.BuiltInThemes[content] then
				theme = content
			elseif self:GetCustomTheme(content) then
				theme = content
				isDefault = false;
			end
		elseif self.BuiltInThemes[self.DefaultTheme] then
			theme = self.DefaultTheme
		end
		if isDefault then
			self.Library.Options.ThemeManager_ThemeList:SetValue(theme)
		else
			self:ApplyTheme(theme)
		end
	end
	function ThemeManager:SaveDefault(theme)
		writefile(self.Folder .. '/themes/default.txt', theme)
	end
	function ThemeManager:SaveCustomTheme(file)
		if file:gsub(' ', '') == '' then
			self.Library:Notify('Invalid file name for theme (empty)', 3)
			return
		end
		local theme = {}
		for _, field in next, ThemeFields do
			if field == "VideoLink" then
				theme[field] = self.Library.Options[field].Value
			else
				theme[field] = self.Library.Options[field].Value:ToHex()
			end
		end
		writefile(self.Folder .. '/themes/' .. file .. '.json', HttpService:JSONEncode(theme))
	end
	function ThemeManager:Delete(name)
		if (not name) then
			return false, 'no config file is selected'
		end
		local file = self.Folder .. '/themes/' .. name .. '.json'
		if not isfile(file) then return false, 'invalid file' end
		local success = pcall(delfile, file)
		if not success then return false, 'delete file error' end
		return true
	end
	function ThemeManager:ReloadCustomThemes()
		local list = listfiles(self.Folder .. '/themes')
		local out = {}
		for i = 1, #list do
			local file = list[i]
			if file:sub(-5) == '.json' then
				local pos = file:find('.json', 1, true)
				local start = pos
				local char = file:sub(pos, pos)
				while char ~= '/' and char ~= '\\' and char ~= '' do
					pos = pos - 1
					char = file:sub(pos, pos)
				end
				if char == '/' or char == '\\' then
					table.insert(out, file:sub(pos + 1, start - 1))
				end
			end
		end
		return out
	end
	function ThemeManager:CreateThemeManager(groupbox)
		groupbox:AddLabel('Background color'):AddColorPicker('BackgroundColor', { Default = self.Library.BackgroundColor });
		groupbox:AddLabel('Main color')	:AddColorPicker('MainColor', { Default = self.Library.MainColor });
		groupbox:AddLabel('Accent color'):AddColorPicker('AccentColor', { Default = self.Library.AccentColor });
		groupbox:AddLabel('Outline color'):AddColorPicker('OutlineColor', { Default = self.Library.OutlineColor });
		groupbox:AddLabel('Font color')	:AddColorPicker('FontColor', { Default = self.Library.FontColor });
		groupbox:AddInput('VideoLink', { Text = '.webm Video Background (Link)', Default = self.Library.VideoLink });
		local ThemesArray = {}
		for Name, Theme in next, self.BuiltInThemes do
			table.insert(ThemesArray, Name)
		end
		table.sort(ThemesArray, function(a, b) return self.BuiltInThemes[a][1] < self.BuiltInThemes[b][1] end)
		groupbox:AddDivider()
		groupbox:AddDropdown('ThemeManager_ThemeList', { Text = 'Theme list', Values = ThemesArray, Default = 1 })
		groupbox:AddButton('Set as default', function()
			self:SaveDefault(self.Library.Options.ThemeManager_ThemeList.Value)
			self.Library:Notify(string.format('Set default theme to %q', self.Library.Options.ThemeManager_ThemeList.Value))
		end)
		self.Library.Options.ThemeManager_ThemeList:OnChanged(function()
			self:ApplyTheme(self.Library.Options.ThemeManager_ThemeList.Value)
		end)
		groupbox:AddDivider()
		groupbox:AddInput('ThemeManager_CustomThemeName', { Text = 'Custom theme name' })
		groupbox:AddButton('Create theme', function()
			local name = self.Library.Options.ThemeManager_CustomThemeName.Value
			if name:gsub(" ", "") == "" then
                self.Library:Notify("Invalid theme name (empty)", 2)
                return
            end
            self:SaveCustomTheme(name)
            self.Library:Notify(string.format("Created theme %q", name))
			self.Library.Options.ThemeManager_CustomThemeList:SetValues(self:ReloadCustomThemes())
			self.Library.Options.ThemeManager_CustomThemeList:SetValue(nil)
		end)
		groupbox:AddDivider()
		groupbox:AddDropdown('ThemeManager_CustomThemeList', { Text = 'Custom themes', Values = self:ReloadCustomThemes(), AllowNull = true, Default = 1 })
		groupbox:AddButton('Load theme', function()
			local name = self.Library.Options.ThemeManager_CustomThemeList.Value
			self:ApplyTheme(name)
			self.Library:Notify(string.format('Loaded theme %q', name))
		end)
		groupbox:AddButton('Overwrite theme', function()
			local name = self.Library.Options.ThemeManager_CustomThemeList.Value
			self:SaveCustomTheme(name)
			self.Library:Notify(string.format('Overwrote config %q', name))
		end)
		groupbox:AddButton('Delete theme', function()
			local name = self.Library.Options.ThemeManager_CustomThemeList.Value
			local success, err = self:Delete(name)
			if not success then
				self.Library:Notify('Failed to delete theme: ' .. err)
				return
			end
			self.Library:Notify(string.format('Deleted theme %q', name))
			self.Library.Options.ThemeManager_CustomThemeList:SetValues(self:ReloadCustomThemes())
			self.Library.Options.ThemeManager_CustomThemeList:SetValue(nil)
		end)
		groupbox:AddButton('Refresh list', function()
			self.Library.Options.ThemeManager_CustomThemeList:SetValues(self:ReloadCustomThemes())
			self.Library.Options.ThemeManager_CustomThemeList:SetValue(nil)
		end)
		groupbox:AddButton('Set as default', function()
			if self.Library.Options.ThemeManager_CustomThemeList.Value ~= nil and self.Library.Options.ThemeManager_CustomThemeList.Value ~= '' then
				self:SaveDefault(self.Library.Options.ThemeManager_CustomThemeList.Value)
				self.Library:Notify(string.format('Set default theme to %q', self.Library.Options.ThemeManager_CustomThemeList.Value))
			end
		end)
		groupbox:AddButton('Reset default', function()
			local success = pcall(delfile, self.Folder .. '/themes/default.txt')
			if not success then
				self.Library:Notify('Failed to reset default: delete file error')
				return
			end
			self.Library:Notify('Set default theme to nothing')
			self.Library.Options.ThemeManager_CustomThemeList:SetValues(self:ReloadCustomThemes())
			self.Library.Options.ThemeManager_CustomThemeList:SetValue(nil)
		end)
		self:LoadDefault()
		local function UpdateTheme() self:ThemeUpdate() end
		self.Library.Options.BackgroundColor:OnChanged(UpdateTheme)
		self.Library.Options.MainColor:OnChanged(UpdateTheme)
		self.Library.Options.AccentColor:OnChanged(UpdateTheme)
		self.Library.Options.OutlineColor:OnChanged(UpdateTheme)
		self.Library.Options.FontColor:OnChanged(UpdateTheme)
	end
	function ThemeManager:CreateGroupBox(tab)
		assert(self.Library, 'ThemeManager:CreateGroupBox -> Must set ThemeManager.Library first!')
		return tab:AddLeftGroupbox('Themes')
	end
	function ThemeManager:ApplyToTab(tab)
		assert(self.Library, 'ThemeManager:ApplyToTab -> Must set ThemeManager.Library first!')
		local groupbox = self:CreateGroupBox(tab)
		self:CreateThemeManager(groupbox)
	end
	function ThemeManager:ApplyToGroupbox(groupbox)
		assert(self.Library, 'ThemeManager:ApplyToGroupbox -> Must set ThemeManager.Library first!')
		self:CreateThemeManager(groupbox)
	end
	ThemeManager:BuildFolderTree()
end
getgenv().LinoriaThemeManager = ThemeManager
return ThemeManager]==],
        ["addons/SaveManager.lua"] = [==[local cloneref = (cloneref or clonereference or function(instance: any)
    return instance
end)
local clonefunction = (clonefunction or copyfunction or function(func)
    return func
end)
local HttpService: HttpService = cloneref(game:GetService("HttpService"))
local isfolder, isfile, listfiles = isfolder, isfile, listfiles;
local assert = function(condition, errorMessage)
    if (not condition) then
        error(if errorMessage then errorMessage else "assert failed", 3)
    end
end
if typeof(clonefunction) == "function" then
    local
        isfolder_copy,
        isfile_copy,
        listfiles_copy = clonefunction(isfolder), clonefunction(isfile), clonefunction(listfiles)
    local isfolder_success, isfolder_error = pcall(function()
        return isfolder_copy("test" .. tostring(math.random(1000000, 9999999)))
    end)
    if isfolder_success == false or typeof(isfolder_error) ~= "boolean" then
        isfolder = function(folder)
            local success, data = pcall(isfolder_copy, folder)
            return (if success then data else false)
        end
        isfile = function(file)
            local success, data = pcall(isfile_copy, file)
            return (if success then data else false)
        end
        listfiles = function(folder)
            local success, data = pcall(listfiles_copy, folder)
            return (if success then data else {})
        end
    end
end
local SaveManager = {} do
    SaveManager.Folder = "LinoriaLibSettings"
    SaveManager.SubFolder = ""
    SaveManager.Ignore = {}
    SaveManager.Library = nil
    SaveManager.UseLoadingOrder = false
    SaveManager.LoadingOrder = {}
    SaveManager.Parser = {
        Toggle = {
            Save = function(idx, object)
                return { type = 'Toggle', idx = idx, value = object.Value }
            end,
            Load = function(idx, data)
                local object = SaveManager.Library.Toggles[idx]
                if object and object.Value ~= data.value then
                    object:SetValue(data.value)
                end
            end,
        },
        Slider = {
            Save = function(idx, object)
                return { type = 'Slider', idx = idx, value = tostring(object.Value) }
            end,
            Load = function(idx, data)
                local object = SaveManager.Library.Options[idx]
                if object and object.Value ~= data.value then
                    object:SetValue(data.value)
                end
            end,
        },
        Dropdown = {
            Save = function(idx, object)
                return { type = 'Dropdown', idx = idx, value = object.Value, multi = object.Multi }
            end,
            Load = function(idx, data)
                local object = SaveManager.Library.Options[idx]
                if object and object.Value ~= data.value then
                    object:SetValue(data.value)
                end
            end,
        },
        ColorPicker = {
            Save = function(idx, object)
                return { type = 'ColorPicker', idx = idx, value = object.Value:ToHex(), transparency = object.Transparency }
            end,
            Load = function(idx, data)
                if SaveManager.Library.Options[idx] then
                    SaveManager.Library.Options[idx]:SetValueRGB(Color3.fromHex(data.value), data.transparency)
                end
            end,
        },
        KeyPicker = {
            Save = function(idx, object)
                return { type = 'KeyPicker', idx = idx, mode = object.Mode, key = object.Value, modifiers = object.Modifiers }
            end,
            Load = function(idx, data)
                if SaveManager.Library.Options[idx] then
                    SaveManager.Library.Options[idx]:SetValue({ data.key, data.mode, data.modifiers })
                end
            end,
        },
        Input = {
            Save = function(idx, object)
                return { type = 'Input', idx = idx, text = object.Value }
            end,
            Load = function(idx, data)
                local object = SaveManager.Library.Options[idx]
                if object and object.Value ~= data.text and type(data.text) == 'string' then
                    SaveManager.Library.Options[idx]:SetValue(data.text)
                end
            end,
        },
    }
    function SaveManager:SetLibrary(library)
        self.Library = library
    end
    function SaveManager:SetLoadingOrder(enabled, order)
        self.UseLoadingOrder = enabled
        if typeof(order) == "table" then
            self.LoadingOrder = order
        end
    end
    function SaveManager:IgnoreThemeSettings()
        self:SetIgnoreIndexes({
            "BackgroundColor", "MainColor", "AccentColor", "OutlineColor", "FontColor",
            "ThemeManager_ThemeList", 'ThemeManager_CustomThemeList', 'ThemeManager_CustomThemeName',
            "VideoLink",
        })
    end
    function SaveManager:CheckSubFolder(createFolder)
        if typeof(self.SubFolder) ~= "string" or self.SubFolder == "" then return false end
        if createFolder == true then
            if not isfolder(self.Folder .. "/settings/" .. self.SubFolder) then
                makefolder(self.Folder .. "/settings/" .. self.SubFolder)
            end
        end
        return true
    end
    function SaveManager:GetPaths()
        local paths = {}
        local parts = self.Folder:split('/')
        for idx = 1, #parts do
            local path = table.concat(parts, '/', 1, idx)
            if not table.find(paths, path) then paths[#paths + 1] = path end
        end
        paths[#paths + 1] = self.Folder .. '/themes'
        paths[#paths + 1] = self.Folder .. '/settings'
        if self:CheckSubFolder(false) then
            local subFolder = self.Folder .. "/settings/" .. self.SubFolder
            parts = subFolder:split('/')
            for idx = 1, #parts do
                local path = table.concat(parts, '/', 1, idx)
                if not table.find(paths, path) then paths[#paths + 1] = path end
            end
        end
        return paths
    end
    function SaveManager:BuildFolderTree()
        local paths = self:GetPaths()
        for i = 1, #paths do
            local str = paths[i]
            if isfolder(str) then continue end
            makefolder(str)
        end
    end
    function SaveManager:CheckFolderTree()
        if isfolder(self.Folder) then return end
        SaveManager:BuildFolderTree()
        task.wait(0.1)
    end
    function SaveManager:SetIgnoreIndexes(list)
        for _, key in next, list do
            self.Ignore[key] = true
        end
    end
    function SaveManager:SetFolder(folder)
        self.Folder = folder;
        self:BuildFolderTree()
    end
    function SaveManager:SetSubFolder(folder)
        self.SubFolder = folder;
        self:BuildFolderTree()
    end
    function SaveManager:Save(name)
        if (not name) then
            return false, 'no config file is selected'
        end
        SaveManager:CheckFolderTree()
        local fullPath = self.Folder .. '/settings/' .. name .. '.json'
        if SaveManager:CheckSubFolder(true) then
            fullPath = self.Folder .. "/settings/" .. self.SubFolder .. "/" .. name .. '.json'
        end
        local data = {
            objects = {}
        }
        for idx, toggle in next, self.Library.Toggles do
            if not toggle.Type then continue end
            if not self.Parser[toggle.Type] then continue end
            if self.Ignore[idx] then continue end
            table.insert(data.objects, self.Parser[toggle.Type].Save(idx, toggle))
        end
        for idx, option in next, self.Library.Options do
            if not option.Type then continue end
            if not self.Parser[option.Type] then continue end
            if self.Ignore[idx] then continue end
            table.insert(data.objects, self.Parser[option.Type].Save(idx, option))
        end
        local success, encoded = pcall(HttpService.JSONEncode, HttpService, data)
        if not success then
            return false, 'failed to encode data'
        end
        writefile(fullPath, encoded)
        return true
    end
    function SaveManager:Load(name)
        if (not name) then
            return false, 'no config file is selected'
        end
        SaveManager:CheckFolderTree()
        local file = self.Folder .. '/settings/' .. name .. '.json'
        if SaveManager:CheckSubFolder(true) then
            file = self.Folder .. "/settings/" .. self.SubFolder .. "/" .. name .. '.json'
        end
        if not isfile(file) then return false, 'invalid file' end
        local success, decoded = pcall(HttpService.JSONDecode, HttpService, readfile(file))
        if not success then return false, 'decode error' end
        if self.UseLoadingOrder == true and typeof(self.LoadingOrder) == "table" then
            table.sort(decoded.objects, function(a, b)
                local aIndex = table.find(self.LoadingOrder, a.type) or math.huge
                local bIndex = table.find(self.LoadingOrder, b.type) or math.huge
                return aIndex < bIndex
            end)
        end
        for _, option in decoded.objects do
            if not option.type then continue end
            if not self.Parser[option.type] then continue end
            if self.Ignore[option.idx] then continue end
            task.spawn(self.Parser[option.type].Load, option.idx, option)
        end
        return true
    end
    function SaveManager:Delete(name)
        if (not name) then
            return false, 'no config file is selected'
        end
        local file = self.Folder .. '/settings/' .. name .. '.json'
        if SaveManager:CheckSubFolder(true) then
            file = self.Folder .. "/settings/" .. self.SubFolder .. "/" .. name .. '.json'
        end
        if not isfile(file) then return false, 'invalid file' end
        local success = pcall(delfile, file)
        if not success then return false, 'delete file error' end
        return true
    end
    function SaveManager:RefreshConfigList()
        local success, data = pcall(function()
            SaveManager:CheckFolderTree()
            local list = {}
            local out = {}
            if SaveManager:CheckSubFolder(true) then
                list = listfiles(self.Folder .. "/settings/" .. self.SubFolder)
            else
                list = listfiles(self.Folder .. "/settings")
            end
            if typeof(list) ~= "table" then list = {} end
            for i = 1, #list do
                local file = list[i]
                if file:sub(-5) == '.json' then
                    local pos = file:find('.json', 1, true)
                    local start = pos
                    local char = file:sub(pos, pos)
                    while char ~= '/' and char ~= '\\' and char ~= '' do
                        pos = pos - 1
                        char = file:sub(pos, pos)
                    end
                    if char == '/' or char == '\\' then
                        table.insert(out, file:sub(pos + 1, start - 1))
                    end
                end
            end
            return out
        end)
        if (not success) then
            if self.Library then
                self.Library:Notify('Failed to load config list: ' .. tostring(data))
            else
                warn('Failed to load config list: ' .. tostring(data))
            end
            return {}
        end
        return data
    end
    function SaveManager:GetAutoloadConfig()
        SaveManager:CheckFolderTree()
        local autoLoadPath = self.Folder .. "/settings/autoload.txt"
        if SaveManager:CheckSubFolder(true) then
            autoLoadPath = self.Folder .. "/settings/" .. self.SubFolder .. "/autoload.txt"
        end
        if isfile(autoLoadPath) then
            local successRead, name = pcall(readfile, autoLoadPath)
            if not successRead then
                return "none"
            end
            name = tostring(name)
            return if name == "" then "none" else name
        end
        return "none"
    end
    function SaveManager:LoadAutoloadConfig()
        SaveManager:CheckFolderTree()
        local autoLoadPath = self.Folder .. "/settings/autoload.txt"
        if SaveManager:CheckSubFolder(true) then
            autoLoadPath = self.Folder .. "/settings/" .. self.SubFolder .. "/autoload.txt"
        end
        if isfile(autoLoadPath) then
            local successRead, name = pcall(readfile, autoLoadPath)
            if not successRead then
                self.Library:Notify('Failed to load autoload config: write file error')
                return
            end
            local success, err = self:Load(name)
            if not success then
                self.Library:Notify('Failed to load autoload config: ' .. err)
                return
            end
            self.Library:Notify(string.format('Auto loaded config %q', name))
        end
    end
    function SaveManager:SaveAutoloadConfig(name)
        SaveManager:CheckFolderTree()
        local autoLoadPath = self.Folder .. "/settings/autoload.txt"
        if SaveManager:CheckSubFolder(true) then
            autoLoadPath = self.Folder .. "/settings/" .. self.SubFolder .. "/autoload.txt"
        end
        local success = pcall(writefile, autoLoadPath, name)
        if not success then return false, 'write file error' end
        return true, ""
    end
    function SaveManager:DeleteAutoLoadConfig()
        SaveManager:CheckFolderTree()
        local autoLoadPath = self.Folder .. "/settings/autoload.txt"
        if SaveManager:CheckSubFolder(true) then
            autoLoadPath = self.Folder .. "/settings/" .. self.SubFolder .. "/autoload.txt"
        end
        local success = pcall(delfile, autoLoadPath)
        if not success then return false, 'delete file error' end
        return true, ""
    end
    function SaveManager:BuildConfigSection(tab)
        assert(self.Library, 'SaveManager:BuildConfigSection -> Must set SaveManager.Library')
        local section = tab:AddRightGroupbox('Configuration')
        section:AddInput('SaveManager_ConfigName',    { Text = 'Config name' })
        section:AddButton('Create config', function()
            local name = self.Library.Options.SaveManager_ConfigName.Value
            if name:gsub(' ', '') == '' then
                self.Library:Notify('Invalid config name (empty)', 2)
                return
            end
            local success, err = self:Save(name)
            if not success then
                self.Library:Notify('Failed to create config: ' .. err)
                return
            end
            self.Library:Notify(string.format('Created config %q', name))
            self.Library.Options.SaveManager_ConfigList:SetValues(self:RefreshConfigList())
            self.Library.Options.SaveManager_ConfigList:SetValue(nil)
        end)
        section:AddDivider()
        section:AddDropdown('SaveManager_ConfigList', { Text = 'Config list', Values = self:RefreshConfigList(), AllowNull = true })
        section:AddButton('Load config', function()
            local name = self.Library.Options.SaveManager_ConfigList.Value
            local success, err = self:Load(name)
            if not success then
                self.Library:Notify('Failed to load config: ' .. err)
                return
            end
            self.Library:Notify(string.format('Loaded config %q', name))
        end)
        section:AddButton('Overwrite config', function()
            local name = self.Library.Options.SaveManager_ConfigList.Value
            local success, err = self:Save(name)
            if not success then
                self.Library:Notify('Failed to overwrite config: ' .. err)
                return
            end
            self.Library:Notify(string.format('Overwrote config %q', name))
        end)
        section:AddButton('Delete config', function()
            local name = self.Library.Options.SaveManager_ConfigList.Value
            local success, err = self:Delete(name)
            if not success then
                self.Library:Notify('Failed to delete config: ' .. err)
                return
            end
            self.Library:Notify(string.format('Deleted config %q', name))
            self.Library.Options.SaveManager_ConfigList:SetValues(self:RefreshConfigList())
            self.Library.Options.SaveManager_ConfigList:SetValue(nil)
        end)
        section:AddButton('Refresh list', function()
            self.Library.Options.SaveManager_ConfigList:SetValues(self:RefreshConfigList())
            self.Library.Options.SaveManager_ConfigList:SetValue(nil)
        end)
        section:AddButton('Set as autoload', function()
            local name = self.Library.Options.SaveManager_ConfigList.Value
            local success, err = self:SaveAutoloadConfig(name)
            if not success then
                self.Library:Notify('Failed to set autoload config: ' .. err)
                return
            end
            self.Library:Notify(string.format('Set %q to auto load', name))
            self.AutoloadConfigLabel:SetText('Current autoload config: ' .. name)
        end)
        section:AddButton('Reset autoload', function()
            local success, err = self:DeleteAutoLoadConfig()
            if not success then
                self.Library:Notify('Failed to set autoload config: ' .. err)
                return
            end
            self.Library:Notify('Set autoload to none')
            self.AutoloadConfigLabel:SetText('Current autoload config: none')
        end)
        self.AutoloadConfigLabel = section:AddLabel("Current autoload config: " .. self:GetAutoloadConfig(), true)
        self:SetIgnoreIndexes({ 'SaveManager_ConfigList', 'SaveManager_ConfigName' })
    end
    SaveManager:BuildFolderTree()
end
return SaveManager]==],
    }
    local function loadLib(path)
        local src = EMBEDDED_LIB[path]
        if not src then
            src = safeHttpGet(repo .. path)
            if not src or src == "" then
                local ok, res = pcall(function() return game:HttpGet(repo .. path) end)
                if ok then src = res end
            end
        end
        assert(src and src ~= "", "failed to load " .. path)
        local fn, err = loadstring(src)
        assert(fn, "loadstring failed for " .. path .. ": " .. tostring(err))
        local ok2, lib = pcall(fn)
        assert(ok2 and lib, "exec failed for " .. path .. ": " .. tostring(lib))
        return lib
    end    local Library, ThemeManager, SaveManager
    local okL, errL = pcall(function()
        Library = loadLib("Library.lua")
        ThemeManager = loadLib("addons/ThemeManager.lua")
        SaveManager = loadLib("addons/SaveManager.lua")
    end)
    if not okL then
        GEnv().SIAH_LUA_LOADED = false
        GEnv().SIAH_LUA_UI = false
        warn("[siah] library load failed: ", errL)
        return
    end
    GEnv().SIAH_LUA_UI = true
    local Lighting = game:GetService("Lighting")
    local ReplicatedStorage = game:GetService("ReplicatedStorage")
    local Workspace = game:GetService("Workspace")
    local lp = player
    local cam = workspace.CurrentCamera
    local Options = Library.Options
    local Toggles = Library.Toggles
    Library.ShowToggleFrameInKeybinds = true
    Library.ShowCustomCursor = true
    Library.NotifySide = "Left"
    local Window = Library:CreateWindow({
        Title = "siah lua v2 by itsjsiah",
        Center = true,
        AutoShow = true,
        Resizable = true,
        ShowCustomCursor = true,
        UnlockMouseWhileOpen = true,
        NotifySide = "Left",
        TabPadding = 8,
        MenuFadeTime = 0.2
    })
    local Tabs = {
        Combat = Window:AddTab("Combat"),
        World = Window:AddTab("World"),
        Visual = Window:AddTab("Visual"),
        Character = Window:AddTab("Character"),
        Misc = Window:AddTab("Misc"),
        ["UI Settings"] = Window:AddTab("UI Settings"),
        Rage = Window:AddTab("Rage"),
        Extras = Window:AddTab("Extras"),
        Config = Window:AddTab("Config"),
    }
    SETTINGS = {
        ENABLE_AIMBOT = false, AIMBOT_MODE = "Smooth", SMOOTHNESS = 0.3,
        USE_KEYBIND = false, AIMBOT_KEY = "E", ENABLE_SILENT_AIM = false,
        ENABLE_TRIGGERBOT = false, ENABLE_PREDICTION = false, FOV = 120,
        ENABLE_FOV_CIRCLE = true, PREDICTION_STRENGTH = 1, TRIGGER_DELAY = 0.05,
        HITBOX_TARGET = "Head", ENABLE_XRAY = false, ENABLE_TRACERS = false,
        ENABLE_SKELETON_ESP = false, ENABLE_HEALTH_ESP = false, ENABLE_NAME_ESP = false,
        ENABLE_BOXES_ESP = false, AUTO_GRAB_DROPS = false, ENABLE_DARK_TEXTURE = false,
        ENABLE_INFJUMP = false, ENABLE_FLY = false, ENABLE_NOCLIP = false,
        FLY_SPEED = 70, FOLLOW_HEIGHT = 18, ENABLE_UNLOCK_ALL = false,
        ENABLE_ANTI_MOD = false, ENABLE_SKY_CHANGER = false, ENABLE_CUSTOM_SKY_1 = false,
        ENABLE_CUSTOM_SKY_2 = false, ENABLE_STRETCH_RES = false, STRETCH_AMOUNT = 0.81,
        ENABLE_SOUND_REPLACER = false, ENABLE_FPS_BOOST = false, ENABLE_TEXTURE_COLOR = false,
        AUTO_RETARGET = true, RETARGET_DELAY = 1, SILENT_AIM_BONE = "Head",
        ENABLE_NO_RECOIL = false, ENABLE_RAPID_FIRE = false, ENABLE_WALLBANG = false,
        WALLBANG_HIT = "Head", ENABLE_ANTIAIM = false, ANTIAIM_SPEED = 5,
        ENABLE_SPOOF = false, SPOOF_DEVICE = "Touch",
    }
    local ctx = {
        Library = Library, Lighting = Lighting, ReplicatedStorage = ReplicatedStorage,
        Workspace = Workspace, lp = lp, cam = cam, SETTINGS = SETTINGS,
        Tabs = Tabs, Options = Options, Toggles = Toggles,
        Players = Players, RunService = RunService, UserInputService = UserInputService,
        flyEnabled = false, flySpeed = 70, bodyVelocity = nil, bodyGyro = nil, flyThread = nil,
        noclipActive = false, noclipConnection = nil,
        followActive = false, followTarget = nil, followConnection = nil,
        darkTextureActive = false, darkTextureConnection = nil,
        originalRaycast = nil, stretchConnection = nil, fpsBoostConnection = nil,
        skeletonEspConnection = nil, tracersConnection = nil,
        aimbotConnection = nil, currentLockTarget = nil,
        healthWeaponConn = nil, xrayThread = nil,
        unlockAllExecuted = false,
    }
    local HITBOX_PARTS = {"Head", "UpperTorso", "LowerTorso", "HumanoidRootPart"}
    local SILENT_AIM_BONES = {"Head", "UpperTorso", "LowerTorso", "HumanoidRootPart", "LeftArm", "RightArm", "LeftLeg", "RightLeg"}
    local RAGEBOT_MODES = {"Forward", "Up", "Down", "Behind", "Fling"}
    local DEVICE_TYPES = {"Touch", "MouseKeyboard", "Gamepad", "VR"}
    setupGameplayFunctions(ctx)
    setupFOVCircle(ctx)
    setupCleanupAll(ctx)
    local startFly = ctx.startFly
    local stopFly = ctx.stopFly
    local startNoclip = ctx.startNoclip
    local stopNoclip = ctx.stopNoclip
    local startFollow = ctx.startFollow
    local stopFollow = ctx.stopFollow
    local startDarkTexture = ctx.startDarkTexture
    local stopDarkTexture = ctx.stopDarkTexture
    local startFPSBoost = ctx.startFPSBoost
    local stopFPSBoost = ctx.stopFPSBoost
    local startStretchRes = ctx.startStretchRes
    local stopStretchRes = ctx.stopStretchRes
    local setupSoundReplacer = ctx.setupSoundReplacer
    local setupSkyChanger = ctx.setupSkyChanger
    local setupCustomSky1 = ctx.setupCustomSky1
    local setupCustomSky2 = ctx.setupCustomSky2
    local startAimbot = ctx.startAimbot
    local stopAimbot = ctx.stopAimbot
    local setupSilentAim = ctx.setupSilentAim
    local stopSilentAim = ctx.stopSilentAim
    local StartSkeletonESP = ctx.StartSkeletonESP
    local StopSkeletonESP = ctx.StopSkeletonESP
    local StartTracers = ctx.StartTracers
    local StopTracers = ctx.StopTracers
    local StartHealthWeaponESP = ctx.StartHealthWeaponESP
    local StopHealthWeaponESP = ctx.StopHealthWeaponESP
    local StartXRayPersistant = ctx.StartXRayPersistant
    local StopXRayPersistant = ctx.StopXRayPersistant
    local updateCircleSize = ctx.updateCircleSize
    local updateCircleColor = ctx.updateCircleColor
    local updateCircleVisibility = ctx.updateCircleVisibility
    local cleanupAll = ctx.cleanupAll
    local FOVCircleColor = ctx.FOVCircleColor
    local circleGui = ctx.circleGui
    local followActive = false
    local unlockAllExecuted = false
    local CombatGroup = Tabs.Combat:AddLeftGroupbox("Aimlock")
    local CombatGroup2 = Tabs.Combat:AddRightGroupbox("World")
    local CombatGroup3 = Tabs.Combat:AddLeftGroupbox("Silent")
    local CombatGroup4 = Tabs.Combat:AddRightGroupbox("Spray")
    local CombatGroup5 = Tabs.Combat:AddLeftGroupbox("Wall + AA")
    local CombatGroup6 = Tabs.Combat:AddRightGroupbox("Device")
    local CombatGroup7 = Tabs.Combat:AddLeftGroupbox("Knife")
    local backstabEnabled = false
    local backstabRange = 30
    CombatGroup7:AddToggle("ALWAYS_BACKSTAB", {
        Text = "Force Backstab",
        Default = false,
        Callback = function(Value)
            backstabEnabled = Value
            if Value then
                pcall(function()
                    local knife = require(player.PlayerScripts.Modules.ItemTypes.Knife)
                        or require(player.PlayerScripts.Modules.ItemTypes.Melee)
                    if not knife then return end
                    for _, fname in ipairs({"IsBackstab", "CheckBackstab", "GetHitType", "CanBackstab"}) do
                        if rawget(knife, fname) and type(knife[fname]) == "function" then
                            local old = knife[fname]
                            knife[fname] = function(...)
                                if backstabEnabled then return true end
                                return old(...)
                            end
                            break
                        end
                    end
                end)
                pcall(function()
                    for _, v in ipairs(getgc(true)) do
                        if type(v) == "table" then
                            if rawget(v, "IsBackstab") and type(v.IsBackstab) == "function" then
                                local old = v.IsBackstab
                                v.IsBackstab = function(...)
                                    if backstabEnabled then return true end
                                    return old(...)
                                end
                            end
                            if rawget(v, "CheckBackstab") and type(v.CheckBackstab) == "function" then
                                local old = v.CheckBackstab
                                v.CheckBackstab = function(...)
                                    if backstabEnabled then return true end
                                    return old(...)
                                end
                            end
                            if rawget(v, "StartShooting") and rawget(v, "IsKnife") then
                                local old = v.StartShooting
                                v.StartShooting = function(self2, ...)
                                    local results = {old(self2, ...)}
                                    if backstabEnabled and results[3] and type(results[3]) == "table" then
                                        results[3].IsBackstab = true
                                        results[3].Backstab = true
                                    end
                                    return unpack(results)
                                end
                            end
                        end
                    end
                end)
                task.spawn(function()
                    while backstabEnabled do
                        pcall(function()
                            local char = player.Character
                            if not char then return end
                            local hrp = char:FindFirstChild("HumanoidRootPart")
                            if not hrp then return end
                            local tool = char:FindFirstChildOfClass("Tool")
                            if not tool then return end
                            local n = tool.Name:lower()
                            if not (n:find("knife") or n:find("dagger") or n:find("blade") or n:find("melee") or n:find("sword") or n:find("axe") or n:find("bat")) then return end
                            local closest, closestDist = nil, backstabRange
                            for _, p in ipairs(Players:GetPlayers()) do
                                if p == player then continue end
                                if not isAlive(p) then continue end
                                local tHrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
                                if not tHrp then continue end
                                local d = (tHrp.Position - hrp.Position).Magnitude
                                if d < closestDist then
                                    closestDist = d
                                    closest = tHrp
                                end
                            end
                            if closest then
                                local backPos = closest.Position + closest.CFrame.LookVector * -2.5
                                hrp.CFrame = CFrame.new(backPos, closest.Position)
                                    * CFrame.new(0, 0, -1)
                            end
                        end)
                        task.wait(0.05)
                    end
                end)
            else
            end
        end
    })
    CombatGroup7:AddSlider("BACKSTAB_RANGE", {
        Text = "Backstab Dist",
        Default = 30, Min = 5, Max = 200, Rounding = 0,
        Suffix = " studs",
        Callback = function(Value)
            backstabRange = Value
        end
    })
    CombatGroup:AddToggle("ENABLE_AIMBOT", {
        Text = "Aimlock",
        Default = false,
        Callback = function(Value)
            SETTINGS.ENABLE_AIMBOT = Value
            updateCircleVisibility()
            if Value then startAimbot() else stopAimbot() end
        end
    }):AddKeyPicker("AIMBOT_KEY_PICKER", {
        Default = "MB2",
        Mode = "Hold",
        Text = "Aim Key",
        Callback = function(Value) end
    })
    CombatGroup:AddToggle("COMBAT_VISIBLE_ONLY", {
        Text = "Vis Check",
        Default = true,
        Callback = function(Value)
            SETTINGS.VISIBLE_ONLY = Value
        end
    })
    CombatGroup:AddToggle("ENABLE_NO_SPREAD_COMBAT", {
        Text = "No Spread",
        Default = false,
        Callback = function(Value)
            if Value then StartRapidFire() else StopRapidFire() end
        end
    })
    CombatGroup:AddDropdown("AIMBOT_MODE", {
        Text = "Aim Mode",
        Values = {"Smooth", "Instalock"},
        Default = "Smooth",
        Callback = function(Value)
            SETTINGS.AIMBOT_MODE = Value
        end
    })
    CombatGroup:AddSlider("SMOOTHNESS", {
        Text = "Smooth",
        Default = 30,
        Min = 5,
        Max = 80,
        Rounding = 0,
        Suffix = "%",
        Callback = function(Value)
            SETTINGS.SMOOTHNESS = Value / 100
        end
    })
    CombatGroup:AddToggle("ENABLE_FOV_CIRCLE", {
        Text = "Show FOV",
        Default = SETTINGS.ENABLE_FOV_CIRCLE,
        Callback = function(Value)
            SETTINGS.ENABLE_FOV_CIRCLE = Value
            updateCircleVisibility()
        end
    })
    CombatGroup:AddSlider("FOV", {
        Text = "FOV",
        Default = SETTINGS.FOV,
        Min = 10,
        Max = 800,
        Rounding = 0,
        Suffix = "px",
        Callback = function(Value)
            SETTINGS.FOV = Value
            updateCircleSize()
        end
    })
    CombatGroup3:AddToggle("ENABLE_SILENT_AIM", {
        Text = "Silent Aim",
        Default = false,
        Callback = function(Value)
            SETTINGS.ENABLE_SILENT_AIM = Value
            updateCircleVisibility()
            if Value then
                task.spawn(setupSilentAim)
            else
                if stopSilentAim then stopSilentAim() end
            end
        end
    })
    CombatGroup3:AddSlider("SILENT_AIM_RADIUS", {
        Text = "Silent FOV",
        Min = 0,
        Max = 500,
        Default = 100,
        Rounding = 0,
        Suffix = "px",
        Callback = function(Value)
            SETTINGS.FOV = Value
        end
    })
    CombatGroup3:AddSlider("SILENT_AIM_HITCHANCE", {
        Text = "Hit %",
        Min = 0,
        Max = 100,
        Default = 100,
        Rounding = 0,
        Suffix = "%",
        Callback = function(Value)
            SETTINGS.SILENT_HITCHANCE = Value
        end
    })
    CombatGroup3:AddDropdown("SILENT_AIM_BONE", {
        Text = "Bone",
        Values = SILENT_AIM_BONES,
        Default = "Head",
        Callback = function(Value)
            SETTINGS.SILENT_AIM_BONE = Value
        end
    })
    CombatGroup:AddToggle("ENABLE_TRIGGERBOT", {
        Text = "Auto Shoot",
        Default = SETTINGS.ENABLE_TRIGGERBOT,
        Callback = function(Value)
            SETTINGS.ENABLE_TRIGGERBOT = Value
        end
    })
    CombatGroup:AddToggle("ENABLE_PREDICTION", {
        Text = "Predict",
        Default = SETTINGS.ENABLE_PREDICTION,
        Callback = function(Value)
            SETTINGS.ENABLE_PREDICTION = Value
        end
    })
    CombatGroup:AddSlider("TRIGGER_DELAY", {
        Text = "Shoot Delay",
        Default = SETTINGS.TRIGGER_DELAY,
        Min = 0.01,
        Max = 0.5,
        Rounding = 2,
        Suffix = "s",
        Callback = function(Value)
            SETTINGS.TRIGGER_DELAY = Value
        end
    })
    CombatGroup:AddSlider("PREDICTION_STRENGTH", {
        Text = "Predict Amt",
        Default = SETTINGS.PREDICTION_STRENGTH,
        Min = 0.5,
        Max = 2,
        Rounding = 1,
        Suffix = "x",
        Callback = function(Value)
            SETTINGS.PREDICTION_STRENGTH = Value
        end
    })
    CombatGroup:AddDropdown("HITBOX_TARGET", {
        Text = "Hitbox",
        Values = HITBOX_PARTS,
        Default = "Head",
        Callback = function(Value)
            SETTINGS.HITBOX_TARGET = Value
        end
    })
    CombatGroup2:AddToggle("ENABLE_INFJUMP", {
        Text = "Inf Jump",
        Default = SETTINGS.ENABLE_INFJUMP,
        Callback = function(Value)
            SETTINGS.ENABLE_INFJUMP = Value
        end
    })
    CombatGroup2:AddToggle("ENABLE_FLY", {
        Text = "Fly",
        Default = SETTINGS.ENABLE_FLY,
        Callback = function(Value)
            SETTINGS.ENABLE_FLY = Value
            if Value then startFly() else stopFly() end
        end
    })
    CombatGroup2:AddSlider("FLY_SPEED", {
        Text = "Fly Speed",
        Default = SETTINGS.FLY_SPEED,
        Min = 20,
        Max = 200,
        Rounding = 0,
        Suffix = "studs/s",
        Callback = function(Value)
            SETTINGS.FLY_SPEED = Value
            flySpeed = Value
        end
    })
    CombatGroup2:AddToggle("ENABLE_NOCLIP", {
        Text = "Noclip",
        Default = SETTINGS.ENABLE_NOCLIP,
        Callback = function(Value)
            SETTINGS.ENABLE_NOCLIP = Value
            if Value and not followActive then startNoclip() else stopNoclip() end
        end
    })
    CombatGroup4:AddToggle("ENABLE_RAPID_FIRE", {
        Text = "Rapid Fire",
        Default = SETTINGS.ENABLE_RAPID_FIRE,
        Callback = function(Value)
            SETTINGS.ENABLE_RAPID_FIRE = Value
            if Value then StartRapidFire() else StopRapidFire() end
        end
    })
    CombatGroup4:AddToggle("ENABLE_NO_RECOIL", {
        Text = "No Recoil",
        Default = SETTINGS.ENABLE_NO_RECOIL,
        Callback = function(Value)
            SETTINGS.ENABLE_NO_RECOIL = Value
            if Value then startNoRecoil() else stopNoRecoil() end
        end
    })
    CombatGroup5:AddToggle("ENABLE_ANTIAIM", {
        Text = "Anti Aim",
        Default = SETTINGS.ENABLE_ANTIAIM,
        Callback = function(Value)
            SETTINGS.ENABLE_ANTIAIM = Value
            if Value then StartAntiAim() else StopAntiAim() end
        end
    })
    CombatGroup5:AddSlider("ANTIAIM_SPEED", {
        Text = "AA Speed",
        Default = SETTINGS.ANTIAIM_SPEED,
        Min = 1,
        Max = 20,
        Rounding = 1,
        Callback = function(Value)
            SETTINGS.ANTIAIM_SPEED = Value
            AA.Speed = Value
        end
    })
    CombatGroup6:AddToggle("ENABLE_SPOOF", {
        Text = "Spoof Device",
        Default = SETTINGS.ENABLE_SPOOF,
        Callback = function(Value)
            SETTINGS.ENABLE_SPOOF = Value
            D.On = Value
            if Value then StartSpoof() else StopSpoof() end
        end
    })
    CombatGroup6:AddDropdown("SPOOF_DEVICE", {
        Text = "Device",
        Values = DEVICE_TYPES,
        Default = "Touch",
        Callback = function(Value)
            SETTINGS.SPOOF_DEVICE = Value
            D.Device = Value
        end
    })
    local CharGroup = Tabs.Character:AddLeftGroupbox("Anims")
    local CharGroup3 = Tabs.Character:AddLeftGroupbox("Movement")
    local velocityEnabled = false
    local velocitySpeed = 45
    local velocityConn = nil
    CharGroup3:AddToggle("CHAR_VELOCITY", {
        Text = "Velocity",
        Default = false,
        Keybind = "G",
        Callback = function(Value)
            velocityEnabled = Value
            if Value then
                if velocityConn then velocityConn:Disconnect() end
                velocityConn = RunService.Heartbeat:Connect(function()
                    if not velocityEnabled then return end
                    local char = player.Character
                    if not char then return end
                    local hrp = char:FindFirstChild("HumanoidRootPart")
                    if not hrp then return end
                    local hum = char:FindFirstChildOfClass("Humanoid")
                    if not hum then return end
                    local moveDir = hum.MoveDirection
                    if moveDir.Magnitude > 0 then
                        hrp.AssemblyLinearVelocity = moveDir * velocitySpeed
                    end
                end)
            else
                if velocityConn then velocityConn:Disconnect(); velocityConn = nil end
            end
        end
    })
    CharGroup3:AddSlider("CHAR_VELOCITY_SPEED", {
        Text = "Vel Speed",
        Default = 45, Min = 1, Max = 200, Rounding = 0,
        Suffix = "s",
        Callback = function(Value)
            velocitySpeed = Value
        end
    })
    local slideBoostEnabled = false
    local slideBoostSpeed = 45
    local slideBoostConn = nil
    CharGroup3:AddToggle("CHAR_SLIDE_BOOST", {
        Text = "Slide Boost",
        Default = false,
        Callback = function(Value)
            slideBoostEnabled = Value
            if Value then
                if slideBoostConn then slideBoostConn:Disconnect() end
                slideBoostConn = RunService.Heartbeat:Connect(function()
                    if not slideBoostEnabled then return end
                    local char = player.Character
                    if not char then return end
                    local hrp = char:FindFirstChild("HumanoidRootPart")
                    local hum = char:FindFirstChildOfClass("Humanoid")
                    if not hrp or not hum then return end
                    local isSliding = UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)
                        or UserInputService:IsKeyDown(Enum.KeyCode.ButtonR3)
                    if isSliding then
                        local moveDir = hum.MoveDirection
                        if moveDir.Magnitude > 0 then
                            hrp.AssemblyLinearVelocity = moveDir * slideBoostSpeed
                        else
                            hrp.AssemblyLinearVelocity = hrp.CFrame.LookVector * slideBoostSpeed
                        end
                    end
                end)
            else
                if slideBoostConn then slideBoostConn:Disconnect(); slideBoostConn = nil end
            end
        end
    })
    CharGroup3:AddSlider("CHAR_SLIDE_BOOST_SPEED", {
        Text = "Slide Speed",
        Default = 45, Min = 1, Max = 200, Rounding = 0,
        Suffix = "s",
        Callback = function(Value)
            slideBoostSpeed = Value
        end
    })
    local CharGroup2 = Tabs.Character:AddRightGroupbox("Char")
    local CharGroupVM = Tabs.Character:AddRightGroupbox("Viewmodel")
    local animEnabled = false
    local animTrack = nil
    local currentAnimId = ""
    local animSpeed = 1
    local animStart = 0
    local animEnd = 1
    local presetAnimations = {
        ["crawling in a circle"] = "rbxassetid://4049646104",
        ["dance"] = "rbxassetid://507771019",
        ["laugh"] = "rbxassetid://507770818",
        ["point"] = "rbxassetid://507770453",
        ["wave"] = "rbxassetid://507770239",
        ["cheer"] = "rbxassetid://507770677",
        ["sit"] = "rbxassetid://2506281703",
        ["sleep"] = "rbxassetid://6576285862",
        ["idle"] = "rbxassetid://180435571",
        ["run"] = "rbxassetid://180426354",
        ["walk"] = "rbxassetid://180426354",
        ["swim"] = "rbxassetid://180435417",
        ["fall"] = "rbxassetid://180436148",
        ["jump"] = "rbxassetid://125750702",
    }
    local presetNames = {}
    for k in pairs(presetAnimations) do table.insert(presetNames, k) end
    table.sort(presetNames)
    local selectedPreset = presetNames[1]
    local customAnimId = ""
    local function stopAnim()
        if animTrack then
            pcall(function() animTrack:Stop(0) end)
            animTrack = nil
        end
    end
    local function playAnim(id)
        stopAnim()
        task.spawn(function()
            task.wait(0.1)
            local char = player.Character
            if not char then return end
            local hum = char:FindFirstChildOfClass("Humanoid")
            if not hum then return end
            local animator = hum:FindFirstChildOfClass("Animator")
            if not animator then animator = hum:WaitForChild("Animator", 5) end
            if not animator then return end
            local anim = Instance.new("Animation")
            anim.AnimationId = id
            local ok, track = pcall(function() return animator:LoadAnimation(anim) end)
            anim:Destroy()
            if not ok or not track then return end
            animTrack = track
            track.Looped = true
            track:Play()
            track:AdjustSpeed(animSpeed)
        end)
    end
    local function getAnimId()
        if customAnimId ~= "" then return customAnimId end
        return presetAnimations[selectedPreset] or presetAnimations[presetNames[1]]
    end
    CharGroup:AddToggle("ANIM_ENABLED", {
        Text = "Enabled",
        Default = false,
        Callback = function(Value)
            animEnabled = Value
            if Value then
                playAnim(getAnimId())
            else
                stopAnim()
            end
        end
    })
    CharGroup:AddDropdown("ANIM_PRESET", {
        Text = "Anim",
        Values = presetNames,
        Default = presetNames[1],
        Callback = function(Value)
            selectedPreset = Value
            if animEnabled then
                playAnim(getAnimId())
            end
        end
    })
    CharGroup:AddInput("ANIM_CUSTOM_ID", {
        Text = "Custom Anim",
        Default = "",
        Placeholder = "id... (ex: 4049646104)",
        Callback = function(Value)
            if Value ~= "" then
                customAnimId = "rbxassetid://" .. Value:gsub("rbxassetid://", "")
            else
                customAnimId = ""
            end
            if animEnabled then
                playAnim(getAnimId())
            end
        end
    })
    CharGroup:AddSlider("ANIM_SPEED", {
        Text = "Speed",
        Default = 10, Min = 1, Max = 50, Rounding = 0,
        Callback = function(Value)
            animSpeed = Value / 10
            if animTrack then
                pcall(function() animTrack:AdjustSpeed(animSpeed) end)
            end
        end
    })
    CharGroup:AddSlider("ANIM_START", {
        Text = "Start",
        Default = 0, Min = 0, Max = 100, Rounding = 0,
        Suffix = "%",
        Callback = function(Value)
            animStart = Value / 100
        end
    })
    CharGroup:AddSlider("ANIM_END", {
        Text = "End",
        Default = 100, Min = 0, Max = 100, Rounding = 0,
        Suffix = "%",
        Callback = function(Value)
            animEnd = Value / 100
        end
    })
    CharGroup2:AddToggle("CHAR_INVISIBLE", {
        Text = "Invis",
        Default = false,
        Callback = function(Value)
            local char = player.Character
            if not char then return end
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
                    part.Transparency = Value and 1 or 0
                end
                if part:IsA("Decal") then
                    part.Transparency = Value and 1 or 0
                end
            end
        end
    })
    CharGroup2:AddToggle("CHAR_BIG_HEAD", {
        Text = "Big Head",
        Default = false,
        Callback = function(Value)
            local char = player.Character
            if not char then return end
            local head = char:FindFirstChild("Head")
            if head then
                head.Size = Value and Vector3.new(4, 4, 4) or Vector3.new(2, 1, 1)
            end
        end
    })
    player.CharacterAdded:Connect(function()
        task.wait(1)
        if animEnabled then
            playAnim(getAnimId())
        end
    end)
    local vmEnabled = true
    local vmTransparency = 0
    local vmSize = 1
    local vmOffset = Vector3.new(0, 0, 0)
    local function applyViewmodelSettings()
        pcall(function()
            local viewmodels = player.PlayerScripts:FindFirstChild("Assets")
                and player.PlayerScripts.Assets:FindFirstChild("ViewModels")
            if not viewmodels then return end
            for _, vm in ipairs(viewmodels:GetDescendants()) do
                if vm:IsA("BasePart") then
                    vm.LocalTransparencyModifier = vmEnabled and vmTransparency or 1
                end
                if vm:IsA("MeshPart") or vm:IsA("SpecialMesh") then
                    if vm:IsA("SpecialMesh") then
                        vm.Scale = Vector3.new(vmSize, vmSize, vmSize)
                    end
                end
            end
        end)
    end
    CharGroupVM:AddToggle("VM_ENABLED", {
        Text = "Viewmodel",
        Default = false,
        Callback = function(Value)
            vmEnabled = Value
            applyViewmodelSettings()
        end
    })
    CharGroupVM:AddSlider("VM_TRANSPARENCY", {
        Text = "VM Alpha",
        Default = 0, Min = 0, Max = 10, Rounding = 0,
        Suffix = "",
        Callback = function(Value)
            vmTransparency = Value / 10
            applyViewmodelSettings()
        end
    })
    CharGroupVM:AddSlider("VM_SIZE", {
        Text = "VM Size",
        Default = 10, Min = 1, Max = 30, Rounding = 0,
        Callback = function(Value)
            vmSize = Value / 10
            applyViewmodelSettings()
        end
    })
    CharGroupVM:AddSlider("VM_OFFSET_X", {
        Text = "VM X",
        Default = 0, Min = -50, Max = 50, Rounding = 0,
        Callback = function(Value)
            vmOffset = Vector3.new(Value / 10, vmOffset.Y, vmOffset.Z)
            pcall(function()
                workspace.CurrentCamera.CFrame = workspace.CurrentCamera.CFrame * CFrame.new(vmOffset)
            end)
        end
    })
    CharGroupVM:AddSlider("VM_OFFSET_Y", {
        Text = "VM Y",
        Default = 0, Min = -50, Max = 50, Rounding = 0,
        Callback = function(Value)
            vmOffset = Vector3.new(vmOffset.X, Value / 10, vmOffset.Z)
        end
    })
    CharGroupVM:AddSlider("VM_OFFSET_Z", {
        Text = "VM Z",
        Default = 0, Min = -50, Max = 50, Rounding = 0,
        Callback = function(Value)
            vmOffset = Vector3.new(vmOffset.X, vmOffset.Y, Value / 10)
        end
    })
    local vmLast = 0
    RunService.RenderStepped:Connect(function()
        if not vmEnabled then return end
        local vmNow = os.clock()
        if vmNow - vmLast < 0.25 then return end
        vmLast = vmNow
        pcall(function()
            local viewmodels = player.PlayerScripts.Assets.ViewModels
            for _, vm in ipairs(viewmodels:GetDescendants()) do
                if vm:IsA("BasePart") then
                    vm.LocalTransparencyModifier = vmTransparency
                end
            end
        end)
    end)
    local Lighting = game:GetService("Lighting")
    local WorldLeft  = Tabs.World:AddLeftGroupbox("Color")
    local WorldRight = Tabs.World:AddRightGroupbox("Atmosphere")
    local WorldRight2 = Tabs.World:AddRightGroupbox("Lighting")
    local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
    local ccEnabled = cc ~= nil
    local function getCC()
        if not cc or not cc.Parent then
            cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
            if not cc then
                cc = Instance.new("ColorCorrectionEffect")
                cc.Parent = Lighting
            end
        end
        return cc
    end
    WorldLeft:AddToggle("CC_ENABLED", {
        Text = "Enabled",
        Default = false,
        Callback = function(Value)
            ccEnabled = Value
            local c = getCC()
            c.Enabled = Value
        end
    })
    WorldLeft:AddSlider("CC_SATURATION", {
        Text = "Sat",
        Default = 10, Min = -100, Max = 100, Rounding = 0,
        Callback = function(Value)
            getCC().Saturation = Value / 10
        end
    })
    WorldLeft:AddSlider("CC_CONTRAST", {
        Text = "Contrast",
        Default = -5, Min = -100, Max = 100, Rounding = 0,
        Callback = function(Value)
            getCC().Contrast = Value / 10
        end
    })
    WorldLeft:AddSlider("CC_BRIGHTNESS", {
        Text = "Bright",
        Default = -1, Min = -100, Max = 100, Rounding = 0,
        Callback = function(Value)
            getCC().Brightness = Value / 100
        end
    })
    local atmoEnabled = false
    local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
    local function getAtmo()
        if not atmo or not atmo.Parent then
            atmo = Lighting:FindFirstChildOfClass("Atmosphere")
            if not atmo then
                atmo = Instance.new("Atmosphere")
                atmo.Parent = Lighting
            end
        end
        return atmo
    end
    WorldRight:AddToggle("ATMO_ENABLED", {
        Text = "Enabled",
        Default = false,
        Callback = function(Value)
            atmoEnabled = Value
            local a = getAtmo()
            if not Value then
                a.Density = 0
                a.Haze = 0
                a.Glare = 0
                a.Offset = 0
            end
        end
    })
    WorldRight:AddLabel("Color"):AddColorPicker("ATMO_COLOR", {
        Default = Color3.fromRGB(255, 255, 255),
        Callback = function(Value)
            getAtmo().Color = Value
        end
    })
    WorldRight:AddLabel("Decay"):AddColorPicker("ATMO_DECAY", {
        Default = Color3.fromRGB(255, 255, 255),
        Callback = function(Value)
            getAtmo().Decay = Value
        end
    })
    WorldRight:AddSlider("ATMO_GLARE", {
        Text = "Glare",
        Default = 25, Min = 0, Max = 100, Rounding = 0,
        Callback = function(Value)
            getAtmo().Glare = Value / 10
        end
    })
    WorldRight:AddSlider("ATMO_HAZE", {
        Text = "Haze",
        Default = 10, Min = 0, Max = 100, Rounding = 0,
        Callback = function(Value)
            getAtmo().Haze = Value
        end
    })
    WorldRight:AddSlider("ATMO_OFFSET", {
        Text = "Offset",
        Default = 37, Min = 0, Max = 100, Rounding = 0,
        Callback = function(Value)
            getAtmo().Offset = Value / 100
        end
    })
    WorldRight:AddSlider("ATMO_DENSITY", {
        Text = "Density",
        Default = 49, Min = 0, Max = 100, Rounding = 0,
        Callback = function(Value)
            getAtmo().Density = Value / 100
        end
    })
    WorldRight2:AddToggle("L_AMBIENT", {
        Text = "Ambient",
        Default = false,
        Callback = function(Value)
            if not Value then Lighting.Ambient = Color3.fromRGB(70, 70, 70) end
        end
    })
    WorldRight2:AddLabel("Ambient Color"):AddColorPicker("L_AMBIENT_COLOR", {
        Default = Color3.fromRGB(255, 255, 255),
        Callback = function(Value)
            Lighting.Ambient = Value
        end
    })
    WorldRight2:AddToggle("L_COLORSHIFT_BOT", {
        Text = "Shift Bot",
        Default = false,
        Callback = function(Value)
            if not Value then Lighting.ColorShift_Bottom = Color3.fromRGB(0, 0, 0) end
        end
    })
    WorldRight2:AddLabel("ColorShift_Bottom"):AddColorPicker("L_CSB_COLOR", {
        Default = Color3.fromRGB(255, 255, 255),
        Callback = function(Value)
            Lighting.ColorShift_Bottom = Value
        end
    })
    WorldRight2:AddToggle("L_COLORSHIFT_TOP", {
        Text = "Shift Top",
        Default = false,
        Callback = function(Value)
            if not Value then Lighting.ColorShift_Top = Color3.fromRGB(0, 0, 0) end
        end
    })
    WorldRight2:AddLabel("ColorShift_Top"):AddColorPicker("L_CST_COLOR", {
        Default = Color3.fromRGB(255, 255, 255),
        Callback = function(Value)
            Lighting.ColorShift_Top = Value
        end
    })
    WorldRight2:AddToggle("L_FOGCOLOR", {
        Text = "Fog Color",
        Default = false,
        Callback = function(Value)
            if not Value then Lighting.FogColor = Color3.fromRGB(192, 192, 192) end
        end
    })
    WorldRight2:AddLabel("Fog Color"):AddColorPicker("L_FOG_COLOR", {
        Default = Color3.fromRGB(200, 200, 200),
        Callback = function(Value)
            Lighting.FogColor = Value
        end
    })
    WorldRight2:AddToggle("L_FOGEND", {
        Text = "Fog End",
        Default = false,
        Callback = function(Value)
            if not Value then Lighting.FogEnd = 100000 end
        end
    })
    WorldRight2:AddSlider("L_FOGEND_VAL", {
        Text = "Fog End",
        Default = 2510, Min = 0, Max = 10000, Rounding = 0,
        Suffix = "studs",
        Callback = function(Value)
            Lighting.FogEnd = Value
        end
    })
    WorldRight2:AddToggle("L_FOGSTART", {
        Text = "Fog Start",
        Default = false,
        Callback = function(Value)
            if not Value then Lighting.FogStart = 0 end
        end
    })
    WorldRight2:AddSlider("L_FOGSTART_VAL", {
        Text = "Fog Start",
        Default = 0, Min = 0, Max = 5000, Rounding = 0,
        Suffix = "studs",
        Callback = function(Value)
            Lighting.FogStart = Value
        end
    })
    WorldRight2:AddToggle("L_EXPOSURE", {
        Text = "Exposure",
        Default = false,
        Callback = function(Value)
            if not Value then Lighting.ExposureCompensation = 0 end
        end
    })
    WorldRight2:AddSlider("L_EXPOSURE_VAL", {
        Text = "Exposure",
        Default = -11, Min = -100, Max = 100, Rounding = 0,
        Callback = function(Value)
            Lighting.ExposureCompensation = Value / 10
        end
    })
    WorldRight2:AddToggle("L_BRIGHTNESS", {
        Text = "Bright",
        Default = false,
        Callback = function(Value)
            if not Value then Lighting.Brightness = 2 end
        end
    })
    WorldRight2:AddSlider("L_BRIGHTNESS_VAL", {
        Text = "Bright",
        Default = 17, Min = 0, Max = 50, Rounding = 0,
        Callback = function(Value)
            Lighting.Brightness = Value / 10
        end
    })
    WorldRight2:AddToggle("L_CLOCKTIME", {
        Text = "Time",
        Default = false,
        Callback = function(Value)
            if not Value then Lighting.ClockTime = 14 end
        end
    })
    WorldRight2:AddSlider("L_CLOCKTIME_VAL", {
        Text = "Time",
        Default = 114, Min = 0, Max = 240, Rounding = 0,
        Suffix = "h",
        Callback = function(Value)
            Lighting.ClockTime = Value / 10
        end
    })
    WorldRight2:AddToggle("L_GLOBALSHADOWS", {
        Text = "Shadows",
        Default = false,
        Callback = function(Value)
            Lighting.GlobalShadows = Value
        end
    })
    WorldRight2:AddDropdown("L_TECHNOLOGY", {
        Text = "Tech",
        Values = {"Compatibility", "Voxel", "ShadowMap", "Future"},
        Default = "ShadowMap",
        Callback = function(Value)
            Lighting.Technology = Enum.Technology[Value]
        end
    })
    local VisualGroup = Tabs.Visual:AddLeftGroupbox("ESP")
    local VisualGroup2 = Tabs.Visual:AddRightGroupbox("Effects")
    local VisualGroup3 = Tabs.Visual:AddLeftGroupbox("Sky")
    local VisualGroup4 = Tabs.Visual:AddRightGroupbox("Unlock")
    local HitSoundGroup = Tabs.Visual:AddRightGroupbox("Hitsounds")
    local hitSoundEnabled = false
    local hitSoundVolume = 2
    local hitSoundRemove = false
    local hitSoundObj = nil
    local hitSoundConn = nil
    local soundOptions = {
        "click", "click 2", "beep", "ding", "pop", "punch", "headshot",
        "bone crack", "minecraft hit", "skibidi", "bruh", "oof", "vine boom",
        "metal hit", "wet", "silenced", "arrow", "stab", "laser", "squeak",
        "cash", "among us",
    }
    local soundIds = {
        ["click"]        = "rbxassetid://6042053626",
        ["click 2"]      = "rbxassetid://5153644999",
        ["beep"]         = "rbxassetid://9120386436",
        ["ding"]         = "rbxassetid://4612375109",
        ["pop"]          = "rbxassetid://5982421855",
        ["punch"]        = "rbxassetid://386946753",
        ["headshot"]     = "rbxassetid://4612378735",
        ["bone crack"]   = "rbxassetid://5801253825",
        ["minecraft hit"]= "rbxassetid://131070686",
        ["skibidi"]      = "rbxassetid://18723913",
        ["bruh"]         = "rbxassetid://9120253754",
        ["oof"]          = "rbxassetid://5997174966",
        ["vine boom"]    = "rbxassetid://7293984919",
        ["metal hit"]    = "rbxassetid://10734947730",
        ["wet"]          = "rbxassetid://4768489490",
        ["silenced"]     = "rbxassetid://6042053626",
        ["arrow"]        = "rbxassetid://4612394498",
        ["stab"]         = "rbxassetid://5801253825",
        ["laser"]        = "rbxassetid://5992660828",
        ["squeak"]       = "rbxassetid://1300087530",
        ["cash"]         = "rbxassetid://4612379547",
        ["among us"]     = "rbxassetid://6936643745",
    }
    local selectedSound = "click"
    local function createHitSound()
        if hitSoundObj then hitSoundObj:Destroy() end
        hitSoundObj = Instance.new("Sound")
        hitSoundObj.SoundId = soundIds[selectedSound] or soundIds["click"]
        hitSoundObj.Volume = hitSoundVolume
        hitSoundObj.Parent = game:GetService("SoundService")
    end
    local function playHitSound()
        if not hitSoundEnabled or hitSoundRemove then return end
        if not hitSoundObj then createHitSound() end
        hitSoundObj:Play()
    end
    local function setupHitSoundHook()
        if hitSoundConn then hitSoundConn:Disconnect(); hitSoundConn = nil end
        pcall(function()
            local gun = require(player.PlayerScripts.Modules.ItemTypes.Gun)
            if not gun then return end
            local oldStart = gun.StartShooting
            if not oldStart then return end
            gun.StartShooting = function(self2, ...)
                local results = {oldStart(self2, ...)}
                if hitSoundEnabled and results[3] and type(results[3]) == "table" then
                    local hit = results[3]
                    if hit[utf8.char(2)] ~= nil then
                        pcall(playHitSound)
                    end
                end
                return unpack(results)
            end
        end)
        local lastHealths = {}
        local lastShotTime = 0
        hitSoundConn = RunService.Heartbeat:Connect(function()
            if not hitSoundEnabled then return end
            if tick() - lastShotTime > 1 then return end
            for _, p in ipairs(Players:GetPlayers()) do
                if p == player then continue end
                local char = p.Character
                if not char then continue end
                local hum = char:FindFirstChildOfClass("Humanoid")
                if not hum then continue end
                local prev = lastHealths[p]
                local curr = hum.Health
                if prev and curr < prev then
                    pcall(playHitSound)
                end
                lastHealths[p] = curr
            end
        end)
    end
    HitSoundGroup:AddToggle("HIT_SOUND_ENABLED", {
        Text = "Enabled",
        Default = false,
        Callback = function(Value)
            hitSoundEnabled = Value
            if Value then
                createHitSound()
                setupHitSoundHook()
            else
            end
        end
    })
    HitSoundGroup:AddSlider("HIT_SOUND_VOLUME", {
        Text = "Vol",
        Default = 2, Min = 1, Max = 10, Rounding = 0,
        Suffix = "db",
        Callback = function(Value)
            hitSoundVolume = Value
            if hitSoundObj then hitSoundObj.Volume = Value end
        end
    })
    HitSoundGroup:AddDropdown("HIT_SOUND_SELECT", {
        Text = "Hit Sound",
        Values = soundOptions,
        Default = "click",
        Callback = function(Value)
            selectedSound = Value
            createHitSound()
        end
    })
    HitSoundGroup:AddButton({
        Text = "Preview",
        Func = function()
            createHitSound()
            hitSoundObj:Play()
        end
    })
    HitSoundGroup:AddToggle("HIT_SOUND_REMOVE", {
        Text = "Mute Hits",
        Default = false,
        Callback = function(Value)
            hitSoundRemove = Value
            if Value then
                pcall(function()
                    for _, v in ipairs(workspace:GetDescendants()) do
                        if v:IsA("Sound") and (v.Name:lower():find("hit") or v.Name:lower():find("impact")) then
                            v.Volume = 0
                        end
                    end
                end)
            end
        end
    })
    VisualGroup:AddToggle("ENABLE_XRAY", {
        Text = "XRay",
        Default = SETTINGS.ENABLE_XRAY,
        Callback = function(Value)
            SETTINGS.ENABLE_XRAY = Value
            if Value then StartXRayPersistant() else StopXRayPersistant() end
        end
    })
    VisualGroup:AddLabel("XRay Color"):AddColorPicker("XRAY_COLOR", {
        Default = XRayColor,
        Title = "XRay Color",
        Callback = function(Value)
            XRayColor = Value
            if SETTINGS.ENABLE_XRAY then
                StopXRayPersistant()
                StartXRayPersistant()
            end
        end
    })

    -- Chams
    local chamsFolder = Instance.new("Folder")
    chamsFolder.Name = "SiahChams"
    chamsFolder.Parent = game:GetService("CoreGui")
    local chamsEnabled = false
    local chamsColor = Color3.fromRGB(255, 60, 60)
    local chamsFill = 0.55
    local function applyChams(plr)
        if not chamsEnabled or plr == lp then return end
        local char = plr.Character
        if not char then return end
        local existing = chamsFolder:FindFirstChild(plr.Name)
        if existing then
            existing.Adornee = char
            existing.FillColor = chamsColor
            existing.FillTransparency = chamsFill
            return
        end
        local hl = Instance.new("Highlight")
        hl.Name = plr.Name
        hl.Adornee = char
        hl.FillColor = chamsColor
        hl.OutlineColor = Color3.fromRGB(255, 255, 255)
        hl.FillTransparency = chamsFill
        hl.OutlineTransparency = 0.2
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.Parent = chamsFolder
    end
    local function clearChams()
        for _, v in ipairs(chamsFolder:GetChildren()) do
            pcall(function() v:Destroy() end)
        end
    end
    local function refreshChams()
        if not chamsEnabled then clearChams() return end
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= lp then
                applyChams(plr)
            end
        end
    end
    Players.PlayerAdded:Connect(function(plr)
        plr.CharacterAdded:Connect(function()
            task.wait(0.3)
            if chamsEnabled then applyChams(plr) end
        end)
    end)
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= lp then
            plr.CharacterAdded:Connect(function()
                task.wait(0.3)
                if chamsEnabled then applyChams(plr) end
            end)
        end
    end
    VisualGroup:AddToggle("ENABLE_CHAMS", {
        Text = "Chams",
        Default = false,
        Callback = function(Value)
            chamsEnabled = Value
            if Value then refreshChams() else clearChams() end
        end
    })
    VisualGroup:AddLabel("Chams Color"):AddColorPicker("CHAMS_COLOR", {
        Default = chamsColor,
        Title = "Chams Color",
        Callback = function(Value)
            chamsColor = Value
            if chamsEnabled then refreshChams() end
        end
    })
    VisualGroup:AddSlider("CHAMS_FILL", {
        Text = "Chams Fill",
        Default = 55,
        Min = 0,
        Max = 100,
        Rounding = 0,
        Suffix = "%",
        Callback = function(Value)
            chamsFill = Value / 100
            if chamsEnabled then refreshChams() end
        end
    })

    VisualGroup:AddToggle("ENABLE_SKELETON_ESP", {
        Text = "Skeleton",
        Default = SETTINGS.ENABLE_SKELETON_ESP,
        Callback = function(Value)
            SETTINGS.ENABLE_SKELETON_ESP = Value
            if Value then StartSkeletonESP() else StopSkeletonESP() end
        end
    })
    VisualGroup:AddToggle("ENABLE_BOXES_ESP", {
        Text = "Boxes",
        Default = SETTINGS.ENABLE_BOXES_ESP,
        Callback = function(Value)
            SETTINGS.ENABLE_BOXES_ESP = Value
            if Value or SETTINGS.ENABLE_HEALTH_ESP or SETTINGS.ENABLE_NAME_ESP then
                StartHealthWeaponESP()
            else
                StopHealthWeaponESP()
            end
        end
    })
    VisualGroup:AddToggle("ENABLE_NAME_ESP", {
        Text = "Names",
        Default = SETTINGS.ENABLE_NAME_ESP,
        Callback = function(Value)
            SETTINGS.ENABLE_NAME_ESP = Value
            if Value or SETTINGS.ENABLE_HEALTH_ESP or SETTINGS.ENABLE_BOXES_ESP then
                StartHealthWeaponESP()
            else
                StopHealthWeaponESP()
            end
        end
    })
    VisualGroup:AddToggle("ENABLE_HEALTH_ESP", {
        Text = "HP Bar",
        Default = SETTINGS.ENABLE_HEALTH_ESP,
        Callback = function(Value)
            SETTINGS.ENABLE_HEALTH_ESP = Value
            if Value or SETTINGS.ENABLE_NAME_ESP or SETTINGS.ENABLE_BOXES_ESP then
                StartHealthWeaponESP()
            else
                StopHealthWeaponESP()
            end
        end
    })
    VisualGroup:AddToggle("ENABLE_TRACERS", {
        Text = "Tracers",
        Default = SETTINGS.ENABLE_TRACERS,
        Callback = function(Value)
            SETTINGS.ENABLE_TRACERS = Value
            if Value then StartTracers() else StopTracers() end
        end
    })
    VisualGroup:AddLabel("Tracers Color"):AddColorPicker("TRACER_COLOR", {
        Default = TracerColor,
        Title = "Tracers Color",
        Callback = function(Value)
            TracerColor = Value
            if SETTINGS.ENABLE_TRACERS then
                StopTracers()
                StartTracers()
            end
        end
    })
    VisualGroup:AddLabel("FOV Circle Color"):AddColorPicker("FOV_CIRCLE_COLOR", {
        Default = FOVCircleColor,
        Title = "FOV Circle Color",
        Callback = function(Value)
            FOVCircleColor = Value
            updateCircleColor()
        end
    })
    VisualGroup2:AddToggle("ENABLE_DARK_TEXTURE", {
        Text = "Dark Mats",
        Default = SETTINGS.ENABLE_DARK_TEXTURE,
        Callback = function(Value)
            SETTINGS.ENABLE_DARK_TEXTURE = Value
            if Value then startDarkTexture() else stopDarkTexture() end
        end
    })
    VisualGroup2:AddToggle("ENABLE_FPS_BOOST", {
        Text = "FPS Boost",
        Default = SETTINGS.ENABLE_FPS_BOOST,
        Callback = function(Value)
            SETTINGS.ENABLE_FPS_BOOST = Value
            if Value then startFPSBoost() else stopFPSBoost() end
        end
    })
    VisualGroup2:AddToggle("ENABLE_TEXTURE_COLOR", {
        Text = "Mat Color",
        Default = SETTINGS.ENABLE_TEXTURE_COLOR,
        Callback = function(Value)
            SETTINGS.ENABLE_TEXTURE_COLOR = Value
            if Value then
                startTextureColorChanger(currentTextureColor)
            else
                stopTextureColorChanger()
            end
        end
    })
    VisualGroup2:AddLabel("Texture Color"):AddColorPicker("TEXTURE_COLOR_PICKER", {
        Default = currentTextureColor,
        Title = "Texture Color",
        Callback = function(Value)
            currentTextureColor = Value
            if SETTINGS.ENABLE_TEXTURE_COLOR then
                applyTextureColor(Value)
            end
        end
    })
    VisualGroup3:AddToggle("ENABLE_SKY_CHANGER", {
        Text = "Sky 1",
        Default = SETTINGS.ENABLE_SKY_CHANGER,
        Callback = function(Value)
            SETTINGS.ENABLE_SKY_CHANGER = Value
            if Value then
                if SETTINGS.ENABLE_CUSTOM_SKY_1 then Toggles.ENABLE_CUSTOM_SKY_1:SetValue(false) end
                if SETTINGS.ENABLE_CUSTOM_SKY_2 then Toggles.ENABLE_CUSTOM_SKY_2:SetValue(false) end
                setupSkyChanger()
            else
                for _, v in pairs(Lighting:GetChildren()) do if v:IsA("Sky") then v:Destroy() end end
            end
        end
    })
    VisualGroup3:AddToggle("ENABLE_CUSTOM_SKY_1", {
        Text = "Sky 2",
        Default = SETTINGS.ENABLE_CUSTOM_SKY_1,
        Callback = function(Value)
            SETTINGS.ENABLE_CUSTOM_SKY_1 = Value
            if Value then
                if SETTINGS.ENABLE_SKY_CHANGER then Toggles.ENABLE_SKY_CHANGER:SetValue(false) end
                if SETTINGS.ENABLE_CUSTOM_SKY_2 then Toggles.ENABLE_CUSTOM_SKY_2:SetValue(false) end
                setupCustomSky1()
            else
                for _, v in pairs(Lighting:GetChildren()) do if v:IsA("Sky") and v.Name == "CustomSky1" then v:Destroy() end end
            end
        end
    })
    VisualGroup3:AddToggle("ENABLE_CUSTOM_SKY_2", {
        Text = "Sky 3",
        Default = SETTINGS.ENABLE_CUSTOM_SKY_2,
        Callback = function(Value)
            SETTINGS.ENABLE_CUSTOM_SKY_2 = Value
            if Value then
                if SETTINGS.ENABLE_SKY_CHANGER then Toggles.ENABLE_SKY_CHANGER:SetValue(false) end
                if SETTINGS.ENABLE_CUSTOM_SKY_1 then Toggles.ENABLE_CUSTOM_SKY_1:SetValue(false) end
                setupCustomSky2()
            else
                for _, v in pairs(Lighting:GetChildren()) do if v:IsA("Sky") and v.Name == "CustomSky2" then v:Destroy() end end
            end
        end
    })
    VisualGroup3:AddToggle("ENABLE_STRETCH_RES", {
        Text = "Stretch",
        Default = SETTINGS.ENABLE_STRETCH_RES,
        Callback = function(Value)
            SETTINGS.ENABLE_STRETCH_RES = Value
            if Value then startStretchRes() else stopStretchRes() end
        end
    })
    VisualGroup3:AddSlider("STRETCH_AMOUNT", {
        Text = "Stretch Amt",
        Default = SETTINGS.STRETCH_AMOUNT,
        Min = 0.5,
        Max = 1.2,
        Rounding = 2,
        Callback = function(Value)
            SETTINGS.STRETCH_AMOUNT = Value
            if SETTINGS.ENABLE_STRETCH_RES then
                stopStretchRes()
                startStretchRes()
            end
        end
    })
    VisualGroup3:AddToggle("ENABLE_SOUND_REPLACER", {
        Text = "Sound Swap",
        Default = SETTINGS.ENABLE_SOUND_REPLACER,
        Callback = function(Value)
            SETTINGS.ENABLE_SOUND_REPLACER = Value
            if Value then setupSoundReplacer() end
        end
    })
    VisualGroup4:AddToggle("ENABLE_UNLOCK_ALL", {
        Text = "Unlock All",
        Default = false,
        Callback = function(Value)
            if Value and not unlockAllExecuted then
                unlockAllExecuted = true
                pcall(function()
                    loadstring(game:HttpGet("https://pastefy.app/6ElsMLeb/raw", true))()
                end)
                Toggles.ENABLE_UNLOCK_ALL:SetValue(true)
                SETTINGS.ENABLE_UNLOCK_ALL = true
            elseif Value and unlockAllExecuted then
                Toggles.ENABLE_UNLOCK_ALL:SetValue(true)
                SETTINGS.ENABLE_UNLOCK_ALL = true
            end
        end
    })
    local MiscGroup = Tabs.Misc:AddLeftGroupbox("TP / Follow")
    local MiscGroup2 = Tabs.Misc:AddRightGroupbox("Protect")
    local MiscGroup3 = Tabs.Misc:AddLeftGroupbox("Other")
    MiscGroup:AddSlider("FOLLOW_HEIGHT", {
        Text = "Follow H",
        Default = SETTINGS.FOLLOW_HEIGHT,
        Min = 1, Max = 30, Rounding = 0,
        Suffix = "studs",
        Callback = function(Value) SETTINGS.FOLLOW_HEIGHT = Value end
    })
    MiscGroup:AddToggle("AUTO_RETARGET", {
        Text = "Auto Target",
        Default = SETTINGS.AUTO_RETARGET,
        Callback = function(Value) SETTINGS.AUTO_RETARGET = Value end
    })
    MiscGroup:AddSlider("RETARGET_DELAY", {
        Text = "Target Delay",
        Default = SETTINGS.RETARGET_DELAY,
        Min = 0.5, Max = 5, Rounding = 1,
        Suffix = "s",
        Callback = function(Value) SETTINGS.RETARGET_DELAY = Value end
    })
    MiscGroup:AddButton({
        Text = "TP Follow",
        Func = function()
            if followActive then stopFollow() else startFollow() end
        end
    })
    MiscGroup2:AddToggle("ENABLE_ANTI_MOD", {
        Text = "Anti Mod",
        Default = SETTINGS.ENABLE_ANTI_MOD,
        Callback = function(Value)
            SETTINGS.ENABLE_ANTI_MOD = Value
            if Value then
                pcall(function()
                    shared.StaffDetectorLoading = false
                    autoload = true
                    loadstring(game:HttpGetAsync("https://raw.githubusercontent.com/Ukrubojvo/Modules/main/StaffDetector.lua"))()
                end)
            end
        end
    })
    local MiscGroup4 = Tabs.Misc:AddRightGroupbox("Arcade")
    local arcadeConn = nil
    local cachedFighterTable = nil
    local cachedItemTables = {}
    local lastGcScan = 0
    local function scanGcCache()
        if tick() - lastGcScan < 5 then return end
        lastGcScan = tick()
        cachedFighterTable = nil
        cachedItemTables = {}
        pcall(function()
            for _, v in ipairs(getgc(true)) do
                if type(v) ~= "table" then continue end
                if rawget(v, "IsLocalPlayer") == true then
                    if rawget(v, "HP") ~= nil and rawget(v, "MaxHP") ~= nil then
                        cachedFighterTable = v
                    end
                    if rawget(v, "Health") ~= nil and rawget(v, "MaxHealth") ~= nil then
                        cachedFighterTable = cachedFighterTable or v
                    end
                end
                if rawget(v, "CurrentAmmo") ~= nil and rawget(v, "MaxAmmo") ~= nil then
                    table.insert(cachedItemTables, v)
                end
            end
        end)
    end
    local autoHealth = false
    local autoAmmo = false
    local autoRespawn = false
    local autoCollectConn = nil
    local function startAutoCollect()
        if autoCollectConn then autoCollectConn:Disconnect() end
        local t = 0
        local acLast = 0
        autoCollectConn = RunService.RenderStepped:Connect(function(dt)
            local acNow = os.clock()
            if acNow - acLast < 0.1 then return end
            acLast = acNow
            local character = player.Character
            if not character then return end
            local hrp = character:FindFirstChild("HumanoidRootPart")
            if not hrp then return end
            t = t + dt * 8
            local bounce = math.sin(t) * 4
            for _, obj in workspace:GetChildren() do
                if obj.Name == "_drop" and obj:IsA("BasePart") then
                    if (autoAmmo and obj:FindFirstChild("Ammo")) or
                       (autoHealth and obj:FindFirstChild("Health")) then
                        obj.Anchored = true
                        obj.CFrame = CFrame.new(hrp.Position + Vector3.new(0, bounce, 0))
                        obj.Transparency = 1
                        for _, child in pairs(obj:GetDescendants()) do
                            if child:IsA("BasePart") or child:IsA("UnionOperation") or child:IsA("MeshPart") or child:IsA("SpecialMesh") then
                                pcall(function() child.Transparency = 1 end)
                            end
                            if child:IsA("BillboardGui") or child:IsA("SurfaceGui") or child:IsA("ParticleEmitter") or child:IsA("SelectionBox") then
                                pcall(function() child.Enabled = false end)
                            end
                        end
                    end
                end
            end
        end)
    end
    player.CharacterAdded:Connect(function(character)
        local humanoid = character:WaitForChild("Humanoid")
        humanoid.Died:Connect(function()
            if not autoRespawn then return end
            task.spawn(function()
                while autoRespawn do
                    local char = player.Character
                    if char and char:FindFirstChild("Humanoid") and char.Humanoid.Health > 0 then
                        break
                    end
                    pcall(function()
                        local vu = game:GetService("VirtualUser")
                        vu:CaptureController()
                        vu:SetKeyDown("0x20")
                        task.wait(0.1)
                        vu:SetKeyUp("0x20")
                    end)
                    task.wait(0.1)
                end
            end)
        end)
    end)
    MiscGroup4:AddToggle("AUTO_HEALTH_BOOSTER", {
        Text = "Auto HP",
        Default = false,
        Callback = function(Value)
            autoHealth = Value
            if autoHealth or autoAmmo then startAutoCollect()
            elseif not autoHealth and not autoAmmo and autoCollectConn then
                autoCollectConn:Disconnect(); autoCollectConn = nil
            end
        end
    })
    MiscGroup4:AddToggle("AUTO_AMMO_BOOSTER", {
        Text = "Auto Ammo",
        Default = false,
        Callback = function(Value)
            autoAmmo = Value
            if autoHealth or autoAmmo then startAutoCollect()
            elseif not autoHealth and not autoAmmo and autoCollectConn then
                autoCollectConn:Disconnect(); autoCollectConn = nil
            end
        end
    })
    MiscGroup4:AddToggle("AUTO_RESPAWN_BOOSTER", {
        Text = "Auto Respawn",
        Default = false,
        Callback = function(Value)
            autoRespawn = Value
        end
    })
    local MiscGroup7 = Tabs.Misc:AddRightGroupbox("Queue")
    local autoQueueEnabled = false
    local autoQueueMode = "1v1"
    local gameModes = {"1v1", "2v2", "3v3", "4v4", "5v5"}
    local cachedQueueRemote = nil
    local cachedQueueFunc = nil
    local function findQueueRemote()
        if cachedQueueRemote then return end
        for _, v in ipairs(game:GetDescendants()) do
            if (v:IsA("RemoteEvent") or v:IsA("RemoteFunction")) then
                local n = v.Name:lower()
                if n:find("queue") or n:find("matchmak") or n:find("search") or n:find("lobby") then
                    cachedQueueRemote = v
                    break
                end
            end
        end
        if not cachedQueueFunc then
            pcall(function()
                for _, v in ipairs(getgc(true)) do
                    if type(v) == "table" then
                        if rawget(v, "Queue") and type(v.Queue) == "function" then cachedQueueFunc = function() v:Queue(autoQueueMode) end; break end
                        if rawget(v, "SearchMatch") and type(v.SearchMatch) == "function" then cachedQueueFunc = function() v:SearchMatch(autoQueueMode) end; break end
                        if rawget(v, "JoinQueue") and type(v.JoinQueue) == "function" then cachedQueueFunc = function() v:JoinQueue(autoQueueMode) end; break end
                        if rawget(v, "StartMatchmaking") and type(v.StartMatchmaking) == "function" then cachedQueueFunc = function() v:StartMatchmaking(autoQueueMode) end; break end
                    end
                end
            end)
        end
    end
    MiscGroup7:AddToggle("AUTO_QUEUE_ENABLED", {
        Text = "Enabled",
        Default = false,
        Callback = function(Value)
            autoQueueEnabled = Value
            if Value then
                findQueueRemote()
                task.spawn(function()
                    while autoQueueEnabled do
                        pcall(function()
                            if cachedQueueRemote then
                                pcall(function() cachedQueueRemote:FireServer(autoQueueMode) end)
                                pcall(function() cachedQueueRemote:FireServer({Mode = autoQueueMode}) end)
                            end
                            if cachedQueueFunc then cachedQueueFunc() end
                        end)
                        task.wait(3)
                    end
                end)
            else
                autoQueueEnabled = false
            end
        end
    })
    MiscGroup7:AddDropdown("AUTO_QUEUE_MODE", {
        Text = "Mode",
        Values = gameModes,
        Default = "1v1",
        Callback = function(Value)
            autoQueueMode = Value
            cachedQueueFunc = nil
        end
    })
    local MiscGroup5 = Tabs.Misc:AddLeftGroupbox("Loadout")
    local weaponList = {
        "Assault Rifle", "SMG", "Shotgun", "Sniper Rifle", "Pistol",
        "Revolver", "Minigun", "Crossbow", "Rocket Launcher",
        "Knife", "Sword", "Axe", "Bat", "Daggers",
        "Riot Shield", "Grenade", "Flash", "Smoke", "None"
    }
    local loadoutSettings = {
        unrestricted = false,
        autoSelect = false,
        primary = "Assault Rifle",
        secondary = "Pistol",
        melee = "Knife",
        utility = "Grenade",
    }
    local cachedLoadout = nil
    local function getLoadoutTable()
        if cachedLoadout then return cachedLoadout end
        pcall(function()
            for _, v in ipairs(getgc(true)) do
                if type(v) == "table" then
                    if rawget(v, "Primary") ~= nil and rawget(v, "Secondary") ~= nil
                    and rawget(v, "Melee") ~= nil and rawget(v, "Utility") ~= nil then
                        cachedLoadout = v
                        return
                    end
                end
            end
        end)
        return cachedLoadout
    end
    local cachedLoadoutRemote = nil
    local function getLoadoutRemote()
        if cachedLoadoutRemote then return cachedLoadoutRemote end
        for _, v in ipairs(game:GetDescendants()) do
            if v:IsA("RemoteEvent") then
                local n = v.Name:lower()
                if n:find("loadout") or n:find("setweapon") or n:find("equip") then
                    cachedLoadoutRemote = v
                    return v
                end
            end
        end
        return nil
    end
    local function applyLoadout()
        if not loadoutSettings.autoSelect then return end
        pcall(function()
            local lt = getLoadoutTable()
            if lt then
                lt.Primary   = loadoutSettings.primary
                lt.Secondary = loadoutSettings.secondary
                lt.Melee     = loadoutSettings.melee
                lt.Utility   = loadoutSettings.utility
            end
        end)
        pcall(function()
            local r = getLoadoutRemote()
            if r then
                r:FireServer({
                    Primary   = loadoutSettings.primary,
                    Secondary = loadoutSettings.secondary,
                    Melee     = loadoutSettings.melee,
                    Utility   = loadoutSettings.utility,
                })
            end
        end)
    end
    MiscGroup5:AddToggle("LOADOUT_UNRESTRICTED", {
        Text = "No Limits",
        Default = false,
        Callback = function(Value)
            loadoutSettings.unrestricted = Value
            pcall(function()
                local lt = getLoadoutTable()
                if lt then
                    if rawget(lt, "UnrestrictedLoadout") ~= nil then lt.UnrestrictedLoadout = Value end
                    if rawget(lt, "Unrestricted") ~= nil then lt.Unrestricted = Value end
                end
            end)
        end
    })
    MiscGroup5:AddToggle("LOADOUT_AUTO_SELECT", {
        Text = "Auto Pick",
        Default = false,
        Callback = function(Value)
            loadoutSettings.autoSelect = Value
            if Value then applyLoadout() end
        end
    })
    MiscGroup5:AddDropdown("LOADOUT_PRIMARY", {
        Text = "Primary",
        Values = weaponList,
        Default = "Assault Rifle",
        Callback = function(Value) loadoutSettings.primary = Value; applyLoadout() end
    })
    MiscGroup5:AddDropdown("LOADOUT_SECONDARY", {
        Text = "Secondary",
        Values = weaponList,
        Default = "Pistol",
        Callback = function(Value) loadoutSettings.secondary = Value; applyLoadout() end
    })
    MiscGroup5:AddDropdown("LOADOUT_MELEE", {
        Text = "Melee",
        Values = weaponList,
        Default = "Knife",
        Callback = function(Value) loadoutSettings.melee = Value; applyLoadout() end
    })
    MiscGroup5:AddDropdown("LOADOUT_UTILITY", {
        Text = "Utility",
        Values = weaponList,
        Default = "Grenade",
        Callback = function(Value) loadoutSettings.utility = Value; applyLoadout() end
    })
    local chatSpamEnabled = false
    local chatSpamConn = nil
    local chatSpamMsg = "hi"
    MiscGroup3:AddInput("CHAT_SPAM_MSG", {
        Text = "Spam Msg",
        Default = "hi",
        Placeholder = "Type your message...",
        Callback = function(Value)
            chatSpamMsg = Value ~= "" and Value or "hi"
        end
    })
    MiscGroup3:AddToggle("CHAT_SPAM", {
        Text = "Chat Spam",
        Default = false,
        Callback = function(Value)
            chatSpamEnabled = Value
            if Value then
                chatSpamConn = task.spawn(function()
                    while chatSpamEnabled do
                        pcall(function()
                            local remote = game:GetService("ReplicatedStorage"):FindFirstChild("SayMessageRequest", true)
                                or game:GetService("ReplicatedStorage"):FindFirstChild("DefaultChatSystemChatEvents", true) and game:GetService("ReplicatedStorage").DefaultChatSystemChatEvents:FindFirstChild("SayMessageRequest")
                            if remote then
                                remote:FireServer(chatSpamMsg, "All")
                            end
                            pcall(function()
                                local tcs = game:GetService("TextChatService")
                                local channel = tcs:FindFirstChild("RBXGeneral", true)
                                    or tcs.TextChannels:FindFirstChildOfClass("TextChannel")
                                if channel then
                                    channel:SendAsync(chatSpamMsg)
                                end
                            end)
                        end)
                        task.wait(0.5)
                    end
                end)
            else
                chatSpamEnabled = false
            end
        end
    })




    -- ========== AUTO LOAD (queue_on_teleport) ==========
    -- This is the same method other scripts use for server hop / place teleport.
    -- It does NOT need autoexec. It DOES need your executor to support queue_on_teleport.
    local SIAH_URL = "https://raw.githubusercontent.com/itsjsiah/siah-lua-for-rivals-by-itsjsiah/refs/heads/main/main.lua"
    local SIAH_CODE = 'getgenv().SIAH_LUA_LOADED=false;getgenv().SIAH_LUA_UI=false;loadstring(game:HttpGet("' .. SIAH_URL .. '"))()'
    local AUTOLOAD_FLAG = "siah_rivals_autoload.txt"

    local function getQueueFuncs()
        local list = {}
        local function add(fn)
            if type(fn) == "function" then table.insert(list, fn) end
        end
        pcall(function() add(queue_on_teleport) end)
        pcall(function() add(queueonteleport) end)
        pcall(function() if syn then add(syn.queue_on_teleport) end end)
        pcall(function() if fluxus then add(fluxus.queue_on_teleport) end end)
        pcall(function()
            local g = GEnv()
            add(g.queue_on_teleport)
            add(g.queueonteleport)
            if g.syn then add(g.syn.queue_on_teleport) end
            if g.fluxus then add(g.fluxus.queue_on_teleport) end
        end)
        return list
    end

    local function queueScript()
        local funcs = getQueueFuncs()
        if #funcs == 0 then return false, "no queue_on_teleport on this executor" end
        local any = false
        for _, fn in ipairs(funcs) do
            local ok = pcall(fn, SIAH_CODE)
            if ok then any = true end
        end
        return any, any and "queued" or "queue call failed"
    end

    local function setAutoLoad(on)
        GEnv().SIAH_AUTOLOAD = on and true or false
        pcall(function()
            if on then
                writefile(AUTOLOAD_FLAG, "1")
            else
                if isfile(AUTOLOAD_FLAG) then delfile(AUTOLOAD_FLAG) end
            end
        end)
        if on then
            return queueScript()
        end
        return true, "off"
    end

    -- restore flag
    local autoloadWanted = false
    pcall(function()
        if isfile(AUTOLOAD_FLAG) and tostring(readfile(AUTOLOAD_FLAG)):find("1") then
            autoloadWanted = true
        end
    end)

    -- ALWAYS re-queue when script loads if enabled (critical for hop chains)
    if autoloadWanted then
        setAutoLoad(true)
    end

    -- re-queue right before teleport (most important)
    pcall(function()
        if lp.OnTeleport then
            lp.OnTeleport:Connect(function()
                if GEnv().SIAH_AUTOLOAD then
                    queueScript()
                end
            end)
        end
    end)
    pcall(function()
        game:GetService("TeleportService").TeleportInitFailed:Connect(function()
            if GEnv().SIAH_AUTOLOAD then queueScript() end
        end)
    end)

    -- keep queue alive (some executors only keep last queue)
    task.spawn(function()
        while true do
            task.wait(5)
            if GEnv().SIAH_AUTOLOAD then
                queueScript()
            end
        end
    end)

    MiscGroup3:AddToggle("SCRIPT_AUTOLOAD", {
        Text = "Auto Load Script",
        Default = autoloadWanted,
        Callback = function(Value)
            local ok, msg = setAutoLoad(Value)
            if Value then
                if ok then
                    Library:Notify("Auto Load ON â€” will run after server hop / teleport", 4)
                else
                    Library:Notify("Auto Load: " .. tostring(msg), 5)
                end
            else
                Library:Notify("Auto Load OFF", 2)
            end
        end
    })
    MiscGroup3:AddLabel("needs queue_on_teleport")
    MiscGroup3:AddLabel("test: hop servers with it ON")

    MiscGroup3:AddButton({
        Text = "Copy Autoexec Line",
        Func = function()
            local line = SIAH_CODE
            pcall(function()
                if setclipboard then setclipboard(line)
                elseif toclipboard then toclipboard(line)
                elseif syn and syn.write_clipboard then syn.write_clipboard(line)
                end
            end)
            writeAutoexecHelper()
            Library:Notify("copied loadstring + wrote siah_autoexec_helper.lua", 4)
        end
    })

    MiscGroup3:AddButton({
        Text = "Unload",
        Func = function()
            chatSpamEnabled = false
            cleanupAll()
            Library:Unload()
        end
    })
    local RageGroup  = Tabs.Rage:AddLeftGroupbox("Rage")
    RageGroup:AddToggle("RAGEBOT_ENABLED", {
        Text = "Rage",
        Default = false,
        Callback = function(Value)
            if Value then __p6q7r8.__s9t0u1:Start() else __p6q7r8.__s9t0u1:Shutdown() end
        end
    })
    local __rageFFA = {
        Active = false,
        SkyCF = nil,
        Target = nil,
        Shooting = false,
        OldRaycast = nil,
        Connections = {}
    }
    do
        local function getFFAHitPart(char)
            if not char then return nil end
            return char:FindFirstChild("HitboxHead") or char:FindFirstChild("Head")
                or char:FindFirstChild("HitboxBody") or char:FindFirstChild("UpperTorso") or char:FindFirstChild("HumanoidRootPart")
        end
        local function isFFAEnemy(p)
            if p == lp then return false end
            local c = p.Character
            if not c then return true end
            local h = c:FindFirstChild("HumanoidRootPart")
            if h and h:FindFirstChild("TeammateLabel") then return false end
            return true
        end
        function __rageFFA:Start()
            self.Active = true
            local char = lp.Character
            if char then
                local hrp = char:FindFirstChild("HumanoidRootPart")
                if hrp then
                    local skyPos = hrp.Position + Vector3.new(10000, 3000, 10000)
                    self.SkyCF = CFrame.new(skyPos)
                    pcall(function() hrp.CFrame = self.SkyCF end)
                end
            end
            table.insert(self.Connections, RunService.Heartbeat:Connect(function()
                if not self.Active then return end
                local myChar = lp.Character
                if myChar and self.SkyCF and not self.Shooting then
                    local hrp = myChar:FindFirstChild("HumanoidRootPart")
                    if hrp then hrp.CFrame = self.SkyCF end
                end
                local best, bestDist = nil, math.huge
                for _, p in pairs(Players:GetPlayers()) do
                    if not isFFAEnemy(p) then continue end
                    local c = p.Character
                    if not c then continue end
                    local hrp = c:FindFirstChild("HumanoidRootPart")
                    local hum = c:FindFirstChildOfClass("Humanoid")
                    if hrp and hum and hum.Health > 0 then
                        local d = (hrp.Position - cam.CFrame.Position).Magnitude
                        if d < bestDist then bestDist = d; best = p end
                    end
                end
                self.Target = best
                if self.Shooting and self.Target and self.Target.Character then
                    local hp = getFFAHitPart(self.Target.Character)
                    if hp and myChar then
                        local hrp = myChar:FindFirstChild("HumanoidRootPart")
                        if hrp then
                            hrp.CFrame = CFrame.new(hp.Position + Vector3.new(0, 2, 0))
                            cam.CFrame = CFrame.new(hrp.Position, hp.Position)
                        end
                    end
                end
            end))
            table.insert(self.Connections, UserInputService.InputBegan:Connect(function(i, gp)
                if gp then return end
                if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                    if self.Active and self.Target then self.Shooting = true end
                end
            end))
            table.insert(self.Connections, UserInputService.InputEnded:Connect(function(i)
                if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                    self.Shooting = false
                end
            end))
            pcall(function()
                local util = ReplicatedStorage:FindFirstChild("Modules") and ReplicatedStorage.Modules:FindFirstChild("Utility")
                if util then
                    local ut = require(util)
                    if ut and ut.Raycast then
                        self.OldRaycast = ut.Raycast
                        ut.Raycast = function(...)
                            local args = {...}
                            if self.Active and self.Target and self.Target.Character then
                                local tg = getFFAHitPart(self.Target.Character)
                                if tg and #args > 2 then args[3] = tg.Position end
                            end
                            return self.OldRaycast(unpack(args))
                        end
                    end
                end
            end)
        end
        function __rageFFA:Shutdown()
            self.Active = false
            self.Shooting = false
            for _, c in pairs(self.Connections) do c:Disconnect() end
            self.Connections = {}
            if self.OldRaycast then
                pcall(function()
                    local util = ReplicatedStorage:FindFirstChild("Modules") and ReplicatedStorage.Modules:FindFirstChild("Utility")
                    if util then
                        local ut = require(util)
                        if ut and ut.Raycast then ut.Raycast = self.OldRaycast end
                    end
                end)
                self.OldRaycast = nil
            end
        end
    end


    -- Void Spam (working rivals-style desync) + built-in void god
    local VoidState = {
        enabled = false,
        hbConn = nil,
        godConn = nil,
        charConn = nil,
        rsBound = false,
        clientCF = CFrame.identity,
        depth = 750,
    }
    local function vsGetHRP()
        local c = lp.Character
        return c and c:FindFirstChild("HumanoidRootPart")
    end
    local function vsGetHum()
        local c = lp.Character
        return c and c:FindFirstChildOfClass("Humanoid")
    end
    local function vsGodPin()
        local hum = vsGetHum()
        if not hum then return end
        pcall(function()
            if hum.Health < hum.MaxHealth then
                hum.Health = hum.MaxHealth
            end
        end)
    end
    local function vsGodApply(char)
        if VoidState.godConn then
            pcall(function() VoidState.godConn:Disconnect() end)
            VoidState.godConn = nil
        end
        local hum = char and char:FindFirstChildOfClass("Humanoid")
        if not hum then return end
        pcall(function()
            hum:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
        end)
        pcall(function()
            VoidState.godConn = hum.HealthChanged:Connect(function(h)
                if not VoidState.enabled then return end
                if h < hum.MaxHealth then
                    pcall(function() hum.Health = hum.MaxHealth end)
                end
            end)
        end)
        vsGodPin()
    end
    local function vsGodOff()
        if VoidState.godConn then
            pcall(function() VoidState.godConn:Disconnect() end)
            VoidState.godConn = nil
        end
        pcall(function()
            local hum = vsGetHum()
            if hum then hum:SetStateEnabled(Enum.HumanoidStateType.Dead, true) end
        end)
    end
    local function stopVoidSpam()
        VoidState.enabled = false
        vsGodOff()
        if VoidState.charConn then
            pcall(function() VoidState.charConn:Disconnect() end)
            VoidState.charConn = nil
        end
        if VoidState.hbConn then
            VoidState.hbConn:Disconnect()
            VoidState.hbConn = nil
        end
        pcall(function()
            RunService:UnbindFromRenderStep("SiahVoidRestore")
        end)
        VoidState.rsBound = false
        local hrp = vsGetHRP()
        if hrp then
            pcall(function()
                hrp.CFrame = VoidState.clientCF
                hrp.AssemblyLinearVelocity = Vector3.zero
                hrp.AssemblyAngularVelocity = Vector3.zero
            end)
        end
    end
    local function startVoidSpam()
        stopVoidSpam()
        VoidState.enabled = true
        vsGodApply(lp.Character)
        VoidState.charConn = lp.CharacterAdded:Connect(function(char)
            if not VoidState.enabled then return end
            task.wait(0.2)
            vsGodApply(char)
        end)
        -- restore client view every render so YOU don't see the void
        pcall(function()
            RunService:BindToRenderStep("SiahVoidRestore", Enum.RenderPriority.Camera.Value + 1, function()
                if not VoidState.enabled then return end
                local hrp = vsGetHRP()
                if hrp and VoidState.clientCF then
                    pcall(function()
                        hrp.CFrame = VoidState.clientCF
                        local v = hrp.AssemblyLinearVelocity
                        if v.Magnitude > 150 then
                            hrp.AssemblyLinearVelocity = Vector3.zero
                            hrp.AssemblyAngularVelocity = Vector3.zero
                        end
                    end)
                end
            end)
            VoidState.rsBound = true
        end)
        -- send void CFrame to server on heartbeat
        local lastPin = 0
        VoidState.hbConn = RunService.Heartbeat:Connect(function()
            if not VoidState.enabled then return end
            local hrp = vsGetHRP()
            if not hrp then return end
            -- keep the body alive while the desync runs
            local now = os.clock()
            if now - lastPin >= 0.05 then
                lastPin = now
                vsGodPin()
            end
            -- save real client pose first (never store a void pose)
            local curCF = hrp.CFrame
            if curCF.Position.Y > -150 then
                VoidState.clientCF = curCF
            end
            local d = VoidState.depth or 750
            local voidCF = CFrame.new(
                (math.random() - 0.5) * d * 2,
                -math.abs(d) - math.random(50, 200),
                (math.random() - 0.5) * d * 2
            ) * CFrame.Angles(math.pi, math.random() * math.pi, math.pi)
            pcall(function()
                hrp.CFrame = voidCF
                hrp.AssemblyLinearVelocity = Vector3.new(
                    (math.random() - 0.5) * 400,
                    (math.random() - 0.5) * 400,
                    (math.random() - 0.5) * 400
                )
            end)
        end)
    end
    ;(function()
    local RageVoid = Tabs.Rage:AddRightGroupbox("Void")
    RageVoid:AddToggle("VOID_SPAM", {
        Text = "Void Spam",
        Default = false,
        Callback = function(Value)
            if Value then startVoidSpam() else stopVoidSpam() end
        end
    })
    RageVoid:AddSlider("VOID_DEPTH", {
        Text = "Void Depth",
        Default = 750,
        Min = 100,
        Max = 2500,
        Rounding = 0,
        Callback = function(Value)
            VoidState.depth = Value
        end
    })
    RageVoid:AddLabel("void god included — you won't die")

    local RageGroupFFA = Tabs.Rage:AddRightGroupbox("Rage FFA")
    RageGroupFFA:AddToggle("RAGEBOT_FFA_ENABLED", {
        Text = "Rage FFA",
        Default = false,
        Callback = function(Value)
            if Value then
                if Toggles.RAGEBOT_ENABLED and Toggles.RAGEBOT_ENABLED.Value then
                    Toggles.RAGEBOT_ENABLED:SetValue(false)
                end
                __rageFFA:Start()
            else
                __rageFFA:Shutdown()
            end
        end
    })
    end)()
    local MenuGroup = Tabs["UI Settings"]:AddLeftGroupbox("Menu")
    MenuGroup:AddToggle("KeybindMenuOpen", {
        Default = Library.KeybindFrame.Visible,
        Text = "Keybinds",
        Callback = function(value) Library.KeybindFrame.Visible = value end
    })
    MenuGroup:AddToggle("ShowCustomCursor", {
        Text = "Cursor",
        Default = false,
        Callback = function(Value) Library.ShowCustomCursor = Value end
    })
    MenuGroup:AddDivider()
    MenuGroup:AddLabel("Menu bind"):AddKeyPicker("MenuKeybind", {
        Default = "RightShift",
        NoUI = true,
        Text = "Menu Key"
    })
    MenuGroup:AddButton("Unload", function()
        cleanupAll()
        Library:Unload()
    end)
    Library.ToggleKeybind = Options.MenuKeybind
    for _, plr in pairs(Players:GetPlayers()) do
        if plr ~= lp then
            SetupXRayWatcher(plr)
        end
    end
    Players.PlayerAdded:Connect(function(plr)
        if plr ~= lp then
            SetupXRayWatcher(plr)
        end
    end)
    Players.PlayerRemoving:Connect(function(plr)
        if highlights[plr] then
            pcall(function() highlights[plr]:Destroy() end)
            highlights[plr] = nil
        end
    end)
    Library:SetWatermarkVisibility(true)
    local FrameTimer = tick()
    local FrameCounter = 0
    local FPS = 60
    local GetPing = (function() return math.floor(game:GetService("Stats").Network.ServerStatsItem["Data Ping"]:GetValue()) end)
    local CanDoPing = pcall(function() return GetPing() end)
    local WatermarkConnection = game:GetService("RunService").RenderStepped:Connect(function()
        FrameCounter = FrameCounter + 1
        if (tick() - FrameTimer) >= 1 then
            FPS = FrameCounter
            FrameTimer = tick()
            FrameCounter = 0
            if CanDoPing then
                Library:SetWatermark(("siah lua v2 by itsjsiah | %d fps | %d ms"):format(math.floor(FPS), GetPing()))
            else
                Library:SetWatermark(("siah lua v2 by itsjsiah | %d fps"):format(math.floor(FPS)))
            end
        end
    end)
    Library:OnUnload(function()
        GEnv().SIAH_LUA_LOADED = false
        GEnv().SIAH_LUA_UI = false
        WatermarkConnection:Disconnect()
        cleanupAll()
        print("siah lua v2 by itsjsiah Unloaded!")
        Library.Unloaded = true
    end)


    -- Rivals AC Bypass (always-on protection layer)
    local ACBypass = { Enabled = true, oldNamecall = nil, hooked = false }
    local badRemoteKeywords = {
        "detect","anticheat","anti.?cheat","ban","kick","report","security",
        "exploit","cheat","hack","flag","violation","punish","moderation",
        "ac_","_ac","clientcheck","servercheck","validate","integrity"
    }
    local badRemoteCache = {}
    local function isBadRemote(name)
        if type(name) ~= "string" then return false end
        local cached = badRemoteCache[name]
        if cached ~= nil then return cached end
        local lowered = name:lower()
        local bad = false
        for _, kw in ipairs(badRemoteKeywords) do
            if lowered:find(kw) then bad = true; break end
        end
        badRemoteCache[name] = bad
        return bad
    end
    local function neutralizeBadRemotes()
        pcall(function()
            for _, v in ipairs(game:GetDescendants()) do
                if (v:IsA("RemoteEvent") or v:IsA("RemoteFunction")) and isBadRemote(v.Name) then
                    pcall(function()
                        if v:IsA("RemoteEvent") then v.FireServer = function() end
                        else v.InvokeServer = function() return nil end end
                    end)
                end
            end
        end)
    end
    local function StartACBypass()
        if ACBypass.hooked then return end
        ACBypass.Enabled = true
        local ok, mt = pcall(function() return getrawmetatable(game) end)
        if not ok or type(mt) ~= "table" then
            neutralizeBadRemotes()
            ACBypass.hooked = true
            return
        end
        local old = mt.__namecall
        ACBypass.oldNamecall = old
        pcall(function() setreadonly(mt, false) end)
        local okHook = pcall(function()
            mt.__namecall = newcclosure(function(self, ...)
                local method = ""
                pcall(function() method = getnamecallmethod() or "" end)
                if method == "Kick" or method == "Ban" then return end
                if method == "FireServer" or method == "InvokeServer" or method == "Fire" or method == "Invoke" then
                    if type(self) == "table" and rawget(self, "Name") and isBadRemote(self.Name) then return end
                    if typeof(self) == "Instance" and isBadRemote(self.Name) then return end
                end
                return old(self, ...)
            end)
        end)
        pcall(function() setreadonly(mt, true) end)
        if not okHook then
            neutralizeBadRemotes()
            ACBypass.hooked = true
            return
        end
        neutralizeBadRemotes()
        pcall(function()
            local StarterGui = game:GetService("StarterGui")
            StarterGui:SetCore("ResetButtonCallback", false)
        end)
        ACBypass.hooked = true
        pcall(function() Library:Notify("Rivals AC Bypass active", 3) end)
    end
    local function StopACBypass()
        ACBypass.Enabled = false
        pcall(function() Library:Notify("AC Bypass toggled off (hook stays for safety)", 3) end)
    end
    task.defer(function()
        task.wait(0.5)
        StartACBypass()
    end)

    local ProtGroup = Tabs.Misc:AddRightGroupbox("Rivals AC")
    ProtGroup:AddToggle("RIVALS_AC_BYPASS", {
        Text = "AC Bypass",
        Default = true,
        Callback = function(Value)
            if Value then StartACBypass() else StopACBypass() end
        end
    })
    ProtGroup:AddLabel("blocks detect/ban remotes")

    ThemeManager:SetLibrary(Library)
    SaveManager:SetLibrary(Library)
    SaveManager:IgnoreThemeSettings()
    SaveManager:SetIgnoreIndexes({ "MenuKeybind" })
    -- Config: stable per-account folder (UserId), shared across places/servers
    local uid = tostring(lp.UserId or "0")
    local configRoot = "siah_rivals/" .. uid
    ThemeManager:SetFolder(configRoot)
    SaveManager:SetFolder(configRoot)
    -- NO SetSubFolder â€” configs stay the same when you hop servers / places
    SaveManager:IgnoreThemeSettings()
    SaveManager:SetIgnoreIndexes({ "MenuKeybind", "SCRIPT_AUTOLOAD" })
    -- ensure folders exist (some executors need explicit makefolder)
    pcall(function()
        if makefolder then
            if not isfolder("siah_rivals") then makefolder("siah_rivals") end
            if not isfolder(configRoot) then makefolder(configRoot) end
            if not isfolder(configRoot .. "/settings") then makefolder(configRoot .. "/settings") end
            if not isfolder(configRoot .. "/themes") then makefolder(configRoot .. "/themes") end
        end
    end)
    SaveManager:BuildConfigSection(Tabs["UI Settings"])
    ThemeManager:ApplyToTab(Tabs["UI Settings"])
    -- load autoload config AFTER ui is fully built
    task.defer(function()
        task.wait(0.35)
        pcall(function()
            SaveManager:LoadAutoloadConfig()
        end)
    end)


    ;(function()
    -- Floating draggable hide button
    local hideGui = Instance.new("ScreenGui")
    hideGui.Name = "SiahHideBtn"
    hideGui.ResetOnSpawn = false
    hideGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    hideGui.DisplayOrder = 999
    pcall(function() hideGui.Parent = game:GetService("CoreGui") end)
    if not hideGui.Parent then
        hideGui.Parent = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
    end

    local btn = Instance.new("TextButton")
    btn.Name = "HideBtn"
    btn.Size = UDim2.new(0, 96, 0, 34)
    btn.Position = UDim2.new(0, 18, 0, 90)
    btn.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
    btn.BorderSizePixel = 0
    btn.Text = "HIDE UI"
    btn.TextColor3 = Color3.fromRGB(230, 230, 230)
    btn.TextSize = 13
    btn.Font = Enum.Font.GothamBold
    btn.AutoButtonColor = true
    btn.Parent = hideGui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 7)
    corner.Parent = btn

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(70, 70, 85)
    stroke.Thickness = 1.2
    stroke.Parent = btn

    local dragging, dragStart, startPos = false, nil, nil
    local UIS = game:GetService("UserInputService")

    btn.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = btn.Position
        end
    end)

    UIS.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            btn.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)

    UIS.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

    local clickThreshold = 5
    local clickStartPos = nil
    btn.MouseButton1Down:Connect(function()
        clickStartPos = Vector2.new(btn.Position.X.Offset, btn.Position.Y.Offset)
    end)
    btn.MouseButton1Click:Connect(function()
        if clickStartPos then
            local dx = math.abs(btn.Position.X.Offset - clickStartPos.X)
            local dy = math.abs(btn.Position.Y.Offset - clickStartPos.Y)
            if dx > clickThreshold or dy > clickThreshold then return end
        end
        if Library.Unloaded then return end
        -- just flip using Library:Toggle (no args = toggle)
        pcall(function()
            Library:Toggle()
        end)
        task.wait(0.05)
        local visible = true
        pcall(function()
            if Library.Window and Library.Window.Holder then
                visible = Library.Window.Holder.Visible
            elseif LibraryMainOuterFrame then
                visible = LibraryMainOuterFrame.Visible
            end
        end)
        if visible then
            btn.Text = "HIDE UI"
            btn.BackgroundColor3 = Color3.fromRGB(26, 22, 38)
        else
            btn.Text = "SHOW UI"
            btn.BackgroundColor3 = Color3.fromRGB(74, 40, 116)
        end
    end)

    Library:OnUnload(function()
        pcall(function() hideGui:Destroy() end)
    end)
    end)()

    local function isEnemy(plr)
        if plr == lp then return false end
        local a, b = plr:GetAttribute("TeamID"), lp:GetAttribute("TeamID")
        if a ~= nil and b ~= nil then return a ~= b end
        return true
    end
    local WeatherGroup
    local Perf = { last = {} }
    local function perfThrottle(key, interval)
        local now = os.clock()
        if now - (Perf.last[key] or 0) >= interval then
            Perf.last[key] = now
            return true
        end
        return false
    end

    ;(function()
    -- ============================================================
    --  siah lua v2 by itsjsiah â€” weather + movement plus
    -- ============================================================
    local WeatherState = { mode = "None", intensity = 1, lightning = false, thunderId = "", folder = nil, conns = {} }
    local function weatherCleanup()
        for _, c in ipairs(WeatherState.conns) do pcall(function() c:Disconnect() end) end
        table.clear(WeatherState.conns)
        if WeatherState.folder then pcall(function() WeatherState.folder:Destroy() end) WeatherState.folder = nil end
        WeatherState.mode = "None"
    end
    local function weatherFolder()
        if WeatherState.folder and WeatherState.folder.Parent then return WeatherState.folder end
        local f = Instance.new("Folder")
        f.Name = "SiahWeather"
        f.Parent = workspace
        WeatherState.folder = f
        return f
    end
    local function weatherAnchor()
        local existing = weatherFolder():FindFirstChild("Anchor")
        if existing then return existing end
        local p = Instance.new("Part")
        p.Name = "Anchor"
        p.Anchored = true
        p.CanCollide = false
        p.CanQuery = false
        p.Transparency = 1
        p.Size = Vector3.new(2, 2, 2)
        p.Parent = weatherFolder()
        table.insert(WeatherState.conns, RunService.RenderStepped:Connect(function()
            if not perfThrottle("wxAnchor", 0.2) then return end
            if p.Parent then
                p.CFrame = CFrame.new(cam.CFrame.Position + Vector3.new(0, 65, 0))
            end
        end))
        return p
    end
    local function newEmitter(cfg)
        local e = Instance.new("ParticleEmitter")
        e.Texture = cfg.Texture
        e.Rate = cfg.Rate or 0
        e.Lifetime = NumberRange.new(cfg.LifeMin or 1, cfg.LifeMax or 2)
        e.Speed = NumberRange.new(cfg.SpeedMin or 5, cfg.SpeedMax or 10)
        e.Size = NumberSequence.new({
            NumberSequenceKeypoint.new(0, cfg.SizeStart or 0.2),
            NumberSequenceKeypoint.new(1, cfg.SizeEnd or 0.1),
        })
        e.Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, cfg.TransStart or 0.2),
            NumberSequenceKeypoint.new(0.7, cfg.TransMax or 0.4),
            NumberSequenceKeypoint.new(1, 1),
        })
        e.Acceleration = Vector3.new(0, cfg.AccelY or -10, 0)
        e.SpreadAngle = Vector2.new(cfg.Spread or 10, cfg.Spread or 10)
        e.EmissionDirection = Enum.NormalId.Down
        e.Rotation = NumberRange.new(cfg.RotMin or 0, cfg.RotMax or 360)
        e.RotSpeed = NumberRange.new(cfg.RotSpeedMin or -30, cfg.RotSpeedMax or 30)
        e.Color = ColorSequence.new(cfg.Color or Color3.new(1, 1, 1))
        if cfg.Orientation then e.Orientation = cfg.Orientation end
        if cfg.Enabled == false then e.Enabled = false end
        return e
    end
    local SOFT = "rbxasset://textures/particles/smoke_main.dds"
    local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
    local function startRain()
        local anchor = weatherAnchor()
        local e1 = newEmitter({
            Texture = SOFT, Rate = math.floor(340 * WeatherState.intensity),
            LifeMin = 1.2, LifeMax = 1.8, SpeedMin = 70, SpeedMax = 90,
            SizeStart = 0.12, SizeEnd = 0.1, AccelY = -45, Spread = 4,
            RotMin = 0, RotMax = 0, RotSpeedMin = 0, RotSpeedMax = 0,
            Color = Color3.fromRGB(170, 190, 220), TransMax = 0.35,
            Orientation = Enum.ParticleOrientation.VelocityParallel,
        })
        e1.Parent = anchor
        local e2 = newEmitter({
            Texture = SOFT, Rate = math.floor(40 * WeatherState.intensity),
            LifeMin = 1, LifeMax = 1.4, SpeedMin = 55, SpeedMax = 70,
            SizeStart = 0.3, SizeEnd = 0.25, AccelY = -35, Spread = 6,
            Color = Color3.fromRGB(150, 170, 200), TransMax = 0.6,
        })
        e2.Parent = anchor
    end
    local function startSnow()
        local anchor = weatherAnchor()
        local e1 = newEmitter({
            Texture = SOFT, Rate = math.floor(170 * WeatherState.intensity),
            LifeMin = 6, LifeMax = 9, SpeedMin = 6, SpeedMax = 10,
            SizeStart = 0.35, SizeEnd = 0.25, AccelY = -1.5, Spread = 18,
            Color = Color3.new(1, 1, 1), TransMax = 0.15,
        })
        e1.Parent = anchor
        local e2 = newEmitter({
            Texture = SPARKLE, Rate = math.floor(45 * WeatherState.intensity),
            LifeMin = 6, LifeMax = 9, SpeedMin = 5, SpeedMax = 8,
            SizeStart = 0.2, SizeEnd = 0.15, AccelY = -0.8, Spread = 22,
            Color = Color3.new(1, 1, 1), TransMax = 0.35,
        })
        e2.Parent = anchor
    end
    local function startBlizzard()
        local anchor = weatherAnchor()
        local e1 = newEmitter({
            Texture = SOFT, Rate = math.floor(420 * WeatherState.intensity),
            LifeMin = 3, LifeMax = 5, SpeedMin = 18, SpeedMax = 28,
            SizeStart = 0.3, SizeEnd = 0.2, AccelY = -6, Spread = 40,
            Color = Color3.new(1, 1, 1), TransMax = 0.1,
        })
        e1.Parent = anchor
        local e2 = newEmitter({
            Texture = SOFT, Rate = math.floor(90 * WeatherState.intensity),
            LifeMin = 3, LifeMax = 5, SpeedMin = 14, SpeedMax = 22,
            SizeStart = 3, SizeEnd = 5, AccelY = -2, Spread = 55,
            Color = Color3.new(1, 1, 1), TransMax = 0.75,
        })
        e2.Parent = anchor
    end
    local function startFog()
        table.insert(WeatherState.conns, RunService.RenderStepped:Connect(function()
            if WeatherState.mode ~= "Fog" then return end
            if not perfThrottle("wxFog", 1) then return end
            cam.FogEnd = 400
            cam.FogStart = 0
            Lighting.FogColor = Color3.fromRGB(150, 155, 165)
        end))
    end
    local lightningThread = nil
    local function stopLightning()
        WeatherState.lightning = false
        if lightningThread then pcall(task.cancel, lightningThread) lightningThread = nil end
    end
    local function startLightning()
        if WeatherState.mode ~= "Rain" and WeatherState.mode ~= "Blizzard" then
            Library:Notify("Lightning only runs during Rain or Blizzard", 3)
            return
        end
        WeatherState.lightning = true
        stopLightning()
        WeatherState.lightning = true
        lightningThread = task.spawn(function()
            while WeatherState.lightning and WeatherState.mode ~= "None" do
                task.wait(math.random(700, 2200) / 100)
                if not WeatherState.lightning then break end
                local flashes = math.random(1, 3)
                for _ = 1, flashes do
                    pcall(function() Lighting.Brightness = 3 end)
                    task.wait(math.random(30, 70) / 1000)
                    pcall(function() Lighting.Brightness = 1 end)
                    task.wait(math.random(40, 110) / 1000)
                end
                if WeatherState.thunderId ~= "" then
                    pcall(function()
                        local s = Instance.new("Sound")
                        s.SoundId = WeatherState.thunderId
                        s.Volume = 0.6
                        s.PlaybackSpeed = 0.85 + math.random() * 0.25
                        s.Parent = workspace
                        s:Play()
                        s.Ended:Connect(function() s:Destroy() end)
                        task.delay(12, function() if s.Parent then s:Destroy() end end)
                    end)
                end
            end
        end)
    end
    local function applyWeather(mode)
        weatherCleanup()
        stopLightning()
        WeatherState.mode = mode
        if mode == "Rain" then startRain()
        elseif mode == "Snow" then startSnow()
        elseif mode == "Blizzard" then startBlizzard()
        elseif mode == "Fog" then startFog()
        end
        if WeatherState.lightning and (mode == "Rain" or mode == "Blizzard") then
            WeatherState.lightning = false
            startLightning()
        end
    end
    WeatherGroup = Tabs.Extras:AddLeftGroupbox("Weather")
    WeatherGroup:AddLabel("siah weather engine â€” v2")
    WeatherGroup:AddDropdown("WEATHER_MODE", {
        Text = "Preset",
        Values = { "None", "Rain", "Snow", "Blizzard", "Fog" },
        Default = "None",
        Callback = function(Value) applyWeather(Value) end,
    })
    WeatherGroup:AddSlider("WEATHER_INTENSITY", {
        Text = "Intensity",
        Default = 1, Min = 0.2, Max = 3, Rounding = 1,
        Callback = function(Value)
            WeatherState.intensity = Value
            if WeatherState.mode ~= "None" then applyWeather(WeatherState.mode) end
        end,
    })
    WeatherGroup:AddToggle("WEATHER_LIGHTNING", {
        Text = "Lightning",
        Default = false,
        Callback = function(Value)
            if Value then startLightning() else stopLightning() end
        end,
    })
    WeatherGroup:AddInput("WEATHER_THUNDER_ID", {
        Text = "Thunder Sound ID",
        Default = "",
        Placeholder = "rbxassetid://...",
        Callback = function(Value) WeatherState.thunderId = Value:gsub("%s+", "") end,
    })
    WeatherGroup:AddButton({
        Text = "Clear Weather",
        Func = function()
            weatherCleanup()
            stopLightning()
            if Toggles["WEATHER_LIGHTNING"] then Toggles["WEATHER_LIGHTNING"]:SetValue(false) end
            if Options["WEATHER_MODE"] then Options["WEATHER_MODE"]:SetValue("None") end
            Library:Notify("Weather cleared", 2)
        end,
    })
    WeatherGroup:AddDivider()
    WeatherGroup:AddToggle("WEATHER_AUTO_SNOW", {
        Text = "Snow During Winter (Dec/Jan)",
        Default = false,
        Callback = function(Value)
            if Value then
                local m = os.date("*t").month
                if m == 12 or m == 1 then
                    Options["WEATHER_MODE"]:SetValue("Snow")
                else
                    Library:Notify("Not winter â€” snow armed but not running", 3)
                end
            end
        end,
    })

    -- ============================================================
    --  movement plus
    -- ============================================================
    local speedConn, gravConn, fovConn, jumpConn
    local MovePlus = Tabs.Extras:AddLeftGroupbox("Movement+")
    MovePlus:AddSlider("MOVE_SPEED_VAL", {
        Text = "Speed",
        Default = 32, Min = 16, Max = 250, Rounding = 0,
        Suffix = " ws",
        Callback = function(Value)
            if Toggles["MOVE_SPEED"] and Toggles["MOVE_SPEED"].Value then
                local h = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
                if h then pcall(function() h.WalkSpeed = Value end) end
            end
        end,
    })
    MovePlus:AddToggle("MOVE_SPEED", {
        Text = "Speed Boost",
        Default = false,
        Callback = function(Value)
            if speedConn then speedConn:Disconnect() speedConn = nil end
            local h = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
            if h then pcall(function() h.WalkSpeed = 16 end) end
            if Value then
                speedConn = RunService.Heartbeat:Connect(function()
                    if not Toggles["MOVE_SPEED"].Value then return end
                    if not perfThrottle("moveSpeed", 0.15) then return end
                    local char = lp.Character
                    local hum = char and char:FindFirstChildOfClass("Humanoid")
                    if hum and hum.WalkSpeed ~= Options["MOVE_SPEED_VAL"].Value then
                        pcall(function() hum.WalkSpeed = Options["MOVE_SPEED_VAL"].Value end)
                    end
                end)
            end
        end,
    })
    MovePlus:AddSlider("MOVE_GRAVITY_VAL", {
        Text = "Gravity",
        Default = 196, Min = 0, Max = 400, Rounding = 0,
        Callback = function(Value)
            if Toggles["MOVE_GRAVITY"] and Toggles["MOVE_GRAVITY"].Value then
                pcall(function() workspace.Gravity = Value end)
            end
        end,
    })
    MovePlus:AddToggle("MOVE_GRAVITY", {
        Text = "Custom Gravity",
        Default = false,
        Callback = function(Value)
            if gravConn then gravConn:Disconnect() gravConn = nil end
            if Value then
                gravConn = RunService.Heartbeat:Connect(function()
                    if not Toggles["MOVE_GRAVITY"].Value then return end
                    if not perfThrottle("moveGrav", 0.15) then return end
                    pcall(function() workspace.Gravity = Options["MOVE_GRAVITY_VAL"].Value end)
                end)
            else
                pcall(function() workspace.Gravity = 196.2 end)
            end
        end,
    })
    MovePlus:AddSlider("MOVE_JUMP_VAL", {
        Text = "Jump Power",
        Default = 50, Min = 50, Max = 300, Rounding = 0,
        Callback = function(Value)
            if Toggles["MOVE_JUMP"] and Toggles["MOVE_JUMP"].Value then
                local h = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
                if h then pcall(function() h.JumpPower = Value end) end
            end
        end,
    })
    MovePlus:AddToggle("MOVE_JUMP", {
        Text = "High Jump",
        Default = false,
        Callback = function(Value)
            if jumpConn then jumpConn:Disconnect() jumpConn = nil end
            local h = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
            if h then pcall(function() h.JumpPower = 50 end) end
            if Value then
                jumpConn = RunService.Heartbeat:Connect(function()
                    if not Toggles["MOVE_JUMP"].Value then return end
                    if not perfThrottle("moveJump", 0.15) then return end
                    local char = lp.Character
                    local hum = char and char:FindFirstChildOfClass("Humanoid")
                    if hum and hum.JumpPower ~= Options["MOVE_JUMP_VAL"].Value then
                        pcall(function() hum.JumpPower = Options["MOVE_JUMP_VAL"].Value end)
                    end
                end)
            end
        end,
    })
    MovePlus:AddSlider("MOVE_FOV_VAL", {
        Text = "FOV",
        Default = 70, Min = 50, Max = 120, Rounding = 0,
        Callback = function(Value)
            if Toggles["MOVE_FOV"] and Toggles["MOVE_FOV"].Value then
                pcall(function() cam.FieldOfView = Value end)
            end
        end,
    })
    MovePlus:AddToggle("MOVE_FOV", {
        Text = "Custom FOV",
        Default = false,
        Callback = function(Value)
            if fovConn then fovConn:Disconnect() fovConn = nil end
            if Value then
                fovConn = RunService.RenderStepped:Connect(function()
                    if not Toggles["MOVE_FOV"].Value then return end
                    if not perfThrottle("moveFov", 0.15) then return end
                    pcall(function() cam.FieldOfView = Options["MOVE_FOV_VAL"].Value end)
                end)
            else
                pcall(function() cam.FieldOfView = 70 end)
            end
        end,
    })
    MovePlus:AddToggle("MOVE_THIRDPERSON", {
        Text = "Third Person",
        Default = false,
        Callback = function(Value)
            pcall(function()
                if Value then
                    lp.CameraMode = Enum.CameraMode.Classic
                    lp.CameraMaxZoomDistance = 40
                    lp.CameraMinZoomDistance = 10
                else
                    lp.CameraMode = Enum.CameraMode.Classic
                    lp.CameraMaxZoomDistance = 13
                    lp.CameraMinZoomDistance = 0.5
                end
            end)
        end,
    })
    MovePlus:AddDivider()
    MovePlus:AddButton({
        Text = "Reset Movement",
        Func = function()
            pcall(function()
                if speedConn then speedConn:Disconnect() speedConn = nil end
                if gravConn then gravConn:Disconnect() gravConn = nil end
                if fovConn then fovConn:Disconnect() fovConn = nil end
                if jumpConn then jumpConn:Disconnect() jumpConn = nil end
                local h = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
                if h then h.WalkSpeed, h.JumpPower = 16, 50 end
                workspace.Gravity = 196.2
                cam.FieldOfView = 70
            end)
            for _, id in ipairs({ "MOVE_SPEED", "MOVE_GRAVITY", "MOVE_JUMP", "MOVE_FOV", "MOVE_THIRDPERSON" }) do
                if Toggles[id] and Toggles[id].Value then Toggles[id]:SetValue(false) end
            end
            Library:Notify("Movement reset", 2)
        end,
    })
    Library:OnUnload(function()
        pcall(weatherCleanup)
        pcall(stopLightning)
        if speedConn then speedConn:Disconnect() speedConn = nil end
        if gravConn then gravConn:Disconnect() gravConn = nil end
        if fovConn then fovConn:Disconnect() fovConn = nil end
        if jumpConn then jumpConn:Disconnect() jumpConn = nil end
    end);
    end)()
    ;(function()
    -- ============================================================
    --  combat plus â€” hitbox expander, overlays, anti-afk, fullbright
    -- ============================================================
    local CombatPlus = Tabs.Extras:AddLeftGroupbox("Combat+")
    local hitboxConn
    local hitboxOrig = {}
    local function restoreHitboxes()
        for part, size in pairs(hitboxOrig) do
            if part.Parent then pcall(function() part.Size = size end) end
        end
        table.clear(hitboxOrig)
    end
    local HITBOX_LIMBS = { "HumanoidRootPart", "UpperTorso", "LowerTorso", "Torso" }
    local function expandChar(char, scale)
        for _, name in ipairs(HITBOX_LIMBS) do
            local part = char:FindFirstChild(name)
            if part and part:IsA("BasePart") then
                if not hitboxOrig[part] then hitboxOrig[part] = part.Size end
                pcall(function()
                    part.Size = hitboxOrig[part] * scale
                    part.CanCollide = false
                end)
            end
        end
    end
    CombatPlus:AddSlider("HITBOX_SCALE", {
        Text = "Expand Size",
        Default = 2.5, Min = 1, Max = 8, Rounding = 1,
        Suffix = "x",
        Callback = function(Value)
            if Toggles["HITBOX_EXPAND"] and Toggles["HITBOX_EXPAND"].Value then
                for _, plr in ipairs(Players:GetPlayers()) do
                    if plr ~= lp and plr.Character and plr:GetAttribute("TeamID") ~= lp:GetAttribute("TeamID") then
                        expandChar(plr.Character, Value)
                    end
                end
            end
        end,
    })
    CombatPlus:AddToggle("HITBOX_EXPAND", {
        Text = "Hitbox Expander",
        Default = false,
        Callback = function(Value)
            if hitboxConn then hitboxConn:Disconnect() hitboxConn = nil end
            if Value then
                hitboxConn = RunService.Heartbeat:Connect(function()
                    if not Toggles["HITBOX_EXPAND"].Value then return end
                    if not perfThrottle("hitbox", 0.25) then return end
                    local scale = Options["HITBOX_SCALE"].Value
                    for _, plr in ipairs(Players:GetPlayers()) do
if plr ~= lp and plr.Character and (plr:GetAttribute("TeamID") == nil or lp:GetAttribute("TeamID") == nil or plr:GetAttribute("TeamID") ~= lp:GetAttribute("TeamID")) then
                            local hum = plr.Character:FindFirstChildOfClass("Humanoid")
                            if hum and hum.Health > 0 then
                                expandChar(plr.Character, scale)
                            end
                        end
                    end
                end)
            else
                restoreHitboxes()
            end
        end,
    })
    local overlayConn
    local OVERLAY_PATTERNS = { "flash", "damage", "blood", "hurt", "hitmark", "blur", "lowhp", "vignette" }
    local function isOverlayGui(gui)
        local name = tostring(gui.Name):lower()
        for _, pat in ipairs(OVERLAY_PATTERNS) do
            if name:find(pat, 1, true) then return true end
        end
        return false
    end
    local function sweepOverlays()
        local pg = lp:FindFirstChild("PlayerGui")
        if not pg then return end
        for _, gui in ipairs(pg:GetChildren()) do
            if gui:IsA("ScreenGui") and isOverlayGui(gui) then
                pcall(function() gui.Enabled = false end)
            end
        end
        for _, e in ipairs(Lighting:GetChildren()) do
            if e:IsA("BlurEffect") or e:IsA("ColorCorrectionEffect") then
                pcall(function() e.Enabled = false end)
            end
        end
    end
    CombatPlus:AddToggle("COMBAT_NO_OVERLAY", {
        Text = "No Flash/Overlay",
        Default = false,
        Callback = function(Value)
            if overlayConn then overlayConn:Disconnect() overlayConn = nil end
            if Value then
                sweepOverlays()
                overlayConn = lp.PlayerGui.DescendantAdded:Connect(function(desc)
                    if not Toggles["COMBAT_NO_OVERLAY"].Value then return end
                    task.wait(0.05)
                    if desc:IsA("ScreenGui") and isOverlayGui(desc) then
                        pcall(function() desc.Enabled = false end)
                    elseif desc.Parent and desc.Parent:IsA("ScreenGui") and isOverlayGui(desc.Parent) then
                        pcall(function() desc.Parent.Enabled = false end)
                    end
                end)
            end
        end,
    })
    local afkConn
    CombatPlus:AddToggle("COMBAT_ANTI_AFK", {
        Text = "Anti AFK",
        Default = true,
        Callback = function(Value)
            if afkConn then afkConn:Disconnect() afkConn = nil end
            if Value then
                afkConn = lp.Idled:Connect(function()
                    pcall(function()
                        local vu = game:GetService("VirtualUser")
                        vu:CaptureController()
                        vu:Button2Down(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
                        task.wait(0.1)
                        vu:Button2Up(Vector2.new(0, 0), workspace.CurrentCamera.CFrame)
                    end)
                end)
            end
        end,
    })
    local brightConn
    local brightBackup = nil
    CombatPlus:AddToggle("COMBAT_FULLBRIGHT", {
        Text = "Fullbright",
        Default = false,
        Callback = function(Value)
            if brightConn then brightConn:Disconnect() brightConn = nil end
            if Value then
                brightBackup = {
                    Ambient = Lighting.Ambient,
                    OutdoorAmbient = Lighting.OutdoorAmbient,
                    Brightness = Lighting.Brightness,
                    GlobalShadows = Lighting.GlobalShadows,
                    FogEnd = Lighting.FogEnd,
                }
                brightConn = RunService.RenderStepped:Connect(function()
                    if not Toggles["COMBAT_FULLBRIGHT"].Value then return end
                    if not perfThrottle("fullbright", 1) then return end
                    pcall(function()
                        Lighting.Ambient = Color3.fromRGB(255, 255, 255)
                        Lighting.OutdoorAmbient = Color3.fromRGB(255, 255, 255)
                        Lighting.Brightness = 2
                        Lighting.GlobalShadows = false
                        Lighting.FogEnd = 100000
                    end)
                end)
            else
                pcall(function()
                    if brightBackup then
                        Lighting.Ambient = brightBackup.Ambient
                        Lighting.OutdoorAmbient = brightBackup.OutdoorAmbient
                        Lighting.Brightness = brightBackup.Brightness
                        Lighting.GlobalShadows = brightBackup.GlobalShadows
                        Lighting.FogEnd = brightBackup.FogEnd
                    end
                end)
            end
        end,
    })
    CombatPlus:AddDivider()
    CombatPlus:AddButton({
        Text = "Fake Lag Spike",
        Func = function()
            Library:Notify("lagging...", 3)
            local fr = Instance.new("Frame")
            fr.Size = UDim2.new(1, 0, 1, 0)
            fr.BackgroundColor3 = Color3.new(0, 0, 0)
            fr.BackgroundTransparency = 0.4
            fr.Parent = Instance.new("ScreenGui", gethui and gethui() or game:GetService("CoreGui"))
            task.delay(1.2, function() fr:Destroy() end)
        end,
    })

    -- ============================================================
    --  esp plus â€” chams, head markers, distance, ammo bars
    -- ============================================================
    local EspPlus = Tabs.Extras:AddRightGroupbox("ESP+")

    local chamHighlights = {}
    local function clearChams()
        for plr, hl in pairs(chamHighlights) do
            pcall(function() hl:Destroy() end)
            chamHighlights[plr] = nil
        end
    end
    local function applyCham(plr, fill, outline)
        if plr == lp then return end
        local char = plr.Character
        if not char or not char.Parent then return end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if not hum or hum.Health <= 0 then return end
        if chamHighlights[plr] then
            pcall(function()
                chamHighlights[plr].FillColor = fill
                chamHighlights[plr].OutlineColor = outline
            end)
            return
        end
        local hl = Instance.new("Highlight")
        hl.FillColor = fill
        hl.FillTransparency = 0.4
        hl.OutlineColor = outline
        hl.OutlineTransparency = 0
        hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        hl.Adornee = char
        hl.Parent = char
        chamHighlights[plr] = hl
    end
    local function refreshChams()
        if not Toggles["ESP_CHAMS"].Value then return end
        local fill = Options["ESP_CHAMS_FILL"].Value
        local outline = Options["ESP_CHAMS_OUTLINE"].Value
        for _, plr in ipairs(Players:GetPlayers()) do
            if isEnemy(plr) then applyCham(plr, fill, outline) end
        end
    end
    EspPlus:AddToggle("ESP_CHAMS", {
        Text = "Chams",
        Default = false,
        Callback = function(Value)
            if Value then
                refreshChams()
            else
                clearChams()
            end
        end,
    })
    EspPlus:AddLabel("Cham Fill"):AddColorPicker("ESP_CHAMS_FILL", {
        Text = "Cham Fill",
        Default = Color3.fromRGB(160, 80, 255),
        Callback = function() if Toggles["ESP_CHAMS"].Value then refreshChams() end end,
    })
    EspPlus:AddLabel("Cham Outline"):AddColorPicker("ESP_CHAMS_OUTLINE", {
        Text = "Cham Outline",
        Default = Color3.fromRGB(255, 255, 255),
        Callback = function() if Toggles["ESP_CHAMS"].Value then refreshChams() end end,
    })
    local markerBillboards = {}
    local function clearMarkers()
        for plr, bb in pairs(markerBillboards) do
            pcall(function() bb:Destroy() end)
            markerBillboards[plr] = nil
        end
    end
    local function buildMarker(shape, size, color)
        local bb = Instance.new("BillboardGui")
        bb.Size = UDim2.new(0, size * 2, 0, size * 2)
        bb.AlwaysOnTop = true
        bb.LightInfluence = 0
        if shape == "Cross" then
            local h = Instance.new("Frame")
            h.AnchorPoint = Vector2.new(0.5, 0.5)
            h.Position = UDim2.new(0.5, 0, 0.5, 0)
            h.Size = UDim2.new(1, 0, 0, 2)
            h.BackgroundColor3 = color
            h.BorderSizePixel = 0
            h.Parent = bb
            local v = h:Clone()
            v.Size = UDim2.new(0, 2, 1, 0)
            v.Parent = bb
        elseif shape == "Diamond" then
            local f = Instance.new("Frame")
            f.AnchorPoint = Vector2.new(0.5, 0.5)
            f.Position = UDim2.new(0.5, 0, 0.5, 0)
            f.Size = UDim2.new(0, size * 0.7, 0, size * 0.7)
            f.BackgroundColor3 = color
            f.BorderSizePixel = 0
            f.Rotation = 45
            f.Parent = bb
        else
            local f = Instance.new("Frame")
            f.AnchorPoint = Vector2.new(0.5, 0.5)
            f.Position = UDim2.new(0.5, 0, 0.5, 0)
            f.Size = UDim2.new(0, size, 0, size)
            f.BackgroundColor3 = color
            f.BackgroundTransparency = 0.35
            f.BorderSizePixel = 0
            local c = Instance.new("UICorner")
            c.CornerRadius = UDim.new(1, 0)
            c.Parent = f
            local s = Instance.new("UIStroke")
            s.Color = color
            s.Thickness = 2
            s.Parent = f
            f.Parent = bb
        end
        return bb
    end
    local function refreshMarkers()
        clearMarkers()
        if not Toggles["ESP_HEAD_MARKER"].Value then return end
        local shape = Options["ESP_MARKER_SHAPE"].Value
        local size = Options["ESP_MARKER_SIZE"].Value
        local color = Options["ESP_MARKER_COLOR"].Value
        for _, plr in ipairs(Players:GetPlayers()) do
            if isEnemy(plr) and plr.Character then
                local head = plr.Character:FindFirstChild("Head")
                local hum = plr.Character:FindFirstChildOfClass("Humanoid")
                if head and hum and hum.Health > 0 then
                    local bb = buildMarker(shape, size, color)
                    bb.Name = "SiahMarker"
                    bb.Adornee = head
                    bb.Parent = head
                    markerBillboards[plr] = bb
                end
            end
        end
    end
    EspPlus:AddToggle("ESP_HEAD_MARKER", {
        Text = "Head Marker",
        Default = false,
        Callback = function(Value)
            if Value then refreshMarkers() else clearMarkers() end
        end,
    })
    EspPlus:AddDropdown("ESP_MARKER_SHAPE", {
        Text = "Shape",
        Values = { "Circle", "Cross", "Diamond" },
        Default = "Circle",
        Callback = function() if Toggles["ESP_HEAD_MARKER"].Value then refreshMarkers() end end,
    })
    EspPlus:AddSlider("ESP_MARKER_SIZE", {
        Text = "Marker Size",
        Default = 16, Min = 6, Max = 48, Rounding = 0,
        Callback = function() if Toggles["ESP_HEAD_MARKER"].Value then refreshMarkers() end end,
    })
    EspPlus:AddLabel("Marker Color"):AddColorPicker("ESP_MARKER_COLOR", {
        Text = "Marker Color",
        Default = Color3.fromRGB(255, 80, 80),
        Callback = function() if Toggles["ESP_HEAD_MARKER"].Value then refreshMarkers() end end,
    })
    local distDrawings = {}
    local distConn = nil
    local function clearDistDrawings()
        for _, pair in pairs(distDrawings) do
            pcall(function() pair[1]:Remove() end)
            pcall(function() pair[2]:Remove() end)
        end
        table.clear(distDrawings)
    end
    local function startDistanceESP()
        if distConn then distConn:Disconnect() distConn = nil end
        clearDistDrawings()
        distConn = RunService.RenderStepped:Connect(function()
            if not Toggles["ESP_DISTANCE"].Value then return end
            if not perfThrottle("distEsp", 0.066) then return end
            local maxDist = Options["ESP_DISTANCE_MAX"].Value
            local color = Options["ESP_DISTANCE_COLOR"].Value
            local camPos = cam.CFrame.Position
            for _, plr in ipairs(Players:GetPlayers()) do
                if isEnemy(plr) and plr.Character then
                    local head = plr.Character:FindFirstChild("Head")
                    local hum = plr.Character:FindFirstChildOfClass("Humanoid")
                    if head and hum and hum.Health > 0 then
                        local studs = (head.Position - camPos).Magnitude
                        if studs <= maxDist then
                            local sp, vis = cam:WorldToViewportPoint(head.Position + Vector3.new(0, 1.6, 0))
                            local pair = distDrawings[plr]
                            if not pair then
                                local outline = Drawing.new("Text")
                                outline.Center = true
                                outline.Outline = true
                                outline.Size = 12
                                outline.Font = Drawing.Fonts.UI
                                local txt = Drawing.new("Text")
                                txt.Center = true
                                txt.Outline = true
                                txt.Size = 12
                                txt.Font = Drawing.Fonts.UI
                                pair = { outline, txt }
                                distDrawings[plr] = pair
                            end
                            local text = tostring(math.floor(studs)) .. "m"
                            pair[1].Visible = vis
                            pair[2].Visible = vis
                            if vis then
                                if pair[2].Text ~= text then
                                    pair[1].Text = text
                                    pair[2].Text = text
                                end
                                pair[1].Color = Color3.new(0, 0, 0)
                                pair[1].Position = Vector2.new(sp.X + 1, sp.Y + 1)
                                pair[2].Color = color
                                pair[2].Position = Vector2.new(sp.X, sp.Y)
                            end
                        else
                            local pair = distDrawings[plr]
                            if pair then
                                pcall(function() pair[1]:Remove() pair[2]:Remove() end)
                                distDrawings[plr] = nil
                            end
                        end
                    end
                end
            end
        end)
    end
    EspPlus:AddToggle("ESP_DISTANCE", {
        Text = "Distance ESP",
        Default = false,
        Callback = function(Value)
            if Value then
                startDistanceESP()
            else
                if distConn then distConn:Disconnect() distConn = nil end
                clearDistDrawings()
            end
        end,
    })
    EspPlus:AddSlider("ESP_DISTANCE_MAX", {
        Text = "Max Distance",
        Default = 500, Min = 50, Max = 2000, Rounding = 0,
        Suffix = " studs",
        Callback = function() end,
    })
    EspPlus:AddLabel("Distance Color"):AddColorPicker("ESP_DISTANCE_COLOR", {
        Text = "Distance Color",
        Default = Color3.fromRGB(255, 255, 255),
        Callback = function() end,
    })
    EspPlus:AddDivider()
    EspPlus:AddToggle("ESP_SPAWN_PROTECT", {
        Text = "See Spawns (2s tag)",
        Default = false,
        Callback = function(Value)
            if Value then
                Library:Notify("spawn tagger armed", 2)
            end
        end,
    })
    local function watchEspRespawn(plr)
        if plr == lp then return end
        plr.CharacterAdded:Connect(function(char)
            task.wait(0.5)
            if Toggles["ESP_HEAD_MARKER"].Value then refreshMarkers() end
            if Toggles["ESP_CHAMS"].Value then refreshChams() end
        end)
    end
    for _, plr in ipairs(Players:GetPlayers()) do watchEspRespawn(plr) end
    local markerWatch = Players.PlayerAdded:Connect(watchEspRespawn)
    Library:OnUnload(function()
        pcall(restoreHitboxes)
        pcall(clearChams)
        pcall(clearMarkers)
        pcall(clearDistDrawings)
        if distConn then distConn:Disconnect() distConn = nil end
        if hitboxConn then hitboxConn:Disconnect() hitboxConn = nil end
        if overlayConn then overlayConn:Disconnect() overlayConn = nil end
        if afkConn then afkConn:Disconnect() afkConn = nil end
        if brightConn then brightConn:Disconnect() brightConn = nil end
        if markerWatch then markerWatch:Disconnect() markerWatch = nil end
    end);
    end)()
    ;(function()
    -- ============================================================
    --  crosshair studio + qol
    -- ============================================================
    local CrossGroup = Tabs.Extras:AddRightGroupbox("Crosshair")
    local crossState = { enabled = false, lines = {}, dot = nil, gap = 6, thick = 2, size = 8, color = Color3.new(0, 1, 0), dotOn = true, outline = true }
    local function destroyCrosshair()
        for _, d in ipairs(crossState.lines) do pcall(function() d:Remove() end) end
        table.clear(crossState.lines)
        if crossState.dot then pcall(function() crossState.dot:Remove() end) crossState.dot = nil end
    end
    local function makeLine()
        local l = Drawing.new("Line")
        l.Thickness = crossState.thick
        l.Visible = false
        if crossState.outline then
            local o = Drawing.new("Line")
            o.Thickness = crossState.thick + 2
            o.Color = Color3.new(0, 0, 0)
            o.Visible = false
            table.insert(crossState.lines, o)
        end
        table.insert(crossState.lines, l)
        return l
    end
    local placeCrosshair
    local function buildCrosshair()
        destroyCrosshair()
        if not crossState.enabled then return end
        for _ = 1, 4 do makeLine() end
        if crossState.dotOn then
            crossState.dot = Drawing.new("Circle")
            crossState.dot.Filled = true
            crossState.dot.Radius = 2
            crossState.dot.Color = crossState.color
            crossState.dot.Visible = false
        end
        if placeCrosshair then placeCrosshair() end
    end
    local crossConn = nil
    placeCrosshair = function()
        if not crossState.enabled then return end
        local vp = cam.ViewportSize
        local cx, cy = vp.X / 2, vp.Y / 2
        local g = crossState.gap
        local s = crossState.size
        local endpoints = {
            { cx - g - s, cy, cx - g, cy },
            { cx + g, cy, cx + g + s, cy },
            { cx, cy - g - s, cx, cy - g },
            { cx, cy + g, cx, cy + g + s },
        }
        local idx = 1
        for _, seg in ipairs(endpoints) do
            local outer = crossState.lines[idx]
            local inner = crossState.lines[idx + 1]
            if outer then
                outer.From = Vector2.new(seg[1], seg[2])
                outer.To = Vector2.new(seg[3], seg[4])
                outer.Color = crossState.color
                outer.Visible = true
            end
            if inner and crossState.outline then
                inner.From = Vector2.new(seg[1], seg[2])
                inner.To = Vector2.new(seg[3], seg[4])
                inner.Visible = true
            end
            idx = idx + (crossState.outline and 2 or 1)
        end
        if crossState.dot then
            crossState.dot.Position = Vector2.new(cx, cy)
            crossState.dot.Visible = true
        end
    end
    local function crossLoop()
        if crossConn then crossConn:Disconnect() crossConn = nil end
        placeCrosshair()
        crossConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(placeCrosshair)
    end
    CrossGroup:AddToggle("CROSS_ENABLED", {
        Text = "Custom Crosshair",
        Default = false,
        Callback = function(Value)
            crossState.enabled = Value
            if Value then
                buildCrosshair()
                crossLoop()
            else
                if crossConn then crossConn:Disconnect() crossConn = nil end
                destroyCrosshair()
            end
        end,
    })
    CrossGroup:AddSlider("CROSS_GAP", {
        Text = "Gap",
        Default = 6, Min = 0, Max = 30, Rounding = 0,
        Callback = function(Value)
            crossState.gap = Value
            if crossState.enabled then buildCrosshair() end
        end,
    })
    CrossGroup:AddSlider("CROSS_SIZE", {
        Text = "Length",
        Default = 8, Min = 2, Max = 40, Rounding = 0,
        Callback = function(Value)
            crossState.size = Value
            if crossState.enabled then buildCrosshair() end
        end,
    })
    CrossGroup:AddSlider("CROSS_THICK", {
        Text = "Thickness",
        Default = 2, Min = 1, Max = 6, Rounding = 0,
        Callback = function(Value)
            crossState.thick = Value
            if crossState.enabled then buildCrosshair() end
        end,
    })
    CrossGroup:AddLabel("Color"):AddColorPicker("CROSS_COLOR", {
        Text = "Color",
        Default = Color3.fromRGB(0, 255, 120),
        Callback = function(Value)
            crossState.color = Value
            if crossState.enabled then buildCrosshair() end
        end,
    })
    CrossGroup:AddToggle("CROSS_DOT", {
        Text = "Center Dot",
        Default = true,
        Callback = function(Value)
            crossState.dotOn = Value
            if crossState.enabled then buildCrosshair() end
        end,
    })
    CrossGroup:AddToggle("CROSS_OUTLINE", {
        Text = "Outline",
        Default = true,
        Callback = function(Value)
            crossState.outline = Value
            if crossState.enabled then buildCrosshair() end
        end,
    })

    local QoLGroup = Tabs.Extras:AddRightGroupbox("QoL")
    QoLGroup:AddButton({
        Text = "Respawn",
        Func = function()
            pcall(function() lp:LoadCharacter() end)
        end,
    })
    QoLGroup:AddButton({
        Text = "Rejoin Server",
        Func = function()
            Library:Notify("rejoining...", 3)
            pcall(function()
                game:GetService("TeleportService"):Teleport(game.PlaceId, lp)
            end)
        end,
    })
    local muteConn
    local mutedBackup = {}
    QoLGroup:AddToggle("QOL_MUTE", {
        Text = "Mute All Sounds",
        Default = false,
        Callback = function(Value)
            if muteConn then muteConn:Disconnect() muteConn = nil end
            if Value then
                for _, s in ipairs(workspace:GetDescendants()) do
                    if s:IsA("Sound") then
                        if mutedBackup[s] == nil then mutedBackup[s] = s.Volume end
                        pcall(function() s.Volume = 0 end)
                    end
                end
                muteConn = workspace.DescendantAdded:Connect(function(desc)
                    if desc:IsA("Sound" ) and Toggles["QOL_MUTE"].Value then
                        task.wait(0.05)
                        pcall(function() desc.Volume = 0 end)
                    end
                end)
            else
                for s, vol in pairs(mutedBackup) do
                    if s.Parent then pcall(function() s.Volume = vol end) end
                end
                table.clear(mutedBackup)
            end
        end,
    })
    QoLGroup:AddButton({
        Text = "FPS Unlock",
        Func = function()
            local ok = false
            pcall(function()
                if type(setfpscap) == "function" then
                    setfpscap(10000)
                    ok = true
                end
            end)
            if not ok then
                pcall(function()
                    local settings = UserSettings().GameSettings
                    settings.SavedQualityLevel = Enum.SavedQualitySetting.QualityLevel10
                    ok = true
                end)
            end
            Library:Notify(ok and "fps cap removed" or "this executor blocks fps unlock", 3)
        end,
    })
    QoLGroup:AddDivider()
    QoLGroup:AddLabel("session stats")
    local sessionStart = tick()
    local sessionLabel = QoLGroup:AddLabel("Session: 0m 0s")
    task.spawn(function()
        while not Library.Unloaded do
            local elapsed = tick() - sessionStart
            local mins = math.floor(elapsed / 60)
            local secs = math.floor(elapsed % 60)
            pcall(function()
                sessionLabel:SetText(("Session: %dm %ds"):format(mins, secs))
            end)
            task.wait(1)
        end
    end)
    local plrCountLabel = QoLGroup:AddLabel("Players: 1")
    task.spawn(function()
        while not Library.Unloaded do
            pcall(function() plrCountLabel:SetText("Players: " .. #Players:GetPlayers()) end)
            task.wait(2)
        end
    end)

    -- ============================================================
    --  config manager
    -- ============================================================
    local CONFIG_DIR = "siah_lua_v2/configs"
    local CONFIG_FLAG = "siah_lua_v2/lastconfig.txt"
    local function ensureConfigDirs()
        pcall(function()
            if not isfolder("siah_lua_v2") then makefolder("siah_lua_v2") end
            if not isfolder(CONFIG_DIR) then makefolder(CONFIG_DIR) end
        end)
    end
    local function serializeSettings()
        local data = {}
        for id, toggle in pairs(Toggles) do
            if type(id) == "string" and type(toggle) == "table" then
                local ok, state = pcall(function() return toggle.Value end)
                if ok and type(state) == "boolean" then data["T:" .. id] = state end
            end
        end
        for id, opt in pairs(Options) do
            if type(id) == "string" and type(opt) == "table" then
                local ok, v = pcall(function() return opt.Value end)
                if ok then
                    local t = type(v)
                    if t == "string" or t == "number" or t == "boolean" then
                        data["O:" .. id] = v
                    elseif t == "table" then
                        local ok2, enc = pcall(function() return HttpService:JSONEncode(v) end)
                        if ok2 then data["J:" .. id] = enc end
                    end
                end
            end
        end
        return data
    end
    local function applySettings(data)
        local applied = 0
        local missed = 0
        for key, v in pairs(data) do
            local kind, id = key:match("^(%a):(.+)$")
            local done = false
            if kind == "T" and Toggles[id] then
                done = pcall(function() Toggles[id]:SetValue(v, true) end)
            elseif kind == "O" and Options[id] then
                done = pcall(function() Options[id]:SetValue(v, true) end)
            elseif kind == "J" and Options[id] then
                done = pcall(function()
                    Options[id]:SetValue(HttpService:JSONDecode(v), true)
                end)
            end
            if done then applied = applied + 1 else missed = missed + 1 end
        end
        return applied, missed
    end
    local function configPath(name)
        return CONFIG_DIR .. "/" .. name .. ".json"
    end
    local function saveConfig(name)
        if not name or name == "" then return false, "name required" end
        if name:find("[/\\]") then return false, "no slashes" end
        ensureConfigDirs()
        local payload = HttpService:JSONEncode({
            version = 1,
            savedAt = os.date("%Y-%m-%d %H:%M:%S"),
            author = "siah lua v2 by itsjsiah",
            settings = serializeSettings(),
        })
        writefile(configPath(name), payload)
        return true
    end
    local function loadConfig(name)
        if not name or name == "" then return false, "name required" end
        local path = configPath(name)
        if not isfile(path) then return false, "config not found" end
        local raw = readfile(path)
        local ok, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
        if not ok or type(decoded) ~= "table" then return false, "corrupt json" end
        local settings = decoded.settings or decoded
        local applied, missed = applySettings(settings)
        return true, ("applied %d, skipped %d"):format(applied, missed)
    end
    local function deleteConfig(name)
        local path = configPath(name)
        if not isfile(path) then return false end
        delfile(path)
        if isfile(CONFIG_FLAG) and readfile(CONFIG_FLAG) == name then
            pcall(function() delfile(CONFIG_FLAG) end)
        end
        return true
    end
    local function listConfigs()
        ensureConfigDirs()
        local names = {}
        local ok, files = pcall(function() return listfiles(CONFIG_DIR) end)
        if ok and type(files) == "table" then
            for _, f in ipairs(files) do
                local base = f:match("([^/\\]+)%.json$")
                if base then table.insert(names, base) end
            end
        end
        table.sort(names)
        return names
    end
    local function refreshConfigList()
        local names = listConfigs()
        local opt = Options["CONFIG_LIST"]
        if opt then
            pcall(function() opt:SetValues(names) end)
            pcall(function() if opt.Refresh then opt:Refresh(names, true) end end)
        end
        return names
    end
    local ConfigGroup = Tabs.Config:AddLeftGroupbox("Config Manager")
    local ConfigInfo = Tabs.Config:AddRightGroupbox("Info")
    ConfigGroup:AddLabel("save / load your whole menu")
    ConfigGroup:AddInput("CONFIG_NAME", {
        Text = "Config Name",
        Default = "",
        Placeholder = "my setup",
        Callback = function(Value) end,
    })
    ConfigGroup:AddDropdown("CONFIG_LIST", {
        Text = "Saved Configs",
        Values = {},
        AllowNull = true,
        Default = nil,
        Callback = function(Value)
            if Value and Value ~= "" then
                Options["CONFIG_NAME"]:SetValue(Value)
            end
        end,
    })
    ConfigGroup:AddButton({
        Text = "Save",
        Func = function()
            local name = Options["CONFIG_NAME"].Value
            local ok, msg = saveConfig(name)
            if ok then
                refreshConfigList()
                Library:Notify("saved config '" .. name .. "'", 3)
            else
                Library:Notify("save failed: " .. tostring(msg), 4)
            end
        end,
    })
    ConfigGroup:AddButton({
        Text = "Load",
        Func = function()
            local name = Options["CONFIG_NAME"].Value
            local ok, msg = loadConfig(name)
            if ok then
                Library:Notify("loaded '" .. name .. "' â€” " .. tostring(msg), 4)
            else
                Library:Notify("load failed: " .. tostring(msg), 4)
            end
        end,
    })
    ConfigGroup:AddButton({
        Text = "Delete",
        Func = function()
            local name = Options["CONFIG_NAME"].Value
            if deleteConfig(name) then
                refreshConfigList()
                Library:Notify("deleted '" .. name .. "'", 3)
            else
                Library:Notify("config not found", 3)
            end
        end,
    })
    ConfigGroup:AddButton({
        Text = "Refresh List",
        Func = function()
            local names = refreshConfigList()
            Library:Notify(#names .. " configs on disk", 3)
        end,
    })
    ConfigGroup:AddDivider()
    ConfigGroup:AddButton({
        Text = "Copy Config JSON",
        Func = function()
            local payload = HttpService:JSONEncode({
                version = 1,
                settings = serializeSettings(),
            })
            local ok = pcall(function()
                if type(setclipboard) == "function" then setclipboard(payload)
                elseif type(toclipboard) == "function" then toclipboard(payload)
                else error("no clipboard api") end
            end)
            Library:Notify(ok and "config json copied" or "clipboard blocked by executor", 3)
        end,
    })
    ConfigGroup:AddToggle("CONFIG_AUTOLOAD", {
        Text = "Auto-Load On Join",
        Default = false,
        Callback = function(Value)
            pcall(function()
                if Value then
                    local name = Options["CONFIG_NAME"].Value
                    if name ~= "" then
                        ensureConfigDirs()
                        writefile(CONFIG_FLAG, name)
                        Library:Notify("autoload armed for '" .. name .. "'", 3)
                    else
                        Library:Notify("set a config name first", 3)
                        if Toggles["CONFIG_AUTOLOAD"].Value then
                            Toggles["CONFIG_AUTOLOAD"]:SetValue(false)
                        end
                    end
                elseif isfile(CONFIG_FLAG) then
                    delfile(CONFIG_FLAG)
                end
            end)
        end,
    })
    ConfigInfo:AddLabel("siah lua v2 by itsjsiah")
    ConfigInfo:AddDivider()
    ConfigInfo:AddLabel("configs store every toggle, slider,")
    ConfigInfo:AddLabel("dropdown and color in this menu.")
    ConfigInfo:AddLabel("files live in your executor workspace:")
    ConfigInfo:AddLabel(CONFIG_DIR)
    ConfigInfo:AddDivider()
    ConfigInfo:AddButton({
        Text = "Reset All Settings",
        Func = function()
            for id, toggle in pairs(Toggles) do
                if type(id) == "string" and id ~= "CONFIG_AUTOLOAD" then
                    pcall(function()
                        local d = toggle.Default
                        if type(d) == "boolean" then toggle:SetValue(d, true) end
                    end)
                end
            end
            Library:Notify("settings reset to defaults", 3)
        end,
    })
    pcall(function()
        ensureConfigDirs()
        if isfile(CONFIG_FLAG) then
            local last = readfile(CONFIG_FLAG):gsub("%s+", "")
            if last ~= "" and isfile(configPath(last)) then
                task.delay(1, function()
                    local ok, msg = loadConfig(last)
                    if ok then
                        Library:Notify("auto-loaded '" .. last .. "'", 4)
                        pcall(function() Options["CONFIG_NAME"]:SetValue(last) end)
                        pcall(function() Toggles["CONFIG_AUTOLOAD"]:SetValue(true, false) end)
                    end
                end)
            end
        end
        refreshConfigList()
    end)

    -- ============================================================
    --  ui polish â€” theme picker + custom cursor pass
    -- ============================================================
    pcall(function()
        if ThemeManager and ThemeManager.GetThemes then
            local ok, themes = pcall(function() return ThemeManager:GetThemes() end)
            if ok and type(themes) == "table" and #themes > 0 then
                table.sort(themes)
                MenuGroup:AddDropdown("SIAH_THEME", {
                    Text = "Theme",
                    Values = themes,
                    Default = nil,
                    Callback = function(Value)
                        pcall(function() ThemeManager:SetTheme(Value) end)
                    end,
                })
            end
        end
    end)
    pcall(function()
        MenuGroup:AddButton({
            Text = "Copy Invite Link",
            Func = function()
                pcall(function()
                    if type(setclipboard) == "function" then
                        setclipboard("https://discord.gg/siah")
                    end
                end)
                Library:Notify("invite copied", 3)
            end,
        })
    end)
    pcall(function()
        local cfgGroupBtn = Tabs.Config:AddLeftGroupbox("Executor Info")
        local execName = "unknown"
        pcall(function()
            if identifyexecutor then execName = identifyexecutor()
            elseif getexecutorname then execName = getexecutorname() end
        end)
        cfgGroupBtn:AddLabel("Executor: " .. tostring(execName))
        cfgGroupBtn:AddLabel("Place: " .. game.PlaceId)
        cfgGroupBtn:AddLabel("Job: " .. game.JobId)
        cfgGroupBtn:AddButton({
            Text = "Copy Job ID",
            Func = function()
                pcall(function()
                    if type(setclipboard) == "function" then setclipboard(game.JobId) end
                end)
                Library:Notify("job id copied", 2)
            end,
        })
    end)
    Library:OnUnload(function()
        pcall(destroyCrosshair)
        if crossConn then crossConn:Disconnect() crossConn = nil end
        if muteConn then muteConn:Disconnect() muteConn = nil end
    end);
    end)()
    ;(function()
    WeatherGroup:AddDivider()
    WeatherGroup:AddLabel("v2 rebuild — itsjsiah")
    -- ============================================================
    --  spectate + corner box esp + weapon esp + world tint
    -- ============================================================
    local SpecGroup = Tabs.Extras:AddLeftGroupbox("Spectate")
    local spectating = nil
    local specConn = nil
    local function stopSpectate()
        if specConn then specConn:Disconnect() specConn = nil end
        spectating = nil
        pcall(function()
            cam.CameraSubject = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
        end)
    end
    local function startSpectate(plr)
        stopSpectate()
        if not plr or not plr.Character then return end
        local hum = plr.Character:FindFirstChildOfClass("Humanoid")
        if not hum then return end
        spectating = plr
        cam.CameraSubject = hum
        specConn = plr.CharacterAdded:Connect(function(char)
            local h = char:WaitForChild("Humanoid", 5)
            if h and spectating == plr then
                cam.CameraSubject = h
            end
        end)
        Library:Notify("spectating " .. plr.Name, 3)
    end
    local function specList()
        local names = {}
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= lp then table.insert(names, plr.Name) end
        end
        table.sort(names)
        return names
    end
    SpecGroup:AddDropdown("SPEC_TARGET", {
        Text = "Player",
        Values = specList(),
        AllowNull = true,
        Default = nil,
        Callback = function(Value)
            local plr = Value and Players:FindFirstChild(Value)
            if plr and plr ~= lp then
                if Toggles["SPEC_ON"].Value then
                    startSpectate(plr)
                else
                    pcall(function() Options["SPEC_TARGET"]:SetValue(Value, false) end)
                end
            end
        end,
    })
    SpecGroup:AddToggle("SPEC_ON", {
        Text = "Spectate",
        Default = false,
        Callback = function(Value)
            if Value then
                local name = Options["SPEC_TARGET"].Value
                local plr = name and Players:FindFirstChild(name)
                if plr and plr ~= lp then
                    startSpectate(plr)
                else
                    Library:Notify("pick a player first", 3)
                    Toggles["SPEC_ON"]:SetValue(false, false)
                end
            else
                stopSpectate()
            end
        end,
    })
    SpecGroup:AddButton({
        Text = "Next Player",
        Func = function()
            local list = specList()
            if #list == 0 then return end
            local currentIdx = 1
            for i, n in ipairs(list) do
                if n == (spectating and spectating.Name) then currentIdx = i break end
            end
            local nextName = list[(currentIdx % #list) + 1]
            Options["SPEC_TARGET"]:SetValue(nextName)
            if Toggles["SPEC_ON"].Value then
                startSpectate(Players:FindFirstChild(nextName))
            end
        end,
    })
    SpecGroup:AddButton({
        Text = "Refresh List",
        Func = function()
            local names = specList()
            pcall(function() Options["SPEC_TARGET"]:SetValues(names) end)
            Library:Notify(#names .. " players", 2)
        end,
    })
    SpecGroup:AddDivider()
    SpecGroup:AddToggle("SPEC_FREECAM_NOTE", {
        Text = "Lock Camera On Respawn",
        Default = true,
        Callback = function(Value) end,
    })

    local CornerGroup = Tabs.Extras:AddRightGroupbox("Corner Box")
    local cornerDrawings = {}
    local cornerConn = nil
    local function clearCornerBoxes()
        for _, set in pairs(cornerDrawings) do
            for _, d in ipairs(set) do pcall(function() d:Remove() end) end
        end
        table.clear(cornerDrawings)
    end
    local function makeCornerSet()
        local set = {}
        for _ = 1, 16 do
            local l = Drawing.new("Line")
            l.Visible = false
            table.insert(set, l)
        end
        return set
    end
    local function drawCorners(set, x, y, w, h, color)
        local cl = math.max(6, math.floor(w * 0.25))
        local xw, yh = x + w, y + h
        local b1x = xw - cl
        local c1y = yh - cl
        local function put(i, ax, ay, bx, by)
            local o = set[i]
            o.From = Vector2.new(ax, ay)
            o.To = Vector2.new(bx, by)
            o.Color = Color3.new(0, 0, 0)
            o.Thickness = 5
            o.Visible = true
            local c = set[i + 8]
            c.From = Vector2.new(ax, ay)
            c.To = Vector2.new(bx, by)
            c.Color = color
            c.Thickness = 2
            c.Visible = true
        end
        put(1, x, y, x + cl, y)
        put(2, x, y, x, y + cl)
        put(3, b1x, y, xw, y)
        put(4, xw, y, xw, y + cl)
        put(5, x, c1y, x, yh)
        put(6, x, yh, x + cl, yh)
        put(7, xw, c1y, xw, yh)
        put(8, b1x, yh, xw, yh)
    end
    local cornerLastSeen = {}
    local function startCornerESP()
        if cornerConn then cornerConn:Disconnect() cornerConn = nil end
        clearCornerBoxes()
        cornerConn = RunService.RenderStepped:Connect(function()
            if not Toggles["CORNER_BOX"].Value then return end
            if not perfThrottle("corner", 0.04) then return end
            local color = Options["CORNER_BOX_COLOR"].Value
            local now = os.clock()
            for _, plr in ipairs(Players:GetPlayers()) do
                if isEnemy(plr) and plr.Character then
                    local head = plr.Character:FindFirstChild("Head")
                    local root = plr.Character:FindFirstChild("HumanoidRootPart")
                    local hum = plr.Character:FindFirstChildOfClass("Humanoid")
                    if head and root and hum and hum.Health > 0 then
                        local headSP, headVis = cam:WorldToViewportPoint(head.Position + Vector3.new(0, 0.6, 0))
                        local rootSP = cam:WorldToViewportPoint(root.Position - Vector3.new(0, 3.2, 0))
                        if headVis then
                            local boxH = math.abs(headSP.Y - rootSP.Y)
                            local boxW = boxH * 0.5
                            local x = headSP.X - boxW / 2
                            local y = headSP.Y
                            local set = cornerDrawings[plr]
                            if not set then
                                set = makeCornerSet()
                                cornerDrawings[plr] = set
                            end
                            drawCorners(set, x, y, boxW, boxH, color)
                            cornerLastSeen[plr] = now
                        end
                    end
                end
            end
            for plr, set in pairs(cornerDrawings) do
                if not cornerLastSeen[plr] or now - cornerLastSeen[plr] > 0.4 then
                    for _, d in ipairs(set) do pcall(function() d:Remove() end) end
                    cornerDrawings[plr] = nil
                    cornerLastSeen[plr] = nil
                end
            end
        end)
    end
    CornerGroup:AddToggle("CORNER_BOX", {
        Text = "Corner Boxes",
        Default = false,
        Callback = function(Value)
            if Value then
                startCornerESP()
            else
                if cornerConn then cornerConn:Disconnect() cornerConn = nil end
                clearCornerBoxes()
            end
        end,
    })
    CornerGroup:AddLabel("Corner Color"):AddColorPicker("CORNER_BOX_COLOR", {
        Text = "Corner Color",
        Default = Color3.fromRGB(160, 80, 255),
        Callback = function() end,
    })
    CornerGroup:AddButton({
        Text = "White",
        Func = function() Options["CORNER_BOX_COLOR"]:SetValue(Color3.fromRGB(255, 255, 255)) end,
    })
    CornerGroup:AddButton({
        Text = "Purple",
        Func = function() Options["CORNER_BOX_COLOR"]:SetValue(Color3.fromRGB(160, 80, 255)) end,
    })
    CornerGroup:AddButton({
        Text = "Red",
        Func = function() Options["CORNER_BOX_COLOR"]:SetValue(Color3.fromRGB(255, 60, 60)) end,
    })
    CornerGroup:AddButton({
        Text = "Cyan",
        Func = function() Options["CORNER_BOX_COLOR"]:SetValue(Color3.fromRGB(60, 220, 255)) end,
    })

    local WeaponEspGroup = Tabs.Extras:AddRightGroupbox("Weapon ESP")
    local weaponDrawings = {}
    local weaponLastSeen = {}
    local weaponConn = nil
    local function clearWeaponEsp()
        for _, set in pairs(weaponDrawings) do
            pcall(function() set[1]:Remove() end)
            pcall(function() set[2]:Remove() end)
        end
        table.clear(weaponDrawings)
    end
    local weaponNameCache = {}
    local function readHeldTool(plr)
        local cached = weaponNameCache[plr]
        local nowT = os.clock()
        if cached and nowT - cached.t < 0.5 then return cached.n end
        local char = plr.Character
        if not char then weaponNameCache[plr] = nil; return nil end
        local tool = char:FindFirstChildOfClass("Tool")
        local name = tool and tool.Name
        if not name then
            local bp = plr:FindFirstChild("Backpack")
            if bp then
                local equipped = bp:FindFirstChildOfClass("Tool")
                if equipped then name = equipped.Name end
            end
        end
        weaponNameCache[plr] = name and { n = name, t = nowT } or nil
        return name
    end
    local function startWeaponESP()
        if weaponConn then weaponConn:Disconnect() weaponConn = nil end
        clearWeaponEsp()
        weaponConn = RunService.RenderStepped:Connect(function()
            if not Toggles["WEAPON_ESP"].Value then return end
            if not perfThrottle("weaponEsp", 0.1) then return end
            local color = Options["WEAPON_ESP_COLOR"].Value
            local offset = Options["WEAPON_ESP_OFFSET"].Value
            local now = os.clock()
            for _, plr in ipairs(Players:GetPlayers()) do
                if isEnemy(plr) and plr.Character then
                    local head = plr.Character:FindFirstChild("Head")
                    local hum = plr.Character:FindFirstChildOfClass("Humanoid")
                    if head and hum and hum.Health > 0 then
                        local tool = readHeldTool(plr)
                        if tool then
                            local sp, vis = cam:WorldToViewportPoint(head.Position + Vector3.new(0, offset, 0))
                            local set = weaponDrawings[plr]
                            if not set then
                                local outline = Drawing.new("Text")
                                outline.Center = true
                                outline.Outline = true
                                outline.Size = 12
                                outline.Font = Drawing.Fonts.UI
                                local txt = Drawing.new("Text")
                                txt.Center = true
                                txt.Outline = true
                                txt.Size = 12
                                txt.Font = Drawing.Fonts.UI
                                set = { outline, txt }
                                weaponDrawings[plr] = set
                            end
                            set[1].Visible = vis
                            set[2].Visible = vis
                            if vis then
                                set[1].Text = tool
                                set[1].Color = Color3.new(0, 0, 0)
                                set[1].Position = Vector2.new(sp.X + 1, sp.Y + 1)
                                set[2].Text = tool
                                set[2].Color = color
                                set[2].Position = Vector2.new(sp.X, sp.Y)
                            end
                            weaponLastSeen[plr] = now
                        end
                    end
                end
            end
            for plr, set in pairs(weaponDrawings) do
                if not weaponLastSeen[plr] or now - weaponLastSeen[plr] > 0.6 then
                    pcall(function() set[1]:Remove() set[2]:Remove() end)
                    weaponDrawings[plr] = nil
                    weaponLastSeen[plr] = nil
                end
            end
        end)
    end
    WeaponEspGroup:AddToggle("WEAPON_ESP", {
        Text = "Held Weapon",
        Default = false,
        Callback = function(Value)
            if Value then
                startWeaponESP()
            else
                if weaponConn then weaponConn:Disconnect() weaponConn = nil end
                clearWeaponEsp()
            end
        end,
    })
    WeaponEspGroup:AddLabel("Weapon Color"):AddColorPicker("WEAPON_ESP_COLOR", {
        Text = "Weapon Color",
        Default = Color3.fromRGB(255, 210, 80),
        Callback = function() end,
    })
    WeaponEspGroup:AddSlider("WEAPON_ESP_OFFSET", {
        Text = "Y Offset",
        Default = 1.9, Min = 0.5, Max = 5, Rounding = 1,
        Callback = function() end,
    })

    local TintGroup = Tabs.Extras:AddRightGroupbox("World Tint")
    local tintCC = nil
    local function applyTint()
        if not tintCC or not tintCC.Parent then
            tintCC = Instance.new("ColorCorrectionEffect")
            tintCC.Name = "SiahTint"
            tintCC.Parent = Lighting
        end
        tintCC.Brightness = Options["TINT_BRIGHTNESS"].Value
        tintCC.Contrast = Options["TINT_CONTRAST"].Value
        tintCC.Saturation = Options["TINT_SATURATION"].Value
        tintCC.TintColor = Options["TINT_COLOR"].Value
        tintCC.Enabled = true
    end
    local function removeTint()
        if tintCC then pcall(function() tintCC:Destroy() end) tintCC = nil end
    end
    TintGroup:AddToggle("TINT_ENABLED", {
        Text = "Enable Tint",
        Default = false,
        Callback = function(Value)
            if Value then applyTint() else removeTint() end
        end,
    })
    TintGroup:AddSlider("TINT_BRIGHTNESS", {
        Text = "Brightness",
        Default = 0, Min = -0.3, Max = 0.3, Rounding = 2,
        Callback = function() if Toggles["TINT_ENABLED"].Value then applyTint() end end,
    })
    TintGroup:AddSlider("TINT_CONTRAST", {
        Text = "Contrast",
        Default = 0, Min = -0.5, Max = 1, Rounding = 2,
        Callback = function() if Toggles["TINT_ENABLED"].Value then applyTint() end end,
    })
    TintGroup:AddSlider("TINT_SATURATION", {
        Text = "Saturation",
        Default = 0, Min = -1, Max = 1, Rounding = 2,
        Callback = function() if Toggles["TINT_ENABLED"].Value then applyTint() end end,
    })
    TintGroup:AddLabel("Tint Color"):AddColorPicker("TINT_COLOR", {
        Text = "Tint Color",
        Default = Color3.fromRGB(255, 255, 255),
        Callback = function() if Toggles["TINT_ENABLED"].Value then applyTint() end end,
    })
    TintGroup:AddButton({
        Text = "Clear Tint",
        Func = function()
            removeTint()
            if Toggles["TINT_ENABLED"].Value then Toggles["TINT_ENABLED"]:SetValue(false) end
        end,
    })
    TintGroup:AddDivider()
    local timeOfDayConn = nil
    TintGroup:AddSlider("TIME_OF_DAY", {
        Text = "Time Of Day",
        Default = 14, Min = 0, Max = 24, Rounding = 1,
        Suffix = "h",
        Callback = function(Value)
            if Toggles["TIME_LOCK"].Value then
                pcall(function() Lighting.ClockTime = Value end)
            end
        end,
    })
    TintGroup:AddToggle("TIME_LOCK", {
        Text = "Lock Time",
        Default = false,
        Callback = function(Value)
            if timeOfDayConn then timeOfDayConn:Disconnect() timeOfDayConn = nil end
            if Value then
                local t = Options["TIME_OF_DAY"].Value
                pcall(function() Lighting.ClockTime = t end)
                timeOfDayConn = RunService.Heartbeat:Connect(function()
                    if not Toggles["TIME_LOCK"].Value then return end
                    pcall(function() Lighting.ClockTime = Options["TIME_OF_DAY"].Value end)
                end)
            end
        end,
    })
    Library:OnUnload(function()
        pcall(clearCornerBoxes)
        pcall(clearWeaponEsp)
        pcall(stopSpectate)
        pcall(removeTint)
        if weaponConn then weaponConn:Disconnect() weaponConn = nil end
        if cornerConn then cornerConn:Disconnect() cornerConn = nil end
        if timeOfDayConn then timeOfDayConn:Disconnect() timeOfDayConn = nil end
    end);
    end)()
    ;(function()
    -- ============================================================
    --  radar + death log
    -- ============================================================
    local RadarGroup = Tabs.Extras:AddLeftGroupbox("Radar")
    local radarState = { enabled = false, size = 170, range = 250, conns = {}, drawings = {} }
    local function destroyRadar()
        local dots = radarState.drawings.dots
        if dots then
            for _, d in pairs(dots) do pcall(function() d:Remove() end) end
        end
        for k, d in pairs(radarState.drawings) do
            if k ~= "dots" then pcall(function() d:Remove() end) end
        end
        table.clear(radarState.drawings)
        for _, c in ipairs(radarState.conns) do pcall(function() c:Disconnect() end) end
        table.clear(radarState.conns)
        radarState.enabled = false
    end
    local function radarDot()
        local dot = Drawing.new("Square")
        dot.Filled = true
        dot.Size = Vector2.new(6, 6)
        dot.Visible = false
        return dot
    end
    local function buildRadar()
        destroyRadar()
        radarState.enabled = true
        local bg = Drawing.new("Square")
        bg.Filled = true
        bg.Color = Color3.fromRGB(14, 14, 18)
        bg.Transparency = 0.35
        bg.Size = Vector2.new(radarState.size, radarState.size)
        bg.Visible = true
        radarState.drawings.bg = bg
        local border = Drawing.new("Square")
        border.Filled = false
        border.Color = Color3.fromRGB(160, 80, 255)
        border.Thickness = 2
        border.Size = bg.Size
        border.Visible = true
        radarState.drawings.border = border
        local ring = Drawing.new("Circle")
        ring.Filled = false
        ring.Color = Color3.fromRGB(80, 50, 130)
        ring.Thickness = 1
        ring.Radius = radarState.size * 0.33
        ring.Visible = true
        radarState.drawings.ring = ring
        local me = Drawing.new("Circle")
        me.Filled = true
        me.Color = Color3.fromRGB(120, 255, 140)
        me.Radius = 4
        me.Visible = true
        radarState.drawings.me = me
        local dir = Drawing.new("Line")
        dir.Color = Color3.fromRGB(120, 255, 140)
        dir.Thickness = 2
        dir.Visible = true
        radarState.drawings.dir = dir
        radarState.drawings.dots = {}
        radarState.conns[#radarState.conns + 1] = RunService.RenderStepped:Connect(function()
            if not radarState.enabled then return end
            if not perfThrottle("radar", 0.066) then return end
            local vp = cam.ViewportSize
            local margin = 24
            local cx = vp.X - margin - radarState.size / 2
            local cy = margin + radarState.size / 2
            local half = radarState.size / 2
            bg.Position = Vector2.new(cx - half, cy - half)
            border.Position = bg.Position
            ring.Position = Vector2.new(cx, cy)
            me.Position = Vector2.new(cx, cy)
            dir.From = Vector2.new(cx, cy)
            local yaw = math.atan2(-cam.CFrame.LookVector.X, -cam.CFrame.LookVector.Z)
            dir.To = Vector2.new(cx + math.sin(yaw) * (half - 8), cy - math.cos(yaw) * (half - 8))
            dir.Visible = true
            local root = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
            if not root then return end
            local myPos = root.Position
            local seenAt = radarState.seenAt or {}
            radarState.seenAt = seenAt
            local rnow = os.clock()
            for _, plr in ipairs(Players:GetPlayers()) do
                if plr ~= lp and plr.Character then
                    local pRoot = plr.Character:FindFirstChild("HumanoidRootPart")
                    local hum = plr.Character:FindFirstChildOfClass("Humanoid")
                    if pRoot and hum and hum.Health > 0 then
                        local rel = pRoot.Position - myPos
                        local rx = rel.X * math.cos(-yaw) - rel.Z * math.sin(-yaw)
                        local rz = rel.X * math.sin(-yaw) + rel.Z * math.cos(-yaw)
                        local mag = math.sqrt(rx * rx + rz * rz)
                        local scale = (half - 10) / radarState.range
                        local px = cx + rx * scale
                        local py = cy - rz * scale
                        if mag > radarState.range then
                            local nx = (rx / mag)
                            local nz = (rz / mag)
                            px = cx + nx * (half - 10)
                            py = cy - nz * (half - 10)
                        end
                        local dot = radarState.drawings.dots[plr]
                        if not dot then
                            dot = radarDot()
                            radarState.drawings.dots[plr] = dot
                        end
                        dot.Position = Vector2.new(px - 3, py - 3)
                        dot.Color = plr:GetAttribute("TeamID") == lp:GetAttribute("TeamID")
                            and Color3.fromRGB(90, 160, 255)
                            or Color3.fromRGB(255, 80, 80)
                        dot.Visible = true
                        seenAt[plr] = rnow
                    end
                end
            end
            for plr, dot in pairs(radarState.drawings.dots) do
                if not seenAt[plr] or rnow - seenAt[plr] > 0.5 or not plr.Parent then
                    pcall(function() dot:Remove() end)
                    radarState.drawings.dots[plr] = nil
                end
            end
        end)
    end
    RadarGroup:AddToggle("RADAR_ENABLED", {
        Text = "Radar",
        Default = false,
        Callback = function(Value)
            radarState.enabled = Value
            if Value then buildRadar() else destroyRadar() end
        end,
    })
    RadarGroup:AddSlider("RADAR_RANGE", {
        Text = "Range",
        Default = 250, Min = 50, Max = 1000, Rounding = 0,
        Suffix = " studs",
        Callback = function(Value)
            radarState.range = Value
            if radarState.enabled then buildRadar() end
        end,
    })
    RadarGroup:AddSlider("RADAR_SIZE", {
        Text = "Size",
        Default = 170, Min = 100, Max = 300, Rounding = 0,
        Callback = function(Value)
            radarState.size = Value
            if radarState.enabled then buildRadar() end
        end,
    })
    RadarGroup:AddLabel("green = you, red = enemy")
    RadarGroup:AddLabel("blue = teammate")

    local LogGroup = Tabs.Extras:AddRightGroupbox("Death Log")
    local logLines = {}
    local logDrawings = {}
    local logConn = nil
    local function pushLog(text)
        local stamp = os.date("%H:%M:%S")
        table.insert(logLines, 1, stamp .. "  " .. text)
        if #logLines > 7 then table.remove(logLines) end
    end
    local function rebuildLogDrawings()
        for _, d in ipairs(logDrawings) do pcall(function() d:Remove() end) end
        table.clear(logDrawings)
        for i, line in ipairs(logLines) do
            local out = Drawing.new("Text")
            out.Text = line
            out.Size = 13
            out.Font = Drawing.Fonts.UI
            out.Center = false
            out.Outline = true
            out.Color = Color3.new(0, 0, 0)
            out.Position = Vector2.new(21, 19 + (i - 1) * 16)
            out.Visible = false
            local txt = Drawing.new("Text")
            txt.Text = line
            txt.Size = 13
            txt.Font = Drawing.Fonts.UI
            txt.Center = false
            txt.Outline = true
            txt.Color = Color3.fromRGB(230, 230, 240)
            txt.Position = Vector2.new(20, 18 + (i - 1) * 16)
            txt.Visible = false
            table.insert(logDrawings, out)
            table.insert(logDrawings, txt)
        end
    end
    local function watchPlayer(plr)
        if plr == lp then return end
        plr.CharacterAdded:Connect(function(char)
            local hum = char:WaitForChild("Humanoid", 10)
            if not hum then return end
            hum.Died:Connect(function()
                pushLog(plr.Name .. " died")
                if Toggles["DEATHLOG_ON"].Value then
                    rebuildLogDrawings()
                    for _, d in ipairs(logDrawings) do d.Visible = true end
                end
            end)
        end)
        if plr.Character then
            local hum = plr.Character:FindFirstChildOfClass("Humanoid")
            if hum then
                hum.Died:Connect(function()
                    pushLog(plr.Name .. " died")
                    if Toggles["DEATHLOG_ON"].Value then
                        rebuildLogDrawings()
                        for _, d in ipairs(logDrawings) do d.Visible = true end
                    end
                end)
            end
        end
    end
    for _, plr in ipairs(Players:GetPlayers()) do watchPlayer(plr) end
    Players.PlayerAdded:Connect(watchPlayer)
    lp.CharacterAdded:Connect(function(char)
        local hum = char:WaitForChild("Humanoid", 10)
        if hum then
            hum.Died:Connect(function()
                pushLog("you died")
                if Toggles["DEATHLOG_ON"].Value then
                    rebuildLogDrawings()
                    for _, d in ipairs(logDrawings) do d.Visible = true end
                end
            end)
        end
    end)
    LogGroup:AddToggle("DEATHLOG_ON", {
        Text = "Show Log",
        Default = false,
        Callback = function(Value)
            if Value then
                rebuildLogDrawings()
                for _, d in ipairs(logDrawings) do d.Visible = true end
            else
                for _, d in ipairs(logDrawings) do d.Visible = false end
            end
        end,
    })
    LogGroup:AddButton({
        Text = "Clear Log",
        Func = function()
            table.clear(logLines)
            rebuildLogDrawings()
            if Toggles["DEATHLOG_ON"].Value then
                for _, d in ipairs(logDrawings) do d.Visible = true end
            end
        end,
    })
    LogGroup:AddLabel("logs deaths in the lobby")
    LogGroup:AddLabel("timestamped, top left corner")
    Library:OnUnload(function()
        pcall(destroyRadar)
        for _, d in ipairs(logDrawings) do pcall(function() d:Remove() end) end
        table.clear(logDrawings)
    end);
    end)()
    ;(function()
    -- ============================================================
    --  streak counter + about
    -- ============================================================
    local StreakGroup = Tabs.Misc:AddLeftGroupbox("Streak")
    local streakState = { count = 0, best = 0, enabled = false, drawn = nil, outline = nil }
    local function drawStreak()
        if streakState.outline then pcall(function() streakState.outline:Remove() end) streakState.outline = nil end
        if streakState.drawn then pcall(function() streakState.drawn:Remove() end) streakState.drawn = nil end
        if not streakState.enabled then return end
        local vp = cam.ViewportSize
        local text = ("streak: %d   best: %d"):format(streakState.count, streakState.best)
        local o = Drawing.new("Text")
        o.Text = text
        o.Size = 16
        o.Font = Drawing.Fonts.UI
        o.Center = true
        o.Outline = true
        o.Color = Color3.new(0, 0, 0)
        o.Position = Vector2.new(vp.X / 2 + 1, 71)
        local t = Drawing.new("Text")
        t.Text = text
        t.Size = 16
        t.Font = Drawing.Fonts.UI
        t.Center = true
        t.Outline = true
        t.Color = Color3.fromRGB(255, 200, 60)
        t.Position = Vector2.new(vp.X / 2, 70)
        streakState.outline = o
        streakState.drawn = t
    end
    local lastDeaths = {}
    local function watchStreakDeaths()
        if not perfThrottle("streak", 0.5) then return end
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= lp and plr.Character and not lastDeaths[plr] then
                local hum = plr.Character:FindFirstChildOfClass("Humanoid")
                if hum then
                    lastDeaths[plr] = true
                    hum.Died:Connect(function()
                        if not streakState.enabled then return end
                        local myRoot = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
                        local theirRoot = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
                        if myRoot and theirRoot and (myRoot.Position - theirRoot.Position).Magnitude < 150 then
                            streakState.count = streakState.count + 1
                            if streakState.count > streakState.best then
                                streakState.best = streakState.count
                            end
                            drawStreak()
                        end
                    end)
                end
            end
        end
    end
    local streakConn = nil
    StreakGroup:AddToggle("STREAK_ON", {
        Text = "Streak Counter",
        Default = false,
        Callback = function(Value)
            streakState.enabled = Value
            if streakConn then streakConn:Disconnect() streakConn = nil end
            if Value then
                for _, plr in ipairs(Players:GetPlayers()) do lastDeaths[plr] = nil end
                watchStreakDeaths()
                streakConn = RunService.Heartbeat:Connect(watchStreakDeaths)
                lp.CharacterAdded:Connect(function(char)
                    local hum = char:WaitForChild("Humanoid", 10)
                    if hum then
                        hum.Died:Connect(function()
                            streakState.count = 0
                            if streakState.enabled then drawStreak() end
                        end)
                    end
                end)
                drawStreak()
                Library:Notify("streak counter on", 2)
            else
                drawStreak()
            end
        end,
    })
    StreakGroup:AddButton({
        Text = "Reset Streak",
        Func = function()
            streakState.count = 0
            if streakState.enabled then drawStreak() end
        end,
    })
    StreakGroup:AddLabel("counts kills near you")
    StreakGroup:AddLabel("resets when you die")

    local AboutGroup = Tabs.Config:AddRightGroupbox("About")
    AboutGroup:AddLabel("siah lua v2 by itsjsiah")
    AboutGroup:AddLabel("rebuilt on the kickahook v3 framework")
    AboutGroup:AddDivider()
    AboutGroup:AddLabel("v2 changelog:")
    AboutGroup:AddLabel("+ weather engine (rain/snow/blizzard/fog)")
    AboutGroup:AddLabel("+ config manager with autoload")
    AboutGroup:AddLabel("+ chams, corner boxes, weapon + distance esp")
    AboutGroup:AddLabel("+ head markers, radar, death log, streaks")
    AboutGroup:AddLabel("+ hitbox expander, spectate, crosshair studio")
    AboutGroup:AddLabel("+ movement+ (speed/gravity/jump/fov/thirdperson)")
    AboutGroup:AddLabel("+ world tint, time lock, qol tools")
    AboutGroup:AddDivider()
    AboutGroup:AddButton({
        Text = "Copy Script Name",
        Func = function()
            pcall(function()
                if type(setclipboard) == "function" then
                    setclipboard("siah lua v2 by itsjsiah")
                end
            end)
            Library:Notify("copied", 2)
        end,
    })
    Library:OnUnload(function()
        if streakConn then streakConn:Disconnect() streakConn = nil end
        if streakState.outline then pcall(function() streakState.outline:Remove() end) streakState.outline = nil end
        if streakState.drawn then pcall(function() streakState.drawn:Remove() end) streakState.drawn = nil end
    end);
    end)()
    print("siah lua v2 by itsjsiah Loaded successfully!")
end

pcall(function()
    loadMainScript()
end)
