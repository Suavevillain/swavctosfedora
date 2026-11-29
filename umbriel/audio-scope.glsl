// 64-band additive standing-wave border oscilloscope for Umbriel.
// Adapted for Umbriel's documented audio spectrum API.
// Gruvbox Material teal: #7DAEA3

const vec4 EDGE_MASK = vec4(1.0, 0.1, 0.0, 0.0);
const float BASELINE_PX = 8.0;
const float AMPLITUDE_PX = 8.0;

vec4 border(vec2 uv) {
  float d = max(umbriel_border_distance(uv), 0.0);
  vec4 native = umbriel_sample(uv);

  // Inner window half-extents and center-relative fragment coords
  vec2 win_half = max(umbriel_border_hole.zw * umbriel_size * 0.5, vec2(1.0));
  vec2 p = (uv - (umbriel_border_hole.xy + umbriel_border_hole.zw * 0.5)) * umbriel_size;

  // Raised-cosine-like bell envelopes
  vec2 uv_norm = clamp(p / win_half, -1.0, 1.0);
  vec2 bell = 1.0 - uv_norm * uv_norm;
  bell *= bell;

  // Edge masks: bottom, top, left, right
  vec4 edge_step_masks = smoothstep(
    win_half.yyxx - 4.0,
    win_half.yyxx,
    vec4(p.y, -p.y, -p.x, p.x)
  );

  float edge_envelope = clamp(
    dot(EDGE_MASK, edge_step_masks * bell.xxyy),
    0.0,
    1.0
  );

  float trace_d = BASELINE_PX;
  float edge_slope = 0.0;
  float local_loudness = 0.0;
  float high_mod = 0.0;

  if (edge_envelope > 1e-3 && umbriel_audio_available() > 0.5) {
    bool is_horiz = (abs(p.y) - win_half.y) >= (abs(p.x) - win_half.x);
    float px_coord = is_horiz ? p.x : p.y;
    float t = umbriel_time;

    float wave_sum = 0.0;
    float slope_sum = 0.0;
    float energy_sum = 0.0;
    float high_sum = 0.0;
    float peak_band = 0.0;

    float k_i = 0.024;
    const float K_STEP = 1.0796488;
    const float INV_63 = 1.0 / 63.0;

    for (int i = 0; i < 64; i++) {
      float fi = float(i);
      float norm_i = fi * INV_63;
      float root_n = sqrt(norm_i);

      // Read the spectrum using normalized positions (0.0 to 1.0)
      float raw = umbriel_audio_spectrum(norm_i);

      float tilt = 2.0 + 0.8 * (norm_i * norm_i);
      float x = clamp((raw * tilt - 0.005) * 3.0, 0.0, 1.5);

      // Original nonlinear band weighting
      float x2 = x * x;
      float amp = x2 * sqrt(sqrt(sqrt(x)));
      float a = amp * (1.15 - 0.70 * root_n);

      float w_i = 8.0 + 57.0 * norm_i * root_n;
      float s_pos = k_i * px_coord + fi * 2.3999632;
      float c_time = cos(w_i * t + fi * 1.6180339);

      wave_sum += a * sin(s_pos) * c_time;
      slope_sum += a * k_i * cos(s_pos) * c_time;
      energy_sum += a * a;
      high_sum += a * norm_i;
      peak_band = max(peak_band, a);

      k_i *= K_STEP;
    }

    float rms_env = edge_envelope * inversesqrt(max(energy_sum * 0.4225, 1.0));

    trace_d += wave_sum * rms_env * AMPLITUDE_PX;
    edge_slope = slope_sum * rms_env * 1.25;

    local_loudness = clamp(
      max(peak_band, sqrt(energy_sum) * 0.42),
      0.0,
      1.35
    ) * edge_envelope;

    high_mod = high_sum * 0.06 * edge_envelope;
  }

  float line_dist = abs(d - trace_d);

  float corrected_dist = line_dist * clamp(
    inversesqrt(1.0 + edge_slope * edge_slope),
    0.2857,
    1.0
  );

  float trace = smoothstep(1.75, 0.30, corrected_dist);

  float glow = exp(-line_dist / (3.0 + 5.0 * local_loudness))
             * (0.15 + 0.85 * min(local_loudness, 1.0));

  // Fixed Gruvbox Material teal
  vec4 base_palette = vec4(0.49, 0.68, 0.64, 1.0);

  vec3 beam_rgb = mix(
    base_palette.rgb,
    vec3(1.0),
    trace * (0.25 + 0.50 * min(local_loudness, 1.0))
  );

  float intensity = min(trace + glow, 1.0);

  return mix(native, vec4(beam_rgb, 1.0), intensity)
       * max(native.a, intensity);
}

