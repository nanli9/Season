// ============================================================================
// Four-Season Procedural Mountain — Buffer A
// Milestone 4: GI Foundation
//
// One-bounce GI with temporal accumulation.
// iChannel0 = Buffer A (self-feedback)
// ============================================================================

// cosine-weighted hemisphere direction
vec3 cosineDirection( in vec3 nor, float seed1, float seed2 )
{
    float u = seed1 * 2.0 - 1.0;
    float t = seed2 * 6.2831853;
    vec3  d = vec3(sqrt(1.0-u*u)*vec2(cos(t),sin(t)), u);
    return normalize(nor + d);
}

// cheap terrain raymarch for GI bounce rays
float castRayGI( in vec3 ro, in vec3 rd, float tmax )
{
    float t = 0.5;
    for( int i=0; i<24; i++ )
    {
        vec3 pos = ro + t*rd;
        float h = pos.y - terrainMap(pos.xz).x;
        if( h < 0.1*t ) return t;
        if( t > tmax ) break;
        t += max(h*0.8, 1.0);
    }
    return -1.0;
}

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    vec2 p = (2.0*fragCoord-iResolution.xy)/ iResolution.y;

    // camera (same as render pass)
    vec3 ro, rd;
    mat3 ca;
    getCamera( iTime, ro, rd, ca, p );

    // read previous frame GI
    vec4 prev = texelFetch( iChannel0, ivec2(fragCoord), 0 );

    // --- primary ray: find terrain hit ---
    const float tmax = 2000.0;
    vec2 t = raymarchTerrain( ro, rd, 15.0, tmax );

    if( t.x < 0.0 )
    {
        // sky — no GI
        fragColor = vec4( 0.0, 0.0, 0.0, -1.0 );
        return;
    }

    float resT = t.x;
    vec3 pos = ro + resT*rd;
    vec3 nor = terrainNormal(pos.xz);
    SeasonParams sp = getSeasonParams( getSeasonPhase(iTime) );
    vec3 albedo = getAlbedoFast(pos.xz, sp);

    // --- one-bounce GI ---
    vec3 giAccum = vec3(0.0);
    float giSamples = 0.0;

    for( int s = 0; s < GI_BOUNCES; s++ )
    {
        // jittered random seeds per pixel per frame per sample
        float seed1 = hash1( fragCoord + vec2(float(iFrame)*1.618, float(s)*3.14) );
        float seed2 = hash1( fragCoord.yx + vec2(float(s)*7.13, float(iFrame)*2.71) );

        vec3 bounceDir = cosineDirection( nor, seed1, seed2 );

        // make sure bounce goes up from surface
        if( dot(bounceDir, nor) < 0.0 ) bounceDir = -bounceDir;

        // short secondary ray
        float bt = castRayGI( pos + nor*0.5, bounceDir, GI_RANGE );

        if( bt > 0.0 )
        {
            // hit nearby terrain — get its albedo and direct light
            vec3 bpos = pos + nor*0.5 + bounceDir*bt;
            vec3 bnor = terrainNormal(bpos.xz);
            vec3 bAlbedo = getAlbedoFast(bpos.xz, sp);

            float bDif = clamp( dot(bnor, kSunDir), 0.0, 1.0 );

            // bounce contribution: secondary albedo × direct light
            giAccum += bAlbedo * bDif * 2.5;
        }
        else
        {
            // hit sky — contribute sky ambient
            giAccum += vec3(0.15, 0.2, 0.35) * max(bounceDir.y, 0.0);
        }
        giSamples += 1.0;
    }

    vec3 gi = giAccum / giSamples;

    // --- temporal accumulation ---
    // exponential moving average
    float blendFactor = GI_BLEND;

    // reset on first frame
    if( iFrame == 0 || prev.a < -0.5 )
    {
        fragColor = vec4( gi, resT );
        return;
    }

    // depth-based rejection: if depth changed significantly, reset
    float depthDiff = abs(prev.a - resT) / max(resT, 1.0);
    if( depthDiff > 0.1 )
        blendFactor = 0.5; // faster convergence when scene changes

    vec3 result = mix( prev.rgb, gi, blendFactor );

    fragColor = vec4( result, resT );
}
