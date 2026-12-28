shader_type spatial;
render_mode skip_vertex_transform, specular_disabled, cull_disabled;
// PS1-вертексный шейдер: снэппинг вершин к целочисленной сетке + nearest-текстуры.

uniform sampler2D tex : source_color, filter_nearest_mipmap;
uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// (160, 120) = шаг снэппинга 1 пиксель при внутреннем разрешении 320x240.
uniform vec2 snap_resolution = vec2(160.0, 120.0);
uniform float uv_scale = 1.0;
// Эмиссия для окон/знаков (PS1-игры почти не имели динамических источников света).
uniform float emission = 0.0;

void vertex() {
	// Ручной transform (skip_vertex_transform): вершину в view-space.
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	NORMAL = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	UV *= uv_scale;

	// Снэппинг в clip-space: эффект «дрожащей» геометрии PS1.
	vec4 clip = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	clip.xyz /= clip.w;
	vec2 grid = snap_resolution;
	clip.xy = floor(clip.xy * grid + 0.5) / grid;
	clip.xyz *= clip.w;
	VERTEX = (inverse(PROJECTION_MATRIX) * clip).xyz;
}

void fragment() {
	vec4 tex_color = texture(tex, UV);
	ALBEDO = albedo_color.rgb * tex_color.rgb * COLOR.rgb;
	EMISSION = albedo_color.rgb * tex_color.rgb * emission * COLOR.a;
}
