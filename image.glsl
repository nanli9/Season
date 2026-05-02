// ============================================================================
// Four-Season Procedural Mountain — Image Pass
// Milestone 4: Final output (vignette only, like iq's Rainforest)
//
// iChannel0 = Buffer B (full render with TAA)
// ============================================================================

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    vec2 uv = fragCoord/iResolution.xy;

    vec3 col = texelFetch( iChannel0, ivec2(fragCoord), 0 ).xyz;

    // GI debug view
    #if GI_DEBUG
    col = texelFetch( iChannel1, ivec2(fragCoord), 0 ).rgb;
    col = pow(col, vec3(0.4545));
    #endif

    // vignette (from iq's Rainforest)
    col *= 0.5 + 0.5*pow( 16.0*uv.x*uv.y*(1.0-uv.x)*(1.0-uv.y), 0.05 );

    fragColor = vec4( col, 1.0 );
}
