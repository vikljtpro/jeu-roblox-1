--[[
	UiKit : petites fabriques d'éléments d'interface (couleurs, coins, boutons...).
]]

local UiKit = {}

UiKit.Colors = {
	Panel = Color3.fromRGB(20, 32, 26),
	PanelSoft = Color3.fromRGB(36, 52, 42),
	Stroke = Color3.fromRGB(130, 190, 140),
	Text = Color3.fromRGB(242, 248, 238),
	Muted = Color3.fromRGB(175, 195, 180),
	Accent = Color3.fromRGB(80, 170, 95),
	Gold = Color3.fromRGB(245, 200, 80),
	Danger = Color3.fromRGB(210, 70, 70),
	Night = Color3.fromRGB(125, 145, 255),
	Blue = Color3.fromRGB(70, 110, 190),
	Disabled = Color3.fromRGB(75, 80, 78),
	Sap = Color3.fromRGB(90, 200, 255),
}

function UiKit.make(className: string, props: { [string]: any }?, children: { Instance }?): any
	local instance = Instance.new(className)
	local parent
	for key, value in props or {} do
		if key == "Parent" then
			parent = value
		else
			(instance :: any)[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = instance
	end
	if parent then
		instance.Parent = parent
	end
	return instance
end

function UiKit.corner(radius: number?)
	return UiKit.make("UICorner", { CornerRadius = UDim.new(0, radius or 10) })
end

function UiKit.stroke(color: Color3?, thickness: number?)
	return UiKit.make("UIStroke", {
		Color = color or UiKit.Colors.Stroke,
		Thickness = thickness or 2,
		Transparency = 0.25,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

function UiKit.padding(px: number)
	local pad = UDim.new(0, px)
	return UiKit.make("UIPadding", { PaddingTop = pad, PaddingBottom = pad, PaddingLeft = pad, PaddingRight = pad })
end

local function textDefaults(props, maxTextSize: number?)
	local maxSize = props.MaxTextSize or maxTextSize or 22
	props.MaxTextSize = nil
	if props.Font == nil then
		props.Font = Enum.Font.GothamBold
	end
	if props.TextColor3 == nil then
		props.TextColor3 = UiKit.Colors.Text
	end
	props.TextScaled = true
	if props.TextWrapped == nil then
		props.TextWrapped = true
	end
	return props, maxSize
end

function UiKit.label(props: { [string]: any })
	local maxSize
	props, maxSize = textDefaults(props)
	if props.BackgroundTransparency == nil then
		props.BackgroundTransparency = 1
	end
	local label = UiKit.make("TextLabel", props)
	UiKit.make("UITextSizeConstraint", { MaxTextSize = maxSize, MinTextSize = 9, Parent = label })
	return label
end

function UiKit.button(props: { [string]: any })
	local maxSize
	props, maxSize = textDefaults(props)
	if props.BackgroundColor3 == nil then
		props.BackgroundColor3 = UiKit.Colors.Accent
	end
	props.AutoButtonColor = true
	local button = UiKit.make("TextButton", props, { UiKit.corner(10), UiKit.padding(4) })
	UiKit.make("UITextSizeConstraint", { MaxTextSize = maxSize, MinTextSize = 9, Parent = button })
	return button
end

function UiKit.panel(props: { [string]: any })
	if props.BackgroundColor3 == nil then
		props.BackgroundColor3 = UiKit.Colors.Panel
	end
	if props.BackgroundTransparency == nil then
		props.BackgroundTransparency = 0.12
	end
	return UiKit.make("Frame", props, { UiKit.corner(12), UiKit.stroke() })
end

-- Échelle d'interface : lisible sur téléphone sans être énorme sur ordinateur
function UiKit.computeScale(viewport: Vector2): number
	return math.clamp(math.min(viewport.X / 1000, viewport.Y / 560), 0.62, 1.2)
end

return UiKit
