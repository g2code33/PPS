shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float tile_size = 0.6;
uniform vec3 tile_base : source_color = vec3(0.63, 0.61, 0.57);
uniform vec3 grout_color : source_color = vec3(0.46, 0.45, 0.42);

varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 cell = fract(world_xz / tile_size);
	float edge = min(min(cell.x, 1.0 - cell.x), min(cell.y, 1.0 - cell.y));
	float grout = 1.0 - smoothstep(0.008, 0.026, edge);
	float checker = mod(floor(world_xz.x / tile_size) + floor(world_xz.y / tile_size), 2.0);
	vec3 tile_color = mix(tile_base, tile_base * 1.025, checker);
	ALBEDO = mix(tile_color, grout_color, grout * 0.55);
	ROUGHNESS = 0.76;
	SPECULAR = 0.3;
}
