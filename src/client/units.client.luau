--!strict
local replicatedStorage = game:GetService("ReplicatedStorage")
local runService = game:GetService("RunService")
local replicator = require(replicatedStorage.Shared.ecs.replication)
local renderUnits = require(script.Parent.ecs.systems.rendering)
local remote = replicatedStorage.UnitReplication
local client = replicator.client
client:init()
remote.OnClientEvent:Connect(function(isSnapshot: boolean, packet: buffer, variants: { { unknown } }?): ()
	if isSnapshot then
		client:apply_full(packet, variants)
	else
		client:apply_updates(packet, variants)
	end
end)
remote:FireServer()
runService.PreRender:Connect(renderUnits)
