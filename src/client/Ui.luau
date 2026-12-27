-- Small helpers and the one palette every screen uses.
local TweenService = game:GetService("TweenService")

local Ui = {}

local rgb = Color3.fromRGB
Ui.color = {
	ink = rgb(20, 14, 16),
	panel = rgb(34, 22, 25),
	raised = rgb(52, 33, 36),
	line = rgb(96, 64, 58),
	paper = rgb(247, 236, 217),
	muted = rgb(196, 172, 156),
	gold = rgb(240, 192, 96),
	red = rgb(206, 48, 44),
	green = rgb(104, 204, 140),
	blue = rgb(120, 176, 246),
}
Ui.title = Font.new("rbxasset://fonts/families/Oswald.json", Enum.FontWeight.Bold)
Ui.body = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium)
Ui.bold = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold)
Ui.brush = Font.new("rbxasset://fonts/families/PermanentMarker.json")

function Ui.new(class, props, children)
	local o = Instance.new(class)
	local parent = nil
	if o:IsA("GuiObject") then
		o.BorderSizePixel = 0
	end
	if o:IsA("TextLabel") or o:IsA("TextButton") then
		o.FontFace = Ui.body
		o.TextColor3 = Ui.color.paper
		o.TextSize = 16
	end
	if o:IsA("GuiButton") then
		o.AutoButtonColor = false
	end
	for k, v in props or {} do
		if k == "Parent" then
			parent = v
		else
			o[k] = v
		end
	end
	for _, c in children or {} do
		c.Parent = o
	end
	o.Parent = parent
	return o
end

function Ui.corner(radius: any)
	local r: any = if typeof(radius) == "number" then UDim.new(0, radius) else radius
	return Ui.new("UICorner", { CornerRadius = r })
end

function Ui.stroke(color, thickness, transparency)
	return Ui.new("UIStroke", {
		Color = color,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function Ui.pad(x, y)
	return Ui.new("UIPadding", {
		PaddingLeft = UDim.new(0, x),
		PaddingRight = UDim.new(0, x),
		PaddingTop = UDim.new(0, y or x),
		PaddingBottom = UDim.new(0, y or x),
	})
end

function Ui.list(direction, gap, h, v)
	return Ui.new("UIListLayout", {
		FillDirection = direction,
		Padding = UDim.new(0, gap),
		HorizontalAlignment = h or Enum.HorizontalAlignment.Left,
		VerticalAlignment = v or Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	})
end

function Ui.tween(o, seconds, goal, style, direction)
	local t = TweenService:Create(
		o,
		TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out),
		goal
	)
	t:Play()
	return t
end

-- kinds: "primary" gold, "danger" red, "quiet" dark
function Ui.button(props, kind, onClick)
	local c = Ui.color
	local fill = kind == "primary" and c.gold or kind == "danger" and c.red or c.raised
	local ink = kind == "primary" and c.ink or c.paper
	local b = Ui.new("TextButton", {
		BackgroundColor3 = fill,
		TextColor3 = ink,
		FontFace = Ui.bold,
		TextSize = 18,
	}, { Ui.corner(8) })
	if kind == "quiet" then
		Ui.stroke(c.line, 1).Parent = b
	end
	for k, v in props do
		b[k] = v
	end
	local scale = Ui.new("UIScale", { Parent = b })
	local function paint(hot)
		Ui.tween(b, 0.12, { BackgroundColor3 = hot and fill:Lerp(Color3.new(1, 1, 1), 0.16) or fill })
	end
	b.MouseEnter:Connect(function()
		paint(true)
	end)
	b.MouseLeave:Connect(function()
		paint(false)
		Ui.tween(scale, 0.1, { Scale = 1 })
	end)
	b.SelectionGained:Connect(function()
		paint(true)
	end)
	b.SelectionLost:Connect(function()
		paint(false)
	end)
	b.MouseButton1Down:Connect(function()
		Ui.tween(scale, 0.06, { Scale = 0.95 })
	end)
	b.MouseButton1Up:Connect(function()
		Ui.tween(scale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
	end)
	b.Activated:Connect(function()
		require("./Audio").play("click", 0.5)
		onClick()
	end)
	return b
end

function Ui.portrait(userId, size)
	return userId
			and userId > 0
			and `rbxthumb://type=AvatarHeadShot&id={userId}&w={size or 150}&h={size or 150}`
		or ""
end

return Ui
