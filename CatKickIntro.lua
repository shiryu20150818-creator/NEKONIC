--[[
	猫キック☆ 起動演出 (CatKick Intro)
	=====================================================================
	流れ
	  ① 風にあおられて N が落ちてくる → 着地の音(2秒) → 崩れて3本の線になる
	  ② 大きな猫の手に踏まれて 8本に割れる
	  ③ 8本がつながって 1本の大きな線になる
	  ④ 4本に複製される
	  ⑤ 両端の線を短くして 大きな長方形になる
	  ⑥ 中央に金色の文字「猫キック☆」が 打ち込まれる (打鍵音 5秒)
	  ⑦ 画面がガラスのように砕け散る (ガラスの割れる音 1秒) → すぐに本体を起動

	色: 線=銀色 / 文字=金色
	音: 打鍵 131944804697356 (5秒に合わせて速度調整) / ガラス 124695435769496 (1秒) / 着地 139668725303708 (2秒)
	※ 音は読み込み後に長さを測り、指定の秒数になるよう再生速度を自動で調整します

	使い方 (自分のスクリプトの前に、この演出を実行する)
	  このスクリプトは「演出が終わるまで待ってから」戻ります。なので、次の順番で並べるだけでOKです。

	    -- ① 演出 (終わるまでここで待つ)
	    loadstring(game:HttpGet("https://raw.githubusercontent.com/あなた/リポジトリ/main/CatKickIntro.lua"))()
	    -- ② 演出が終わった直後に、自分のスクリプトを読み込む
	    loadstring(game:HttpGet("https://raw.githubusercontent.com/あなた/リポジトリ/main/main.lua"))()

	  設定 (実行の前に。すべて省略可):
	    getgenv().CatKickIntroConfig = {
	      text = "猫キック☆",
	      volume = 1,
	      skippable = true,                 -- 右上の SKIP ボタン
	      nextUrl = "https://あなたのURL",  -- 演出の直後に読み込む「あなた自身の」スクリプトのURL (任意)
	      onFinish = function() end,        -- 演出の直後に呼ぶ関数 (任意)
	      blocking = true,                  -- false にすると待たずに戻る
	    }
	  演出の途中で失敗しても、必ず後片付けをして onFinish / nextUrl は実行されます。
	※ 自分の画面だけの演出です (他の人には見えません / 何も取得しません)
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ContentProvider = game:GetService("ContentProvider")
local StarterGui = game:GetService("StarterGui")

local LP = Players.LocalPlayer
local env = getgenv()

local function Notify(title, text, duration)
	pcall(function()
		StarterGui:SetCore("SendNotification", {Title = title, Text = text, Duration = duration or 5})
	end)
end

if env.CatKickIntro and env.CatKickIntro.Stop then pcall(env.CatKickIntro.Stop) end

local CFG = {
	text = "猫キック☆", typeSeconds = 5, glassSeconds = 1, landSeconds = 2,
	volume = 1, skippable = true, blocking = true,
	ids = {typing = 131944804697356, glass = 124695435769496, land = 139668725303708},
	silver = Color3.fromRGB(206, 212, 224), gold = Color3.fromRGB(255, 206, 70),
	onFinish = nil, nextUrl = nil,
}
for k, v in pairs(env.CatKickIntroConfig or {}) do
	if type(v) == "table" and type(CFG[k]) == "table" then
		for a, b in pairs(v) do CFG[k][a] = b end
	else
		CFG[k] = v
	end
end

local Intro = {Done = false, skipped = false, t = 0, wind = 0, windI = 0.6, shake = 0}
env.CatKickIntro = Intro
local SKIP = "__CATKICK_SKIP__"
local rng = Random.new()
local function R(a, b) return rng:NextNumber(a, b) end
local function Lerp(a, b, t) return a + (b - a) * t end
local function Ease(t) return t * t * (3 - 2 * t) end
local function EaseOutBack(t)
	local c1, c3 = 1.70158, 2.70158
	return 1 + c3 * (t - 1) ^ 3 + c1 * (t - 1) ^ 2
end

------------------------------------------------------------------
-- GUI (黒い背景 / 3D空間 / 風 / 文字 / ひび・フラッシュ)
------------------------------------------------------------------
local Gui = Instance.new("ScreenGui")
Gui.Name = "CatKickIntro"
Gui.ResetOnSpawn = false
Gui.IgnoreGuiInset = true
Gui.DisplayOrder = 1000000
Gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
do
	local ok = pcall(function() Gui.Parent = LP:WaitForChild("PlayerGui") end)
	if not ok or not Gui.Parent then pcall(function() Gui.Parent = game:GetService("CoreGui") end) end
end

local function F(props, parent)
	local f = Instance.new("Frame")
	f.BorderSizePixel = 0
	for k, v in pairs(props) do f[k] = v end
	f.Parent = parent
	return f
end

local Back = F({Name = "Back", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), ZIndex = 1}, Gui)
local Stage = F({Name = "Stage", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2}, Gui)
local WindLayer, TextLayer, Over

local VF = Instance.new("ViewportFrame")
VF.Name = "World"
VF.Size = UDim2.fromScale(1, 1)
VF.BackgroundTransparency = 1
VF.BorderSizePixel = 0
VF.ZIndex = 1
VF.Ambient = Color3.fromRGB(125, 130, 145)
VF.LightColor = Color3.fromRGB(255, 255, 255)
VF.LightDirection = Vector3.new(-0.5, -0.6, -1)
VF.Parent = Stage
WindLayer = F({Name = "Wind", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 2, ClipsDescendants = true}, Stage)
TextLayer = F({Name = "Text", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3}, Stage)
Over = F({Name = "Over", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 4}, Gui)

-- 画面サイズが確定するまで待つ
do
	local t0 = os.clock()
	while Gui.AbsoluteSize.X < 10 and os.clock() - t0 < 1 do RunService.RenderStepped:Wait() end
end
local VW, VH = Gui.AbsoluteSize.X, Gui.AbsoluteSize.Y
if VW < 10 then
	local vs = workspace.CurrentCamera.ViewportSize
	VW, VH = vs.X, vs.Y
end

-- 3D空間 (z=0の平面を正面から見る)
local FOV = 45
local tanH = math.tan(math.rad(FOV / 2))
local aspect = VW / math.max(VH, 1)
local dist = 24
local visH = 2 * dist * tanH
local visW = visH * aspect
if visW < 30 then   -- 縦長の画面でも長方形が収まるように引く
	dist = 30 / (2 * tanH * aspect)
	visH = 2 * dist * tanH
	visW = visH * aspect
end
local pxPerUnit = VH / visH
local cam = Instance.new("Camera")
cam.FieldOfView = FOV
cam.CFrame = CFrame.lookAt(Vector3.new(0, 0, dist), Vector3.zero)
cam.Parent = VF
VF.CurrentCamera = cam

local function W2S(x, y) return UDim2.fromScale(0.5 + x / visW, 0.5 - y / visH) end
local function W2P(x, y) return Vector2.new(VW * (0.5 + x / visW), VH * (0.5 - y / visH)) end
local GY = -visH * 0.5 + visH * 0.13     -- 地面の高さ

------------------------------------------------------------------
-- サウンド (長さを測って、指定の秒数になるよう再生速度を調整)
------------------------------------------------------------------
local snd = {}
local function MakeSound(key, target)
	local s = Instance.new("Sound")
	s.Name = key
	s.SoundId = "rbxassetid://" .. tostring(CFG.ids[key])
	s.Volume = CFG.volume
	s.Parent = Gui
	local e = {s = s, target = target, ready = false}
	snd[key] = e
	task.spawn(function()
		pcall(function() ContentProvider:PreloadAsync({s}) end)
		local t0 = os.clock()
		while not s.IsLoaded and os.clock() - t0 < 4 do task.wait(0.05) end
		if s.IsLoaded and s.TimeLength > 0.05 then
			s.PlaybackSpeed = math.clamp(s.TimeLength / target, 0.15, 8)
		end
		e.ready = true
	end)
end
local function Play(key)
	local e = snd[key]
	if not e then return end
	pcall(function()
		e.s.TimePosition = 0
		e.s:Play()
	end)
	task.delay(e.target, function() pcall(function() e.s:Stop() end) end)
end
MakeSound("typing", CFG.typeSeconds)
MakeSound("glass", CFG.glassSeconds)
MakeSound("land", CFG.landSeconds)

------------------------------------------------------------------
-- 銀色の線 (本体 + ハイライト)
------------------------------------------------------------------
local T = 0.7
local function BasePart(size, color, material)
	local p = Instance.new("Part")
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size; p.Color = color; p.Material = material
	return p
end
local function MakeBar(len)
	local main = BasePart(Vector3.new(len, T, T), CFG.silver, Enum.Material.Metal)
	main.Parent = VF
	local hl = BasePart(Vector3.new(len, 0.14, 0.14), Color3.new(1, 1, 1), Enum.Material.Neon)
	hl.Transparency = 0.25
	hl.Parent = VF
	return {main = main, hl = hl, len = len}
end
local function PlaceBarCF(bar, cf)
	bar.main.CFrame = cf
	bar.hl.CFrame = cf * CFrame.new(0, T * 0.32, T * 0.5)
end
local function PlaceBar(bar, x, y, z, ang)
	PlaceBarCF(bar, CFrame.new(x, y, z) * CFrame.Angles(0, 0, ang))
end
local function ResizeBar(bar, len)
	bar.len = len
	bar.main.Size = Vector3.new(len, T, T)
	bar.hl.Size = Vector3.new(len, 0.14, 0.14)
end
local function DestroyBar(bar)
	pcall(function() bar.main:Destroy() end)
	pcall(function() bar.hl:Destroy() end)
end
local function FlashBar(bar, dur)
	bar.main.Color = Color3.new(1, 1, 1)
	bar.hl.Transparency = 0
	TweenService:Create(bar.main, TweenInfo.new(dur), {Color = CFG.silver}):Play()
	TweenService:Create(bar.hl, TweenInfo.new(dur), {Transparency = 0.25}):Play()
end

------------------------------------------------------------------
-- 風 / 物理 (回転する剛体 + 地面との衝突)
------------------------------------------------------------------
local G = 30
local function Wind(t)
	return 7 * math.sin(t * 0.9) + 3.5 * math.sin(t * 2.3 + 1.2) + 12 * math.noise(t * 0.8, 3.1)
end
local function Rot(v, a)
	local c, s = math.cos(a), math.sin(a)
	return Vector2.new(v.X * c - v.Y * s, v.X * s + v.Y * c)
end

local Bodies = {}
local function NewBody(pos, ang, vel, w, pts, invI, visual)
	local b = {
		pos = pos, ang = ang, vel = vel, w = w, pts = pts, invI = invI, visual = visual,
		e = 0.28, mu = 0.55, drag = 0.04, angDrag = 0.15, windK = 0, sleepT = 0, asleep = false, hit = false, dead = false,
	}
	table.insert(Bodies, b)
	return b
end

local function StepBody(b, dt, wind)
	if b.asleep or b.dead then return end
	b.vel = b.vel + Vector2.new(wind * b.windK, -G) * dt - b.vel * (b.drag * dt)
	b.w = b.w + (wind * b.windK * 0.35 * math.sin(2 * b.ang + 0.5)) * dt - b.w * (b.angDrag * dt)
	b.pos = b.pos + b.vel * dt
	b.ang = b.ang + b.w * dt
	local maxPen, contact = 0, false
	for _, p in ipairs(b.pts) do
		local r = Rot(p, b.ang)
		local wy = b.pos.Y + r.Y
		if wy < GY then
			contact = true
			maxPen = math.max(maxPen, GY - wy)
			local vpy = b.vel.Y + b.w * r.X
			if vpy < 0 then
				b.hit = true
				b.hitSpeed = math.max(b.hitSpeed or 0, -vpy)
				local j = -(1 + b.e) * vpy / (1 + r.X * r.X * b.invI)
				b.vel = b.vel + Vector2.new(0, j)
				b.w = b.w + r.X * j * b.invI
				local vt = b.vel.X - b.w * r.Y
				local jt = math.clamp(-vt / (1 + r.Y * r.Y * b.invI), -b.mu * j, b.mu * j)
				b.vel = b.vel + Vector2.new(jt, 0)
				b.w = b.w - r.Y * jt * b.invI
			end
		end
	end
	if maxPen > 0 then b.pos = b.pos + Vector2.new(0, maxPen) end
	local lim = visW * 0.5 - 1.5
	if b.pos.X < -lim then
		b.pos = Vector2.new(-lim, b.pos.Y); b.vel = Vector2.new(math.abs(b.vel.X) * 0.4, b.vel.Y)
	elseif b.pos.X > lim then
		b.pos = Vector2.new(lim, b.pos.Y); b.vel = Vector2.new(-math.abs(b.vel.X) * 0.4, b.vel.Y)
	end
	if contact and b.vel.Magnitude < 0.45 and math.abs(b.w) < 0.5 then
		b.sleepT += dt
		if b.sleepT > 0.25 then b.asleep = true; b.vel = Vector2.zero; b.w = 0 end
	else
		b.sleepT = 0
	end
end

local function MakeRod(bar, center, ang, vel, w, z)
	local L = bar.len
	local pts = {Vector2.new(-L / 2, -T / 2), Vector2.new(-L / 2, T / 2), Vector2.new(L / 2, -T / 2), Vector2.new(L / 2, T / 2)}
	local invI = 12 / (L * L + T * T)
	local b = NewBody(center, ang, vel, w, pts, invI, function(body)
		PlaceBar(bar, body.pos.X, body.pos.Y, z, body.ang)
	end)
	b.bar = bar
	b.z = z
	b.windK = 0.15
	return b
end

------------------------------------------------------------------
-- 3Dの火花 / 画面の粒 / 風の筋
------------------------------------------------------------------
local Sparks3, UIP, Streaks = {}, {}, {}
local function Spark(x, y, count, speed, color, full)
	for _ = 1, count do
		local s = R(0.12, 0.3)
		local p = BasePart(Vector3.new(s, s, s), color or Color3.new(1, 1, 1), Enum.Material.Neon)
		p.CFrame = CFrame.new(x + R(-0.4, 0.4), y, R(-0.3, 0.9))
		p.Parent = VF
		local a = full and R(0, math.pi * 2) or R(0.2, math.pi - 0.2)
		local sp = R(speed * 0.35, speed)
		table.insert(Sparks3, {p = p, v = Vector3.new(math.cos(a) * sp, math.sin(a) * sp, R(-2, 4)), life = R(0.45, 0.9), age = 0})
	end
end

local function UIParticle(px, color, count, speed)
	for _ = 1, count do
		local s = rng:NextInteger(3, 8)
		local f = F({
			Size = UDim2.fromOffset(s, s), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(px.X, px.Y),
			BackgroundColor3 = color, Rotation = R(0, 90), ZIndex = 6,
		}, TextLayer)
		local a = R(0, math.pi * 2)
		local sp = R(speed * 0.3, speed)
		table.insert(UIP, {f = f, x = px.X, y = px.Y, vx = math.cos(a) * sp, vy = math.sin(a) * sp - speed * 0.3, life = R(0.4, 0.8), age = 0})
	end
end

-- 風の筋 (落下中に流れる白い線)
for _ = 1, 18 do
	local len = R(60, 190)
	local f = F({
		Size = UDim2.fromOffset(len, rng:NextInteger(1, 2)), BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1, ZIndex = 2,
	}, WindLayer)
	table.insert(Streaks, {f = f, x = R(0, VW), y = R(0, VH), len = len, sp = R(0.6, 1.4)})
end

------------------------------------------------------------------
-- ガラスの破片 (三角形) / 飛び散る線 / 飛び散る文字
------------------------------------------------------------------
local Shards, Flyers, CharFly = {}, {}, {}

local function DrawTri(a, b, c, w1, w2, thick)
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	w1.Size = Vector3.new(thick, height, math.abs(ab:Dot(back)))
	w1.CFrame = CFrame.fromMatrix((a + b) / 2, right, up, back)
	w2.Size = Vector3.new(thick, height, math.abs(ac:Dot(back)))
	w2.CFrame = CFrame.fromMatrix((a + c) / 2, -right, up, -back)
end

local function BuildShards()
	local zz = -1.2
	local ext = (dist + 1.2) / dist * 1.3
	local sw, sh = visW * ext, visH * ext
	local cols, rows = 10, 6
	local verts = {}
	for j = 0, rows do
		for i = 0, cols do
			local x = (-0.5 + i / cols) * sw
			local y = (0.5 - j / rows) * sh
			if i > 0 and i < cols and j > 0 and j < rows then
				x += R(-0.35, 0.35) * sw / cols
				y += R(-0.35, 0.35) * sh / rows
			end
			verts[j * (cols + 1) + i + 1] = Vector3.new(x, y, zz)
		end
	end
	local out = {}
	for j = 0, rows - 1 do
		for i = 0, cols - 1 do
			local v00 = verts[j * (cols + 1) + i + 1]
			local v10 = verts[j * (cols + 1) + i + 2]
			local v01 = verts[(j + 1) * (cols + 1) + i + 1]
			local v11 = verts[(j + 1) * (cols + 1) + i + 2]
			local tris
			if rng:NextNumber() < 0.5 then tris = {{v00, v10, v11}, {v00, v11, v01}} else tris = {{v00, v10, v01}, {v10, v11, v01}} end
			for _, t in ipairs(tris) do
				local shade = rng:NextInteger(0, 12)
				local col = Color3.fromRGB(8 + shade, 10 + shade, 18 + shade)
				local w1, w2 = Instance.new("WedgePart"), Instance.new("WedgePart")
				for _, w in ipairs({w1, w2}) do
					w.Anchored = true; w.CanCollide = false; w.CanQuery = false; w.CanTouch = false; w.CastShadow = false
					w.Color = col; w.Material = Enum.Material.SmoothPlastic
				end
				DrawTri(t[1], t[2], t[3], w1, w2, 0.06)
				w1.Parent = VF; w2.Parent = VF
				local cen = (t[1] + t[2] + t[3]) / 3
				local base = CFrame.new(cen)
				table.insert(out, {
					parts = {{p = w1, rel = base:ToObjectSpace(w1.CFrame)}, {p = w2, rel = base:ToObjectSpace(w2.CFrame)}},
					pos = cen, rot = CFrame.new(), vel = Vector3.zero, spin = Vector3.zero, fade = 0,
				})
			end
		end
	end
	return out
end

------------------------------------------------------------------
-- 猫の手 (踏みつけ)
------------------------------------------------------------------
local function MakePaw()
	local parts = {}
	local fur, pad = Color3.fromRGB(246, 246, 250), Color3.fromRGB(238, 150, 172)
	local function Ball(size, rel, color)
		local p = BasePart(size, color, Enum.Material.SmoothPlastic)
		p.Shape = Enum.PartType.Ball
		p.Parent = VF
		table.insert(parts, {p = p, rel = rel})
	end
	local toes = {{-3.6, 6.4}, {-1.25, 8.0}, {1.25, 8.0}, {3.6, 6.4}}
	Ball(Vector3.new(10, 9, 2.2), Vector3.new(0, 4.3, 0), fur)
	for _, t in ipairs(toes) do Ball(Vector3.new(3.0, 3.4, 1.9), Vector3.new(t[1], t[2] + 0.6, 0.1), fur) end
	Ball(Vector3.new(4.6, 3.8, 1.2), Vector3.new(0, 2.4, 1.0), pad)
	for _, t in ipairs(toes) do Ball(Vector3.new(1.7, 2.1, 1.0), Vector3.new(t[1], t[2] + 0.6, 1.0), pad) end
	return parts
end
local function PlacePaw(paw, x, y, z, sy)
	for _, e in ipairs(paw) do
		e.p.CFrame = CFrame.new(x + e.rel.X, y + e.rel.Y * sy, z + e.rel.Z)
	end
end
local function DestroyPaw(paw)
	for _, e in ipairs(paw) do pcall(function() e.p:Destroy() end) end
end

------------------------------------------------------------------
-- 毎フレームの共通更新 (物理 / 火花 / 破片 / 風 / 画面ゆれ)
------------------------------------------------------------------
local function UpdateCommon(dt)
	local t = Intro.t
	local wind = Wind(t)
	Intro.wind = wind

	for _ = 1, 4 do
		for _, b in ipairs(Bodies) do StepBody(b, dt / 4, wind) end
	end
	for i = #Bodies, 1, -1 do
		local b = Bodies[i]
		if b.dead then
			table.remove(Bodies, i)
		elseif b.visual then
			b.visual(b)
		end
	end

	for i = #Sparks3, 1, -1 do
		local s = Sparks3[i]
		s.age += dt
		if s.age >= s.life then
			s.p:Destroy(); table.remove(Sparks3, i)
		else
			s.v += Vector3.new(0, -G * 0.8, 0) * dt
			s.p.CFrame = s.p.CFrame + s.v * dt
			s.p.Transparency = math.clamp((s.age / s.life - 0.5) / 0.5, 0, 1)
		end
	end

	for i = #UIP, 1, -1 do
		local p = UIP[i]
		p.age += dt
		if p.age >= p.life then
			p.f:Destroy(); table.remove(UIP, i)
		else
			p.vy += 900 * dt
			p.x += p.vx * dt; p.y += p.vy * dt
			p.f.Position = UDim2.fromOffset(p.x, p.y)
			p.f.BackgroundTransparency = p.age / p.life
		end
	end

	-- 風の筋
	local intensity = Intro.windI
	local sign = wind >= 0 and 1 or -1
	for _, s in ipairs(Streaks) do
		local speed = (math.abs(wind) * 1.4 + 6) * pxPerUnit * s.sp
		s.x += sign * speed * dt
		s.y += -wind * 0.25 * dt * s.sp
		if s.x > VW + s.len then s.x = -s.len elseif s.x < -s.len then s.x = VW + s.len end
		if s.y > VH then s.y = 0 elseif s.y < 0 then s.y = VH end
		s.f.Position = UDim2.fromOffset(s.x, s.y)
		s.f.Rotation = -wind * 0.6
		s.f.BackgroundTransparency = 1 - 0.55 * intensity * math.clamp(math.abs(wind) / 9 + 0.25, 0, 1)
	end

	-- ガラスの破片
	for _, sh in ipairs(Shards) do
		if sh.active then
			sh.vel += Vector3.new(0, -G * 0.9, 0) * dt
			sh.pos += sh.vel * dt
			sh.rot = CFrame.Angles(sh.spin.X * dt, sh.spin.Y * dt, sh.spin.Z * dt) * sh.rot
			local cf = CFrame.new(sh.pos) * sh.rot
			sh.fade = math.clamp(sh.fade + dt * 1.1, 0, 1)
			for _, e in ipairs(sh.parts) do
				e.p.CFrame = cf * e.rel
				if sh.fade > 0.65 then e.p.Transparency = (sh.fade - 0.65) / 0.35 end
			end
		end
	end
	for i = #Flyers, 1, -1 do
		local f = Flyers[i]
		f.age += dt
		f.vel += Vector3.new(0, -G * 0.9, 0) * dt
		f.pos += f.vel * dt
		f.rot = CFrame.Angles(f.spin.X * dt, f.spin.Y * dt, f.spin.Z * dt) * f.rot
		PlaceBarCF(f.bar, CFrame.new(f.pos) * f.rot)
		if f.age > 0.7 then
			local tr = math.clamp((f.age - 0.7) / 0.35, 0, 1)
			f.bar.main.Transparency = tr; f.bar.hl.Transparency = math.max(tr, 0.25)
		end
	end
	for i = #CharFly, 1, -1 do
		local c = CharFly[i]
		c.age += dt
		c.vy += 2000 * dt
		c.x += c.vx * dt; c.y += c.vy * dt
		c.rot += c.spin * dt
		c.f.Position = UDim2.fromOffset(c.x, c.y)
		c.f.Rotation = c.rot
		if c.age > 0.6 then
			c.f.TextTransparency = math.clamp((c.age - 0.6) / 0.4, 0, 1)
		end
	end

	-- 画面ゆれ
	if Intro.shake > 0.3 then
		Stage.Position = UDim2.fromOffset(R(-1, 1) * Intro.shake, R(-1, 1) * Intro.shake)
		Intro.shake *= 0.86 ^ (dt * 60)
	else
		Intro.shake = 0
		Stage.Position = UDim2.fromOffset(0, 0)
	end
end

local function Tick()
	local dt = RunService.RenderStepped:Wait()
	dt = math.min(dt, 1 / 20)
	if Intro.skipped then error(SKIP) end
	Intro.t += dt
	UpdateCommon(dt)
	return dt
end
local function Animate(dur, fn)
	local t0 = Intro.t
	while true do
		local a = math.clamp((Intro.t - t0) / dur, 0, 1)
		fn(a)
		if a >= 1 then break end
		Tick()
	end
end
local function Wait(sec) Animate(sec, function() end) end
local function AllAsleep(list)
	for _, b in ipairs(list) do
		if not b.asleep then return false end
	end
	return true
end

-- SKIPボタン
if CFG.skippable then
	local sk = Instance.new("TextButton")
	sk.Size = UDim2.fromOffset(86, 34)
	sk.AnchorPoint = Vector2.new(1, 0)
	sk.Position = UDim2.new(1, -12, 0, 12)
	sk.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
	sk.BackgroundTransparency = 0.35
	sk.Text = "SKIP ▶"
	sk.TextColor3 = Color3.fromRGB(200, 205, 215)
	sk.Font = Enum.Font.GothamBold
	sk.TextSize = 15
	sk.BorderSizePixel = 0
	sk.ZIndex = 20
	sk.Parent = Gui
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = sk
	sk.Activated:Connect(function() Intro.skipped = true end)
end

------------------------------------------------------------------
-- 本編
------------------------------------------------------------------
local function RunSequence()
	Wait(0.45)

	-- ① N が風にあおられて落ちてくる
	local defs = {
		{off = Vector2.new(-2.5, 0), ang = math.pi / 2, len = 7, z = 0.3},
		{off = Vector2.new(2.5, 0), ang = math.pi / 2, len = 7, z = -0.3},
		{off = Vector2.zero, ang = math.atan2(-7, 5), len = math.sqrt(74), z = 0},
	}
	local nBars = {}
	for i, d in ipairs(defs) do nBars[i] = MakeBar(d.len) end
	local nPts = {Vector2.new(-2.85, 3.85), Vector2.new(2.85, 3.85), Vector2.new(-2.85, -3.85), Vector2.new(2.85, -3.85)}
	local nBody = NewBody(Vector2.new(R(-3, 3), visH / 2 + 6), 0.35, Vector2.new(R(-1, 1), 0), R(-1.2, 1.2), nPts, 1 / 7.6, function(b)
		for i, d in ipairs(defs) do
			local c = b.pos + Rot(d.off, b.ang)
			PlaceBar(nBars[i], c.X, c.Y, d.z, b.ang + d.ang)
		end
	end)
	nBody.windK = 1
	nBody.e = 0.22
	Intro.windI = 1
	while not nBody.hit do Tick() end

	-- 着地: 音(2秒) → 崩れて3本の線
	Play("land")
	Intro.shake = 22
	Spark(nBody.pos.X, GY + 0.3, 34, 15, Color3.new(1, 1, 1), false)
	nBody.dead = true
	local rods = {}
	for i, d in ipairs(defs) do
		local r = Rot(d.off, nBody.ang)
		local center = nBody.pos + r
		local v = nBody.vel + Vector2.new(-nBody.w * r.Y, nBody.w * r.X) + Vector2.new(R(-4, 4), R(2, 6))
		rods[i] = MakeRod(nBars[i], center, nBody.ang + d.ang, v, nBody.w + R(-4, 4), d.z)
	end
	do
		local t0 = Intro.t
		while Intro.t - t0 < 2.4 and not AllAsleep(rods) do Tick() end
	end
	Intro.windI = 0
	Wait(0.45)

	-- ② 猫の手に踏まれて 8本
	local cx = 0
	for _, r in ipairs(rods) do cx += r.pos.X end
	cx /= #rods
	local paw = MakePaw()
	local pawY0 = visH / 2 + 12
	local pawY1 = GY + 0.3
	PlacePaw(paw, cx, pawY0, 1.8, 1)
	Animate(0.34, function(a) PlacePaw(paw, cx, Lerp(pawY0, pawY1, a * a), 1.8, 1) end)
	Intro.shake = 34
	Spark(cx, GY + 0.5, 46, 18, Color3.new(1, 1, 1), false)
	local pieces = {}
	local counts = {3, 3, 2}
	for i, rod in ipairs(rods) do
		local n = counts[i]
		local L = rod.bar.len
		local seg = L / n
		local dir = Vector2.new(math.cos(rod.ang), math.sin(rod.ang))
		for k = 1, n do
			local off = (k - (n + 1) / 2) * seg
			local center = rod.pos + dir * off
			local bar = MakeBar(seg - 0.04)
			local piece = MakeRod(bar, center, rod.ang, Vector2.new((center.X - cx) * 1.1 + R(-1.5, 1.5), R(5, 10)), R(-6, 6), rod.z)
			piece.windK = 0
			table.insert(pieces, piece)
		end
		rod.dead = true
		DestroyBar(rod.bar)
	end
	Animate(0.12, function(a) PlacePaw(paw, cx, pawY1, 1.8, Lerp(1, 0.82, a)) end)
	Wait(0.3)
	Animate(0.55, function(a)
		local e = 1 - (1 - a) ^ 2
		PlacePaw(paw, cx, Lerp(pawY1, pawY0, e), 1.8, Lerp(0.82, 1, e))
	end)
	DestroyPaw(paw)
	do
		local t0 = Intro.t
		while Intro.t - t0 < 2.2 and not AllAsleep(pieces) do Tick() end
	end
	Wait(0.35)

	-- ③ 8本がつながって 1本の大きな線
	table.sort(pieces, function(a, b) return a.pos.X < b.pos.X end)
	local total = 0
	for _, p in ipairs(pieces) do total += p.bar.len + 0.04 end
	local cursor = -total / 2
	local info = {}
	for i, p in ipairs(pieces) do
		local width = p.bar.len + 0.04
		p.dead = true
		info[i] = {
			p = p, sx = p.pos.X, sy = p.pos.Y, sa = p.ang, z = p.z, tx = cursor + width / 2,
			ta = math.floor(p.ang / math.pi + 0.5) * math.pi, arc = R(1.5, 3.6), delay = (i - 1) * 0.09,
		}
		cursor += width
	end
	do
		local dur = 1.0
		local totalT = dur + 0.09 * #info
		local t0 = Intro.t
		while true do
			local el = Intro.t - t0
			for _, m in ipairs(info) do
				local u = math.clamp((el - m.delay) / dur, 0, 1)
				local e = Ease(u)
				PlaceBar(m.p.bar, Lerp(m.sx, m.tx, e), Lerp(m.sy, 0, e) + math.sin(math.pi * e) * m.arc, Lerp(m.z, 0, e), Lerp(m.sa, m.ta, e))
			end
			if el >= totalT then break end
			Tick()
		end
	end
	local Lines = {}
	for _, m in ipairs(info) do DestroyBar(m.p.bar) end
	Lines[1] = {bar = MakeBar(total), x = 0, y = 0, z = 0, ang = 0}
	PlaceBar(Lines[1].bar, 0, 0, 0, 0)
	FlashBar(Lines[1].bar, 0.5)
	Spark(0, 0, 40, 12, Color3.new(1, 1, 1), true)
	Intro.shake = 10
	Wait(0.45)

	-- ④ 4本に複製
	local ys = {6.4, 2.1, -2.1, -6.4}
	for i = 2, 4 do
		Lines[i] = {bar = MakeBar(total), x = 0, y = 0, z = 0.2 * (i - 1), ang = 0}
		Lines[i].bar.main.Transparency = 0.85
	end
	Animate(0.75, function(a)
		local e = EaseOutBack(a)
		for i, l in ipairs(Lines) do
			l.y = Lerp(0, ys[i], e)
			if i > 1 then l.bar.main.Transparency = 0.85 * (1 - Ease(a)) end
			PlaceBar(l.bar, l.x, l.y, l.z, l.ang)
		end
	end)
	for _, l in ipairs(Lines) do FlashBar(l.bar, 0.4) end
	Spark(0, 0, 30, 14, Color3.new(1, 1, 1), true)
	Wait(0.4)

	-- ⑤ 両端の線を短くして 大きな長方形に
	local H = 9
	local W = total
	Animate(1.2, function(a)
		local e = Ease(a)
		for i, l in ipairs(Lines) do
			l.z = Lerp(l.z, 0, e)
		end
		-- 真ん中の2本 = 上下の辺
		Lines[2].y = Lerp(ys[2], H / 2 - T / 2, e)
		Lines[3].y = Lerp(ys[3], -(H / 2 - T / 2), e)
		-- 両端の2本 = 左右の辺 (短くして立てる)
		Lines[1].x = Lerp(0, -(W / 2 - T / 2), e); Lines[1].y = Lerp(ys[1], 0, e)
		Lines[4].x = Lerp(0, (W / 2 - T / 2), e); Lines[4].y = Lerp(ys[4], 0, e)
		for _, i in ipairs({1, 4}) do
			Lines[i].ang = Lerp(0, math.pi / 2, e)
			ResizeBar(Lines[i].bar, Lerp(total, H, e))
		end
		for _, l in ipairs(Lines) do PlaceBar(l.bar, l.x, l.y, l.z, l.ang) end
	end)
	for _, l in ipairs(Lines) do FlashBar(l.bar, 0.5) end
	Intro.shake = 9
	Wait(0.35)

	-- ⑥ 中央に金色の文字が打ち込まれる (打鍵音 5秒)
	local chars = {}
	for _, cp in utf8.codes(CFG.text) do table.insert(chars, utf8.char(cp)) end
	local n = #chars
	local innerW = (W - 1.4) * pxPerUnit
	local innerH = (H - 1.4) * pxPerUnit
	local cs = math.min(innerH * 0.62, innerW / (n * 1.12))
	local gap = cs * 1.08
	local labels, centers = {}, {}
	local gold = CFG.gold
	local glow = F({
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(innerW, innerH),
		BackgroundColor3 = gold, BackgroundTransparency = 0.94, ZIndex = 1,
	}, TextLayer)
	for i, ch in ipairs(chars) do
		local px = VW / 2 + (i - (n + 1) / 2) * gap
		local py = VH / 2
		centers[i] = Vector2.new(px, py)
		local l = Instance.new("TextLabel")
		l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Position = UDim2.fromOffset(px, py)
		l.Size = UDim2.fromOffset(cs, cs)
		l.BackgroundTransparency = 1
		l.Text = ch
		l.Font = Enum.Font.GothamBlack
		l.TextScaled = true
		l.TextColor3 = Color3.new(1, 1, 1)
		l.TextTransparency = 1
		l.ZIndex = 5
		l.Parent = TextLayer
		local grad = Instance.new("UIGradient")
		grad.Rotation = 90
		grad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 246, 180)),
			ColorSequenceKeypoint.new(0.5, gold),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(176, 122, 12)),
		})
		grad.Parent = l
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(110, 72, 0)
		st.Thickness = math.max(2, cs * 0.04)
		st.Parent = l
		local sc = Instance.new("UIScale")
		sc.Scale = 1.7
		sc.Parent = l
		labels[i] = {l = l, sc = sc, shown = false}
	end
	local cursor = F({
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(math.max(3, cs * 0.05), cs * 0.82),
		BackgroundColor3 = gold, ZIndex = 6, Visible = false,
	}, TextLayer)
	Play("typing")
	local reveal = {}
	for i = 1, n do reveal[i] = 0.35 + (i - 1) * (CFG.typeSeconds - 1.2) / math.max(n - 1, 1) end
	local tt0 = Intro.t
	while Intro.t - tt0 < CFG.typeSeconds do
		local el = Intro.t - tt0
		local shown = 0
		for i, e in ipairs(labels) do
			if not e.shown and el >= reveal[i] then
				e.shown = true
				TweenService:Create(e.l, TweenInfo.new(0.12), {TextTransparency = 0}):Play()
				TweenService:Create(e.sc, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
				UIParticle(centers[i], gold, 14, cs * 2.2)
				Intro.shake = math.max(Intro.shake, 4)
				for _, l in ipairs(Lines) do l.bar.hl.Transparency = 0 end
			end
			if e.shown then shown = i end
		end
		for _, l in ipairs(Lines) do
			l.bar.hl.Transparency = math.min(l.bar.hl.Transparency + 0.02, 0.25)
		end
		glow.BackgroundTransparency = 0.94 - 0.06 * (0.5 + 0.5 * math.sin(el * 5))
		-- カーソル
		if shown < n then
			local cp = centers[shown + 1]
			cursor.Position = UDim2.fromOffset(cp.X - gap * 0.5 + 2, cp.Y)
			cursor.Visible = math.floor(el * 4) % 2 == 0
		else
			cursor.Visible = false
		end
		Tick()
	end
	cursor.Visible = false
	Wait(0.55)

	-- ⑦ 画面が砕け散る (ガラスの音 1秒) → すぐ起動
	Play("glass")
	local imp = Vector2.new(R(-2, 2), R(-1, 2))
	local impPx = W2P(imp.X, imp.Y)
	Intro.shake = 38
	local flash = F({Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.35, ZIndex = 1}, Over)
	TweenService:Create(flash, TweenInfo.new(0.3), {BackgroundTransparency = 1}):Play()
	-- ひび割れ
	local cracks = {}
	local function Crack(x0, y0, x1, y1, th)
		local dx, dy = x1 - x0, y1 - y0
		local len = math.sqrt(dx * dx + dy * dy)
		local f = F({
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset((x0 + x1) / 2, (y0 + y1) / 2),
			Size = UDim2.fromOffset(len, th), Rotation = math.deg(math.atan2(dy, dx)), BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0.1, ZIndex = 3,
		}, Over)
		table.insert(cracks, f)
	end
	for i = 1, 14 do
		local a = i / 14 * math.pi * 2 + R(-0.2, 0.2)
		local x, y = impPx.X, impPx.Y
		for s = 1, 5 do
			local len = R(0.06, 0.17) * VH
			local a2 = a + R(-0.35, 0.35)
			local nx, ny = x + math.cos(a2) * len, y + math.sin(a2) * len
			Crack(x, y, nx, ny, math.max(1, 3 - s * 0.4))
			x, y = nx, ny
		end
	end
	Wait(0.16)

	-- 破片 (背景) を割る
	Back.Visible = false
	Shards = BuildShards()
	for _, sh in ipairs(Shards) do
		local d = Vector2.new(sh.pos.X - imp.X, sh.pos.Y - imp.Y)
		local dl = math.max(d.Magnitude, 0.1)
		local dirv = d / dl
		local sp = (14 / (1 + dl * 0.08)) * R(0.6, 1.25)
		sh.vel = Vector3.new(dirv.X * sp, dirv.Y * sp + R(0, 3), R(3, 10))
		sh.spin = Vector3.new(R(-6, 6), R(-6, 6), R(-6, 6))
		sh.active = true
	end
	-- 長方形の線を細かく割る
	for _, l in ipairs(Lines) do
		local len = l.bar.len
		local segs = math.max(3, math.floor(len / 3.6))
		local dir = Vector2.new(math.cos(l.ang), math.sin(l.ang))
		local seg = len / segs
		for k = 1, segs do
			local c = Vector2.new(l.x, l.y) + dir * ((k - (segs + 1) / 2) * seg)
			local bar = MakeBar(seg - 0.03)
			local cf = CFrame.new(c.X, c.Y, l.z) * CFrame.Angles(0, 0, l.ang)
			PlaceBarCF(bar, cf)
			local d = c - imp
			local dl = math.max(d.Magnitude, 0.1)
			local dv = d / dl
			local sp = (12 / (1 + dl * 0.07)) * R(0.7, 1.2)
			table.insert(Flyers, {
				bar = bar, pos = Vector3.new(c.X, c.Y, l.z), rot = CFrame.Angles(0, 0, l.ang),
				vel = Vector3.new(dv.X * sp, dv.Y * sp + R(0, 3), R(3, 9)), spin = Vector3.new(R(-6, 6), R(-6, 6), R(-6, 6)), age = 0,
			})
		end
		DestroyBar(l.bar)
	end
	-- 文字も飛び散る
	for i, e in ipairs(labels) do
		local c = centers[i]
		local d = c - impPx
		local dl = math.max(d.Magnitude, 1)
		local dv = d / dl
		table.insert(CharFly, {
			f = e.l, x = c.X, y = c.Y, vx = dv.X * R(260, 520), vy = dv.Y * R(260, 520) - 300, rot = 0, spin = R(-420, 420), age = 0,
		})
	end
	glow:Destroy()
	for i, f in ipairs(cracks) do
		TweenService:Create(f, TweenInfo.new(0.7), {BackgroundTransparency = 1}):Play()
	end
	Intro.shake = 24
	Spark(imp.X, imp.Y, 40, 22, Color3.new(1, 1, 1), true)
	Wait(CFG.glassSeconds)
end

------------------------------------------------------------------
-- 実行 / 後片付け / 次のスクリプトの起動
------------------------------------------------------------------
local cleaned = false
local function Cleanup()
	if cleaned then return end
	cleaned = true
	for _, e in pairs(snd) do pcall(function() e.s:Stop() end) end
	pcall(function() Gui:Destroy() end)
end
Intro.Stop = function()
	Intro.skipped = true
	Cleanup()
	Intro.Done = true
end
Intro.Skip = function() Intro.skipped = true end

local function Main()
	local ok, err = pcall(RunSequence)
	Cleanup()
	if not ok and err ~= SKIP and not tostring(err):find(SKIP, 1, true) then
		Notify("演出エラー", tostring(err), 6)
	end
	Intro.Done = true
	-- 演出が終わった直後に、次の処理を起動する
	if type(CFG.onFinish) == "function" then
		local ok2, e2 = pcall(CFG.onFinish)
		if not ok2 then Notify("onFinishエラー", tostring(e2), 6) end
	end
	if type(CFG.nextUrl) == "string" and CFG.nextUrl ~= "" then
		local ok3, e3 = pcall(function()
			loadstring(game:HttpGet(CFG.nextUrl))()
		end)
		if not ok3 then Notify("起動エラー", tostring(e3), 8) end
	end
end

if CFG.blocking then
	Main()
else
	task.spawn(Main)
end
