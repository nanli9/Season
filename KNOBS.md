# Knob Reference

All tunable parameters for the Four-Season Procedural Mountain shader.

---

## `#define` Knobs (top of `common.glsl`)

### GI (Global Illumination)

| Knob | Default | Description |
|------|---------|-------------|
| `GI_ENABLED` | `1` | `0` = off, `1` = one-bounce GI |
| `GI_DEBUG` | `0` | `1` = show raw GI buffer only |
| `GI_BOUNCES` | `2` | Rays per pixel per frame (1-4, more = less noise but slower) |
| `GI_RANGE` | `150.0` | Max bounce ray distance |
| `GI_STRENGTH` | `1.5` | GI contribution multiplier in final lighting |
| `GI_BLEND` | `0.08` | Temporal blend factor (lower = smoother, slower to converge) |

### Clouds

| Knob | Default | Description |
|------|---------|-------------|
| `CLOUDS_ENABLED` | `1` | `0` = off, `1` = volumetric clouds |
| `CLOUD_HEIGHT` | `900.0` | Center height of cloud layer |
| `CLOUD_STEPS` | `128` | Raymarch steps (lower = faster, less detail) |

### Precipitation (Snow + Rain)

| Knob | Default | Description |
|------|---------|-------------|
| `PRECIP_ENABLED` | `1` | `0` = off, `1` = snow/rain enabled |
| `SNOW_LAYERS` | `6` | Snow depth layers (1-8, more = denser) |
| `SNOW_DETAIL` | `12` | Snow cell sizes per layer (4-16, more = finer) |
| `SNOW_INTENSITY` | `0.7` | Snow particle brightness |
| `RAIN_LAYERS` | `4` | Rain depth layers (1-6) |
| `RAIN_DETAIL` | `10` | Rain cell sizes per layer (4-14) |
| `RAIN_INTENSITY` | `0.35` | Rain streak brightness |

### Season Control

| Knob | Default | Description |
|------|---------|-------------|
| `SEASON_CYCLE` | `60.0` | Seconds for full spring-summer-autumn-winter cycle |
| `SEASON_AUTO` | `1` | `1` = auto-animate, `0` = freeze at `SEASON_LOCK` |
| `SEASON_LOCK` | `0.5` | Fixed season phase: `0.0`=spring, `0.25`=summer, `0.5`=autumn, `0.75`=winter |

Use in-between values for transitions (e.g. `0.875` = winter-to-spring, where rain appears).

---

## Terrain Generation (`common.glsl`)

These are **hardcoded values inside functions** — edit them directly.

### Constants (line ~305)

| Constant | Value | Description |
|----------|-------|-------------|
| `kSunDir` | `vec3(-0.624695, 0.468521, -0.624695)` | Sun direction (normalized) |
| `kMaxTreeHeight` | `4.8` | Max tree ellipsoid height |
| `kMaxHeight` | `840.0` | Terrain bounding plane (must be >= highest terrain) |
| `kValleyFloor` | `300.0` | Base altitude for biome height=0 |
| `kTreeLine` | `640.0` | Altitude where trees thin out |
| `kSnowLine` | `700.0` | Base snow altitude (overridden per-season) |

### Heightfield — `terrainMap()` (line ~312)

Both `terrainMap` and `terrainMapD` must stay in sync.

| Value | Location | Effect |
|-------|----------|--------|
| `p/2000.0` | noise input scale | **Terrain scale** — smaller divisor = more peaks, larger = broader mountains |
| `vec2(1.0,-2.0)` | noise offset | **Terrain seed** — change to get a completely different landscape |
| `600.0` (first) | amplitude multiplier | **Vertical range** — height variation in world units |
| `600.0` (second) | base elevation | **Base height** — raises/lowers the whole terrain |
| `90.0` | cliff height | **Cliff band intensity** — height of the plateau step |
| `552.0, 594.0` | smoothstep range | **Cliff band location** — which elevation range gets the cliff |

---

## Season Parameters (`common.glsl`, `getSeasonParams()` line ~440)

Each parameter is a weighted blend of four per-season values:
`value = X*wSpring + Y*wSummer + Z*wAutumn + W*wWinter`

### Foliage Color (line ~452)

| Season | Color | Description |
|--------|-------|-------------|
| Spring | `vec3(0.25, 0.30, 0.05)` | Light green |
| Summer | `vec3(0.15, 0.22, 0.03)` | Dark saturated green |
| Autumn | `vec3(0.55, 0.25, 0.04)` | Orange/maple |
| Winter | `vec3(0.20, 0.15, 0.08)` | Bare brown/gray |

### Tree Height Scale (line ~458)

| Season | Scale | Effect |
|--------|-------|--------|
| Spring | `0.75` | Dense/lush canopy |
| Summer | `1.0` | Full height |
| Autumn | `0.85` | Medium |
| Winter | `0.3` | Short/bare |

### Snow (line ~461)

| Param | Spring | Summer | Autumn | Winter |
|-------|--------|--------|--------|--------|
| `snowLine` | `0.65` | `0.95` | `0.75` | `0.15` |
| `snowAmount` | `0.1` | `0.0` | `0.15` | `0.95` |

Lower `snowLine` = snow starts at lower altitude. Higher `snowAmount` = more snow coverage.

### Sun Color (line ~465)

| Season | Color | Mood |
|--------|-------|------|
| Spring | `vec3(1.0, 0.95, 0.85)` | Warm neutral |
| Summer | `vec3(1.0, 0.98, 0.92)` | Bright white |
| Autumn | `vec3(1.0, 0.80, 0.50)` | Golden/amber |
| Winter | `vec3(0.85, 0.88, 1.0)` | Cool blue |

### Fog (line ~471)

| Param | Spring | Summer | Autumn | Winter |
|-------|--------|--------|--------|--------|
| `fogDensity` | `0.0012` | `0.0004` | `0.0008` | `0.0010` |
| `fogColor` | `(0.55,0.58,0.62)` | `(0.55,0.55,0.58)` | `(0.60,0.52,0.42)` | `(0.60,0.62,0.68)` |

### Ground Tint (line ~478)

| Season | Color | Description |
|--------|-------|-------------|
| Spring | `vec3(0.10, 0.12, 0.04)` | Fresh green grass |
| Summer | `vec3(0.10, 0.10, 0.02)` | Warm green |
| Autumn | `vec3(0.15, 0.10, 0.03)` | Leaf litter |
| Winter | `vec3(0.15, 0.15, 0.14)` | Frost/gray |

---

## Tree Density & Shape (`common.glsl`, `treesMap()` line ~571)

| Value | Location | Effect |
|-------|----------|--------|
| `p.xz/2.0` | grid cell size (line ~586) | **Tree spacing** — larger divisor = sparser trees |
| `smoothstep(0.6, 0.75, hNorm)` | tree cutoff (line ~598) | **Tree line** — controls altitude where trees stop |
| `kMaxTreeHeight * (0.4+0.8*v.x)` | height (line ~601) | **Height range** — min 40%, max 120% of `kMaxTreeHeight` |
| `max(treeScale, 0.7)` | width floor (line ~602) | **Min canopy width** — keeps spring canopy wide |
| `(0.5 + 0.2*v.x + 0.3*v.y)` | base width (line ~603) | **Canopy width range** |
| `0.075` | `fbm_4(p.xz*0.075)` (line ~583) | **Biome noise frequency** — controls patchy vs uniform forest |

---

## Camera (`common.glsl`, `getCamera()` line ~743)

| Value | Effect |
|-------|--------|
| `vec3(0.0, 401.5, 6.0)` | Camera position (ro) |
| `vec3(0.0, 403.5, -90.0 + ro.z)` | Look-at target (ta) |
| `80.0*sin(0.01*time)` | Horizontal pan amplitude |
| `0.01` | Pan speed |
| `1.5` | Focal length in `vec3(p, 1.5)` — lower = wider FOV |
