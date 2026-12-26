# Playground

Run `rokit install` and `wally install` before `rojo serve` on a fresh checkout.
Connect the existing Studio place and press Play. The imported mesh lives at
`ReplicatedStorage.Assets.Mobs.dummy`. Check its MeshId if starting with a new place.

## Units

`src/server/gameplay/spawn-dummy.luau` issues one spawn command. The server owns the Jecs
world and sends Replecs snapshots and changes. Each client renders the unit under
`Workspace.Mobs` during Play. No server-side physics body is created.

The shared ECS modules in `src/shared/ecs/` create the world, register typed
components and handle replication. The server and client use the same component
names (`position`, `rotation`, `health`).

Example server commands from a gameplay module

```luau
local units = require(script.Parent.Parent.units)
local unit = units.spawn(Vector3.new(0, 0, -12), math.rad(180), 100)
units.moveTo(unit, Vector3.new(8, 0, -12))
units.setHealth(unit, 65)
```

Positions refer to the bottom pivot. Rotation is yaw in radians. Health is
clamped to 0–100. Movement follows walkable paths at 5 studs per second.
`moveTo` sets the server-only `destination` and immediately returns whether the
order was accepted. A successful return does not guarantee a reachable path.
Call `units.despawn(unit)` to remove a unit.

The server runs pathfinding, movement and replication in order at a target of
20 Hz. A cached query finds destinations without a pending `pathfinding` request
or active `route`. Roblox computes paths asynchronously. A second query advances
units along their waypoints using each unit's `movementSpeed`. Replacing the
destination supersedes the old order. Removing it cancels movement. A blocked
route gets one retry. Arrival or path failure clears the destination.

## Dummy test controls

Aim with the white dot at the center of the screen. Left click a dummy to
deal 10 damage and select it. Right click a walkable surface to move the last
dummy you hit. With one dummy, you can move it before hitting it. Hold or drag
the right button to rotate the camera without issuing an order.

The server accepts commands for units with position, rotation, health and
movement speed. Selection is per player, but the dummy and its health are shared.
The green Vide label
reads the initial client ECS health and follows subsequent Jecs change events.
Zero HP leaves the test dummy in the world.
