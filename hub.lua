-- Raise an Ant Colony - Hub v42 (keyless, UI gaya Naturo) by Stonee
-- Dibuat dari log v2. Kesimpulan dari log:
--   * Health queen dipegang server. HEAL v2 hanya mengisi health
--     di layar kamu (makanya health terlihat penuh / tidak terlihat
--     turun), sementara health server terus turun sampai mati.
--   * Damage masuk bukan lewat event bernama damage, tapi lewat
--     simulasi unit server ("Units" buffer). BLOCK tidak berguna.
--   * Gigitan dihitung dari jarak posisi, bukan sentuhan part.
--     NOHIT tidak berguna.
-- Jadi v3 tidak lagi memalsukan health. Isinya:
--
--   DODGE   : ide Stonee. Pantau queen musuh, unit di Workspace.Units,
--             dan NPC ber-Humanoid. Kalau ada yang masuk jarak gigitan
--             (atau attribute BiteAt-nya menunjukkan gigitan mau
--             mendarat), queen langsung dash teleport 11 stud
--             menjauh + menyamping, sebelum gigitan kena. Server
--             punya rewind 0.3 detik, jadi dodge harus lebih awal
--             dari momen gigitan, bukan sesudahnya.
--   HP HUD  : bar health asli besar di atas layar (selalu tampil)
--   FLEE    : kalau HP turun di bawah 50%, queen otomatis teleport
--             ke titik aman (atau ke langit kalau titik aman belum
--             diset) sebelum sempat mati
--   SAFE    : simpan posisi sekarang sebagai titik aman.
--             Berdiri di Nest kamu, lalu tekan tombol ini.
--   SKY     : queen melayang 70 stud di atas posisi awal, bisa
--             digerakkan dengan joystick. Semut darat tidak bisa
--             menggigit dari bawah.
--   NOHERE  : eksperimen. Client kamu mengirim "Here" ke server
--             ~4x/detik. Mode ini menahan kiriman itu. Kalau server
--             jadi tidak tahu posisi queen, unit musuh mungkin
--             berhenti mengejar. Risiko: bisa dianggap disconnect.
--   AUTOBITE: dari bedah CombatController, gigitan queen dikirim
--             sebagai fire("Bite", true, target, posisi). Mode ini
--             menggigit musuh terdekat dalam 9 stud tiap 0.85 detik.
--             Target unit = id angka nama modelnya, target queen
--             musuh = object player-nya (sesuai fungsi creatureOf).
--   DNA FARM: seperti video: queen otomatis mendatangi mob DNA
--             (NPC), berhenti di Strike Dist, menggigit tiap
--             Bite Speed detik. Dodge on Damage dash saat HP
--             turun. Skip Assassin/Boss melewati NPC hitbox besar.
--   NEST    : AUTO-HATCH di nest dengan prioritas telur primary/
--             backup, tombol TP TO MY NEST.
--   ESP     : highlight + label nama/jarak untuk queen musuh
--             (merah), Nest (emas, nest sendiri hijau), dan
--             NPC/semut koloni musuh (oranye/ungu), tembus dinding
--   FLY     : terbang bebas pakai joystick + tombol UP/DOWN
--   SPEED   : WalkSpeed queen diatur tombol - / +, tap nilai
--             tengah untuk reset ke normal
--   NOCLIP  : tembus dinding/tanah
--   LOG     : rekam remote selain spam "Units"/"Here" + perubahan HP
--
-- Perbaikan v4 dari log v3 (DODGE terbukti bekerja: HP hanya naik
-- regen 216 -> 244 selama dodge dari NPC 2013, tidak ada gigitan
-- yang kena):
--   * Colony1..7 di Workspace.Units adalah wadah semut per koloni,
--     bukan satu musuh. v4 memeriksa semutnya satu-satu dan
--     melewati kolonimu sendiri (Colony<ColonySlot kamu>).
--   * Radius dodge NPC besar diskalakan dari attribute HitboxSize
--     (NPC 2013 hitbox-nya 8.7 stud, radius dodge jadi ~7.3).
--   * Titik aman otomatis dari Nest milikmu (OwnerName = namamu).
--   COPY    : salin log + hasil bedah script client (cari "Bite",
--             "Here", "Units", "SetSkillLevel", "EquipSpecies")
--             + isi folder Nests/Units, untuk v4 kalau masih mati.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local env = (getgenv and getgenv()) or _G

-- Bersihkan v1/v2/v3 sebelumnya, termasuk memulihkan efeknya
for _, key in ipairs({ "StoneeAntGod", "StoneeAntGodV2", "StoneeAntGodV3", "StoneeAntGodV4", "StoneeAntHubV5", "StoneeAntHubV6", "StoneeAntHubV7", "StoneeAntHubV8", "StoneeAntHubV9", "StoneeAntHubV10", "StoneeAntHubV11", "StoneeAntHubV12", "StoneeAntHubV13", "StoneeAntHubV14", "StoneeAntHubV15", "StoneeAntHubV16", "StoneeAntHubV17", "StoneeAntHubV18", "StoneeAntHubV19", "StoneeAntHubV20", "StoneeAntHubV21", "StoneeAntHubV22", "StoneeAntHubV23", "StoneeAntHubV24", "StoneeAntHubV25", "StoneeAntHubV26", "StoneeAntHubV27" }) do
	local old = env[key]
	if old then
		old.Destroyed = true
		old.Ended = true
		if old.OriginalWalkSpeed then
			local ch = player.Character
			local hum = ch and ch:FindFirstChildOfClass("Humanoid")
			if hum then pcall(function() hum.WalkSpeed = old.OriginalWalkSpeed end) end
		end
		if old.BlockForwarder then
			pcall(function() old.BlockForwarder:Disconnect() end)
		end
		if old.BlockedConnections then
			for _, conn in ipairs(old.BlockedConnections) do
				pcall(function() conn:Enable() end)
			end
		end
		if old.OriginalParts then
			for part, original in pairs(old.OriginalParts) do
				if part and part.Parent then
					pcall(function()
						part.CanTouch = original.CanTouch
						part.CanQuery = original.CanQuery
						part.CanCollide = original.CanCollide
						part.Size = original.Size
						part.Massless = original.Massless
					end)
				end
			end
		end
		if old.EspObjects then
			for _, esp in pairs(old.EspObjects) do
				for _, obj in ipairs(esp) do
					pcall(function() obj:Destroy() end)
				end
			end
		end
		if old.ForceField then
			pcall(function() old.ForceField:Destroy() end)
		end
		for _, conn in ipairs(old.Connections or {}) do
			pcall(function() conn:Disconnect() end)
		end
		if old.Gui then
			pcall(function() old.Gui:Destroy() end)
		end
	end
end

local shared = env.StoneeAntGodShared
if not shared then
	shared = { Lines = {}, StartClock = os.clock() }
	env.StoneeAntGodShared = shared
end
-- Matikan logger lama yang spam Units/Here, pakai logger v3
shared.LogEnabled = false
shared.LogV3 = false
shared.StopHere = false
shared.Lines = {}

local function serialize(value, depth)
	depth = depth or 0
	local t = typeof(value)
	if t == "Instance" then
		return "<" .. value:GetFullName() .. ">"
	elseif t == "table" then
		if depth >= 3 then return "{...}" end
		local parts, count = {}, 0
		for k, v in pairs(value) do
			count += 1
			if count > 12 then
				table.insert(parts, "...")
				break
			end
			table.insert(parts, tostring(k) .. "=" .. serialize(v, depth + 1))
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	elseif t == "string" then
		if #value > 120 then
			return string.format("%q...", string.sub(value, 1, 120))
		end
		return string.format("%q", value)
	else
		return tostring(value)
	end
end

local function addLog(text)
	table.insert(shared.Lines,
		string.format("[%7.2f] %s", os.clock() - shared.StartClock, text))
	if #shared.Lines > 500 then
		table.remove(shared.Lines, 1)
	end
	print("[AntHubV27] " .. text)
end

local state = {
	Destroyed = false,
	Dodge = false,
	GodMode = false,
	BossMode = false,
	BossHealing = false,
	LastBossBite = 0,
	AutoBite = false,
	AutoAttack = false,
	TriggerAttack = true,
	TriggerTarget = nil,
	TriggerName = nil,
	LastTriggerBite = 0,
	ScriptBiting = false,
	Ended = false,
	LastAutoAttack = 0,
	LastAutoBite = 0,
	LastAutoBiteScan = 0,
	LastDodge = 0,
	LastThreatScan = 0,
	DodgeSide = 1,
	Flee = false,
	Sky = false,
	AutoFarm = false,
	StrikeDist = 4.0,
	BiteInterval = 0.12,
	DodgeOnDamage = false,
	SkipBoss = true,
	FarmAngle = 0,
	FarmCycleStart = 0,
	LastRetreatCycle = -1,
	FarmStuckSince = 0,
	FarmSpeed = 16,
	LastFarmTick = 0,
	LastFarmBite = 0,
	FarmTargetName = nil,
	AutoHatch = false,
	PrimaryEgg = "Worker",
	BackupWorker = true,
	BackupMajor = true,
	BackupDrone = true,
	LastHatch = 0,
	LastNestTp = 0,
	EspQueen = false,
	EspNest = false,
	EspNpc = false,
	EspHp = true,
	EspHitbox = false,
	AutoFood = false,
	EspFood = false,
	ArmyOrders = false,
	AntiAfk = false,
	AutoQuest = false,
	MoveNestRaid = false,
	LastFoodTick = 0,
	LastOrders = 0,
	LastAfk = 0,
	LastQuest = 0,
	LastRaidCheck = 0,
	FoodPhase = "cari",
	EspObjects = {},
	LastEspRefresh = 0,
	Fly = false,
	FlyUp = false,
	FlyDown = false,
	Noclip = false,
	NoclipOriginals = {},
	SpeedValue = nil,
	OriginalWalkSpeed = nil,
	SkyTargetY = nil,
	SafePoint = nil,
	LastFlee = 0,
	LastHealth = nil,
	Connections = {},
	Gui = nil,
}
env.StoneeAntHubV27 = state

local function findRemote(pathParts)
	local node = ReplicatedStorage
	for _, part in ipairs(pathParts) do
		node = node and node:FindFirstChild(part)
		if not node then return nil end
	end
	return node
end

local networkerEvent = findRemote({ "Modules", "Networker", "Remotes", "Event" })
local networkerFunction = findRemote({ "Modules", "Networker", "Remotes", "Function" })
shared.NetworkEvent = networkerEvent
shared.RemotesV3 = {}
for _, remote in ipairs({ networkerEvent, networkerFunction }) do
	if remote then
		shared.RemotesV3[remote] = true
	end
end

-- Hook outgoing: tahan "Here" (NOHERE) + log terfilter
if not shared.HookV3Installed and hookmetamethod and getnamecallmethod then
	local ok = pcall(function()
		local oldNamecall
		oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
			local method = getnamecallmethod()
			local fromGame = true
			if checkcaller then
				fromGame = not checkcaller()
			end
			local firstArg = (...)

			if fromGame and method == "FireServer"
				and self == shared.NetworkEvent and firstArg == "Here"
				and shared.StopHere then
				return nil
			end

			if shared.LogV3 and fromGame and shared.RemotesV3[self]
				and (method == "FireServer" or method == "InvokeServer")
				and firstArg ~= "Here" and firstArg ~= "Units" then
				local rendered = {}
				for i, arg in ipairs({ ... }) do
					rendered[i] = serialize(arg)
				end
				addLog(("OUT %s:%s(%s)"):format(
					self.Name, method, table.concat(rendered, ", ")))
			end

			return oldNamecall(self, ...)
		end))
	end)
	shared.HookV3Installed = ok
	if not ok then
		warn("[AntHubV27] hook gagal, NOHERE/LOG outgoing tidak tersedia.")
	end
end

if networkerEvent then
	table.insert(state.Connections, networkerEvent.OnClientEvent:Connect(function(...)
		if not shared.LogV3 then return end
		local firstArg = (...)
		if firstArg == "Units" or firstArg == "Here" then return end
		local rendered = {}
		for i, arg in ipairs({ ... }) do
			rendered[i] = serialize(arg)
		end
		addLog("IN Event (" .. table.concat(rendered, ", ") .. ")")
	end))
end

local function getQueen()
	local character = player.Character
	if not character then return nil, nil, nil end
	return character,
		character:FindFirstChildOfClass("Humanoid"),
		character:FindFirstChild("HumanoidRootPart")
end

-- Pulihkan sisa v1/v2 pada queen
local function cleanupQueen()
	local character, humanoid = getQueen()
	if not character then return end
	if humanoid and humanoid.MaxHealth >= 999999 then
		humanoid.MaxHealth = 372
		humanoid.Health = math.min(humanoid.Health, 372)
	end
	if humanoid then
		humanoid.BreakJointsOnDeath = true
		pcall(function()
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, true)
			humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, true)
			humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, true)
		end)
	end
	for _, obj in ipairs(character:GetDescendants()) do
		if obj:IsA("ForceField") and string.find(obj.Name, "Stonee") then
			obj:Destroy()
		end
		if obj:IsA("BasePart") then
			obj.CanTouch = true
			obj.CanQuery = true
		end
	end
end

local function teleportTo(position, reason)
	local character, _, root = getQueen()
	if not root then return end
	local rotation = root.CFrame - root.Position
	local function place()
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		if character and character.PivotTo then
			character:PivotTo(CFrame.new(position) * rotation)
		else
			root.CFrame = CFrame.new(position) * rotation
		end
		root.AssemblyLinearVelocity = Vector3.zero
	end
	place()
	-- Ulangi beberapa kali supaya server menerima posisi baru
	-- (kalau cuma sekali, analog membuat queen balik ke tempat lama)
	task.spawn(function()
		for _ = 1, 4 do
			task.wait(0.12)
			place()
			if networkerEvent then
				pcall(function() networkerEvent:FireServer("Here", true) end)
			end
		end
	end)
	addLog(("TELEPORT %s -> %s"):format(reason, tostring(position)))
end

local function doFlee()
	if os.clock() - state.LastFlee < 5 then return end
	state.LastFlee = os.clock()
	local _, humanoid, root = getQueen()
	if not root then return end
	if state.SafePoint then
		teleportTo(state.SafePoint, "FLEE ke titik aman")
	else
		teleportTo(root.Position + Vector3.new(0, 70, 0), "FLEE ke langit")
	end
	if humanoid then
		addLog(("FLEE pada HP %s/%s"):format(
			tostring(math.floor(humanoid.Health)), tostring(humanoid.MaxHealth)))
	end
end

local function findOwnNestPosition()
	local nests = workspace:FindFirstChild("Nests")
	if not nests then return nil end
	for _, nest in ipairs(nests:GetChildren()) do
		if nest:GetAttribute("OwnerId") == player.UserId
			or nest:GetAttribute("OwnerName") == player.Name then
			local ok, pivot = pcall(function() return nest:GetPivot() end)
			if ok then return pivot.Position end
		end
	end
	return nil
end

-- GUI
local gui = Instance.new("ScreenGui")
gui.Name = "StoneeAntHubV27Gui"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local parented = false
if gethui then
	parented = pcall(function() gui.Parent = gethui() end) and gui.Parent ~= nil
end
if not parented then
	gui.Parent = player:WaitForChild("PlayerGui")
end
state.Gui = gui

-- HP HUD asli, di pojok kanan atas
local hpFrame = Instance.new("Frame")
hpFrame.Name = "HpHud"
hpFrame.Size = UDim2.new(0, 130, 0, 20)
hpFrame.AnchorPoint = Vector2.new(1, 0)
hpFrame.Position = UDim2.new(1, -8, 0, -28)
hpFrame.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
hpFrame.BackgroundTransparency = 0.25
hpFrame.BorderSizePixel = 0
hpFrame.Parent = gui

local hpCorner = Instance.new("UICorner")
hpCorner.CornerRadius = UDim.new(0, 9)
hpCorner.Parent = hpFrame

local hpFill = Instance.new("Frame")
hpFill.Name = "Fill"
hpFill.Size = UDim2.new(1, -6, 1, -6)
hpFill.Position = UDim2.new(0, 3, 0, 3)
hpFill.BackgroundColor3 = Color3.fromRGB(70, 200, 90)
hpFill.BorderSizePixel = 0
hpFill.Parent = hpFrame

local hpFillCorner = Instance.new("UICorner")
hpFillCorner.CornerRadius = UDim.new(0, 7)
hpFillCorner.Parent = hpFill

local hpText = Instance.new("TextLabel")
hpText.Name = "Text"
hpText.Size = UDim2.new(1, 0, 1, 0)
hpText.BackgroundTransparency = 1
hpText.TextColor3 = Color3.fromRGB(255, 255, 255)
hpText.Font = Enum.Font.GothamBold
hpText.TextSize = 11
hpText.Text = "HP ?"
hpText.Parent = hpFrame

local function refreshHp()
	local _, humanoid = getQueen()
	if not humanoid then
		hpText.Text = "HP ?"
		return
	end
	local ratio = math.clamp(humanoid.Health / math.max(1, humanoid.MaxHealth), 0, 1)
	hpFill.Size = UDim2.new(ratio, -6 * ratio, 1, -6)
	hpFill.BackgroundColor3 = ratio > 0.5 and Color3.fromRGB(70, 200, 90)
		or ratio > 0.25 and Color3.fromRGB(230, 170, 50)
		or Color3.fromRGB(220, 60, 60)
	hpText.Text = ("HP %d/%d"):format(
		math.floor(humanoid.Health), math.floor(humanoid.MaxHealth))
end

-- Panel hub 4 tab gaya video: gelap ungu, toggle hijau
local PURPLE = Color3.fromRGB(232, 163, 61) -- amber aksen tunggal
local GREEN = Color3.fromRGB(210, 210, 215)
local OFF_BG = Color3.fromRGB(30, 28, 25)

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Size = UDim2.new(0, 240, 0, 400)
panel.Position = UDim2.new(0, 8, 0, 62)
panel.BackgroundColor3 = Color3.fromRGB(20, 19, 17)
panel.BackgroundTransparency = 0.05
panel.BorderSizePixel = 0
panel.Parent = gui

local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = UDim.new(0, 8)
panelCorner.Parent = panel

local panelStroke = Instance.new("UIStroke")
panelStroke.Color = PURPLE
panelStroke.Thickness = 1
panelStroke.Color = Color3.fromRGB(62, 57, 50)
panelStroke.Parent = panel

-- Pegangan geser di paling atas panel: seret dari sini ke mana saja
local dragHandle = Instance.new("TextLabel")
dragHandle.Name = "DragHandle"
dragHandle.Size = UDim2.new(1, 0, 0, 46)
dragHandle.Position = UDim2.new(0, 0, 0, 0)
dragHandle.BackgroundColor3 = Color3.fromRGB(26, 24, 21)
dragHandle.BackgroundTransparency = 0
dragHandle.TextColor3 = Color3.fromRGB(242, 246, 250)
dragHandle.Font = Enum.Font.GothamBold
dragHandle.TextXAlignment = Enum.TextXAlignment.Left
dragHandle.TextSize = 15
dragHandle.Text = "   STONEE HUB"
dragHandle.Parent = panel
local dragCorner = Instance.new("UICorner")
dragCorner.CornerRadius = UDim.new(0, 8)
dragCorner.Parent = dragHandle

local title = Instance.new("TextLabel")
title.Name = "Title"
title.Size = UDim2.new(1, -140, 0, 30)
title.Position = UDim2.new(0, 12, 0, 24)
title.BackgroundTransparency = 1
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.Font = Enum.Font.GothamBlack
title.TextSize = 16
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = ""
title.Parent = panel

local subtitle = Instance.new("TextLabel")
subtitle.Name = "Subtitle"
subtitle.Size = UDim2.new(1, -140, 0, 16)
subtitle.Position = UDim2.new(0, 12, 0, 52)
subtitle.BackgroundTransparency = 1
subtitle.TextColor3 = Color3.fromRGB(150, 150, 155)
subtitle.Font = Enum.Font.Gotham
subtitle.TextSize = 11
subtitle.TextXAlignment = Enum.TextXAlignment.Left
subtitle.Text = ""
subtitle.Parent = panel

local function headerButton(name, text, xOffset, color)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.new(0, 34, 0, 34)
	button.Position = UDim2.new(1, xOffset, 0, 6)
	button.BackgroundColor3 = color
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 15
	button.Text = text
	button.Parent = panel
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(72, 66, 57)
	stroke.Thickness = 1
	stroke.Parent = button
	return button
end

local headerCopyButton = headerButton("HeaderCopy", "COPY", -130, Color3.fromRGB(38, 35, 31))
headerCopyButton.Size = UDim2.new(0, 48, 0, 34)
headerCopyButton.TextSize = 11
local minimizeButton = headerButton("Minimize", "—", -76, Color3.fromRGB(38, 35, 31))
local closeButton = headerButton("Close", "✕", -42, Color3.fromRGB(122, 36, 32))

-- Tombol melayang untuk membuka menu lagi
local floatButton = Instance.new("TextButton")
floatButton.Name = "FloatOpen"
floatButton.Size = UDim2.new(0, 54, 0, 54)
floatButton.Position = UDim2.new(0, 12, 0.5, -27)
floatButton.BackgroundColor3 = Color3.fromRGB(20, 19, 17)
floatButton.TextColor3 = PURPLE
floatButton.Font = Enum.Font.GothamBlack
floatButton.TextSize = 14
floatButton.Text = "ANT"
floatButton.Visible = false
floatButton.Parent = gui
local floatCorner = Instance.new("UICorner")
floatCorner.CornerRadius = UDim.new(0, 27)
floatCorner.Parent = floatButton
local floatStroke = Instance.new("UIStroke")
floatStroke.Color = PURPLE
floatStroke.Thickness = 1.5
floatStroke.Parent = floatButton

-- Panel menyesuaikan layar HP: tidak keluar atas/bawah layar,
-- header selalu di bawah topbar Roblox supaya bisa digeser
local function fitPanel()
	local camera = workspace.CurrentCamera
	if not camera then return end
	local viewport = camera.ViewportSize
	local width = math.clamp(viewport.X * 0.42, 340, 520)
	local height = math.clamp(viewport.Y * 0.72, 280, 430)
	panel.Size = UDim2.new(0, width, 0, height)
	local x = math.clamp(panel.Position.X.Offset, 0, math.max(0, viewport.X - width))
	local y = math.clamp(panel.Position.Y.Offset, 0, math.max(0, viewport.Y - height))
	panel.Position = UDim2.new(0, x, 0, y)
end
fitPanel()
if workspace.CurrentCamera then
	table.insert(state.Connections,
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fitPanel))
end

local function setPanelVisible(visible)
	panel.Visible = visible
	floatButton.Visible = not visible
end
minimizeButton.MouseButton1Click:Connect(function() setPanelVisible(false) end)
closeButton.MouseButton1Click:Connect(function()
	-- X: akhiri script sepenuhnya
	state.Ended = true
	state.Destroyed = true
	state.TriggerTarget, state.TriggerName = nil, nil
	shared.LogV3 = false
	shared.StopHere = false
	local _, humanoid, root = getQueen()
	if humanoid and state.OriginalWalkSpeed then
		humanoid.WalkSpeed = state.OriginalWalkSpeed
	end
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
	for _, conn in ipairs(state.Connections) do
		pcall(function() conn:Disconnect() end)
	end
	for model in pairs(state.EspObjects) do
		for _, obj in ipairs(state.EspObjects[model]) do
			pcall(function() obj:Destroy() end)
		end
	end
	state.EspObjects = {}
	pcall(function() gui:Destroy() end)
end)
do
	local dragging, moved, dragStartPos, startOffset = false, false, nil, nil
	floatButton.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			dragging, moved = true, false
			dragStartPos = input.Position
			startOffset = floatButton.Position
		end
	end)
	table.insert(state.Connections, UserInputService.InputChanged:Connect(function(input)
		if not dragging then return end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch then return end
		local delta = input.Position - dragStartPos
		if delta.Magnitude > 6 then moved = true end
		if moved then
			local camera = workspace.CurrentCamera
			local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
			local x = math.clamp(startOffset.X.Offset + delta.X, 0, viewport.X - 54)
			local y = math.clamp(startOffset.Y.Offset + delta.Y, 0, viewport.Y - 54)
			floatButton.Position = UDim2.new(0, x, 0, y)
		end
	end))
	table.insert(state.Connections, UserInputService.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			if not moved then setPanelVisible(true) end
		end
	end))
end

local resizeGrip = Instance.new("TextLabel")
resizeGrip.Name = "ResizeGrip"
resizeGrip.Size = UDim2.new(0, 34, 0, 34)
resizeGrip.Position = UDim2.new(1, -34, 1, -34)
resizeGrip.BackgroundTransparency = 1
resizeGrip.TextColor3 = Color3.fromRGB(190, 190, 195)
resizeGrip.Font = Enum.Font.GothamBold
resizeGrip.TextSize = 18
resizeGrip.Text = "◢"
resizeGrip.ZIndex = 5
resizeGrip.Parent = panel

-- Pill status di tengah atas, di bawah bar HP
local statusPill = Instance.new("Frame")
statusPill.Name = "StatusPill"
statusPill.Size = UDim2.new(0, 300, 0, 26)
statusPill.Position = UDim2.new(0.5, -150, 0, 92)
statusPill.BackgroundColor3 = Color3.fromRGB(10, 10, 16)
statusPill.BackgroundTransparency = 0.2
statusPill.BorderSizePixel = 0
statusPill.Visible = false
statusPill.Parent = gui
local statusCorner = Instance.new("UICorner")
statusCorner.CornerRadius = UDim.new(0, 14)
statusCorner.Parent = statusPill

local statusDot = Instance.new("Frame")
statusDot.Name = "Dot"
statusDot.Size = UDim2.new(0, 10, 0, 10)
statusDot.Position = UDim2.new(0, 10, 0.5, -5)
statusDot.BackgroundColor3 = Color3.fromRGB(220, 60, 60)
statusDot.BorderSizePixel = 0
statusDot.Parent = statusPill
local dotCorner = Instance.new("UICorner")
dotCorner.CornerRadius = UDim.new(0, 5)
dotCorner.Parent = statusDot

local statusText = Instance.new("TextLabel")
statusText.Name = "Text"
statusText.Size = UDim2.new(1, -30, 1, 0)
statusText.Position = UDim2.new(0, 26, 0, 0)
statusText.BackgroundTransparency = 1
statusText.TextColor3 = Color3.fromRGB(255, 255, 255)
statusText.Font = Enum.Font.GothamBold
statusText.TextSize = 12
statusText.TextXAlignment = Enum.TextXAlignment.Left
statusText.Text = "DNA FARM: OFF"
statusText.Parent = statusPill

-- Tab bar
local tabNames = { "DNA Farm", "Nest & Eggs", "War Defense", "Speed" }
local tabButtons = {}
local tabFrames = {}
local activeTab = "DNA Farm"

for i, tabName in ipairs(tabNames) do
	local button = Instance.new("TextButton")
	button.Name = "Tab_" .. tabName
	button.Size = UDim2.new(0.25, -10, 0, 30)
	button.Position = UDim2.new((i - 1) * 0.25, 8, 0, 54)
	button.BackgroundColor3 = Color3.fromRGB(20, 19, 17)
	button.TextColor3 = Color3.fromRGB(220, 220, 235)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 11
	button.Text = ({ ["DNA Farm"] = "Farming", ["Nest & Eggs"] = "Nest",
		["War Defense"] = "ESP", ["Speed"] = "Movement" })[tabName] or tabName
	button.TextSize = 11
	button.Parent = panel
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = button
	tabButtons[tabName] = button

	local frame = Instance.new("ScrollingFrame")
	frame.Name = "Content_" .. tabName
	frame.Size = UDim2.new(1, -16, 1, -132)
	frame.Position = UDim2.new(0, 8, 0, 96)
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.ScrollBarThickness = 3
	frame.ScrollBarImageColor3 = PURPLE
	frame.CanvasSize = UDim2.new(0, 0, 0, 0)
	frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	frame.Visible = tabName == activeTab
	frame.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 7)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame

	tabFrames[tabName] = frame
end

local function selectTab(tabName)
	activeTab = tabName
	for name, button in pairs(tabButtons) do
		button.BackgroundColor3 = name == tabName
			and Color3.fromRGB(38, 35, 31) or Color3.fromRGB(20, 19, 17)
		button.TextColor3 = name == tabName
			and Color3.fromRGB(232, 163, 61) or Color3.fromRGB(168, 162, 152)
		tabFrames[name].Visible = name == tabName
	end
end
for tabName, button in pairs(tabButtons) do
	button.MouseButton1Click:Connect(function() selectTab(tabName) end)
end
selectTab(activeTab)

local orderCounter = {}
local function nextOrder(parent)
	orderCounter[parent] = (orderCounter[parent] or 0) + 1
	return orderCounter[parent]
end

local function makeButton(parent, name, text)
	local button = Instance.new("TextButton")
	button.Name = name
	button.LayoutOrder = nextOrder(parent)
	button.Size = UDim2.new(1, -4, 0, 46)
	button.BackgroundColor3 = OFF_BG
	button.BackgroundTransparency = 0
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Font = Enum.Font.Gotham
	button.TextSize = 11
	button.Text = "  " .. text
	button.TextXAlignment = Enum.TextXAlignment.Left
	button.AutoButtonColor = true
	button.Parent = parent
	local keyPill = Instance.new("TextLabel")
	keyPill.Name = "KeyPill"
	keyPill.Size = UDim2.new(0, 40, 0, 18)
	keyPill.Position = UDim2.new(1, -92, 0.5, -9)
	keyPill.BackgroundColor3 = Color3.fromRGB(37, 40, 47)
	keyPill.TextColor3 = Color3.fromRGB(170, 175, 182)
	keyPill.Font = Enum.Font.Gotham
	keyPill.TextSize = 10
	keyPill.Visible = false
	keyPill.Parent = button
	local keyCorner = Instance.new("UICorner")
	keyCorner.CornerRadius = UDim.new(0, 5)
	keyCorner.Parent = keyPill
	local rowCorner = Instance.new("UICorner")
	rowCorner.CornerRadius = UDim.new(0, 6)
	rowCorner.Parent = button
	local rowStroke = Instance.new("UIStroke")
	rowStroke.Color = Color3.fromRGB(52, 48, 42)
	rowStroke.Thickness = 1
	rowStroke.Parent = button
	local accent = Instance.new("Frame")
	accent.Name = "AccentBar"
	accent.Size = UDim2.new(0, 3, 1, -12)
	accent.Position = UDim2.new(0, 0, 0.5, 0)
	accent.AnchorPoint = Vector2.new(0, 0.5)
	accent.BackgroundColor3 = PURPLE
	accent.BorderSizePixel = 0
	accent.Visible = false
	accent.Parent = button
	local pill = Instance.new("Frame")
	pill.Name = "SwitchPill"
	pill.Size = UDim2.new(0, 54, 0, 24)
	pill.Position = UDim2.new(1, -62, 0.5, -12)
	pill.BackgroundColor3 = Color3.fromRGB(55, 55, 60)
	pill.BorderSizePixel = 0
	pill.Parent = button
	local pillText = Instance.new("TextLabel")
	pillText.Name = "PillText"
	pillText.Size = UDim2.new(1, 0, 1, 0)
	pillText.BackgroundTransparency = 1
	pillText.Font = Enum.Font.GothamBold
	pillText.TextSize = 10
	pillText.Text = "OFF"
	pillText.TextColor3 = Color3.fromRGB(147, 161, 177)
	pillText.Parent = pill
	local pillCorner = Instance.new("UICorner")
	pillCorner.CornerRadius = UDim.new(0, 7)
	pillCorner.Parent = pill
	local knob = Instance.new("Frame")
	knob.Name = "Knob"
	knob.Visible = false
	knob.Size = UDim2.new(0, 16, 0, 16)
	knob.Position = UDim2.new(0, 2, 0.5, -8)
	knob.BackgroundColor3 = Color3.fromRGB(140, 140, 145)
	knob.BorderSizePixel = 0
	knob.Parent = pill
	local knobCorner = Instance.new("UICorner")
	knobCorner.CornerRadius = UDim.new(0, 8)
	knobCorner.Parent = knob
	local divider = Instance.new("Frame")
	divider.Name = "Divider"
	divider.Size = UDim2.new(1, 0, 0, 1)
	divider.Position = UDim2.new(0, 0, 1, -1)
	divider.BackgroundColor3 = Color3.fromRGB(38, 42, 49)
	divider.BorderSizePixel = 0
	divider.Parent = button
	return button
end

local function makeValueRow(parent, labelText)
	local row = Instance.new("Frame")
	row.Name = "ValueRow_" .. labelText
	row.LayoutOrder = nextOrder(parent)
	row.Size = UDim2.new(1, -4, 0, 40)
	row.BackgroundColor3 = OFF_BG
	row.BorderSizePixel = 0
	row.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = row

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(0.52, 0, 1, 0)
	label.Position = UDim2.new(0, 10, 0, 0)
	label.BackgroundTransparency = 1
	label.TextColor3 = Color3.fromRGB(235, 235, 245)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 12
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = labelText
	label.Parent = row

	local function smallButton(text, xScale)
		local button = Instance.new("TextButton")
		button.Size = UDim2.new(0, 30, 0, 30)
		button.Position = UDim2.new(xScale, 0, 0.5, -15)
		button.BackgroundColor3 = Color3.fromRGB(48, 48, 52)
		button.TextColor3 = Color3.fromRGB(255, 255, 255)
		button.Font = Enum.Font.GothamBold
		button.TextSize = 15
		button.Text = text
		button.Parent = row
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 8)
		c.Parent = button
		return button
	end

	local minus = smallButton("-", 0.56)
	local plus = smallButton("+", 0.86)

	local value = Instance.new("TextLabel")
	value.Size = UDim2.new(0.16, 0, 1, 0)
	value.Position = UDim2.new(0.69, 0, 0, 0)
	value.BackgroundTransparency = 1
	value.TextColor3 = Color3.fromRGB(230, 230, 235)
	value.Font = Enum.Font.GothamBold
	value.TextSize = 13
	value.Text = "?"
	value.Parent = row

	return minus, value, plus
end

-- Tab DNA Farm
local farmTab = tabFrames["DNA Farm"]
local autoFarmButton = makeButton(farmTab, "AutoFarmButton", "DNA AUTO-FARM: OFF")
local skipBossButton = makeButton(farmTab, "SkipBossButton", "SKIP BOSS: ON")
local bossButton = makeButton(farmTab, "BossButton", "BOSS GODMODE: OFF")
local autoBiteButton = makeButton(farmTab, "AutoBiteButton", "AUTOBITE DEKAT: OFF")
local autoAttackButton = makeButton(farmTab, "AutoAttackButton", "AUTO ATTACK: OFF")
local triggerButton = makeButton(farmTab, "TriggerButton", "TRIGGER ATTACK: ON")

-- Tab Nest & Eggs
local nestTab = tabFrames["Nest & Eggs"]
local tpNestButton = makeButton(nestTab, "TpNestButton", "TP TO MY NEST NOW")
local safeButton = makeButton(nestTab, "SafeButton", "SET SAFE")

-- Tab War Defense
local warTab = tabFrames["War Defense"]
local espQueenButton = makeButton(warTab, "EspQueenButton", "ESP QUEEN: OFF")
local espNestButton = makeButton(warTab, "EspNestButton", "ESP NEST: OFF")
local espNpcButton = makeButton(warTab, "EspNpcButton", "ESP NPC: OFF")
local espHpButton = makeButton(warTab, "EspHpButton", "ESP HP: ON")
local espHitboxButton = makeButton(warTab, "EspHitboxButton", "ESP HITBOX: OFF")

-- Tab Speed
local speedTab = tabFrames["Speed"]
local speedMinus, speedValueLabel, speedPlus = makeValueRow(speedTab, "Speed")
local flyButton = makeButton(speedTab, "FlyButton", "FLY: OFF")
local logButton = makeButton(speedTab, "LogButton", "LOG: OFF")
local copyButton = makeButton(speedTab, "CopyButton", "COPY LOG")

-- Footer gaya Naturo: LIVE STATUS + STOP ALL
local footer = Instance.new("Frame")
footer.Name = "Footer"
footer.Size = UDim2.new(1, -16, 0, 30)
footer.Position = UDim2.new(0, 8, 1, -38)
footer.BackgroundColor3 = Color3.fromRGB(26, 24, 21)
footer.BorderSizePixel = 0
footer.Parent = panel
local footerCorner = Instance.new("UICorner")
footerCorner.CornerRadius = UDim.new(0, 10)
footerCorner.Parent = footer
local liveLabel = Instance.new("TextLabel")
liveLabel.Size = UDim2.new(1, -130, 1, 0)
liveLabel.Position = UDim2.new(0, 12, 0, 0)
liveLabel.BackgroundTransparency = 1
liveLabel.TextXAlignment = Enum.TextXAlignment.Left
liveLabel.Font = Enum.Font.GothamBold
liveLabel.TextSize = 9
liveLabel.TextColor3 = Color3.fromRGB(124, 199, 232)
liveLabel.Text = "LIVE STATUS   Ready"
liveLabel.Parent = footer
local stopAll = Instance.new("TextButton")
stopAll.Name = "StopAll"
stopAll.Size = UDim2.new(0, 104, 0, 24)
stopAll.Position = UDim2.new(1, -112, 0.5, -12)
stopAll.BackgroundColor3 = Color3.fromRGB(78, 36, 43)
stopAll.TextColor3 = Color3.fromRGB(240, 201, 204)
stopAll.Font = Enum.Font.GothamBold
stopAll.TextSize = 10
stopAll.Text = "STOP ALL"
stopAll.Parent = footer
local stopCorner = Instance.new("UICorner")
stopCorner.CornerRadius = UDim.new(0, 8)
stopCorner.Parent = stopAll

-- Tombol UP/DOWN untuk FLY
local function makeFlyButton(name, text, yOffset)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.new(0, 64, 0, 64)
	button.Position = UDim2.new(1, -84, 0.5, yOffset)
	button.BackgroundColor3 = Color3.fromRGB(13, 12, 24)
	button.BackgroundTransparency = 0.25
	button.TextColor3 = PURPLE
	button.Font = Enum.Font.GothamBold
	button.TextSize = 15
	button.Text = text
	button.Visible = false
	button.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 32)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.Color = PURPLE
	stroke.Thickness = 1.5
	stroke.Parent = button
	return button
end

local flyUpButton = makeFlyButton("FlyUpButton", "UP", -84)
local flyDownButton = makeFlyButton("FlyDownButton", "DOWN", 20)

local function bindHold(button, field)
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			state[field] = true
		end
	end)
	button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			state[field] = false
		end
	end)
end
bindHold(flyUpButton, "FlyUp")
bindHold(flyDownButton, "FlyDown")

local function refreshButtons()
	local function paint(button, label, on, onColor)
		button.Text = "  " .. label
		button.BackgroundColor3 = OFF_BG
	button.BackgroundTransparency = 0
		button.TextColor3 = on and Color3.fromRGB(255, 255, 255)
			or Color3.fromRGB(200, 200, 205)
		local accent = button:FindFirstChild("AccentBar")
		if accent then accent.Visible = on end
		local pill = button:FindFirstChild("SwitchPill")
		if pill then
			pill.BackgroundColor3 = on and PURPLE
				or Color3.fromRGB(52, 48, 42)
			local pillText = pill:FindFirstChild("PillText")
			if pillText then
				pillText.Text = on and "ON" or "OFF"
				pillText.TextColor3 = on and Color3.fromRGB(26, 20, 10)
					or Color3.fromRGB(168, 162, 152)
			end
			local knob = pill:FindFirstChild("Knob")
			if knob then
				knob.Position = on and UDim2.new(1, -18, 0.5, -8)
					or UDim2.new(0, 2, 0.5, -8)
				knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
			end
		end
	end
	paint(autoFarmButton, "DNA Auto-Farm", state.AutoFarm)
	paint(skipBossButton, "Skip Boss", state.SkipBoss)
	paint(bossButton, "Boss Godmode", state.BossMode)
	paint(autoBiteButton, "Auto Bite", state.AutoBite)
	paint(autoAttackButton, "Auto Attack", state.AutoAttack)
	paint(triggerButton, "Trigger Attack", state.TriggerAttack)
	-- Tombol aksi (bukan toggle): sembunyikan pill ON/OFF-nya
	for _, actionButton in ipairs({ tpNestButton, safeButton, copyButton }) do
		local actionPill = actionButton:FindFirstChild("SwitchPill")
		if actionPill then actionPill.Visible = false end
	end
	tpNestButton.BackgroundColor3 = Color3.fromRGB(74, 54, 24)
	safeButton.Text = state.SafePoint and "  SAFE ✓ (reset)" or "  SET SAFE"
	safeButton.BackgroundColor3 = state.SafePoint and GREEN or OFF_BG
	paint(espQueenButton, "ESP QUEEN", state.EspQueen)
	paint(espNestButton, "ESP NEST", state.EspNest)
	paint(espNpcButton, "ESP NPC", state.EspNpc)
	paint(espHpButton, "ESP HP", state.EspHp)
	paint(espHitboxButton, "ESP Hitbox", state.EspHitbox)
	hpFrame.Visible = state.EspHp
	speedValueLabel.Text = state.SpeedValue and tostring(state.SpeedValue) or "Normal"
	paint(flyButton, "FLY", state.Fly)
	paint(logButton, "LOG", shared.LogV3)
	copyButton.BackgroundColor3 = Color3.fromRGB(74, 54, 24)
	flyUpButton.Visible = state.Fly
	flyDownButton.Visible = state.Fly
	if not state.Fly then
		state.FlyUp = false
		state.FlyDown = false
	end
end

local function toggle(field, label)
	state[field] = not state[field]
	addLog(label .. " " .. (state[field] and "ON" or "OFF"))
	refreshButtons()
end

autoFarmButton.MouseButton1Click:Connect(function() toggle("AutoFarm", "DNA AUTO-FARM") end)
skipBossButton.MouseButton1Click:Connect(function() toggle("SkipBoss", "SKIP BOSS") end)
bossButton.MouseButton1Click:Connect(function() toggle("BossMode", "BOSS GODMODE") end)
autoBiteButton.MouseButton1Click:Connect(function() toggle("AutoBite", "AUTOBITE") end)
autoAttackButton.MouseButton1Click:Connect(function() toggle("AutoAttack", "AUTO ATTACK") end)
triggerButton.MouseButton1Click:Connect(function()
	toggle("TriggerAttack", "TRIGGER ATTACK")
	if not state.TriggerAttack then
		state.TriggerTarget, state.TriggerName = nil, nil
	end
end)
stopAll.MouseButton1Click:Connect(function()
	state.AutoFarm = false
	state.BossMode = false
	state.BossHealing = false
	state.AutoBite = false
	state.AutoAttack = false
	state.TriggerAttack = false
	state.TriggerTarget, state.TriggerName = nil, nil
	state.EspQueen = false
	state.EspNest = false
	state.EspNpc = false
	state.EspHp = false
	state.EspHitbox = false
	state.Fly = false
	state.FlyUp, state.FlyDown = false, false
	state.FarmTargetName = nil
	state.Sky, state.GodMode, state.AutoHatch = false, false, false
	state.MoveNestRaid, state.Flee, state.Noclip = false, false, false
	state.DodgeOnDamage, state.EspFood, state.AutoFood = false, false, false
	shared.LogV3 = false
	local _, _, stopRoot = getQueen()
	if stopRoot then
		stopRoot.AssemblyLinearVelocity = Vector3.zero
		stopRoot.AssemblyAngularVelocity = Vector3.zero
	end
	if state.SpeedValue then
		state.SpeedValue = nil
		local _, humanoid = getQueen()
		if humanoid and state.OriginalWalkSpeed then
			humanoid.WalkSpeed = state.OriginalWalkSpeed
		end
	end
	addLog("STOP ALL")
	refreshButtons()
end)


tpNestButton.MouseButton1Click:Connect(function()
	local nestPos = findOwnNestPosition()
	if nestPos then
		teleportTo(nestPos + Vector3.new(0, 3, 0), "TP TO MY NEST")
	else
		addLog("Nest kamu belum ketemu. Pasang nest dulu, atau pakai SET SAFE.")
	end
end)

safeButton.MouseButton1Click:Connect(function()
	if state.SafePoint then
		state.SafePoint = nil
		addLog("Titik aman dihapus")
	else
		local _, _, root = getQueen()
		if root then
			state.SafePoint = root.Position + Vector3.new(0, 3, 0)
			addLog("Titik aman diset di " .. tostring(state.SafePoint))
		end
	end
	refreshButtons()
end)

espQueenButton.MouseButton1Click:Connect(function() toggle("EspQueen", "ESP QUEEN") end)
espNestButton.MouseButton1Click:Connect(function() toggle("EspNest", "ESP NEST") end)
espNpcButton.MouseButton1Click:Connect(function() toggle("EspNpc", "ESP NPC") end)
espHpButton.MouseButton1Click:Connect(function() toggle("EspHp", "ESP HP") end)
espHitboxButton.MouseButton1Click:Connect(function() toggle("EspHitbox", "ESP HITBOX") end)

speedMinus.MouseButton1Click:Connect(function()
	state.SpeedValue = math.max(12, (state.SpeedValue or 28) - 4)
	refreshButtons()
end)
speedPlus.MouseButton1Click:Connect(function()
	state.SpeedValue = math.min(64, (state.SpeedValue or 28) + 4)
	refreshButtons()
end)

flyButton.MouseButton1Click:Connect(function()
	state.Fly = not state.Fly
	if state.Fly then
		state.Sky = false
		state.SkyTargetY = nil
	end
	addLog("FLY " .. (state.Fly and "ON" or "OFF"))
	refreshButtons()
end)

logButton.MouseButton1Click:Connect(function()
	shared.LogV3 = not shared.LogV3
	addLog("LOG " .. (shared.LogV3 and "ON" or "OFF"))
	refreshButtons()
end)

-- Laporan untuk v4
local function describeFolder(folderName, limit)
	local lines = { "-- Workspace." .. folderName .. " --" }
	local folder = workspace:FindFirstChild(folderName)
	if not folder then
		table.insert(lines, "(tidak ada)")
		return lines
	end
	local shown = 0
	for _, child in ipairs(folder:GetChildren()) do
		if shown >= limit then break end
		shown += 1
		local attrs = {}
		for name, value in pairs(child:GetAttributes()) do
			table.insert(attrs, name .. "=" .. tostring(value))
		end
		local pos = ""
		if child:IsA("Model") then
			local ok, pivot = pcall(function() return child:GetPivot() end)
			if ok then pos = " pos=" .. tostring(pivot.Position) end
		elseif child:IsA("BasePart") then
			pos = " pos=" .. tostring(child.Position)
		end
		table.insert(lines, ("%s [%s] children=%d attrs={%s}%s"):format(
			child.Name, child.ClassName, #child:GetChildren(),
			table.concat(attrs, ", "), pos))
	end
	return lines
end

local function buildReport()
	local lines = {}
	local function add(text)
		if #lines < 900 then
			table.insert(lines, text)
		end
	end

	add("=== Raise an Ant Colony SCAN40 + LOG ===")
	add("PlaceId: " .. tostring(game.PlaceId))
	local _, humanoid = getQueen()
	if humanoid then
		add(("Queen HP %s/%s Dodge=%s AutoBite=%s Flee=%s EspQ=%s EspNest=%s EspNpc=%s Fly=%s Speed=%s Sky=%s NoHere=%s SafePoint=%s"):format(
			tostring(math.floor(humanoid.Health)), tostring(humanoid.MaxHealth),
			tostring(state.Dodge), tostring(state.AutoBite),
			tostring(state.Flee), tostring(state.EspQueen),
			tostring(state.EspNest), tostring(state.EspNpc),
			tostring(state.Fly), tostring(state.SpeedValue),
			tostring(state.Sky),
			tostring(shared.StopHere), tostring(state.SafePoint)))
	end

	for _, line in ipairs(describeFolder("Nests", 12)) do add(line) end
	for _, line in ipairs(describeFolder("Units", 30)) do add(line) end
	for _, line in ipairs(describeFolder("Eggs", 12)) do add(line) end
	for _, line in ipairs(describeFolder("Food", 12)) do add(line) end
	for _, line in ipairs(describeFolder("Foods", 12)) do add(line) end
	for _, line in ipairs(describeFolder("Crumbs", 12)) do add(line) end
	do
		local units = workspace:FindFirstChild("Units")
		if units then
			for _, unit in ipairs(units:GetChildren()) do
				if tonumber(unit.Name) then
					add("-- Isi NPC " .. unit.Name .. " --")
					for _, child in ipairs(unit:GetChildren()) do
						local attrs = {}
						for n, v in pairs(child:GetAttributes()) do
							table.insert(attrs, n .. "=" .. tostring(v))
						end
						add(("  %s [%s] attrs={%s}"):format(child.Name,
							child.ClassName, table.concat(attrs, ", ")))
					end
					break
				end
			end
		end
	end

	if decompile then
		add("-- Bedah script client: Bite/BuyEgg/SetOrders/Food/Quest/Nest --")
		local sources = {}
		local playerScripts = player:FindFirstChild("PlayerScripts")
		if playerScripts then
			for _, obj in ipairs(playerScripts:GetDescendants()) do
				if obj:IsA("LocalScript") or obj:IsA("ModuleScript") then
					table.insert(sources, obj)
				end
			end
		end
		local modulesRoot = ReplicatedStorage:FindFirstChild("Modules")
		if modulesRoot then
			for _, obj in ipairs(modulesRoot:GetDescendants()) do
				if obj:IsA("ModuleScript") then
					table.insert(sources, obj)
				end
			end
		end

		local keywords = { '"Bite"', '"BuyEgg"', '"Here"', '"Units"', "SetSkillLevel", "EquipSpecies", '"SetOrders"', '"SetOrder"', '"Food"', '"Quest"', '"Nest"', '"ClaimQuest"', '"Deposit"' }
		local budget, scanned = 8000, 0
		for _, scriptObj in ipairs(sources) do
			if budget <= 0 or scanned >= 160 then break end
			scanned += 1
			local ok, source = pcall(decompile, scriptObj)
			if ok and type(source) == "string" and #source > 0 then
				for _, keyword in ipairs(keywords) do
					local pos = string.find(source, keyword, 1, true)
					if pos then
						local snippet = string.sub(source,
							math.max(1, pos - 220), pos + 320)
						snippet = string.gsub(snippet, "%s+", " ")
						add(("[%s] %s ... %s ..."):format(
							keyword, scriptObj:GetFullName(), snippet))
						budget -= #snippet
					end
				end
			end
		end
		add("Scripts decompiled: " .. tostring(scanned))
	else
		add("-- Decompile tidak tersedia --")
	end

	add("-- Log terfilter --")
	for _, line in ipairs(shared.Lines) do
		add(line)
	end
	add("=== END SCAN40 ===")
	return table.concat(lines, "\n")
end

copyButton.MouseButton1Click:Connect(function()
	copyButton.Text = "MENYALIN..."
	task.spawn(function()
		local report = buildReport()
		local copied = false
		if setclipboard then
			copied = pcall(function() setclipboard(report) end)
		end
		print(report)
		copyButton.Text = copied and "COPIED" or "PRINTED"
		task.delay(2, function()
			if copyButton.Parent then
				copyButton.Text = "COPY LOG"
			end
		end)
	end)
end)

headerCopyButton.MouseButton1Click:Connect(function()
	headerCopyButton.Text = "..."
	task.spawn(function()
		local report = buildReport()
		local copied = false
		if setclipboard then
			copied = pcall(function() setclipboard(report) end)
		end
		print(report)
		headerCopyButton.Text = copied and "OK" or "LOG"
		task.delay(2, function()
			if headerCopyButton.Parent then
				headerCopyButton.Text = "COPY"
			end
		end)
	end)
end)

-- Drag panel bebas dari pegangan atas / judul, resize dari pojok kanan bawah
local dragMode = nil -- "move" atau "resize"
local dragStart = nil
local startPos = nil
local startSize = nil

local function beginDrag(mode, input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		dragMode = mode
		dragStart = input.Position
		startPos = panel.Position
		startSize = panel.Size
	end
end

dragHandle.InputBegan:Connect(function(input) beginDrag("move", input) end)
title.InputBegan:Connect(function(input) beginDrag("move", input) end)
subtitle.InputBegan:Connect(function(input) beginDrag("move", input) end)
resizeGrip.InputBegan:Connect(function(input) beginDrag("resize", input) end)

table.insert(state.Connections, UserInputService.InputChanged:Connect(function(input)
	if not dragMode then return end
	if input.UserInputType ~= Enum.UserInputType.MouseMovement
		and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	local delta = input.Position - dragStart
	local camera = workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)

	if dragMode == "move" then
		local x = math.clamp(startPos.X.Offset + delta.X, 0,
			math.max(0, viewport.X - panel.AbsoluteSize.X))
		local y = math.clamp(startPos.Y.Offset + delta.Y, 0,
			math.max(0, viewport.Y - panel.AbsoluteSize.Y))
		panel.Position = UDim2.new(0, x, 0, y)
	elseif dragMode == "resize" then
		local width = math.clamp(startSize.X.Offset + delta.X, 200, 340)
		local height = math.clamp(startSize.Y.Offset + delta.Y, 260, viewport.Y)
		panel.Size = UDim2.new(0, width, 0, height)
	end
end))

table.insert(state.Connections, UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		dragMode = nil
	end
end))

-- DODGE: deteksi ancaman dan dash menjauh sebelum gigitan mendarat
local function modelPosition(model)
	if model:IsA("BasePart") then
		return model.Position, model
	end
	local root = model:FindFirstChild("HumanoidRootPart")
		or model:FindFirstChild("Root")
		or model:FindFirstChild("Collider")
		or model.PrimaryPart
	if root then
		return root.Position, root
	end
	local ok, pivot = pcall(function() return model:GetPivot() end)
	if ok then
		return pivot.Position, nil
	end
	return nil, nil
end

local function isOwnUnit(obj)
	local mySlot = player:GetAttribute("ColonySlot")
	local attrs = obj:GetAttributes()
	if attrs.Owner == player.Name or attrs.OwnerId == player.UserId
		or attrs.UserId == player.UserId then
		return true
	end
	if mySlot ~= nil and (attrs.ColonySlot == mySlot or attrs.Slot == mySlot
		or attrs.Colony == mySlot) then
		return true
	end
	return false
end

local function threatRadius(model, fallback)
	local hitbox = model:GetAttribute("HitboxSize")
	if typeof(hitbox) == "Vector3" then
		return math.max(fallback, math.max(hitbox.X, hitbox.Z) / 2 + 3)
	end
	return fallback
end

local function collectThreats(queenPos)
	local threats = {}
	local character = player.Character
	local mySlot = player:GetAttribute("ColonySlot")

	-- Queen pemain lain
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player and other.Character then
			local pos, root = modelPosition(other.Character)
			if pos then
				table.insert(threats, {
					Name = other.Name,
					Position = pos,
					Root = root,
					Model = other.Character,
					Radius = 4.5,
					Target = other,
				})
			end
		end
	end

	-- Workspace.Units: Colony1..7(+Near) wadah semut per koloni,
	-- model bernama angka adalah NPC / boss
	local units = workspace:FindFirstChild("Units")
	if units then
		for _, unit in ipairs(units:GetChildren()) do
			local slot = tonumber(string.match(unit.Name, "^Colony(%d+)"))
			if slot then
				if slot ~= mySlot then
					for _, ant in ipairs(unit:GetChildren()) do
						local pos, root = modelPosition(ant)
						if pos then
							table.insert(threats, {
								Name = ("Colony%d:%s"):format(slot, ant.Name),
								Position = pos,
								Root = root,
								Model = ant,
								Radius = threatRadius(ant, 4),
								Target = tonumber(ant.Name) or ant,
							})
						end
					end
				end
			elseif not isOwnUnit(unit) then
				local pos, root = modelPosition(unit)
				if pos then
					table.insert(threats, {
						Name = "NPC:" .. unit.Name,
						Position = pos,
						Root = root,
						Model = unit,
						Radius = threatRadius(unit, 4.5),
						Target = tonumber(unit.Name) or unit,
					})
				end
			end
		end
	end

	-- Model ber-Humanoid lain di workspace (NPC / boss di luar Units)
	for _, obj in ipairs(workspace:GetChildren()) do
		if obj:IsA("Model") and obj ~= character
			and not Players:GetPlayerFromCharacter(obj) then
			if obj:FindFirstChildOfClass("Humanoid") and not isOwnUnit(obj) then
				local pos, root = modelPosition(obj)
				if pos then
					table.insert(threats, {
						Name = "NPC:" .. obj.Name,
						Position = pos,
						Root = root,
						Model = obj,
						Radius = threatRadius(obj, 4.5),
						Target = tonumber(obj.Name) or obj,
					})
				end
			end
		end
	end

	return threats
end

local function tryDodge()
	if os.clock() - state.LastDodge < 0.45 then return end
	if os.clock() - state.LastThreatScan < 0.05 then return end
	state.LastThreatScan = os.clock()

	local _, humanoid, root = getQueen()
	if not humanoid or not root or humanoid.Health <= 0 then return end
	local queenPos = root.Position

	local nearest, nearestDist, nearestScore = nil, math.huge, math.huge
	for _, threat in ipairs(collectThreats(queenPos)) do
		-- Saat farm, mob target memang didekati: jangan dodge darinya,
		-- dodge teleport inilah yang membuat queen terlihat blink
		if state.AutoFarm and state.FarmTargetName
			and threat.Name == "NPC:" .. tostring(state.FarmTargetName) then
			continue
		end
		local delta = queenPos - threat.Position
		local flatDist = Vector3.new(delta.X, 0, delta.Z).Magnitude
		local heightDiff = math.abs(delta.Y)
		local score = flatDist - (threat.Radius or 4.5)
		if heightDiff < 8 and score < nearestScore then
			nearest, nearestDist, nearestScore = threat, flatDist, score
		end
	end
	if not nearest then return end

	-- Kapan harus dodge:
	--  * musuh sudah sangat dekat (< 4.5 stud, di dalam jarak gigit 1.5-2.5
	--    plus margin rewind server), atau
	--  * attribute BiteAt menunjukkan gigitan mendarat < 0.45 detik lagi
	--    dan musuh dalam 9 stud, atau
	--  * musuh bergerak cepat ke arah queen dari jarak < 9 stud
	local radius = nearest.Radius or 4.5
	local shouldDodge = nearestDist < radius
	local reason = "musuh terlalu dekat"

	if not shouldDodge and nearest.Model then
		local biteAt = nearest.Model:GetAttribute("BiteAt")
		if type(biteAt) == "number" then
			local untilBite = biteAt - os.time()
			if untilBite > -0.1 and untilBite < 0.45 and nearestDist < radius + 4.5 then
				shouldDodge = true
				reason = "BiteAt mau mendarat"
			end
		end
	end

	if not shouldDodge and nearest.Root and nearestDist < radius + 4.5 then
		local velocity = nearest.Root.AssemblyLinearVelocity
		local toQueen = (queenPos - nearest.Position)
		if toQueen.Magnitude > 0 then
			local approachSpeed = velocity:Dot(toQueen.Unit)
			if approachSpeed > 8 then
				shouldDodge = true
				reason = "musuh menerjang"
			end
		end
	end

	if not shouldDodge then return end

	state.LastDodge = os.clock()
	state.DodgeSide = -state.DodgeSide

	local away = queenPos - nearest.Position
	away = Vector3.new(away.X, 0, away.Z)
	if away.Magnitude < 0.1 then
		away = -root.CFrame.LookVector
		away = Vector3.new(away.X, 0, away.Z)
	end
	away = away.Unit
	local side = Vector3.new(-away.Z, 0, away.X) * state.DodgeSide
	-- Dodge selalu dash kecepatan (gerakan halus terlihat),
	-- tidak pernah teleport/blink
	local dashDir = (away + side * 0.7).Unit
	root.AssemblyLinearVelocity = dashDir * 34 + Vector3.new(0, 2, 0)
	addLog(("DODGE (dash) dari %s"):format(nearest.Name))
end


-- AUTOBITE: gigit NPC terdekat memakai format CombatController.
-- Sama seperti Auto Attack, queen/pasukan pemain tidak pernah
-- diserang otomatis (netral/sekutu tidak punya tanda terbaca);
-- pemain hanya diserang lewat Trigger Attack dari gigitan manual.
local function tryAutoBite()
	if not networkerEvent then return end
	if os.clock() - state.LastAutoBite < 0.85 then return end
	if os.clock() - state.LastAutoBiteScan < 0.15 then return end
	state.LastAutoBiteScan = os.clock()

	local _, humanoid, root = getQueen()
	if not humanoid or not root or humanoid.Health <= 0 then return end
	local queenPos = root.Position

	local nearest, nearestDist = nil, math.huge
	for _, threat in ipairs(collectThreats(queenPos)) do
		if type(threat.Target) == "number"
			and string.match(threat.Name, "^NPC:") then
			local delta = queenPos - threat.Position
			local flatDist = Vector3.new(delta.X, 0, delta.Z).Magnitude
			if math.abs(delta.Y) < 8 and flatDist < nearestDist then
				nearest, nearestDist = threat, flatDist
			end
		end
	end

	if nearest and nearestDist < 9 and nearest.Target ~= nil then
		state.LastAutoBite = os.clock()
		state.ScriptBiting = true
		pcall(function() networkerEvent:FireServer("Bite", true, nearest.Target, nearest.Position) end)
		state.ScriptBiting = false
		if shared.LogV3 then
			addLog(("AUTOBITE %s target=%s jarak=%.1f"):format(
				nearest.Name, tostring(nearest.Target), nearestDist))
		end
	end
end


local function isAllyPlayer(other)
	if other.Team and player.Team and other.Team == player.Team then return true end
	for _, attr in ipairs({ "Ally", "Allied", "Diplomacy", "Relation", "GroupId", "InGroup" }) do
		local mine, theirs = player:GetAttribute(attr), other:GetAttribute(attr)
		if mine ~= nil and theirs ~= nil and mine == theirs
			and mine ~= false and mine ~= "" then
			return true
		end
	end
	return false
end

-- Auto Attack: hanya menggigit saat queen di dalam hitbox NPC/musuh,
-- tidak menyerang koloni sendiri, sekutu, atau pihak netral
local function tryAutoAttack()
	if not networkerEvent then return end
	if os.clock() - state.LastAutoAttack < 0.85 then return end
	local _, humanoid, root = getQueen()
	if not humanoid or not root or humanoid.Health <= 0 then return end
	local queenPos = root.Position
	local nearest, nearestDist = nil, math.huge
	for _, threat in ipairs(collectThreats(queenPos)) do
		-- Hanya NPC angka: queen/pasukan pemain (netral, sekutu, musuh)
		-- tidak pernah diserang otomatis
		if type(threat.Target) ~= "number"
			or not string.match(threat.Name, "^NPC:")
			or string.find(string.lower(npcSpeciesName(threat.Model)), "assassin") then
			-- lewati
		else
			local delta = queenPos - threat.Position
			local flatDist = Vector3.new(delta.X, 0, delta.Z).Magnitude
			local hitbox = (threat.Radius or 4.5) + 2
			if math.abs(delta.Y) < 8 and flatDist <= hitbox
				and flatDist < nearestDist then
				nearest, nearestDist = threat, flatDist
			end
		end
	end
	if nearest and nearest.Target ~= nil then
		state.LastAutoAttack = os.clock()
		state.ScriptBiting = true
		pcall(function() networkerEvent:FireServer("Bite", true, nearest.Target, nearest.Position) end)
		state.ScriptBiting = false
		if shared.LogV3 then
			addLog(("AUTO ATTACK %s jarak=%.1f"):format(nearest.Name, nearestDist))
		end
	end
end

-- Trigger Attack: kamu gigit 1x manual, script melanjutkan menyerang
-- target yang sama otomatis (termasuk pemain, karena kamu yang memulai)
local function tryTriggerAttack()
	if not state.TriggerAttack or not state.TriggerTarget then return end
	if os.clock() - (state.LastTriggerScan or 0) < 0.1 then return end
	state.LastTriggerScan = os.clock()
	if not networkerEvent then return end
	if os.clock() - state.LastTriggerBite < 0.85 then return end
	local _, humanoid, root = getQueen()
	if not humanoid or not root or humanoid.Health <= 0 then return end
	local queenPos = root.Position
	for _, threat in ipairs(collectThreats(queenPos)) do
		if threat.Target == state.TriggerTarget then
			local delta = queenPos - threat.Position
			local flatDist = Vector3.new(delta.X, 0, delta.Z).Magnitude
			if flatDist > 30 then
				state.TriggerTarget, state.TriggerName = nil, nil
				addLog("TRIGGER lepas: target terlalu jauh")
				return
			end
			if math.abs(delta.Y) < 8 and flatDist <= (threat.Radius or 4.5) + 6 then
				state.LastTriggerBite = os.clock()
				state.ScriptBiting = true
				pcall(function() networkerEvent:FireServer("Bite", true, threat.Target, threat.Position) end)
				state.ScriptBiting = false
			end
			return
		end
	end
	-- target sudah tidak ada (mati/hilang)
	state.TriggerTarget, state.TriggerName = nil, nil
end

-- Tangkap gigitan manualmu lewat hook FireServer "Bite"
do
	pcall(function()
	local ok, mt = pcall(getrawmetatable, game)
	if ok and mt and mt.__namecall and newcclosure and setreadonly then
		local oldNamecall = mt.__namecall
		pcall(setreadonly, mt, false)
		mt.__namecall = newcclosure(function(self, ...)
			local args = { ... }
			if getnamecallmethod() == "FireServer"
				and self == networkerEvent
				and args[1] == "Bite" and args[3] ~= nil
				and not state.ScriptBiting and state.TriggerAttack
				and not state.Ended and not state.Destroyed then
				state.TriggerTarget = args[3]
				state.TriggerName = tostring(args[3])
				addLog("TRIGGER terkunci ke " .. state.TriggerName)
			end
			return oldNamecall(self, ...)
		end)
		pcall(setreadonly, mt, true)
	end
	end)
end

-- ESP: highlight + label tembus dinding
local function clearEspFor(model)
	local esp = state.EspObjects[model]
	if esp then
		for _, obj in ipairs(esp) do
			pcall(function() obj:Destroy() end)
		end
		state.EspObjects[model] = nil
	end
end


local function npcSpeciesName(model)
	if not model then return "NPC" end
	for _, attr in ipairs({ "Species", "Type", "Kind", "BugType", "DisplayName", "MobName" }) do
		local value = model:GetAttribute(attr)
		if type(value) == "string" and value ~= "" then
			return value
		end
	end
	local label = model:FindFirstChild("CreatureLabel")
	if label then
		for _, desc in ipairs(label:GetDescendants()) do
			if desc:IsA("TextLabel") and desc.Text ~= "" then
				return desc.Text
			end
		end
	end
	for _, child in ipairs(model:GetChildren()) do
		local value = child:GetAttribute("Species")
		if type(value) == "string" and value ~= "" then
			return value
		end
	end
	-- Belum ada nama jenis: kelas ukuran dari hitbox
	local hitbox = model:GetAttribute("HitboxSize")
	if typeof(hitbox) == "Vector3" then
		local size = math.max(hitbox.X, hitbox.Z)
		if size > 7 then return "BOSS" end
		if size > 5 then return "Bug Besar" end
		if size > 3 then return "Bug Sedang" end
		return "Bug Kecil"
	end
	return "NPC"
end

local function refreshEsp()
	if os.clock() - state.LastEspRefresh < 0.5 then return end
	state.LastEspRefresh = os.clock()

	local _, _, root = getQueen()
	local queenPos = root and root.Position or Vector3.zero
	local desired = {}

	local function want(model, color, label, hitbox)
		if model and model.Parent then
			desired[model] = { Color = color, Label = label, Hitbox = hitbox }
		end
	end

	if state.EspQueen then
		for _, other in ipairs(Players:GetPlayers()) do
			if other ~= player and other.Character then
				local hum = other.Character:FindFirstChildOfClass("Humanoid")
				local species = other.Character:GetAttribute("Species") or "?"
				local hp = hum and math.floor(hum.Health) or 0
				want(other.Character, Color3.fromRGB(60, 140, 255),
					("%s [%s] HP %d"):format(other.Name, tostring(species), hp))
			end
		end
	end

	if state.EspNest then
		local nests = workspace:FindFirstChild("Nests")
		if nests then
			for _, nest in ipairs(nests:GetChildren()) do
				local owner = nest:GetAttribute("OwnerName") or "?"
				local mine = nest:GetAttribute("OwnerId") == player.UserId or owner == player.Name
				want(nest,
					mine and Color3.fromRGB(80, 255, 120) or Color3.fromRGB(255, 190, 60),
					"Nest: " .. tostring(owner))
			end
		end
	end

	if state.EspNpc or state.EspHitbox then
		for _, threat in ipairs(collectThreats(queenPos)) do
			local dist = (threat.Position - queenPos).Magnitude
			-- Hanya mob NPC asli (nama angka di Workspace.Units),
			-- bukan pasukan colony pemain lain
			if dist < 250 and threat.Model
				and string.sub(threat.Name, 1, 4) == "NPC:" then
				local hb = threat.Model:GetAttribute("HitboxSize")
				want(threat.Model, Color3.fromRGB(255, 140, 40),
					npcSpeciesName(threat.Model) .. " " .. threat.Name,
					state.EspHitbox and typeof(hb) == "Vector3" and hb or nil)
			end
		end
	end

	if state.EspFood then
		for _, food in ipairs(collectFood()) do
			local dist = (food.Position - queenPos).Magnitude
			if dist < 300 then
				want(food.Model, Color3.fromRGB(120, 255, 140), "Food: " .. food.Name)
			end
		end
	end

	-- Hapus yang tidak lagi diinginkan
	for model in pairs(state.EspObjects) do
		if not desired[model] then
			clearEspFor(model)
		end
	end

	-- Tambah / perbarui label jarak
	for model, info in pairs(desired) do
		local pos = modelPosition(model)
		local dist = pos and math.floor((pos - queenPos).Magnitude) or 0
		local text = ("%s (%dm)"):format(info.Label, dist)

		local esp = state.EspObjects[model]
		if not esp then
			local highlight = Instance.new("Highlight")
			highlight.Name = "StoneeEsp"
			highlight.FillColor = info.Color
			highlight.OutlineColor = info.Color
			highlight.FillTransparency = 0.65
			highlight.OutlineTransparency = 0
			highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			highlight.Adornee = model
			highlight.Parent = gui

			local billboard = Instance.new("BillboardGui")
			billboard.Name = "StoneeEspLabel"
			billboard.Size = UDim2.new(0, 160, 0, 30)
			billboard.StudsOffset = Vector3.new(0, 3.5, 0)
			billboard.AlwaysOnTop = true
			billboard.Adornee = model
			billboard.Parent = gui

			local label = Instance.new("TextLabel")
			label.Name = "Text"
			label.Size = UDim2.new(1, 0, 1, 0)
			label.BackgroundTransparency = 1
			label.TextColor3 = info.Color
			label.Font = Enum.Font.GothamBold
			label.TextSize = 13
			label.TextStrokeTransparency = 0.3
			label.Text = text
			label.Parent = billboard

			local objects = { highlight, billboard }
			if info.Hitbox then
				local rootPart = model:FindFirstChild("Root")
					or model:FindFirstChild("HumanoidRootPart")
					or model.PrimaryPart
				if rootPart then
					local box = Instance.new("BoxHandleAdornment")
					box.Name = "StoneeHitbox"
					box.Size = info.Hitbox
					box.Color3 = Color3.fromRGB(255, 60, 60)
					box.Transparency = 0.55
					box.AlwaysOnTop = true
					box.ZIndex = 5
					box.Adornee = rootPart
					box.Parent = gui
					table.insert(objects, box)
				end
			end
			state.EspObjects[model] = objects
		else
			local billboard = esp[2]
			local label = billboard and billboard:FindFirstChild("Text")
			if label then
				label.Text = text
			end
			-- Kotak hitbox harus ikut toggle walau ESP NPC sudah
			-- menyala duluan: buat kalau belum ada, hapus kalau
			-- ESP HITBOX dimatikan tapi ESP NPC masih menyala.
			local box = esp[3]
			if info.Hitbox and not box then
				local rootPart = model:FindFirstChild("Root")
					or model:FindFirstChild("HumanoidRootPart")
					or model.PrimaryPart
				if rootPart then
					box = Instance.new("BoxHandleAdornment")
					box.Name = "StoneeHitbox"
					box.Size = info.Hitbox
					box.Color3 = Color3.fromRGB(255, 210, 60)
					box.Transparency = 0.55
					box.AlwaysOnTop = true
					box.ZIndex = 5
					box.Adornee = rootPart
					box.Parent = gui
					esp[3] = box
				end
			elseif not info.Hitbox and box then
				box:Destroy()
				esp[3] = nil
				box = nil
			end
			-- Warna kotak: merah = queen di dalam hitbox (kena damage),
			-- hijau = di luar hitbox tapi masih jarak gigit, kuning = jauh
			if box and info.Hitbox and pos then
				local radius = math.max(info.Hitbox.X, info.Hitbox.Z) / 2
				if dist <= radius + 1 then
					box.Color3 = Color3.fromRGB(255, 60, 60)
					if label then label.Text = text .. " [DI DALAM - KENA]" end
				elseif dist <= radius + 7 then
					box.Color3 = Color3.fromRGB(80, 255, 120)
					if label then label.Text = text .. " [JARAK GIGIT AMAN]" end
				else
					box.Color3 = Color3.fromRGB(255, 210, 60)
				end
			end
		end
	end
end



-- Fitur v16: Auto Food, ESP Food, pasukan, Anti AFK, quest, raid
function collectFood()
	local foods = {}
	local seen = {}
	local function consider(obj)
		if seen[obj] then return end
		seen[obj] = true
		local pos = modelPosition(obj)
		if pos then
			table.insert(foods, { Model = obj, Name = obj.Name, Position = pos })
		end
	end
	for _, folderName in ipairs({ "Food", "Foods", "Crumbs", "FoodItems", "Pickups" }) do
		local folder = workspace:FindFirstChild(folderName)
		if folder then
			for _, child in ipairs(folder:GetChildren()) do
				consider(child)
			end
		end
	end
	-- FoodPickup terkubur di bawah tanah (cara Naturo): pindai semua turunan
	for _, obj in ipairs(workspace:GetDescendants()) do
		if string.find(obj.Name, "FoodPickup", 1, true)
			and (obj:IsA("BasePart") or obj:IsA("Model")) then
			consider(obj)
		end
	end
	return foods
end

local function flyToward(root, targetPos, speed)
	local delta = targetPos - root.Position
	local dist = delta.Magnitude
	if dist < 0.5 then
		root.AssemblyLinearVelocity = Vector3.zero
		return dist
	end
	root.AssemblyLinearVelocity = delta.Unit * math.min(speed, dist * 4)
	return dist
end

local function tryAutoFood()
	if os.clock() - state.LastFoodTick < 0.05 then return end
	state.LastFoodTick = os.clock()
	local character, humanoid, root = getQueen()
	if not humanoid or not root or humanoid.Health <= 0 then return end
	-- noclip supaya bisa menembus tanah seperti Naturo
	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") then part.CanCollide = false end
	end
	humanoid.AutoRotate = false
	if state.FoodPhase == "setor" then
		local nestPos = findOwnNestPosition()
		if nestPos then
			local target = nestPos + Vector3.new(0, -3, 0)
			if flyToward(root, target, 40) < 6 then
				if os.clock() - (state.FoodWaitAt or 0) > 2 then
					state.FoodPhase = "cari"
					addLog("AUTO FOOD: setor selesai, cari FoodPickup lagi")
				end
			else
				state.FoodWaitAt = os.clock()
			end
			return
		end
		state.FoodPhase = "cari"
	end
	local nearest, nearestDist = nil, math.huge
	for _, food in ipairs(collectFood()) do
		local dist = (food.Position - root.Position).Magnitude
		if dist < nearestDist then
			nearest, nearestDist = food, dist
		end
	end
	if not nearest then
		if os.clock() - (state.FindFoodAt or 0) > 5 then
			state.FindFoodAt = os.clock()
			pcall(function() networkerEvent:FireServer("FindFood", false) end)
			pcall(function() networkerFunction:InvokeServer("FindFood", false) end)
			addLog("AUTO FOOD: picu FindFood (CARI MAKANAN)")
		end
		if os.clock() - (state.FoodNoneLogAt or 0) > 10 then
			state.FoodNoneLogAt = os.clock()
			addLog("AUTO FOOD: tidak ada FoodPickup ditemukan")
		end
		return
	end
	if flyToward(root, nearest.Position, 40) < 5 then
		if os.clock() - (state.FoodWaitAt or 0) > 1.5 then
			state.FoodPhase = "setor"
			addLog("AUTO FOOD: ambil FoodPickup, antar ke nest")
		end
	else
		state.FoodWaitAt = os.clock()
	end
end

local function tryArmyOrders()
	if os.clock() - state.LastOrders < 5 then return end
	state.LastOrders = os.clock()
	if not networkerEvent then return end
	-- Format tebakan dari ColonyStateController.SetOrders({[caste]=order});
	-- LOG akan memperlihatkan format aslinya untuk diperbaiki
	pcall(function()
		networkerEvent:FireServer("SetOrders", false, {
			Worker = "Gather",
			Major = "Attack",
			Third = "Guard",
			Drone = "Guard",
		})
	end)
end

local function tryAntiAfk()
	if os.clock() - state.LastAfk < 60 then return end
	state.LastAfk = os.clock()
	local _, humanoid = getQueen()
	if humanoid and humanoid.Health > 0 then
		pcall(function() humanoid.Jump = true end)
	end
	local vu = game:GetService("VirtualUser")
	pcall(function()
		vu:CaptureController()
		vu:ClickButton2(Vector2.new(0, 0))
	end)
end

local function tryAutoQuest()
	if os.clock() - state.LastQuest < 10 then return end
	state.LastQuest = os.clock()
	if networkerFunction then
		task.spawn(function()
			pcall(function()
				networkerFunction:InvokeServer("ClaimQuest", false)
			end)
		end)
	end
end

local function tryMoveNestRaid()
	if os.clock() - state.LastRaidCheck < 2 then return end
	state.LastRaidCheck = os.clock()
	local nestPos = findOwnNestPosition()
	if not nestPos then return end
	local _, _, root = getQueen()
	if not root then return end
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player and other.Character then
			local otherRoot = other.Character:FindFirstChild("HumanoidRootPart")
			if otherRoot
				and (otherRoot.Position - nestPos).Magnitude < 40
				and (root.Position - nestPos).Magnitude > 60 then
				addLog("RAID terdeteksi dekat nest oleh " .. other.Name
					.. ", queen pulang ke nest")
				teleportTo(nestPos + Vector3.new(0, 3, 0), "PULANG RAID")
				return
			end
		end
	end
end


-- GODMODE: damage ditentukan server, jadi HP tidak bisa dikunci.
-- Yang bisa: queen melayang 12 stud di atas musuh terdekat,
-- di luar jangkauan gigit mob darat, sambil tetap bisa menggigit.
local function tryGodMode()
	local _, humanoid, root = getQueen()
	if not humanoid or not root or humanoid.Health <= 0 then return end
	local queenPos = root.Position
	local nearest, nearestDist = nil, math.huge
	for _, threat in ipairs(collectThreats(queenPos)) do
		local dist = (threat.Position - queenPos).Magnitude
		if dist < nearestDist then
			nearest, nearestDist = threat, dist
		end
	end
	if nearest and nearestDist < 35 then
		local targetY = nearest.Position.Y + 12
		local dy = targetY - queenPos.Y
		local move = humanoid.MoveDirection
		root.AssemblyLinearVelocity = Vector3.new(
			move.X * 16, math.clamp(dy * 3, -10, 30), move.Z * 16)
	end
end

-- DNA AUTO-FARM + AUTO-HATCH + status pill
local function isBossThreat(threat)
	if not threat.Model then return false end
	local hitbox = threat.Model:GetAttribute("HitboxSize")
	if typeof(hitbox) == "Vector3" then
		return math.max(hitbox.X, hitbox.Z) > 7
	end
	return false
end

local function playerNearPosition(pos, radius)
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player and other.Character then
			local otherPos = modelPosition(other.Character)
			if otherPos and (otherPos - pos).Magnitude <= radius then
				return other
			end
		end
	end
	return nil
end

local function nearestNpcMob(queenPos)
	local nearest, nearestDist = nil, math.huge
	for _, threat in ipairs(collectThreats(queenPos)) do
		if string.sub(threat.Name, 1, 4) == "NPC:"
			and type(threat.Target) == "number" then
			local species = npcSpeciesName(threat.Model)
			if not (state.SkipBoss and isBossThreat(threat))
				and not string.find(string.lower(species), "assassin") then
				local dist = (threat.Position - queenPos).Magnitude
				if dist <= 300 and dist < nearestDist
					and not playerNearPosition(threat.Position, 70) then
					nearest, nearestDist = threat, dist
				end
			end
		end
	end
	return nearest, nearestDist
end

-- BOSS GODMODE: riset dari log lama menunjukkan HP dihitung server,
-- jadi kebal sejati tidak ada. Yang bisa: queen melayang jauh di
-- belakang+atas boss (di luar jangkauan gigitannya) sambil bite spam,
-- dan mundur heal otomatis kalau HP turun.
local function tryBossMode()
	if not networkerEvent then return end
	local _, humanoid, root = getQueen()
	if not humanoid or not root or humanoid.Health <= 0 then return end
	local hpFrac = humanoid.Health / humanoid.MaxHealth
	if hpFrac < 0.45 then state.BossHealing = true end
	if state.BossHealing then
		if hpFrac > 0.9 then
			state.BossHealing = false
		else
			local safe = state.SafePoint or (root.Position + Vector3.new(0, 80, 0))
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.new(safe + Vector3.new(0, 30, 0))
			return
		end
	end
	local boss, bossDist = nil, math.huge
	for _, threat in ipairs(collectThreats(root.Position)) do
		if string.sub(threat.Name, 1, 4) == "NPC:"
			and type(threat.Target) == "number"
			and isBossThreat(threat) then
			local dist = (threat.Position - root.Position).Magnitude
			if dist <= 400 and dist < bossDist then
				boss, bossDist = threat, dist
			end
		end
	end
	if not boss then return end
	-- Anti-damage: queen blink bergantian antara belakang-atas dan
	-- bawah tanah di bawah boss tiap 0,12 dtk, lebih cepat dari tick
	-- simulasi server (~11x/dtk), jadi gigitan boss sulit mengunci
	-- posisi queen. Bite tetap dikirim tiap posisi.
	state.BossFlip = not state.BossFlip
	local behind = Vector3.new(0, 18, 0)
	if boss.Root then
		local look = boss.Root.CFrame.LookVector
		look = Vector3.new(look.X, 0, look.Z)
		if look.Magnitude > 0.1 then
			behind = -look.Unit * 14 + Vector3.new(0, 18, 0)
		end
	end
	local spot = state.BossFlip and (boss.Position + behind)
		or (boss.Position + Vector3.new(0, -14, 0))
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.lookAt(spot, boss.Position)
	if os.clock() - state.LastBossBite >= state.BiteInterval then
		state.LastBossBite = os.clock()
		state.ScriptBiting = true
		pcall(function() networkerEvent:FireServer("Bite", true, boss.Target, boss.Position) end)
		state.ScriptBiting = false
	end
end

local function tryAutoFarm()
	if not networkerEvent then return end
	if os.clock() - state.LastFarmTick < 0.05 then return end
	state.LastFarmTick = os.clock()
	local _, humanoid, root = getQueen()
	if not humanoid or not root or humanoid.Health <= 0 then return end
	local mob, dist = nearestNpcMob(root.Position)
	if state.FarmTargetName and mob and mob.Name ~= state.FarmTargetName then
		for _, threat in ipairs(collectThreats(root.Position)) do
			if threat.Name == "NPC:" .. tostring(state.FarmTargetName)
				and type(threat.Target) == "number" then
				local d = (threat.Position - root.Position).Magnitude
				if d <= 300 and not playerNearPosition(threat.Position, 70) then
					mob, dist = threat, d
				elseif playerNearPosition(threat.Position, 70) then
					addLog("FARM hindar: player dekat mob, pindah target")
					state.FarmTargetName = nil
				end
				break
			end
		end
	end
	if not mob then
		state.FarmTargetName = nil
		return
	end
	state.FarmTargetName = mob.Name
	-- Queen tetap di belakang mob (tidak mengorbit) sambil
	-- menggigit terus (Bite Speed 0.12)
	local behind = Vector3.new(0, 1, 0)
	if mob.Root then
		local look = mob.Root.CFrame.LookVector
		look = Vector3.new(look.X, 0, look.Z)
		if look.Magnitude > 0.1 then
			behind = -look.Unit * state.StrikeDist + Vector3.new(0, 1, 0)
		end
	end
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = CFrame.lookAt(mob.Position + behind, mob.Position)
	if os.clock() - state.LastFarmBite >= state.BiteInterval then
		state.LastFarmBite = os.clock()
		state.ScriptBiting = true
		pcall(function() networkerEvent:FireServer("Bite", true, mob.Target, mob.Position) end)
		state.ScriptBiting = false
	end
end

local function tryAutoHatch()
	if not networkerEvent then return end
	if os.clock() - state.LastHatch < 1 then return end

	local _, humanoid, root = getQueen()
	if not humanoid or not root or humanoid.Health <= 0 then return end

	local nestPos = findOwnNestPosition()
	if nestPos and (root.Position - nestPos).Magnitude > 20 then
		if os.clock() - state.LastNestTp > 5 then
			state.LastNestTp = os.clock()
			teleportTo(nestPos + Vector3.new(0, 3, 0), "AUTO-HATCH ke nest")
		end
		return
	end

	state.LastHatch = os.clock()
	local order = { state.PrimaryEgg }
	for _, caste in ipairs({ "Worker", "Major", "Drone" }) do
		if caste ~= state.PrimaryEgg then
			table.insert(order, caste)
		end
	end
	local backupEnabled = {
		Worker = state.BackupWorker,
		Major = state.BackupMajor,
		Drone = state.BackupDrone,
	}
	for _, caste in ipairs(order) do
		if caste == state.PrimaryEgg or backupEnabled[caste] then
			-- Format asli dari ColonyStateController:
			-- invoke("BuyEgg", false, caste), drone = "Third"
			local casteId = caste == "Drone" and "Third" or caste
			if networkerFunction then
				task.spawn(function()
					local ok, success, message = pcall(function()
						return networkerFunction:InvokeServer("BuyEgg", false, casteId)
					end)
					if shared.LogV3 then
						addLog(("AUTO-HATCH BuyEgg %s -> ok=%s success=%s %s"):format(
							casteId, tostring(ok), tostring(success), tostring(message)))
					end
				end)
			end
			-- Satu telur per detik, urutan prioritas dari primary
			break
		end
	end
end

local function dashAwayFromNearest(reason)
	if os.clock() - state.LastDodge < 0.45 then return end
	local _, humanoid, root = getQueen()
	if not humanoid or not root or humanoid.Health <= 0 then return end
	local queenPos = root.Position

	local nearest, nearestDist = nil, math.huge
	for _, threat in ipairs(collectThreats(queenPos)) do
		local dist = (threat.Position - queenPos).Magnitude
		if dist < nearestDist then
			nearest, nearestDist = threat, dist
		end
	end
	if not nearest then return end

	state.LastDodge = os.clock()
	state.DodgeSide = -state.DodgeSide
	local away = queenPos - nearest.Position
	away = Vector3.new(away.X, 0, away.Z)
	if away.Magnitude < 0.1 then
		away = Vector3.new(1, 0, 0)
	end
	away = away.Unit
	local side = Vector3.new(-away.Z, 0, away.X) * state.DodgeSide
	if state.AutoFarm then
		-- Saat farm, posisi tempur halus yang menjaga jarak;
		-- dash tambahan hanya terasa blink
		return
	end
	local dashDir = (away + side * 0.7).Unit
	root.AssemblyLinearVelocity = dashDir * 28 + Vector3.new(0, 2, 0)
	addLog(("DODGE ON DAMAGE (dash) dari %s"):format(nearest.Name))
end

local lastStatusUpdate = 0
local function updateStatusPill()
	if os.clock() - lastStatusUpdate < 0.25 then return end
	lastStatusUpdate = os.clock()

	local _, humanoid, root = getQueen()
	local hp = humanoid and math.floor(humanoid.Health) or 0
	local maxHp = humanoid and math.floor(humanoid.MaxHealth) or 0
	local speed = state.SpeedValue or 28

	if state.AutoFarm then
		statusDot.BackgroundColor3 = Color3.fromRGB(60, 230, 110)
		statusText.Text = ("HP %d/%d"):format(hp, maxHp)
	elseif state.AutoHatch then
		statusDot.BackgroundColor3 = Color3.fromRGB(80, 160, 255)
		statusText.Text = ("LAYING %s EGG • HP %d/%d"):format(
			string.upper(state.PrimaryEgg), hp, maxHp)
	else
		statusDot.BackgroundColor3 = Color3.fromRGB(220, 60, 60)
		local mobs = 0
		if root then
			local mob = nearestNpcMob(root.Position)
			mobs = mob and 1 or 0
		end
		statusText.Text = ("SPEED: %d | MOBS: %d")
			:format(speed, mobs)
	end
end

-- Pantau HP asli + FLEE + SKY
local function bindHealth()
	local _, humanoid = getQueen()
	if not humanoid then return end
	state.LastHealth = humanoid.Health
	table.insert(state.Connections, humanoid.HealthChanged:Connect(function(newHealth)
		refreshHp()
		if shared.LogV3 and state.LastHealth then
			local delta = newHealth - state.LastHealth
			if math.abs(delta) >= 0.5 then
				addLog(("HP %d -> %d (%+.1f)"):format(
					math.floor(state.LastHealth), math.floor(newHealth), delta))
			end
		end
		if state.DodgeOnDamage and state.LastHealth
			and newHealth < state.LastHealth - 0.5 and newHealth > 0 then
			dashAwayFromNearest("HP turun")
		end
		state.LastHealth = newHealth
		if state.Flee and newHealth > 0
			and newHealth < humanoid.MaxHealth * 0.5 then
			doFlee()
		end
	end))
	table.insert(state.Connections, humanoid.Died:Connect(function()
		addLog("QUEEN DIED")
		refreshHp()
	end))
end

table.insert(state.Connections, RunService.Heartbeat:Connect(function()
	if state.Destroyed then return end
	refreshHp()

	if state.Sky and state.SkyTargetY then
		local _, humanoid, root = getQueen()
		if humanoid and root then
			local move = humanoid.MoveDirection
			local dy = state.SkyTargetY - root.Position.Y
			root.AssemblyLinearVelocity = Vector3.new(
				move.X * 18,
				math.clamp(dy * 2, -12, 24),
				move.Z * 18)
		end
	end

	if state.GodMode then
		tryGodMode()
	end

	if state.Ended then return end
	tryTriggerAttack()
	if state.AutoAttack then
		tryAutoAttack()
	end
	if state.BossMode then
		tryBossMode()
	elseif state.AutoFarm then
		tryAutoFarm()
	end
	if state.AutoBite then
		tryAutoBite()
	end

	if state.AutoHatch then
		tryAutoHatch()
	end

	
	
	
	
	if state.MoveNestRaid then tryMoveNestRaid() end

	updateStatusPill()

	if state.EspQueen or state.EspNest or state.EspNpc or state.EspFood or state.EspHitbox then
		refreshEsp()
	elseif next(state.EspObjects) ~= nil then
		for model in pairs(state.EspObjects) do
			clearEspFor(model)
		end
	end

	if state.Fly then
		local _, humanoid, root = getQueen()
		if humanoid and root then
			local move = humanoid.MoveDirection
			local vertical = (state.FlyUp and 26 or 0) - (state.FlyDown and 26 or 0)
			root.AssemblyLinearVelocity = Vector3.new(
				move.X * 34, vertical, move.Z * 34)
		end
	end

	if state.SpeedValue then
		local _, humanoid = getQueen()
		if humanoid and humanoid.WalkSpeed ~= state.SpeedValue then
			humanoid.WalkSpeed = state.SpeedValue
		end
	end

	if state.Flee then
		local _, humanoid = getQueen()
		if humanoid and humanoid.Health > 0
			and humanoid.Health < humanoid.MaxHealth * 0.5 then
			doFlee()
		end
	end
end))

table.insert(state.Connections, RunService.Stepped:Connect(function()
	if state.Destroyed or not state.Noclip then return end
	local character = player.Character
	if not character then return end
	for _, obj in ipairs(character:GetDescendants()) do
		if obj:IsA("BasePart") then
			if state.NoclipOriginals[obj] == nil then
				state.NoclipOriginals[obj] = obj.CanCollide
			end
			obj.CanCollide = false
		end
	end
end))

table.insert(state.Connections, player.CharacterAdded:Connect(function()
	task.wait(0.3)
	if state.Destroyed then return end
	cleanupQueen()
	bindHealth()
	refreshHp()
	if not state.SpeedValue and not state.OriginalWalkSpeed then
		local _, humanoid = getQueen()
		if humanoid then state.OriginalWalkSpeed = humanoid.WalkSpeed end
	end
end))

-- Titik aman otomatis dari Nest milik sendiri, kalau sudah dipasang
local ownNestPos = findOwnNestPosition()
if ownNestPos then
	state.SafePoint = ownNestPos + Vector3.new(0, 3, 0)
	addLog("Titik aman otomatis dari Nest kamu: " .. tostring(state.SafePoint))
end

cleanupQueen()
bindHealth()
do
	local _, humanoid = getQueen()
	if humanoid then state.OriginalWalkSpeed = humanoid.WalkSpeed end
end
refreshHp()
refreshButtons()
addLog("Hub v42 siap.")
