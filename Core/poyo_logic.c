#include "poyo_logic.h"
#include <stdio.h>
#include <string.h>

// ---- Digests (FIPS 180-4) ------------------------------------------------
static const uint64_t K[80] = {
    0x428a2f98d728ae22, 0x7137449123ef65cd, 0xb5c0fbcfec4d3b2f, 0xe9b5dba58189dbbc, 0x3956c25bf348b538, 0x59f111f1b605d019,
    0x923f82a4af194f9b, 0xab1c5ed5da6d8118, 0xd807aa98a3030242, 0x12835b0145706fbe, 0x243185be4ee4b28c, 0x550c7dc3d5ffb4e2,
    0x72be5d74f27b896f, 0x80deb1fe3b1696b1, 0x9bdc06a725c71235, 0xc19bf174cf692694, 0xe49b69c19ef14ad2, 0xefbe4786384f25e3,
    0x0fc19dc68b8cd5b5, 0x240ca1cc77ac9c65, 0x2de92c6f592b0275, 0x4a7484aa6ea6e483, 0x5cb0a9dcbd41fbd4, 0x76f988da831153b5,
    0x983e5152ee66dfab, 0xa831c66d2db43210, 0xb00327c898fb213f, 0xbf597fc7beef0ee4, 0xc6e00bf33da88fc2, 0xd5a79147930aa725,
    0x06ca6351e003826f, 0x142929670a0e6e70, 0x27b70a8546d22ffc, 0x2e1b21385c26c926, 0x4d2c6dfc5ac42aed, 0x53380d139d95b3df,
    0x650a73548baf63de, 0x766a0abb3c77b2a8, 0x81c2c92e47edaee6, 0x92722c851482353b, 0xa2bfe8a14cf10364, 0xa81a664bbc423001,
    0xc24b8b70d0f89791, 0xc76c51a30654be30, 0xd192e819d6ef5218, 0xd69906245565a910, 0xf40e35855771202a, 0x106aa07032bbd1b8,
    0x19a4c116b8d2d0c8, 0x1e376c085141ab53, 0x2748774cdf8eeb99, 0x34b0bcb5e19b48a8, 0x391c0cb3c5c95a63, 0x4ed8aa4ae3418acb,
    0x5b9cca4f7763e373, 0x682e6ff3d6b2b8a3, 0x748f82ee5defb2fc, 0x78a5636f43172f60, 0x84c87814a1f0ab72, 0x8cc702081a6439ec,
    0x90befffa23631e28, 0xa4506cebde82bde9, 0xbef9a3f7b2c67915, 0xc67178f2e372532b, 0xca273eceea26619c, 0xd186b8c721c0c207,
    0xeada7dd6cde0eb1e, 0xf57d4f7fee6ed178, 0x06f067aa72176fba, 0x0a637dc5a2c898a6, 0x113f9804bef90dae, 0x1b710b35131c471b,
    0x28db77f523047d84, 0x32caab7b40c72493, 0x3c9ebe0a15c9bebc, 0x431d67c49c100d4c, 0x4cc5d4becb3e42b6, 0x597f299cfc657e2a,
    0x5fcb6fab3ad6faec, 0x6c44198c4a475817};

static uint64_t ror64(uint64_t x, int n) { return x >> n | x << (64 - n); }
static uint32_t ror32(uint32_t x, int n) { return x >> n | x << (32 - n); }

static void block512(uint64_t h[8], const uint8_t *p) {
    uint64_t w[80], v[8];
    for (int i = 0; i < 16; i++) { w[i] = 0; for (int j = 0; j < 8; j++) w[i] = w[i] << 8 | p[i * 8 + j]; }
    for (int i = 16; i < 80; i++)
        w[i] = w[i - 16] + (ror64(w[i - 15], 1) ^ ror64(w[i - 15], 8) ^ w[i - 15] >> 7) + w[i - 7]
             + (ror64(w[i - 2], 19) ^ ror64(w[i - 2], 61) ^ w[i - 2] >> 6);
    memcpy(v, h, sizeof v);
    for (int i = 0; i < 80; i++) {
        uint64_t a = v[7] + (ror64(v[4], 14) ^ ror64(v[4], 18) ^ ror64(v[4], 41)) + ((v[4] & v[5]) ^ (~v[4] & v[6])) + K[i] + w[i];
        uint64_t b = (ror64(v[0], 28) ^ ror64(v[0], 34) ^ ror64(v[0], 39)) + ((v[0] & v[1]) ^ (v[0] & v[2]) ^ (v[1] & v[2]));
        memmove(v + 1, v, 7 * sizeof *v);
        v[4] += a; v[0] = a + b;
    }
    for (int i = 0; i < 8; i++) h[i] += v[i];
}

// The 32-bit round constants are the upper halves of the first 64 of the 64-bit ones.
static void block256(uint32_t h[8], const uint8_t *p) {
    uint32_t w[64], v[8];
    for (int i = 0; i < 16; i++) w[i] = (uint32_t)p[i * 4] << 24 | (uint32_t)p[i * 4 + 1] << 16 | (uint32_t)p[i * 4 + 2] << 8 | p[i * 4 + 3];
    for (int i = 16; i < 64; i++)
        w[i] = w[i - 16] + (ror32(w[i - 15], 7) ^ ror32(w[i - 15], 18) ^ w[i - 15] >> 3) + w[i - 7]
             + (ror32(w[i - 2], 17) ^ ror32(w[i - 2], 19) ^ w[i - 2] >> 10);
    memcpy(v, h, sizeof v);
    for (int i = 0; i < 64; i++) {
        uint32_t a = v[7] + (ror32(v[4], 6) ^ ror32(v[4], 11) ^ ror32(v[4], 25)) + ((v[4] & v[5]) ^ (~v[4] & v[6])) + (uint32_t)(K[i] >> 32) + w[i];
        uint32_t b = (ror32(v[0], 2) ^ ror32(v[0], 13) ^ ror32(v[0], 22)) + ((v[0] & v[1]) ^ (v[0] & v[2]) ^ (v[1] & v[2]));
        memmove(v + 1, v, 7 * sizeof *v);
        v[4] += a; v[0] = a + b;
    }
    for (int i = 0; i < 8; i++) h[i] += v[i];
}

// Copies the unprocessed tail plus padding into buf; returns how many bytes of buf to process.
static size_t pad(uint8_t *buf, const uint8_t *tail, size_t left, size_t block, size_t len) {
    size_t total = left + 1 + block / 8 <= block ? block : 2 * block;
    memset(buf, 0, total);
    if (left) memcpy(buf, tail, left);
    buf[left] = 0x80;
    for (int i = 0; i < 8; i++) buf[total - 1 - i] = (uint8_t)((uint64_t)len * 8 >> 8 * i);
    return total;
}

void poyo_sha256(const void *data, size_t len, uint8_t out[32]) {
    uint32_t h[8] = {0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19};
    const uint8_t *p = data;
    size_t left = len;
    uint8_t buf[128];
    for (; left >= 64; p += 64, left -= 64) block256(h, p);
    size_t n = pad(buf, p, left, 64, len);
    for (size_t i = 0; i < n; i += 64) block256(h, buf + i);
    for (int i = 0; i < 32; i++) out[i] = (uint8_t)(h[i / 4] >> (24 - 8 * (i % 4)));
}

void poyo_sha512(const void *data, size_t len, uint8_t out[64]) {
    uint64_t h[8] = {0x6a09e667f3bcc908, 0xbb67ae8584caa73b, 0x3c6ef372fe94f82b, 0xa54ff53a5f1d36f1,
                     0x510e527fade682d1, 0x9b05688c2b3e6c1f, 0x1f83d9abfb41bd6b, 0x5be0cd19137e2179};
    const uint8_t *p = data;
    size_t left = len;
    uint8_t buf[256];
    for (; left >= 128; p += 128, left -= 128) block512(h, p);
    size_t n = pad(buf, p, left, 128, len);
    for (size_t i = 0; i < n; i += 128) block512(h, buf + i);
    for (int i = 0; i < 64; i++) out[i] = (uint8_t)(h[i / 8] >> (56 - 8 * (i % 8)));
}

void poyo_hash_prefix(const char *text, int chars, char *out) {
    uint8_t d[32];
    poyo_sha256(text, strlen(text), d);
    if (chars < 1) chars = 1;
    if (chars > 64) chars = 64;
    for (int i = 0; i < chars; i++) out[i] = "0123456789abcdef"[i % 2 ? d[i / 2] & 15 : d[i / 2] >> 4];
    out[chars] = 0;
}

void poyo_public_id(const char *private_id, char out[65]) {
    poyo_hash_prefix(private_id, 64, out);
    for (int i = 1; i < 5000; i++) poyo_hash_prefix(out, 64, out); // digests before it writes
}

// ---- Proof of work -------------------------------------------------------
int poyo_leading_zero_bits(const uint8_t *b, size_t len) {
    int n = 0;
    for (size_t i = 0; i < len; i++) {
        if (!b[i]) { n += 8; continue; }
        for (int bit = 0x80; !(b[i] & bit); bit >>= 1) n++;
        break;
    }
    return n;
}

bool poyo_solve_puzzle(const uint8_t challenge[16], int difficulty, uint8_t solution[4]) {
    // The service guarantees an answer below 10 * 2^difficulty. A larger difficulty than this would only burn battery.
    if (difficulty < 0 || difficulty > 22) return false;
    uint8_t msg[20], digest[64];
    memcpy(msg + 4, challenge, 16);
    uint32_t limit = 10u << difficulty;
    for (uint32_t i = 0; i < limit; i++) {
        for (int j = 0; j < 4; j++) msg[j] = (uint8_t)(i >> 8 * j);
        poyo_sha512(msg, sizeof msg, digest);
        if (poyo_leading_zero_bits(digest, sizeof digest) >= difficulty) { memcpy(solution, msg, 4); return true; }
    }
    return false;
}

// ---- Segment scheduler ---------------------------------------------------
enum { MAX_TRIES = 3 };
static const double kLead = 0.05;       // a timer may fire slightly early
static const double kLanding = 0.75;    // players seek to a key frame, which can lie a little before the target
static const double kSeekWait = 1.0;    // time to let a requested seek take effect
static const double kTailIgnored = 0.8; // no new button for a segment that is almost over
static const double kUndoSlack = 2.0;   // the undo seek may also land early
static const double kUndoWait = 3.0;

void poyo_sched_init(poyo_sched *s, poyo_segment *seg, int count, bool auto_hide, double button_seconds) {
    memset(s, 0, sizeof *s);
    s->seg = seg; s->count = count; s->auto_hide = auto_hide; s->button_seconds = button_seconds > 0 ? button_seconds : 4;
    s->button = -1; s->skip_to = -1;
    for (int i = 0; i < count; i++) seg[i].shown_at = -1;
}

void poyo_sched_replace(poyo_sched *s, poyo_segment *seg, int count, bool auto_hide, double button_seconds) {
    poyo_sched old = *s;
    poyo_sched_init(s, seg, count, auto_hide, button_seconds);
    s->started = old.started; s->landed = old.landed; s->tries = old.tries; s->highlight_until = old.highlight_until;
    s->skip_point = old.skip_point; s->skip_from = old.skip_from; s->skip_position = old.skip_position; s->skip_to = old.skip_to; s->skip_at = old.skip_at;
    s->undo_point = old.undo_point; s->undo_armed = old.undo_armed; s->undo_from = old.undo_from; s->undo_to = old.undo_to; s->undo_deadline = old.undo_deadline;
}

static double end_of(const poyo_segment *g, double duration) { return g->end < duration ? g->end : duration; }
static bool automatic(const poyo_segment *g) {
    return !g->point && g->end > g->start && (g->mode == POYO_SEG_AUTO || (g->mode == POYO_SEG_ONCE && !g->spent));
}
static bool skippable(const poyo_segment *g) { return !g->point && g->end > g->start && g->mode >= POYO_SEG_BUTTON; }
static bool covers(const poyo_segment *g, double t, double duration) { return g->start - kLead <= t && t < end_of(g, duration); }

// Follows overlapping and touching automatic segments so that they are skipped in one seek.
static double chain_end(const poyo_sched *s, double target, double duration) {
    for (bool grew = true; grew;) {
        grew = false;
        for (int i = 0; i < s->count; i++) {
            const poyo_segment *g = &s->seg[i];
            if (automatic(g) && g->start <= target + kLead && end_of(g, duration) > target) { target = end_of(g, duration); grew = true; }
        }
    }
    return target;
}

static void remember(poyo_sched *s, bool point, double from, double position, double to, double now) {
    s->skip_point = point; s->tries = 0;
    s->skip_from = from; s->skip_position = position; s->skip_to = to; s->skip_at = now;
    s->landed = false; s->button = -1;
}

static double seconds_until(double boundary, double t, double rate) { return (boundary - t) / rate; }
static void sooner(double *wake, double candidate) { if (candidate > 0 && (*wake < 0 || candidate < *wake)) *wake = candidate; }

poyo_step poyo_sched_step(poyo_sched *s, double t, double duration, double rate, double now) {
    poyo_step r = {.seek = -1, .range_start = -1, .button = -1, .highlight = -1, .wake = -1};
    if (!(t >= 0) || !(duration > 0) || !s->count) return r;
    if (!(rate > 0)) rate = 1;

    bool undo = false;
    if (s->undo_to > s->undo_from) {
        bool back = t >= s->undo_from - kUndoSlack && t < (s->undo_point ? s->undo_from + kUndoSlack : s->undo_to);
        if (back && s->undo_point) s->undo_from = s->undo_to = 0;
        else if (back) { undo = true; s->undo_armed = false; }
        else if (!s->undo_armed || now > s->undo_deadline) s->undo_from = s->undo_to = 0;
        else undo = true; // the seek back has not arrived yet
    }

    for (int i = 0; i < s->count; i++) {
        poyo_segment *g = &s->seg[i];
        if (!g->point) { if (!covers(g, t, duration)) g->shown_at = -1; continue; }
        if (g->mode < POYO_SEG_BUTTON || g->start <= t || g->start > duration) { if (!s->started && g->start <= t) g->spent = true; continue; }
        if (g->mode >= POYO_SEG_ONCE && !g->spent && !s->started && !undo) {
            // Jump there when the video opens, never later.
            s->started = g->spent = true;
            remember(s, true, 0, t, g->start, now);
            r.seek = g->start; r.range_start = 0;
            return r;
        }
        if (r.highlight >= 0) continue;
        if (!s->started) {
            double left = seconds_until(g->start, t, rate);
            s->highlight_until = now + (left < s->button_seconds ? left : s->button_seconds);
        }
        r.highlight = i;
        r.highlight_fresh = t < s->button_seconds || now < s->highlight_until;
        sooner(&r.wake, seconds_until(g->start, t, rate));
        if (r.highlight_fresh) sooner(&r.wake, s->highlight_until - now);
    }
    s->started = true;

    // Has the last seek arrived? Until then the reported time is stale.
    bool settled = false, gave_up = false;
    if (s->skip_to >= 0) {
        if (t >= s->skip_to - kLanding) { s->landed = true; s->tries = 0; }
        bool inside = t >= s->skip_from - kLead && t < s->skip_to;
        if (!inside) s->landed = true; // somebody moved elsewhere meanwhile, so stop insisting
        if (!s->landed) {
            r.highlight = -1;
            if (now - s->skip_at < kSeekWait) { r.wake = kSeekWait - (now - s->skip_at) + 0.01; return r; }
            if (s->tries < MAX_TRIES - 1) {
                s->tries++; s->skip_at = now;
                r.seek = s->skip_to; r.range_start = s->skip_from; r.again = true; r.wake = kSeekWait;
                return r;
            }
            gave_up = true;
        }
        // Close to the target counts as arrived, for good at the very end because the player may never get nearer.
        settled = inside && s->landed && t >= s->skip_to - kLanding && (now - s->skip_at < 2 || s->skip_to >= duration - 0.5);
    }

    if (!undo && !gave_up) {
        for (int i = 0; i < s->count; i++) {
            poyo_segment *g = &s->seg[i];
            if (!automatic(g) || !covers(g, t, duration)) continue;
            double target = chain_end(s, end_of(g, duration), duration), from = g->start;
            if (settled && target <= s->skip_to + 0.01) continue;
            for (int j = 0; j < s->count; j++)
                if (automatic(&s->seg[j]) && covers(&s->seg[j], t, duration) && s->seg[j].start < from) from = s->seg[j].start;
            for (int j = 0; j < s->count; j++) {
                poyo_segment *o = &s->seg[j];
                if (!o->point && o->start >= from - 0.01 && end_of(o, duration) <= target + 0.01) o->spent = true;
            }
            remember(s, false, from, t, target, now);
            r.seek = target; r.range_start = from; r.highlight = -1; r.wake = kSeekWait;
            return r;
        }
    }

    // Innermost segment wins: latest start, then earliest end.
    for (int i = 0; i < s->count; i++) {
        poyo_segment *g = &s->seg[i];
        if (!skippable(g)) continue;
        bool wouldSkip = automatic(g) && !undo && !gave_up;
        if (g->start - kLead > t) { sooner(&r.wake, seconds_until(g->start, t, rate)); continue; }
        if (!covers(g, t, duration) || wouldSkip || settled) continue;
        sooner(&r.wake, seconds_until(end_of(g, duration), t, rate));
        if (i != s->button && end_of(g, duration) - t <= kTailIgnored) continue;
        const poyo_segment *best = r.button < 0 ? NULL : &s->seg[r.button];
        if (!best || g->start > best->start || (g->start == best->start && g->end < best->end)) r.button = i;
    }
    s->button = r.button;
    if (r.button >= 0) {
        poyo_segment *g = &s->seg[r.button];
        if (g->shown_at < 0) g->shown_at = now;
        r.button_fresh = !s->auto_hide || now - g->shown_at < s->button_seconds;
        if (s->auto_hide && r.button_fresh) sooner(&r.wake, g->shown_at + s->button_seconds - now);
    }
    return r;
}

double poyo_sched_skip(poyo_sched *s, int i, double t, double duration, double now) {
    if (i < 0 || i >= s->count) return -1;
    poyo_segment *g = &s->seg[i];
    double target = g->point ? g->start : g->end;
    if (duration > 0 && target > duration) target = duration;
    if (target <= t) return -1;
    if (!g->point && duration > 0) target = chain_end(s, target, duration);
    g->spent = true;
    s->undo_from = s->undo_to = 0;
    remember(s, g->point, t, t, target, now);
    return target;
}

double poyo_sched_undo(poyo_sched *s, double now) {
    if (s->skip_to < 0) return -1;
    s->undo_point = s->skip_point;
    s->undo_from = s->skip_point || s->skip_from > s->skip_position ? s->skip_position : s->skip_from;
    s->undo_to = s->skip_to;
    s->undo_armed = true; s->undo_deadline = now + kUndoWait;
    s->skip_to = -1; s->tries = 0;
    return s->skip_position;
}

double poyo_length_without(const poyo_segment *seg, int count, double duration) {
    double removed = 0, cursor = 0;
    for (;;) {
        const poyo_segment *next = NULL;
        for (int i = 0; i < count; i++) {
            const poyo_segment *g = &seg[i];
            if (g->point || g->mode == POYO_SEG_OFF || g->start >= duration || end_of(g, duration) <= cursor) continue;
            if (!next || g->start < next->start) next = g;
        }
        if (!next) break;
        double start = next->start > cursor ? next->start : cursor;
        cursor = end_of(next, duration);
        removed += cursor - start;
    }
    return duration > removed ? duration - removed : 0;
}

// ---- Text ----------------------------------------------------------------
char *poyo_format_time(double seconds, bool millis, char *out, size_t cap) {
    long long ms = seconds > 0 && seconds < 1e9 ? (long long)(seconds * 1000 + 0.5) : 0;
    long long total = ms / 1000, h = total / 3600;
    int m = (int)(total / 60 % 60), s = (int)(total % 60);
    int n = h ? snprintf(out, cap, "%lld:%02d:%02d", h, m, s) : snprintf(out, cap, "%d:%02d", m, s);
    if (millis && n > 0 && (size_t)n < cap) snprintf(out + n, cap - (size_t)n, ".%03d", (int)(ms % 1000));
    return out;
}

double poyo_parse_time(const char *text) {
    double parts[3] = {0};
    int n = 0;
    const char *p = text ? text : "";
    while (*p == ' ') p++;
    for (;;) {
        int digits = 0;
        double v = 0;
        for (; *p >= '0' && *p <= '9' && digits < 7; p++, digits++) v = v * 10 + (*p - '0');
        if (!digits || n == 3) return -1;
        parts[n++] = v;
        if (*p != ':') break;
        p++;
    }
    double fraction = 0, unit = 0.1;
    if (*p == '.' || *p == ',') {
        p++;
        if (*p < '0' || *p > '9') return -1;
        for (; *p >= '0' && *p <= '9'; p++, unit /= 10) fraction += (*p - '0') * unit;
    }
    while (*p == ' ') p++;
    if (*p) return -1;
    double total = 0;
    for (int i = 0; i < n; i++) {
        if (i && parts[i] >= 60) return -1;
        total = total * 60 + parts[i];
    }
    return total + fraction;
}

typedef struct { const char *lang; struct { int64_t unit; const char *suffix; } tier[4]; } compact_rule; // tiers ascending
#define NB "\xC2\xA0"
static const compact_rule kRules[] = {
    {"zh-hant", {{10000, "萬"}, {100000000, "億"}}},
    {"zh", {{10000, "万"}, {100000000, "亿"}}},
    {"ja", {{10000, "万"}, {100000000, "億"}}},
    {"ko", {{1000, "천"}, {10000, "만"}, {100000000, "억"}}},
    {"hi", {{1000, NB "हज़ार"}, {100000, NB "लाख"}, {10000000, NB "क॰"}}},
    {"de", {{1000000, NB "Mio."}, {1000000000, NB "Mrd."}}},
    {"fr", {{1000, NB "k"}, {1000000, NB "M"}, {1000000000, NB "Md"}}},
    {"es", {{1000, NB "mil"}, {1000000, NB "M"}}},
    {"pt", {{1000, NB "mil"}, {1000000, NB "mi"}, {1000000000, NB "bi"}}},
    {"it", {{1000000, NB "Mln"}, {1000000000, NB "Mrd"}}},
    {"nl", {{1000, "K"}, {1000000, NB "mln."}, {1000000000, NB "mld."}}},
    {"pl", {{1000, NB "tys."}, {1000000, NB "mln"}, {1000000000, NB "mld"}}},
    {"ru", {{1000, NB "тыс."}, {1000000, NB "млн"}, {1000000000, NB "млрд"}}},
    {"uk", {{1000, NB "тис."}, {1000000, NB "млн"}, {1000000000, NB "млрд"}}},
    {"tr", {{1000, NB "B"}, {1000000, NB "Mn"}, {1000000000, NB "Mr"}}},
    {"sv", {{1000, NB "tn"}, {1000000, NB "mn"}, {1000000000, NB "md"}}},
    {"id", {{1000, NB "rb"}, {1000000, NB "jt"}, {1000000000, NB "M"}}},
    {"vi", {{1000, NB "N"}, {1000000, NB "Tr"}, {1000000000, NB "T"}}},
    {"ar", {{1000, NB "ألف"}, {1000000, NB "مليون"}, {1000000000, NB "مليار"}}},
    {"", {{1000, "K"}, {1000000, "M"}, {1000000000, "B"}}},
};

static bool has_tag(const char *lang, const char *tag) {
    size_t n = strlen(tag);
    for (size_t i = 0; i < n; i++) {
        char c = lang[i] == '_' ? '-' : lang[i];
        if (c >= 'A' && c <= 'Z') c += 32;
        if (c != tag[i]) return false;
    }
    return !n || !lang[n] || lang[n] == '-' || lang[n] == '_';
}

char *poyo_format_count(int64_t n, const char *lang, const char *decimal, char *out, size_t cap) {
    if (n < 0) n = 0;
    if (!lang) lang = "";
    if (!decimal || !*decimal) decimal = ".";
    const compact_rule *rule = kRules;
    // Traditional script is implied by these regions.
    if (has_tag(lang, "zh-tw") || has_tag(lang, "zh-hk") || has_tag(lang, "zh-mo")) rule = &kRules[0];
    else while (!has_tag(lang, rule->lang)) rule++;
    int64_t unit = 0;
    const char *suffix = "";
    for (int i = 0; i < 4 && rule->tier[i].unit && n >= rule->tier[i].unit; i++) { unit = rule->tier[i].unit; suffix = rule->tier[i].suffix; }
    if (!unit) { snprintf(out, cap, "%lld", (long long)n); return out; }
    long long whole = n / unit;
    int tenth = (int)(n % unit / (unit / 10));
    if (whole < 10 && tenth) snprintf(out, cap, "%lld%s%d%s", whole, decimal, tenth, suffix);
    else snprintf(out, cap, "%lld%s", whole, suffix);
    return out;
}

poyo_votes poyo_votes_with(poyo_votes v, int mine) {
    if (mine > 0) { if (v.likes > 0) v.likes++; else if (v.raw_likes >= 0) v.raw_likes++; }
    if (mine < 0) v.dislikes++;
    return v;
}
int64_t poyo_estimated_likes(const poyo_votes *v) {
    if (v->likes > 0 || v->raw_likes < 0 || v->raw_dislikes <= 0) return v->likes;
    return (int64_t)((double)v->raw_likes * (double)v->dislikes / (double)v->raw_dislikes);
}
double poyo_dislike_share(const poyo_votes *v) {
    double likes = (double)poyo_estimated_likes(v), all = likes + (double)v->dislikes;
    return all > 0 ? (double)v->dislikes / all : 0;
}

// ---- Colours -------------------------------------------------------------
bool poyo_parse_color(const char *text, uint32_t *rgb, int *percent) {
    if (!text) return false;
    if (*text == '#') text++;
    uint32_t v = 0;
    int n = 0;
    for (; text[n]; n++) {
        char c = text[n];
        int digit = c >= '0' && c <= '9' ? c - '0' : c >= 'a' && c <= 'f' ? c - 'a' + 10 : c >= 'A' && c <= 'F' ? c - 'A' + 10 : -1;
        if (digit < 0 || n == 8) return false;
        v = v << 4 | (uint32_t)digit;
    }
    if (n != 6 && n != 8) return false;
    *rgb = v & 0xffffff;
    *percent = n == 8 ? (int)(((v >> 24) * 100 + 127) / 255) : -1;
    return true;
}

// ---- Service checks ------------------------------------------------------
bool poyo_check_due(double last, double now, double keep) { return !(last >= 0) || now < last || now - last >= keep; }

void poyo_net_note(poyo_net_stats *s, double seconds, poyo_net_result result) {
    if (!(seconds > 0)) seconds = 0;
    if (result == POYO_NET_GOOD) {
        if (!poyo_net_good(s) || seconds < s->shortest) s->shortest = seconds;
        if (seconds > s->longest) s->longest = seconds;
        s->total += seconds;
    } else if (result == POYO_NET_LIMITED) s->limited++;
    else s->failed++;
    s->requests++;
    s->last = seconds; s->last_result = result;
}
int64_t poyo_net_good(const poyo_net_stats *s) { return s->requests - s->failed - s->limited; }
double poyo_net_average(const poyo_net_stats *s) { return poyo_net_good(s) ? s->total / (double)poyo_net_good(s) : 0; }

// ---- Thumbnails ----------------------------------------------------------
static const struct { const char *name, *still; } kSizes[] = {
    {"default", ""}, {"mqdefault", "mq"}, {"hqdefault", "hq"}, {"sddefault", "sd"}, {"hq720", "hq720_"}, {"maxresdefault", "maxres"}};
enum { SIZE_SD = 3, SIZE_720 = 4, SIZE_COUNT = 6 };

bool poyo_thumb_parse(const char *url, poyo_thumb *out) {
    static const char scheme[] = "https://", domain[] = ".ytimg.com/";
    if (!url || strncmp(url, scheme, 8)) return false;
    const char *slash = strchr(url + 8, '/');
    size_t tail = sizeof domain - 1;
    if (!slash || (size_t)(slash + 1 - (url + 8)) <= tail || strncmp(slash + 1 - tail, domain, tail)) return false;
    const char *path = slash + 1, *id = strchr(path, '/');
    if (!id) return false;
    size_t path_len = (size_t)(id - path);
    if (!(path_len == 2 && !strncmp(path, "vi", 2)) && !(path_len == 7 && !strncmp(path, "vi_webp", 7))) return false;
    id++;
    const char *name = strchr(id, '/');
    if (!name || name - id != 11) return false;
    for (const char *c = id; c < name; c++)
        if (!((*c >= '0' && *c <= '9') || (*c >= 'a' && *c <= 'z') || (*c >= 'A' && *c <= 'Z') || *c == '-' || *c == '_')) return false;
    memset(out, 0, sizeof *out);
    memcpy(out->id, id, 11);
    name++;
    const char *end = name + strcspn(name, "?"), *dot = name + strcspn(name, ".?/");
    if (*dot != '.' || dot + 1 >= end) return false;
    for (int q = 0; q < SIZE_COUNT; q++) {
        size_t n = strlen(kSizes[q].name);
        if (strncmp(name, kSizes[q].name, n)) continue;
        // Uploader variants look like "hq720_custom_2".
        const char *rest = name + n;
        bool custom = dot - rest == 9 && !strncmp(rest, "_custom_", 8) && rest[8] >= '1' && rest[8] <= '3';
        if (rest != dot && !custom) continue;
        out->quality = q;
        out->path_at = (int)(path - url); out->path_len = (int)path_len;
        out->ext_at = (int)(dot + 1 - url); out->end_at = (int)(end - url);
        return true;
    }
    return false;
}

// Stills at the "sd" size look washed out, so 720 is preferred for it.
int poyo_thumb_still_quality(int quality, bool fast) {
    if (quality < SIZE_SD) return quality;
    return fast ? SIZE_SD : quality == SIZE_SD ? SIZE_720 : quality;
}

bool poyo_thumb_still(const char *url, const poyo_thumb *t, int which, int quality, char *out, size_t cap) {
    if (which < 1 || which > 3 || quality < 0 || quality >= SIZE_COUNT) return false;
    // Numbered hosts such as i9 often lack stills, so always ask the main one.
    int n = snprintf(out, cap, "https://i.ytimg.com/%.*s/%s/%s%d.%.*s", t->path_len, url + t->path_at, t->id, kSizes[quality].still, which,
                     t->end_at - t->ext_at, url + t->ext_at);
    return n > 0 && (size_t)n < cap;
}

bool poyo_swap_image_host(const char *url, char *out, size_t cap) {
    static const char *const subs[] = {"yt3.", "lh3.", "lh4.", "lh5.", "lh6.", "play-lh."};
    static const char *const roots[] = {"ggpht.com/", "googleusercontent.com/"};
    if (!url || strncmp(url, "https://", 8)) return false;
    for (size_t i = 0; i < sizeof subs / sizeof *subs; i++) {
        size_t a = strlen(subs[i]);
        if (strncmp(url + 8, subs[i], a)) continue;
        for (int j = 0; j < 2; j++) {
            size_t b = strlen(roots[j]);
            if (strncmp(url + 8 + a, roots[j], b)) continue;
            int n = snprintf(out, cap, "https://yt4.ggpht.com/%s", url + 8 + a + b);
            return n > 0 && (size_t)n < cap;
        }
    }
    return false;
}
