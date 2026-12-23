local GeometryService = game:GetService("GeometryService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local RAY_LENGTH = 1000
local TUNING_DEFAULTS = {
	FragmentRadius = 8,
	SiteSpacing = 4,
	FragmentImpulse = 60,
	DirectionInfluence = 1,
	CameraTilt = 3,
	DebugTimeScale = 0.4,
	ActionCooldown = 0,
}
for name, value in TUNING_DEFAULTS do
	if script:GetAttribute(name) == nil then
		script:SetAttribute(name, value)
	end
end

local function tuning(name: string): number
	return script:GetAttribute(name) or TUNING_DEFAULTS[name]
end

local function shatterAtCrosshair()
  
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end

	local viewport = camera.ViewportSize
	local ray = camera:ViewportPointToRay(viewport.X / 2, viewport.Y / 2)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = player.Character and { player.Character } or {}

	local hit = Workspace:Raycast(ray.Origin, ray.Direction * RAY_LENGTH, params)
	local part = hit and hit.Instance
	local isSpherePart = part and part:IsA("Part") and part.Shape == Enum.PartType.Ball
	local isSphereRemainder = part and part:GetAttribute("ShatterTarget") == true
	if not part or (not isSpherePart and not isSphereRemainder) then
		return
	end
	local hitTime = os.clock()
	print("[SphereShatter] Valid sphere hit; generating fragment sites")
	local originalMaterial = part.Material
	local sphereCenter = part:GetAttribute("ShatterCenter") or part.Position
	local centerToHit = hit.Position - sphereCenter
	local defaultNormal = if centerToHit.Magnitude > 0.001 then centerToHit.Unit else hit.Normal
	local awayFromCamera = hit.Position - camera.CFrame.Position
	local impulseNormal = defaultNormal
	if awayFromCamera.Magnitude > 0.001 then
		local incidence = math.abs(defaultNormal:Dot(ray.Direction.Unit))
		local grazingAmount = 1 - incidence
		local tiltAmount = tuning("CameraTilt") * grazingAmount ^ 2
		impulseNormal = (defaultNormal + awayFromCamera.Unit * tiltAmount).Unit
	end
	local siteStart = os.clock()
	local sitesOk, sites = pcall(function()
		return GeometryService:GenerateFragmentSites(part, {
			Origin = hit.Position,
			Radius = tuning("FragmentRadius"),
			SiteSpacing = tuning("SiteSpacing"),
		})
	end)
	local siteDuration = os.clock() - siteStart
	if not sitesOk then
		warn(string.format("[SphereShatter] GenerateFragmentSites failed after %.3f s: %s", siteDuration, tostring(sites)))
		return
	end
	print(string.format("[SphereShatter] GenerateFragmentSites completed in %.3f s (%d site groups)", siteDuration, #sites))

	local fragmentStart = os.clock()
	local ok, fragments = pcall(function()
		return GeometryService:FragmentAsync(part, sites)
	end)
	local fragmentDuration = os.clock() - fragmentStart
	if not ok then
		warn(string.format("[SphereShatter] FragmentAsync failed after %.3f s (%.3f s since hit): %s", fragmentDuration, os.clock() - hitTime, tostring(fragments)))
		return
	end
	print(string.format("[SphereShatter] FragmentAsync completed in %.3f s; total since hit %.3f s (%d fragments)", fragmentDuration, os.clock() - hitTime, #fragments))

	for _, result in fragments do
		local fragment = result.Instance
		fragment.Material = originalMaterial
		local startCFrame = fragment.CFrame
		local startPosition = startCFrame.Position
		local fragmentSite = sites[result.Index]
		local directionPoint = if typeof(fragmentSite) == "Vector3" then fragmentSite else startPosition
		local fromHit = directionPoint - hit.Position
		local planarOffset = fromHit - defaultNormal * fromHit:Dot(defaultNormal)
		local distanceWeight = math.clamp(planarOffset.Magnitude / tuning("FragmentRadius"), 0, 1)
		local directionOffset = if planarOffset.Magnitude > 0.001
			then planarOffset.Unit * tuning("DirectionInfluence") * distanceWeight
			else Vector3.zero
		local candidateDirection = impulseNormal + directionOffset
		local normalComponent = candidateDirection:Dot(impulseNormal)
		if normalComponent < 0 then
			candidateDirection -= impulseNormal * normalComponent
		end
		if candidateDirection.Magnitude < 0.001 then
			candidateDirection = impulseNormal
		end
		local pieceDirection = candidateDirection.Unit
		if result.Index == 1 then
			fragment.Anchored = true
			fragment.CanQuery = true
			fragment:SetAttribute("ShatterTarget", true)
			fragment:SetAttribute("ShatterCenter", sphereCenter)
		else
			fragment.Anchored = false
			fragment.CanCollide = false
			fragment.CanTouch = false
			fragment.CanQuery = false
		end
		fragment.Parent = part.Parent
		if result.Index ~= 1 then
			local timeScale = math.clamp(tuning("DebugTimeScale"), 0.05, 3)
			local launchVelocity = pieceDirection * tuning("FragmentImpulse")
			fragment.Anchored = true
			local elapsed = 0
			task.spawn(function()
				while fragment.Parent do
					local deltaTime = RunService.Heartbeat:Wait()
					elapsed += deltaTime * timeScale
					local position = startPosition
						+ launchVelocity * elapsed
						+ Vector3.new(0, -Workspace.Gravity, 0) * (0.5 * elapsed * elapsed)
					fragment.CFrame = CFrame.new(position) * startCFrame.Rotation
				end
			end)
			Debris:AddItem(fragment, 5 / timeScale)
		end
	end
	part:Destroy()
end

local mouseHeld = false
local activeTouches: { [InputObject]: boolean } = {}
local actionLoopRunning = false

local function isActionHeld(): boolean
	if mouseHeld then
		return true
	end
	return next(activeTouches) ~= nil
end

local function startActionLoop()
	if actionLoopRunning then
		return
	end
	actionLoopRunning = true
	task.spawn(function()
		while isActionHeld() do
			shatterAtCrosshair()
			task.wait(math.max(tuning("ActionCooldown"), 0))
		end
		actionLoopRunning = false
	end)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		mouseHeld = true
		startActionLoop()
	elseif input.UserInputType == Enum.UserInputType.Touch then
		activeTouches[input] = true
		startActionLoop()
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		mouseHeld = false
	elseif input.UserInputType == Enum.UserInputType.Touch then
		activeTouches[input] = nil
	end
end)
