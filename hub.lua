-- Raise an Ant Colony - Hub v48 (keyless, UI Obsidian + atas Rayfield) by Stonee
-- Perbaikan v47: farm DNA berhenti terlalu jauh dari mob (queen
-- ~10 stud dari pusat Cricket, gigitan tidak sampai). Penyebabnya
-- jarak berhenti memakai mob.Radius (radius dodge = setengah
-- hitbox + padding 3, min 4.5) ditambah StrikeDist, jadi padding
-- terhitung dua kali. Sekarang jarak serang dihitung dari tepi
-- hitbox fisik (hitboxHalf): farm berhenti StrikeDist (default
-- 2.0, slider 0.5-3.5) di luar tepi, dan batas gigit AutoBite /
-- Auto Attack / Trigger / label ESP hijau diselaraskan ke
-- tepi + 3 stud.
-- Perbaikan v48: farm DNA hanya memindah visual queen (snap
-- root.CFrame ke belakang mob) tanpa PivotTo/laporan "Here", jadi
-- posisi queen di server tetap di tempat farm dinyalakan dan
-- damage tidak masuk. Sekarang farm pindah seperti teleportTo
-- (PivotTo + "Here", hop <=60 studs tiap 0,28 dtk untuk jarak
-- jauh) dan baru menggigit setelah tiba + settle 0,3 dtk. Timer
-- gigitan semua fitur disatukan (state.LastBite) supaya gigitan
-- tidak lebih rapat dari cooldown queen. Perbandingan nama
-- target farm yang dobel awalan "NPC:" juga diperbaiki.
-- AutoRotate dimatikan selama farm (dipulihkan saat farm mati)
-- supaya humanoid/joystick tidak melawan lookAt ke mob yang
-- membuat karakter ngeblink dan kamera menghadap ke belakang.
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
--             menggigit musuh terdekat dalam 3 stud dari tepi
--             hitboxnya tiap 0.85 detik.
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
for _, key in ipairs({ "StoneeAntGod", "StoneeAntGodV2", "StoneeAntGodV3", "StoneeAntGodV4", "StoneeAntHubV5", "StoneeAntHubV6", "StoneeAntHubV7", "StoneeAntHubV8", "StoneeAntHubV9", "StoneeAntHubV10", "StoneeAntHubV11", "StoneeAntHubV12", "StoneeAntHubV13", "StoneeAntHubV14", "StoneeAntHubV15", "StoneeAntHubV16", "StoneeAntHubV17", "StoneeAntHubV18", "StoneeAntHubV19", "StoneeAntHubV20", "StoneeAntHubV21", "StoneeAntHubV22", "StoneeAntHubV23", "StoneeAntHubV24", "StoneeAntHubV25", "StoneeAntHubV26", "StoneeAntHubV27", "StoneeAntHubV43", "StoneeAntHubV44", "StoneeAntHubV45", "StoneeAntHubV46", "StoneeAntHubV47", "StoneeAntHubV48" }) do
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
	print("[AntHubV48] " .. text)
end

local state = {
	Destroyed = false,
	Dodge = false,
	GodMode = false,
	BossMode = false,
	BossHealing = false,
	AutoBite = false,
	AutoAttack = false,
	TriggerAttack = true,
	TriggerTarget = nil,
	TriggerName = nil,
	ScriptBiting = false,
	Ended = false,
	LastAutoBiteScan = 0,
	LastDodge = 0,
	LastThreatScan = 0,
	DodgeSide = 1,
	Flee = false,
	Sky = false,
	AutoFarm = false,
	StrikeDist = 2.0, -- jarak root queen ke tepi hitbox mob saat farm (bukan ke pusat mob)
	BiteInterval = 0.85, -- selaras cooldown gigitan queen (~0.8+0.05); spam 0.12 membuat server menolak gigitan farm & manual
	LastBite = 0, -- timer gigitan bersama semua fitur
	LastFarmMove = 0,
	LastFarmHere = 0,
	FarmArrivedAt = nil,
	DodgeOnDamage = false,
	SkipBoss = true,
	FarmAngle = 0,
	FarmCycleStart = 0,
	LastRetreatCycle = -1,
	FarmStuckSince = 0,
	FarmSpeed = 16,
	LastFarmTick = 0,
	TeleportGen = 0,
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
	LockPill = false, -- kunci posisi pill Show Stonee Hub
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
env.StoneeAntHubV48 = state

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

-- Satu timer gigitan bersama untuk semua fitur (farm, Auto Bite,
-- Auto Attack, Trigger, Boss). Dulu tiap fitur punya timer 0,85 dtk
-- sendiri, jadi menyalakan dua fitur bareng bisa mengirim gigitan
-- lebih rapat dari cooldown queen dan ditolak server.
local function biteReady()
	return os.clock() - (state.LastBite or 0) >= state.BiteInterval
end

local function fireBite(target, position)
	if not networkerEvent or not biteReady() then return false end
	state.LastBite = os.clock()
	state.ScriptBiting = true
	pcall(function() networkerEvent:FireServer("Bite", true, target, position) end)
	state.ScriptBiting = false
	return true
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
		warn("[AntHubV48] hook gagal, NOHERE/LOG outgoing tidak tersedia.")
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
	-- TP baru membatalkan TP bertahap yang sedang berjalan
	state.TeleportGen = (state.TeleportGen or 0) + 1
	local gen = state.TeleportGen
	local rotation = root.CFrame - root.Position
	local function placeAt(pos)
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		if character and character.PivotTo then
			character:PivotTo(CFrame.new(pos) * rotation)
		else
			root.CFrame = CFrame.new(pos) * rotation
		end
		root.AssemblyLinearVelocity = Vector3.zero
		if networkerEvent then
			pcall(function() networkerEvent:FireServer("Here", true) end)
		end
	end
	local function settle()
		-- Ulangi beberapa kali supaya server menerima posisi baru
		-- (kalau cuma sekali, analog membuat queen balik ke tempat lama)
		for _ = 1, 4 do
			if state.TeleportGen ~= gen or state.Destroyed or state.Ended then return end
			task.wait(0.12)
			placeAt(position)
		end
	end
	local start = root.Position
	local dist = (position - start).Magnitude
	if dist <= 90 then
		placeAt(position)
		task.spawn(settle)
	else
		-- Server menolak lompatan >~100 studs antar laporan "Here"
		-- (queen TP lalu balik lagi). Jalan bertahap: hop <=75 studs,
		-- jeda 0.28 dtk seirama laporan Here game (tiap 0.25 dtk).
		local hops = math.ceil(dist / 75)
		addLog(("TELEPORT %s jarak %.0f studs, %d hop bertahap"):format(reason, dist, hops))
		task.spawn(function()
			for i = 1, hops do
				if state.TeleportGen ~= gen or state.Destroyed or state.Ended then return end
				local pos = start:Lerp(position, i / hops)
				placeAt(pos)
				addLog(("TP hop %d/%d"):format(i, hops))
				task.wait(0.28)
			end
			settle()
		end)
	end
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
gui.Name = "StoneeAntHubV48Gui"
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

local sidebarHpFill, sidebarHpText, statusDot, statusText, nestHpLabel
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
	if sidebarHpFill then
		sidebarHpFill.Size = UDim2.new(ratio, 0, 1, 0)
		sidebarHpFill.BackgroundColor3 = hpFill.BackgroundColor3
		sidebarHpText.Text = ("%d/%d"):format(
			math.floor(humanoid.Health), math.floor(humanoid.MaxHealth))
	end
	if nestHpLabel then
		nestHpLabel.Text = ("Queen HP %d/%d"):format(
			math.floor(humanoid.Health), math.floor(humanoid.MaxHealth))
	end
end

-- Panel hub v48: badan Obsidian (hitam pekat, sidebar status,
-- groupbox, checkbox) + atas Rayfield (title bar hitam, tombol
-- ikon garis search/settings/minimise/close, tab pill berikon).
-- Drag BENAR-BENAR bebas: tanpa clamp, panel boleh keluar layar.
local PURPLE = Color3.fromRGB(139, 92, 246)
local OBSIDIAN = Color3.fromRGB(13, 13, 15)
local OBSIDIAN_PANEL = Color3.fromRGB(16, 16, 19)
local OBSIDIAN_SIDE = Color3.fromRGB(18, 18, 21)
local TEXT_ON = Color3.fromRGB(238, 238, 242)
local TEXT_OFF = Color3.fromRGB(165, 165, 175)
local STROKE_FAINT = Color3.fromRGB(52, 52, 58)

local function corner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
	return c
end

local function stroke(parent, color, thickness, transparency)
	local s = Instance.new("UIStroke")
	s.Color = color or STROKE_FAINT
	s.Thickness = thickness or 1
	s.Transparency = transparency or 0
	s.Parent = parent
	return s
end

local function label(parent, text, size, pos, font, textSize, color, align)
	local l = Instance.new("TextLabel")
	l.Size = size
	l.Position = pos
	l.BackgroundTransparency = 1
	l.Font = font or Enum.Font.Gotham
	l.TextSize = textSize or 13
	l.TextColor3 = color or TEXT_ON
	l.TextXAlignment = align or Enum.TextXAlignment.Left
	l.Text = text
	l.Parent = parent
	return l
end

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.BackgroundColor3 = OBSIDIAN
panel.BackgroundTransparency = 0
panel.BorderSizePixel = 0
panel.Parent = gui
corner(panel, 10)
stroke(panel, STROKE_FAINT, 1, 0.25)

-- Ukuran awal saja yang disesuaikan layar (tidak kegedean,
-- tidak keluar layar saat pertama muncul). Sesudah itu drag
-- bebas total tanpa penghalang, termasuk keluar layar.
do
	local camera = workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
	local width = math.min(560, viewport.X * 0.62)
	local height = math.min(340, viewport.Y * 0.82)
	panel.Size = UDim2.new(0, width, 0, height)
	panel.Position = UDim2.new(0,
		math.max(0, (viewport.X - width) / 2), 0,
		math.max(8, (viewport.Y - height) / 2))
end

-- Title bar Rayfield: judul kiri, 4 tombol ikon garis kanan
local titleBar = Instance.new("Frame")
titleBar.Name = "TitleBar"
titleBar.Size = UDim2.new(1, 0, 0, 42)
titleBar.BackgroundTransparency = 1
titleBar.Parent = panel

label(titleBar, "Stonee Hub", UDim2.new(0, 200, 1, 0),
	UDim2.new(0, 16, 0, 0), Enum.Font.GothamBold, 16,
	Color3.fromRGB(250, 248, 255))

local divider = Instance.new("Frame")
divider.Size = UDim2.new(1, -32, 0, 1)
divider.Position = UDim2.new(0, 16, 0, 42)
divider.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
divider.BackgroundTransparency = 0.88
divider.BorderSizePixel = 0
divider.Parent = panel

local ICON_COLOR = Color3.fromRGB(215, 215, 225)
local function iconButton(name, xOffset)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.new(0, 36, 0, 36)
	button.Position = UDim2.new(1, xOffset, 0, 3)
	button.BackgroundTransparency = 1
	button.Text = ""
	button.AutoButtonColor = false
	button.Parent = titleBar
	return button
end

local function iconLine(parent, size, pos, rotation)
	local line = Instance.new("Frame")
	line.Size = size
	line.Position = pos
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Rotation = rotation or 0
	line.BackgroundColor3 = ICON_COLOR
	line.BorderSizePixel = 0
	line.Parent = parent
	corner(line, 2)
	return line
end

-- search: lingkaran + gagang miring
local searchButton = iconButton("SearchButton", -152)
do
	local ring = Instance.new("Frame")
	ring.Size = UDim2.new(0, 15, 0, 15)
	ring.Position = UDim2.new(0.5, -3, 0.5, -3)
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.BackgroundTransparency = 1
	ring.Parent = searchButton
	corner(ring, 8)
	stroke(ring, ICON_COLOR, 2)
	iconLine(searchButton, UDim2.new(0, 9, 0, 3),
		UDim2.new(0.5, 7, 0.5, 7), 45)
end

-- settings: tiga garis vertikal + knob
local settingsButton = iconButton("SettingsButton", -114)
for i, off in ipairs({ -8, 0, 8 }) do
	iconLine(settingsButton, UDim2.new(0, 3, 0, 20),
		UDim2.new(0.5, off, 0.5, 0))
	local knob = Instance.new("Frame")
	knob.Size = UDim2.new(0, 9, 0, 9)
	knob.Position = UDim2.new(0.5, off, 0.5, -6 + (i - 1) * 6)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.BackgroundColor3 = OBSIDIAN
	knob.BorderSizePixel = 0
	knob.Parent = settingsButton
	corner(knob, 5)
	stroke(knob, ICON_COLOR, 2)
end

-- minimise: satu garis
local minimizeButton = iconButton("Minimize", -76)
iconLine(minimizeButton, UDim2.new(0, 16, 0, 3),
	UDim2.new(0.5, 0, 0.5, 0))

-- close: silang
local closeButton = iconButton("Close", -40)
iconLine(closeButton, UDim2.new(0, 18, 0, 3),
	UDim2.new(0.5, 0, 0.5, 0), 45)
iconLine(closeButton, UDim2.new(0, 18, 0, 3),
	UDim2.new(0.5, 0, 0.5, 0), -45)

-- Pill "Show Stonee Hub" ala Rayfield saat minimize
-- (pengganti tombol bulat ANT), bisa digeser bebas juga
local showPill = Instance.new("TextButton")
showPill.Name = "ShowStoneeHub"
showPill.Size = UDim2.new(0, 154, 0, 36)
showPill.AnchorPoint = Vector2.new(0.5, 0)
showPill.Position = UDim2.new(0.5, 0, 0, 10)
showPill.BackgroundColor3 = OBSIDIAN
showPill.TextColor3 = Color3.fromRGB(250, 248, 255)
showPill.Font = Enum.Font.GothamBold
showPill.TextSize = 13
showPill.Text = "Show Stonee Hub"
showPill.Visible = false
showPill.Parent = gui
corner(showPill, 18)
local showPillStroke = stroke(showPill, PURPLE, 1.5)
-- Indikator terkunci: stroke pill jadi amber lebih tebal
-- (teks pill tidak berubah)
local function paintLockPill()
	if state.LockPill then
		showPillStroke.Color = Color3.fromRGB(255, 200, 80)
		showPillStroke.Thickness = 2.5
	else
		showPillStroke.Color = PURPLE
		showPillStroke.Thickness = 1.5
	end
end

local function setPanelVisible(visible)
	panel.Visible = visible
	showPill.Visible = not visible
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
	if humanoid then
		humanoid.AutoRotate = true
		if state.OriginalWalkSpeed then
			humanoid.WalkSpeed = state.OriginalWalkSpeed
		end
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

-- Drag bebas total (panel dari title bar, pill Show dari pill-nya).
-- Tidak ada clamp sama sekali: boleh keluar layar sebagian/penuh.
local function makeFreeDraggable(handle, target, onTap, lockCheck)
	local dragging, moved, dragStart, startPos = false, false, nil, nil
	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			dragging, moved = true, false
			dragStart = input.Position
			startPos = target.Position
		end
	end)
	table.insert(state.Connections, UserInputService.InputChanged:Connect(function(input)
		if not dragging then return end
		-- Terkunci: tidak bisa digeser sama sekali, ketuk tetap jalan
		if lockCheck and lockCheck() then return end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch then return end
		local delta = input.Position - dragStart
		if delta.Magnitude > 6 then moved = true end
		if moved then
			-- anchor pill di tengah: konversi ke offset absolut sekali
			if target.AnchorPoint.X ~= 0 or target.AnchorPoint.Y ~= 0 then
				local inset = game:GetService("GuiService"):GetGuiInset()
				local abs = target.AbsolutePosition - inset
				target.AnchorPoint = Vector2.new(0, 0)
				target.Position = UDim2.new(0, abs.X, 0, abs.Y)
				startPos = target.Position
				dragStart = input.Position
				delta = Vector3.zero
			end
			target.Position = UDim2.new(0,
				startPos.X.Offset + delta.X, 0,
				startPos.Y.Offset + delta.Y)
		end
	end))
	table.insert(state.Connections, UserInputService.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			if not moved and onTap then onTap() end
		end
	end))
end
makeFreeDraggable(titleBar, panel)
makeFreeDraggable(showPill, showPill, function() setPanelVisible(true) end,
	function() return state.LockPill end)

-- Tab pill berikon Rayfield (satu-satunya navigasi)
local tabNames = { "Farming", "Nest", "ESP", "Movement" }
local tabWidths = { Farming = 112, Nest = 82, ESP = 74, Movement = 122 }
local tabButtons = {}
local tabFrames = {}
local activeTab = "Farming"

local tabRow = Instance.new("Frame")
tabRow.Name = "TabRow"
tabRow.Size = UDim2.new(1, -24, 0, 32)
tabRow.Position = UDim2.new(0, 12, 0, 50)
tabRow.BackgroundTransparency = 1
tabRow.Parent = panel

local tabX = 0
for _, tabName in ipairs(tabNames) do
	local width = tabWidths[tabName]
	local button = Instance.new("TextButton")
	button.Name = "Tab_" .. tabName
	button.Size = UDim2.new(0, width, 0, 32)
	button.Position = UDim2.new(0, tabX, 0, 0)
	button.BackgroundColor3 = Color3.fromRGB(38, 38, 42)
	button.Text = ""
	button.AutoButtonColor = false
	button.Parent = tabRow
	corner(button, 16)

	local ring = Instance.new("Frame")
	ring.Name = "TabIcon"
	ring.Size = UDim2.new(0, 15, 0, 15)
	ring.Position = UDim2.new(0, 14, 0.5, 0)
	ring.AnchorPoint = Vector2.new(0, 0.5)
	ring.BackgroundTransparency = 1
	ring.Parent = button
	corner(ring, 8)
	local ringStroke = stroke(ring, TEXT_ON, 2)
	local dot = Instance.new("Frame")
	dot.Size = UDim2.new(0, 5, 0, 5)
	dot.Position = UDim2.new(0.5, 0, 0.5, 0)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.BackgroundColor3 = TEXT_ON
	dot.BorderSizePixel = 0
	dot.Parent = ring
	corner(dot, 3)

	local text = label(button, tabName, UDim2.new(1, -38, 1, 0),
		UDim2.new(0, 38, 0, 0), Enum.Font.GothamBold, 13, TEXT_ON)
	text.Name = "TabText"

	tabButtons[tabName] = { Button = button, Text = text,
		RingStroke = ringStroke, Dot = dot }
	tabX += width + 10
end

-- Kolom cari fitur (tombol search Rayfield)
local searchBar = Instance.new("Frame")
searchBar.Name = "SearchBar"
searchBar.Size = UDim2.new(1, -24, 0, 32)
searchBar.Position = UDim2.new(0, 12, 0, 88)
searchBar.BackgroundColor3 = OBSIDIAN_PANEL
searchBar.BorderSizePixel = 0
searchBar.Visible = false
searchBar.Parent = panel
corner(searchBar, 8)
stroke(searchBar, STROKE_FAINT, 1, 0.3)

local searchBox = Instance.new("TextBox")
searchBox.Name = "SearchBox"
searchBox.Size = UDim2.new(1, -20, 1, 0)
searchBox.Position = UDim2.new(0, 10, 0, 0)
searchBox.BackgroundTransparency = 1
searchBox.Font = Enum.Font.Gotham
searchBox.TextSize = 13
searchBox.TextColor3 = TEXT_ON
searchBox.PlaceholderText = "Cari fitur..."
searchBox.PlaceholderColor3 = TEXT_OFF
searchBox.Text = ""
searchBox.TextXAlignment = Enum.TextXAlignment.Left
searchBox.ClearTextOnFocus = false
searchBox.Parent = searchBar

-- Area isi: sidebar status kiri + konten tab kanan
local body = Instance.new("Frame")
body.Name = "Body"
body.Size = UDim2.new(1, -24, 1, -102)
body.Position = UDim2.new(0, 12, 0, 92)
body.BackgroundTransparency = 1
body.Parent = panel

local sidebar = Instance.new("Frame")
sidebar.Name = "Sidebar"
sidebar.Size = UDim2.new(0, 122, 1, 0)
sidebar.BackgroundColor3 = OBSIDIAN_SIDE
sidebar.BorderSizePixel = 0
sidebar.Parent = body
corner(sidebar, 8)
stroke(sidebar, STROKE_FAINT, 1, 0.4)

label(sidebar, "Stonee", UDim2.new(1, -24, 0, 22),
	UDim2.new(0, 14, 0, 8), Enum.Font.GothamBold, 15, TEXT_ON)
label(sidebar, "Queen HP", UDim2.new(1, -24, 0, 14),
	UDim2.new(0, 14, 0, 32), Enum.Font.Gotham, 11, TEXT_OFF)

local sidebarHpTrack = Instance.new("Frame")
sidebarHpTrack.Size = UDim2.new(1, -28, 0, 16)
sidebarHpTrack.Position = UDim2.new(0, 14, 0, 48)
sidebarHpTrack.BackgroundColor3 = Color3.fromRGB(38, 38, 42)
sidebarHpTrack.BorderSizePixel = 0
sidebarHpTrack.Parent = sidebar
corner(sidebarHpTrack, 6)
sidebarHpFill = Instance.new("Frame")
sidebarHpFill.Name = "Fill"
sidebarHpFill.Size = UDim2.new(1, 0, 1, 0)
sidebarHpFill.BackgroundColor3 = Color3.fromRGB(90, 220, 140)
sidebarHpFill.BorderSizePixel = 0
sidebarHpFill.Parent = sidebarHpTrack
corner(sidebarHpFill, 6)
sidebarHpText = label(sidebarHpTrack, "HP ?", UDim2.new(1, 0, 1, 0),
	UDim2.new(0, 0, 0, 0), Enum.Font.GothamBold, 11,
	Color3.fromRGB(10, 30, 16), Enum.TextXAlignment.Center)

-- statusText/statusDot dipakai updateStatusPill di heartbeat
statusDot = Instance.new("Frame")
statusDot.Name = "StatusDot"
statusDot.Size = UDim2.new(0, 8, 0, 8)
statusDot.Position = UDim2.new(0, 14, 0, 76)
statusDot.BackgroundColor3 = Color3.fromRGB(220, 60, 60)
statusDot.BorderSizePixel = 0
statusDot.Parent = sidebar
corner(statusDot, 4)
statusText = label(sidebar, "Status: siap", UDim2.new(1, -40, 0, 18),
	UDim2.new(0, 28, 0, 71), Enum.Font.Gotham, 11, TEXT_OFF)
statusText.TextTruncate = Enum.TextTruncate.AtEnd

local function sidebarRow(text, y)
	local button = Instance.new("TextButton")
	button.Size = UDim2.new(1, -16, 0, 28)
	button.Position = UDim2.new(0, 8, 0, y)
	button.BackgroundTransparency = 1
	button.Text = ""
	button.AutoButtonColor = false
	button.Parent = sidebar
	local ring = Instance.new("Frame")
	ring.Size = UDim2.new(0, 13, 0, 13)
	ring.Position = UDim2.new(0, 6, 0.5, 0)
	ring.AnchorPoint = Vector2.new(0, 0.5)
	ring.BackgroundTransparency = 1
	ring.Parent = button
	corner(ring, 7)
	stroke(ring, PURPLE, 2)
	label(button, text, UDim2.new(1, -30, 1, 0),
		UDim2.new(0, 28, 0, 0), Enum.Font.Gotham, 12,
		Color3.fromRGB(200, 200, 210))
	return button
end

local sidebarSettingsButton = sidebarRow("UI Settings", 94)
-- headerCopyButton: tombol Copy Log di sidebar (handler di bawah)
local headerCopyButton = sidebarRow("Copy Log", 124)

local versionLabel = label(sidebar, "version: v48", UDim2.new(1, 0, 0, 16),
	UDim2.new(0, 0, 1, -22), Enum.Font.Gotham, 11,
	Color3.fromRGB(130, 130, 140), Enum.TextXAlignment.Center)
-- Sembunyikan label versi kalau sidebar terlalu pendek (layar
-- landscape pendek / search terbuka) supaya tidak menimpa Copy Log.
local function refreshVersionLabel(searchOpen)
	local bodyHeight = panel.Size.Y.Offset - (searchOpen and 138 or 102)
	versionLabel.Visible = bodyHeight >= 185
end
refreshVersionLabel(false)

-- Resize grip pojok kanan bawah: tarik untuk memperlebar/
-- memperbesar/memperkecil panel. Posisi panel tidak di-clamp,
-- hanya ukuran dibatasi agar layout tidak rusak.
local resizeGrip = Instance.new("TextButton")
resizeGrip.Name = "ResizeGrip"
resizeGrip.Size = UDim2.new(0, 24, 0, 24)
resizeGrip.AnchorPoint = Vector2.new(1, 1)
resizeGrip.Position = UDim2.new(1, -2, 1, -2)
resizeGrip.BackgroundTransparency = 1
resizeGrip.Text = ""
resizeGrip.AutoButtonColor = false
resizeGrip.ZIndex = 10
resizeGrip.Parent = panel
for i, len in ipairs({ 14, 9 }) do
	local line = Instance.new("Frame")
	line.Size = UDim2.new(0, len, 0, 2)
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Position = UDim2.new(1, -6 - (i - 1) * 5, 1, -6 - (i - 1) * 5)
	line.Rotation = -45
	line.BackgroundColor3 = Color3.fromRGB(150, 150, 165)
	line.BorderSizePixel = 0
	line.ZIndex = 10
	line.Parent = resizeGrip
	corner(line, 1)
end
do
	local resizing, resizeStart, startSize = false, nil, nil
	resizeGrip.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			resizing = true
			resizeStart = input.Position
			startSize = panel.Size
		end
	end)
	table.insert(state.Connections, UserInputService.InputChanged:Connect(function(input)
		if not resizing then return end
		if input.UserInputType ~= Enum.UserInputType.MouseMovement
			and input.UserInputType ~= Enum.UserInputType.Touch then return end
		local delta = input.Position - resizeStart
		local width = math.clamp(startSize.X.Offset + delta.X, 460, 900)
		local height = math.clamp(startSize.Y.Offset + delta.Y, 280, 640)
		panel.Size = UDim2.new(0, width, 0, height)
		refreshVersionLabel(searchBar.Visible)
	end))
	table.insert(state.Connections, UserInputService.InputEnded:Connect(function(input)
		if resizing and (input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch) then
			resizing = false
			addLog(("Panel %dx%d"):format(
				panel.Size.X.Offset, panel.Size.Y.Offset))
		end
	end))
end

-- Konten tab (termasuk Settings tersembunyi dari ikon settings)
local contentArea = Instance.new("Frame")
contentArea.Name = "ContentArea"
contentArea.Size = UDim2.new(1, -134, 1, 0)
contentArea.Position = UDim2.new(0, 134, 0, 0)
contentArea.BackgroundTransparency = 1
contentArea.Parent = body

for _, tabName in ipairs({ "Farming", "Nest", "ESP", "Movement", "Settings" }) do
	local frame = Instance.new("ScrollingFrame")
	frame.Name = "Content_" .. tabName
	frame.Size = UDim2.new(1, 0, 1, 0)
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.ScrollBarThickness = 3
	frame.ScrollBarImageColor3 = PURPLE
	frame.CanvasSize = UDim2.new(0, 0, 0, 0)
	frame.AutomaticCanvasSize = Enum.AutomaticSize.Y
	frame.Visible = tabName == activeTab
	frame.Parent = contentArea
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame
	tabFrames[tabName] = frame
end

local function selectTab(tabName)
	activeTab = tabName
	for name, parts in pairs(tabButtons) do
		local on = name == tabName
		parts.Button.BackgroundColor3 = on and PURPLE
			or Color3.fromRGB(38, 38, 42)
		parts.Text.TextColor3 = on and Color3.fromRGB(255, 255, 255)
			or Color3.fromRGB(205, 205, 215)
		parts.RingStroke.Color = parts.Text.TextColor3
		parts.Dot.BackgroundColor3 = parts.Text.TextColor3
	end
	for name, frame in pairs(tabFrames) do
		frame.Visible = name == tabName
	end
end
for tabName, parts in pairs(tabButtons) do
	parts.Button.MouseButton1Click:Connect(function() selectTab(tabName) end)
end
settingsButton.MouseButton1Click:Connect(function() selectTab("Settings") end)
sidebarSettingsButton.MouseButton1Click:Connect(function() selectTab("Settings") end)
selectTab(activeTab)

-- Groupbox Obsidian
local orderCounter = {}
local function nextOrder(parent)
	orderCounter[parent] = (orderCounter[parent] or 0) + 1
	return orderCounter[parent]
end

local function makeGroup(parent, title)
	local group = Instance.new("Frame")
	group.Name = "Group_" .. title
	group.LayoutOrder = nextOrder(parent)
	group.Size = UDim2.new(1, -6, 0, 0)
	group.AutomaticSize = Enum.AutomaticSize.Y
	group.BackgroundColor3 = OBSIDIAN_PANEL
	group.BorderSizePixel = 0
	group.Parent = parent
	corner(group, 8)
	stroke(group, STROKE_FAINT, 1, 0.4)
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 10)
	padding.PaddingLeft = UDim.new(0, 14)
	padding.PaddingRight = UDim.new(0, 14)
	padding.Parent = group
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = group
	local titleLabel = label(group, title, UDim2.new(1, 0, 0, 22),
		UDim2.new(0, 0, 0, 0), Enum.Font.GothamBold, 13, TEXT_ON)
	titleLabel.LayoutOrder = nextOrder(group)
	return group
end

-- Baris checkbox Obsidian: kotak centang putih + label
local toggleRows = {} -- {Button, Check, Label, Get, Name, Tab}
local function makeToggle(parent, tabName, name, text, getter)
	local button = Instance.new("TextButton")
	button.Name = name
	button.LayoutOrder = nextOrder(parent)
	button.Size = UDim2.new(1, 0, 0, 28)
	button.BackgroundTransparency = 1
	button.Text = ""
	button.AutoButtonColor = false
	button.Parent = parent

	local box = Instance.new("Frame")
	box.Name = "Box"
	box.Size = UDim2.new(0, 19, 0, 19)
	box.Position = UDim2.new(0, 0, 0.5, 0)
	box.AnchorPoint = Vector2.new(0, 0.5)
	box.BackgroundColor3 = Color3.fromRGB(38, 38, 42)
	box.BorderSizePixel = 0
	box.Parent = button
	corner(box, 5)
	local boxStroke = stroke(box, Color3.fromRGB(110, 110, 120), 1)

	local check = label(box, "✓", UDim2.new(1, 0, 1, 0),
		UDim2.new(0, 0, 0, 0), Enum.Font.GothamBold, 13,
		Color3.fromRGB(255, 255, 255), Enum.TextXAlignment.Center)
	check.Name = "Check"

	local textLabel = label(button, text, UDim2.new(1, -30, 1, 0),
		UDim2.new(0, 30, 0, 0), Enum.Font.Gotham, 13, TEXT_OFF)
	textLabel.Name = "RowText"

	local row = { Button = button, Check = check, Label = textLabel,
		BoxStroke = boxStroke, Get = getter, Name = text, Tab = tabName }
	table.insert(toggleRows, row)
	return button
end

-- Tombol aksi lebar (bukan toggle)
local function makeAction(parent, name, text, primary)
	local button = Instance.new("TextButton")
	button.Name = name
	button.LayoutOrder = nextOrder(parent)
	button.Size = UDim2.new(1, 0, 0, 42)
	button.BackgroundColor3 = primary and PURPLE
		or Color3.fromRGB(38, 38, 42)
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 14
	button.Text = text
	button.AutoButtonColor = true
	button.Parent = parent
	corner(button, 8)
	if not primary then stroke(button, STROKE_FAINT, 1, 0.2) end
	return button
end

local stopAllButtons = {}
local function makeStopAll(parent)
	local button = Instance.new("TextButton")
	button.Name = "StopAll"
	button.LayoutOrder = nextOrder(parent)
	button.Size = UDim2.new(0, 130, 0, 32)
	button.BackgroundColor3 = Color3.fromRGB(70, 32, 38)
	button.TextColor3 = Color3.fromRGB(255, 175, 175)
	button.Font = Enum.Font.GothamBold
	button.TextSize = 12
	button.Text = "STOP ALL"
	button.AutoButtonColor = true
	button.Parent = parent
	corner(button, 8)
	table.insert(stopAllButtons, button)
	return button
end

-- Tab Farming
local farmGroup = makeGroup(tabFrames.Farming, "Auto Farm")
local autoFarmButton = makeToggle(farmGroup, "Farming", "AutoFarmButton",
	"DNA Auto-Farm", function() return state.AutoFarm end)
local skipBossButton = makeToggle(farmGroup, "Farming", "SkipBossButton",
	"Skip Boss", function() return state.SkipBoss end)
local hindariButton = makeToggle(farmGroup, "Farming", "HindariPlayerRow",
	"Hindari Player (otomatis)", function() return true end)
local bossButton = makeToggle(farmGroup, "Farming", "BossButton",
	"Boss Godmode", function() return state.BossMode end)

local attackGroup = makeGroup(tabFrames.Farming, "Attack")
local autoAttackButton = makeToggle(attackGroup, "Farming", "AutoAttackButton",
	"Auto Attack", function() return state.AutoAttack end)
local triggerButton = makeToggle(attackGroup, "Farming", "TriggerButton",
	"Trigger Attack", function() return state.TriggerAttack end)
local autoBiteButton = makeToggle(attackGroup, "Farming", "AutoBiteButton",
	"Auto Bite", function() return state.AutoBite end)

-- Slider Strike Distance ungu lebar (state.StrikeDist, 0.5-3.5,
-- jarak ke tepi hitbox; di atas ~3 gigitan queen tidak sampai)
local strikeGroup = makeGroup(tabFrames.Farming, "Strike Distance")
local strikeTrack = Instance.new("TextButton")
strikeTrack.Name = "StrikeTrack"
strikeTrack.LayoutOrder = nextOrder(strikeGroup)
strikeTrack.Size = UDim2.new(1, 0, 0, 26)
strikeTrack.BackgroundColor3 = Color3.fromRGB(38, 38, 42)
strikeTrack.Text = ""
strikeTrack.AutoButtonColor = false
strikeTrack.Parent = strikeGroup
corner(strikeTrack, 7)
local strikeFill = Instance.new("Frame")
strikeFill.Name = "Fill"
strikeFill.Size = UDim2.new(0.5, 0, 1, 0)
strikeFill.BackgroundColor3 = PURPLE
strikeFill.BorderSizePixel = 0
strikeFill.Parent = strikeTrack
corner(strikeFill, 7)
local strikeValue = label(strikeTrack, "2.0", UDim2.new(1, 0, 1, 0),
	UDim2.new(0, 0, 0, 0), Enum.Font.GothamBold, 12,
	Color3.fromRGB(255, 255, 255), Enum.TextXAlignment.Center)

local function paintStrike()
	local ratio = (state.StrikeDist - 0.5) / 3
	strikeFill.Size = UDim2.new(ratio, 0, 1, 0)
	strikeValue.Text = string.format("%.1f", state.StrikeDist)
end
local function setStrikeFromX(absX)
	local ratio = math.clamp(
		(absX - strikeTrack.AbsolutePosition.X)
			/ math.max(1, strikeTrack.AbsoluteSize.X), 0, 1)
	state.StrikeDist = math.floor((0.5 + ratio * 3) * 2 + 0.5) / 2
	paintStrike()
end
do
	local sliding = false
	strikeTrack.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			sliding = true
			setStrikeFromX(input.Position.X)
		end
	end)
	table.insert(state.Connections, UserInputService.InputChanged:Connect(function(input)
		if sliding and (input.UserInputType == Enum.UserInputType.MouseMovement
			or input.UserInputType == Enum.UserInputType.Touch) then
			setStrikeFromX(input.Position.X)
		end
	end))
	table.insert(state.Connections, UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			if sliding then
				sliding = false
				addLog("Strike Distance " .. string.format("%.1f", state.StrikeDist))
			end
		end
	end))
end
paintStrike()

-- Tab Nest: tombol aksi lebar, bukan toggle
local nestGroup = makeGroup(tabFrames.Nest, "Nest")
local tpNestButton = makeAction(nestGroup, "TpNestButton", "TP TO MY NEST", true)
local safeButton = makeAction(nestGroup, "SafeButton", "SET SAFE POINT", false)
local nestNote = label(nestGroup,
	"Tombol aksi: ketuk sekali langsung jalan, bukan toggle.",
	UDim2.new(1, 0, 0, 18), UDim2.new(0, 0, 0, 0),
	Enum.Font.Gotham, 11, TEXT_OFF)
nestNote.LayoutOrder = nextOrder(nestGroup)
local nestStatusGroup = makeGroup(tabFrames.Nest, "Status")
nestHpLabel = label(nestStatusGroup, "Queen HP ?",
	UDim2.new(1, 0, 0, 20), UDim2.new(0, 0, 0, 0),
	Enum.Font.Gotham, 13, TEXT_ON)
nestHpLabel.LayoutOrder = nextOrder(nestStatusGroup)
makeStopAll(nestStatusGroup)

-- Tab ESP
local espGroup = makeGroup(tabFrames.ESP, "ESP")
local espQueenButton = makeToggle(espGroup, "ESP", "EspQueenButton",
	"ESP Queen", function() return state.EspQueen end)
local espNestButton = makeToggle(espGroup, "ESP", "EspNestButton",
	"ESP Nest", function() return state.EspNest end)
local espNpcButton = makeToggle(espGroup, "ESP", "EspNpcButton",
	"ESP NPC", function() return state.EspNpc end)
local espHpButton = makeToggle(espGroup, "ESP", "EspHpButton",
	"ESP HP", function() return state.EspHp end)
local espHitboxButton = makeToggle(espGroup, "ESP", "EspHitboxButton",
	"ESP Hitbox", function() return state.EspHitbox end)

-- Tab Movement
local moveGroup = makeGroup(tabFrames.Movement, "Movement")
local speedRow = Instance.new("Frame")
speedRow.Name = "SpeedRow"
speedRow.LayoutOrder = nextOrder(moveGroup)
speedRow.Size = UDim2.new(1, 0, 0, 34)
speedRow.BackgroundTransparency = 1
speedRow.Parent = moveGroup
label(speedRow, "Speed", UDim2.new(0, 70, 1, 0),
	UDim2.new(0, 0, 0, 0), Enum.Font.Gotham, 13, TEXT_ON)
local function speedButton(text, xOffset)
	local button = Instance.new("TextButton")
	button.Size = UDim2.new(0, 34, 0, 30)
	button.Position = UDim2.new(1, xOffset, 0.5, -15)
	button.BackgroundColor3 = Color3.fromRGB(38, 38, 42)
	button.TextColor3 = TEXT_ON
	button.Font = Enum.Font.GothamBold
	button.TextSize = 15
	button.Text = text
	button.Parent = speedRow
	corner(button, 7)
	return button
end
local speedMinus = speedButton("-", -150)
local speedPlus = speedButton("+", -40)
local speedValueLabel = label(speedRow, "Normal",
	UDim2.new(0, 66, 1, 0), UDim2.new(1, -112, 0, 0),
	Enum.Font.GothamBold, 13, TEXT_ON, Enum.TextXAlignment.Center)
local flyButton = makeToggle(moveGroup, "Movement", "FlyButton",
	"Fly", function() return state.Fly end)
local logButton = makeToggle(moveGroup, "Movement", "LogButton",
	"LOG", function() return shared.LogV3 end)
local copyButton = makeAction(moveGroup, "CopyButton", "COPY LOG", false)
makeStopAll(moveGroup)

-- Tab Settings (ikon settings / sidebar UI Settings)
local settingsGroup = makeGroup(tabFrames.Settings, "UI Settings")
local settingsEspHpButton = makeToggle(settingsGroup, "Settings",
	"SettingsEspHpButton", "ESP HP (HUD kanan atas)",
	function() return state.EspHp end)
local lockPillButton = makeToggle(settingsGroup, "Settings",
	"LockPillButton", "Lock Posisi Button",
	function() return state.LockPill end)
local settingsCopyButton = makeAction(settingsGroup, "SettingsCopyButton",
	"COPY LOG", false)
local settingsNote = label(settingsGroup,
	"Panel bisa digeser bebas dari title bar, termasuk keluar layar, dan diubah ukurannya dari pojok kanan bawah. Minimize jadi pill Show Stonee Hub; Lock Posisi Button mengunci pill itu.",
	UDim2.new(1, 0, 0, 32), UDim2.new(0, 0, 0, 0),
	Enum.Font.Gotham, 11, TEXT_OFF)
settingsNote.LayoutOrder = nextOrder(settingsGroup)
settingsNote.TextWrapped = true
makeStopAll(settingsGroup)

-- Tombol UP/DOWN untuk FLY
local function makeFlyButton(name, text, yOffset)
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = UDim2.new(0, 64, 0, 64)
	button.Position = UDim2.new(1, -84, 0.5, yOffset)
	button.BackgroundColor3 = OBSIDIAN
	button.BackgroundTransparency = 0.15
	button.TextColor3 = PURPLE
	button.Font = Enum.Font.GothamBold
	button.TextSize = 15
	button.Text = text
	button.Visible = false
	button.Parent = gui
	corner(button, 32)
	stroke(button, PURPLE, 1.5)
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
	for _, row in ipairs(toggleRows) do
		local on = row.Get()
		row.Check.Visible = on
		row.Label.TextColor3 = on and TEXT_ON or TEXT_OFF
	end
	safeButton.Text = state.SafePoint and "SAFE ✓ (ketuk untuk reset)"
		or "SET SAFE POINT"
	hpFrame.Visible = state.EspHp
	speedValueLabel.Text = state.SpeedValue
		and tostring(state.SpeedValue) or "Normal"
	flyUpButton.Visible = state.Fly
	flyDownButton.Visible = state.Fly
	if not state.Fly then
		state.FlyUp = false
		state.FlyDown = false
	end
	paintStrike()
	paintLockPill()
end

local function toggle(field, labelText)
	state[field] = not state[field]
	addLog(labelText .. " " .. (state[field] and "ON" or "OFF"))
	refreshButtons()
end

autoFarmButton.MouseButton1Click:Connect(function()
	toggle("AutoFarm", "DNA AUTO-FARM")
	if not state.AutoFarm then
		state.FarmTargetName = nil
		state.FarmArrivedAt = nil
		local _, humanoid = getQueen()
		if humanoid then humanoid.AutoRotate = true end
	end
end)
skipBossButton.MouseButton1Click:Connect(function() toggle("SkipBoss", "SKIP BOSS") end)
hindariButton.MouseButton1Click:Connect(function()
	addLog("Hindari Player selalu aktif saat DNA Auto-Farm (mob dengan player dekat dilewati/ditinggalkan).")
end)
bossButton.MouseButton1Click:Connect(function() toggle("BossMode", "BOSS GODMODE") end)
autoBiteButton.MouseButton1Click:Connect(function() toggle("AutoBite", "AUTOBITE") end)
autoAttackButton.MouseButton1Click:Connect(function() toggle("AutoAttack", "AUTO ATTACK") end)
triggerButton.MouseButton1Click:Connect(function()
	toggle("TriggerAttack", "TRIGGER ATTACK")
	if not state.TriggerAttack then
		state.TriggerTarget, state.TriggerName = nil, nil
	end
end)

local function stopAllAction()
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
	state.FarmArrivedAt = nil
	state.Sky, state.GodMode, state.AutoHatch = false, false, false
	state.MoveNestRaid, state.Flee, state.Noclip = false, false, false
	state.DodgeOnDamage, state.EspFood, state.AutoFood = false, false, false
	shared.LogV3 = false
	local _, stopHumanoid, stopRoot = getQueen()
	if stopHumanoid then stopHumanoid.AutoRotate = true end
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
end
for _, button in ipairs(stopAllButtons) do
	button.MouseButton1Click:Connect(stopAllAction)
end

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
settingsEspHpButton.MouseButton1Click:Connect(function() toggle("EspHp", "ESP HP") end)
lockPillButton.MouseButton1Click:Connect(function()
	toggle("LockPill", "LOCK POSISI BUTTON")
	paintLockPill()
end)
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

-- Tombol aksi juga bisa dicari (bukan cuma toggle)
local searchActions = {
	{ Name = "TP TO MY NEST teleport nest", Tab = "Nest", Button = tpNestButton },
	{ Name = "SET SAFE POINT titik aman", Tab = "Nest", Button = safeButton },
	{ Name = "COPY LOG salin log", Tab = "Movement", Button = copyButton },
	{ Name = "Speed kecepatan jalan", Tab = "Movement", Button = speedPlus },
}
for _, button in ipairs(stopAllButtons) do
	table.insert(searchActions,
		{ Name = "STOP ALL berhenti semua", Tab = "Nest", Button = button })
end
for _, entry in ipairs(searchActions) do
	local hl = Instance.new("UIStroke")
	hl.Name = "SearchHighlight"
	hl.Color = PURPLE
	hl.Thickness = 2
	hl.Transparency = 1
	hl.Parent = entry.Button
	entry.Highlight = hl
end

-- Search: filter/highlight baris fitur, lompat ke tab hasil pertama
searchButton.MouseButton1Click:Connect(function()
	searchBar.Visible = not searchBar.Visible
	refreshVersionLabel(searchBar.Visible)
	if searchBar.Visible then
		body.Position = UDim2.new(0, 12, 0, 128)
		body.Size = UDim2.new(1, -24, 1, -138)
		searchBox:CaptureFocus()
	else
		body.Position = UDim2.new(0, 12, 0, 92)
		body.Size = UDim2.new(1, -24, 1, -102)
		searchBox.Text = ""
	end
end)
searchBox:GetPropertyChangedSignal("Text"):Connect(function()
	local query = string.lower(searchBox.Text)
	local firstTab = nil
	for _, row in ipairs(toggleRows) do
		local match = query == ""
			or string.find(string.lower(row.Name), query, 1, true) ~= nil
		row.BoxStroke.Color = (match and query ~= "") and PURPLE
			or Color3.fromRGB(110, 110, 120)
		row.BoxStroke.Thickness = (match and query ~= "") and 2 or 1
		row.Label.TextTransparency = match and 0 or 0.55
		if match and query ~= "" and not firstTab then
			firstTab = row.Tab
		end
	end
	for _, entry in ipairs(searchActions) do
		local match = query ~= ""
			and string.find(string.lower(entry.Name), query, 1, true) ~= nil
		entry.Highlight.Transparency = match and 0 or 1
		if match and not firstTab then
			firstTab = entry.Tab
		end
	end
	if firstTab and firstTab ~= activeTab then
		selectTab(firstTab)
	end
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

	add("=== Raise an Ant Colony SCAN48 + LOG ===")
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
	add("=== END SCAN48 ===")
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

local function copyLogAction(button, restoreText)
	button.Text = "..."
	task.spawn(function()
		local report = buildReport()
		local copied = false
		if setclipboard then
			copied = pcall(function() setclipboard(report) end)
		end
		print(report)
		button.Text = copied and "OK" or "LOG"
		task.delay(2, function()
			if button.Parent then
				button.Text = restoreText
			end
		end)
	end)
end
headerCopyButton.MouseButton1Click:Connect(function()
	-- sidebar row: label ada di child TextLabel
	local rowLabel = headerCopyButton:FindFirstChildOfClass("TextLabel")
	if rowLabel then copyLogAction(rowLabel, "Copy Log") end
end)
settingsCopyButton.MouseButton1Click:Connect(function()
	copyLogAction(settingsCopyButton, "COPY LOG")
end)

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

-- Setengah ukuran fisik hitbox (tepi kotak), TANPA padding +3 dan
-- tanpa lantai fallback seperti threatRadius. threatRadius itu
-- radius dodge (jarak aman dari gigitan mob); memakainya sebagai
-- jarak berhenti farm membuat queen berhenti Radius+StrikeDist
-- dari pusat mob (contoh Cricket: 6+4=10 stud) sehingga gigitan
-- queen tidak sampai. Jarak serang harus dihitung dari tepi ini.
local function hitboxHalf(model)
	if model then
		local hitbox = model:GetAttribute("HitboxSize")
		if typeof(hitbox) == "Vector3" then
			return math.max(hitbox.X, hitbox.Z) / 2
		end
	end
	return 2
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
			and threat.Name == state.FarmTargetName then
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
	if not biteReady() then return end
	if os.clock() - state.LastAutoBiteScan < 0.15 then return end
	state.LastAutoBiteScan = os.clock()

	local _, humanoid, root = getQueen()
	if not humanoid or not root or humanoid.Health <= 0 then return end
	local queenPos = root.Position

	local nearest, nearestDist, nearestGap = nil, math.huge, math.huge
	for _, threat in ipairs(collectThreats(queenPos)) do
		if type(threat.Target) == "number"
			and string.match(threat.Name, "^NPC:") then
			local delta = queenPos - threat.Position
			local flatDist = Vector3.new(delta.X, 0, delta.Z).Magnitude
			local gap = flatDist - hitboxHalf(threat.Model)
			if math.abs(delta.Y) < 8 and gap < nearestGap then
				nearest, nearestDist, nearestGap = threat, flatDist, gap
			end
		end
	end

	-- Jarak gigit dihitung dari tepi hitbox, bukan pusat mob:
	-- batas lama 9 stud dari pusat terlalu jauh untuk mob kecil
	-- dan terlalu dekat untuk mob besar.
	if nearest and nearestGap <= 3 and nearest.Target ~= nil
		and fireBite(nearest.Target, nearest.Position) then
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
	if not biteReady() then return end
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
			local hitbox = hitboxHalf(threat.Model) + 3
			if math.abs(delta.Y) < 8 and flatDist <= hitbox
				and flatDist < nearestDist then
				nearest, nearestDist = threat, flatDist
			end
		end
	end
	if nearest and nearest.Target ~= nil
		and fireBite(nearest.Target, nearest.Position) then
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
	if not biteReady() then return end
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
			if math.abs(delta.Y) < 8 and flatDist <= hitboxHalf(threat.Model) + 3 then
				fireBite(threat.Target, threat.Position)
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
				-- Gigitan manual juga memakai cooldown queen yang sama
				state.LastBite = os.clock()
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
				elseif dist <= radius + 3 then
					-- Dulu radius+7: label hijau "aman" muncul di
					-- jarak 10 stud padahal gigitan tidak sampai.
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
	-- posisi queen. Bite dikirim tiap 0.85 dtk (cooldown queen).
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
	fireBite(boss.Target, boss.Position)
end

local function tryAutoFarm()
	if not networkerEvent then return end
	if os.clock() - state.LastFarmTick < 0.05 then return end
	state.LastFarmTick = os.clock()
	local character, humanoid, root = getQueen()
	if not humanoid or not root or humanoid.Health <= 0 then return end
	-- Matikan AutoRotate selama farm: kalau menyala, humanoid dan
	-- joystick ikut memutar queen melawan lookAt ke mob tiap tick,
	-- hasilnya karakter ngeblink dan kamera terasa menghadap
	-- ke belakang. Dipulihkan saat farm dimatikan/STOP ALL/X.
	humanoid.AutoRotate = false
	local mob, dist = nearestNpcMob(root.Position)
	if state.FarmTargetName and mob and mob.Name ~= state.FarmTargetName then
		for _, threat in ipairs(collectThreats(root.Position)) do
			-- FarmTargetName sudah termasuk awalan "NPC:" dari
			-- threat.Name; dulu dibandingkan dengan "NPC:" tambahan
			-- sehingga target lengket tidak pernah ketemu lagi.
			if threat.Name == state.FarmTargetName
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
		state.FarmArrivedAt = nil
		return
	end
	if state.FarmTargetName ~= mob.Name then
		state.FarmArrivedAt = nil
	end
	state.FarmTargetName = mob.Name
	-- Queen tetap di belakang mob (tidak mengorbit), berhenti
	-- StrikeDist stud di luar TEPI hitbox mob supaya gigitan
	-- sampai tapi tidak lengket masuk badan mob.
	local half = hitboxHalf(mob.Model)
	local offsetDist = half + math.clamp(state.StrikeDist, 0.5, 3.5)
	local behind = Vector3.new(0, 1, 0)
	if mob.Root then
		local look = mob.Root.CFrame.LookVector
		look = Vector3.new(look.X, 0, look.Z)
		if look.Magnitude > 0.1 then
			behind = -look.Unit * offsetDist + Vector3.new(0, 1, 0)
		end
	end
	local spot = mob.Position + behind

	-- PENTING: jangan snap root.CFrame langsung ke spot. Server
	-- menolak lompatan besar antar laporan "Here" (lihat
	-- teleportTo): visual queen memang pindah ke belakang mob,
	-- tapi posisi queen di server tetap di tempat farm dinyalakan,
	-- jadi gigitan divalidasi dari posisi lama dan damage tidak
	-- masuk. Pindah seperti teleportTo: PivotTo + laporkan
	-- "Here", dan untuk jarak jauh hop bertahap <=60 studs tiap
	-- 0,28 dtk seirama laporan Here game (tiap 0,25 dtk).
	local function placeQueen(pos)
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
		local cf = CFrame.lookAt(pos, mob.Position)
		if character and character.PivotTo then
			character:PivotTo(cf)
		else
			root.CFrame = cf
		end
		root.AssemblyLinearVelocity = Vector3.zero
	end
	local function reportHere(force)
		if force or os.clock() - (state.LastFarmHere or 0) >= 0.25 then
			state.LastFarmHere = os.clock()
			pcall(function() networkerEvent:FireServer("Here", true) end)
		end
	end

	local travel = spot - root.Position
	local travelDist = travel.Magnitude
	if travelDist > 12 then
		-- Masih perjalanan: belum menggigit sampai benar-benar
		-- tiba dan posisi baru diterima server.
		state.FarmArrivedAt = nil
		if os.clock() - (state.LastFarmMove or 0) < 0.28 then return end
		state.LastFarmMove = os.clock()
		local step = math.min(travelDist, 60)
		placeQueen(root.Position + travel.Unit * step)
		reportHere(true)
		addLog(("FARM menuju %s, sisa %.0f studs"):format(
			mob.Name, math.max(0, travelDist - step)))
		return
	end

	-- Sudah dekat: tahan posisi di belakang mob dan laporkan
	-- "Here" berkala supaya server mengunci posisi baru ini
	-- (settle seperti di teleportTo).
	placeQueen(spot)
	reportHere(false)
	if not state.FarmArrivedAt then
		state.FarmArrivedAt = os.clock()
	end
	local queenDist = (root.Position - mob.Position).Magnitude
	local settled = os.clock() - state.FarmArrivedAt >= 0.3
	if settled and queenDist <= half + 3.5
		and fireBite(mob.Target, mob.Position) then
		-- Log berkala biar jarak farm bisa dicek dari COPY log
		if os.clock() - (state.LastFarmLog or 0) >= 5 then
			state.LastFarmLog = os.clock()
			addLog(("FARM %s jarak=%.1f tepi=%.1f gap=%.1f"):format(
				mob.Name, queenDist, half, queenDist - half))
		end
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
addLog("Hub v48 siap.")
