# Code style

- Use lowercase script filenames, including module names and suffixes, such as
  `units.luau`, `spawn-dummy.server.luau` and `units.client.luau`.
- Use `lowerCamelCase` for local variables, constants, parameters, and functions.
  Start with a lowercase letter and capitalize subsequent words without
  underscores. Prefer descriptive names such as `nextWaypointPosition`. Preserve
  the spelling of external APIs and names exported by other modules.
- When a module exports a function, define a named local function and return
  it explicitly at the end of the file, for example `return renderUnits`.
- Use `lowerCamelCase` for every project ECS component, including its
  variable, exported key, and registered name string. For example, register
  `position` as `"position"`. Declare the value type explicitly instead of
  passing sample values for type inference.
- Type all project code. Use strict mode for Luau, annotate function parameters
  and return types, and define types for shared data structures. Use inferred
  local types when they are precise. Avoid `any` and type-check changes.

# ECS design

- When the user proposes gameplay or architecture changes, check established
  ECS approaches and the installed Jecs and Replecs examples. Explain relevant
  tradeoffs and flag a simpler fit when one exists.
- Express gameplay intent as components and process matching entities with
  systems. Use cached queries for repeated work. Avoid keeping a second map
  of the same gameplay state. Keep engine resources scoped to their lifetime.
- Keep server-only simulation components in `src/server/ecs/components.luau`.
  Register replicated components in `src/shared/ecs/components.luau` and
  explicitly select which values Replecs sends.

# Project verification

The user checks changes in Roblox Studio. Use the open `playground` place in
Studio for verification. Use `rojo serve` for live sync when needed.

Do not run `rojo build` or otherwise build a place or model from this repository.
If Studio is unavailable, report which checks remain unverified.

## Model workflow

- Use the installed Blender Python API in background mode. On this machine
  Blender is at `M:\game\steam\steamapps\common\Blender\blender.exe`.
- Keep reusable scripts in `tools/blender/` and matching lowercase Blender
  sources and FBX exports in `assets/models/<name>/` under Git LFS.
- Use Z up, front facing -Y, applied scale and a bottom-center origin for
  standing models. Keep dimensions consistent across revisions.
- Check geometry, normals, materials, pivot and triangle count. Reimport the
  FBX in a clean Blender scene to check the exported file.
