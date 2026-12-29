// kj-shell "lift": a closing window shrinks toward its top edge and slides up into the
// top bar as it fades; an opening window plays the same motion in reverse.
// The compositor supplies main(), precision, uniforms, and umbriel_sample().
vec4 animation(vec2 uv) {
  float shown = umbriel_direction > 0.0 ? umbriel_clamped_progress : 1.0 - umbriel_clamped_progress;
  float gone = 1.0 - shown;
  float scale = mix(0.72, 1.0, shown);
  // Anchor at the top centre and lift the shrunken window toward the bar
  vec2 src = vec2((uv.x - 0.5) / scale + 0.5, (uv.y + 0.18 * gone) / scale);
  if (src.x < 0.0 || src.x > 1.0 || src.y < 0.0 || src.y > 1.0) {
    return vec4(0.0);
  }
  return umbriel_sample(src) * smoothstep(0.0, 0.85, shown);
}
