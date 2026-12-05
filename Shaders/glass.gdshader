shader_type canvas_item;
render_mode unshaded;

const vec3 transmission_tint = vec3(0.985, 1.0, 0.99);
const float ior = 1.5;
const float roughness = 0.055;
const float absorption = 0.015;
const float wear = 0.58;
const float scratch_amount = 0.42;
const float smudge_amount = 0.28;
const float edge_wear = 0.32;
const float refraction_strength = 1.0;

float hash21(vec2 p) {
    p = fract(p * vec2(0.1031, 0.11369));
    p += dot(p, p.yx + 19.19);
    return fract((p.x + p.y) * p.x);
}

float noise2(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
               mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0)), f.x), f.y);
}

float fbm4(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    v += a * noise2(p); p = p * 2.02 + vec2(13.2, 7.1); a *= 0.5;
    v += a * noise2(p); p = p * 2.03 + vec2(-5.4, 11.7); a *= 0.5;
    v += a * noise2(p); p = p * 2.01 + vec2(17.8, -9.3); a *= 0.5;
    v += a * noise2(p);
    return v / 0.9375;
}

float band(float x, float half_width, float blur) {
    return 1.0 - smoothstep(half_width, half_width + blur, abs(x));
}

float scratches(vec2 p, float aa, float scale, float density) {
    vec2 grid = p * scale;
    vec2 cell = floor(grid);
    vec2 f = fract(grid) - 0.5;
    float h = hash21(cell + 3.7);
    float j = hash21(cell + 17.2);
    vec2 d = normalize(vec2(0.23 + 0.7 * j, 0.45 + h));
    f -= (vec2(j, h) - 0.5) * 0.22;
    float along = dot(f, d);
    float across = dot(f, vec2(-d.y, d.x));
    float len = 0.09 + 0.18 * j;
    float end_fade = 1.0 - smoothstep(len * 0.55, len, abs(along));
    float footprint = max(aa * scale, 0.002);
    float width = 0.005 + 0.008 * h;
    float line = band(across, width, footprint) * min(1.0, width / footprint);
    return line * end_fade * step(1.0 - density, h);
}

vec3 backdrop(vec2 p, float aa) {
    vec3 c = mix(vec3(0.030, 0.039, 0.047), vec3(0.27, 0.30, 0.32),
                 smoothstep(-0.40, 0.46, p.y));

    float wall_breakup = fbm4(p * vec2(1.2, 2.0) + vec2(0.0, 3.1));
    c *= 0.96 + 0.06 * wall_breakup;

    float window = band(p.x + 0.22, 0.075, 0.003 + aa);
    float pane = band(p.x + 0.22, 0.004, aa);
    float crossbar = band(p.y - 0.18, 0.005, aa);
    c += vec3(0.68, 0.70, 0.65) * window * (1.0 - 0.85 * max(pane, crossbar));

    c *= 1.0 - 0.23 * band(p.x - 0.29, 0.012, aa);

    float floor_mix = 1.0 - smoothstep(-0.29, -0.26, p.y);
    vec3 floor_col = vec3(0.075, 0.085, 0.092) * (1.0 + 0.42 * smoothstep(-0.65, -0.27, p.y));
    float floor_grain = fbm4(vec2(p.x * 10.0, p.y * 30.0));
    floor_col *= 0.97 + 0.06 * floor_grain;
    c = mix(c, floor_col, floor_mix);

    return c * (1.0 - 0.13 * clamp(dot(p, p), 0.0, 1.0));
}

float softbox(vec3 r, vec3 direction, vec3 right, vec2 extent, float blur) {
    vec3 up = cross(direction, right);
    float z = dot(r, direction);
    vec2 st = vec2(dot(r, right), dot(r, up));
    vec2 edge = abs(st) - extent * max(z, 0.0);
    return (1.0 - smoothstep(-blur, blur, max(edge.x, edge.y))) * smoothstep(0.0, 0.12, z);
}

vec3 studio(vec3 r, float surface_roughness) {
    float b = 0.015 + 0.50 * surface_roughness;
    float key = softbox(r, vec3(-0.58, 0.06, 0.81), vec3(0.81, 0.0, 0.58), vec2(0.19, 0.63), b);
    float fill = softbox(r, vec3(0.79, -0.02, 0.61), vec3(0.61, 0.0, -0.79), vec2(0.08, 0.47), b);
    float top = softbox(r, vec3(0.02, 0.84, 0.54), vec3(1.0, 0.0, 0.0), vec2(0.60, 0.12), b);
    vec3 env = mix(vec3(0.018, 0.024, 0.031), vec3(0.27, 0.31, 0.35), smoothstep(-0.75, 0.8, r.y));
    return env + key * vec3(6.0, 5.8, 5.4) + fill * vec3(2.1, 2.4, 2.7) + top * vec3(3.8, 4.0, 4.1);
}

float surface_height(vec2 st, float rr, float aa) {
    vec2 rot = vec2(st.x * 0.82 - st.y * 0.57, st.x * 0.57 + st.y * 0.82);

    float broad = fbm4(st * 3.0 + vec2(1.2, -0.8));
    float broad2 = fbm4(rot * 5.2 + vec2(-2.1, 4.7));
    float waviness = (broad - 0.5) * 0.018 + (broad2 - 0.5) * 0.010;

    float s1 = scratches(rot, aa, 7.5, 0.46);
    float s2 = scratches(vec2(-st.y, st.x) + 0.13, aa, 15.0, 0.24);
    float scratch_field = wear * scratch_amount * (s1 + 0.45 * s2);

    float fingerprints = fbm4(st * vec2(8.0, 12.0) + vec2(4.2, 9.7));
    float polish = fbm4(rot * vec2(12.0, 7.0) + vec2(-7.1, 5.4));
    float smudge = wear * smudge_amount * smoothstep(0.55, 0.82, fingerprints) * (0.5 + 0.5 * polish);

    float rim = wear * edge_wear * smoothstep(0.80, 0.99, rr) * smoothstep(0.32, 0.78, fbm4(st * 18.0 + vec2(2.0, 1.0)));

    float groove_depth = -0.015 * scratch_field;
    float rub = 0.008 * smudge + 0.010 * rim;

    return waviness + groove_depth + rub;
}

void fragment() {
    vec2 res = max(vec2(1.0) / SCREEN_PIXEL_SIZE, vec2(1.0));
    float px = 1.0 / min(res.x, res.y);
    vec2 p = (vec2(FRAGCOORD.x, res.y - FRAGCOORD.y) - 0.5 * res) * px;

    const float radius = 0.326;
    const vec2 center = vec2(0.0, 0.057);
    vec2 q = (p - center) / radius;
    float rr = dot(q, q);
    float aa = px / radius;

    vec3 col = backdrop(p, px);

    vec2 shadow_uv = (p - vec2(0.025, -0.276)) * vec2(4.1, 29.0);
    float shadow = exp(-dot(shadow_uv, shadow_uv));
    vec2 contact_uv = (p - vec2(0.0, -0.273)) * vec2(12.0, 78.0);
    col *= 1.0 - 0.27 * shadow - 0.31 * exp(-dot(contact_uv, contact_uv));

    if (rr < 1.0) {
        vec3 base_n = vec3(q, sqrt(max(1.0 - rr, 0.0)));
        float nv0 = max(base_n.z, 1e-4);
        vec2 st = base_n.xy / (1.0 + nv0);

        float eps = max(aa * 1.5, 0.0015);
        float h0 = surface_height(st, rr, aa);
        float hx = surface_height(st + vec2(eps, 0.0), rr, aa) - h0;
        float hy = surface_height(st + vec2(0.0, eps), rr, aa) - h0;

        vec3 t = normalize(vec3(1.0, 0.0, -base_n.x / nv0));
        vec3 b = normalize(cross(base_n, t));
        vec3 n = normalize(base_n - 1.8 * hx / eps * t - 1.8 * hy / eps * b);
        vec3 v = vec3(0.0, 0.0, 1.0);

        float nv = clamp(dot(n, v), 0.0, 1.0);
        float f0 = (ior - 1.0) / (ior + 1.0);
        f0 *= f0;
        float x = 1.0 - nv;
        float x2 = x * x;
        float fresnel = f0 + (1.0 - f0) * x2 * x2 * x;

        vec2 rot = vec2(st.x * 0.82 - st.y * 0.57, st.x * 0.57 + st.y * 0.82);
        float s1 = scratches(rot, aa, 7.5, 0.46);
        float s2 = scratches(vec2(-st.y, st.x) + 0.13, aa, 15.0, 0.24);
        float marks = wear * scratch_amount * (s1 + 0.45 * s2);

        float finger = fbm4(st * vec2(8.0, 12.0) + vec2(4.2, 9.7));
        float polish = fbm4(rot * vec2(12.0, 7.0) + vec2(-7.1, 5.4));
        float smudge = wear * smudge_amount * smoothstep(0.55, 0.82, finger) * (0.5 + 0.5 * polish);
        float rim = wear * edge_wear * smoothstep(0.80, 0.99, rr) * smoothstep(0.32, 0.78, fbm4(st * 18.0 + vec2(2.0, 1.0)));

        float micro_haze = clamp(smudge + rim * 0.42 + marks * 0.12, 0.0, 0.55);
        float local_roughness = clamp(roughness + 0.18 * micro_haze + 0.10 * marks + 0.02 * abs(h0), 0.018, 0.28);

        vec3 inside = refract(-v, n, 1.0 / ior);
        float distance_inside = max(-2.0 * dot(n, inside), 0.0);
        vec3 exit_pos = n + distance_inside * inside;
        vec3 outside = refract(inside, -normalize(exit_pos), ior);
        float travel = (-2.2 - exit_pos.z) / min(outside.z, -0.15);
        vec2 bent = center + radius * (exit_pos.xy + outside.xy * travel);
        bent = clamp(bent, vec2(-1.5, -0.85), vec2(1.5, 0.85));
        vec2 sample_p = mix(p, bent, refraction_strength);

        vec3 transmitted = backdrop(sample_p, px * (1.0 + 5.0 * micro_haze));
        transmitted = mix(transmitted, vec3(0.30, 0.32, 0.33), micro_haze * 0.18);

        vec3 tint = mix(vec3(1.0), transmission_tint, clamp(distance_inside * 0.7, 0.0, 1.0));
        float transmission = (1.0 - fresnel) * (1.0 - f0) * exp(-absorption * distance_inside);

        vec3 reflected = studio(reflect(-v, n), local_roughness);
        vec3 glass = transmitted * tint * transmission + reflected * fresnel;

        float grazing = 0.25 + 0.75 * x2;
        float scatter = marks * (0.08 + 0.20 * grazing) + rim * 0.06 + smudge * 0.03;
        glass += vec3(0.74, 0.79, 0.81) * scatter;

        float cover = 1.0 - smoothstep(1.0 - 2.0 * aa, 1.0, sqrt(rr));
        col = mix(col, glass, cover);
    }

    col = max(col, vec3(0.0));
    col = col / (1.0 + 0.65 * col);
    COLOR = vec4(pow(clamp(col, 0.0, 1.0), vec3(0.454545)), 1.0);
}
