--!strict
local units = require(script.Parent.units)
local world = require(game.ReplicatedStorage.Shared.ecs.world)
local components = require(game.ReplicatedStorage.Shared.ecs.components)
local server = require(script.Parent.ecs.components)
local player = game.Players:GetPlayers()[1] or game.Players.PlayerAdded:Wait()
repeat task.wait(.1) until require(game.ReplicatedStorage.Shared.ecs.replication).server:is_player_ready(player)
local entity = assert(world:query(components.position, components.health):iter()())
local function position(): Vector3
	return assert(world:get(entity, components.position))
end
local function test(): ()
	task.wait(1.5)
	local started=os.clock()
	local moved = 0
	local disconnect = world:changed(components.position, function(): ()
		moved+=1
	end)
	for index=1,35 do
		units.moveTo(entity, Vector3.new(32+index%3,0,-12))
		task.wait(.025)
	end
	local speed=position().X/(os.clock()-started)
	disconnect()
	workspace:SetAttribute("Moves",moved)
	workspace:SetAttribute("Seconds",os.clock()-started)
	workspace:SetAttribute("RapidSpeed",speed)
	world:set(entity,server.movementSpeed,4)
	local start=position()
	task.wait(.75)
	local distance=(position()-start).Magnitude
	workspace:SetAttribute("SlowDistance",distance)
	world:set(entity,server.movementSpeed,10)
	local wall=Instance.new("Part")
	wall.Anchored=true
	wall.Size=Vector3.new(2,12,10)
	wall.Position=Vector3.new(23,6,-12)
	wall.Parent=workspace
	task.wait(.3)
	units.moveTo(entity,Vector3.new(33,0,-12))
	local detour=false
	local deadline=os.clock()+6
	repeat
		task.wait(.05)
		local route=world:get(entity,server.route)
		if route and route.path then detour=true end
		local p=position()
		assert(math.abs(p.X-23)>1 or math.abs(p.Z+12)>5,"crossed wall")
	until not world:has(entity,server.destination) or os.clock()>deadline
	wall:Destroy()
	assert(detour,"No navigation path")
	assert((position()-Vector3.new(33,0,-12)).Magnitude<.25,tostring(position()))
end
local ok,reason=pcall(test)
workspace:SetAttribute("Result",if ok then "PASS" else tostring(reason))
