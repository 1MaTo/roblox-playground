--!strict
local runService = game:GetService("RunService")
local systems = script.ecs.systems
local pathfinding = require(systems.pathfinding)
local movement = require(systems.movement)
local replication = require(systems.replication)
local startCrowdDemo = require(script.gameplay["crowd-demo"])
local startTerrainDemo = require(script.gameplay["terrain-demo"])
local startPursuitDemo = require(script.gameplay["pursuit-demo"])
local pursuit = require(systems.pursuit)
local steering = require(systems.steering)
local crowd = require(systems.crowd)
local startDummyControls = require(script.gameplay["dummy-controls"])

local updateInterval = 1 / 20
local elapsed = 0

replication.startServer()
-- Leave the pursuit spawn rings clear of the patrol courses.
local pad = workspace:WaitForChild("SpawnLocation") :: SpawnLocation
local courseCenter = pad.Position + pad.CFrame.LookVector * 60
local updateCrowdDemo = startCrowdDemo(courseCenter)
local updateTerrainDemo = startTerrainDemo(courseCenter)
startPursuitDemo()
local processMoves = startDummyControls()

runService.Heartbeat:Connect(function(deltaTime: number): ()
	elapsed += deltaTime
	if elapsed < updateInterval then
		return
	end
	local step = math.min(elapsed, 0.1)
	updateCrowdDemo(step)
	updateTerrainDemo(step)
	processMoves()
	pursuit(step)
	pathfinding()
	steering(step)
	local agents = crowd(step)
	movement(step, agents)
	elapsed = 0
	replication.sendUpdates()
end)
