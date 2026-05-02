// ============================================================================
// Four-Season Procedural Mountain — Common
// Milestone 4: GI Foundation
//
// Terrain generation, noise, and utilities adapted from iq's Rainforest
// (shadertoy.com/view/4ttSWf) and Elevated (shadertoy.com/view/MdX3Rr)
// ============================================================================

// --- Parameters ---
#define ZERO          0

// GI
#define GI_ENABLED    1     // 0 = no GI (like reference), 1 = one-bounce GI
#define GI_DEBUG      0     // 1 = show raw GI buffer only
#define GI_BOUNCES    2     // rays per pixel per frame (1-4, more = slower but less noise)
#define GI_RANGE      150.0 // max bounce ray distance
#define GI_STRENGTH   1.5   // multiplier on GI contribution in final lighting
#define GI_BLEND      0.08  // temporal blend factor (lower = smoother but slower to converge)

// Clouds
#define CLOUDS_ENABLED 1    // 0 = no volumetric clouds, 1 = enabled
#define CLOUD_HEIGHT  900.0 // center height of cloud layer
#define CLOUD_STEPS   128   // raymarch steps (lower = faster)

// Precipitation (snow + rain)
#define PRECIP_ENABLED 1    // 0 = no precipitation, 1 = enabled
#define SNOW_LAYERS   6     // snow depth layers (1-8)
#define SNOW_DETAIL   12    // snow cell sizes per layer (4-16)
#define SNOW_INTENSITY 0.7  // snow brightness
#define RAIN_LAYERS   4     // rain depth layers (1-6)
#define RAIN_DETAIL   10    // rain cell sizes per layer (4-14)
#define RAIN_INTENSITY 0.35 // rain streak brightness

// Season
#define SEASON_CYCLE  30.0  // seconds for full spring→summer→autumn→winter cycle
#define SEASON_AUTO   1     // 1 = auto cycle, 0 = use SEASON_LOCK value
#define SEASON_LOCK   0.5   // fixed season when SEASON_AUTO=0 (0=spring, .25=summer, .5=autumn, .75=winter)

//==========================================================================================
// hashes (from iq's Rainforest)
//==========================================================================================

float hash1( vec2 p )
{
    p  = 50.0*fract( p*0.3183099 );
    return fract( p.x*p.y*(p.x+p.y) );
}

float hash1( float n )
{
    return fract( n*17.0*fract( n*0.3183099 ) );
}

vec2 hash2( vec2 p )
{
    const vec2 k = vec2( 0.3183099, 0.3678794 );
    float n = 111.0*p.x + 113.0*p.y;
    return fract(n*fract(k*n));
}

//==========================================================================================
// value noise with analytical derivatives (from iq's Rainforest)
//==========================================================================================

vec4 noised( in vec3 x )
{
    vec3 p = floor(x);
    vec3 w = fract(x);
    vec3 u = w*w*w*(w*(w*6.0-15.0)+10.0);
    vec3 du = 30.0*w*w*(w*(w-2.0)+1.0);

    float n = p.x + 317.0*p.y + 157.0*p.z;

    float a = hash1(n+0.0);
    float b = hash1(n+1.0);
    float c = hash1(n+317.0);
    float d = hash1(n+318.0);
    float e = hash1(n+157.0);
    float f = hash1(n+158.0);
    float g = hash1(n+474.0);
    float h = hash1(n+475.0);

    float k0 =   a;
    float k1 =   b - a;
    float k2 =   c - a;
    float k3 =   e - a;
    float k4 =   a - b - c + d;
    float k5 =   a - c - e + g;
    float k6 =   a - b - e + f;
    float k7 = - a + b + c - d + e - f - g + h;

    return vec4( -1.0+2.0*(k0 + k1*u.x + k2*u.y + k3*u.z + k4*u.x*u.y + k5*u.y*u.z + k6*u.z*u.x + k7*u.x*u.y*u.z),
                      2.0* du * vec3( k1 + k4*u.y + k6*u.z + k7*u.y*u.z,
                                      k2 + k5*u.z + k4*u.x + k7*u.z*u.x,
                                      k3 + k6*u.x + k5*u.y + k7*u.x*u.y ) );
}

float noise( in vec3 x )
{
    vec3 p = floor(x);
    vec3 w = fract(x);
    vec3 u = w*w*w*(w*(w*6.0-15.0)+10.0);

    float n = p.x + 317.0*p.y + 157.0*p.z;

    float a = hash1(n+0.0);
    float b = hash1(n+1.0);
    float c = hash1(n+317.0);
    float d = hash1(n+318.0);
    float e = hash1(n+157.0);
    float f = hash1(n+158.0);
    float g = hash1(n+474.0);
    float h = hash1(n+475.0);

    float k0 =   a;
    float k1 =   b - a;
    float k2 =   c - a;
    float k3 =   e - a;
    float k4 =   a - b - c + d;
    float k5 =   a - c - e + g;
    float k6 =   a - b - e + f;
    float k7 = - a + b + c - d + e - f - g + h;

    return -1.0+2.0*(k0 + k1*u.x + k2*u.y + k3*u.z + k4*u.x*u.y + k5*u.y*u.z + k6*u.z*u.x + k7*u.x*u.y*u.z);
}

vec3 noised( in vec2 x )
{
    vec2 p = floor(x);
    vec2 w = fract(x);
    vec2 u = w*w*w*(w*(w*6.0-15.0)+10.0);
    vec2 du = 30.0*w*w*(w*(w-2.0)+1.0);

    float a = hash1(p+vec2(0,0));
    float b = hash1(p+vec2(1,0));
    float c = hash1(p+vec2(0,1));
    float d = hash1(p+vec2(1,1));

    float k0 = a;
    float k1 = b - a;
    float k2 = c - a;
    float k4 = a - b - c + d;

    return vec3( -1.0+2.0*(k0 + k1*u.x + k2*u.y + k4*u.x*u.y),
                 2.0*du * vec2( k1 + k4*u.y,
                            k2 + k4*u.x ) );
}

float noise( in vec2 x )
{
    vec2 p = floor(x);
    vec2 w = fract(x);
    vec2 u = w*w*w*(w*(w*6.0-15.0)+10.0);

    float a = hash1(p+vec2(0,0));
    float b = hash1(p+vec2(1,0));
    float c = hash1(p+vec2(0,1));
    float d = hash1(p+vec2(1,1));

    return -1.0+2.0*(a + (b-a)*u.x + (c-a)*u.y + (a - b - c + d)*u.x*u.y);
}

//==========================================================================================
// fbm constructions (from iq's Rainforest)
//==========================================================================================

const mat3 m3  = mat3( 0.00,  0.80,  0.60,
                      -0.80,  0.36, -0.48,
                      -0.60, -0.48,  0.64 );
const mat3 m3i = mat3( 0.00, -0.80, -0.60,
                       0.80,  0.36, -0.48,
                       0.60, -0.48,  0.64 );
const mat2 m2  = mat2( 0.80,  0.60,
                      -0.60,  0.80 );
const mat2 m2i = mat2( 0.80, -0.60,
                       0.60,  0.80 );

float fbm_4( in vec2 x )
{
    float f = 1.9;
    float s = 0.55;
    float a = 0.0;
    float b = 0.5;
    for( int i=ZERO; i<4; i++ )
    {
        float n = noise(x);
        a += b*n;
        b *= s;
        x = f*m2*x;
    }
    return a;
}

float fbm_4( in vec3 x )
{
    float f = 2.0;
    float s = 0.5;
    float a = 0.0;
    float b = 0.5;
    for( int i=ZERO; i<4; i++ )
    {
        float n = noise(x);
        a += b*n;
        b *= s;
        x = f*m3*x;
    }
    return a;
}

float fbm_9( in vec2 x )
{
    float f = 1.9;
    float s = 0.55;
    float a = 0.0;
    float b = 0.5;
    for( int i=ZERO; i<9; i++ )
    {
        float n = noise(x);
        a += b*n;
        b *= s;
        x = f*m2*x;
    }
    return a;
}

vec3 fbmd_9( in vec2 x )
{
    float f = 1.9;
    float s = 0.55;
    float a = 0.0;
    float b = 0.5;
    vec2  d = vec2(0.0);
    mat2  m = mat2(1.0,0.0,0.0,1.0);
    for( int i=ZERO; i<9; i++ )
    {
        vec3 n = noised(x);
        a += b*n.x;          // accumulate values
        d += b*m*n.yz;       // accumulate derivatives
        b *= s;
        x = f*m2*x;
        m = f*m2i*m;
    }
    return vec3( a, d );
}

vec4 fbmd_7( in vec3 x )
{
    float f = 1.92;
    float s = 0.5;
    float a = 0.0;
    float b = 0.5;
    vec3  d = vec3(0.0);
    mat3  m = mat3(1.0,0.0,0.0,
                   0.0,1.0,0.0,
                   0.0,0.0,1.0);
    for( int i=ZERO; i<7; i++ )
    {
        vec4 n = noised(x);
        a += b*n.x;
        d += b*m*n.yzw;
        b *= s;
        x = f*m3*x;
        m = f*m3i*m;
    }
    return vec4( a, d );
}

vec4 fbmd_8( in vec3 x )
{
    float f = 2.0;
    float s = 0.65;
    float a = 0.0;
    float b = 0.5;
    vec3  d = vec3(0.0);
    mat3  m = mat3(1.0,0.0,0.0,
                   0.0,1.0,0.0,
                   0.0,0.0,1.0);
    for( int i=ZERO; i<8; i++ )
    {
        vec4 n = noised(x);
        a += b*n.x;
        if( i<4 )
        d += b*m*n.yzw;
        b *= s;
        x = f*m3*x;
        m = f*m3i*m;
    }
    return vec4( a, d );
}

//==========================================================================================
// terrain (from iq's Rainforest)
//==========================================================================================

// return smoothstep and its derivative
vec2 smoothstepd( float a, float b, float x )
{
    if( x<a ) return vec2( 0.0, 0.0 );
    if( x>b ) return vec2( 1.0, 0.0 );
    float ir = 1.0/(b-a);
    x = (x-a)*ir;
    return vec2( x*x*(3.0-2.0*x), 6.0*x*(1.0-x)*ir );
}

const vec3  kSunDir = vec3(-0.624695,0.468521,-0.624695);
const float kMaxTreeHeight = 4.8;
const float kMaxHeight = 840.0;
const float kValleyFloor = 300.0;
const float kTreeLine    = 640.0;
const float kSnowLine    = 700.0;

vec2 terrainMap( in vec2 p )
{
    float e = fbm_9( p/2000.0 + vec2(0.9,-2.0) );
    float a = 1.0-smoothstep( 0.12, 0.13, abs(e+0.12) );
    e = 600.0*e + 600.0;

    // cliff
    e += 60.0*smoothstep( 552.0, 594.0, e );

    return vec2(e,a);
}

vec4 terrainMapD( in vec2 p )
{
    vec3 e = fbmd_9( p/2000.0 + vec2(1.0,-2.0) );
    e.x  = 600.0*e.x + 600.0;
    e.yz = 600.0*e.yz;

    // cliff
    vec2 c = smoothstepd( 550.0, 600.0, e.x );
    e.x  = e.x  + 90.0*c.x;
    e.yz = e.yz + 90.0*c.y*e.yz;

    e.yz /= 2000.0;
    return vec4( e.x, normalize( vec3(-e.y,1.0,-e.z) ) );
}

vec3 terrainNormal( in vec2 pos )
{
    return terrainMapD(pos).yzw;
}

float terrainShadow( in vec3 ro, in vec3 rd, in float mint )
{
    float res = 1.0;
    float t = mint;
    for( int i=ZERO; i<32; i++ )
    {
        vec3  pos = ro + t*rd;
        vec2  env = terrainMap( pos.xz );
        float hei = pos.y - env.x;
        res = min( res, 32.0*hei/t );
        if( res<0.0001 || pos.y>kMaxHeight ) break;
        t += clamp( hei, 2.0+t*0.1, 100.0 );
    }
    return clamp( res, 0.0, 1.0 );
}

vec2 raymarchTerrain( in vec3 ro, in vec3 rd, float tmin, float tmax )
{
    // bounding plane
    float tp = (kMaxHeight+kMaxTreeHeight-ro.y)/rd.y;
    if( tp>0.0 ) tmax = min( tmax, tp );

    float dis, th;
    float t2 = -1.0;
    float t = tmin;
    float ot = t;
    float odis = 0.0;
    float odis2 = 0.0;
    for( int i=ZERO; i<400; i++ )
    {
        th = 0.001*t;

        vec3  pos = ro + t*rd;
        vec2  env = terrainMap( pos.xz );
        float hei = env.x;

        // tree envelope (original from iq's Rainforest)
        float dis2 = pos.y - (hei+kMaxTreeHeight*1.1);
        if( dis2<th )
        {
            if( t2<0.0 )
            {
                t2 = ot + (th-odis2)*(t-ot)/(dis2-odis2);
            }
        }
        odis2 = dis2;

        // terrain
        dis = pos.y - hei;
        if( dis<th ) break;

        ot = t;
        odis = dis;
        t += dis*0.8*(1.0-0.75*env.y); // slow down in steep areas
        if( t>tmax ) break;
    }

    if( t>tmax ) t = -1.0;
    else t = ot + (th-odis)*(t-ot)/(dis-odis); // linear interpolation for accuracy

    return vec2(t,t2);
}

//==========================================================================================
// season system (Milestone 5)
//==========================================================================================

float getSeasonPhase( float time )
{
    #if SEASON_AUTO
    return fract( time / SEASON_CYCLE );
    #else
    return SEASON_LOCK;
    #endif
}

// smooth weight that peaks at `center` and falls to 0 at +/-0.25
float seasonWeight( float phase, float center )
{
    float d = abs(phase - center);
    d = min(d, 1.0 - d); // wrap-around
    return smoothstep(0.25, 0.0, d);
}

struct SeasonParams {
    float wSpring, wSummer, wAutumn, wWinter;
    vec3  foliageColor;     // tree canopy color
    float treeHeightScale;  // 0..1, multiplies tree height
    float snowLine;         // height threshold for snow (lower = more snow)
    float snowAmount;       // overall snow intensity
    vec3  sunColor;
    float fogDensity;
    vec3  fogColor;
    vec3  groundTint;       // ground/grass color
};

SeasonParams getSeasonParams( float phase )
{
    SeasonParams s;

    s.wSpring = seasonWeight(phase, 0.0);
    s.wSummer = seasonWeight(phase, 0.25);
    s.wAutumn = seasonWeight(phase, 0.5);
    s.wWinter = seasonWeight(phase, 0.75);
    float wSum = s.wSpring + s.wSummer + s.wAutumn + s.wWinter;
    s.wSpring /= wSum; s.wSummer /= wSum; s.wAutumn /= wSum; s.wWinter /= wSum;

    // foliage color: spring=fresh green, summer=dark green, autumn=orange/maple, winter=bare
    s.foliageColor = vec3(0.25,0.30,0.05) * s.wSpring   // light green
                   + vec3(0.15,0.22,0.03) * s.wSummer    // dark saturated green
                   + vec3(0.55,0.25,0.04) * s.wAutumn    // orange/maple
                   + vec3(0.20,0.15,0.08) * s.wWinter;   // bare brown/gray

    // tree height: spring=short, summer=tall, autumn=medium, winter=short/bare
    s.treeHeightScale = 0.5*s.wSpring + 1.0*s.wSummer + 0.85*s.wAutumn + 0.3*s.wWinter;

    // snow: winter=heavy low coverage, spring=melting, summer=almost none, autumn=starting
    s.snowLine   = 0.65*s.wSpring + 0.95*s.wSummer + 0.75*s.wAutumn + 0.15*s.wWinter;
    s.snowAmount = 0.1 *s.wSpring + 0.0 *s.wSummer + 0.15*s.wAutumn + 0.95*s.wWinter;

    // sun color
    s.sunColor = vec3(1.0,0.95,0.85)*s.wSpring
               + vec3(1.0,0.98,0.92)*s.wSummer
               + vec3(1.0,0.80,0.50)*s.wAutumn
               + vec3(0.85,0.88,1.0)*s.wWinter;

    // fog
    s.fogDensity = 0.0012*s.wSpring + 0.0004*s.wSummer + 0.0008*s.wAutumn + 0.0010*s.wWinter;
    s.fogColor = vec3(0.55,0.58,0.62)*s.wSpring
               + vec3(0.55,0.55,0.58)*s.wSummer
               + vec3(0.60,0.52,0.42)*s.wAutumn
               + vec3(0.60,0.62,0.68)*s.wWinter;

    // ground tint
    s.groundTint = vec3(0.10,0.12,0.04)*s.wSpring   // fresh green grass
                 + vec3(0.10,0.10,0.02)*s.wSummer    // warm green
                 + vec3(0.15,0.10,0.03)*s.wAutumn    // leaf litter
                 + vec3(0.15,0.15,0.14)*s.wWinter;   // frost/gray

    return s;
}

//==========================================================================================
// biome masks (season-aware)
//==========================================================================================

struct BiomeMasks {
    float height;
    float slope;
    float moisture;
    float forest;
    float snow;
    float meadow;
    float rock;
};

BiomeMasks computeBiomeMasks( in vec2 p, float h, vec3 nor, SeasonParams sp )
{
    BiomeMasks bm;

    bm.height = clamp( (h - kValleyFloor) / (kMaxHeight - kValleyFloor), 0.0, 1.0 );
    bm.slope = 1.0 - nor.y;

    float mNoise = 0.5 + 0.5*fbm_4( p*0.003 );
    bm.moisture = mNoise * (1.0 - 0.7*bm.height);

    bm.rock = smoothstep(0.55, 0.75, bm.slope)
            + smoothstep(0.85, 1.0, bm.height) * (1.0 - smoothstep(0.55, 0.75, bm.slope));
    bm.rock = clamp(bm.rock, 0.0, 1.0);

    float treeZone = (1.0 - smoothstep(0.6, 0.75, bm.height))
                   * (1.0 - smoothstep(0.4, 0.65, bm.slope))
                   * smoothstep(0.2, 0.5, bm.moisture);
    bm.forest = clamp(treeZone, 0.0, 1.0);

    // snow: season-driven snow line + amount
    bm.snow = smoothstep(sp.snowLine, sp.snowLine + 0.2, bm.height)
            * smoothstep(0.5, 0.25, bm.slope)
            * sp.snowAmount;
    // winter: also snow at lower altitudes on flat ground
    bm.snow += sp.snowAmount * smoothstep(0.4, 0.2, bm.slope) * 0.5 * sp.wWinter;
    bm.snow = clamp(bm.snow, 0.0, 1.0);

    bm.meadow = smoothstep(0.1, 0.3, bm.height)
              * (1.0 - smoothstep(0.55, 0.7, bm.height))
              * smoothstep(0.35, 0.15, bm.slope)
              * (1.0 - bm.forest * 0.7);

    return bm;
}

// terrain material color from biome masks + season
vec3 terrainMaterial( in vec2 p, float h, vec3 nor, BiomeMasks bm, SeasonParams sp, float texR )
{
    // base rock
    vec3 rockCol = (texR*0.25+0.75)*0.9*vec3(0.18,0.12,0.10)*.85;

    // seasonal ground/grass
    vec3 grassCol = sp.groundTint * 0.2;
    vec3 meadowCol = mix( sp.groundTint, sp.groundTint*1.3, texR );

    // seasonal forest floor
    vec3 forestFloorCol = sp.foliageColor * 0.3;

    // snow
    vec3 snowCol = vec3(0.62,0.65,0.7)*0.29;

    vec3 col = rockCol;
    col = mix( col, grassCol, smoothstep(0.7,0.9,nor.y) * (1.0 - bm.snow) );
    col = mix( col, meadowCol, bm.meadow * smoothstep(0.7,0.9,nor.y) );
    col = mix( col, forestFloorCol, bm.forest * 0.6 * smoothstep(0.6,0.8,nor.y) * (1.0 - bm.snow) );
    col = mix( col, snowCol, smoothstep(0.1, 0.9, bm.snow) );

    return col;
}

//==========================================================================================
// trees (from iq's Rainforest, with biome-driven density)
//==========================================================================================

float sdEllipsoidY( in vec3 p, in vec2 r )
{
    float k0 = length(p/r.xyx);
    float k1 = length(p/(r.xyx*r.xyx));
    return k0*(k0-1.0)/k1;
}

float treesMap( in vec3 p, in float rt, float treeScale, out float oHei, out float oMat, out float oDis )
{
    oHei = 1.0;
    oDis = 0.0;
    oMat = 0.0;

    float base = terrainMap(p.xz).x;

    // biome: no trees above tree line or on steep cliffs
    float hNorm = clamp( (base - kValleyFloor) / (kMaxHeight - kValleyFloor), 0.0, 1.0 );
    if( hNorm > 0.75 ) return 20.0;
    float slope = 1.0 - terrainNormal(p.xz).y;
    if( slope > 0.55 ) return 20.0;

    float bb = fbm_4(p.xz*0.075);

    float d = 20.0;
    vec2 n = floor( p.xz/2.0 );
    vec2 f = fract( p.xz/2.0 );
    for( int j=0; j<=1; j++ )
    for( int i=0; i<=1; i++ )
    {
        vec2  g = vec2( float(i), float(j) ) - step(f,vec2(0.5));
        vec2  o = hash2( n + g );
        vec2  v = hash2( n + g + vec2(13.1,71.7) );
        vec2  r = g - f + o;

        // per-cell kill: skip tree if above tree line or on slopes
        float cellRand = hash1(n + g + 37.0);
        float treeCutoff = smoothstep(0.6, 0.75, hNorm) + smoothstep(0.35, 0.55, slope);
        if( cellRand < treeCutoff ) continue;

        float height = kMaxTreeHeight * (0.4+0.8*v.x) * treeScale;
        float width = (0.5 + 0.2*v.x + 0.3*v.y) * mix(1.0, treeScale, 0.5);

        if( bb<0.0 ) width *= 0.5; else height *= 0.7;

        vec3  q = vec3(r.x,p.y-base-height*0.5,r.y);

        float k = sdEllipsoidY( q, vec2(width,0.5*height) );

        if( k<d )
        {
            d = k;
            oMat = 0.5*hash1(n+g+111.0);
            if( bb>0.0 ) oMat += 0.5;
            oHei = (p.y - base)/height;
            oHei *= 0.5 + 0.5*length(q) / width;
        }
    }

    // distort ellipsoids to make them look like trees
    if( rt<1200.0 )
    {
        p.y -= 600.0;
        float s = fbm_4( p*3.0 );
        s = s*s;
        float att = 1.0-smoothstep(100.0,1200.0,rt);
        d += 4.0*s*att;
        oDis = s*att;
    }

    return d;
}

float treesShadow( in vec3 ro, in vec3 rd, float treeScale )
{
    float res = 1.0;
    float t = 0.02;
    for( int i=ZERO; i<64; i++ )
    {
        float kk1, kk2, kk3;
        vec3 pos = ro + rd*t;
        float h = treesMap( pos, t, treeScale, kk1, kk2, kk3 );
        res = min( res, 32.0*h/t );
        t += h;
        if( res<0.001 || t>50.0 || pos.y>kMaxHeight+kMaxTreeHeight ) break;
    }
    return clamp( res, 0.0, 1.0 );
}

vec3 treesNormal( in vec3 pos, in float t, float treeScale )
{
    float kk1, kk2, kk3;
    vec3 n = vec3(0.0);
    for( int i=ZERO; i<4; i++ )
    {
        vec3 e = 0.5773*(2.0*vec3((((i+3)>>1)&1),((i>>1)&1),(i&1))-1.0);
        n += e*treesMap(pos+0.005*e, t, treeScale, kk1, kk2, kk3);
    }
    return normalize(n);
}

//==========================================================================================
// sky (Milestone 3: enhanced from both references)
//==========================================================================================

vec3 renderSky( in vec3 ro, in vec3 rd, float time )
{
    float sundot = clamp( dot(rd,kSunDir), 0.0, 1.0 );

    // base sky gradient (from ref 2 — Elevated)
    vec3 col = vec3(0.3,0.5,0.85) - rd.y*rd.y*0.5;
    col = mix( col, 0.85*vec3(0.7,0.75,0.85), pow( 1.0-max(rd.y,0.0), 4.0 ) );

    // sun disc and glow (from ref 2)
    col += 0.25*vec3(1.0,0.7,0.4)*pow( sundot, 5.0 );
    col += 0.25*vec3(1.0,0.8,0.6)*pow( sundot, 64.0 );
    col += 0.2 *vec3(1.0,0.8,0.6)*pow( sundot, 512.0 );

    // animated cloud layer
    float ct = (2500.0-ro.y)/rd.y;
    if( ct>0.0 )
    {
        vec2 uv = (ro+ct*rd).xz;
        uv += vec2(0.5, 0.3) * time * 8.0; // cloud drift
        float cl = fbm_9( uv*0.00104 );
        float dl = smoothstep(-0.2,0.6,cl);
        col = mix( col, vec3(1.0,0.95,1.0), 0.12*dl );
    }

    // horizon haze (from ref 2)
    col = mix( col, 0.68*vec3(0.4,0.65,1.0), pow( 1.0-max(rd.y,0.0), 16.0 ) );

    return col;
}

//==========================================================================================
// atmosphere (Milestone 3: aerial perspective + valley fog)
//==========================================================================================

vec3 applyAtmosphere( in vec3 col, in vec3 ro, in vec3 rd, float t, float sundot, SeasonParams sp )
{
    // --- aerial perspective (wavelength-dependent extinction, from ref 1) ---
    vec3 ext = exp2(-t*0.00025*vec3(1.0,1.5,4.0));
    col = col*ext + (1.0-ext)*sp.fogColor;

    // --- valley fog (height-based, season-driven density) ---
    float fogFloor = 380.0;
    float fogFalloff = 0.015;

    float fogIntegral;
    if( abs(rd.y) > 0.001 )
    {
        float a = sp.fogDensity * exp(-fogFalloff * max(ro.y - fogFloor, 0.0));
        float b = fogFalloff * rd.y;
        fogIntegral = a * (1.0 - exp(-b*t)) / b;
    }
    else
    {
        fogIntegral = sp.fogDensity * exp(-fogFalloff * max(ro.y - fogFloor, 0.0)) * t;
    }
    fogIntegral = clamp(fogIntegral, 0.0, 1.0);

    vec3 valleyFogCol = mix( sp.fogColor, sp.sunColor*0.5, 0.3*sundot );
    col = mix( col, valleyFogCol, fogIntegral );

    return col;
}

//==========================================================================================
// camera (shared by Image and Buffer A)
//==========================================================================================

mat3 setCamera( in vec3 ro, in vec3 ta, float cr )
{
    vec3 cw = normalize(ta-ro);
    vec3 cp = vec3(sin(cr), cos(cr),0.0);
    vec3 cu = normalize( cross(cw,cp) );
    vec3 cv = normalize( cross(cu,cw) );
    return mat3( cu, cv, cw );
}

void getCamera( float time, out vec3 ro, out vec3 rd, out mat3 ca, vec2 p )
{
    ro = vec3(0.0, 401.5, 6.0);
    vec3 ta = vec3(0.0, 403.5, -90.0 + ro.z);

    ro.x -= 80.0*sin(0.01*time);
    ta.x -= 86.0*sin(0.01*time);

    ca = setCamera( ro, ta, 0.0 );
    rd = ca * normalize( vec3(p,1.5) );
}

// quick terrain-only material albedo for GI bounce (season-aware)
vec3 getAlbedoFast( in vec2 xz, SeasonParams sp )
{
    vec2 env = terrainMap(xz);
    float h = env.x;
    vec3 nor = terrainNormal(xz);

    float hNorm = clamp( (h - kValleyFloor) / (kMaxHeight - kValleyFloor), 0.0, 1.0 );
    float slope = 1.0 - nor.y;

    // rock
    vec3 col = vec3(0.15,0.10,0.08);
    // seasonal grass
    col = mix( col, sp.groundTint*0.5, smoothstep(0.5,0.8,nor.y) );
    // seasonal forest canopy color
    float forest = (1.0 - smoothstep(0.6,0.75,hNorm)) * (1.0 - smoothstep(0.4,0.65,slope));
    col = mix( col, sp.foliageColor*0.5, forest * smoothstep(0.6,0.8,nor.y) );
    // seasonal snow
    float snow = smoothstep(sp.snowLine, sp.snowLine+0.2, hNorm) * smoothstep(0.5,0.25,slope) * sp.snowAmount;
    snow += sp.snowAmount * smoothstep(0.4,0.2,slope) * 0.5 * sp.wWinter;
    col = mix( col, vec3(0.6,0.63,0.68), clamp(snow,0.0,1.0) );

    return col;
}

