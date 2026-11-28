# Asset and dependency licences

- **Game assets:** none imported. Meshes are primitives; textures are generated at runtime from noise; there is no audio yet. The app icon (`icon.svg`) is original.
- **Godot Engine 4.4.1** - MIT licence. https://godotengine.org/license
- **Godot OpenXR Vendors plugin 4.0.0-stable** (GodotVR/godot_openxr_vendors) - MIT licence, with vendor SDK licences in its `meta/`, `khronos/` folders. It is installed at build time and not committed to this repository.
- **Meta OpenXR / Khronos OpenXR loader** are bundled by the plugin under their own licences (see the plugin's LICENSE files).
