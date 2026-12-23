local USE_LOCAL_LIBRARY = false
local LIBRARY_URL = "https://raw.githubusercontent.com/thatonexploiter/SmileOS-UI/main/SmileOS_UI.lua"

local SmileOS
if USE_LOCAL_LIBRARY and type(isfile) == "function" and type(readfile) == "function" and isfile("SmileOS_UI.lua") then
	SmileOS = loadstring(readfile("SmileOS_UI.lua"))()
else
	SmileOS = loadstring(game:HttpGet(LIBRARY_URL))()
end

assert(type(SmileOS) == "table" and type(SmileOS.CreateWindow) == "function", "SmileOS_UI.lua (v2.1.0+) is required!")

local Services = {
	Players = game:GetService("Players"),
	RunService = game:GetService("RunService"),
	UserInputService = game:GetService("UserInputService"),
	TweenService = game:GetService("TweenService"),
	Workspace = game:GetService("Workspace"),
}

local LocalPlayer = Services.Players.LocalPlayer
local IS_TOUCH = Services.UserInputService.TouchEnabled and not Services.UserInputService.MouseEnabled

--------------------------------------------------------------------------------
-- EXECUTOR REFLECTION PROBE (STRICT OWNERSHIP)
--------------------------------------------------------------------------------
local function getEnv()
	local ok, e = pcall(function()
		return getgenv and getgenv()
	end)
	return (ok and type(e) == "table") and e or _G
end

local env = getEnv()
local Reflect = {
	SetHidden = (type(sethiddenproperty) == "function" and sethiddenproperty) or rawget(env, "sethiddenproperty") or rawget(env, "set_hidden_property"),
	GetHidden = (type(gethiddenproperty) == "function" and gethiddenproperty) or rawget(env, "gethiddenproperty") or rawget(env, "get_hidden_property"),
	SetSimRad = (type(setsimulationradius) == "function" and setsimulationradius) or rawget(env, "setsimulationradius") or rawget(env, "set_simulation_radius"),
	GetSimRad = (type(getsimulationradius) == "function" and getsimulationradius) or rawget(env, "getsimulationradius") or rawget(env, "get_simulation_radius"),
	IsNetOwner = (type(isnetworkowner) == "function" and isnetworkowner) or rawget(env, "isnetworkowner") or rawget(env, "is_network_owner"),
	MaxSimProp = "MaximumSimulationRadius",
	SimRadArgs = 2,
	OwnershipMode = "None",
}

if Reflect.SetHidden then
	local okMax = pcall(Reflect.SetHidden, LocalPlayer, "MaximumSimulationRadius", 10000)
	if not okMax then
		local okAlt = pcall(Reflect.SetHidden, LocalPlayer, "MaxSimulationRadius", 10000)
		if okAlt then
			Reflect.MaxSimProp = "MaxSimulationRadius"
		end
	end
end

if Reflect.SetSimRad then
	local okTwo = pcall(Reflect.SetSimRad, 10000, 10000)
	if not okTwo then
		local okOne = pcall(Reflect.SetSimRad, 10000)
		if okOne then
			Reflect.SimRadArgs = 1
		end
	end
end

do
	local probePart = Instance.new("Part")
	local canReadReceiveAge = pcall(function()
		return type(probePart.ReceiveAge) == "number"
	end)
	probePart:Destroy()

	if Reflect.IsNetOwner then
		Reflect.OwnershipMode = "Builtin"
	elseif canReadReceiveAge then
		Reflect.OwnershipMode = "ReceiveAge"
	end
end

local function isPartOwnedStrict(part: BasePart): boolean
	if Reflect.OwnershipMode == "Builtin" and Reflect.IsNetOwner then
		local ok, owned = pcall(Reflect.IsNetOwner, part)
		return ok and owned == true
	elseif Reflect.OwnershipMode == "ReceiveAge" then
		local ok, age = pcall(function()
			return part.ReceiveAge
		end)
		return ok and type(age) == "number" and age == 0
	end
	return false
end

local function hasOwnership(obj: Instance, strict: boolean): boolean
	if not strict then
		if Reflect.OwnershipMode == "None" then
			return true
		end
		if obj:IsA("BasePart") then
			return isPartOwnedStrict(obj)
		elseif obj:IsA("Model") then
			local root = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)
			return root ~= nil and isPartOwnedStrict(root)
		end
		return false
	end

	if Reflect.OwnershipMode == "None" then
		return false
	end

	if obj:IsA("BasePart") then
		return isPartOwnedStrict(obj)
	elseif obj:IsA("Model") then
		local foundPart = false
		for _, desc in ipairs(obj:GetDescendants()) do
			if desc:IsA("BasePart") then
				foundPart = true
				if not isPartOwnedStrict(desc) then
					return false
				end
			end
		end
		return foundPart
	end

	return false
end

--------------------------------------------------------------------------------
-- MECH ASSEMBLY & BODY-ANIMATION FOLLOW CONFIG
--------------------------------------------------------------------------------
local Config = {
	PickupRadius = 80,
	TravelTime = 1.1,
	StaggerDelay = 0.2,
	Staggered = true,
	RequireOwnership = true,
	StrictOwnership = true,
	FollowAnimation = true,
	FollowBodyAnim = true, -- true = follow player's R15/R6 body limbs, false = follow MechCore offsets
	FollowLerpAlpha = 0.55,
	CoreName = "MechCore",
	FolderName = "LooseParts",
}

local AssemblyOrder = {
	{ name = "Torso",    offset = CFrame.new(0, 2, 0),    r15 = { "UpperTorso", "HumanoidRootPart" }, r6 = { "Torso", "HumanoidRootPart" } },
	{ name = "LeftLeg",  offset = CFrame.new(-1.5, -2.5, 0), r15 = { "LeftUpperLeg", "LeftLowerLeg" }, r6 = { "Left Leg" } },
	{ name = "RightLeg", offset = CFrame.new(1.5, -2.5, 0),  r15 = { "RightUpperLeg", "RightLowerLeg" }, r6 = { "Right Leg" } },
	{ name = "LeftArm",  offset = CFrame.new(-3.5, 2.5, 0),  r15 = { "LeftUpperArm", "LeftLowerArm" }, r6 = { "Left Arm" } },
	{ name = "RightArm", offset = CFrame.new(3.5, 2.5, 0),   r15 = { "RightUpperArm", "RightLowerArm" }, r6 = { "Right Arm" } },
	{ name = "Head",     offset = CFrame.new(0, 5.2, 0),    r15 = { "Head" }, r6 = { "Head" } },
}

local SlotLookup: { [string]: any } = {}
for _, entry in ipairs(AssemblyOrder) do
	SlotLookup[entry.name] = entry
end

local function resolveBodyLimb(entry): BasePart?
	local char = LocalPlayer.Character
	if not char then
		return nil
	end

	local candidates = entry.r15
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.RigType == Enum.HumanoidRigType.R6 then
		candidates = entry.r6
	end

	for _, limbName in ipairs(candidates) do
		local limb = char:FindFirstChild(limbName)
		if limb and limb:IsA("BasePart") then
			return limb
		end
	end

	return char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function getSlotTargetCFrame(entry, mechRoot: BasePart?): CFrame?
	if Config.FollowBodyAnim then
		local limb = resolveBodyLimb(entry)
		if limb then
			return limb.CFrame
		end
	end
	if mechRoot then
		return mechRoot.CFrame * entry.offset
	end
	return nil
end

local function getPrimaryPart(obj: Instance): BasePart?
	if obj:IsA("BasePart") then
		return obj
	elseif obj:IsA("Model") then
		return obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function setState(obj: Instance, anchored: boolean, canCollide: boolean)
	if obj:IsA("BasePart") then
		obj.Anchored = anchored
		obj.CanCollide = canCollide
	elseif obj:IsA("Model") then
		for _, desc in ipairs(obj:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.Anchored = anchored
				desc.CanCollide = canCollide
			end
		end
	end
end

local function applyCFrame(obj: Instance, cf: CFrame)
	if obj:IsA("BasePart") then
		obj.CFrame = cf
	elseif obj:IsA("Model") then
		local root = getPrimaryPart(obj)
		if root then
			obj.PrimaryPart = root
		end
		obj:PivotTo(cf)
	end
end

local function getObjectCFrame(obj: Instance): CFrame?
	if obj:IsA("BasePart") then
		return obj.CFrame
	elseif obj:IsA("Model") then
		local root = getPrimaryPart(obj)
		return root and root.CFrame or obj:GetPivot()
	end
	return nil
end

local MountedParts: { { obj: Instance, entry: any } } = {}

local function clearMountedParts()
	table.clear(MountedParts)
end

local function tweenToLiveTarget(obj: Instance, entry, mechRoot: BasePart?, duration: number)
	local startCF = getObjectCFrame(obj)
	if not startCF then
		return
	end

	local elapsed = 0
	local finished = false
	local conn
	conn = Services.RunService.RenderStepped:Connect(function(dt: number)
		if finished or not obj.Parent then
			if conn then
				conn:Disconnect()
			end
			return
		end

		local targetCF = getSlotTargetCFrame(entry, mechRoot)
		if not targetCF then
			return
		end

		elapsed = math.min(elapsed + dt, duration)
		local alpha = elapsed / duration
		local eased = 1 - (1 - alpha) * (1 - alpha)
		applyCFrame(obj, startCF:Lerp(targetCF, eased))

		if elapsed >= duration then
			finished = true
			applyCFrame(obj, targetCF)
			conn:Disconnect()
		end
	end)

	while not finished and obj.Parent do
		Services.RunService.RenderStepped:Wait()
	end
	if conn then
		conn:Disconnect()
	end
end

-- Follow animated body limbs (or MechCore fallback) every frame
Services.RunService.RenderStepped:Connect(function(dt: number)
	if not Config.FollowAnimation or #MountedParts == 0 then
		return
	end

	local mechRoot = Services.Workspace:FindFirstChild(Config.CoreName)
	local corePart = (mechRoot and mechRoot:IsA("BasePart")) and mechRoot or nil

	local baseAlpha = math.clamp(Config.FollowLerpAlpha, 0, 1)
	local frameAlpha = if baseAlpha >= 1 then 1 else math.clamp(1 - (1 - baseAlpha) ^ (dt * 60), 0, 1)

	for i = #MountedParts, 1, -1 do
		local item = MountedParts[i]
		local obj = item.obj
		if not obj.Parent then
			table.remove(MountedParts, i)
		else
			local targetCF = getSlotTargetCFrame(item.entry, corePart)
			local currentCF = getObjectCFrame(obj)
			if targetCF and currentCF then
				local nextCF = if frameAlpha >= 1 then targetCF else currentCF:Lerp(targetCF, frameAlpha)
				applyCFrame(obj, nextCF)
			end
		end
	end
end)

local isAssembling = false
local window

local function reportStatus(msg: string, statusLabel)
	if statusLabel then
		statusLabel:Set("Ownership: " .. Reflect.OwnershipMode .. " | " .. msg)
	end
	if window and type(window.SetStatus) == "function" then
		window:SetStatus(string.upper(msg))
	end
end

local function assembleMech(statusLabel)
	if isAssembling then
		return
	end

	local mechRoot = Services.Workspace:FindFirstChild(Config.CoreName)
	local corePart = (mechRoot and mechRoot:IsA("BasePart")) and mechRoot or nil
	local anchorPart = corePart or (LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?)
	local folder = Services.Workspace:FindFirstChild(Config.FolderName)

	if not anchorPart or not folder then
		reportStatus("Missing anchor (MechCore/Character) or LooseParts.", statusLabel)
		return
	end

	if Config.RequireOwnership and Config.StrictOwnership and Reflect.OwnershipMode == "None" then
		reportStatus("Strict ownership failed: no ownership API.", statusLabel)
		if window then
			window:Notify("Ownership", "Strict mode blocked assembly (no probe).", 3)
		end
		return
	end

	clearMountedParts()

	local claimed: { [string]: Instance } = {}
	for _, obj in ipairs(folder:GetChildren()) do
		local root = getPrimaryPart(obj)
		if root and SlotLookup[obj.Name] and not claimed[obj.Name] then
			local dist = (root.Position - anchorPart.Position).Magnitude
			local ownerOk = (not Config.RequireOwnership) or hasOwnership(obj, Config.StrictOwnership)
			if dist <= Config.PickupRadius and ownerOk then
				claimed[obj.Name] = obj
			end
		end
	end

	local total = 0
	for _, entry in ipairs(AssemblyOrder) do
		if claimed[entry.name] then
			total += 1
		end
	end

	if total == 0 then
		reportStatus("No owned parts in range (strict mode).", statusLabel)
		return
	end

	isAssembling = true
	reportStatus(("Assembling %d parts..."):format(total), statusLabel)

	local done = Instance.new("BindableEvent")
	local finished = 0
	local idx = 0

	for _, entry in ipairs(AssemblyOrder) do
		local obj = claimed[entry.name]
		if obj then
			idx += 1
			local delayTime = if Config.Staggered then (idx - 1) * Config.StaggerDelay else 0

			task.delay(delayTime, function()
				if Config.RequireOwnership and not hasOwnership(obj, Config.StrictOwnership) then
					finished += 1
					if finished >= total then
						done:Fire()
					end
					return
				end

				setState(obj, true, false)
				tweenToLiveTarget(obj, entry, corePart, Config.TravelTime)

				table.insert(MountedParts, {
					obj = obj,
					entry = entry,
				})

				finished += 1
				if finished >= total then
					done:Fire()
				end
			end)
		end
	end

	done.Event:Wait()
	done:Destroy()
	isAssembling = false

	reportStatus(Config.FollowBodyAnim and "Following body anim." or "Following MechCore.", statusLabel)
end

--------------------------------------------------------------------------------
-- SMILEOS UI
--------------------------------------------------------------------------------
window = SmileOS:CreateWindow({
	Title = "Mech Assembler",
	Subtitle = "VGUI // RIG",
	Icon = "core",
	Size = IS_TOUCH and Vector2.new(430, 360) or Vector2.new(540, 410),
})

local tab = window:CreateTab({ Name = "Assembly", Icon = "core" })
tab:AddSection("Controls")

local statusHandle = tab:AddLabel({
	Text = "Ownership: " .. Reflect.OwnershipMode .. " | Idle",
	Console = true,
	Height = 36,
})

tab:AddButton({
	Name = "Assemble Mech",
	Primary = true,
	Callback = function()
		task.spawn(function()
			assembleMech(statusHandle)
		end)
	end,
})

tab:AddToggle({
	Name = "Follow Body Anim",
	Default = Config.FollowBodyAnim,
	Flag = "FollowBodyAnim",
	Callback = function(val: boolean)
		Config.FollowBodyAnim = val
	end,
})

tab:AddToggle({
	Name = "Follow Animation",
	Default = Config.FollowAnimation,
	Flag = "FollowAnimation",
	Callback = function(val: boolean)
		Config.FollowAnimation = val
	end,
})

tab:AddToggle({
	Name = "Strict Ownership",
	Default = Config.StrictOwnership,
	Flag = "StrictOwnership",
	Callback = function(val: boolean)
		Config.StrictOwnership = val
	end,
})

tab:AddSlider({
	Name = "Follow Smoothing",
	Min = 0.05,
	Max = 1.0,
	Decimals = 2,
	Default = Config.FollowLerpAlpha,
	Flag = "FollowLerpAlpha",
	Callback = function(val: number)
		Config.FollowLerpAlpha = val
	end,
})local USE_LOCAL_LIBRARY = false
local LIBRARY_URL = "https://raw.githubusercontent.com/thatonexploiter/SmileOS-UI/main/SmileOS_UI.lua"

local SmileOS
if USE_LOCAL_LIBRARY and type(isfile) == "function" and type(readfile) == "function" and isfile("SmileOS_UI.lua") then
	SmileOS = loadstring(readfile("SmileOS_UI.lua"))()
else
	SmileOS = loadstring(game:HttpGet(LIBRARY_URL))()
end

assert(type(SmileOS) == "table" and type(SmileOS.CreateWindow) == "function", "SmileOS_UI.lua (v2.1.0+) is required!")

local Services = {
	Players = game:GetService("Players"),
	RunService = game:GetService("RunService"),
	UserInputService = game:GetService("UserInputService"),
	TweenService = game:GetService("TweenService"),
	Workspace = game:GetService("Workspace"),
}

local LocalPlayer = Services.Players.LocalPlayer
local IS_TOUCH = Services.UserInputService.TouchEnabled and not Services.UserInputService.MouseEnabled

--------------------------------------------------------------------------------
-- EXECUTOR REFLECTION PROBE (STRICT OWNERSHIP)
--------------------------------------------------------------------------------
local function getEnv()
	local ok, e = pcall(function()
		return getgenv and getgenv()
	end)
	return (ok and type(e) == "table") and e or _G
end

local env = getEnv()
local Reflect = {
	SetHidden = (type(sethiddenproperty) == "function" and sethiddenproperty) or rawget(env, "sethiddenproperty") or rawget(env, "set_hidden_property"),
	GetHidden = (type(gethiddenproperty) == "function" and gethiddenproperty) or rawget(env, "gethiddenproperty") or rawget(env, "get_hidden_property"),
	SetSimRad = (type(setsimulationradius) == "function" and setsimulationradius) or rawget(env, "setsimulationradius") or rawget(env, "set_simulation_radius"),
	GetSimRad = (type(getsimulationradius) == "function" and getsimulationradius) or rawget(env, "getsimulationradius") or rawget(env, "get_simulation_radius"),
	IsNetOwner = (type(isnetworkowner) == "function" and isnetworkowner) or rawget(env, "isnetworkowner") or rawget(env, "is_network_owner"),
	MaxSimProp = "MaximumSimulationRadius",
	SimRadArgs = 2,
	OwnershipMode = "None",
}

if Reflect.SetHidden then
	local okMax = pcall(Reflect.SetHidden, LocalPlayer, "MaximumSimulationRadius", 10000)
	if not okMax then
		local okAlt = pcall(Reflect.SetHidden, LocalPlayer, "MaxSimulationRadius", 10000)
		if okAlt then
			Reflect.MaxSimProp = "MaxSimulationRadius"
		end
	end
end

if Reflect.SetSimRad then
	local okTwo = pcall(Reflect.SetSimRad, 10000, 10000)
	if not okTwo then
		local okOne = pcall(Reflect.SetSimRad, 10000)
		if okOne then
			Reflect.SimRadArgs = 1
		end
	end
end

do
	local probePart = Instance.new("Part")
	local canReadReceiveAge = pcall(function()
		return type(probePart.ReceiveAge) == "number"
	end)
	probePart:Destroy()

	if Reflect.IsNetOwner then
		Reflect.OwnershipMode = "Builtin"
	elseif canReadReceiveAge then
		Reflect.OwnershipMode = "ReceiveAge"
	end
end

local function isPartOwnedStrict(part: BasePart): boolean
	if Reflect.OwnershipMode == "Builtin" and Reflect.IsNetOwner then
		local ok, owned = pcall(Reflect.IsNetOwner, part)
		return ok and owned == true
	elseif Reflect.OwnershipMode == "ReceiveAge" then
		local ok, age = pcall(function()
			return part.ReceiveAge
		end)
		return ok and type(age) == "number" and age == 0
	end
	return false
end

local function hasOwnership(obj: Instance, strict: boolean): boolean
	if not strict then
		if Reflect.OwnershipMode == "None" then
			return true
		end
		if obj:IsA("BasePart") then
			return isPartOwnedStrict(obj)
		elseif obj:IsA("Model") then
			local root = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)
			return root ~= nil and isPartOwnedStrict(root)
		end
		return false
	end

	if Reflect.OwnershipMode == "None" then
		return false
	end

	if obj:IsA("BasePart") then
		return isPartOwnedStrict(obj)
	elseif obj:IsA("Model") then
		local foundPart = false
		for _, desc in ipairs(obj:GetDescendants()) do
			if desc:IsA("BasePart") then
				foundPart = true
				if not isPartOwnedStrict(desc) then
					return false
				end
			end
		end
		return foundPart
	end

	return false
end

--------------------------------------------------------------------------------
-- MECH ASSEMBLY & BODY-ANIMATION FOLLOW CONFIG
--------------------------------------------------------------------------------
local Config = {
	PickupRadius = 80,
	TravelTime = 1.1,
	StaggerDelay = 0.2,
	Staggered = true,
	RequireOwnership = true,
	StrictOwnership = true,
	FollowAnimation = true,
	FollowBodyAnim = true, -- true = follow player's R15/R6 body limbs, false = follow MechCore offsets
	FollowLerpAlpha = 0.55,
	CoreName = "MechCore",
	FolderName = "LooseParts",
}

local AssemblyOrder = {
	{ name = "Torso",    offset = CFrame.new(0, 2, 0),    r15 = { "UpperTorso", "HumanoidRootPart" }, r6 = { "Torso", "HumanoidRootPart" } },
	{ name = "LeftLeg",  offset = CFrame.new(-1.5, -2.5, 0), r15 = { "LeftUpperLeg", "LeftLowerLeg" }, r6 = { "Left Leg" } },
	{ name = "RightLeg", offset = CFrame.new(1.5, -2.5, 0),  r15 = { "RightUpperLeg", "RightLowerLeg" }, r6 = { "Right Leg" } },
	{ name = "LeftArm",  offset = CFrame.new(-3.5, 2.5, 0),  r15 = { "LeftUpperArm", "LeftLowerArm" }, r6 = { "Left Arm" } },
	{ name = "RightArm", offset = CFrame.new(3.5, 2.5, 0),   r15 = { "RightUpperArm", "RightLowerArm" }, r6 = { "Right Arm" } },
	{ name = "Head",     offset = CFrame.new(0, 5.2, 0),    r15 = { "Head" }, r6 = { "Head" } },
}

local SlotLookup: { [string]: any } = {}
for _, entry in ipairs(AssemblyOrder) do
	SlotLookup[entry.name] = entry
end

local function resolveBodyLimb(entry): BasePart?
	local char = LocalPlayer.Character
	if not char then
		return nil
	end

	local candidates = entry.r15
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	if humanoid and humanoid.RigType == Enum.HumanoidRigType.R6 then
		candidates = entry.r6
	end

	for _, limbName in ipairs(candidates) do
		local limb = char:FindFirstChild(limbName)
		if limb and limb:IsA("BasePart") then
			return limb
		end
	end

	return char:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function getSlotTargetCFrame(entry, mechRoot: BasePart?): CFrame?
	if Config.FollowBodyAnim then
		local limb = resolveBodyLimb(entry)
		if limb then
			return limb.CFrame
		end
	end
	if mechRoot then
		return mechRoot.CFrame * entry.offset
	end
	return nil
end

local function getPrimaryPart(obj: Instance): BasePart?
	if obj:IsA("BasePart") then
		return obj
	elseif obj:IsA("Model") then
		return obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function setState(obj: Instance, anchored: boolean, canCollide: boolean)
	if obj:IsA("BasePart") then
		obj.Anchored = anchored
		obj.CanCollide = canCollide
	elseif obj:IsA("Model") then
		for _, desc in ipairs(obj:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.Anchored = anchored
				desc.CanCollide = canCollide
			end
		end
	end
end

local function applyCFrame(obj: Instance, cf: CFrame)
	if obj:IsA("BasePart") then
		obj.CFrame = cf
	elseif obj:IsA("Model") then
		local root = getPrimaryPart(obj)
		if root then
			obj.PrimaryPart = root
		end
		obj:PivotTo(cf)
	end
end

local function getObjectCFrame(obj: Instance): CFrame?
	if obj:IsA("BasePart") then
		return obj.CFrame
	elseif obj:IsA("Model") then
		local root = getPrimaryPart(obj)
		return root and root.CFrame or obj:GetPivot()
	end
	return nil
end

local MountedParts: { { obj: Instance, entry: any } } = {}

local function clearMountedParts()
	table.clear(MountedParts)
end

local function tweenToLiveTarget(obj: Instance, entry, mechRoot: BasePart?, duration: number)
	local startCF = getObjectCFrame(obj)
	if not startCF then
		return
	end

	local elapsed = 0
	local finished = false
	local conn
	conn = Services.RunService.RenderStepped:Connect(function(dt: number)
		if finished or not obj.Parent then
			if conn then
				conn:Disconnect()
			end
			return
		end

		local targetCF = getSlotTargetCFrame(entry, mechRoot)
		if not targetCF then
			return
		end

		elapsed = math.min(elapsed + dt, duration)
		local alpha = elapsed / duration
		local eased = 1 - (1 - alpha) * (1 - alpha)
		applyCFrame(obj, startCF:Lerp(targetCF, eased))

		if elapsed >= duration then
			finished = true
			applyCFrame(obj, targetCF)
			conn:Disconnect()
		end
	end)

	while not finished and obj.Parent do
		Services.RunService.RenderStepped:Wait()
	end
	if conn then
		conn:Disconnect()
	end
end

-- Follow animated body limbs (or MechCore fallback) every frame
Services.RunService.RenderStepped:Connect(function(dt: number)
	if not Config.FollowAnimation or #MountedParts == 0 then
		return
	end

	local mechRoot = Services.Workspace:FindFirstChild(Config.CoreName)
	local corePart = (mechRoot and mechRoot:IsA("BasePart")) and mechRoot or nil

	local baseAlpha = math.clamp(Config.FollowLerpAlpha, 0, 1)
	local frameAlpha = if baseAlpha >= 1 then 1 else math.clamp(1 - (1 - baseAlpha) ^ (dt * 60), 0, 1)

	for i = #MountedParts, 1, -1 do
		local item = MountedParts[i]
		local obj = item.obj
		if not obj.Parent then
			table.remove(MountedParts, i)
		else
			local targetCF = getSlotTargetCFrame(item.entry, corePart)
			local currentCF = getObjectCFrame(obj)
			if targetCF and currentCF then
				local nextCF = if frameAlpha >= 1 then targetCF else currentCF:Lerp(targetCF, frameAlpha)
				applyCFrame(obj, nextCF)
			end
		end
	end
end)

local isAssembling = false
local window

local function reportStatus(msg: string, statusLabel)
	if statusLabel then
		statusLabel:Set("Ownership: " .. Reflect.OwnershipMode .. " | " .. msg)
	end
	if window and type(window.SetStatus) == "function" then
		window:SetStatus(string.upper(msg))
	end
end

local function assembleMech(statusLabel)
	if isAssembling then
		return
	end

	local mechRoot = Services.Workspace:FindFirstChild(Config.CoreName)
	local corePart = (mechRoot and mechRoot:IsA("BasePart")) and mechRoot or nil
	local anchorPart = corePart or (LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") :: BasePart?)
	local folder = Services.Workspace:FindFirstChild(Config.FolderName)

	if not anchorPart or not folder then
		reportStatus("Missing anchor (MechCore/Character) or LooseParts.", statusLabel)
		return
	end

	if Config.RequireOwnership and Config.StrictOwnership and Reflect.OwnershipMode == "None" then
		reportStatus("Strict ownership failed: no ownership API.", statusLabel)
		if window then
			window:Notify("Ownership", "Strict mode blocked assembly (no probe).", 3)
		end
		return
	end

	clearMountedParts()

	local claimed: { [string]: Instance } = {}
	for _, obj in ipairs(folder:GetChildren()) do
		local root = getPrimaryPart(obj)
		if root and SlotLookup[obj.Name] and not claimed[obj.Name] then
			local dist = (root.Position - anchorPart.Position).Magnitude
			local ownerOk = (not Config.RequireOwnership) or hasOwnership(obj, Config.StrictOwnership)
			if dist <= Config.PickupRadius and ownerOk then
				claimed[obj.Name] = obj
			end
		end
	end

	local total = 0
	for _, entry in ipairs(AssemblyOrder) do
		if claimed[entry.name] then
			total += 1
		end
	end

	if total == 0 then
		reportStatus("No owned parts in range (strict mode).", statusLabel)
		return
	end

	isAssembling = true
	reportStatus(("Assembling %d parts..."):format(total), statusLabel)

	local done = Instance.new("BindableEvent")
	local finished = 0
	local idx = 0

	for _, entry in ipairs(AssemblyOrder) do
		local obj = claimed[entry.name]
		if obj then
			idx += 1
			local delayTime = if Config.Staggered then (idx - 1) * Config.StaggerDelay else 0

			task.delay(delayTime, function()
				if Config.RequireOwnership and not hasOwnership(obj, Config.StrictOwnership) then
					finished += 1
					if finished >= total then
						done:Fire()
					end
					return
				end

				setState(obj, true, false)
				tweenToLiveTarget(obj, entry, corePart, Config.TravelTime)

				table.insert(MountedParts, {
					obj = obj,
					entry = entry,
				})

				finished += 1
				if finished >= total then
					done:Fire()
				end
			end)
		end
	end

	done.Event:Wait()
	done:Destroy()
	isAssembling = false

	reportStatus(Config.FollowBodyAnim and "Following body anim." or "Following MechCore.", statusLabel)
end

--------------------------------------------------------------------------------
-- SMILEOS UI
--------------------------------------------------------------------------------
window = SmileOS:CreateWindow({
	Title = "Mech Assembler",
	Subtitle = "VGUI // RIG",
	Icon = "core",
	Size = IS_TOUCH and Vector2.new(430, 360) or Vector2.new(540, 410),
})

local tab = window:CreateTab({ Name = "Assembly", Icon = "core" })
tab:AddSection("Controls")

local statusHandle = tab:AddLabel({
	Text = "Ownership: " .. Reflect.OwnershipMode .. " | Idle",
	Console = true,
	Height = 36,
})

tab:AddButton({
	Name = "Assemble Mech",
	Primary = true,
	Callback = function()
		task.spawn(function()
			assembleMech(statusHandle)
		end)
	end,
})

tab:AddToggle({
	Name = "Follow Body Anim",
	Default = Config.FollowBodyAnim,
	Flag = "FollowBodyAnim",
	Callback = function(val: boolean)
		Config.FollowBodyAnim = val
	end,
})

tab:AddToggle({
	Name = "Follow Animation",
	Default = Config.FollowAnimation,
	Flag = "FollowAnimation",
	Callback = function(val: boolean)
		Config.FollowAnimation = val
	end,
})

tab:AddToggle({
	Name = "Strict Ownership",
	Default = Config.StrictOwnership,
	Flag = "StrictOwnership",
	Callback = function(val: boolean)
		Config.StrictOwnership = val
	end,
})

tab:AddSlider({
	Name = "Follow Smoothing",
	Min = 0.05,
	Max = 1.0,
	Decimals = 2,
	Default = Config.FollowLerpAlpha,
	Flag = "FollowLerpAlpha",
	Callback = function(val: number)
		Config.FollowLerpAlpha = val
	end,
})
