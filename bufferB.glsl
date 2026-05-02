// ============================================================================
// Four-Season Procedural Mountain — Buffer B
// Milestone 4: Full Render + TAA (temporal anti-aliasing)
//
// iChannel0 = Buffer B (self-feedback for TAA)
// iChannel1 = Buffer A (GI data)
// ============================================================================

//==========================================================================================
// clouds (from iq's Rainforest — needs iTime, so lives in buffer pass)
//==========================================================================================

#if CLOUDS_ENABLED

vec4 cloudsFbm( in vec3 pos )
{
    return fbmd_8( pos*0.0015 + vec3(2.0,1.1,1.0) + 0.07*vec3(iTime, 0.5*iTime, -0.15*iTime) );
}

vec4 cloudsMap( in vec3 pos, out float nnd )
{
    float d = abs(pos.y - CLOUD_HEIGHT) - 40.0;
    vec3 gra = vec3(0.0, sign(pos.y - CLOUD_HEIGHT), 0.0);

    vec4 n = cloudsFbm(pos);
    d += 400.0*n.x * (0.7 + 0.3*gra.y);

    if( d>0.0 ) return vec4(-d, 0.0, 0.0, 0.0);

    nnd = -d;
    d = min(-d/100.0, 0.25);

    return vec4( d, gra );
}

float cloudsShadowFlat( in vec3 ro, in vec3 rd )
{
    float t = (CLOUD_HEIGHT - ro.y)/rd.y;
    if( t<0.0 ) return 1.0;
    vec3 pos = ro + rd*t;
    return cloudsFbm(pos).x;
}

vec4 renderClouds( in vec3 ro, in vec3 rd, float tmin, float tmax, inout float resT, SeasonParams sp )
{
    vec4 sum = vec4(0.0);

    // bounding volume
    float tl = ( (CLOUD_HEIGHT-300.0) - ro.y)/rd.y;
    float th = ( (CLOUD_HEIGHT+300.0) - ro.y)/rd.y;
    if( tl>0.0 ) tmin = max( tmin, tl ); else return sum;
    if( th>0.0 ) tmax = min( tmax, th );

    float t = tmin;
    float lastT = -1.0;
    float thickness = 0.0;
    for( int i=ZERO; i<CLOUD_STEPS; i++ )
    {
        vec3  pos = ro + t*rd;
        float nnd;
        vec4  denGra = cloudsMap( pos, nnd );
        float den = denGra.x;
        float dt = max(0.2, 0.011*t);
        if( den>0.001 )
        {
            float kk;
            cloudsMap( pos + kSunDir*70.0, kk );
            float sha = 1.0 - smoothstep(-200.0, 200.0, kk); sha *= 1.5;

            vec3 nor = normalize(denGra.yzw);
            float dif = clamp( 0.4 + 0.6*dot(nor, kSunDir), 0.0, 1.0 )*sha;
            float fre = clamp( 1.0 + dot(nor, rd), 0.0, 1.0 )*sha;
            float occ = 0.2 + 0.7*max(1.0 - kk/200.0, 0.0) + 0.1*(1.0 - den);

            vec3 lin  = vec3(0.0);
                 lin += vec3(0.70,0.80,1.00)*1.0*(0.5+0.5*nor.y)*occ;
                 lin += vec3(0.10,0.40,0.20)*1.0*(0.5-0.5*nor.y)*occ;
                 lin += sp.sunColor*3.0*dif*occ + 0.1;

            vec3 col = vec3(0.8,0.8,0.8)*0.45;
            col *= lin;

            // aerial perspective on cloud
            vec3 ext = exp2(-t*0.00025*vec3(1.0,1.5,4.0));
            col = col*ext + (1.0-ext)*sp.fogColor;

            // front to back blending
            float alp = clamp(den*0.5*0.125*dt, 0.0, 1.0);
            col.rgb *= alp;
            sum = sum + vec4(col, alp)*(1.0 - sum.a);

            thickness += dt*den;
            if( lastT<0.0 ) lastT = t;
        }
        else
        {
            dt = abs(den) + 0.2;
        }
        t += dt;
        if( sum.a>0.995 || t>tmax ) break;
    }

    if( lastT>0.0 ) resT = min(resT, lastT);

    // sun glare through thin clouds
    sum.xyz += max(0.0, 1.0 - 0.0125*thickness)*vec3(1.00,0.60,0.40)*0.3*pow(clamp(dot(kSunDir,rd),0.0,1.0), 32.0);

    return clamp( sum, 0.0, 1.0 );
}

#endif

//==========================================================================================
// precipitation: snow + rain (adapted from reference/3, screen-space overlay)
//==========================================================================================

#if PRECIP_ENABLED

float snowParticles( in vec2 fragCoord, float time )
{
    float snow = 0.0;
    for( int k=0; k<SNOW_LAYERS; k++ )
    {
        for( int i=0; i<SNOW_DETAIL; i++ )
        {
            float cellSize = 2.0 + float(i)*3.0;
            float downSpeed = 0.3 + (sin(time*0.4 + float(k + i*20)) + 1.0)*0.00008;

            vec2 uv = (fragCoord / iResolution.x)
                     + vec2( 0.01*sin((time + float(k*6185))*0.6 + float(i))*(5.0/float(i)),
                             downSpeed*(time + float(k*1352))*(1.0/float(i)) );

            vec2 uvStep = ceil(uv*cellSize - vec2(0.5)) / cellSize;

            float x = fract(sin(dot(uvStep, vec2(12.9898 + float(k)*12.0, 78.233 + float(k)*315.156)))*43758.5453 + float(k)*12.0) - 0.5;
            float y = fract(sin(dot(uvStep, vec2(62.2364 + float(k)*23.0, 94.674 + float(k)*95.0)))*62159.8432 + float(k)*12.0) - 0.5;

            float rm1 = sin(time*2.5)*0.7/cellSize;
            float rm2 = cos(time*2.5)*0.7/cellSize;

            float d = 5.0*distance(uvStep + vec2(x*sin(y), y)*rm1 + vec2(y, x)*rm2, uv);

            float omiVal = fract(sin(dot(uvStep, vec2(32.4691, 94.615)))*31572.1684);
            if( omiVal < 0.08 )
            {
                snow += (x + 1.0)*0.4*clamp(1.9 - d*(15.0 + x*6.3)*(cellSize/1.4), 0.0, 1.0);
            }
        }
    }
    return snow;
}

float rainParticles( in vec2 fragCoord, float time )
{
    float rain = 0.0;
    for( int k=0; k<RAIN_LAYERS; k++ )
    {
        for( int i=0; i<RAIN_DETAIL; i++ )
        {
            float cellSize = 4.0 + float(i)*4.0;
            // rain falls ~5x faster than snow, less horizontal sway
            float downSpeed = 1.5 + (sin(time*0.8 + float(k + i*20)) + 1.0)*0.0002;

            vec2 uv = (fragCoord / iResolution.x)
                     + vec2( 0.002*sin((time + float(k*6185))*0.3 + float(i))*(2.0/float(i)),
                             downSpeed*(time + float(k*1352))*(1.0/float(i)) );

            // stretch cells vertically to make elongated streaks
            vec2 cellUV = uv * vec2(cellSize, cellSize*0.25);
            vec2 uvStep = ceil(cellUV - vec2(0.5)) / vec2(cellSize, cellSize*0.25);

            float x = fract(sin(dot(uvStep, vec2(12.9898 + float(k)*12.0, 78.233 + float(k)*315.156)))*43758.5453 + float(k)*12.0) - 0.5;
            float y = fract(sin(dot(uvStep, vec2(62.2364 + float(k)*23.0, 94.674 + float(k)*95.0)))*62159.8432 + float(k)*12.0) - 0.5;

            // minimal sway for rain (mostly vertical)
            float rm1 = sin(time*1.5)*0.15/cellSize;

            // distance with vertical stretch for streak shape
            vec2 diff = uvStep + vec2(x, y)*rm1 - uv;
            diff.y *= 0.2; // compress vertical distance → elongated streaks
            float d = 5.0*length(diff);

            float omiVal = fract(sin(dot(uvStep, vec2(32.4691, 94.615)))*31572.1684);
            if( omiVal < 0.12 )
            {
                rain += (x + 1.0)*0.3*clamp(1.5 - d*(18.0 + x*5.0)*(cellSize/2.0), 0.0, 1.0);
            }
        }
    }
    return rain;
}

#endif

void mainImage( out vec4 fragColor, in vec2 fragCoord )
{
    // pixel jitter for TAA (from iq's Rainforest)
    vec2 o = hash2( vec2(iFrame,1) ) - 0.5;

    vec2 p = (2.0*(fragCoord+o)-iResolution.xy)/ iResolution.y;

    // camera
    float time = iTime;
    vec3 ro, rd;
    mat3 ca;
    getCamera( time, ro, rd, ca, p );

    float resT = 2000.0;

    //----------------------------------
    // sky
    //----------------------------------
    vec3 col = renderSky( ro, rd, time );

    //----------------------------------
    // read GI from Buffer A
    //----------------------------------
    #if GI_ENABLED
    vec3 gi = texelFetch( iChannel1, ivec2(fragCoord), 0 ).rgb;
    #else
    vec3 gi = vec3(0.0);
    #endif

    //----------------------------------
    // raymarch terrain and tree envelope
    //----------------------------------
    {
    const float tmax = 2000.0;
    int   obj = 0;
    vec2 t = raymarchTerrain( ro, rd, 15.0, tmax );
    if( t.x>0.0 )
    {
        resT = t.x;
        obj = 1;
    }

    // season
    SeasonParams sp = getSeasonParams( getSeasonPhase(iTime) );

    //----------------------------------
    // raymarch trees
    //----------------------------------
    float hei, mid, displa;

    if( t.y>0.0 )
    {
        float tf = t.y;
        float tfMax = (t.x>0.0)?t.x:tmax;
        for(int i=0; i<64; i++)
        {
            vec3  pos = ro + tf*rd;
            float dis = treesMap( pos, tf, sp.treeHeightScale, hei, mid, displa);
            if( dis<(0.000125*tf) ) break;
            tf += dis;
            if( tf>tfMax ) break;
        }
        if( tf<tfMax )
        {
            resT = tf;
            obj = 2;
        }
    }

    //----------------------------------
    // shade
    //----------------------------------

    if( obj>0 )
    {
        vec3 pos  = ro + resT*rd;

        float sha1  = terrainShadow( pos+vec3(0,0.02,0), kSunDir, 0.02 );
        #if CLOUDS_ENABLED
        sha1 *= smoothstep(-0.325, -0.075, cloudsShadowFlat(pos, kSunDir));
        #endif

        vec3 tnor = terrainNormal( pos.xz );
        vec3 nor;

        vec3 speC = vec3(1.0);
        //----------------------------------
        // terrain with biome masks + season
        //----------------------------------
        if( obj==1 )
        {
            // bump map
            nor = normalize( tnor + 0.8*(1.0-abs(tnor.y))*0.8*fbmd_7( (pos-vec3(0,600,0))*0.15*vec3(1.0,0.2,1.0) ).yzw );

            // seasonal biome masks
            float terrH = terrainMap(pos.xz).x;
            BiomeMasks bm = computeBiomeMasks( pos.xz, terrH, nor, sp );

            // seasonal material
            float texR = 0.5 + 0.5*fbm_4(pos.xz*0.1);
            col = terrainMaterial( pos.xz, terrH, nor, bm, sp, texR );

            // texture variation
            col *= 0.5+1.5*sqrt(clamp(fbm_4(pos.xz*0.04),0.0,1.0)*clamp(fbm_4(pos.xz*0.005),0.0,1.0));

            // lighting (iq 3-light outdoor + GI, seasonal sun color)
            float dif = clamp( dot( nor, kSunDir), 0.0, 1.0 );
            dif *= sha1;

            float bac = clamp( dot(normalize(vec3(-kSunDir.x,0.0,-kSunDir.z)),nor), 0.0, 1.0 );
            float foc = clamp( (pos.y/2.0-180.0)/130.0, 0.0,1.0);
            float dom = clamp( 0.5 + 0.5*nor.y, 0.0, 1.0 );
            vec3  lin  = 1.0*0.2*mix(0.1*vec3(0.1,0.2,0.1),vec3(0.7,0.9,1.5)*3.0,dom)*foc;
                  lin += 1.0*8.5*sp.sunColor*dif;
                  lin += 1.0*0.27*vec3(1.1,1.0,0.9)*bac*foc;

            #if GI_ENABLED
            lin += gi * GI_STRENGTH;
            #endif

            speC = vec3(4.0)*dif*smoothstep(20.0,0.0,abs(pos.y/2.0-310.0)-20.0);
            speC += vec3(2.0)*dif*bm.snow;

            col *= lin;
        }
        //----------------------------------
        // trees (seasonal foliage color)
        //----------------------------------
        else
        {
            vec3 gnor = treesNormal( pos, resT, sp.treeHeightScale );

            nor = normalize( gnor + 2.0*tnor );

            float occ = clamp(hei,0.0,1.0) * pow(1.0-2.0*displa,3.0);
            float dif = clamp( 0.1 + 0.9*dot( nor, kSunDir), 0.0, 1.0 );
            dif *= sha1;
            if( dif>0.0001 )
            {
                float a = clamp( 0.5+0.5*dot(tnor,kSunDir), 0.0, 1.0);
                a = a*a;
                a *= occ;
                a *= 0.6;
                a *= smoothstep(60.0,200.0,resT);
                float sha2  = treesShadow( pos+kSunDir*0.1, kSunDir, sp.treeHeightScale );
                dif *= a+(1.0-a)*sha2;
            }
            float dom = clamp( 0.5 + 0.5*nor.y, 0.0, 1.0 );
            float bac = clamp( 0.5+0.5*dot(normalize(vec3(-kSunDir.x,0.0,-kSunDir.z)),nor), 0.0, 1.0 );
            float fre = clamp(1.0+dot(nor,rd),0.0,1.0);

            vec3 lin  = 12.0*sp.sunColor*dif*occ*(2.5-1.5*smoothstep(0.0,120.0,resT));
                 lin += 0.55*mix(0.1*vec3(0.1,0.2,0.0),vec3(0.6,1.0,1.0),dom*occ);
                 lin += 0.07*vec3(1.0,1.0,0.9)*bac*occ;
                 lin += 1.10*vec3(0.9,1.0,0.8)*pow(fre,5.0)*occ*(1.0-smoothstep(100.0,200.0,resT));

            #if GI_ENABLED
            lin += gi * GI_STRENGTH * 0.8 * occ;
            #endif

            speC = dif*vec3(1.0,1.1,1.5)*1.2;

            // seasonal foliage material
            float brownAreas = fbm_4( pos.zx*0.015 );
            col = sp.foliageColor;
            col = mix( col, sp.foliageColor*1.3, smoothstep(0.2,0.9,fract(2.0*mid)) );
            col *= (mid<0.5)?0.65+0.35*smoothstep(300.0,600.0,resT)*smoothstep(700.0,500.0,pos.y):1.0;
            col = mix( col, sp.foliageColor*0.5, 0.7*smoothstep(0.1,0.3,brownAreas)*smoothstep(0.5,0.8,tnor.y) );
            col *= 1.0-0.5*smoothstep(400.0,700.0,pos.y);
            col *= lin;
        }

        // specular (fade with distance)
        float specFade = 1.0 - smoothstep(200.0, 600.0, resT);
        vec3  ref = reflect(rd,nor);
        float fre = clamp(1.0+dot(nor,rd),0.0,1.0);
        float spe = 3.0*pow( clamp(dot(ref,kSunDir),0.0, 1.0), 9.0 )*(0.05+0.95*pow(fre,5.0));
        col += spe*speC*specFade;

        // seasonal atmosphere
        float sundot = clamp( dot(rd,kSunDir), 0.0, 1.0 );
        col = applyAtmosphere(col, ro, rd, resT, sundot, sp);
    }
    }

    //----------------------------------
    // volumetric clouds (from iq's Rainforest)
    //----------------------------------
    float isCloud = 0.0;
    #if CLOUDS_ENABLED
    {
        SeasonParams spCloud = getSeasonParams( getSeasonPhase(iTime) );
        vec4 res = renderClouds( ro, rd, 0.0, resT, resT, spCloud );
        col = col*(1.0 - res.w) + res.xyz;
        isCloud = res.w;
    }
    #endif

    //----------------------------------
    // precipitation: snow in winter, rain during spring↔winter transition
    //----------------------------------
    #if PRECIP_ENABLED
    {
        SeasonParams spP = getSeasonParams( getSeasonPhase(iTime) );
        // snow: peak in deep winter
        float snowMix = smoothstep(0.0, 0.3, spP.wWinter);
        // rain: appears during spring-winter overlap (transition zone)
        float rainMix = min(spP.wSpring, spP.wWinter) * 4.0; // peaks when both ~0.25
        rainMix = clamp(rainMix, 0.0, 1.0);
        // when rain is active, reduce snow (transition from snow → rain)
        snowMix *= 1.0 - rainMix;

        if( snowMix > 0.001 )
        {
            float s = snowParticles( fragCoord, iTime ) * SNOW_INTENSITY * snowMix;
            col += s * vec3(0.9, 0.92, 1.0);
        }
        if( rainMix > 0.001 )
        {
            float r = rainParticles( fragCoord, iTime ) * RAIN_INTENSITY * rainMix;
            col += r * vec3(0.6, 0.65, 0.8);
        }
    }
    #endif

    // sun scatter
    float sundot2 = clamp( dot(kSunDir,rd), 0.0, 1.0 );
    col += 0.3*vec3(1.0,0.7,0.3)*pow( sundot2, 8.0 );

    // gamma
    col = pow( clamp(col*1.1-0.02,0.0,1.0), vec3(0.4545) );

    // contrast
    col = col*col*(3.0-2.0*col);

    // color grade
    col = pow( col, vec3(1.0,0.92,1.0) );
    col *= vec3(1.02,0.99,0.9);
    col.z = col.z+0.1;

    //------------------------------------------
    // TAA: reproject from previous frame and blend
    // (from iq's Rainforest)
    //------------------------------------------

    mat3x4 oldCam = mat3x4( texelFetch(iChannel0,ivec2(0,0), 0),
                            texelFetch(iChannel0,ivec2(1,0), 0),
                            texelFetch(iChannel0,ivec2(2,0), 0) );

    // world space
    vec4 wpos = vec4(ro + rd*resT, 1.0);
    // camera space
    vec3 cpos = (wpos*oldCam); // note inverse multiply
    // ndc space
    vec2 npos = 1.5 * cpos.xy / cpos.z;
    // screen space
    vec2 spos = 0.5 + 0.5*npos*vec2(iResolution.y/iResolution.x,1.0);
    // undo dither
    spos -= o/iResolution.xy;
    // raster space
    vec2 rpos = spos * iResolution.xy;

    if( rpos.y<1.0 && rpos.x<3.0 )
    {
    }
    else
    {
        vec3 ocol = textureLod( iChannel0, spos, 0.0 ).xyz;
        if( iFrame==0 ) ocol = col;
        col = mix( ocol, col, 0.1 + 0.8*isCloud );
    }

    //----------------------------------
    // store camera matrix for next frame reprojection
    //----------------------------------
    ivec2 ip = ivec2(fragCoord);
    if( ip.y==0 && ip.x<=2 )
    {
        fragColor = vec4( ca[ip.x], -dot(ca[ip.x],ro) );
    }
    else
    {
        fragColor = vec4( col, 1.0 );
    }
}

