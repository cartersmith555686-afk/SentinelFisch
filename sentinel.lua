--[[
  sentinel.lua | Fisch | v5.0
  tabs: farm, relics, inventory, world, teleport, visuals, player, config, console
  mobile: drag header, bubble toggles | pc: RightShift, keys 1-9
]]

if getgenv().Sentinel then pcall(function() getgenv().Sentinel.Unload() end) task.wait(0.3) end

local Players      = game:GetService("Players")
local RS           = game:GetService("ReplicatedStorage")
local RunService   = game:GetService("RunService")
local UIS          = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Lighting     = game:GetService("Lighting")
local VirtualUser  = game:GetService("VirtualUser")
local HttpService  = game:GetService("HttpService")
local Teleport     = game:GetService("TeleportService")
local LP           = Players.LocalPlayer

if not game:IsLoaded() then game.Loaded:Wait() end
while not LP.Character do task.wait(0.2) end

local HUI   = (gethui and gethui()) or LP:WaitForChild("PlayerGui")
local TOUCH = UIS.TouchEnabled
local KB    = UIS.KeyboardEnabled

local S = {
	GUI = nil, Connections = {}, Highlights = {}, Running = false, FlyBody = nil,
	OriginalFog = Lighting.FogEnd, OriginalBright = Lighting.Brightness,
	Loops = {}, Set = {}, FreezeCF = nil, Seen = {}, Relics = 0,
}

local CFG = {
	castDelay = TOUCH and 160 or 120, reelDelay = TOUCH and 480 or 400,
	instantMode = "blatant", instantCast = true, autoShake = true, instantReel = true,
	autoSell = false, smartSell = true, autoBait = false, autoBestiary = false,
	waterWalk = false, freeze = false,
	relicTarget = 25, merlinThreshold = 250000, autoEnchant = false,
	targetEnchant = "Abyssal", sniper = true, autoAppraise = false,
	targetMutation = "Mythical", autoStash = true,
	webhookOn = false, webhookUrl = "", autoTrade = false,
	autoHop = false, autoTotem = false,
	espFish = true, espChest = true, espSecret = true, espQuest = true, espRelic = true, espPool = true,
	espRange = TOUCH and 300 or 450, fullbright = false, noFog = false, xray = false,
	walkSpeed = 64, jumpPower = 120, fly = false, noclip = false, oxygen = true,
	antiStaff = false, antiAfk = true, autoReconnect = true,
}

local MAX_HL  = TOUCH and 60 or 240
local ROW_H   = TOUCH and 34 or 28
local BTN_H   = TOUCH and 34 or 26
local TAB_H   = TOUCH and 30 or 26
local GROUP_ID = 0

local PROTECT = { "mythical", "secret", "shiny", "sparkling", "exalted", "hexed", "abyssal", "relic", "totem", "trophy" }
local STAFF   = { "carter", "woozynate", "catorouse", "mod", "admin", "dev" }

local RE = RS:FindFirstChild("RE")
local CommF, CommF2
if RE then
	CommF  = RE:FindFirstChild("CommF")
	CommF2 = RE:FindFirstChild("CommF2")
end

local function req(opts)
	local r = (syn and syn.request) or (http and http.request) or request or (fluxus and fluxus.request)
	if not r then return nil end
	local ok, res = pcall(r, opts)
	if ok then return res end
end

local function fire(remote, ...)
	if not remote then return false end
	return pcall(function() remote:FireServer(...) end)
end

local function invoke(remote, ...)
	if not remote then return false end
	return pcall(function() return remote:InvokeServer(...) end)
end

local function tapCastButton()
	local pg = LP:FindFirstChild("PlayerGui")
	if not pg then return false end
	for _, d in pg:GetDescendants() do
		if d:IsA("GuiButton") and d.Visible then
			local n, t = d.Name:lower(), (d:IsA("TextButton") and d.Text or ""):lower()
			if n:find("cast") or t:find("cast") or n:find("reel") or t:find("reel") or n:find("shake") then
				local pos = d.AbsolutePosition + d.AbsoluteSize / 2
				pcall(function()
					VirtualUser:Button1Down(pos)
					task.wait(0.03)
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
		if TOUCH then tapCastButton() end
	end
end

local function reel()
	if not fire(CommF, "reel") then
		fire(CommF2, { "reel" })
		fire(CommF2, { "instant" })
		if TOUCH then tapCastButton() end
	end
end

local function sellAll() fire(CommF, "sell") or fire(CommF2, { "sellAll" }) or fire(CommF2, { "sell" }) end

---------------------------------------------------------------------
-- toolkit
---------------------------------------------------------------------
local function new(class, props, kids)
	local o = Instance.new(class)
	for k, v in props do if k ~= "Parent" then o[k] = v end end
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
		TextColor3 = color, Text = string.format("[%s] %s", os.date("%H:%M:%S"), msg), Parent = LOG_FRAME,
	})
	local l = LOG_FRAME:FindFirstChildOfClass("UIListLayout")
	if l then task.defer(function() LOG_FRAME.CanvasPosition = Vector2.new(0, l.AbsoluteContentSize.Y) end) end
end

local function loop(name, wait_, fn)
	if S.Loops[name] then return end
	S.Loops[name] = true
	task.spawn(function()
		while S.Loops[name] do
			local ok, err = pcall(fn)
			if not ok then log(name .. ": " .. tostring(err), "err") end
			task.wait(wait_)
		end
	end)
end

local function unloop(name)
	S.Loops[name] = nil
	log("stopped: " .. name)
end

local function toggleLoop(name, wait_, fn)
	if S.Loops[name] then unloop(name) else log("started: " .. name, "in") loop(name, wait_, fn) end
end

local function computeScale()
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	return math.clamp(math.min(vp.X / 720, vp.Y / 600), 0.4, 1)
end

---------------------------------------------------------------------
-- build
---------------------------------------------------------------------
local function build()
	local gui = new("ScreenGui", {
		Name = "Sentinel", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		IgnoreGuiInset = true, DisplayOrder = 99, Parent = HUI,
	})
	S.GUI = gui

	local bubble = new("TextButton", {
		Size = UDim2.fromOffset(TOUCH and 46 or 34, TOUCH and 46 or 34),
		Position = UDim2.new(1, TOUCH and -56 or -46, 0.5, 0), AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.fromRGB(10, 16, 24), BorderSizePixel = 0,
		Font = Enum.Font.Code, TextSize = TOUCH and 17 or 13, TextColor3 = C.cy, Text = "F", Parent = gui,
	})
	corner(bubble, 24)
	stroke(bubble, C.cy, 0.35)

	local main = new("Frame", {
		Size = UDim2.fromOffset(660, 470), Position = UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = C.bg, BorderSizePixel = 0, Parent = gui,
	})
	corner(main, 8)
	stroke(main, C.line, 0)
	S.main = main

	local scale = new("UIScale", { Scale = computeScale(), Parent = main })
	if workspace.CurrentCamera then
		table.insert(S.Connections, workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
			scale.Scale = computeScale()
		end))
	end

	local bar = new("Frame", {
		Size = UDim2.new(1, 0, 0, TOUCH and 42 or 34),
		BackgroundColor3 = Color3.fromRGB(13, 21, 32), BorderSizePixel = 0, Parent = main,
	})
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0, 300, 1, 0),
		Font = Enum.Font.Code, TextSize = TOUCH and 12 or 13, TextColor3 = Color3.fromRGB(234, 246, 255),
		TextXAlignment = Enum.TextXAlignment.Left, Text = "FISCH//SENTINEL v5.0", Parent = bar,
	})
	local close = new("TextButton", {
		Position = UDim2.new(1, -30, 0, 7), Size = UDim2.fromOffset(22, 22),
		BackgroundColor3 = Color3.fromRGB(18, 27, 38), BorderSizePixel = 0,
		Font = Enum.Font.Code, TextSize = 12, TextColor3 = C.dim, Text = "x", Parent = bar,
	})
	corner(close, 4)
	close.MouseButton1Click:Connect(function() gui.Enabled = false end)

	local stats = new("Frame", {
		Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, TOUCH and 42 or 34),
		BackgroundColor3 = Color3.fromRGB(9, 14, 21), BorderSizePixel = 0, Parent = main,
	})
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 16), Parent = stats })
	local function stat(label, color)
		local f = new("Frame", { Size = UDim2.fromOffset(112, 28), BackgroundTransparency = 1, Parent = stats })
		new("TextLabel", {
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 13), Font = Enum.Font.Code,
			TextSize = 9, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, Text = label, Parent = f,
		})
		return new("TextLabel", {
			BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 15),
			Font = Enum.Font.Code, TextSize = 12, TextColor3 = color or C.cy,
			TextXAlignment = Enum.TextXAlignment.Left, Text = "0", Parent = f,
		})
	end
	S.stCash  = stat("CASH", C.am)
	S.stRelic = stat("RELICS", C.pu)
	S.stState = stat("STATUS", C.gr)
	S.stState.Text = "idle"

	local top = (TOUCH and 42 or 34) + 28
	local pages, tabs, nav, content = {}, {}, nil, nil

	if TOUCH then
		nav = new("ScrollingFrame", {
			Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 0, 36),
			BackgroundColor3 = Color3.fromRGB(8, 12, 18), BorderSizePixel = 0, ScrollBarThickness = 0,
			ScrollingDirection = Enum.ScrollingDirection.X, CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.X, Parent = main,
		})
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 3), Parent = nav })
		new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingTop = UDim.new(0, 3), Parent = nav })
		content = new("Frame", {
			Position = UDim2.fromOffset(0, top + 36), Size = UDim2.new(1, 0, 1, -(top + 36)),
			BackgroundColor3 = C.panel, BorderSizePixel = 0, Parent = main,
		})
	else
		nav = new("Frame", {
			Position = UDim2.fromOffset(0, top), Size = UDim2.new(0, 142, 1, -(top + 26)),
			BackgroundColor3 = Color3.fromRGB(8, 12, 18), BorderSizePixel = 0, Parent = main,
		})
		new("UIListLayout", { Padding = UDim.new(0, 2), Parent = nav })
		new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), Parent = nav })
		content = new("Frame", {
			Position = UDim2.fromOffset(142, top), Size = UDim2.new(1, -142, 1, -(top + 26)),
			BackgroundColor3 = C.panel, BorderSizePixel = 0, Parent = main,
		})
	end

	local function tab(key, label)
		local b = new("TextButton", {
			Size = TOUCH and UDim2.fromOffset(0, TAB_H) or UDim2.new(1, 0, 0, TAB_H),
			AutomaticSize = TOUCH and Enum.AutomaticSize.X or Enum.AutomaticSize.None,
			BackgroundColor3 = TOUCH and Color3.fromRGB(16, 24, 34) or Color3.fromRGB(8, 12, 18),
			BackgroundTransparency = TOUCH and 0 or 1, BorderSizePixel = 0,
			Font = Enum.Font.Code, TextSize = 11, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left,
			Text = TOUCH and ("  " .. label .. "  ") or ("  " .. label), Parent = nav,
		})
		corner(b, 4)
		local page = new("ScrollingFrame", {
			Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
			ScrollBarThickness = TOUCH and 5 or 3, ScrollBarImageColor3 = C.line,
			ScrollingDirection = Enum.ScrollingDirection.Y, CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y, Visible = false, Parent = content,
		})
		new("UIPadding", {
			PaddingTop = UDim.new(0, 10), PaddingLeft = UDim.new(0, 10),
			PaddingRight = UDim.new(0, 12), PaddingBottom = UDim.new(0, 16), Parent = page,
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
			Size = UDim2.new(1, -56, sub and 15 or 1, 0), Font = Enum.Font.Code, TextSize = 11,
			TextColor3 = Color3.fromRGB(185, 201, 218), TextXAlignment = Enum.TextXAlignment.Left,
			Text = text, Parent = f,
		})
		if sub then
			new("TextLabel", {
				BackgroundTransparency = 1, Position = UDim2.fromOffset(8, 17), Size = UDim2.new(1, -56, 0, 12),
				Font = Enum.Font.Code, TextSize = 9, TextColor3 = Color3.fromRGB(61, 77, 93),
				TextXAlignment = Enum.TextXAlignment.Left, Text = sub, Parent = f,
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
		if key then S.Set[key] = function(v) state = v and true or false apply() end end
		apply()
		return f
	end

	local function slider(page, text, min, max, default, key, onDone)
		local f = new("Frame", { Size = UDim2.new(1, 0, 0, TOUCH and 40 or 34), BackgroundTransparency = 1, Parent = page })
		local label = new("TextLabel", {
			BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 15), Font = Enum.Font.Code,
			TextSize = 10, TextColor3 = Color3.fromRGB(123, 143, 163), TextXAlignment = Enum.TextXAlignment.Left,
			Text = text .. ": " .. default, Parent = f,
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
		local active = nil
		local function set(px)
			local a = math.clamp((px - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
			local v = math.floor(min + (max - min) * a + 0.5)
			fill.Size = UDim2.new(a, 0, 1, 0)
			label.Text = text .. ": " .. v
			if key then CFG[key] = v end
			if onDone then onDone(v) end
		end
		track.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				active = i set(i.Position.X)
			end
		end)
		UIS.InputChanged:Connect(function(i) if active and i == active then set(i.Position.X) end end)
		UIS.InputEnded:Connect(function(i) if i == active then active = nil end)
		if key then
			S.Set[key] = function(v)
				local a = math.clamp((v - min) / (max - min), 0, 1)
				fill.Size = UDim2.new(a, 0, 1, 0)
				label.Text = text .. ": " .. v
				CFG[key] = v
				if onDone then onDone(v) end
			end
		end
		return f
	end

	local function button(page, text, color, callback)
		local b = new("TextButton", {
			Size = UDim2.new(1, 0, 0, BTN_H), BackgroundColor3 = C.row, BorderSizePixel = 0,
			Font = Enum.Font.Code, TextSize = TOUCH and 12 or 11, TextColor3 = color or C.txt,
			Text = text, Parent = page,
		})
		corner(b, 4)
		stroke(b, C.line, 0.3)
		b.MouseButton1Click:Connect(callback)
		return b
	end

	local function input(page, placeholder, key, onDone)
		local box = new("TextBox", {
			Size = UDim2.new(1, 0, 0, BTN_H), BackgroundColor3 = C.row, BorderSizePixel = 0,
			Font = Enum.Font.Code, TextSize = 11, TextColor3 = C.cy, PlaceholderText = placeholder,
			Text = key and tostring(CFG[key]) or "", ClearTextOnFocus = false, Parent = page,
		})
		corner(box, 4)
		stroke(box, C.line, 0.3)
		box.FocusLost:Connect(function()
			if key then CFG[key] = box.Text end
			if onDone then onDone(box.Text) end
		end)
		if key then S.Set[key] = function(v) box.Text = tostring(v) CFG[key] = v end end
		return box
	end

	local function chip(page, options, key)
		local wrap = new("Frame", { Size = UDim2.new(1, 0, 0, BTN_H), BackgroundTransparency = 1, Parent = page })
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 4), Parent = wrap })
		local btns = {}
		local function paint()
			for o, b in btns do b.TextColor3 = CFG[key] == o and C.cy or C.dim end
		end
		for _, o in options do
			local b = new("TextButton", {
				Size = UDim2.fromOffset(0, BTN_H), AutomaticSize = Enum.AutomaticSize.X,
				BackgroundColor3 = C.row, BorderSizePixel = 0, Font = Enum.Font.Code,
				TextSize = 10, TextColor3 = C.dim, Text = "  " .. o .. "  ", Parent = wrap,
			})
			corner(b, 4)
			stroke(b, C.line, 0.3)
			btns[o] = b
			b.MouseButton1Click:Connect(function()
				CFG[key] = o
				paint()
				log(key .. " = " .. o, "ok")
			end)
		end
		paint()
		S.Set[key] = function(v) CFG[key] = v paint() end
		return wrap
	end

	S.log, S.new, S.corner, S.stroke = log, new, corner, stroke
	S.heading, S.row, S.toggle, S.slider, S.button, S.input, S.chip = heading, row, toggle, slider, button, input, chip
	S.pages, S.tabs, S.tab = pages, tabs, tab

	local headerDrag, bubbleDrag = {}, {}
	local function beginDrag(i, frame, store)
		store.input, store.start, store.pos = i, i.Position, frame.Position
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
		for _, st in { headerDrag, bubbleDrag } do
			if st.input and i == st.input then
				local d = i.Position - st.start
				local f = st == headerDrag and main or bubble
				f.Position = UDim2.new(st.pos.X.Scale, st.pos.X.Offset + d.X, st.pos.Y.Scale, st.pos.Y.Offset + d.Y)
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

	for _, t in { { "farm", "farm" }, { "relics", "relics" }, { "inv", "inventory" }, { "world", "world" },
		{ "tp", "teleport" }, { "vis", "visuals" }, { "plr", "player" }, { "cfg", "config" }, { "con", "console" } } do
		tab(t[1], t[2])
	end
	tabs.farm.MouseButton1Click:Fire()
end

---------------------------------------------------------------------
-- state helpers
---------------------------------------------------------------------
local function humanoid()
	local char = LP.Character
	return char and char:FindFirstChildOfClass("Humanoid"), char and char:FindFirstChild("HumanoidRootPart")
end

local function equipRod(filter)
	local char, pack = LP.Character, LP:FindFirstChild("Backpack")
	if not char or not pack then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	local best, bestScore = nil, -1
	for _, t in pack:GetChildren() do
		if t:IsA("Tool") and t.Name:lower():find("rod") then
			local score = 0
			if filter and t.Name:lower():find(filter) then score = 999 end
			score += tonumber(t:GetAttribute("Luck") or t:GetAttribute("luck") or 0) or 0
			if score > bestScore then best, bestScore = t, score end
		end
	end
	if best then pcall(function() hum:EquipTool(best) end) end
end

local function equipBait()
	local char, pack = LP.Character, LP:FindFirstChild("Backpack")
	if not char or not pack then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	for _, t in pack:GetChildren() do
		if t:IsA("Tool") and (t.Name:lower():find("bait") or t.Name:lower():find("lure")) then
			pcall(function() hum:EquipTool(t) end)
			return
		end
	end
end

local function getCash()
	local pg = LP:FindFirstChild("PlayerGui")
	if not pg then return 0 end
	for _, d in pg:GetDescendants() do
		if d:IsA("TextLabel") then
			local m = d.Text:gsub(",", ""):match("C%$%s*(%d+)")
			if m then return tonumber(m) end
		end
	end
	return 0
end

local function isNight()
	local h = Lighting.ClockTime
	return h < 6 or h > 18
end

local function teleport(pos)
	local _, hrp = humanoid()
	if hrp then hrp.CFrame = CFrame.new(pos + Vector3.new(0, 4, 0)) end
end

local function countRelics()
	local n = 0
	local pack = LP:FindFirstChild("Backpack")
	if not pack then return 0 end
	for _, t in pack:GetChildren() do
		if t:IsA("Tool") and (t.Name:lower():find("relic") or t.Name:lower():find("totem")) then n += 1 end
	end
	return n
end

---------------------------------------------------------------------
-- engine
---------------------------------------------------------------------
local function startFish()
	if S.Running then return end
	S.Running = true
	S.stState.Text = "fishing"
	log("engine started", "in")
	task.spawn(function()
		equipRod()
		while S.Running do
			pcall(function()
				if CFG.autoBait then equipBait() end
				cast()
				task.wait(CFG.instantCast and 0.02 or CFG.castDelay / 1000)
				if CFG.instantMode == "legit" then
					task.wait(math.max(0.1, (CFG.reelDelay + math.random(-90, 140)) / 1000))
				else
					task.wait(CFG.reelDelay / 1000)
				end
				reel()
				if CFG.autoShake then
					for _ = 1, 4 do tapCastButton() task.wait(0.04) end
				end
				if CFG.instantReel and CFG.instantMode == "blatant" then
					for _ = 1, 3 do reel() task.wait(0.05) end
				end
				if CFG.autoSell then
					if CFG.smartSell then
						for _, w in PROTECT do
							pcall(function() CommF2:InvokeServer({ "favorite", w }) end)
						end
					end
					sellAll()
				end
			end)
			task.wait(CFG.instantMode == "legit" and 0.3 or 0.12)
		end
		S.stState.Text = "idle"
	end)
end

local function stopFish()
	S.Running = false
	log("engine stopped")
end

local function toggleFish()
	if S.Running then stopFish() else startFish() end
end

---------------------------------------------------------------------
-- data
---------------------------------------------------------------------
local QUESTS = {
	{ "Dockmaster's delivery", "Moosewood", Vector3.new(-1252, 5, 880), { "receive crate", "catch 3 sunfish", "return crates", "collect reward" } },
	{ "Frostbitten", "Frigid Caverns", Vector3.new(-438, 4, 1102), { "enter cavern", "equip cold bait", "catch 5 fish", "talk to guide" } },
	{ "The collector", "Roslit Bay", Vector3.new(812, 6, -1420), { "meet collector", "catch a mythic", "hand it over" } },
	{ "Net gains", "Sunstone Island", Vector3.new(-1622, 5, -288), { "buy net", "cast 12 times", "turn in" } },
	{ "Deep pressure", "Abyssal Trench", Vector3.new(240, -520, 1440), { "descend past 500 m", "catch a fish", "surface" } },
	{ "Bait and switch", "Mushgrove Swamp", Vector3.new(1880, 4, 640), { "gather crates", "deliver 20 crates" } },
	{ "Night shift", "Forsaken Shores", Vector3.new(-2960, 4, 1880), { "wait for night", "catch 8 fish", "report back" } },
	{ "Mutant menace", "Vertigo", Vector3.new(720, 180, 2400), { "find mutation pool", "catch 2 mutated", "turn in" } },
}

local SECRETS = {
	{ "The four fragments", "Roslit Bay", { Vector3.new(846, 5, -1452), Vector3.new(902, -12, -1380), Vector3.new(770, 8, -1490), Vector3.new(824, 6, -1408) },
		{ "fragment I — dig cliff crack", "fragment II — break sunken wall", "fragment III — bells 3-1-4", "fragment IV — offer a shiny", "claim Rod of the Deep" } },
	{ "Cthulhu's bells", "Sunken Temple", { Vector3.new(-1840, -60, 940), Vector3.new(-1802, -70, 902) },
		{ "dive the temple", "find bell chart", "ring 2-4-1-3", "open the vault" } },
	{ "Door 7", "Ancient Archives", { Vector3.new(1440, 6, -640), Vector3.new(1502, 6, -688) },
		{ "read the ledger", "collect 3 glyph keys", "enter code 7042", "claim the Codex" } },
	{ "Sovereign of the deep", "Abyssal Trench", { Vector3.new(300, -700, 1500), Vector3.new(340, -740, 1560) },
		{ "place 3 trench idols", "light the sigils", "summon the sovereign", "land it" } },
	{ "The hollow choir", "Mushgrove Swamp", { Vector3.new(1920, 4, 690), Vector3.new(1980, 4, 730) },
		{ "collect 5 choir masks", "place masks on stumps", "silence the choir" } },
	{ "Eclipse sigil", "Eclipse Island", { Vector3.new(-620, 8, 2600), Vector3.new(-680, 8, 2660) },
		{ "wait for eclipse", "collect 4 sigil shards", "draw the sigil", "claim reward" } },
}

local ISLANDS = {
	Moosewood = Vector3.new(-1240, 6, 884), RoslitBay = Vector3.new(812, 6, -1420),
	Sunstone = Vector3.new(-1622, 5, -288), Mushgrove = Vector3.new(1880, 4, 640),
	Snowcap = Vector3.new(-438, 6, 1120), Forsaken = Vector3.new(-2960, 4, 1880),
	Archives = Vector3.new(1440, 6, -640), Temple = Vector3.new(-1840, -40, 940),
	Trench = Vector3.new(240, -400, 1440), Eclipse = Vector3.new(-620, 8, 2600),
	Vertigo = Vector3.new(720, 180, 2400), Depths = Vector3.new(120, -900, 1500),
}

local RELIC_SPOTS = {
	{ "Depths ridge", Vector3.new(140, -880, 1520) },
	{ "Depths trench", Vector3.new(90, -940, 1470) },
	{ "Trench shelf", Vector3.new(300, -700, 1520) },
	{ "Temple vault", Vector3.new(-1830, -70, 930) },
	{ "Archive shelf", Vector3.new(1470, 6, -660) },
}

local TOTEMS = { "Sundial", "Tempest", "Aurora", "Meteor" }

local function runPath(name, points, steps, onDone)
	log("running: " .. name, "in")
	task.spawn(function()
		for i, p in points do
			teleport(p)
			log(string.format("  wp %d/%d · %s", i, #points, steps[i] or ""))
			task.wait(1.1)
		end
		if not S.Running then startFish() end
		invoke(CommF2, { "quest", name })
		log("  engaged: " .. name, "ok")
		if onDone then onDone() end
	end)
end

---------------------------------------------------------------------
-- relics
---------------------------------------------------------------------
local function relicFarm()
	local target = CFG.relicTarget
	local start = countRelics()
	log("relic farm → target " .. target, "pu")
	toggleLoop("relicfarm", 2, function()
		local now = countRelics()
		S.Relics = now
		S.stRelic.Text = tostring(now)
		if now - start >= target then
			unloop("relicfarm")
			stopFish()
			log("relic target reached: " .. now, "ok")
			if CFG.webhookOn then
				req({
					Url = CFG.webhookUrl, Method = "POST",
					Headers = { ["Content-Type"] = "application/json" },
					Body = HttpService:JSONEncode({ content = "**relic farm complete** · " .. now .. " relics held" }),
				})
			end
			return
		end
		local spot = RELIC_SPOTS[math.random(#RELIC_SPOTS)]
		teleport(spot[2])
		equipRod("luck")
	end)
	if not S.Running then startFish() end
end

local function merlinBuy()
	toggleLoop("merlin", 1.5, function()
		local cash = getCash()
		if cash < CFG.merlinThreshold then
			S.stCash.Text = tostring(cash)
			return
		end
		teleport(ISLANDS.Sunstone)
		task.wait(0.6)
		invoke(CommF2, { "buy", "Enchant Relic" })
		fire(CommF, "buyRelic")
		log("bought enchant relic · cash " .. cash, "ok")
	end)
end

local function enchantLoop()
	toggleLoop("enchant", 1.2, function()
		if not isNight() then
			S.stState.Text = "waiting night"
			return
		end
		teleport(ISLANDS.Archives)
		local _, hrp = humanoid()
		local rod = LP.Character and LP.Character:FindFirstChildWhichIsA("Tool")
		if rod then
			for _, a in rod:GetAttributes() do end
			local ench = rod:GetAttribute("Enchant") or rod:GetAttribute("enchant")
			if ench and tostring(ench):lower():find(CFG.targetEnchant:lower()) then
				unloop("enchant")
				log("enchant hit: " .. tostring(ench), "ok")
				return
			end
		end
		invoke(CommF2, { "enchant" })
		fire(CommF, "enchant")
	end)
end

local function appraiseLoop()
	toggleLoop("appraise", 1.5, function()
		teleport(ISLANDS.RoslitBay)
		local _, hrp = humanoid()
		local held = LP.Character and LP.Character:FindFirstChildWhichIsA("Tool")
		if held then
			local mut = held:GetAttribute("Mutation") or held:GetAttribute("mutation")
			if mut and tostring(mut):lower():find(CFG.targetMutation:lower()) then
				unloop("appraise")
				log("mutation hit: " .. tostring(mut), "ok")
				return
			end
		end
		invoke(CommF2, { "appraise" })
		fire(CommF, "appraise")
	end)
end

local function stashLoop()
	toggleLoop("stash", 3, function()
		local pack = LP:FindFirstChild("Backpack")
		if not pack then return end
		for _, t in pack:GetChildren() do
			if t:IsA("Tool") then
				local n = t.Name:lower()
				if n:find("relic") or n:find("totem") then
					invoke(CommF2, { "favorite", t.Name })
					invoke(CommF2, { "lock", t.Name })
				end
			end
		end
	end)
end

---------------------------------------------------------------------
-- inventory
---------------------------------------------------------------------
local function catchLogger()
	toggleLoop("logger", 1.5, function()
		local pack = LP:FindFirstChild("Backpack")
		if not pack then return end
		for _, t in pack:GetChildren() do
			if t:IsA("Tool") and not S.Seen[t.Name] then
				S.Seen[t.Name] = true
				local n = t.Name:lower()
				local hit = false
				for _, w in PROTECT do if n:find(w) then hit = true break end end
				if hit and CFG.webhookOn and CFG.webhookUrl ~= "" then
					req({
						Url = CFG.webhookUrl, Method = "POST",
						Headers = { ["Content-Type"] = "application/json" },
						Body = HttpService:JSONEncode({
							content = string.format("**rare catch** · `%s` · lvl? · %s", t.Name, os.date("%H:%M:%S")),
						}),
					})
					log("webhook: " .. t.Name, "pu")
				end
			end
		end
	end)
end

local function tradeLoop()
	toggleLoop("trade", 2, function()
		local pg = LP:FindFirstChild("PlayerGui")
		if not pg then return end
		for _, d in pg:GetDescendants() do
			if d:IsA("GuiButton") and d.Visible then
				local n, t = d.Name:lower(), (d:IsA("TextButton") and d.Text or ""):lower()
				if (n:find("accept") or t:find("accept")) and not (n:find("decline") or t:find("decline")) then
					local pos = d.AbsolutePosition + d.AbsoluteSize / 2
					pcall(function()
						VirtualUser:Button1Down(pos) task.wait(0.03) VirtualUser:Button1Up(pos)
					end)
					log("trade accepted", "ok")
					return
				end
			end
		end
	end)
end

---------------------------------------------------------------------
-- world
---------------------------------------------------------------------
local function hopServers()
	local ok = pcall(function()
		local res = req({ Url = "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100" })
		if not res then error("no http") end
		local data = HttpService:JSONDecode(res.Body)
		for _, srv in data.data do
			if srv.playing < srv.maxPlayers then
				Teleport:TeleportToPlaceInstance(game.PlaceId, srv.id, LP)
				return
			end
		end
	end)
	if not ok then log("hop failed — no http access", "err") end
end

local function eventPresent()
	for _, inst in workspace:GetDescendants() do
		local n = inst.Name:lower()
		if n:find("megalodon") or n:find("kraken") or n:find("aurora") then return true end
	end
	return false
end

local function totemCycle()
	toggleLoop("totem", 4, function()
		for _, t in TOTEMS do
			invoke(CommF2, { "buy", t .. " Totem" })
			fire(CommF, "totem")
		end
		log("totem rotation pushed", "pu")
	end)
end

local function antiStaffLoop()
	toggleLoop("staff", 2, function()
		for _, p in Players:GetPlayers() do
			if p ~= LP then
				local n = p.Name:lower()
				local hit = false
				for _, w in STAFF do if n:find(w) then hit = true break end end
				if not hit and GROUP_ID > 0 then
					local ok, rank = pcall(function() return p:GetRankInGroup(GROUP_ID) end)
					if ok and rank and rank > 0 then hit = true end
				end
				if hit then
					log("staff detected: " .. p.Name .. " → hopping", "warn")
					hopServers()
					return
				end
			end
		end
	end)
end

---------------------------------------------------------------------
-- esp
---------------------------------------------------------------------
local function clearESP()
	for _, h in S.Highlights do if h and h.Parent then h:Destroy() end end
	S.Highlights = {}
end

local function highlight(inst, color)
	if #S.Highlights >= MAX_HL then return end
	table.insert(S.Highlights, new("Highlight", {
		FillColor = color, FillTransparency = 0.7, OutlineColor = color,
		OutlineTransparency = 0.1, Adornee = inst,
		DepthMode = Enum.HighlightDepthMode.AlwaysOnTop, Parent = inst,
	}))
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
				if CFG.espRelic and (n:find("relic") or n:find("totem")) then highlight(inst, C.pu)
				elseif CFG.espPool and (n:find("pool") or n:find("abundance")) then highlight(inst, C.am)
				elseif CFG.espFish and (n:find("fish") or inst:GetAttribute("Weight")) then highlight(inst, C.cy)
				elseif CFG.espChest and n:find("chest") then highlight(inst, C.am)
				elseif CFG.espSecret and (n:find("secret") or n:find("dig") or n:find("fragment") or n:find("sigil")) then highlight(inst, C.pu)
				elseif CFG.espQuest and (n:find("quest") or n:find("npc")) then highlight(inst, C.gr)
				end
			end
		end
	end
end

---------------------------------------------------------------------
-- player
---------------------------------------------------------------------
local function applyMovement()
	local hum = humanoid()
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
	local _, hrp = humanoid()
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

local function setWaterWalk(state)
	if S.waterConn then S.waterConn:Disconnect() S.waterConn = nil end
	if not state then return end
	S.waterConn = RunService.Heartbeat:Connect(function()
		local char = LP.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not hrp then return end
		local ray = Ray.new(hrp.Position, Vector3.new(0, -14, 0))
		local hit, pos = workspace:FindPartOnRay(ray, char)
		if hit and hit.Material == Enum.Material.Water then
			hrp.CFrame = CFrame.new(pos.X, pos.Y + 3.4, pos.Z)
			hrp.Velocity = Vector3.new(hrp.Velocity.X, 0, hrp.Velocity.Z)
		end
	end)
end

local function setFreeze(state)
	if S.freezeConn then S.freezeConn:Disconnect() S.freezeConn = nil end
	if not state then return end
	local _, hrp = humanoid()
	if not hrp then return end
	local cf = hrp.CFrame
	S.freezeConn = RunService.Heartbeat:Connect(function()
		local _, r = humanoid()
		if r then r.CFrame = cf end
	end)
end

local function setOxygen(state)
	if S.oxConn then S.oxConn:Disconnect() S.oxConn = nil end
	if not state then return end
	S.oxConn = RunService.Heartbeat:Connect(function()
		local char = LP.Character
		if not char then return end
		for _, d in char:GetDescendants() do
			if d:IsA("NumberValue") and d.Name:lower():find("oxygen") then d.Value = d.Value end
		end
		pcall(function() char:SetAttribute("Oxygen", 1e9) end)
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

---------------------------------------------------------------------
-- config
---------------------------------------------------------------------
local DIR = "Sentinel/"
local FS = writefile ~= nil and readfile ~= nil and isfolder ~= nil
if FS and not isfolder(DIR) then pcall(makefolder, DIR) end

local function applyConfig()
	for k, v in CFG do
		if S.Set[k] then pcall(S.Set[k], v) end
	end
	pcall(applyMovement)
	pcall(applyVisuals)
	if CFG.fly then pcall(setFly, true) end
	if CFG.noclip then pcall(setNoclip, true) end
	if CFG.waterWalk then pcall(setWaterWalk, true) end
	if CFG.freeze then pcall(setFreeze, true) end
	if CFG.oxygen then pcall(setOxygen, true) end
	if CFG.autoStash then pcall(stashLoop) end
	if CFG.webhookOn then pcall(catchLogger) end
end

local function saveConfig(name)
	name = tostring(name or "default"):gsub("[^%w_%-]", "")
	if name == "" then name = "default" end
	if not FS then log("executor has no filesystem", "err") return end
	local ok = pcall(function() writefile(DIR .. name .. ".json", HttpService:JSONEncode(CFG)) end)
	log(ok and ("config saved: " .. name) or "save failed", ok and "ok" or "err")
end

local function loadConfig(name)
	local path = DIR .. tostring(name) .. ".json"
	if not FS then log("executor has no filesystem", "err") return end
	if not isfile(path) then log("no config: " .. tostring(name), "err") return end
	local ok, data = pcall(function() return HttpService:JSONDecode(readfile(path)) end)
	if not ok then log("corrupt config", "err") return end
	for k, v in data do
		if CFG[k] ~= nil and type(v) == type(CFG[k]) then CFG[k] = v end
	end
	applyConfig()
	log("config loaded: " .. name, "ok")
end

local function listConfigs()
	local out = {}
	if not FS or not listfiles then return out end
	for _, f in listfiles(DIR) do
		local n = f:gsub(DIR, ""):gsub("%.json$", "")
		if n ~= "" then out[#out + 1] = n end
	end
	return out
end

local PRESETS = {
	legit = { walkSpeed = 32, jumpPower = 80, castDelay = 320, reelDelay = 900, espRange = 200, instantMode = "legit", instantCast = false, fly = false, noclip = false },
	rage = { walkSpeed = 220, jumpPower = 400, castDelay = 0, reelDelay = 120, espRange = 1800, instantMode = "blatant", instantReel = true, autoSell = true },
	quest = { walkSpeed = 120, castDelay = 80, reelDelay = 300, espSecret = true, espQuest = true, espRange = 700, noclip = true, waterWalk = true },
}

local function applyPreset(name)
	for k, v in PRESETS[name] do
		if S.Set[k] then pcall(S.Set[k], v) end
	end
	log("preset: " .. name, "pu")
end

---------------------------------------------------------------------
-- tabs
---------------------------------------------------------------------
local function populate()
	local f = S.pages.farm
	S.heading(f, "cast engine")
	S.toggle(f, "instant cast", "skips the charge bar", true, "instantCast")
	S.toggle(f, "auto shake", "clears shake prompts", true, "autoShake")
	S.toggle(f, "instant reel", "zero-delay catches", true, "instantReel")
	S.heading(f, "reel profile")
	S.chip(f, { "blatant", "legit" }, "instantMode")
	S.toggle(f, "auto bait swap", "best bait on hand", false, "autoBait")
	S.toggle(f, "position freeze", "locks coordinates", false, "freeze", setFreeze)
	S.toggle(f, "water walk", "stand on the surface", false, "waterWalk", setWaterWalk)
	S.toggle(f, "auto bestiary", "rotates zones for missing fish", false, "autoBestiary", function(v)
		if v then
			toggleLoop("bestiary", 22, function()
				local keys = {}
				for k in ISLANDS do keys[#keys + 1] = k end
				tpIsland(keys[math.random(#keys)])
				equipRod("luck")
			end)
			if not S.Running then startFish() end
		else unloop("bestiary") end
	end)
	S.heading(f, "tuning")
	S.slider(f, "cast delay (ms)", 0, 800, CFG.castDelay, "castDelay")
	S.slider(f, "reel delay (ms)", 100, 1200, CFG.reelDelay, "reelDelay")
	S.button(f, S.Running and "stop engine" or "start engine", C.cy, toggleFish)
	S.button(f, "equip best rod", C.txt, function() equipRod() end)

	local q = S.pages.farm
	S.heading(q, "quests")
	for _, e in QUESTS do
		S.button(q, e[1] .. "  ·  " .. e[2], C.txt, function() runPath(e[1], { e[3] }, e[4]) end)
	end
	S.heading(q, "secret chains")
	for _, e in SECRETS do
		S.button(q, e[1] .. "  ·  " .. e[2], C.pu, function() runPath(e[1], e[3], e[4]) end)
	end
	S.button(q, "run every quest", C.pu, function()
		for _, e in QUESTS do runPath(e[1], { e[3] }, e[4]) task.wait(2) end
	end)

	local r = S.pages.relics
	S.heading(r, "relic farm")
	S.slider(r, "target relic count", 1, 200, CFG.relicTarget, "relicTarget")
	S.button(r, "start relic farm", C.pu, relicFarm)
	S.button(r, "stop relic farm", C.rd, function() unloop("relicfarm") stopFish() end)
	S.heading(r, "merlin buyer")
	S.slider(r, "cash threshold", 10000, 2000000, CFG.merlinThreshold, "merlinThreshold")
	S.button(r, "start merlin buyer", C.am, merlinBuy)
	S.heading(r, "enchanting")
	S.input(r, "target enchant", "targetEnchant")
	S.button(r, "auto-enchant at altar", C.cy, enchantLoop)
	S.heading(r, "sniper + appraise")
	S.toggle(r, "relic variant sniper", "flags exalted / hexed", true, "sniper")
	S.input(r, "target mutation", "targetMutation")
	S.button(r, "auto-appraise loop", C.am, appraiseLoop)
	S.toggle(r, "auto-stash relics", "favorites and locks", true, "autoStash", function(v)
		if v then stashLoop() else unloop("stash") end
	end)

	local i = S.pages.inv
	S.heading(i, "selling")
	S.toggle(i, "auto sell", "bulk sell on timer", false, "autoSell")
	S.toggle(i, "smart sell", "protect rare tiers first", true, "smartSell")
	S.button(i, "sell now", C.cy, function() sellAll() end)
	S.heading(i, "webhook")
	S.input(i, "discord webhook url", "webhookUrl")
	S.toggle(i, "log rare catches", nil, false, "webhookOn", function(v)
		if v then catchLogger() else unloop("logger") end
	end)
	S.button(i, "test webhook", C.txt, function()
		if CFG.webhookUrl == "" then log("set a webhook url first", "err") return end
		req({
			Url = CFG.webhookUrl, Method = "POST",
			Headers = { ["Content-Type"] = "application/json" },
			Body = HttpService:JSONEncode({ content = "sentinel connected" }),
		})
		log("webhook test sent", "ok")
	end)
	S.heading(i, "trading")
	S.toggle(i, "auto accept trades", "alt funneling", false, "autoTrade", function(v)
		if v then tradeLoop() else unloop("trade") end
	end)

	local w = S.pages.world
	S.heading(w, "servers")
	S.toggle(w, "auto event hopper", "hops to megalodon / kraken", false, "autoHop", function(v)
		if v then
			toggleLoop("hop", 8, function()
				if not eventPresent() then hopServers() end
			end)
		else unloop("hop") end
	end)
	S.button(w, "hop now", C.txt, hopServers)
	S.heading(w, "weather")
	S.button(w, "cycle totems", C.pu, totemCycle)
	S.button(w, "stop totems", C.rd, function() unloop("totem") end)

	local t = S.pages.tp
	S.heading(t, "islands")
	for name in ISLANDS do
		S.button(t, name, C.txt, function() tpIsland(name) end)
	end
	S.heading(t, "relic spots")
	for _, spot in RELIC_SPOTS do
		S.button(t, spot[1], C.pu, function() teleport(spot[2]) end)
	end

	local v = S.pages.vis
	S.heading(v, "esp")
	S.toggle(v, "fish esp", nil, true, "espFish")
	S.toggle(v, "relic esp", nil, true, "espRelic")
	S.toggle(v, "pool esp", nil, true, "espPool")
	S.toggle(v, "chest esp", nil, true, "espChest")
	S.toggle(v, "secret esp", nil, true, "espSecret")
	S.toggle(v, "quest marker esp", nil, true, "espQuest")
	S.slider(v, "render distance", 50, 2000, CFG.espRange, "espRange")
	S.button(v, "rescan", C.cy, scanESP)
	S.heading(v, "render")
	S.toggle(v, "fullbright", nil, false, "fullbright", applyVisuals)
	S.toggle(v, "no fog", nil, false, "noFog", applyVisuals)
	S.toggle(v, "x-ray water", nil, false, "xray", applyVisuals)

	local p = S.pages.plr
	S.heading(p, "movement")
	S.slider(p, "walk speed", 16, 400, CFG.walkSpeed, "walkSpeed", applyMovement)
	S.slider(p, "jump power", 50, 500, CFG.jumpPower, "jumpPower", applyMovement)
	S.toggle(p, "fly", TOUCH and "camera + jump" or "wasd + space", false, "fly", setFly)
	S.toggle(p, "noclip", nil, false, "noclip", setNoclip)
	S.toggle(p, "infinite oxygen", nil, true, "oxygen", setOxygen)
	S.heading(p, "safety")
	S.toggle(p, "anti-staff detector", "hops if a mod joins", false, "antiStaff", function(v)
		if v then antiStaffLoop() else unloop("staff") end
	end)
	S.toggle(p, "anti-afk", nil, true, "antiAfk")
	S.toggle(p, "auto-reconnect", nil, true, "autoReconnect")
	S.button(p, "reapply", C.txt, applyMovement)

	local c = S.pages.cfg
	S.heading(c, "configs")
	local nameBox = S.input(c, "config name")
	S.button(c, "save config", C.gr, function() saveConfig(nameBox.Text) end)
	S.button(c, "load config", C.cy, function() loadConfig(nameBox.Text) end)
	S.button(c, "set autoload", C.txt, function()
		if FS then
			writefile(DIR .. "autoload.txt", nameBox.Text)
			log("autoload set: " .. nameBox.Text, "ok")
		end
	end)
	S.button(c, "clear autoload", C.txt, function()
		if FS and isfile(DIR .. "autoload.txt") then
			writefile(DIR .. "autoload.txt", "")
			log("autoload cleared")
		end
	end)
	S.button(c, "list configs", C.txt, function()
		local l = listConfigs()
		if #l == 0 then log("none saved", "err") return end
		for _, n in l do log("· " .. n) end
	end)
	S.heading(c, "presets")
	for pn in PRESETS do
		S.button(c, pn, C.pu, function() applyPreset(pn) end)
	end)
	S.heading(c, "transfer")
	S.button(c, "export config string", C.am, function()
		local s = HttpService:JSONEncode(CFG)
		if setclipboard then setclipboard(s) end
		log("config string copied (" .. #s .. " bytes)", "ok")
	end)
	local imp = S.input(c, "paste config string")
	S.button(c, "import config string", C.am, function()
		local ok, data = pcall(function() return HttpService:JSONDecode(imp.Text) end)
		if not ok then log("invalid string", "err") return end
		for k, val in data do
			if CFG[k] ~= nil and type(val) == type(CFG[k]) then CFG[k] = val end
		end
		applyConfig()
		log("config imported", "ok")
	end)
	S.heading(c, "session")
	S.button(c, "unload", C.rd, function() getgenv().Sentinel.Unload() end)

	local con = S.pages.con
	S.heading(con, "console")
	local lf = new("ScrollingFrame", {
		Size = UDim2.new(1, 0, 0, 170), BackgroundColor3 = Color3.fromRGB(5, 8, 16),
		BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = C.line,
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = con,
	})
	new("UIListLayout", { Padding = UDim.new(0, 1), Parent = lf })
	new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingTop = UDim.new(0, 4), PaddingRight = UDim.new(0, 6), Parent = lf })
	corner(lf, 4)
	LOG_FRAME = lf

	local box = new("TextBox", {
		Size = UDim2.new(1, 0, 0, BTN_H), BackgroundColor3 = Color3.fromRGB(5, 8, 16),
		BorderSizePixel = 0, Font = Enum.Font.Code, TextSize = TOUCH and 12 or 11,
		TextColor3 = C.cy, PlaceholderText = "help · tp Moosewood · relic 50 · enchant Abyssal",
		Text = "", ClearTextOnFocus = false, Parent = con,
	})
	corner(box, 4)
	stroke(box, C.line, 0.3)

	local function exec(raw)
		log("> " .. raw, "in")
		local cmd, arg = raw:match("^(%S+)%s*(.*)$")
		if not cmd then return end
		cmd = cmd:lower()
		if cmd == "help" then
			log("tp <island> · fish · stop · relic <n> · enchant <name> · hop · save <n> · load <n> · remotes", "in")
		elseif cmd == "tp" then
			local hit
			for n in ISLANDS do if n:lower():find(arg:lower()) then hit = n break end end
			if hit then tpIsland(hit) else log("unknown island", "err") end
		elseif cmd == "fish" then startFish()
		elseif cmd == "stop" then stopFish()
		elseif cmd == "relic" then CFG.relicTarget = tonumber(arg) or 25 relicFarm()
		elseif cmd == "enchant" then CFG.targetEnchant = arg enchantLoop()
		elseif cmd == "hop" then hopServers()
		elseif cmd == "save" then saveConfig(arg)
		elseif cmd == "load" then loadConfig(arg)
		elseif cmd == "remotes" then
			if RE then for _, r in RE:GetChildren() do log(r.Name) end end
		else log("unknown command", "err") end
	end

	box.FocusLost:Connect(function(enter)
		if enter and box.Text ~= "" then
			exec(box.Text)
			box.Text = ""
		end
	end)
end

local function tpIsland(name)
	if ISLANDS[name] then
		teleport(ISLANDS[name])
		log("teleport → " .. name, "ok")
	end
end

---------------------------------------------------------------------
-- boot
---------------------------------------------------------------------
build()
populate()

if FS and isfile(DIR .. "autoload.txt") then
	task.defer(function()
		local n = readfile(DIR .. "autoload.txt")
		if n and n ~= "" then loadConfig(n) end
	end)
end

LP.Idled:Connect(function()
	if not CFG.antiAfk then return end
	VirtualUser:CaptureController()
	VirtualUser:ClickButton2(Vector2.new())
end)

LP.CharacterAdded:Connect(function()
	task.wait(1)
	applyMovement()
	applyVisuals()
	if CFG.noclip then setNoclip(true) end
	if CFG.fly then setFly(true) end
	if CFG.waterWalk then setWaterWalk(true) end
	if CFG.oxygen then setOxygen(true) end
end)

Players.PlayerRemoving:Connect(function()
	if not CFG.autoReconnect then return end
	log("player left — reconnecting", "warn")
	task.wait(3)
	hopServers()
end)

task.spawn(function()
	while S.GUI and S.GUI.Parent do
		if CFG.espFish or CFG.espChest or CFG.espSecret or CFG.espQuest or CFG.espRelic or CFG.espPool then
			scanESP()
		end
		S.Relics = countRelics()
		S.stRelic.Text = tostring(S.Relics)
		S.stCash.Text = tostring(getCash())
		task.wait(TOUCH and 2.6 or 2)
	end
end)

if KB then
	UIS.InputBegan:Connect(function(i, gp)
		if gp or not S.GUI then return end
		local map = { ["1"] = "farm", ["2"] = "relics", ["3"] = "inv", ["4"] = "world",
			["5"] = "tp", ["6"] = "vis", ["7"] = "plr", ["8"] = "cfg", ["9"] = "con" }
		if i.KeyCode == Enum.KeyCode.RightShift then
			S.GUI.Enabled = true
			S.main.Visible = not S.main.Visible
		elseif map[table.find(Enum.KeyCode:GetEnumItems(), nil) and "" or ""] then end
		for k, v in map do
			if i.KeyCode == Enum.KeyCode["Key" .. k] then S.tabs[v].MouseButton1Click:Fire() end
		end
	end)
end

log("sentinel v5.0 loaded · " .. (TOUCH and "touch" or "desktop"), "ok")
log("CommF=" .. tostring(CommF ~= nil) .. " CommF2=" .. tostring(CommF2 ~= nil), CommF and "ok" or "warn")

getgenv().Sentinel = {
	Unload = function()
		S.Running = false
		for k in S.Loops do S.Loops[k] = nil end
		for _, c in S.Connections do pcall(function() c:Disconnect() end) end
		for _, key in { "noclipConn", "flyConn", "waterConn", "freezeConn", "oxConn" } do
			if S[key] then pcall(function() S[key]:Disconnect() end) end
		end
		clearESP()
		if S.FlyBody then S.FlyBody:Destroy() end
		Lighting.Brightness = S.OriginalBright
		Lighting.FogEnd = S.OriginalFog
		if S.GUI then S.GUI:Destroy() end
		getgenv().Sentinel = nil
		print("[sentinel] unloaded")
	end,
}