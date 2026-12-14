local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")
local Stats = game:GetService("Stats")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local GuiService = game:GetService("GuiService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local oldGui = playerGui:FindFirstChild("SilenceWinterHub")
if oldGui then
	oldGui:Destroy()
end

-- =========================================================
-- 小袨啸袪袗袧袝袧袠袝 袠 袟袗袚袪校袟袣袗 袧袗小孝袪袨袝袣 (袛袥携 袗袙孝袨袟袗袩校小袣袗)
-- =========================================================
local CFG_FILE = "silence_winter_cfg.json"

local DEFAULT_CFG = {
	bossFarm = false,
	fastRep = false,
	antiAfk = true,
	autoReconnect = true,
	presetIndex = 1,
	repBatch = 10,
	placeId = game.PlaceId,
	jobId = game.JobId,
}

local function loadSavedConfig()
	if type(isfile) == "function" and type(readfile) == "function" and isfile(CFG_FILE) then
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(readfile(CFG_FILE))
		end)
		if ok and type(decoded) == "table" then
			for k, v in pairs(DEFAULT_CFG) do
				if decoded[k] == nil then
					decoded[k] = v
				end
			end
			return decoded
		end
	end
	return table.clone(DEFAULT_CFG)
end

local savedCfg = loadSavedConfig()

local function saveConfig(patch)
	if type(patch) == "table" then
		for k, v in pairs(patch) do
			savedCfg[k] = v
		end
	end
	savedCfg.placeId = game.PlaceId
	if game.JobId and game.JobId ~= "" then
		savedCfg.jobId = game.JobId
	end
	if type(writefile) == "function" then
		pcall(function()
			writefile(CFG_FILE, HttpService:JSONEncode(savedCfg))
		end)
	end
end

saveConfig()

-- =========================================================
-- 袣袨袧肖袠袚 袘袨小小袨袙 袠 小袨小孝袨携袧袠袝
-- =========================================================
local ALL_BOSSES = {
	T1 = {
		name = "Cookie Boss (T1)",
		short = "T1",
		markerName = "BossArena_T1_ArenaCentre",
		spawnMarkerName = "BossArena_T1_BossSpawn",
		chestFolderName = "BossArena_T1",
		chestModelName = "Chest_CookieCrate_T1",
		promptSpotName = "BossArena_T1_ChestSpot",
		nameHints = { "cookie" },
	},
	T2 = {
		name = "Frostfang Yeti (T2)",
		short = "T2",
		markerName = "BossArena_T2_ArenaCentre",
		spawnMarkerName = "BossArena_T2_BossSpawn",
		chestFolderName = "BossArena_T2",
		chestModelName = "Chest_FrostfangChest_T2",
		promptSpotName = "BossArena_T2_ChestSpot",
		nameHints = { "frostfang", "yeti" },
	},
	T3 = {
		name = "Peppermint (T3)",
		short = "T3",
		markerName = "BossArena_T3_ArenaCentre",
		spawnMarkerName = "BossArena_T3_BossSpawn",
		chestFolderName = "BossArena_T3",
		chestModelName = "Chest_PeppermintChest_T3",
		promptSpotName = "BossArena_T3_ChestSpot",
		nameHints = { "peppermint", "commander" },
	},
	T4 = {
		name = "Krampus (T4)",
		short = "Krampus",
		markerName = "BossArena_T4_ArenaCentre",
		spawnMarkerName = "BossArena_T4_BossSpawn",
		chestFolderName = "BossArena_T4",
		chestModelName = "Chest_KrampusStrongbox_T4",
		promptSpotName = "BossArena_T4_ChestSpot",
		fallbackChestPos = Vector3.new(-20760.0, 455.9, -16818.0),
		nameHints = { "krampus" },
	},
	T5 = {
		name = "North Star Titan (T5)",
		short = "Titan",
		markerName = "BossArena_T5_ArenaCentre",
		spawnMarkerName = "BossArena_T5_BossSpawn",
		chestFolderName = "BossArena_T5",
		chestModelName = "Chest_NorthStarVault_T5",
		promptSpotName = "BossArena_T5_ChestSpot",
		fallbackChestPos = Vector3.new(-20327.8, 538.5, -16569.5),
		nameHints = { "titan", "northstar", "north star" },
	},
}

local PRESETS = {
	{ label = "Krampus + Titan", list = { ALL_BOSSES.T4, ALL_BOSSES.T5 } },
	{ label = "Only Titan (T5)", list = { ALL_BOSSES.T5 } },
	{ label = "Only Krampus (T4)", list = { ALL_BOSSES.T4 } },
	{ label = "All 5 Bosses", list = { ALL_BOSSES.T1, ALL_BOSSES.T2, ALL_BOSSES.T3, ALL_BOSSES.T4, ALL_BOSSES.T5 } },
}

local initPreset = tonumber(savedCfg.presetIndex) or 1
if initPreset < 1 or initPreset > #PRESETS then
	initPreset = 1
end

local initBatch = math.clamp(tonumber(savedCfg.repBatch) or 10, 1, 30)

local state = {
	bossFarm = savedCfg.bossFarm == true,
	fastRep = savedCfg.fastRep == true,
	antiAfk = (savedCfg.antiAfk ~= false),
	autoReconnect = (savedCfg.autoReconnect ~= false),
	presetIndex = initPreset,
	cycleIndex = 1,
	bossesKilled = 0,
	chestsOpened = 0,
	repBatch = initBatch,
	attackOffset = 4,
	wasHittingBoss = false,
	startTime = os.clock(),
	statusText = savedCfg.bossFarm and "Entering Winter Zone..." or "Inactive",
}

local function syncConfigFromState()
	saveConfig({
		bossFarm = state.bossFarm,
		fastRep = state.fastRep,
		antiAfk = state.antiAfk,
		autoReconnect = state.autoReconnect,
		presetIndex = state.presetIndex,
		repBatch = state.repBatch,
	})
end

-- =========================================================
-- 袗袙孝袨袪袝袣袨袧袝袣孝 袩袪袠 袙蝎袥袝孝袝 / 袛袠小袣袨袧袧袝袣孝袝
-- =========================================================
local reconnectStarted = false

local function triggerAutoReconnect()
	if reconnectStarted or not state.autoReconnect then return end
	reconnectStarted = true
	state.statusText = "Reconnecting..."
	syncConfigFromState()

	task.spawn(function()
		local attempts = 0
		while task.wait(3) do
			attempts = attempts + 1
			local placeId = tonumber(savedCfg.placeId) or game.PlaceId
			local jobId = savedCfg.jobId

			local ok = false
			if attempts <= 3 and jobId and jobId ~= "" then
				ok = pcall(function()
					TeleportService:TeleportToPlaceInstance(placeId, jobId, player)
				end)
			end

			if not ok then
				pcall(function()
					TeleportService:Teleport(placeId, player)
				end)
			end
		end
	end)
end

GuiService.ErrorMessageChanged:Connect(function(msg)
	if msg and msg ~= "" then
		triggerAutoReconnect()
	end
end)

task.spawn(function()
	while task.wait(2) do
		if not state.autoReconnect or reconnectStarted then continue end
		local disconnected = false
		pcall(function()
			local core = game:GetService("CoreGui")
			local promptGui = core:FindFirstChild("RobloxPromptGui", true)
			local overlay = promptGui and promptGui:FindFirstChild("promptOverlay", true)
			if overlay and #overlay:GetChildren() > 0 then
				disconnected = true
			end
		end)
		if disconnected then
			triggerAutoReconnect()
			break
		end
	end
end)

-- =========================================================
-- 袦携袚袣袠袡 ANTI-AFK
-- =========================================================
local function doAntiAfk()
	if not state.antiAfk then return end
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new())
	end)
end

player.Idled:Connect(doAntiAfk)
task.spawn(function()
	while true do
		task.wait(180)
		doAntiAfk()
	end
end)

-- =========================================================
-- 袩袪袨袙袝袪袣袗 袠 袙啸袨袛 袙 袧袨袙袨袚袨袛袧挟挟 袥袨袣袗笑袠挟 (CHRISTMAS GYM)
-- =========================================================
local WINTER_COAST_REF = Vector3.new(-20050.0, 980.0, -20177.0)
local winterZoneReady = false
local lastWinterEnterTick = 0

local function getChristmasGym()
	return Workspace:FindFirstChild("ChristmasGym")
end

local function getWinterAnchorPos()
	local gym = getChristmasGym()
	if gym then
		local markers = gym:FindFirstChild("Markers")
		if markers then
			for _, m in ipairs(markers:GetChildren()) do
				local low = string.lower(m.Name)
				if string.find(low, "spawn") or string.find(low, "entrance") or string.find(low, "portal") or string.find(low, "lobby") or string.find(low, "centre") or string.find(low, "center") then
					if m:IsA("BasePart") then
						return m.Position + Vector3.new(0, 3, 0)
					elseif m:IsA("Attachment") then
						return m.WorldPosition + Vector3.new(0, 3, 0)
					end
				end
			end
		end
		local map = gym:FindFirstChild("Map")
		local anyPart = (map and map:FindFirstChildWhichIsA("BasePart", true)) or gym:FindFirstChildWhichIsA("BasePart", true)
		if anyPart then
			return anyPart.Position + Vector3.new(0, 5, 0)
		end
	end
	return WINTER_COAST_REF + Vector3.new(0, 5, 16)
end

local function isInChristmasWorld(root)
	if not root then return false end
	local gym = getChristmasGym()
	if not gym then return false end

	local map = gym:FindFirstChild("Map")
	local refPart = (map and map:FindFirstChildWhichIsA("BasePart", true)) or gym:FindFirstChildWhichIsA("BasePart", true)
	if refPart and (root.Position - refPart.Position).Magnitude <= 3500 then
		return true
	end
	return (root.Position - WINTER_COAST_REF).Magnitude <= 3500
end

local function ensureInChristmasWorld(root)
	if not root then return false end

	if not isInChristmasWorld(root) then
		winterZoneReady = false
		state.wasHittingBoss = false
		state.statusText = "TP -> Winter World..."
		local dest = getWinterAnchorPos()
		root.CFrame = CFrame.new(dest)
		task.wait(1.0)
		if isInChristmasWorld(root) then
			winterZoneReady = true
			lastWinterEnterTick = os.clock()
			return true
		end
		return false
	end

	if not winterZoneReady then
		state.statusText = "Loading Winter Buff..."
		if (os.clock() - lastWinterEnterTick) < 0.8 then
			task.wait(0.8)
		end
		winterZoneReady = true
		lastWinterEnterTick = os.clock()
	end

	return true
end

-- =========================================================
-- 袙小袩袨袦袨袚袗孝袝袥鞋袧蝎袝 肖校袧袣笑袠袠 袘袨小小袨袙 袠 小校袧袛校袣袨袙
-- =========================================================
local function getCurrentList()
	return PRESETS[state.presetIndex].list
end

local function getCurrentBoss()
	local list = getCurrentList()
	if state.cycleIndex > #list then state.cycleIndex = 1 end
	return list[state.cycleIndex]
end

local function getMyParts()
	local char = player.Character
	if not char then return nil, nil, nil end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or hum.Health <= 0 then
		return nil, nil, nil
	end
	return char, hum, root
end

local function getPunchTool()
	local char = player.Character
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not char then return nil end

	local equipped = char:FindFirstChildOfClass("Tool")
	if equipped and string.find(string.lower(equipped.Name), "punch") then
		return equipped
	end

	if backpack then
		for _, item in ipairs(backpack:GetChildren()) do
			if item:IsA("Tool") and string.find(string.lower(item.Name), "punch") then
				item.Parent = char
				return item
			end
		end
	end

	return equipped
end

local function getMarker(cfg)
	local gym = getChristmasGym()
	local markers = gym and gym:FindFirstChild("Markers")
	if not markers then return nil end
	return markers:FindFirstChild(cfg.markerName) or markers:FindFirstChild(cfg.spawnMarkerName)
end

local function readBossHp(model, part)
	if model then
		local hum = model:FindFirstChildOfClass("Humanoid")
		if hum then
			return hum.Health, true
		end
		for _, d in ipairs(model:GetDescendants()) do
			if (d:IsA("NumberValue") or d:IsA("IntValue")) then
				local n = string.lower(d.Name)
				if n == "health" or n == "hp" or string.find(n, "health") then
					return d.Value, true
				end
			end
		end
		for k, v in pairs(model:GetAttributes()) do
			local kl = string.lower(tostring(k))
			if type(v) == "number" and (kl == "health" or kl == "hp" or string.find(kl, "health")) then
				return v, true
			end
		end
	end
	if part then
		for k, v in pairs(part:GetAttributes()) do
			local kl = string.lower(tostring(k))
			if type(v) == "number" and (kl == "health" or kl == "hp" or string.find(kl, "health")) then
				return v, true
			end
		end
	end
	return nil, false
end

local function findAliveBossHitbox(cfg)
	local marker = getMarker(cfg)

	for _, obj in ipairs(Workspace:GetDescendants()) do
		if obj:IsA("BasePart") and obj.Name == "BossDamageHitbox" and obj.Parent then
			local model = obj:FindFirstAncestorOfClass("Model")
			local hp, hasHp = readBossHp(model, obj)
			if hasHp and hp <= 0 then
				continue
			end

			local mName = model and string.lower(model.Name) or ""
			local pName = string.lower(obj.Parent.Name)

			local match = false
			for _, h in ipairs(cfg.nameHints) do
				if string.find(mName, h) or string.find(pName, h) then
					match = true
					break
				end
			end

			if not match and marker and (obj.Position - marker.Position).Magnitude <= 145 then
				match = true
			end

			if match then
				return obj
			end
		end
	end

	return nil
end

local function getChestSpotAndPrompt(cfg)
	local gym = getChristmasGym()
	local spotPos = cfg.fallbackChestPos or Vector3.zero
	local lookTarget = cfg.fallbackChestPos or Vector3.zero
	local prompt = nil

	if gym then
		local landmarks = gym:FindFirstChild("Map") and gym.Map:FindFirstChild("Landmarks")
		local arenaFolder = landmarks and landmarks:FindFirstChild(cfg.chestFolderName)
		local chestModel = arenaFolder and arenaFolder:FindFirstChild(cfg.chestModelName)
		if chestModel then
			local part = chestModel.PrimaryPart or chestModel:FindFirstChildWhichIsA("BasePart", true)
			if part then
				lookTarget = part.Position
				spotPos = part.Position + Vector3.new(0, 2.2, 3.2)
			end
		end

		local markers = gym:FindFirstChild("Markers")
		local spot = markers and markers:FindFirstChild(cfg.promptSpotName)
		if spot then
			local attach = spot:FindFirstChild("christmasBossChestPromptAttachment")
			prompt = (attach and attach:FindFirstChild("christmasBossChestPrompt"))
				or spot:FindFirstChildWhichIsA("ProximityPrompt", true)
			if attach and attach:IsA("Attachment") then
				spotPos = attach.WorldPosition
			elseif spot:IsA("BasePart") then
				spotPos = spot.Position
			end
		end
	end

	return spotPos, lookTarget, prompt
end

local function fireChestPrompt(prompt)
	if not prompt or not prompt.Parent then return false end
	local wasEnabled = prompt.Enabled

	pcall(function()
		prompt.RequiresLineOfSight = false
		if prompt.MaxActivationDistance < 30 then
			prompt.MaxActivationDistance = 30
		end
	end)

	for _ = 1, 2 do
		if type(fireproximityprompt) == "function" then
			pcall(fireproximityprompt, prompt)
		end
		pcall(function()
			prompt:InputHoldBegin()
			prompt:InputHoldEnd()
		end)
		task.wait(0.03)
	end

	return wasEnabled and (not prompt.Parent or prompt.Enabled == false)
end

local function formatRuntime(sec)
	sec = math.max(0, math.floor(sec))
	local h = math.floor(sec / 3600)
	local m = math.floor((sec % 3600) / 60)
	local s = sec % 60
	return string.format("%dh %dm %ds", h, m, s)
end

local function getPingMs()
	local ping = 0
	pcall(function()
		ping = Stats.Network.ServerStatsItem["Data Ping"]:GetValue()
	end)
	return math.floor(ping + 0.5)
end

-- =========================================================
-- GUI 袙 小孝袠袥袝 SILENCE
-- =========================================================
local gui = Instance.new("ScreenGui")
gui.Name = "SilenceWinterHub"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

local win = Instance.new("Frame")
win.Size = UDim2.fromOffset(312, 276)
win.Position = UDim2.new(0.5, -156, 0.14, 0)
win.BackgroundColor3 = Color3.fromRGB(16, 16, 18)
win.BorderSizePixel = 0
win.Active = true
win.Draggable = true
win.Parent = gui
Instance.new("UICorner", win).CornerRadius = UDim.new(0, 6)

local winStroke = Instance.new("UIStroke")
winStroke.Color = Color3.fromRGB(48, 48, 54)
winStroke.Thickness = 1
winStroke.Parent = win

local topBar = Instance.new("Frame")
topBar.Size = UDim2.new(1, 0, 0, 30)
topBar.BackgroundColor3 = Color3.fromRGB(22, 22, 25)
topBar.BorderSizePixel = 0
topBar.Parent = win
Instance.new("UICorner", topBar).CornerRadius = UDim.new(0, 6)

local badgeS = Instance.new("TextLabel")
badgeS.Size = UDim2.fromOffset(18, 18)
badgeS.Position = UDim2.new(0, 8, 0.5, -9)
badgeS.BackgroundColor3 = Color3.fromRGB(190, 38, 38)
badgeS.Text = "S"
badgeS.TextColor3 = Color3.new(1, 1, 1)
badgeS.Font = Enum.Font.GothamBlack
badgeS.TextSize = 12
badgeS.Parent = topBar
Instance.new("UICorner", badgeS).CornerRadius = UDim.new(0, 4)

local titleLbl = Instance.new("TextLabel")
titleLbl.Size = UDim2.new(1, -68, 1, 0)
titleLbl.Position = UDim2.fromOffset(32, 0)
titleLbl.BackgroundTransparency = 1
titleLbl.Text = "Silence  |  Winter Bosses"
titleLbl.TextColor3 = Color3.fromRGB(235, 235, 240)
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.Font = Enum.Font.GothamBold
titleLbl.TextSize = 12
titleLbl.Parent = topBar

local minBtn = Instance.new("TextButton")
minBtn.Size = UDim2.fromOffset(22, 20)
minBtn.Position = UDim2.new(1, -52, 0.5, -10)
minBtn.BackgroundColor3 = Color3.fromRGB(34, 34, 38)
minBtn.Text = "-"
minBtn.TextColor3 = Color3.fromRGB(210, 210, 215)
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 13
minBtn.Parent = topBar
Instance.new("UICorner", minBtn).CornerRadius = UDim.new(0, 4)

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.fromOffset(22, 20)
closeBtn.Position = UDim2.new(1, -26, 0.5, -10)
closeBtn.BackgroundColor3 = Color3.fromRGB(34, 34, 38)
closeBtn.Text = "x"
closeBtn.TextColor3 = Color3.fromRGB(220, 90, 90)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 12
closeBtn.Parent = topBar
Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 4)

local tabsBar = Instance.new("Frame")
tabsBar.Size = UDim2.new(1, -16, 0, 24)
tabsBar.Position = UDim2.fromOffset(8, 35)
tabsBar.BackgroundColor3 = Color3.fromRGB(22, 22, 25)
tabsBar.BorderSizePixel = 0
tabsBar.Parent = win
Instance.new("UICorner", tabsBar).CornerRadius = UDim.new(0, 5)

local function makeTabBtn(text, xScale, widthScale)
	local b = Instance.new("TextButton")
	b.Size = UDim2.new(widthScale, -4, 1, -4)
	b.Position = UDim2.new(xScale, 2, 0, 2)
	b.BackgroundColor3 = Color3.fromRGB(38, 38, 44)
	b.Text = text
	b.TextColor3 = Color3.fromRGB(225, 225, 230)
	b.Font = Enum.Font.GothamBold
	b.TextSize = 11
	b.Parent = tabsBar
	Instance.new("UICorner", b).CornerRadius = UDim.new(0, 4)
	return b
end

local tabBoss = makeTabBtn("Bosses", 0, 0.25)
local tabRep = makeTabBtn("Fast Rep", 0.25, 0.25)
local tabStats = makeTabBtn("Stats", 0.50, 0.25)
local tabTop250 = makeTabBtn("Top 250", 0.75, 0.25)

local infoBox = Instance.new("Frame")
infoBox.Size = UDim2.new(1, -16, 0, 62)
infoBox.Position = UDim2.fromOffset(8, 64)
infoBox.BackgroundColor3 = Color3.fromRGB(20, 20, 23)
infoBox.BorderSizePixel = 0
infoBox.Parent = win
Instance.new("UICorner", infoBox).CornerRadius = UDim.new(0, 5)

local statusLine = Instance.new("TextLabel")
statusLine.Size = UDim2.new(1, -12, 0, 18)
statusLine.Position = UDim2.fromOffset(6, 4)
statusLine.BackgroundTransparency = 1
statusLine.Text = "Status: Inactive | Ping: 0 ms"
statusLine.TextColor3 = Color3.fromRGB(165, 115, 235)
statusLine.TextXAlignment = Enum.TextXAlignment.Left
statusLine.Font = Enum.Font.GothamBold
statusLine.TextSize = 11
statusLine.Parent = infoBox

local runtimeLine = Instance.new("TextLabel")
runtimeLine.Size = UDim2.new(1, -12, 0, 18)
runtimeLine.Position = UDim2.fromOffset(6, 22)
runtimeLine.BackgroundTransparency = 1
runtimeLine.Text = "Runtime: 0h 0m 0s | Anti-AFK: ON"
runtimeLine.TextColor3 = Color3.fromRGB(205, 205, 212)
runtimeLine.TextXAlignment = Enum.TextXAlignment.Left
runtimeLine.Font = Enum.Font.Gotham
runtimeLine.TextSize = 11
runtimeLine.Parent = infoBox

local countersLine = Instance.new("TextLabel")
countersLine.Size = UDim2.new(1, -12, 0, 18)
countersLine.Position = UDim2.fromOffset(6, 40)
countersLine.BackgroundTransparency = 1
countersLine.Text = "Bosses Killed: 0  |  Chests Opened: 0"
countersLine.TextColor3 = Color3.fromRGB(240, 205, 105)
countersLine.TextXAlignment = Enum.TextXAlignment.Left
countersLine.Font = Enum.Font.GothamBold
countersLine.TextSize = 11
countersLine.Parent = infoBox

local function makeCheckRow(parent, y, labelStr, initVal, onToggle)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 26)
	row.Position = UDim2.fromOffset(0, y)
	row.BackgroundColor3 = Color3.fromRGB(22, 22, 26)
	row.BorderSizePixel = 0
	row.Parent = parent
	Instance.new("UICorner", row).CornerRadius = UDim.new(0, 5)

	local box = Instance.new("TextButton")
	box.Size = UDim2.fromOffset(16, 16)
	box.Position = UDim2.new(0, 8, 0.5, -8)
	box.BackgroundColor3 = initVal and Color3.fromRGB(185, 42, 42) or Color3.fromRGB(36, 36, 42)
	box.Text = initVal and "鉁�" or ""
	box.TextColor3 = Color3.new(1, 1, 1)
	box.Font = Enum.Font.GothamBold
	box.TextSize = 11
	box.Parent = row
	Instance.new("UICorner", box).CornerRadius = UDim.new(0, 4)

	local txt = Instance.new("TextLabel")
	txt.Size = UDim2.new(1, -34, 1, 0)
	txt.Position = UDim2.fromOffset(30, 0)
	txt.BackgroundTransparency = 1
	txt.Text = labelStr
	txt.TextColor3 = Color3.fromRGB(228, 228, 234)
	txt.TextXAlignment = Enum.TextXAlignment.Left
	txt.Font = Enum.Font.GothamBold
	txt.TextSize = 11
	txt.Parent = row

	local active = initVal
	local function apply()
		box.BackgroundColor3 = active and Color3.fromRGB(185, 42, 42) or Color3.fromRGB(36, 36, 42)
		box.Text = active and "鉁�" or ""
	end

	box.MouseButton1Click:Connect(function()
		active = not active
		apply()
		onToggle(active)
	end)

	return row
end

local function makeSliderRow(parent, y, titleStr, minV, maxV, defV, onChange)
	local row = Instance.new("Frame")
	row.Size = UDim2.new(1, 0, 0, 42)
	row.Position = UDim2.fromOffset(0, y)
	row.BackgroundColor3 = Color3.fromRGB(22, 22, 26)
	row.BorderSizePixel = 0
	row.Parent = parent
	Instance.new("UICorner", row).CornerRadius = UDim.new(0, 5)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -16, 0, 16)
	lbl.Position = UDim2.fromOffset(8, 4)
	lbl.BackgroundTransparency = 1
	lbl.Text = string.format("%s: %dx", titleStr, defV)
	lbl.TextColor3 = Color3.fromRGB(225, 225, 232)
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.Font = Enum.Font.GothamBold
	lbl.TextSize = 11
	lbl.Parent = row

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -16, 0, 6)
	track.Position = UDim2.new(0, 8, 0, 27)
	track.BackgroundColor3 = Color3.fromRGB(42, 42, 48)
	track.BorderSizePixel = 0
	track.Parent = row
	Instance.new("UICorner", track).CornerRadius = UDim.new(1, 0)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.new((defV - minV) / (maxV - minV), 0, 1, 0)
	fill.BackgroundColor3 = Color3.fromRGB(190, 42, 42)
	fill.BorderSizePixel = 0
	fill.Parent = track
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)

	local knob = Instance.new("Frame")
	knob.Size = UDim2.fromOffset(14, 14)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Position = UDim2.new((defV - minV) / (maxV - minV), 0, 0.5, 0)
	knob.BackgroundColor3 = Color3.fromRGB(245, 245, 250)
	knob.BorderSizePixel = 0
	knob.Parent = track
	Instance.new("UICorner", knob).CornerRadius = UDim.new(1, 0)

	local drag = false
	local function setValFromX(x)
		local pct = math.clamp((x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X), 0, 1)
		local val = math.floor(minV + (maxV - minV) * pct + 0.5)
		local norm = (val - minV) / (maxV - minV)
		fill.Size = UDim2.new(norm, 0, 1, 0)
		knob.Position = UDim2.new(norm, 0, 0.5, 0)
		lbl.Text = string.format("%s: %dx", titleStr, val)
		onChange(val)
	end

	row.InputBegan:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseButton1 then
			drag = true
			setValFromX(inp.Position.X)
		end
	end)
	UserInputService.InputChanged:Connect(function(inp)
		if drag and (inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseMovement) then
			setValFromX(inp.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(inp)
		if inp.UserInputType == Enum.UserInputType.Touch or inp.UserInputType == Enum.UserInputType.MouseButton1 then
			drag = false
		end
	end)

	return row
end

local pageBoss = Instance.new("Frame")
pageBoss.Size = UDim2.new(1, -16, 0, 134)
pageBoss.Position = UDim2.fromOffset(8, 132)
pageBoss.BackgroundTransparency = 1
pageBoss.Parent = win

makeCheckRow(pageBoss, 0, "Auto Farm Bosses + Chests", state.bossFarm, function(v)
	state.bossFarm = v
	state.wasHittingBoss = false
	if not v then
		winterZoneReady = false
		state.statusText = "Inactive"
	else
		state.statusText = "Entering Winter Zone..."
	end
	syncConfigFromState()
end)

local presetBtn = Instance.new("TextButton")
presetBtn.Size = UDim2.new(1, 0, 0, 26)
presetBtn.Position = UDim2.fromOffset(0, 29)
presetBtn.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
presetBtn.Text = "Preset: " .. PRESETS[state.presetIndex].label
presetBtn.TextColor3 = Color3.fromRGB(235, 235, 240)
presetBtn.Font = Enum.Font.GothamBold
presetBtn.TextSize = 11
presetBtn.Parent = pageBoss
Instance.new("UICorner", presetBtn).CornerRadius = UDim.new(0, 5)

presetBtn.MouseButton1Click:Connect(function()
	state.presetIndex = state.presetIndex + 1
	if state.presetIndex > #PRESETS then state.presetIndex = 1 end
	state.cycleIndex = 1
	state.wasHittingBoss = false
	presetBtn.Text = "Preset: " .. PRESETS[state.presetIndex].label
	syncConfigFromState()
end)

makeCheckRow(pageBoss, 58, "Anti-AFK + Auto Reconnect", state.antiAfk and state.autoReconnect, function(v)
	state.antiAfk = v
	state.autoReconnect = v
	if v then doAntiAfk() end
	syncConfigFromState()
end)

local resetBtn = Instance.new("TextButton")
resetBtn.Size = UDim2.new(1, 0, 0, 24)
resetBtn.Position = UDim2.fromOffset(0, 88)
resetBtn.BackgroundColor3 = Color3.fromRGB(145, 32, 32)
resetBtn.Text = "Reset Counters"
resetBtn.TextColor3 = Color3.new(1, 1, 1)
resetBtn.Font = Enum.Font.GothamBold
resetBtn.TextSize = 11
resetBtn.Parent = pageBoss
Instance.new("UICorner", resetBtn).CornerRadius = UDim.new(0, 5)

resetBtn.MouseButton1Click:Connect(function()
	state.bossesKilled = 0
	state.chestsOpened = 0
	countersLine.Text = "Bosses Killed: 0  |  Chests Opened: 0"
end)

local pageRep = Instance.new("Frame")
pageRep.Size = UDim2.new(1, -16, 0, 134)
pageRep.Position = UDim2.fromOffset(8, 132)
pageRep.BackgroundTransparency = 1
pageRep.Visible = false
pageRep.Parent = win

makeCheckRow(pageRep, 0, "Fast Rep (Active Tool / Bench)", state.fastRep, function(v)
	state.fastRep = v
	syncConfigFromState()
end)

makeSliderRow(pageRep, 36, "Reps per Tick", 1, 30, state.repBatch, function(val)
	state.repBatch = val
	syncConfigFromState()
end)

local hintLbl = Instance.new("TextLabel")
hintLbl.Size = UDim2.new(1, 0, 0, 44)
hintLbl.Position = UDim2.fromOffset(0, 84)
hintLbl.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
hintLbl.TextColor3 = Color3.fromRGB(175, 175, 185)
hintLbl.TextWrapped = true
hintLbl.Font = Enum.Font.Gotham
hintLbl.TextSize = 10
hintLbl.Text = "袪邪斜芯褌邪械褌 褌芯谢褜泻芯 泻芯谐写邪 胁 褉褍泻械 胁蟹褟褌 锌褉械写屑械褌 (谐邪薪褌械谢褟/褕褌邪薪谐邪) 懈谢懈 褌褘 褋懈写懈褕褜/谢械卸懈褕褜 薪邪 褌褉械薪邪卸褢褉械. 袧邪褋褌褉芯泄泻懈 褋芯褏褉邪薪褟褞褌褋褟 邪胁褌芯屑邪褌懈褔械褋泻懈."
hintLbl.Parent = pageRep
Instance.new("UICorner", hintLbl).CornerRadius = UDim.new(0, 5)

local pageStats = Instance.new("Frame")
pageStats.Size = UDim2.new(1, -16, 0, 134)
pageStats.Position = UDim2.fromOffset(8, 132)
pageStats.BackgroundTransparency = 1
pageStats.Visible = false
pageStats.Parent = win

local detailLbl = Instance.new("TextLabel")
detailLbl.Size = UDim2.new(1, 0, 1, 0)
detailLbl.BackgroundColor3 = Color3.fromRGB(22, 22, 26)
detailLbl.TextColor3 = Color3.fromRGB(215, 215, 222)
detailLbl.TextWrapped = true
detailLbl.TextXAlignment = Enum.TextXAlignment.Left
detailLbl.TextYAlignment = Enum.TextYAlignment.Top
detailLbl.Font = Enum.Font.Gotham
detailLbl.TextSize = 11
detailLbl.Text = ""
detailLbl.Parent = pageStats
Instance.new("UICorner", detailLbl).CornerRadius = UDim.new(0, 5)

local pageTop250 = Instance.new("Frame")
pageTop250.Size = UDim2.new(1, -16, 0, 134)
pageTop250.Position = UDim2.fromOffset(8, 132)
pageTop250.BackgroundColor3 = Color3.fromRGB(20, 20, 23)
pageTop250.BorderSizePixel = 0
pageTop250.Visible = false
pageTop250.Parent = win
Instance.new("UICorner", pageTop250).CornerRadius = UDim.new(0, 5)

local top250Scroll = Instance.new("ScrollingFrame")
top250Scroll.Size = UDim2.new(1, -8, 1, -8)
top250Scroll.Position = UDim2.fromOffset(4, 4)
top250Scroll.BackgroundTransparency = 1
top250Scroll.BorderSizePixel = 0
top250Scroll.ScrollBarThickness = 4
top250Scroll.ScrollingEnabled = true
top250Scroll.Parent = pageTop250

local top250Layout = Instance.new("UIListLayout")
top250Layout.Padding = UDim.new(0, 3)
top250Layout.SortOrder = Enum.SortOrder.LayoutOrder
top250Layout.Parent = top250Scroll

top250Layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
	top250Scroll.CanvasSize = UDim2.new(0, 0, 0, top250Layout.AbsoluteContentSize.Y + 6)
end)

local activeTab = "boss"

local function switchTab(which)
	activeTab = which
	pageBoss.Visible = (which == "boss")
	pageRep.Visible = (which == "rep")
	pageStats.Visible = (which == "stats")
	pageTop250.Visible = (which == "top250")

	tabBoss.BackgroundColor3 = (which == "boss") and Color3.fromRGB(185, 42, 42) or Color3.fromRGB(34, 34, 40)
	tabRep.BackgroundColor3 = (which == "rep") and Color3.fromRGB(185, 42, 42) or Color3.fromRGB(34, 34, 40)
	tabStats.BackgroundColor3 = (which == "stats") and Color3.fromRGB(185, 42, 42) or Color3.fromRGB(34, 34, 40)
	tabTop250.BackgroundColor3 = (which == "top250") and Color3.fromRGB(185, 42, 42) or Color3.fromRGB(34, 34, 40)
end
switchTab("boss")

tabBoss.MouseButton1Click:Connect(function() switchTab("boss") end)
tabRep.MouseButton1Click:Connect(function() switchTab("rep") end)
tabStats.MouseButton1Click:Connect(function()
	detailLbl.Text = string.format(
		"\n  Preset: %s\n  Current Target: %s\n  Bosses Killed: %d\n  Chests Opened: %d\n  Auto Reconnect: %s",
		PRESETS[state.presetIndex].label,
		getCurrentBoss().name,
		state.bossesKilled,
		state.chestsOpened,
		state.autoReconnect and "ON" or "OFF"
	)
	switchTab("stats")
end)

local TOP250_LIMIT = 250
local lastTop250Hash = ""

local function extractRankNumber(str)
	return tonumber(tostring(str):match("^#?(%d+)"))
		or tonumber(tostring(str):match("(%d+)[sStrRdNdThH]+"))
end

local function fetchBossTop250()
	local gym = getChristmasGym()
	local lbFolder = gym and gym:FindFirstChild("Leaderboards")
	local bossBoard = lbFolder and lbFolder:FindFirstChild("BossKillsLeaderboard")
	local part = bossBoard and (bossBoard:FindFirstChild("leaderboardPart") or bossBoard:FindFirstChildWhichIsA("BasePart", true))

	if not part then
		for _, d in ipairs(Workspace:GetDescendants()) do
			if d.Name == "leaderboardPart" and d.Parent and d.Parent.Name == "BossKillsLeaderboard" then
				part = d
				break
			end
		end
	end

	if not part then
		return { "BossKillsLeaderboard.leaderboardPart not found" }
	end

	local sGui = part:FindFirstChildWhichIsA("SurfaceGui", true)
	if not sGui then
		return { "SurfaceGui not found in leaderboardPart" }
	end

	for _, sf in ipairs(sGui:GetDescendants()) do
		if sf:IsA("ScrollingFrame") then
			pcall(function()
				sf.ScrollingEnabled = true
			end)
		end
	end

	local textItems = {}
	for _, d in ipairs(sGui:GetDescendants()) do
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			local clean = tostring(d.Text):gsub("%s+", " "):match("^%s*(.-)%s*$")
			if clean ~= "" and clean ~= "Player" and clean ~= "BOSS KILLS" then
				table.insert(textItems, {
					text = clean,
					parentKey = d.Parent and tostring(d.Parent:GetDebugId()) or "",
					order = d.LayoutOrder or 0,
				})
			end
		end
	end

	if #textItems == 0 then
		return { "No entries loaded on leaderboardPart" }
	end

	local grouped = {}
	local groupOrder = {}
	for _, item in ipairs(textItems) do
		local g = grouped[item.parentKey]
		if not g then
			g = { parts = {}, order = item.order, rank = nil }
			grouped[item.parentKey] = g
			table.insert(groupOrder, g)
		end
		if not g.rank then
			g.rank = extractRankNumber(item.text)
		end
		table.insert(g.parts, item.text)
	end

	local rows = {}
	for idx, g in ipairs(groupOrder) do
		local line = table.concat(g.parts, " | ")
		local rNum = g.rank or extractRankNumber(line) or idx
		table.insert(rows, {
			rank = rNum,
			fallbackIndex = idx,
			text = line,
		})
	end

	table.sort(rows, function(a, b)
		if a.rank ~= b.rank then
			return a.rank < b.rank
		end
		return a.fallbackIndex < b.fallbackIndex
	end)

	local finalLines = {}
	for i = 1, math.min(#rows, TOP250_LIMIT) do
		local r = rows[i]
		if string.find(r.text, "^#?%d+") then
			table.insert(finalLines, r.text)
		else
			table.insert(finalLines, string.format("#%d  %s", i, r.text))
		end
	end

	return finalLines
end

local function refreshTop250()
	local lines = fetchBossTop250()
	local hash = table.concat(lines, "\n")
	if hash == lastTop250Hash then return end
	lastTop250Hash = hash

	for _, c in ipairs(top250Scroll:GetChildren()) do
		if c:IsA("TextLabel") then
			c:Destroy()
		end
	end

	for i, lineText in ipairs(lines) do
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, -6, 0, 22)
		lbl.LayoutOrder = i
		lbl.BackgroundColor3 = (i <= 3) and Color3.fromRGB(52, 42, 22) or Color3.fromRGB(28, 28, 33)
		lbl.BorderSizePixel = 0
		lbl.TextColor3 = (i <= 3) and Color3.fromRGB(240, 205, 105) or Color3.fromRGB(225, 225, 230)
		lbl.TextXAlignment = Enum.TextXAlignment.Left
		lbl.TextSize = 10
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		lbl.Font = Enum.Font.GothamBold
		lbl.Text = "  " .. lineText
		lbl.Parent = top250Scroll
		Instance.new("UICorner", lbl).CornerRadius = UDim.new(0, 4)
	end
end

tabTop250.MouseButton1Click:Connect(function()
	switchTab("top250")
	pcall(refreshTop250)
end)

local minimized = false
minBtn.MouseButton1Click:Connect(function()
	minimized = not minimized
	tabsBar.Visible = not minimized
	infoBox.Visible = not minimized
	if minimized then
		pageBoss.Visible = false
		pageRep.Visible = false
		pageStats.Visible = false
		pageTop250.Visible = false
		win.Size = UDim2.fromOffset(312, 30)
		minBtn.Text = "+"
	else
		win.Size = UDim2.fromOffset(312, 276)
		minBtn.Text = "-"
		switchTab(activeTab)
	end
end)

closeBtn.MouseButton1Click:Connect(function()
	state.bossFarm = false
	state.fastRep = false
	winterZoneReady = false
	syncConfigFromState()
	gui:Destroy()
end)

-- =========================================================
-- 袥袨袚袠袣袗 袘袨小小袨袙: 小孝袪袨袚袨 袙 袟袠袦袧袝袦 袦袠袪袝 + 袦袚袧袨袙袝袧袧蝎袡 孝袩 袩袪袠 HP <= 0
-- =========================================================
RunService.Heartbeat:Connect(function()
	if not state.bossFarm then return end
	local _, _, root = getMyParts()
	if not root or not isInChristmasWorld(root) or not winterZoneReady then return end

	local boss = getCurrentBoss()
	local hitbox = findAliveBossHitbox(boss)
	if hitbox then
		local targetPos = hitbox.Position - (hitbox.CFrame.LookVector * state.attackOffset)
		root.CFrame = CFrame.lookAt(targetPos, hitbox.Position)
	end
end)

task.spawn(function()
	while true do
		task.wait(0.05)

		runtimeLine.Text = string.format("Runtime: %s | Anti-AFK: %s", formatRuntime(os.clock() - state.startTime), state.antiAfk and "ON" or "OFF")
		statusLine.Text = string.format("Status: %s | Ping: %d ms", state.statusText, getPingMs())
		countersLine.Text = string.format("Bosses Killed: %d  |  Chests Opened: %d", state.bossesKilled, state.chestsOpened)

		if not state.bossFarm then continue end

		pcall(function()
			local char, _, root = getMyParts()
			if not char or not root then return end

			-- 小薪邪褔邪谢邪 谐邪褉邪薪褌懈褉芯胁邪薪薪芯 蟹邪褏芯写懈屑 胁 薪芯胁芯谐芯写薪褞褞 谢芯泻邪褑懈褞 懈 写邪褢屑 械泄 锌褉芯谐褉褍蟹懈褌褜褋褟
			if not ensureInChristmasWorld(root) then
				return
			end

			local boss = getCurrentBoss()
			local hitbox = findAliveBossHitbox(boss)

			if hitbox then
				state.wasHittingBoss = true
				state.statusText = "Killing " .. boss.short

				local tool = getPunchTool()
				if tool then
					tool:Activate()
					if type(firetouchinterest) == "function" then
						local handle = tool:FindFirstChild("Handle") or char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm") or root
						if handle then
							firetouchinterest(handle, hitbox, 0)
							firetouchinterest(handle, hitbox, 1)
						end
					end
				end
			else
				if state.wasHittingBoss then
					state.wasHittingBoss = false
					state.bossesKilled = state.bossesKilled + 1
					countersLine.Text = string.format("Bosses Killed: %d  |  Chests Opened: %d", state.bossesKilled, state.chestsOpened)

					local spotPos, lookTarget, prompt = getChestSpotAndPrompt(boss)
					state.statusText = "Claiming " .. boss.short .. " Chest"
					root.CFrame = CFrame.lookAt(spotPos + Vector3.new(0, 2, 0), lookTarget)

					if fireChestPrompt(prompt) then
						state.chestsOpened = state.chestsOpened + 1
						countersLine.Text = string.format("Bosses Killed: %d  |  Chests Opened: %d", state.bossesKilled, state.chestsOpened)
					end
				else
					state.statusText = "Waiting " .. boss.short .. " spawn"
				end

				local list = getCurrentList()
				state.cycleIndex = state.cycleIndex + 1
				if state.cycleIndex > #list then
					state.cycleIndex = 1
				end
			end
		end)
	end
end)

-- =========================================================
-- FAST REP: 孝袨袥鞋袣袨 袩袨 袗袣孝袠袙袧袨袦校 袩袪袝袛袦袝孝校 袙 袪校袣袝 袠袥袠 孝袪袝袧袗袞衼袪校
-- =========================================================
task.spawn(function()
	while true do
		task.wait(0.06)
		if not state.fastRep then continue end

		pcall(function()
			local char, hum = getMyParts()
			if not char or not hum then return end

			local equippedTool = char:FindFirstChildOfClass("Tool")
			local onBenchOrMachine = (hum.Sit == true)

			if not equippedTool and not onBenchOrMachine then
				return
			end

			local ev = player:FindFirstChild("muscleEvent")
			for _ = 1, state.repBatch do
				if equippedTool then
					equippedTool:Activate()
				end
				if ev and ev:IsA("RemoteEvent") then
					ev:FireServer("rep")
				end
			end
		end)
	end
end)

task.spawn(function()
	while gui.Parent do
		if pageTop250.Visible then
			pcall(refreshTop250)
		end
		task.wait(2)
	end
end)
