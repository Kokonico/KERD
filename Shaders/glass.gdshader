shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley, specular_schlick_ggx, fog_disabled;

group_uniforms glass;
uniform vec4 transmission_tint : source_color = vec4(0.89, 0.95, 0.96, 1.0);
uniform vec4 residue_tint : source_color = vec4(0.56, 0.60, 0.59, 1.0);
uniform float transmission : hint_range(0.0, 1.0, 0.01) = 0.66;
uniform float ior : hint_range(1.0, 1.8, 0.01) = 1.5;
uniform float absorption : hint_range(0.0, 1.0, 0.01) = 0.16;
uniform float optical_thickness : hint_range(0.1, 4.0, 0.01) = 1.0;
uniform float roughness : hint_range(0.025, 0.8, 0.005) = 0.11;
uniform float background_blur : hint_range(0.0, 4.0, 0.05) = 0.85;
uniform float refraction_pixels : hint_range(0.0, 32.0, 0.1) = 7.0;

group_uniforms surface;
uniform bool use_wear_map = false;
uniform sampler2D wear_map : repeat_disable, filter_linear_mipmap_anisotropic;
uniform bool box_face_uv = false;
uniform float wear : hint_range(0.0, 2.0, 0.01) = 1.0;
uniform float normal_strength : hint_range(0.0, 2.0, 0.01) = 0.85;
uniform float wear_roughness : hint_range(0.0, 1.0, 0.01) = 0.65;
uniform float residue_strength : hint_range(0.0, 2.0, 0.01) = 1.15;
uniform vec2 wear_scale = vec2(1.0);
uniform vec2 wear_offset = vec2(0.0);

group_uniforms;
uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;

void fragment() {
    // rg: signed slope, b: abrasion, a: residue
    vec4 surface = vec4(vec2(128.0 / 255.0), 0.0, 0.08);
    if (use_wear_map) {
        // BoxMesh packs six faces into a 3-by-2 UV atlas.
        vec2 atlas_uv = box_face_uv ? UV * vec2(3.0, 2.0) : UV;
        vec2 face_uv = box_face_uv ? fract(atlas_uv) : atlas_uv;
        vec2 wear_uv = face_uv * wear_scale + wear_offset;
        // Use the continuous UVs for mip selection at the face edges.
        surface = textureGrad(wear_map, wear_uv, dFdx(atlas_uv) * wear_scale, dFdy(atlas_uv) * wear_scale);
    }
    vec2 slope = (surface.rg * 255.0 - 128.0) / 127.0;
    slope *= normal_strength * wear;
    float abrasion = clamp(surface.b * wear, 0.0, 1.0);
    float residue = clamp((surface.a - 0.08) / 0.92 * wear * residue_strength, 0.0, 1.0);
    float haze = clamp(abrasion * 0.60 + residue * 0.85, 0.0, 0.85);

    vec3 v = normalize(VIEW);
    vec3 base = normalize(NORMAL);
    if (dot(base, v) < 0.0) {
        base = -base;
    }
    vec3 t = TANGENT - base * dot(TANGENT, base);
    if (dot(t, t) < 0.000001) {
        t = cross(abs(base.y) < 0.99 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0), base);
    }
    t = normalize(t);
    vec3 b = BINORMAL - base * dot(BINORMAL, base) - t * dot(BINORMAL, t);
    if (dot(b, b) < 0.000001) {
        b = cross(base, t);
    }
    b = normalize(b);
    vec3 n = normalize(base + t * slope.x + b * slope.y);
    NORMAL = n;

    float f0 = (ior - 1.0) / (ior + 1.0);
    f0 *= f0;
    float grazing = 1.0 - clamp(dot(base, v), 0.0, 1.0);
    float g2 = grazing * grazing;
    float fresnel = f0 + (1.0 - f0) * g2 * g2 * grazing;
    vec3 inside = refract(-v, n, 1.0 / ior);
    float path = optical_thickness / max(-dot(base, inside), 0.30);

    // keep refraction shallow: a flat pane is not a lens
    vec2 size = max(VIEWPORT_SIZE, vec2(1.0));
    vec2 bend = (inside.xy + v.xy) * sign(vec2(PROJECTION_MATRIX[0][0], PROJECTION_MATRIX[1][1]));
    vec2 delta = bend * refraction_pixels / size;
    vec2 margin = min(SCREEN_UV, vec2(1.0) - SCREEN_UV) * size;
    delta *= smoothstep(0.0, max(refraction_pixels + 1.0, 1.0), min(margin.x, margin.y));
    vec2 half_pixel = 0.5 / size;
    vec2 uv = clamp(SCREEN_UV + delta, half_pixel, vec2(1.0) - half_pixel);

    // compare against the pane's plane, not the original fragment's depth
    float raw = textureLod(scene_depth, uv, 0.0).r;
    float ndc_z = OUTPUT_IS_SRGB ? raw * 2.0 - 1.0 : raw;
    vec4 hit = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, ndc_z, 1.0);
    vec3 hit_view = hit.xyz / max(hit.w, 0.000001);
    float signed_distance = dot(base, hit_view - VERTEX);
    float valid = 1.0 - smoothstep(-0.01, 0.015, signed_distance);
    uv = mix(SCREEN_UV, uv, valid);

    float blur = clamp(background_blur + 2.9 * haze, 0.0, 5.0);
    vec3 scene = textureLod(scene_color, uv, blur).rgb;
    vec3 tint = mix(vec3(1.0), transmission_tint.rgb, clamp(path * 0.7, 0.0, 1.0));
    float throughput = transmission * exp(-absorption * path) * (1.0 - fresnel);
    throughput *= 1.0 - 0.42 * haze;

    ALBEDO = residue_tint.rgb * (0.045 + 0.28 * haze);
    METALLIC = 0.0;
    SPECULAR = clamp(sqrt(f0 / 0.16), 0.0, 1.0);
    ROUGHNESS = clamp(roughness + abrasion * wear_roughness + residue * 0.22, 0.025, 0.85);
    EMISSION = scene * tint * throughput;
    ALPHA = 1.0;
}
