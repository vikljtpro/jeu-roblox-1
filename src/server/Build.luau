--[[
	Build : petites fonctions pour assembler le décor avec des pièces simples.
	Toutes les pièces sont ancrées ; les petites pièces décoratives ne projettent
	pas d'ombre et ne sont pas interrogeables (meilleures performances sur téléphone).
]]

local Build = {}

Build.UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- cylindre vertical (l'axe d'un cylindre Roblox est X)

function Build.dir(angleDeg: number): Vector3
	local a = math.rad(angleDeg)
	return Vector3.new(math.cos(a), 0, math.sin(a))
end

function Build.angleDiff(a: number, b: number): number
	return math.abs(((a - b + 180) % 360) - 180)
end

-- Crée une pièce ancrée. props.Decor = true : pas d'ombre, pas de collision, pas de requête.
function Build.part(parent: Instance, props: { [string]: any }): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	if props.Decor then
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
	end
	if props.Shape then
		part.Shape = props.Shape
	end
	for key, value in props do
		if key ~= "Shape" and key ~= "CFrame" and key ~= "Decor" then
			(part :: any)[key] = value
		end
	end
	if props.CFrame then
		part.CFrame = props.CFrame
	end
	part.Parent = parent
	return part
end

function Build.ball(parent: Instance, position: Vector3, size: number, props: { [string]: any }?): Part
	local p = table.clone(props or {})
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(size, size, size)
	p.CFrame = CFrame.new(position)
	return Build.part(parent, p)
end

-- Cylindre vertical posé sur "base" (le bas du cylindre est à base.Y)
function Build.column(parent: Instance, base: Vector3, height: number, diameter: number, props: { [string]: any }?): Part
	local p = table.clone(props or {})
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(height, diameter, diameter)
	p.CFrame = CFrame.new(base + Vector3.new(0, height / 2, 0)) * Build.UPRIGHT
	return Build.part(parent, p)
end

-- Disque horizontal centré sur "center"
function Build.disc(parent: Instance, center: Vector3, thickness: number, diameter: number, props: { [string]: any }?): Part
	local p = table.clone(props or {})
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(thickness, diameter, diameter)
	p.CFrame = CFrame.new(center) * Build.UPRIGHT
	return Build.part(parent, p)
end

-- Poutre entre deux points
function Build.beam(parent: Instance, a: Vector3, b: Vector3, thickness: number, props: { [string]: any }?): Part
	local p = table.clone(props or {})
	local length = (b - a).Magnitude
	p.Size = Vector3.new(thickness, thickness, length)
	p.CFrame = CFrame.lookAt((a + b) / 2, b)
	return Build.part(parent, p)
end

function Build.prompt(parent: Instance, actionText: string, objectText: string, hold: number, distance: number): ProximityPrompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.HoldDuration = hold
	prompt.MaxActivationDistance = distance
	prompt.RequiresLineOfSight = false
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.Parent = parent
	return prompt
end

function Build.light(parent: Instance, color: Color3, range: number, brightness: number): PointLight
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = range
	light.Brightness = brightness
	light.Shadows = false
	light.Parent = parent
	return light
end

function Build.folder(parent: Instance, name: string): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

return Build
