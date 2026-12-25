# A slim web export template for a 2D Godot game: 3D, XR and everything only they use is off.
# Networking, media formats and the advanced text server stay on; switching those off saves more, but check your game first.
# Written for 4.7.2. On 4.8 do not add module_tilemap_enabled = "no": tile maps are a module of their own there.
# Build with it: see "Build the slim web engine" in GUIDE.md.
production = "yes"
optimize = "size"

disable_3d = "yes"
disable_physics_3d = "yes"
disable_navigation_3d = "yes"
disable_xr = "yes"

# 3D, XR and their tools
module_jolt_physics_enabled = "no"
module_godot_physics_3d_enabled = "no"
module_navigation_3d_enabled = "no"
module_csg_enabled = "no"
module_gridmap_enabled = "no"
module_gltf_enabled = "no"
module_fbx_enabled = "no"
module_openxr_enabled = "no"
module_webxr_enabled = "no"
module_mobile_vr_enabled = "no"
module_lightmapper_rd_enabled = "no"
module_raycast_enabled = "no"
module_xatlas_unwrap_enabled = "no"
module_vhacd_enabled = "no"
module_meshoptimizer_enabled = "no"
module_mono_enabled = "no"
