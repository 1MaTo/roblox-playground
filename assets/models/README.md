# Model assets

Create one folder per model. For example, keep `tree/tree.blend` and
`tree/tree.fbx` together, with external textures in `tree/textures/`.
Use relative paths for linked textures so other checkouts can open the model.

Install Git LFS and run `git lfs install` before working with models.
Git LFS tracks Blender sources and FBX exports. Textures use regular Git.
Commit the source and its updated export together.

Import the FBX into Roblox Studio using **File → Import** and check scale,
orientation, materials and collisions there. This folder is outside Rojo's
sync paths, so updating an export requires reimporting it in Studio.
