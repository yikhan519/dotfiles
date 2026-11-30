void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec4 source = texture(iChannel0, fragCoord / iResolution.xy);
    vec3 rgb = source.rgb;

    // Keep whites, grays, and the existing navy palette at their original values.
    if (rgb.r <= rgb.g && rgb.g <= rgb.b && rgb.g - rgb.r <= 1.6 * (rgb.b - rgb.g) + 0.002) {
        fragColor = source;
        return;
    }

    // A darker midtone keeps converted syntax colors legible against white.
    float tone = pow(clamp(dot(rgb, vec3(0.2126, 0.7152, 0.0722)), 0.0, 1.0), 1.65);
    vec3 navy = vec3(23.0, 46.0, 78.0) / 255.0;
    fragColor = vec4(mix(navy, vec3(1.0), tone), source.a);
}
