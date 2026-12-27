# Playground

Run `rokit install` and `wally install` before `rojo serve` on a fresh checkout.
Connect the existing Studio place and press Play. The imported mesh lives at
`ReplicatedStorage.Assets.Mobs.dummy`. Check its MeshId if starting with a new place.

## Pursuit demo

Press Play to start `src/server/gameplay/pursuit-demo.luau`. One group follows
the first player and reacquires their character on respawn. If that player
leaves, the demo starts a new group for another connected player.

| Template | Count | Positioning | Attack range (studs) |
| --- | ---: | --- | --- |
| dummy (red) | 10 | Approach a 6-stud slot, then hold within reach | 0 to 7 |
| rangedDummy (green) | 10 | Maintain distance | 8 to 24 |

On the server, `pursuit` identifies the target, `attackRange` sets reach,
and `positioning` controls movement independently of the mesh. The pursuit
system checks goals about ten times per second. Manual orders take precedence
until they complete.

Melee units stop and face the player wherever they have a clear torso-level
line to the target, at most 7 studs of 3D distance between feet and at most
2.5 studs of vertical separation. Approach slots are scored by travel distance, nearby bodies and positions
claimed earlier in the same pursuit update. A failed approach can switch
sectors. Slot radius stays within melee reach even for a large group. Ordinary movers steer around holding melee units. Physical contact can
still nudge a holder aside to prevent queues from locking up. The planner skips slots below a ledge and falls back to the target floor.

Ranged units check horizontal distance and line of sight. With a clear shot,
they hold until the player moves beyond
24 studs or closer than 8. They chase until about 20 studs or back up until
about 11. The different thresholds prevent repeated movement near the
boundaries. Neither group attacks.

A ranged unit checks from 3.4 studs above its feet to the character root.
Collidable terrain and walls block shots. Players and client-only mob meshes
do not. If blocked, the unit samples up to three grounded points per pursuit
update, trying both sides at different distances. Visible points are ranked by distance, clearance and congestion before
only the selected destination goes to pathfinding. The unit tries other points after a failed route,
a stall or a blocked destination. This bounded search can miss small openings.

The replicated `mobTemplate` chooses a mesh independently of range. Both
templates use the same mesh asset. If Studio leaves the green MeshId empty
during sync, the client copies the red template's mesh onto the green clone.

## Crowd and terrain demos

Both run alongside pursuit, centered 60 studs ahead of spawn to keep the
initial pursuit rings clear. All three demos together spawn 35 dummies.

`src/server/gameplay/crowd-demo.luau` spawns eight identical dummies ahead of spawn.
Two groups of four swap sides, gather in eight assigned slots around a fixed
point, then spread out and repeat. Each leg waits for everyone to settle for
1.4 seconds or advances after seven simulation seconds. A manual move removes that dummy from automatic patrols for the rest of Play.

`src/server/gameplay/terrain-demo.luau` adds four courses during Play. Facing
the center group from spawn, left to right, these are a blue 30-stud ramp and 10-stud-high deck,
a green half-stud step, an orange six-stud obstacle and a 3.3-stud passage
for three dummies. They start abreast, yield as their paths converge, cross
in single file and fan out on the far side. The patrols reverse after arrival.
The shared traversal checks allow a one-stud step up or down. Character
models are excluded from ground and wall casts.

## Units

The server owns the Jecs world and sends Replecs snapshots and changes. Each client renders the units under
`Workspace.Mobs` during Play. No server-side physics body is created.

The shared ECS modules in `src/shared/ecs/` create the world, register typed
components and handle replication. The server and client use the same component
names (`position`, `rotation`, `health`, `mobTemplate`).

Example server commands from a gameplay module

```luau
local units = require(script.Parent.Parent.units)
local unit = units.spawn(Vector3.new(0, 0, -12), math.rad(180), 100)
units.moveTo(unit, Vector3.new(8, 0, -12))
units.setHealth(unit, 65)
units.setPushPriority(unit, 4) -- During a charge
units.setPushPriority(unit, 1) -- Restore normal priority when it ends
```

Positions refer to the bottom pivot. Rotation is yaw in radians. Health is
clamped to 0–100. Default movement speed is 20 studs per second.
Units change direction immediately and spend unused travel on the next leg
at a corner. Avoidance, yielding and terrain can still limit progress.
Clients smooth position and cover 95% of a turn in about 90 ms. Short routes onto
upright wedges can approach the low edge to avoid the vertical side.
`moveTo` sets the server-only `destination` and immediately returns whether the
order was accepted. A successful return does not guarantee a reachable path.
Call `units.despawn(unit)` to remove a unit.

The server runs pathfinding, movement and replication in order at a target of
20 Hz. Each tick takes the latest move request per player. Clear paths on the
same flat block use a direct route. Short flat routes around a rectangular
obstacle first try clearance-checked corners. For more complex routes, the unit follows
its active route while Roblox computes a replacement. Stale results are discarded.
Steering converts waypoints into desired velocities. The crowd system predicts
close passes on the XZ plane, steers sideways and resolves remaining overlaps
before movement checks walls and ground. Push priority is a positive weight.
At 4 versus 1 the higher priority unit takes 20% of a pair correction. Idle
units still participate. Only position, rotation, health and template selection replicate.

Tune `src/server/ecs/crowd-config.luau` to change the grid and prediction.
The grid is rebuilt from a cached Jecs query each tick. The search distance
covers two units' radii and travel during the lookahead plus a preferred gap.
At the default speed it is 21.4 studs, so the grid scans a 5 by 5 block
of 13-stud cells. Smaller cells or faster units expand the search
automatically. Keep cell size positive and contact margin below preferred gap.
The radius models the torso. Decorative hands may touch.

`ring-slot.luau` computes one fixed point per zero-based index, expanding the
ring for minimum spacing. The caller owns assignment and terrain selection.
The demo assumes a flat open area. It does not implement attacks.

## Crowd recovery

Each mover tracks its closest distance to the active waypoint, including
time spent yielding. Progress of half a stud at normal speed or advancing
to another waypoint resets the wait. After 0.5 seconds a temporary weight
ramps up to three times the configured push priority. After one second the
unit tests both sides for a walkable bypass. At two seconds the route is
discarded and automatic pursuers reconsider their approach. Manual orders
retain their original goal. Stalled movers do not override a queued leader
in a single-file passage.

The planner uses the previous movement tick's grid plus short-lived goal
reservations. It compares lanes at the low edge of a ramp. The movement
solver predicts conflicts across the whole lookahead, but only nearby
pairs enter repeated contact resolution.

## Dummy test controls

Aim with the white dot at the center of the screen. Left click a dummy to
deal 10 damage and select it. Click the mouse wheel while aiming at a walkable
surface to move the last dummy you hit. With one dummy, you can move it before
hitting it. Right click is reserved for camera controls.

The server accepts commands for units with position, rotation, health and
movement speed. Selection is per player, but the dummy and its health are shared.
The green Vide label
reads the initial client ECS health and follows subsequent Jecs change events.
Zero HP leaves the test dummy in the world.
