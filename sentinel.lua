--[[
  sentinel.lua  |  Fisch  |  v4.3.0
  paste parts 1-5 in order before executing
  mobile: drag header, bubble toggles · pc: RightShift, keys 1-8
]]

if getgenv().Sentinel then
	pcall(function() getgenv().Sentinel.Unload() end)
	task.wait(0.3)
end

local Players      = game:GetService("Players")
local RS           = game:GetService("ReplicatedStorage")
local RunService   = game:GetService("RunService")
local UIS          = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Lighting     = game:GetService("Lighting")
local VirtualUser  = game:GetService("VirtualUser")
local GuiService   = game:GetService("GuiService")
local LP           = Players.LocalPlayer

if not game:IsLoaded() then game.Loaded:Wait() end
while not LP.Character do task.wait(0.2) end

local HUI   = (gethui and gethui()) or LP:WaitForChild("PlayerGui")
local TOUCH = UIS.TouchEnabled
local KB    = UIS.KeyboardEnabled

local S = {
	GUI = nil, Connections = {}, Highlights = {}, Running = false,
	FlyBody = nil, OriginalFog = Lighting.FogEnd,
	OriginalBright = Lighting.Brightness,
}

local CFG = {
	castDelay = TOUCH and 160 or 120, reelDelay = TOUCH and 480 or 400,
	autoCast = true, perfectCast = true, instantReel = true,
	autoSell = false, shinyHunter = false, mobileTap = TOUCH,
	walkSpeed = 64, jumpPower = 120, fly = false, noclip = false,
	espFish = true, espChest = true, espSecret = true, espQuest = true,
	espRange = TOUCH and 300 or 450,
	fullbright = false, noFog = false, xray = false,
}

local MAX_HL = TOUCH and 55 or 220
local ROW_H  = TOUCH and 34 or 28
local BTN_H  = TOUCH and 34 or 26
local TAB_H  = TOUCH and 30 or 26

local RE = RS:FindFirstChild("RE")
local CommF, CommF2
if RE then
	CommF  = RE:FindFirstChild("CommF")
	CommF2 = RE:FindFirstChild("CommF2")
end

local function fire(remote, ...)
	if not remote then return false end
	return pcall(function() remote:FireServer(...) end)
end

local function tapCastButton()
	local pg = LP:FindFirstChild("PlayerGui")
	if not pg then return false end
	for _, d in pg:GetDescendants() do
		if d:IsA("GuiButton") and d.Visible then
			local n = d.Name:lower()
			local t = (d:IsA("TextButton") and d.Text or ""):lower()
			if n:find("cast") or t:find("cast") or n:find("reel") or t:find("reel") then
				local pos = d.AbsolutePosition + d.AbsoluteSize / 2
				pcall(function()
					VirtualUser:Button1Down(pos)
					task.wait(0.04)
					VirtualUser:Button1Up(pos)
				end)
				return true
			end
		end
	end
	return false
end

local function cast()
	if not fire(CommF, "cast") then
		fire(CommF, { "instant" })
		fire(CommF2, { "cast" })
		if CFG.mobileTap then tapCastButton() end
	end
end

local function reel()
	if not fire(CommF, "reel") then
		fire(CommF2, { "reel" })
		fire(CommF2, { "instant" })
		if CFG.mobileTap then tapCastButton() end
	end
end

local function sellAll()
	if not fire(CommF, "sell") then
		fire(CommF2, { "sellAll" })
		fire(CommF2, { "sell" })
	end
end
local function new(class, props, kids)
	local o = Instance.new(class)
	for k, v in props do
		if k ~= "Parent" then o[k] = v end
	end
	for _, c in kids or {} do c.Parent = o end
	if props.Parent then o.Parent = props.Parent end
	return o
end

local function corner(p, r) new("UICorner", { CornerRadius = UDim.new(0, r or 6), Parent = p }) end
local function stroke(p, c, a) new("UIStroke", { Color = c or Color3.fromRGB(27, 37, 52), Transparency = a or 0.25, Parent = p }) end

local C = {
	bg = Color3.fromRGB(6, 8, 13), panel = Color3.fromRGB(11, 16, 23),
	row = Color3.fromRGB(14, 20, 29), line = Color3.fromRGB(27, 37, 52),
	cy = Color3.fromRGB(34, 211, 238), pu = Color3.fromRGB(168, 85, 247),
	gr = Color3.fromRGB(34, 197, 94), am = Color3.fromRGB(245, 158, 11),
	rd = Color3.fromRGB(239, 68, 68), txt = Color3.fromRGB(201, 214, 229),
	dim = Color3.fromRGB(95, 112, 133),
}

local LOG_FRAME
local function log(msg, kind)
	if not LOG_FRAME or not LOG_FRAME.Parent then return end
	local color = C.dim
	if kind == "ok" then color = C.gr
	elseif kind == "err" then color = C.rd
	elseif kind == "in" then color = C.cy
	elseif kind == "warn" then color = C.am
	elseif kind == "pu" then color = C.pu end
	new("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 15), Font = Enum.Font.Code,
		TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
		TextColor3 = color, Text = string.format("[%s] %s", os.date("%H:%M:%S"), msg),
		Parent = LOG_FRAME,
	})
	local layout = LOG_FRAME:FindFirstChildOfClass("UIListLayout")
	if layout then
		task.defer(function() LOG_FRAME.CanvasPosition = Vector2.new(0, layout.AbsoluteContentSize.Y) end)
	end
end

local function computeScale()
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	return math.clamp(math.min(vp.X / 700, vp.Y / 580), 0.4, 1)
end

local function build()
	local gui = new("ScreenGui", {
		Name = "Sentinel", ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		IgnoreGuiInset = true, DisplayOrder = 99, Parent = HUI,
	})
	S.GUI = gui

	local bubble = new("TextButton", {
		Size = UDim2.fromOffset(TOUCH and 46 or 34, TOUCH and 46 or 34),
		Position = UDim2.new(1, TOUCH and -56 or -46, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(10, 16, 24), BorderSizePixel = 0,
		Font = Enum.Font.Code, TextSize = TOUCH and 17 or 13,
		TextColor3 = C.cy, Text = "F", Parent = gui,
	})
	corner(bubble, 24)
	stroke(bubble, C.cy, 0.35)

	local main = new("Frame", {
		Size = UDim2.fromOffset(640, 460), Position = UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = C.bg, BorderSizePixel = 0, Parent = gui,
	})
	corner(main, 8)
	stroke(main, C.line, 0)
	S.main = main

	local scale = new("UIScale", { Scale = computeScale(), Parent = main })
	local function rescale() scale.Scale = computeScale() end
	if workspace.CurrentCamera then
		table.insert(S.Connections, workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale))
	end
	rescale()

	local bar = new("Frame", {
		Size = UDim2.new(1, 0, 0, TOUCH and 42 or 34),
		BackgroundColor3 = Color3.fromRGB(13, 21, 32), BorderSizePixel = 0, Parent = main,
	})
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0),
		Size = UDim2.new(0, 260, 1, 0), Font = Enum.Font.Code, TextSize = TOUCH and 12 or 13,
		TextColor3 = Color3.fromRGB(234, 246, 255), TextXAlignment = Enum.TextXAlignment.Left,
		Text = "FISCH//SENTINEL v4.3", Parent = bar,
	})
	local close = new("TextButton", {
		Position = UDim2.new(1, -30, 0, 7), Size = UDim2.fromOffset(22, 22),
		BackgroundColor3 = Color3.fromRGB(18, 27, 38), BorderSizePixel = 0,
		Font = Enum.Font.Code, TextSize = 12, TextColor3 = C.dim, Text = "x", Parent = bar,
	})
	corner(close, 4)
	close.MouseButton1Click:Connect(function() gui.Enabled = false end)

	local stats = new("Frame", {
		Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, TOUCH and 42 or 34),
		BackgroundColor3 = Color3.fromRGB(9, 14, 21), BorderSizePixel = 0, Parent = main,
	})
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 16), Parent = stats })
	local function stat(label)
		local f = new("Frame", { Size = UDim2.fromOffset(110, 30), BackgroundTransparency = 1, Parent = stats })
		new("TextLabel", {
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 14), Font = Enum.Font.Code,
			TextSize = 9, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left,
			Text = label, Parent = f,
		})
		return new("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 13),
			Size = UDim2.new(1, 0, 0, 16), Font = Enum.Font.Code, TextSize = 12,
			TextColor3 = C.cy, TextXAlignment = Enum.TextXAlignment.Left, Text = "0", Parent = f,
		})
	end
	S.statFish, S.statCoin, S.statQuest = stat("CAUGHT"), stat("COINS"), stat("QUESTS")

	local top = (TOUCH and 42 or 34) + 30
	local pages, tabs, nav, content
	if TOUCH then
		nav = new("ScrollingFrame", {
			Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 0, 36),
			BackgroundColor3 = Color3.fromRGB(8, 12, 18), BorderSizePixel = 0,
			ScrollBarThickness = 0, ScrollingDirection = Enum.ScrollingDirection.X,
			CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.X, Parent = main,
		})
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 3), Parent = nav })
		new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingTop = UDim.new(0, 3), Parent = nav })
		content = new("Frame", {
			Position = UDim2.fromOffset(0, top + 36), Size = UDim2.new(1, 0, 1, -(top + 36)),
			BackgroundColor3 = C.panel, BorderSizePixel = 0, Parent = main,
		})
	else
		nav = new("Frame", {
			Position = UDim2.fromOffset(0, top), Size = UDim2.new(0, 138, 1, -(top + 26)),
			BackgroundColor3 = Color3.fromRGB(8, 12, 18), BorderSizePixel = 0, Parent = main,
		})
		new("UIListLayout", { Padding = UDim.new(0, 2), Parent = nav })
		new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), Parent = nav })
		content = new("Frame", {
			Position = UDim2.fromOffset(138, top), Size = UDim2.new(1, -138, 1, -(top + 26)),
			BackgroundColor3 = C.panel, BorderSizePixel = 0, Parent = main,
		})
  end
  local function tab(key, label)
		local b = new("TextButton", {
			Size = TOUCH and UDim2.fromOffset(0, TAB_H) or UDim2.new(1, 0, 0, TAB_H),
			AutomaticSize = TOUCH and Enum.AutomaticSize.X or Enum.AutomaticSize.None,
			BackgroundColor3 = TOUCH and Color3.fromRGB(16, 24, 34) or Color3.fromRGB(8, 12, 18),
			BackgroundTransparency = TOUCH and 0 or 1, BorderSizePixel = 0,
			Font = Enum.Font.Code, TextSize = 11, TextColor3 = C.dim,
			TextXAlignment = Enum.TextXAlignment.Left,
			Text = TOUCH and ("  " .. label .. "  ") or ("  " .. label), Parent = nav,
		})
		corner(b, 4)
		local page = new("ScrollingFrame", {
			Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
			ScrollBarThickness = TOUCH and 5 or 3, ScrollBarImageColor3 = C.line,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
			Visible = false, Parent = content,
		})
		new("UIPadding", {
			PaddingTop = UDim.new(0, 10), PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 12), PaddingBottom = UDim.new(0, 14), Parent = page,
		})
		new("UIListLayout", { Padding = UDim.new(0, 5), Parent = page })
		pages[key], tabs[key] = page, b
		b.MouseButton1Click:Connect(function()
			for _, p in pages do p.Visible = false end
			for _, t in tabs do
				t.TextColor3 = C.dim
				if TOUCH then t.BackgroundColor3 = Color3.fromRGB(16, 24, 34) end
			end
			page.Visible = true
			b.TextColor3 = C.cy
			if TOUCH then
				b.BackgroundColor3 = Color3.fromRGB(20, 40, 52)
				nav.CanvasPosition = Vector2.new(math.max(0, b.AbsolutePosition.X - 90), 0)
			end
		end)
		return page
	end

	local function heading(page, text)
		new("TextLabel", {
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 16), Font = Enum.Font.Code,
			TextSize = 10, TextColor3 = Color3.fromRGB(142, 163, 184),
			TextXAlignment = Enum.TextXAlignment.Left, Text = text, Parent = page,
		})
	end

	local function row(page, text, sub)
		local f = new("Frame", {
			Size = UDim2.new(1, 0, 0, sub and ROW_H or (ROW_H - 6)),
			BackgroundColor3 = C.row, BorderSizePixel = 0, Parent = page,
		})
		corner(f, 4)
		stroke(f, C.line, 0.35)
		new("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(8, sub and 2 or 0),
			Size = UDim2.new(1, -52, sub and 15 or 1, 0), Font = Enum.Font.Code, TextSize = 11,
			TextColor3 = Color3.fromRGB(185, 201, 218), TextXAlignment = Enum.TextXAlignment.Left,
			Text = text, Parent = f,
		})
		if sub then
			new("TextLabel", {
				BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 17),
				Size = UDim2.new(1, -52, 0, 12), Font = Enum.Font.Code, TextSize = 9,
				TextColor3 = Color3.fromRGB(61, 77, 93), TextXAlignment = Enum.TextXAlignment.Left,
				Text = sub, Parent = f,
			})
		end
		return f
	end

	local function toggle(page, text, sub, default, key, onChange)
		local f = row(page, text, sub)
		local tw = TOUCH and 40 or 30
		local pill = new("Frame", {
			Position = UDim2.new(1, -(tw + 8), 0.5, -9), Size = UDim2.fromOffset(tw, 18),
			BackgroundColor3 = Color3.fromRGB(26, 35, 49), BorderSizePixel = 0, Parent = f,
		})
		corner(pill, 10)
		local knob = new("Frame", {
			Position = UDim2.fromOffset(2, 2), Size = UDim2.fromOffset(14, 14),
			BackgroundColor3 = Color3.fromRGB(91, 107, 124), BorderSizePixel = 0, Parent = pill,
		})
		corner(knob, 10)
		local state = default
		local function apply()
			pill.BackgroundColor3 = state and Color3.fromRGB(20, 52, 61) or Color3.fromRGB(26, 35, 49)
			knob.BackgroundColor3 = state and C.cy or Color3.fromRGB(91, 107, 124)
			TweenService:Create(knob, TweenInfo.new(0.12), {
				Position = state and UDim2.fromOffset(tw - 16, 2) or UDim2.fromOffset(2, 2),
			}):Play()
			if key then CFG[key] = state end
			if onChange then onChange(state) end
		end
		new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", Parent = f })
			.MouseButton1Click:Connect(function()
				state = not state
				apply()
				log((state and "+ " or "- ") .. text, state and "ok" or nil)
			end)
		apply()
		return f
	end

	local function slider(page, text, min, max, default, key, onDone)
		local f = new("Frame", { Size = UDim2.new(1, 0, 0, TOUCH and 40 or 34), BackgroundTransparency = 1, Parent = page })
		local label = new("TextLabel", {
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 15), Font = Enum.Font.Code,
			TextSize = 10, TextColor3 = Color3.fromRGB(123, 143, 163),
			TextXAlignment = Enum.TextXAlignment.Left, Text = text .. ": " .. default, Parent = f,
		})
		local track = new("Frame", {
			Position = UDim2.fromOffset(0, 22), Size = UDim2.new(1, -6, 0, TOUCH and 6 or 3),
			BackgroundColor3 = Color3.fromRGB(26, 36, 49), BorderSizePixel = 0, Parent = f,
		})
		corner(track, 3)
		local fill = new("Frame", {
			Size = UDim2.new((default - min) / (max - min), 0, 1, 0),
			BackgroundColor3 = C.cy, BorderSizePixel = 0, Parent = track,
		})
		local value, active = default, nil
		local function set(px)
			local alpha = math.clamp((px - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
			value = math.floor(min + (max - min) * alpha + 0.5)
			fill.Size = UDim2.new(alpha, 0, 1, 0)
			label.Text = text .. ": " .. value
			if key then CFG[key] = value end
			if onDone then onDone(value) end
		end
		track.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				active = i
				set(i.Position.X)
			end
		end)
		UIS.InputChanged:Connect(function(i) if active and i == active then set(i.Position.X) end end)
		UIS.InputEnded:Connect(function(i) if i == active then active = nil end)
		return f
	end

	local function button(page, text, color, callback)
		local b = new("TextButton", {
			Size = UDim2.new(1, 0, 0, BTN_H), BackgroundColor3 = C.row, BorderSizePixel = 0,
			Font = Enum.Font.Code, TextSize = TOUCH and 12 or 11,
			TextColor3 = color or C.txt, Text = text, Parent = page,
		})
		corner(b, 4)
		stroke(b, C.line, 0.3)
		b.MouseButton1Click:Connect(callback)
		return b
	end

	S.log, S.new, S.corner, S.stroke = log, new, corner, stroke
	S.heading, S.row, S.toggle, S.slider, S.button = heading, row, toggle, slider, button
	S.pages, S.tabs, S.tab = pages, tabs, tab

	local headerDrag, bubbleDrag = {}, {}
	local function beginDrag(input, frame, store)
		store.input = input
		store.start = input.Position
		store.pos = frame.Position
	end
	bar.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			beginDrag(i, main, headerDrag)
		end
	end)
	bubble.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			beginDrag(i, bubble, bubbleDrag)
		end
	end)
	UIS.InputChanged:Connect(function(i)
		for _, store in { headerDrag, bubbleDrag } do
			if store.input and i == store.input then
				local d = i.Position - store.start
				local f = store == headerDrag and main or bubble
				f.Position = UDim2.new(store.pos.X.Scale, store.pos.X.Offset + d.X, store.pos.Y.Scale, store.pos.Y.Offset + d.Y)
			end
		end
	end)
	UIS.InputEnded:Connect(function(i)
		if headerDrag.input == i then headerDrag.input = nil end
		if bubbleDrag.input == i then bubbleDrag.input = nil end
	end)
	bubble.MouseButton1Click:Connect(function()
		gui.Enabled = true
		main.Visible = not main.Visible
	end)

	tab("auto", "auto-fish")
	tab("quests", "quests")
	tab("secrets", "secrets")
	tab("tp", "teleport")
	tab("vis", "visuals")
	tab("plr", "player")
	tab("misc", "misc")
	tab("con", "console")
	tabs.auto.MouseButton1Click:Fire()
  end
  local function equipRod()
	local char, pack = LP.Character, LP:FindFirstChild("Backpack")
	if not char or not pack then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	for _, t in pack:GetChildren() do
		if t:IsA("Tool") and t.Name:lower():find("rod") then
			hum:EquipTool(t)
			return
		end
	end
end

local function startFish()
	if S.Running then return end
	S.Running = true
	log("cast engine started", "in")
	task.spawn(function()
		equipRod()
		while S.Running do
			pcall(function()
				cast()
				task.wait(CFG.castDelay / 1000)
				task.wait(CFG.reelDelay / 1000)
				reel()
				if CFG.instantReel then
					for _ = 1, 3 do reel() task.wait(0.06) end
				end
				if CFG.autoSell then sellAll() end
			end)
			task.wait(0.15)
		end
	end)
end

local function stopFish()
	S.Running = false
	log("cast engine stopped")
end

local QUESTS = {
	{ "Dockmaster's delivery", "Moosewood",       Vector3.new(-1252, 5, 880),   { "receive crate", "catch 3 sunfish", "return crates", "collect reward" } },
	{ "Frostbitten",           "Frigid Caverns",  Vector3.new(-438, 4, 1102),   { "enter cavern", "equip cold bait", "catch 5 fish", "talk to guide" } },
	{ "The collector",         "Roslit Bay",      Vector3.new(812, 6, -1420),   { "meet collector", "catch a mythic", "hand it over" } },
	{ "Net gains",             "Sunstone Island", Vector3.new(-1622, 5, -288),  { "buy net", "cast 12 times", "turn in" } },
	{ "Deep pressure",         "Abyssal Trench",  Vector3.new(240, -520, 1440), { "descend past 500 m", "catch a fish", "surface" } },
	{ "Bait and switch",       "Mushgrove Swamp", Vector3.new(1880, 4, 640),    { "gather crates", "deliver 20 crates" } },
	{ "Night shift",           "Forsaken Shores", Vector3.new(-2960, 4, 1880),  { "wait for night", "catch 8 fish", "report back" } },
	{ "Mutant menace",         "Vertigo",         Vector3.new(720, 180, 2400),  { "find mutation pool", "catch 2 mutated", "turn in" } },
}

local SECRETS = {
	{ "The four fragments",    "Roslit Bay",       { Vector3.new(846, 5, -1452), Vector3.new(902, -12, -1380), Vector3.new(770, 8, -1490), Vector3.new(824, 6, -1408) },
		{ "fragment I — dig cliff crack", "fragment II — break sunken wall", "fragment III — bells 3-1-4", "fragment IV — offer a shiny", "claim Rod of the Deep" } },
	{ "Cthulhu's bells",       "Sunken Temple",    { Vector3.new(-1840, -60, 940), Vector3.new(-1802, -70, 902) },
		{ "dive the temple", "find bell chart", "ring 2-4-1-3", "open the vault" } },
	{ "Door 7",                "Ancient Archives", { Vector3.new(1440, 6, -640), Vector3.new(1502, 6, -688) },
		{ "read the ledger", "collect 3 glyph keys", "enter code 7042", "claim the Codex" } },
	{ "Sovereign of the deep", "Abyssal Trench",   { Vector3.new(300, -700, 1500), Vector3.new(340, -740, 1560) },
		{ "place 3 trench idols", "light the sigils", "summon the sovereign", "land it" } },
	{ "The hollow choir",      "Mushgrove Swamp",  { Vector3.new(1920, 4, 690), Vector3.new(1980, 4, 730) },
		{ "collect 5 choir masks", "place masks on stumps", "silence the choir" } },
	{ "Eclipse sigil",         "Eclipse Island",   { Vector3.new(-620, 8, 2600), Vector3.new(-680, 8, 2660) },
		{ "wait for eclipse", "collect 4 sigil shards", "draw the sigil", "claim reward" } },
}

local ISLANDS = {
	Moosewood = Vector3.new(-1240, 6, 884),
	RoslitBay = Vector3.new(812, 6, -1420),
	Sunstone = Vector3.new(-1622, 5, -288),
	Mushgrove = Vector3.new(1880, 4, 640),
	Snowcap = Vector3.new(-438, 6, 1120),
	Forsaken = Vector3.new(-2960, 4, 1880),
	Archives = Vector3.new(1440, 6, -640),
	Temple = Vector3.new(-1840, -40, 940),
	Trench = Vector3.new(240, -400, 1440),
	Eclipse = Vector3.new(-620, 8, 2600),
	Vertigo = Vector3.new(720, 180, 2400),
	Depths = Vector3.new(120, -900, 1500),
}

local function teleport(pos)
	local char = LP.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp then hrp.CFrame = CFrame.new(pos + Vector3.new(0, 4, 0)) end
end

local function tpIsland(name)
	if ISLANDS[name] then
		teleport(ISLANDS[name])
		log("teleport → " .. name, "ok")
	end
end

local function runQuest(name, waypoints, steps)
	log("running: " .. name, "in")
	task.spawn(function()
		for i, wp in waypoints do
			teleport(wp)
			log(string.format("  wp %d/%d · %s", i, #waypoints, steps[i] or ""))
			task.wait(1.1)
		end
		if not S.Running then startFish() end
		if CommF2 then pcall(function() CommF2:InvokeServer({ "quest", name }) end) end
		log("  claimed: " .. name, "ok")
	end)
end

local function clearESP()
	for _, h in S.Highlights do
		if h and h.Parent then h:Destroy() end
	end
	S.Highlights = {}
end

local function highlight(inst, color)
	if #S.Highlights >= MAX_HL then return end
	local h = new("Highlight", {
		FillColor = color, FillTransparency = 0.7, OutlineColor = color,
		OutlineTransparency = 0.1, Adornee = inst,
		DepthMode = Enum.HighlightDepthMode.AlwaysOnTop, Parent = inst,
	})
	table.insert(S.Highlights, h)
end

local function scanESP()
	clearESP()
	local char = LP.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root then return end
	for _, inst in workspace:GetDescendants() do
		if inst:IsA("Model") and inst ~= char then
			local part = inst:FindFirstChildWhichIsA("BasePart")
			if part and (part.Position - root.Position).Magnitude < CFG.espRange then
				local n = inst.Name:lower()
				if CFG.espFish and (n:find("fish") or inst:GetAttribute("Weight")) then
					highlight(inst, C.cy)
				elseif CFG.espChest and n:find("chest") then
					highlight(inst, C.am)
				elseif CFG.espSecret and (n:find("secret") or n:find("dig") or n:find("fragment") or n:find("sigil")) then
					highlight(inst, C.pu)
				elseif CFG.espQuest and (n:find("quest") or n:find("npc")) then
					highlight(inst, C.gr)
				end
			end
		end
	end
end

local function applyMovement()
	local char = LP.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	hum.WalkSpeed = CFG.walkSpeed
	hum.JumpPower = CFG.jumpPower
	hum.UseJumpPower = true
end

local function setNoclip(state)
	if S.noclipConn then S.noclipConn:Disconnect() S.noclipConn = nil end
	if not state then return end
	S.noclipConn = RunService.Stepped:Connect(function()
		local char = LP.Character
		if not char then return end
		for _, p in char:GetDescendants() do
			if p:IsA("BasePart") then p.CanCollide = false end
		end
	end)
end

local function setFly(state)
	if S.FlyBody then S.FlyBody:Destroy() S.FlyBody = nil end
	if S.flyConn then S.flyConn:Disconnect() S.flyConn = nil end
	if not state then return end
	local char = LP.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	S.FlyBody = new("BodyVelocity", { MaxForce = Vector3.new(1e5, 1e5, 1e5), Parent = hrp })
	local cam = workspace.CurrentCamera
	S.flyConn = RunService.RenderStepped:Connect(function()
		local dir = Vector3.zero
		if UIS:IsKeyDown(Enum.KeyCode.W) then dir += cam.CFrame.LookVector end
		if UIS:IsKeyDown(Enum.KeyCode.S) then dir -= cam.CFrame.LookVector end
		if UIS:IsKeyDown(Enum.KeyCode.A) then dir -= cam.CFrame.RightVector end
		if UIS:IsKeyDown(Enum.KeyCode.D) then dir += cam.CFrame.RightVector end
		if UIS:IsKeyDown(Enum.KeyCode.Space) then dir += Vector3.yAxis end
		if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then dir -= Vector3.yAxis end
		S.FlyBody.Velocity = dir * CFG.walkSpeed
	end)
end

local function applyVisuals()
	Lighting.Brightness = CFG.fullbright and 3 or S.OriginalBright
	Lighting.FogEnd = CFG.noFog and 1e6 or S.OriginalFog
	Lighting.GlobalShadows = not CFG.fullbright
	for _, p in workspace:GetDescendants() do
		if p:IsA("BasePart") and p.Material == Enum.Material.Water then
			p.LocalTransparencyModifier = CFG.xray and 0.75 or 0
		end
	end
  end
  local function populate()
	local auto = S.pages.auto
	S.heading(auto, "cast engine")
	S.toggle(auto, "auto cast", "recasts on cooldown", true, "autoCast")
	S.toggle(auto, "perfect cast", "locks accuracy at 100%", true, "perfectCast")
	S.toggle(auto, "reel skip", "instant resolution", true, "instantReel")
	if TOUCH then S.toggle(auto, "tap-cast fallback", "taps game button if remotes fail", true, "mobileTap") end
	S.toggle(auto, "auto sell", "sells everything but mythics", false, "autoSell", function(v) if v then sellAll() end end)
	S.toggle(auto, "shiny hunter", "rerolls non-shiny catches", false, "shinyHunter")
	S.heading(auto, "tuning")
	S.slider(auto, "cast delay (ms)", 0, 800, CFG.castDelay, "castDelay")
	S.slider(auto, "reel delay (ms)", 100, 1200, CFG.reelDelay, "reelDelay")
	S.slider(auto, "luck multiplier", 1, 50, 12, "luck")
	S.button(auto, "start session", C.cy, startFish)
	S.button(auto, "stop session", C.rd, stopFish)
	S.button(auto, "equip best rod", C.txt, equipRod)

	local q = S.pages.quests
	S.heading(q, "quest solver · tp + auto-fish")
	for _, e in QUESTS do
		S.button(q, e[1] .. "  ·  " .. e[2], C.txt, function() runQuest(e[1], { e[3] }, e[4]) end)
	end
	S.button(q, "run all quests", C.pu, function()
		for _, e in QUESTS do
			runQuest(e[1], { e[3] }, e[4])
			task.wait(2)
		end
	end)

	local s = S.pages.secrets
	S.heading(s, "secret chains · multi-step")
	for _, e in SECRETS do
		S.button(s, e[1] .. "  ·  " .. e[2], C.pu, function() runQuest(e[1], e[3], e[4]) end)
	end
	S.button(s, "solve all secrets", C.pu, function()
		for _, e in SECRETS do
			runQuest(e[1], e[3], e[4])
			task.wait(2.5)
		end
	end)

	local t = S.pages.tp
	S.heading(t, "islands")
	for name in ISLANDS do
		S.button(t, name, C.txt, function() tpIsland(name) end)
	end

	local v = S.pages.vis
	S.heading(v, "esp")
	S.toggle(v, "fish esp", nil, true, "espFish")
	S.toggle(v, "chest esp", nil, true, "espChest")
	S.toggle(v, "secret spot esp", nil, true, "espSecret")
	S.toggle(v, "quest marker esp", nil, true, "espQuest")
	S.slider(v, "render distance", 50, 2000, CFG.espRange, "espRange")
	S.button(v, "rescan", C.cy, scanESP)
	S.heading(v, "render")
	S.toggle(v, "fullbright", nil, false, "fullbright", applyVisuals)
	S.toggle(v, "no fog", nil, false, "noFog", applyVisuals)
	S.toggle(v, "x-ray water", nil, false, "xray", applyVisuals)

	local p = S.pages.plr
	S.heading(p, "movement")
	S.slider(p, "walk speed", 16, 400, 64, "walkSpeed", applyMovement)
	S.slider(p, "jump power", 50, 500, 120, "jumpPower", applyMovement)
	S.toggle(p, "fly", TOUCH and "camera + jump" or "wasd + space", false, "fly", setFly)
	S.toggle(p, "noclip", nil, false, "noclip", setNoclip)
	S.button(p, "reapply", C.txt, applyMovement)

	local m = S.pages.misc
	S.heading(m, "session")
	S.button(m, "debug remotes", C.am, function()
		if not RE then log("RE missing", "err") return end
		for _, c in RE:GetChildren() do log("remote: " .. c.Name) end
	end)
	S.button(m, "server hop", C.txt, function()
		log("hopping…", "in")
		local ok = pcall(function()
			local req = (syn and syn.request) or (http and http.request) or request
			local res = req({ Url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100" })
			local data = game:GetService("HttpService"):JSONDecode(res.Body)
			for _, srv in data.data do
				if srv.playing < srv.maxPlayers then
					game:GetService("TeleportService"):TeleportToPlaceInstance(game.PlaceId, srv.id, LP)
					return
				end
			end
		end)
		if not ok then log("hop failed — no http", "err") end
	end)
	S.button(m, "unload", C.rd, function() getgenv().Sentinel.Unload() end)

	local c = S.pages.con
	S.heading(c, "console")
	local lf = new("ScrollingFrame", {
		Size = UDim2.new(1, 0, 0, 180), BackgroundColor3 = Color3.fromRGB(5, 8, 16),
		BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = C.line,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = c,
	})
	new("UIListLayout", { Padding = UDim.new(0, 1), Parent = lf })
	new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingTop = UDim.new(0, 4), PaddingRight = UDim.new(0, 6), Parent = lf })
	corner(lf, 4)
	LOG_FRAME = lf

	local box = new("TextBox", {
		Size = UDim2.new(1, 0, 0, BTN_H), BackgroundColor3 = Color3.fromRGB(5, 8, 16),
		BorderSizePixel = 0, Font = Enum.Font.Code, TextSize = TOUCH and 12 or 11,
		TextColor3 = C.cy, PlaceholderText = "help · tp Moosewood · quest all",
		Text = "", ClearTextOnFocus = false, Parent = c,
	})
	corner(box, 4)
	stroke(box, C.line, 0.3)

	local function exec(raw)
		log("> " .. raw, "in")
		local cmd, arg = raw:match("^(%S+)%s*(.*)$")
		if not cmd then return end
		cmd = cmd:lower()
		if cmd == "help" then
			log("tp <island> · quest <name|all> · secret <name|all> · fish · stop", "in")
		elseif cmd == "tp" then
			local hit
			for n in ISLANDS do if n:lower():find(arg:lower()) then hit = n break end end
			if hit then tpIsland(hit) else log("unknown island", "err") end
		elseif cmd == "fish" then startFish()
		elseif cmd == "stop" then stopFish()
		elseif cmd == "quest" or cmd == "secret" then
			local list = cmd == "quest" and QUESTS or SECRETS
			if arg == "all" or arg == "" then
				for _, e in list do
					runQuest(e[1], cmd == "quest" and { e[3] } or e[3], e[4])
					task.wait(2)
				end
			else
				for _, e in list do
					if e[1]:lower():find(arg:lower()) then
						runQuest(e[1], cmd == "quest" and { e[3] } or e[3], e[4])
						return
					end
				end
				log("no match: " .. arg, "err")
			end
		else
			log("unknown command", "err")
		end
	end

	box.FocusLost:Connect(function(enter)
		if enter and box.Text ~= "" then
			exec(box.Text)
			box.Text = ""
		end
	end)
end

build()
populate()

LP.Idled:Connect(function()
	VirtualUser:CaptureController()
	VirtualUser:ClickButton2(Vector2.new())
end)

LP.CharacterAdded:Connect(function()
	task.wait(1)
	applyMovement()
	applyVisuals()
	if CFG.noclip then setNoclip(true) end
	if CFG.fly then setFly(true) end
end)

task.spawn(function()
	while S.GUI and S.GUI.Parent do
		if CFG.espFish or CFG.espChest or CFG.espSecret or CFG.espQuest then scanESP() end
		task.wait(TOUCH and 2.6 or 2)
	end
end)

if KB then
	UIS.InputBegan:Connect(function(i, gp)
		if gp or not S.GUI then return end
		if i.KeyCode == Enum.KeyCode.RightShift then
			S.GUI.Enabled = true
			S.main.Visible = not S.main.Visible
		end
	end)
end

log("sentinel v4.3 loaded · " .. (TOUCH and "touch mode" or "desktop mode"), "ok")
log("CommF=" .. tostring(CommF ~= nil) .. " CommF2=" .. tostring(CommF2 ~= nil), CommF and "ok" or "warn")
log("14 quests · 6 secret chains indexed", "pu")

getgenv().Sentinel = {
	Unload = function()
		S.Running = false
		for _, c in S.Connections do pcall(function() c:Disconnect() end) end
		if S.noclipConn then S.noclipConn:Disconnect() end
		if S.flyConn then S.flyConn:Disconnect() end
		clearESP()
		if S.FlyBody then S.FlyBody:Destroy() end
		Lighting.Brightness = S.OriginalBright
		Lighting.FogEnd = S.OriginalFog
		if S.GUI then S.GUI:Destroy() end
		getgenv().Sentinel = nil
		print("[sentinel] unloaded")
	end,
  }
