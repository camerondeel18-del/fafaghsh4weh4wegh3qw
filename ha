local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer
local UIS = game:GetService("UserInputService")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

-- PERSISTENCE
local SETTINGS_FILE = "mm2_hub_settings.json"

local function safeReadSettings()
	if not isfile or not readfile or not isfile(SETTINGS_FILE) then
		return {}
	end
	local ok, data = pcall(function()
		return HttpService:JSONDecode(readfile(SETTINGS_FILE))
	end)
	if ok and type(data) == "table" then
		return data
	end
	return {}
end

local function safeWriteSettings(tbl)
	if not writefile then return end
	pcall(function()
		local json = HttpService:JSONEncode(tbl)
		writefile(SETTINGS_FILE, json)
	end)
end

local saved = safeReadSettings()

-- USER SETTINGS
local HotkeyKey = Enum.KeyCode[saved.HotkeyKey or "RightShift"]
local WaitingForKey = false

local XrayKey = Enum.KeyCode[saved.XrayKey or "X"]
local WaitingForXrayKey = false

local GrabGunKey = Enum.KeyCode[saved.GrabGunKey or "G"]
local WaitingForGrabGunKey = false

-- TOGGLES
local ChamsESPEnabled = saved.ChamsESPEnabled ~= false
local RoleESPEnabled = saved.RoleESPEnabled ~= false
local GunESPEnabled = saved.GunESPEnabled ~= false
local XrayEnabled = saved.XrayEnabled == true
local FlyEnabled = saved.FlyEnabled == true
local NoclipEnabled = saved.NoclipEnabled == true
local AutoKillEnabled = saved.AutoKillEnabled == true

local function SaveAllSettings()
	safeWriteSettings({
		HotkeyKey = HotkeyKey.Name,
		XrayKey = XrayKey.Name,
		GrabGunKey = GrabGunKey.Name,
		ChamsESPEnabled = ChamsESPEnabled,
		RoleESPEnabled = RoleESPEnabled,
		GunESPEnabled = GunESPEnabled,
		XrayEnabled = XrayEnabled,
		FlyEnabled = FlyEnabled,
		NoclipEnabled = NoclipEnabled,
		AutoKillEnabled = AutoKillEnabled,
	})
end

-- ROLE CACHE
local RoleCache = {}
local MurdererCharacter = nil
local SheriffCharacter = nil

-- REMOVE FUNCTIONS
local function RemoveChamsESP()
	for _,player in pairs(Players:GetPlayers()) do
		if player.Character then
			local esp = player.Character:FindFirstChild("ChamsESP")
			if esp then esp:Destroy() end
		end
	end
end

local function RemoveGunESP()
	for _,v in pairs(workspace:GetDescendants()) do
		if v.Name == "GunESP" then
			v:Destroy()
		end
	end
end

-- XRAY
local xrayCache = {}
local xrayConn

local function IsPlayerPart(part)
	for _,p in pairs(Players:GetPlayers()) do
		if p.Character and part:IsDescendantOf(p.Character) then
			return true
		end
	end
	return false
end

local function ApplyXrayToPart(part)
	if not part:IsA("BasePart") then return end
	if IsPlayerPart(part) then return end
	if xrayCache[part] == nil then
		xrayCache[part] = part.LocalTransparencyModifier
	end
	part.LocalTransparencyModifier = 0.65
end

local function EnableXray()
	for _,v in pairs(workspace:GetDescendants()) do
		ApplyXrayToPart(v)
	end
	if xrayConn then xrayConn:Disconnect() end
	xrayConn = workspace.DescendantAdded:Connect(function(v)
		ApplyXrayToPart(v)
	end)
end

local function DisableXray()
	if xrayConn then xrayConn:Disconnect() end
	xrayConn = nil
	for part,old in pairs(xrayCache) do
		if part and part.Parent then
			part.LocalTransparencyModifier = old
		end
	end
	xrayCache = {}
end

-- FLY SYSTEM
local flyConn
local flySpeed = saved.FlySpeed or 50
local flyKeys = {W = false, A = false, S = false, D = false, Space = false, LeftShift = false}

local function StartFly()
	if flyConn then flyConn:Disconnect() end
	
	local char = LocalPlayer.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	
	local camera = workspace.CurrentCamera
	local bv = Instance.new("BodyVelocity")
	bv.MaxForce = Vector3.new(1e9, 1e9, 1e9)
	bv.Velocity = Vector3.zero
	bv.Parent = hrp
	
	local bg = Instance.new("BodyGyro")
	bg.MaxTorque = Vector3.new(1e9, 1e9, 1e9)
	bg.P = 1e9
	bg.CFrame = hrp.CFrame
	bg.Parent = hrp
	
	flyConn = RunService.RenderStepped:Connect(function()
		if not FlyEnabled then return end
		if not hrp or not hrp.Parent then 
			local newChar = LocalPlayer.Character
			if newChar then
				hrp = newChar:FindFirstChild("HumanoidRootPart")
				if hrp then
					bv.Parent = hrp
					bg.Parent = hrp
				end
			end
			return
		end
		
		camera = workspace.CurrentCamera
		local moveDir = Vector3.zero
		
		if flyKeys.W then moveDir = moveDir + camera.CFrame.LookVector end
		if flyKeys.S then moveDir = moveDir - camera.CFrame.LookVector end
		if flyKeys.A then moveDir = moveDir - camera.CFrame.RightVector end
		if flyKeys.D then moveDir = moveDir + camera.CFrame.RightVector end
		if flyKeys.Space then moveDir = moveDir + Vector3.new(0, 1, 0) end
		if flyKeys.LeftShift then moveDir = moveDir - Vector3.new(0, 1, 0) end
		
		if moveDir.Magnitude > 0 then
			moveDir = moveDir.Unit * flySpeed
		end
		
		bv.Velocity = moveDir
		bg.CFrame = camera.CFrame
	end)
end

local function StopFly()
	if flyConn then
		flyConn:Disconnect()
		flyConn = nil
	end
	local char = LocalPlayer.Character
	if char then
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if hrp then
			for _,v in pairs(hrp:GetChildren()) do
				if v:IsA("BodyVelocity") or v:IsA("BodyGyro") then
					v:Destroy()
				end
			end
		end
	end
end

-- NOCLIP SYSTEM
local noclipConn

local function StartNoclip()
	if noclipConn then noclipConn:Disconnect() end
	noclipConn = RunService.Stepped:Connect(function()
		if not NoclipEnabled then return end
		local char = LocalPlayer.Character
		if char then
			for _,v in pairs(char:GetDescendants()) do
				if v:IsA("BasePart") then
					v.CanCollide = false
				end
			end
		end
	end)
end

local function StopNoclip()
	if noclipConn then
		noclipConn:Disconnect()
		noclipConn = nil
	end
	local char = LocalPlayer.Character
	if char then
		for _,v in pairs(char:GetDescendants()) do
			if v:IsA("BasePart") then
				v.CanCollide = true
			end
		end
	end
end

-- GRAB GUN FUNCTION
local function GrabGun()
	local char = LocalPlayer.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	local gun = workspace:FindFirstChild("GunDrop", true)
	if not gun then return end

	local originalCFrame = hrp.CFrame
	local target = gun:IsA("BasePart") and gun or gun:FindFirstChildWhichIsA("BasePart")
	if not target then return end

	hrp.CFrame = target.CFrame + Vector3.new(0,2,0)
	task.wait(0.15)
	hrp.CFrame = originalCFrame
end

-- KILL ALL (MURDERER)
local autoKillConn

local function IsMurderer()
	local char = LocalPlayer.Character
	if not char then return false end
	return char:FindFirstChild("Knife") ~= nil or LocalPlayer.Backpack:FindFirstChild("Knife") ~= nil
end

local function IsSheriff()
	local char = LocalPlayer.Character
	if not char then return false end
	return char:FindFirstChild("Gun") ~= nil or LocalPlayer.Backpack:FindFirstChild("Gun") ~= nil
end

local function GetMurderer()
	for _,v in pairs(Players:GetPlayers()) do
		if v ~= LocalPlayer and v.Character then
			if v.Character:FindFirstChild("Knife") or v.Backpack:FindFirstChild("Knife") then
				return v.Character
			end
		end
	end
	return nil
end

local function KillAll()
	if not IsMurderer() then return end
	
	local char = LocalPlayer.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	
	local knife = char:FindFirstChild("Knife") or LocalPlayer.Backpack:FindFirstChild("Knife")
	if knife and knife.Parent == LocalPlayer.Backpack then
		knife.Parent = char
	end
	
	for _,player in pairs(Players:GetPlayers()) do
		if player ~= LocalPlayer and player.Character then
			local targetHrp = player.Character:FindFirstChild("HumanoidRootPart")
			if targetHrp then
				hrp.CFrame = targetHrp.CFrame * CFrame.new(0, 0, 2)
				task.wait(0.1)
				if knife then
					pcall(function()
						knife:Activate()
					end)
				end
				task.wait(0.1)
			end
		end
	end
end

local function StartAutoKill()
	if autoKillConn then autoKillConn:Disconnect() end
	autoKillConn = RunService.Heartbeat:Connect(function()
		if AutoKillEnabled and IsMurderer() then
			KillAll()
			AutoKillEnabled = false
			SaveAllSettings()
		end
	end)
end

-- GET MURDERER (SHERIFF TP)
local function GetMurdererTP()
	if not IsSheriff() then return end
	
	local murderer = GetMurderer()
	if not murderer then return end
	
	local char = LocalPlayer.Character
	if not char then return end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	
	local murdererHrp = murderer:FindFirstChild("HumanoidRootPart")
	if murdererHrp then
		hrp.CFrame = murdererHrp.CFrame * CFrame.new(0, 0, 5)
	end
end

-- INPUT HANDLING
UIS.InputBegan:Connect(function(input, gp)
	if gp then return end
	if input.UserInputType == Enum.UserInputType.Keyboard then
		local keyName = input.KeyCode.Name
		if flyKeys[keyName] ~= nil then
			flyKeys[keyName] = true
		end
	end
end)

UIS.InputEnded:Connect(function(input, gp)
	if gp then return end
	if input.UserInputType == Enum.UserInputType.Keyboard then
		local keyName = input.KeyCode.Name
		if flyKeys[keyName] ~= nil then
			flyKeys[keyName] = false
		end
	end
end)

-- ROLE DETECTION
local function ParseRoleText(t)
	t = (t or ""):lower()
	if t:find("murder") then return "Murderer" end
	if t:find("sheriff") then return "Sheriff" end
	if t:find("innocent") then return "Innocent" end
	return nil
end

local function SetLocalRole(role)
	if role then
		RoleCache[LocalPlayer] = role
	end
end

local function HookRoleLabel(lbl)
	if not lbl or not lbl:IsA("TextLabel") then return end
	local role = ParseRoleText(lbl.Text)
	if role then SetLocalRole(role) end
	lbl:GetPropertyChangedSignal("Text"):Connect(function()
		local r = ParseRoleText(lbl.Text)
		if r then SetLocalRole(r) end
	end)
end

local function ScanRoleLabel()
	local pg = LocalPlayer:FindFirstChild("PlayerGui")
	if not pg then return end
	for _,d in ipairs(pg:GetDescendants()) do
		if d.Name == "Role" and d:IsA("TextLabel") then
			HookRoleLabel(d)
		end
	end
end

local function HookPlayerGui()
	local pg = LocalPlayer:WaitForChild("PlayerGui", 10)
	if not pg then return end

	pg.DescendantAdded:Connect(function(d)
		if d.Name == "Role" and d:IsA("TextLabel") then
			HookRoleLabel(d)
		end
	end)

	ScanRoleLabel()
end

HookPlayerGui()
LocalPlayer.CharacterAdded:Connect(function()
	task.wait(0.5)
	ScanRoleLabel()
	if FlyEnabled then
		task.wait(0.5)
		StartFly()
	end
	if NoclipEnabled then
		StartNoclip()
	end
end)

local function GetMurdererV1()
	for _,v in pairs(Players:GetPlayers()) do
		if v.Character and (v.Character:FindFirstChild("Knife") or v.Backpack:FindFirstChild("Knife")) then
			return v.Character
		end
	end
end

local function GetSheriffV1()
	for _,v in pairs(Players:GetPlayers()) do
		if v.Character and (v.Character:FindFirstChild("Gun") or v.Backpack:FindFirstChild("Gun")) then
			return v.Character
		end
	end
end

local function ResolveRoleFromCache(char)
	for plr,role in pairs(RoleCache) do
		if plr.Character == char then
			return role
		end
	end
	return nil
end

local function GetRoleColor(char)
	if RoleESPEnabled then
		local cached = ResolveRoleFromCache(char)
		if cached == "Murderer" then
			return Color3.fromRGB(255,60,60)
		elseif cached == "Sheriff" then
			return Color3.fromRGB(80,150,255)
		end

		local murderer = GetMurdererV1()
		local sheriff = GetSheriffV1()
		if char == murderer then
			return Color3.fromRGB(255,60,60)
		elseif char == sheriff then
			return Color3.fromRGB(80,150,255)
		end
	end
	return Color3.fromRGB(0,255,0)
end

-- CHAMS
local function ApplyChams(char,color)
	if not char then return end

	local existing = char:FindFirstChild("ChamsESP")
	if existing then
		existing.FillColor = color
		existing.OutlineColor = color
		return
	end

	local h = Instance.new("Highlight")
	h.Name = "ChamsESP"
	h.FillTransparency = 0.75
	h.OutlineTransparency = 0.25
	h.FillColor = color
	h.OutlineColor = color
	h.Parent = char
end

-- GUN ESP
local function CreateGunESP(gun)
	if not GunESPEnabled then return end
	if gun:FindFirstChild("GunESP") then return end

	local highlight = Instance.new("Highlight")
	highlight.Name = "GunESP"
	highlight.FillColor = Color3.fromRGB(170,120,255)
	highlight.FillTransparency = 0.7
	highlight.OutlineTransparency = 0.2
	highlight.Parent = gun

	local billboard = Instance.new("BillboardGui",gun)
	billboard.Name = "GunESP"
	billboard.Size = UDim2.new(0,120,0,20)
	billboard.StudsOffset = Vector3.new(0,2,0)
	billboard.AlwaysOnTop = true

	local text = Instance.new("TextLabel",billboard)
	text.Size = UDim2.new(1,0,1,0)
	text.BackgroundTransparency = 1
	text.Text = "Gun Dropped"
	text.TextColor3 = Color3.fromRGB(210,190,255)
	text.Font = Enum.Font.GothamBold
	text.TextScaled = true
	text.TextStrokeTransparency = 0
end

workspace.DescendantAdded:Connect(function(obj)
	if obj.Name == "GunDrop" and obj:IsA("BasePart") and GunESPEnabled then
		CreateGunESP(obj)
	end
end)

-- MODERN UI
local gui = Instance.new("ScreenGui")
gui.Name = "MM2Hub"
gui.ResetOnSpawn = false
gui.Parent = game.CoreGui

local main = Instance.new("Frame",gui)
main.Size = UDim2.new(0,600,0,380)
main.Position = UDim2.new(0.5,-300,0.5,-190)
main.BackgroundColor3 = Color3.fromRGB(15,15,18)
main.BorderSizePixel = 0
main.Active = true
main.Draggable = true

-- Shadow
local shadow = Instance.new("ImageLabel",main)
shadow.Name = "Shadow"
shadow.BackgroundTransparency = 1
shadow.Position = UDim2.new(0,-15,0,-15)
shadow.Size = UDim2.new(1,30,1,30)
shadow.Image = "rbxassetid://1316045217"
shadow.ImageColor3 = Color3.fromRGB(0,0,0)
shadow.ImageTransparency = 0.6
shadow.ScaleType = Enum.ScaleType.Slice
shadow.SliceCenter = Rect.new(10,10,118,118)

local corner = Instance.new("UICorner",main)
corner.CornerRadius = UDim.new(0,12)

-- TOP BAR (Glass effect)
local titleBar = Instance.new("Frame",main)
titleBar.Size = UDim2.new(1,0,0,42)
titleBar.BackgroundColor3 = Color3.fromRGB(25,25,30)
titleBar.BorderSizePixel = 0

local titleCorner = Instance.new("UICorner",titleBar)
titleCorner.CornerRadius = UDim.new(0,12)

local titleFix = Instance.new("Frame",titleBar)
titleFix.Size = UDim2.new(1,0,0,10)
titleFix.Position = UDim2.new(0,0,1,-10)
titleFix.BackgroundColor3 = Color3.fromRGB(25,25,30)
titleFix.BorderSizePixel = 0

-- Logo/Icon
local icon = Instance.new("TextLabel",titleBar)
icon.Size = UDim2.new(0,28,0,28)
icon.Position = UDim2.new(0,12,0,7)
icon.BackgroundColor3 = Color3.fromRGB(255,60,60)
icon.Text = "M"
icon.TextColor3 = Color3.fromRGB(255,255,255)
icon.Font = Enum.Font.GothamBold
icon.TextSize = 16
Instance.new("UICorner",icon).CornerRadius = UDim.new(0,6)

local minimizeBtn = Instance.new("TextButton",titleBar)
minimizeBtn.Size = UDim2.new(0,32,0,26)
minimizeBtn.Position = UDim2.new(1,-44,0.5,-13)
minimizeBtn.BackgroundColor3 = Color3.fromRGB(40,40,48)
minimizeBtn.TextColor3 = Color3.fromRGB(220,220,230)
minimizeBtn.Font = Enum.Font.GothamBold
minimizeBtn.TextSize = 14
minimizeBtn.Text = "−"
Instance.new("UICorner",minimizeBtn).CornerRadius = UDim.new(0,6)

local title = Instance.new("TextLabel",titleBar)
title.Size = UDim2.new(0,200,1,0)
title.Position = UDim2.new(0,48,0,0)
title.BackgroundTransparency = 1
title.Text = "MM2 HUB"
title.TextColor3 = Color3.fromRGB(255,255,255)
title.Font = Enum.Font.GothamBold
title.TextSize = 16
title.TextXAlignment = Enum.TextXAlignment.Left

local subTitle = Instance.new("TextLabel",titleBar)
subTitle.Size = UDim2.new(0,150,1,0)
subTitle.Position = UDim2.new(1,-210,0,0)
subTitle.BackgroundTransparency = 1
subTitle.Text = "discord.gg/mm2hub"
subTitle.TextColor3 = Color3.fromRGB(120,120,140)
subTitle.Font = Enum.Font.Gotham
subTitle.TextSize = 11
subTitle.TextXAlignment = Enum.TextXAlignment.Right

-- SIDEBAR
local sidebar = Instance.new("Frame",main)
sidebar.Size = UDim2.new(0,80,1,-42)
sidebar.Position = UDim2.new(0,0,0,42)
sidebar.BackgroundColor3 = Color3.fromRGB(20,20,24)
sidebar.BorderSizePixel = 0

local sideCorner = Instance.new("UICorner",sidebar)
sideCorner.CornerRadius = UDim.new(0,0)

local topButtons = Instance.new("Frame",sidebar)
topButtons.Size = UDim2.new(1,0,1,-70)
topButtons.BackgroundTransparency = 1

local sideLayout = Instance.new("UIListLayout",topButtons)
sideLayout.FillDirection = Enum.FillDirection.Vertical
sideLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
sideLayout.SortOrder = Enum.SortOrder.LayoutOrder
sideLayout.Padding = UDim.new(0,6)

local sidePadding = Instance.new("UIPadding",topButtons)
sidePadding.PaddingTop = UDim.new(0,16)

local function SideButton(text,active,parent)
	local btn = Instance.new("TextButton",parent)
	btn.Size = UDim2.new(0,64,0,36)
	btn.BackgroundColor3 = active and Color3.fromRGB(255,60,60) or Color3.fromRGB(30,30,36)
	btn.TextColor3 = active and Color3.fromRGB(255,255,255) or Color3.fromRGB(140,140,160)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 11
	btn.Text = text
	btn.AutoButtonColor = false
	local corner = Instance.new("UICorner",btn)
	corner.CornerRadius = UDim.new(0,8)
	
	if active then
		local glow = Instance.new("ImageLabel",btn)
		glow.Name = "Glow"
		glow.BackgroundTransparency = 1
		glow.Size = UDim2.new(1,20,1,20)
		glow.Position = UDim2.new(0,-10,0,-10)
		glow.Image = "rbxassetid://10822616518"
		glow.ImageColor3 = Color3.fromRGB(255,60,60)
		glow.ImageTransparency = 0.7
		glow.ScaleType = Enum.ScaleType.Slice
		glow.SliceCenter = Rect.new(50,50,50,50)
	end
	
	return btn
end

local espBtn = SideButton("ESP",true,topButtons)
local combatBtn = SideButton("COMBAT",false,topButtons)
local teleportBtn = SideButton("TP",false,topButtons)
local miscBtn = SideButton("MISC",false,topButtons)

local settingsBtn = Instance.new("TextButton",sidebar)
settingsBtn.Size = UDim2.new(0,64,0,36)
settingsBtn.Position = UDim2.new(0.5,-32,1,-52)
settingsBtn.BackgroundColor3 = Color3.fromRGB(30,30,36)
settingsBtn.TextColor3 = Color3.fromRGB(140,140,160)
settingsBtn.Font = Enum.Font.GothamBold
settingsBtn.TextSize = 18
settingsBtn.Text = "⚙"
Instance.new("UICorner",settingsBtn).CornerRadius = UDim.new(0,8)

-- CONTENT ROOT
local contentRoot = Instance.new("Frame",main)
contentRoot.Position = UDim2.new(0,90,0,52)
contentRoot.Size = UDim2.new(1,-100,1,-62)
contentRoot.BackgroundTransparency = 1

local sectionTitle = Instance.new("TextLabel",contentRoot)
sectionTitle.Size = UDim2.new(1,0,0,24)
sectionTitle.BackgroundTransparency = 1
sectionTitle.Text = "ESP"
sectionTitle.TextColor3 = Color3.fromRGB(255,255,255)
sectionTitle.Font = Enum.Font.GothamBold
sectionTitle.TextSize = 18
sectionTitle.TextXAlignment = Enum.TextXAlignment.Left

-- PAGES
local espPage = Instance.new("ScrollingFrame",contentRoot)
espPage.Position = UDim2.new(0,0,0,28)
espPage.Size = UDim2.new(1,0,1,-28)
espPage.BackgroundTransparency = 1
espPage.ScrollBarThickness = 3
espPage.ScrollBarImageColor3 = Color3.fromRGB(60,60,70)
espPage.CanvasSize = UDim2.new(0,0,0,0)
espPage.AutomaticCanvasSize = Enum.AutomaticSize.Y

local combatPage = Instance.new("ScrollingFrame",contentRoot)
combatPage.Position = UDim2.new(0,0,0,28)
combatPage.Size = UDim2.new(1,0,1,-28)
combatPage.BackgroundTransparency = 1
combatPage.ScrollBarThickness = 3
combatPage.ScrollBarImageColor3 = Color3.fromRGB(60,60,70)
combatPage.CanvasSize = UDim2.new(0,0,0,0)
combatPage.AutomaticCanvasSize = Enum.AutomaticSize.Y
combatPage.Visible = false

local teleportPage = Instance.new("ScrollingFrame",contentRoot)
teleportPage.Position = UDim2.new(0,0,0,28)
teleportPage.Size = UDim2.new(1,0,1,-28)
teleportPage.BackgroundTransparency = 1
teleportPage.ScrollBarThickness = 3
teleportPage.ScrollBarImageColor3 = Color3.fromRGB(60,60,70)
teleportPage.CanvasSize = UDim2.new(0,0,0,0)
teleportPage.AutomaticCanvasSize = Enum.AutomaticSize.Y
teleportPage.Visible = false

local settingsPage = Instance.new("ScrollingFrame",contentRoot)
settingsPage.Position = UDim2.new(0,0,0,28)
settingsPage.Size = UDim2.new(1,0,1,-28)
settingsPage.BackgroundTransparency = 1
settingsPage.ScrollBarThickness = 3
settingsPage.ScrollBarImageColor3 = Color3.fromRGB(60,60,70)
settingsPage.CanvasSize = UDim2.new(0,0,0,0)
settingsPage.AutomaticCanvasSize = Enum.AutomaticSize.Y
settingsPage.Visible = false

local miscPage = Instance.new("ScrollingFrame",contentRoot)
miscPage.Position = UDim2.new(0,0,0,28)
miscPage.Size = UDim2.new(1,0,1,-28)
miscPage.BackgroundTransparency = 1
miscPage.ScrollBarThickness = 3
miscPage.ScrollBarImageColor3 = Color3.fromRGB(60,60,70)
miscPage.CanvasSize = UDim2.new(0,0,0,0)
miscPage.AutomaticCanvasSize = Enum.AutomaticSize.Y
miscPage.Visible = false

local function AddListLayout(parent)
	local list = Instance.new("UIListLayout",parent)
	list.FillDirection = Enum.FillDirection.Vertical
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0,10)
	local pad = Instance.new("UIPadding",parent)
	pad.PaddingTop = UDim.new(0,4)
	pad.PaddingRight = UDim.new(0,8)
end

AddListLayout(espPage)
AddListLayout(combatPage)
AddListLayout(teleportPage)
AddListLayout(settingsPage)
AddListLayout(miscPage)

-- MINIMIZE LOGIC
local minimized = false
local function SetMinimized(state)
	minimized = state
	if minimized then
		contentRoot.Visible = false
		sidebar.Visible = false
		TweenService:Create(main,TweenInfo.new(0.2),{Size = UDim2.new(0,600,0,42)}):Play()
		minimizeBtn.Text = "+"
	else
		TweenService:Create(main,TweenInfo.new(0.2),{Size = UDim2.new(0,600,0,380)}):Play()
		task.wait(0.1)
		contentRoot.Visible = true
		sidebar.Visible = true
		minimizeBtn.Text = "−"
	end
end

minimizeBtn.MouseButton1Click:Connect(function()
	SetMinimized(not minimized)
end)

-- UI COMPONENTS
local function CreateSection(parent,title)
	local sec = Instance.new("Frame",parent)
	sec.Size = UDim2.new(1,0,0,30)
	sec.BackgroundTransparency = 1
	
	local lbl = Instance.new("TextLabel",sec)
	lbl.Size = UDim2.new(1,0,1,0)
	lbl.BackgroundTransparency = 1
	lbl.Text = title
	lbl.TextColor3 = Color3.fromRGB(255,60,60)
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 12
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	
	local line = Instance.new("Frame",sec)
	line.Size = UDim2.new(1,0,0,2)
	line.Position = UDim2.new(0,0,1,-2)
	line.BackgroundColor3 = Color3.fromRGB(40,40,50)
	line.BorderSizePixel = 0
	
	return sec
end

local function CreateToggle(parent,title,desc,default,callback)
	local row = Instance.new("Frame",parent)
	row.Size = UDim2.new(1,0,0,64)
	row.BackgroundColor3 = Color3.fromRGB(25,25,30)
	row.BorderSizePixel = 0
	Instance.new("UICorner",row).CornerRadius = UDim.new(0,10)

	local titleLbl = Instance.new("TextLabel",row)
	titleLbl.Size = UDim2.new(0.65,0,0,22)
	titleLbl.Position = UDim2.new(0,14,0,10)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = title
	titleLbl.TextColor3 = Color3.fromRGB(240,240,255)
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = 13
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left

	local descLbl = Instance.new("TextLabel",row)
	descLbl.Size = UDim2.new(0.7,0,0,20)
	descLbl.Position = UDim2.new(0,14,0,32)
	descLbl.BackgroundTransparency = 1
	descLbl.Text = desc
	descLbl.TextColor3 = Color3.fromRGB(120,120,140)
	descLbl.Font = Enum.Font.Gotham
	descLbl.TextSize = 11
	descLbl.TextXAlignment = Enum.TextXAlignment.Left

	local toggleBg = Instance.new("Frame",row)
	toggleBg.Size = UDim2.new(0,48,0,24)
	toggleBg.Position = UDim2.new(1,-62,0.5,-12)
	toggleBg.BackgroundColor3 = default and Color3.fromRGB(255,60,60) or Color3.fromRGB(45,45,55)
	toggleBg.BorderSizePixel = 0
	Instance.new("UICorner",toggleBg).CornerRadius = UDim.new(1,0)

	local knob = Instance.new("Frame",toggleBg)
	knob.Size = UDim2.new(0,20,0,20)
	knob.Position = default and UDim2.new(1,-22,0,2) or UDim2.new(0,2,0,2)
	knob.BackgroundColor3 = Color3.fromRGB(255,255,255)
	knob.BorderSizePixel = 0
	Instance.new("UICorner",knob).CornerRadius = UDim.new(1,0)

	local state = default
	local function updateToggle()
		if state then
			TweenService:Create(knob,TweenInfo.new(0.15),{Position = UDim2.new(1,-22,0,2)}):Play()
			TweenService:Create(toggleBg,TweenInfo.new(0.15),{BackgroundColor3 = Color3.fromRGB(255,60,60)}):Play()
		else
			TweenService:Create(knob,TweenInfo.new(0.15),{Position = UDim2.new(0,2,0,2)}):Play()
			TweenService:Create(toggleBg,TweenInfo.new(0.15),{BackgroundColor3 = Color3.fromRGB(45,45,55)}):Play()
		end
	end

	row.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			state = not state
			updateToggle()
			callback(state)
		end
	end)

	return {
		set = function(v)
			state = v
			updateToggle()
		end,
		get = function() return state end
	}
end

local function CreateButton(parent,title,desc,btnText,callback)
	local row = Instance.new("Frame",parent)
	row.Size = UDim2.new(1,0,0,64)
	row.BackgroundColor3 = Color3.fromRGB(25,25,30)
	row.BorderSizePixel = 0
	Instance.new("UICorner",row).CornerRadius = UDim.new(0,10)

	local titleLbl = Instance.new("TextLabel",row)
	titleLbl.Size = UDim2.new(0.5,0,0,22)
	titleLbl.Position = UDim2.new(0,14,0,10)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = title
	titleLbl.TextColor3 = Color3.fromRGB(240,240,255)
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = 13
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left

	local descLbl = Instance.new("TextLabel",row)
	descLbl.Size = UDim2.new(0.6,0,0,20)
	descLbl.Position = UDim2.new(0,14,0,32)
	descLbl.BackgroundTransparency = 1
	descLbl.Text = desc
	descLbl.TextColor3 = Color3.fromRGB(120,120,140)
	descLbl.Font = Enum.Font.Gotham
	descLbl.TextSize = 11
	descLbl.TextXAlignment = Enum.TextXAlignment.Left

	local btn = Instance.new("TextButton",row)
	btn.Size = UDim2.new(0,110,0,32)
	btn.Position = UDim2.new(1,-124,0.5,-16)
	btn.BackgroundColor3 = Color3.fromRGB(40,40,50)
	btn.TextColor3 = Color3.fromRGB(255,255,255)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 12
	btn.Text = btnText
	btn.AutoButtonColor = false
	Instance.new("UICorner",btn).CornerRadius = UDim.new(0,8)
	
	btn.MouseEnter:Connect(function()
		TweenService:Create(btn,TweenInfo.new(0.15),{BackgroundColor3 = Color3.fromRGB(255,60,60)}):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(btn,TweenInfo.new(0.15),{BackgroundColor3 = Color3.fromRGB(40,40,50)}):Play()
	end)

	btn.MouseButton1Click:Connect(callback)
	return btn
end

local function CreateHotkeyButton(parent,title,desc,currentKey,callback)
	local row = Instance.new("Frame",parent)
	row.Size = UDim2.new(1,0,0,64)
	row.BackgroundColor3 = Color3.fromRGB(25,25,30)
	row.BorderSizePixel = 0
	Instance.new("UICorner",row).CornerRadius = UDim.new(0,10)

	local titleLbl = Instance.new("TextLabel",row)
	titleLbl.Size = UDim2.new(0.5,0,0,22)
	titleLbl.Position = UDim2.new(0,14,0,10)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Text = title
	titleLbl.TextColor3 = Color3.fromRGB(240,240,255)
	titleLbl.Font = Enum.Font.GothamBold
	titleLbl.TextSize = 13
	titleLbl.TextXAlignment = Enum.TextXAlignment.Left

	local descLbl = Instance.new("TextLabel",row)
	descLbl.Size = UDim2.new(0.6,0,0,20)
	descLbl.Position = UDim2.new(0,14,0,32)
	descLbl.BackgroundTransparency = 1
	descLbl.Text = desc
	descLbl.TextColor3 = Color3.fromRGB(120,120,140)
	descLbl.Font = Enum.Font.Gotham
	descLbl.TextSize = 11
	descLbl.TextXAlignment = Enum.TextXAlignment.Left

	local btn = Instance.new("TextButton",row)
	btn.Size = UDim2.new(0,110,0,32)
	btn.Position = UDim2.new(1,-124,0.5,-16)
	btn.BackgroundColor3 = Color3.fromRGB(40,40,50)
	btn.TextColor3 = Color3.fromRGB(255,255,255)
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 12
	btn.Text = tostring(currentKey.Name)
	Instance.new("UICorner",btn).CornerRadius = UDim.new(0,8)

	btn.MouseButton1Click:Connect(function()
		btn.Text = "PRESS KEY..."
		btn.BackgroundColor3 = Color3.fromRGB(255,60,60)
		callback(btn)
	end)
	
	return btn
end

-- ESP PAGE
CreateSection(espPage,"VISUALS")

CreateToggle(espPage,"Chams ESP","Highlight all players with glow",ChamsESPEnabled,function(v)
	ChamsESPEnabled = v
	if not v then RemoveChamsESP() end
	SaveAllSettings()
end)

CreateToggle(espPage,"Role Detection","Color murderer RED and sheriff BLUE",RoleESPEnabled,function(v)
	RoleESPEnabled = v
	SaveAllSettings()
end)

CreateToggle(espPage,"Gun ESP","Highlight dropped gun location",GunESPEnabled,function(v)
	GunESPEnabled = v
	if not v then RemoveGunESP() end
	SaveAllSettings()
end)

local xrayToggle = CreateToggle(espPage,"Xray Vision","See through walls",XrayEnabled,function(v)
	XrayEnabled = v
	if XrayEnabled then EnableXray() else DisableXray() end
	SaveAllSettings()
end)

-- COMBAT PAGE
CreateSection(combatPage,"MURDERER")

CreateButton(combatPage,"Kill All","Teleport to all players and kill", "KILL ALL", function()
	if IsMurderer() then
		KillAll()
	else
		warn("You are not the murderer!")
	end
end)

CreateSection(combatPage,"SHERIFF")

CreateButton(combatPage,"Get Murderer","Teleport to murderer instantly", "TP TO MURD", function()
	if IsSheriff() then
		GetMurdererTP()
	else
		warn("You are not the sheriff!")
	end
end)

-- TELEPORT PAGE
CreateSection(teleportPage,"ITEMS")

CreateButton(teleportPage,"Grab Gun","Teleport to gun and return", "GRAB", function()
	GrabGun()
end)

local grabGunKeyBtn = CreateHotkeyButton(teleportPage,"Grab Gun Hotkey","Keybind for grab gun",GrabGunKey,function(btn)
	WaitingForGrabGunKey = true
end)

-- SETTINGS PAGE
CreateSection(settingsPage,"KEYBINDS")

local guiKeyBtn = CreateHotkeyButton(settingsPage,"GUI Toggle","Show/hide menu",HotkeyKey,function(btn)
	WaitingForKey = true
end)

local xrayKeyBtn = CreateHotkeyButton(settingsPage,"Xray Toggle","Quick xray on/off",XrayKey,function(btn)
	WaitingForXrayKey = true
end)

-- MISC PAGE
CreateSection(miscPage,"MOVEMENT")

CreateToggle(miscPage,"Fly","Fly mode (WASD + Space/Shift)",FlyEnabled,function(v)
	FlyEnabled = v
	if FlyEnabled then StartFly() else StopFly() end
	SaveAllSettings()
end)

CreateToggle(miscPage,"Noclip","Walk through walls",NoclipEnabled,function(v)
	NoclipEnabled = v
	if NoclipEnabled then StartNoclip() else StopNoclip() end
	SaveAllSettings()
end)

CreateSection(miscPage,"SERVER")

CreateButton(miscPage,"Rejoin Server","Reconnect to current server", "REJOIN", function()
	TeleportService:Teleport(game.PlaceId, LocalPlayer)
end)

-- PAGE SWITCHING
local function SetPage(name)
	espPage.Visible = false
	combatPage.Visible = false
	teleportPage.Visible = false
	settingsPage.Visible = false
	miscPage.Visible = false

	for _,btn in pairs({espBtn,combatBtn,teleportBtn,miscBtn}) do
		btn.BackgroundColor3 = Color3.fromRGB(30,30,36)
		btn.TextColor3 = Color3.fromRGB(140,140,160)
		local glow = btn:FindFirstChild("Glow")
		if glow then glow:Destroy() end
	end
	settingsBtn.BackgroundColor3 = Color3.fromRGB(30,30,36)
	settingsBtn.TextColor3 = Color3.fromRGB(140,140,160)

	local function activateBtn(btn)
		btn.BackgroundColor3 = Color3.fromRGB(255,60,60)
		btn.TextColor3 = Color3.fromRGB(255,255,255)
		local glow = Instance.new("ImageLabel",btn)
		glow.Name = "Glow"
		glow.BackgroundTransparency = 1
		glow.Size = UDim2.new(1,20,1,20)
		glow.Position = UDim2.new(0,-10,0,-10)
		glow.Image = "rbxassetid://10822616518"
		glow.ImageColor3 = Color3.fromRGB(255,60,60)
		glow.ImageTransparency = 0.7
		glow.ScaleType = Enum.ScaleType.Slice
		glow.SliceCenter = Rect.new(50,50,50,50)
	end

	if name == "ESP" then
		sectionTitle.Text = "ESP"
		espPage.Visible = true
		activateBtn(espBtn)
	elseif name == "COMBAT" then
		sectionTitle.Text = "COMBAT"
		combatPage.Visible = true
		activateBtn(combatBtn)
	elseif name == "TP" then
		sectionTitle.Text = "TELEPORT"
		teleportPage.Visible = true
		activateBtn(teleportBtn)
	elseif name == "SETTINGS" then
		sectionTitle.Text = "SETTINGS"
		settingsPage.Visible = true
		settingsBtn.BackgroundColor3 = Color3.fromRGB(255,60,60)
		settingsBtn.TextColor3 = Color3.fromRGB(255,255,255)
	else
		sectionTitle.Text = "MISC"
		miscPage.Visible = true
		activateBtn(miscBtn)
	end
end

espBtn.MouseButton1Click:Connect(function() SetPage("ESP") end)
combatBtn.MouseButton1Click:Connect(function() SetPage("COMBAT") end)
teleportBtn.MouseButton1Click:Connect(function() SetPage("TP") end)
settingsBtn.MouseButton1Click:Connect(function() SetPage("SETTINGS") end)
miscBtn.MouseButton1Click:Connect(function() SetPage("MISC") end)

-- HOTKEYS
UIS.InputBegan:Connect(function(i,gp)
	if gp then return end

	if WaitingForKey then
		if i.UserInputType == Enum.UserInputType.Keyboard then
			HotkeyKey = i.KeyCode
			guiKeyBtn.Text = tostring(HotkeyKey.Name)
			guiKeyBtn.BackgroundColor3 = Color3.fromRGB(40,40,50)
			WaitingForKey = false
			SaveAllSettings()
		end
		return
	end

	if WaitingForXrayKey then
		if i.UserInputType == Enum.UserInputType.Keyboard then
			XrayKey = i.KeyCode
			xrayKeyBtn.Text = tostring(XrayKey.Name)
			xrayKeyBtn.BackgroundColor3 = Color3.fromRGB(40,40,50)
			WaitingForXrayKey = false
			SaveAllSettings()
		end
		return
	end

	if WaitingForGrabGunKey then
		if i.UserInputType == Enum.UserInputType.Keyboard then
			GrabGunKey = i.KeyCode
			grabGunKeyBtn.Text = tostring(GrabGunKey.Name)
			grabGunKeyBtn.BackgroundColor3 = Color3.fromRGB(40,40,50)
			WaitingForGrabGunKey = false
			SaveAllSettings()
		end
		return
	end

	if i.KeyCode == HotkeyKey then
		main.Visible = not main.Visible
	end

	if i.KeyCode == XrayKey then
		XrayEnabled = not XrayEnabled
		xrayToggle.set(XrayEnabled)
		if XrayEnabled then EnableXray() else DisableXray() end
		SaveAllSettings()
	end
	
	if i.KeyCode == GrabGunKey then
		GrabGun()
	end
end)

-- ESP LOOP
task.spawn(function()
	while task.wait(0.4) do
		if not ChamsESPEnabled then continue end
		for _,player in pairs(Players:GetPlayers()) do
			if player ~= LocalPlayer and player.Character then
				local color = GetRoleColor(player.Character)
				ApplyChams(player.Character,color)
			end
		end
	end
end)

-- INIT
if XrayEnabled then EnableXray() end
if FlyEnabled then StartFly() end
if NoclipEnabled then StartNoclip() end
