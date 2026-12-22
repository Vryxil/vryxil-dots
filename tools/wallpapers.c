/*
 * Plissé · generador de fondos.
 *
 * Trazador de caminos mínimo sobre campos de distancia: luz de área, un rebote
 * difuso y materiales mate. Los fondos incluidos en share/wallpapers salen de
 * aquí, así que son originales y reproducibles.
 *
 *   gcc -O3 -ffast-math -march=native -pthread tools/wallpapers.c -lm -o /tmp/wp
 *   /tmp/wp <escena 0-8> <ancho> <alto> <muestras> salida.ppm
 */
#include <math.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct { float x, y, z; } v3;
static inline v3 V(float x, float y, float z) { return (v3){x, y, z}; }
static inline v3 add(v3 a, v3 b) { return V(a.x + b.x, a.y + b.y, a.z + b.z); }
static inline v3 sub(v3 a, v3 b) { return V(a.x - b.x, a.y - b.y, a.z - b.z); }
static inline v3 mul(v3 a, float k) { return V(a.x * k, a.y * k, a.z * k); }
static inline v3 had(v3 a, v3 b) { return V(a.x * b.x, a.y * b.y, a.z * b.z); }
static inline float dot(v3 a, v3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
static inline v3 cross(v3 a, v3 b) { return V(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x); }
static inline v3 norm(v3 a) { return mul(a, 1.f / sqrtf(dot(a, a) + 1e-20f)); }
static inline float clampf(float x, float a, float b) { return x < a ? a : x > b ? b : x; }
static inline float mixf(float a, float b, float t) { return a + (b - a) * t; }
static inline v3 mix3(v3 a, v3 b, float t) { return add(mul(a, 1 - t), mul(b, t)); }
static inline float smooth(float a, float b, float x) { x = clampf((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x); }
static inline float smin(float a, float b, float k) { float h = fmaxf(k - fabsf(a - b), 0) / k; return fminf(a, b) - h * h * k * .25f; }

/* color sRGB hexadecimal -> lineal */
static v3 hex(unsigned c) {
    float r = ((c >> 16) & 255) / 255.f, g = ((c >> 8) & 255) / 255.f, b = (c & 255) / 255.f;
    return V(powf(r, 2.2f), powf(g, 2.2f), powf(b, 2.2f));
}

typedef struct { uint32_t s; } Rng;
static inline float rnd(Rng *r) { r->s ^= r->s << 13; r->s ^= r->s >> 17; r->s ^= r->s << 5; return (r->s >> 8) * (1.f / 16777216.f); }

/* ---------- primitivas ---------- */
static inline float box2(float x, float y, float w, float h) {
    float dx = fabsf(x) - w, dy = fabsf(y) - h;
    float ox = fmaxf(dx, 0), oy = fmaxf(dy, 0);
    return sqrtf(ox * ox + oy * oy) + fminf(fmaxf(dx, dy), 0);
}
static inline float extrude(float d, float z, float h) {
    float dz = fabsf(z) - h, ox = fmaxf(d, 0), oz = fmaxf(dz, 0);
    return fminf(fmaxf(d, dz), 0) + sqrtf(ox * ox + oz * oz);
}
/* arco: rectángulo de semiancho w coronado por semicírculo; base en y=0, imposta en y=h */
static inline float arch2(float x, float y, float w, float h) {
    float a = sqrtf(x * x + (y - h) * (y - h)) - w;
    float b = box2(x, y - h * .5f, w, h * .5f);
    return y > h ? a : fminf(b, a);
}
static inline float roundbox(v3 p, v3 b, float r) {
    float x = fabsf(p.x) - b.x + r, y = fabsf(p.y) - b.y + r, z = fabsf(p.z) - b.z + r;
    float ox = fmaxf(x, 0), oy = fmaxf(y, 0), oz = fmaxf(z, 0);
    return sqrtf(ox * ox + oy * oy + oz * oz) + fminf(fmaxf(x, fmaxf(y, z)), 0) - r;
}

/* ---------- escenas ---------- */
typedef struct {
    v3 cam, look; float fov;
    v3 lpos; float lrad; v3 lcol;   /* luz de área esférica */
    v3 sky, ground;                 /* ambiente */
    float fog; v3 fogc; float exposure;
} Scene;
static int SC; static Scene S;

typedef struct { float d; int m; } Hit;
static inline Hit U(Hit a, float d, int m) { return d < a.d ? (Hit){d, m} : a; }

/* perfil de tela plisada: onda asimétrica con cresta marcada */
static inline float pleat(float x, float sharp) {
    float s = sinf(x), t = sinf(x + .55f * s);
    return t * (1 - sharp) + sharp * (1 - 2 * fabsf(sinf(x * .5f + .4f * s)));
}

static Hit map(v3 p) {
    Hit h = {1e9f, 0};
    switch (SC) {
    case 0: { /* Arcada: arcos concéntricos de yeso que se alejan */
        h = U(h, p.y, 1);
        for (int i = 0; i < 6; i++) {
            float z = p.z - i * 1.15f, w = 2.75f - i * .40f, hh = 2.15f - i * .13f;
            float wall = extrude(-(arch2(p.x - i * .10f, p.y, w, hh) - .04f), z, .30f) - .035f;
            h = U(h, wall, 2 + i);
        }
        h = U(h, sqrtf((p.x - .55f) * (p.x - .55f) + (p.y - .42f) * (p.y - .42f) + (p.z - 1.75f) * (p.z - 1.75f)) - .42f, 9);
        h = U(h, 8.2f - p.z, 10);
        break; }
    case 1: { /* Plisado: seda malva en diagonal */
        float u = p.x * .94f + p.y * .34f, v = -p.x * .34f + p.y * .94f;
        float amp = .17f + .07f * sinf(v * .55f + .8f);
        float f = amp * pleat(u * 5.6f + .9f * sinf(v * .62f) + .30f * sinf(v * 1.5f + u * .4f), .28f) + .30f * sinf(v * .8f - u * .5f);
        h.d = (f - p.z) * .42f; h.m = 11;
        break; }
    case 2: { /* Duna: papel ondulado en capas */
        for (int i = 0; i < 8; i++) {
            float y = 1.75f - i * .52f + .34f * sinf(p.x * (.55f + i * .045f) + i * 1.27f) + .10f * sinf(p.x * 1.55f + i * 2.4f);
            float d = (p.y - y) * .82f, z = p.z + i * .27f;
            h = U(h, extrude(d, z, .012f) - .012f, 20 + i);
        }
        h = U(h, .35f - p.z, 28);
        break; }
    case 3: { /* Nocturno: una luna tras el arco */
        h = U(h, p.y, 31);
        float wall = extrude(-(arch2(p.x, p.y, 1.62f, 2.05f)), p.z, .55f) - .03f;
        h = U(h, wall, 30);
        for (int i = 0; i < 4; i++) h = U(h, roundbox(sub(p, V(0, .09f + i * .18f, 1.35f + i * .42f)), V(3.2f, .10f, .30f), .025f), 32);
        v3 q = sub(p, V(.36f, 2.42f, 4.6f)); h = U(h, sqrtf(dot(q, q)) - .98f, 33);
        h = U(h, 7.5f - p.z, 34);
        break; }
    case 4: { /* Cerámica: bodegón de estudio */
        float back = 3.1f - p.z, fl = p.y; h = U(h, smin(fl, back, 2.4f), 40);
        h = U(h, roundbox(sub(p, V(-1.25f, .55f, .55f)), V(.86f, .55f, .70f), .03f), 41);
        h = U(h, roundbox(sub(p, V(1.42f, .27f, .15f)), V(1.05f, .27f, .72f), .03f), 42);
        { /* jarrón torneado */
            float r = sqrtf((p.x + 1.25f) * (p.x + 1.25f) + (p.z - .55f) * (p.z - .55f)), y = p.y - 1.10f;
            float prof = .20f + .34f * expf(-(y - .58f) * (y - .58f) * 4.6f) + .10f * smooth(1.32f, 1.62f, y) - .05f * smooth(.15f, 0.f, y);
            float rib = .012f * cosf(atan2f(p.z - .55f, p.x + 1.25f) * 26);
            float d = fmaxf((r - prof - rib) * .62f, fmaxf(-y, y - 1.62f));
            d = fmaxf(d, -(fmaxf(r - .20f, 1.30f - y)));
            h = U(h, d - .012f, 43); }
        { v3 q = sub(p, V(1.02f, .98f, .12f)); h = U(h, sqrtf(dot(q, q)) - .44f, 44); }
        { /* arco macizo de pie */
            float a = arch2(p.x - 2.02f, p.y - .54f, .42f, .72f), b = arch2(p.x - 2.02f, p.y - .54f, .20f, .72f);
            h = U(h, extrude(fmaxf(a, -b), p.z - .28f, .15f) - .02f, 45); }
        break; }
    case 5: { /* Velo: tela oscura colgada, pliegues verticales */
        float s = .5f + .5f * smooth(-3.f, 3.f, p.y);
        float f = .17f * pleat(p.x * 5.2f + .55f * sinf(p.y * .5f) + .8f * sinf(p.x * .9f), .20f) * (.55f + .6f * s) + .28f * sinf(p.x * .7f + p.y * .30f);
        h.d = (f - p.z) * .48f; h.m = 50;
        break; }
    case 6: { /* Escalinata lavanda */
        h = U(h, p.y, 60);
        for (int i = 0; i < 9; i++) h = U(h, roundbox(sub(p, V(1.65f, .13f + i * .26f, .6f + i * .46f)), V(1.35f, .14f, .27f), .02f), 61);
        h = U(h, roundbox(sub(p, V(1.65f, 1.2f, 6.2f)), V(1.35f, 1.2f, 1.35f), .02f), 61);
        { float w = extrude(-(fminf(arch2(p.x - 1.65f, p.y - 2.36f, .84f, 1.05f), 1e3f)), p.z - 6.6f, .28f);
          w = fmaxf(w, box2(p.x - 1.65f, p.y - 3.4f, 2.0f, 2.4f)); h = U(h, w - .02f, 62); }
        { float w = extrude(-(arch2(p.x + 1.85f, p.y, 1.12f, 1.85f)), p.z - 3.4f, .34f);
          w = fmaxf(w, box2(p.x + 1.85f, p.y - 1.9f, 1.75f, 2.35f)); h = U(h, w - .02f, 63); }
        { v3 q = sub(p, V(-1.62f, .56f, 2.35f)); h = U(h, sqrtf(dot(q, q)) - .56f, 64); }
        h = U(h, 9.5f - p.z, 65);
        break; }
    case 7: { /* Abanico: varillas radiales, medio disco plisado */
        h = U(h, .02f - p.z + .55f, 70);
        for (int k = 0; k < 2; k++) {
            float cx = k ? 1.55f : -1.75f, cy = k ? -1.85f : -1.70f, R = k ? 2.95f : 2.35f, zz = k ? -.10f : .22f;
            float x = p.x - cx, y = p.y - cy, r = sqrtf(x * x + y * y), a = atan2f(y, x);
            float f = .13f * asinf(sinf(a * (k ? 34 : 30))) / 1.5708f * smooth(.0f, 1.4f, r);
            float d = fmaxf(fabsf(p.z - zz - f) - .012f, fmaxf(r - R, -y));
            h = U(h, d * .50f, 71 + k);
        }
        break; }
    default: { /* Cuarzo: guijarros apilados de noche */
        float back = 4.2f - p.z; h = U(h, smin(p.y, back, 3.f), 80);
        struct { float x, y, z, a, b, c; int m; } st[] = {
            {.0f, .46f, .8f, 1.55f, .46f, 1.05f, 81}, {-.18f, 1.22f, .78f, 1.12f, .34f, .82f, 82},
            {.10f, 1.80f, .8f, .78f, .27f, .62f, 83}, {-.02f, 2.36f, .8f, .33f, .33f, .33f, 84}, {2.55f, .34f, .1f, .62f, .34f, .5f, 82}, {-2.65f, .24f, -.1f, .44f, .24f, .36f, 83}};
        for (int i = 0; i < 6; i++) {
            v3 q = V((p.x - st[i].x) / st[i].a, (p.y - st[i].y) / st[i].b, (p.z - st[i].z) / st[i].c);
            float k = sqrtf(dot(q, q)), mn = fminf(st[i].a, fminf(st[i].b, st[i].c));
            h = U(h, (k - 1) * mn * .9f, st[i].m);
        }
        break; }
    }
    return h;
}

static v3 albedo(int m, v3 p) {
    if (SC == 0) { static const unsigned c[] = {0xead9cf, 0xe6cdc4, 0xe0beb6, 0xd8b0ab, 0xcfa3a3, 0xc4979d};
        if (m == 1) return hex(0xe3d1c6); if (m == 9) return hex(0xf0e4d4); if (m == 10) return hex(0xf1dcc6); return hex(c[clampf(m - 2, 0, 5) == m - 2 ? m - 2 : 5]); }
    if (SC == 1) return mix3(hex(0xb796a6), hex(0xdcbfc0), smooth(-2.5f, 2.5f, p.x + p.y * .4f));
    if (SC == 2) { static const unsigned c[] = {0xf2e9de, 0xecdccd, 0xe8cfc0, 0xddbcb4, 0xc9a3a8, 0xa98a9b, 0x7f6b83, 0x51485f};
        if (m == 28) return hex(0xf4eee6); return hex(c[m - 20]); }
    if (SC == 3) { if (m == 33) return hex(0xf6e6d6); if (m == 34) return hex(0x54424f); if (m == 32) return hex(0x4a3b44); if (m == 31) return hex(0x3a3036); return hex(0x40343c); }
    if (SC == 4) { switch (m) { case 41: return hex(0xe5d8c9); case 42: return hex(0xd7b8b0); case 43: return hex(0xf3ebe0); case 44: return hex(0xb98d8f); case 45: return hex(0xc8b08f); default: return hex(0xe9dfd4); } }
    if (SC == 5) return mix3(hex(0x3b2b37), hex(0x60465a), smooth(-3, 3.5f, p.x));
    if (SC == 6) { switch (m) { case 61: return hex(0xd5cbe0); case 62: return hex(0xc4b6d6); case 63: return hex(0xe3d5dc); case 64: return hex(0xf0dfd0); case 65: return hex(0xcdc3dc); default: return hex(0xd9cfe0); } }
    if (SC == 7) { if (m == 71) return hex(0xe2c1b9); if (m == 72) return hex(0xb8a2b6); return hex(0xefe6dc); }
    switch (m) { case 81: return hex(0x5b5458); case 82: return hex(0x8d6f78); case 83: return hex(0xb5a08f); case 84: return hex(0xeadfd3); default: return hex(0x37343a); }
}

static void setup(void) {
    S.fog = 0; S.fogc = V(0, 0, 0); S.exposure = 1;
    switch (SC) {
    case 0: S = (Scene){V(-.55f, 1.55f, -5.6f), V(.25f, 1.75f, 2), 1.55f, V(-7.5f, 8.5f, -6), 1.7f, mul(hex(0xfff0dc), 3.6f), mul(hex(0xf4dcd8), .62f), mul(hex(0xd8b4a8), .3f), .0f, V(0, 0, 0), 0.60f}; break;
    case 1: S = (Scene){V(0, 0, -6), V(0, 0, 0), 1.9f, V(-9, 6, -4.2f), 1.4f, mul(hex(0xffeee2), 3.3f), mul(hex(0xcdb6d2), .42f), mul(hex(0x8d6a80), .3f), 0, V(0, 0, 0), 0.80f}; break;
    case 2: S = (Scene){V(0, .1f, -7), V(0, .1f, 0), 2.0f, V(-5, 8, -7), 1.5f, mul(hex(0xfff3e6), 3.0f), mul(hex(0xf3e2e2), .55f), mul(hex(0xd8c0c0), .3f), 0, V(0, 0, 0), 0.62f}; break;
    case 3: S = (Scene){V(-.35f, 1.35f, -6.2f), V(.08f, 1.95f, 2), 1.75f, V(-4.2f, 6.2f, 2.6f), .9f, mul(hex(0xffd9bf), 1.5f), mul(hex(0x6a5570), .34f), mul(hex(0x3d2f3c), .1f), 0, V(0, 0, 0), 1.90f}; break;
    case 4: S = (Scene){V(.1f, 1.75f, -7), V(.25f, 1.32f, 0), 2.05f, V(-6.5f, 7.5f, -4.5f), 1.6f, mul(hex(0xfff0de), 3.2f), mul(hex(0xefe3e0), .5f), mul(hex(0xd8c4b4), .25f), 0, V(0, 0, 0), 0.60f}; break;
    case 5: S = (Scene){V(0, 0, -6), V(0, 0, 0), 1.75f, V(-6.5f, 6.5f, -6.5f), 1.1f, mul(hex(0xffd9cc), 3.4f), mul(hex(0x6e5a78), .34f), mul(hex(0x3a2a38), .1f), 0, V(0, 0, 0), .58f}; break;
    case 6: S = (Scene){V(-.6f, 2.0f, -7.2f), V(.12f, 2.1f, 2), 1.75f, V(-7, 9, -5), 1.6f, mul(hex(0xffeada), 3.3f), mul(hex(0xcfc4ea), .62f), mul(hex(0xb8a8cc), .3f), 0, V(0, 0, 0), 0.52f}; break;
    case 7: S = (Scene){V(0, 0, -6.5f), V(0, 0, 0), 2.05f, V(-6, 7, -5.2f), 1.2f, mul(hex(0xfff1e2), 3.1f), mul(hex(0xeadfe6), .52f), mul(hex(0xccb4b4), .3f), 0, V(0, 0, 0), 0.62f}; break;
    default: S = (Scene){V(.2f, 1.7f, -7), V(.05f, 1.35f, 0), 2.1f, V(-5.5f, 6.8f, -2.6f), 1.2f, mul(hex(0xffe0cc), 2.6f), mul(hex(0x7d7088), .20f), mul(hex(0x4a3f48), .1f), 0, V(0, 0, 0), 1.0f}; break;
    }
}

static float march(v3 o, v3 d, float tmax, int *m) {
    float t = .004f;
    for (int i = 0; i < 220 && t < tmax; i++) {
        Hit h = map(add(o, mul(d, t)));
        if (h.d < .00055f * (1 + t)) { *m = h.m; return t; }
        t += h.d;
    }
    *m = 0; return -1;
}
static v3 normal(v3 p) {
    const float e = .0011f;
    float a = map(V(p.x + e, p.y - e, p.z - e)).d, b = map(V(p.x - e, p.y - e, p.z + e)).d;
    float c = map(V(p.x - e, p.y + e, p.z - e)).d, d = map(V(p.x + e, p.y + e, p.z + e)).d;
    return norm(V(a - b - c + d, -a - b + c + d, -a + b - c + d));
}
static v3 cosdir(v3 n, Rng *r) {
    float u = rnd(r) * 6.2831853f, z = 2 * rnd(r) - 1, s = sqrtf(fmaxf(0, 1 - z * z));
    return norm(add(n, V(s * cosf(u), s * sinf(u), z)));
}
static v3 ambient(v3 d) { return mix3(S.ground, S.sky, .5f + .5f * d.y); }

typedef struct { v3 a, n; float z; } Guide;
static v3 trace(v3 o, v3 d, Rng *r, Guide *g) {
    v3 L = V(0, 0, 0), T = V(1, 1, 1);
    for (int b = 0; b < 3; b++) {
        int m; float t = march(o, d, 40, &m);
        if (t < 0) { if (!b) g->a = V(1, 1, 1), g->n = V(0, 0, 0), g->z = 40; return add(L, had(T, ambient(d))); }
        v3 p = add(o, mul(d, t)), n = normal(p); if (dot(n, d) > 0) n = mul(n, -1);
        v3 a = albedo(m, p);
        if (!b) g->a = a, g->n = n, g->z = t;
        if (SC == 3 && m == 33) L = add(L, had(T, mul(hex(0xffe3cc), .42f)));   /* la luna emite un poco */
        /* luz de área */
        v3 j; do { j = V(2 * rnd(r) - 1, 2 * rnd(r) - 1, 2 * rnd(r) - 1); } while (dot(j, j) > 1);
        v3 lp = add(S.lpos, mul(j, S.lrad)), l = norm(sub(lp, p));
        float nl = dot(n, l);
        if (nl > 0) { int mm; v3 so = add(p, mul(n, .004f));
            if (march(so, l, 24, &mm) < 0) {
                v3 hv = norm(sub(l, d)); float sheen = powf(1 - fmaxf(0, -dot(n, d)), 4) * .16f + powf(fmaxf(0, dot(n, hv)), 26) * .05f;
                L = add(L, had(T, had(S.lcol, add(mul(a, nl * .78f), V(sheen * nl, sheen * nl, sheen * nl)))));
            } }
        T = had(T, a); o = add(p, mul(n, .004f)); d = cosdir(n, r);
    }
    return add(L, mul(had(T, ambient(d)), .55f));
}

static int W, H, SPP; static float *buf; static Guide *gd;
static pthread_mutex_t mu = PTHREAD_MUTEX_INITIALIZER; static int row;
static void *work(void *arg) {
    (void)arg;
    v3 f = norm(sub(S.look, S.cam)), rt = norm(cross(V(0, 1, 0), f)), up = cross(f, rt);
    for (;;) {
        pthread_mutex_lock(&mu); int y = row++; pthread_mutex_unlock(&mu);
        if (y >= H) return NULL;
        for (int x = 0; x < W; x++) {
            Rng r = {(uint32_t)(x * 1973 + y * 9277 + 26699) | 1}; for (int k = 0; k < 6; k++) rnd(&r);
            v3 c = V(0, 0, 0); Guide ga = {{0, 0, 0}, {0, 0, 0}, 0}; int n = (int)(sqrtf((float)SPP) + .5f);
            for (int i = 0; i < n * n; i++) {
                float px = (x + (i % n + rnd(&r)) / n - W * .5f) / H, py = -(y + (i / n + rnd(&r)) / n - H * .5f) / H;
                v3 d = norm(add(mul(f, S.fov), add(mul(rt, px), mul(up, py))));
                Guide g; v3 s = trace(S.cam, d, &r, &g); ga.a = add(ga.a, g.a); ga.n = add(ga.n, g.n); ga.z += g.z;
                s = V(fminf(s.x, 6), fminf(s.y, 6), fminf(s.z, 6)); c = add(c, s);
            }
            c = mul(c, S.exposure / (n * n)); { float q = 1.f / (n * n); ga.a = mul(ga.a, q); ga.n = mul(ga.n, q); ga.z *= q; gd[y * W + x] = ga; }
            buf[(y * W + x) * 3] = c.x; buf[(y * W + x) * 3 + 1] = c.y; buf[(y * W + x) * 3 + 2] = c.z;
        }
    }
}

/* curva fílmica suave: conserva los medios tonos y dobla las luces */
static float tone(float x) { x = fmaxf(0, x); return powf(clampf(1.045f * (1 - expf(-1.28f * x)), 0, 1), 1 / 2.2f); }

/*
 * Limpieza de ruido: filtro à-trous sobre la irradiancia (color / albedo),
 * guiado por normal y profundidad. El dibujo y los bordes quedan intactos.
 */
static float *tmpb; static int stepw; static float sigl;
static void *filter(void *arg) {
    (void)arg; static const float K[3] = {.375f, .25f, .0625f};
    for (;;) {
        pthread_mutex_lock(&mu); int y = row++; pthread_mutex_unlock(&mu);
        if (y >= H) return NULL;
        for (int x = 0; x < W; x++) {
            int i = y * W + x; float *c = buf + i * 3, s[3] = {0, 0, 0}, w = 0, lc = 0, lw = 0;
            /* referencia: media 5x5 con la misma normal, para no perpetuar motas sueltas */
            for (int v = -2; v <= 2; v++) for (int u = -2; u <= 2; u++) {
                int xx = x + u, yy = y + v; if (xx < 0 || yy < 0 || xx >= W || yy >= H) continue;
                int j = yy * W + xx; v3 dn = sub(gd[i].n, gd[j].n); float g = expf(-dot(dn, dn) * 22) + 1e-4f;
                lc += g * (buf[j * 3] + buf[j * 3 + 1] + buf[j * 3 + 2]); lw += g;
            }
            lc /= lw;
            for (int v = -2; v <= 2; v++) for (int u = -2; u <= 2; u++) {
                int xx = x + u * stepw, yy = y + v * stepw; if (xx < 0 || yy < 0 || xx >= W || yy >= H) continue;
                int j = yy * W + xx; float *q = buf + j * 3, dl = (q[0] + q[1] + q[2] - lc) / (.10f + lc * sigl);
                v3 dn = sub(gd[i].n, gd[j].n); float dz = (gd[i].z - gd[j].z) / (.03f + .012f * stepw);
                float g = K[abs(u)] * K[abs(v)] * expf(-dl * dl - dot(dn, dn) * 22 - dz * dz * .25f);
                w += g; for (int k = 0; k < 3; k++) s[k] += q[k] * g;
            }
            for (int k = 0; k < 3; k++) tmpb[i * 3 + k] = s[k] / w;
        }
    }
}
static void denoise(int nt) {
    pthread_t th[64]; tmpb = malloc(sizeof(float) * W * H * 3);
    for (int i = 0; i < W * H; i++) { float *c = buf + i * 3; v3 a = gd[i].a; c[0] /= a.x + 1e-3f; c[1] /= a.y + 1e-3f; c[2] /= a.z + 1e-3f; }
    for (int p = 0; p < 5; p++) {
        stepw = 1 << p; sigl = .85f / (1 + p * .75f); row = 0;
        for (int i = 0; i < nt; i++) pthread_create(&th[i], NULL, filter, NULL);
        for (int i = 0; i < nt; i++) pthread_join(th[i], NULL);
        float *t = buf; buf = tmpb; tmpb = t;
    }
    for (int i = 0; i < W * H; i++) { float *c = buf + i * 3; v3 a = gd[i].a; c[0] *= a.x + 1e-3f; c[1] *= a.y + 1e-3f; c[2] *= a.z + 1e-3f; }
    free(tmpb);
}

int main(int c, char **a) {
    if (c < 6) { fprintf(stderr, "uso: %s escena ancho alto muestras salida.ppm\n", a[0]); return 2; }
    SC = atoi(a[1]); W = atoi(a[2]); H = atoi(a[3]); SPP = atoi(a[4]);
    buf = malloc(sizeof(float) * W * H * 3); gd = malloc(sizeof(Guide) * W * H); setup();
    int nt = c > 6 ? atoi(a[6]) : 4; pthread_t th[64];
    for (int i = 0; i < nt; i++) pthread_create(&th[i], NULL, work, NULL);
    for (int i = 0; i < nt; i++) pthread_join(th[i], NULL);
    denoise(nt);
    FILE *f = fopen(a[5], "wb"); if (!f) { perror(a[5]); return 1; }
    fprintf(f, "P6\n%d %d\n255\n", W, H); Rng r = {12345};
    for (int i = 0; i < W * H; i++) { float g = (rnd(&r) + rnd(&r) - 1) * .011f;
        for (int k = 0; k < 3; k++) fputc((int)(clampf(tone(buf[i * 3 + k]) + g, 0, 1) * 255 + .5f), f); }
    fclose(f); return 0;
}
