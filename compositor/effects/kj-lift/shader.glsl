// kj-shell "lift": a closing window shrinks into its top-centre edge, toward the top bar,
// staying visible most of the way and fading only at the end; opening plays it in reverse.
// The compositor supplies main(), precision, uniforms, and umbriel_sample().
vec4 animation(vec2 uv) {
  float shown = umbriel_direction > 0.0 ? umbriel_clamped_progress : 1.0 - umbriel_clamped_progress;
  float sx = mix(0.3, 1.0, shown);
  float sy = mix(0.08, 1.0, shown);
  // Anchored at the top centre: the window collapses upward into a thin strip under the bar
  vec2 src = vec2((uv.x - 0.5) / sx + 0.5, uv.y / sy);
  if (src.x < 0.0 || src.x > 1.0 || src.y < 0.0 || src.y > 1.0) {
    return vec4(0.0);
  }
  return umbriel_sample(src) * smoothstep(0.0, 0.35, shown);
}
