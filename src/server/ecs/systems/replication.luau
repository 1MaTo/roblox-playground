--!strict
local replicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(replicatedStorage.Packages.jecs)
local replecs = require(replicatedStorage.Packages.replecs)
local ecs = replicatedStorage.Shared.ecs
local world = require(ecs.world)
local components = require(ecs.components)
local replicator = require(ecs.replication)
local remote = replicatedStorage.UnitReplication
local replication = {}

function replication.startServer(): ()
	local server = replicator.server
	server:init()
	-- Clients only signal readiness. Snapshots and deltas share one ordered channel.
	remote.OnServerEvent:Connect(function(player: Player): ()
		if server:is_player_ready(player) then
			return
		end
		server:mark_player_ready(player)
		remote:FireClient(player, true, server:get_full(player))
	end)
end

function replication.trackUnit(entity: world.Entity): ()
	world:add(entity, replecs.networked)
	world:add(entity, jecs.pair(replecs.reliable, components.mobTemplate))
	world:add(entity, jecs.pair(replecs.reliable, components.position))
	world:add(entity, jecs.pair(replecs.reliable, components.rotation))
	world:add(entity, jecs.pair(replecs.reliable, components.health))
end

function replication.sendUpdates(): ()
	for player, packet, variants in replicator.server:collect_updates() do
		remote:FireClient(player, false, packet, variants)
	end
end

return replication
