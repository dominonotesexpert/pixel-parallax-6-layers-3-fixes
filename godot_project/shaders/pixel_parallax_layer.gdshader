shader_type canvas_item;
render_mode unshaded;

// Production 2D Pixel Parallax Layer Shader (with all 3 upgrades over basic demo code):
// 1. Integer Texel-Snapped Horizontal & Vertical Scroll (fixes slow sub-pixel shimmer!)
// 2. Screen-Space Sky-Row Atmospheric Lookup (SCREEN_UV.y instead of UV.y -> never breaks on vertical jump!)
// 3. Palette-Quantized Sunset Atmospheric Haze (preserves crisp 16-bit pixel color banding instead of muddy gray mix!)
uniform sampler2D layer_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D sky_row_lut : source_color, filter_nearest;

uniform vec2 native_res = vec2(480.0, 270.0);
uniform vec2 tex_size = vec2(960.0, 270.0);
uniform vec2 cam_pos_px = vec2(0.0, 0.0);
uniform float scroll_factor = 0.20;
uniform float vertical_factor = 0.15;
uniform float cam_zoom = 1.0;
uniform bool enable_zoom_parallax = true;
uniform bool snap_texel_scroll = true;

// Haze mode:
// 0 = OFF (flat cardboard mountains)
// 1 = Naive Gray Distance Fog (washes scene into dull gray)
// 2 = Buggy UV.y Linear Sky Blend (detaches on vertical jump + washes color steps)
// 3 = FIXED Screen-Space Palette-Safe Atmospheric Perspective!
uniform int haze_mode = 3;
uniform float haze_amount : hint_range(0.0, 1.0) = 0.55;
uniform float mist_amount : hint_range(0.0, 0.5) = 0.18;
uniform float art_top_y = 0.36;
uniform float art_bot_y = 0.96;

vec3 quantize_pixel_palette(vec3 c) {
    // Preserve authentic 16-bit discrete sunset color steps
    return floor(c * 24.0 + 0.5) / 24.0;
}

void fragment() {
    // 1. Exact native 480x270 virtual pixel coordinate
    vec2 view_px = floor(UV * native_res) + 0.5;
    vec2 center_px = native_res * 0.5;

    // 2. Depth-proportional Zoom Parallax (far mountains barely scale, foreground rushes outward!)
    float layer_scale = enable_zoom_parallax ? (1.0 + (cam_zoom - 1.0) * scroll_factor) : 1.0;
    vec2 zoomed_px = (view_px - center_px) / max(0.25, layer_scale) + center_px;

    // 3. Scroll offset — snapped to exact integer native pixels when Fix #2 is ON!
    float sx = cam_pos_px.x * scroll_factor;
    float sy = cam_pos_px.y * vertical_factor;
    if (snap_texel_scroll) {
        sx = floor(sx + 0.5);
        sy = floor(sy + 0.5);
    }

    vec2 sample_px = zoomed_px + vec2(sx, sy);
    vec2 sample_uv = vec2(fract(sample_px.x / tex_size.x), sample_px.y / tex_size.y);

    // Clamp vertically to transparent above top / solid rock below bottom
    vec4 col = vec4(0.0);
    if (sample_uv.y >= 0.0 && sample_uv.y <= 1.0) {
        col = texture(layer_tex, sample_uv);
    } else if (sample_uv.y > 1.0) {
        col = texture(layer_tex, vec2(sample_uv.x, 0.995));
    }

    if (col.a < 0.5) {
        discard;
    }

    vec3 rgb = col.rgb;

    if (haze_mode == 1) {
        // Naive flat gray fog (looks washed out and lifeless!)
        float k = clamp(haze_amount + mist_amount * 0.5, 0.0, 0.92);
        rgb = mix(rgb, vec3(0.64, 0.66, 0.70), k);
    } else if (haze_mode == 2) {
        // Buggy UV.y linear sky blend: uses layer-local sample_uv.y (shifts wrongly on jump!) + unquantized linear mix
        vec3 sky_c = texture(sky_row_lut, vec2(0.5, clamp(sample_uv.y, 0.0, 1.0))).rgb;
        float y_frac = clamp((sample_uv.y - art_top_y) / max(0.05, art_bot_y - art_top_y), 0.0, 1.0);
        float k = clamp(haze_amount + mist_amount * y_frac, 0.0, 0.92);
        rgb = mix(rgb, sky_c, k);
    } else if (haze_mode == 3) {
        // FIXED: Screen-Space Sky Row Lookup (UV.y of the VIEWPORT = exact sky directly behind this pixel!)
        float screen_y = clamp((floor(UV.y * native_res.y) + 0.5) / native_res.y, 0.0, 1.0);
        vec3 sky_c = texture(sky_row_lut, vec2(0.5, screen_y)).rgb;
        // Valley mist builds toward the bottom of each mountain range (using layer-local height)
        float y_frac = clamp((sample_uv.y - art_top_y) / max(0.05, art_bot_y - art_top_y), 0.0, 1.0);
        // Step the haze factor cleanly so pixel shading tiers stay crisp!
        float raw_k = clamp(haze_amount + mist_amount * y_frac, 0.0, 0.88);
        float k = floor(raw_k * 12.0 + 0.5) / 12.0;
        // Preserve warm sunset contrast while blending shadows toward sky hue
        vec3 blended = mix(rgb, sky_c, k);
        rgb = quantize_pixel_palette(blended);
    }

    COLOR = vec4(rgb, 1.0);
}
