--!strict
local runService = game:GetService("RunService")
local systems = script.ecs.systems
local pathfinding = require(systems.pathfinding)
local movement = require(systems.movement)
local replication = require(systems.replication)
local spawnDummy = require(script.gameplay["spawn-dummy"])
local startDummyControls = require(script.gameplay["dummy-controls"])

local updateInterval = 1 / 20
local elapsed = 0

replication.startServer()
spawnDummy()
local processMoves = startDummyControls()

runService.Heartbeat:Connect(function(deltaTime: number): ()
	elapsed += deltaTime
	if elapsed < updateInterval then
		return
	end
	processMoves()
	pathfinding()
	movement(math.min(elapsed, 0.1))
	elapsed = 0
	replication.sendUpdates()
end)
