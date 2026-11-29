vec4 border(vec2 uv) {
    float audio = umbriel_audio_spectrum(0.0);
    float brightness = 0.55 + 0.45 * audio;

    vec3 color = vec3(0.49, 0.68, 0.64);

    return vec4(color * brightness, 1.0);
}
