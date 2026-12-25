// SnowDesk: snow that falls over the Windows desktop, settles on the taskbar edge and on
// the tops of open windows, and can be scooped, rolled, thrown and stacked with the mouse.


#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#define _WIN32_WINNT 0x0A00
#include <windows.h>
#include <windowsx.h>
#include <shellapi.h>
#include <shlobj.h>
#include <mmsystem.h>
#include <dwmapi.h>
#undef near
#undef far
#undef small
#include <vector>
#include <memory>
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdint>
#include <cstring>
#include <string>
using std::vector; using std::min; using std::max;

static const float COL = 3.f, PI = 3.14159265f, GRAV = 1900.f, RMAX = 95.f;
static const float DEPTHS[3] = {0.5f, 1.f, 1.8f};
static const int FLAKES[3] = {130, 280, 700};
enum { TRAY = WM_APP + 1, ID_LIGHT = 10, ID_NORMAL, ID_BLIZZARD, ID_SHALLOW = 20, ID_MEDIUM, ID_DEEP, ID_BEHIND = 30, ID_HIDE,
       ID_CLEAR, ID_DAY = 40, ID_NIGHT, ID_RESTORE, ID_STARTUP = 50, ID_HELP, ID_EXIT, ID_REMOVE,
       ID_FACE = 60, ID_HAT, ID_SCARF, ID_ARMS, ID_BUTTONS, ID_SHAPE, ID_CRUMBLE, ID_STYLE, ID_THROW };
enum { FACE = 1, HAT = 2, SCARF = 4, ARMS = 8, BUTTONS = 16 };

struct Win { HWND hw; float L, T, R, B; bool zoomed; };
// A place snow lies on: the top edge of a window, or the bottom of the screen (hw null).
struct Surf {
    HWND hw = nullptr; float L = 0, T = 0, R = 0; bool seen = false; float spill[2] = {0, 0};
    vector<float> h, sm;          // snow depth by column, and the same smoothed, which is what balls roll on
    vector<uint8_t> vis, slide;   // is the column in view; is the snow between this column and the next sliding
    void size(size_t n) { h.resize(n, 0.f); sm.resize(n, 0.f); vis.resize(n, 1); slide.resize(n, 0); }
};
struct Bit { float x, y, vx, vy, r, vol, ph; bool flake; };
struct Ball {
    int id = 0; float x = 0, y = 0, vx = 0, vy = 0, w = 0, r = 10, ang = 0;   // w is spin
    enum { HELD, FREE, REST } st = FREE;
    HWND on = nullptr, skip = nullptr; float sunk = 0, idle = 0;   // what it rests on; a window it is passing in front of
    int parent = 0; float ox = 0, oy = 0, tx = 0, ty = 0;          // stuck to another ball: where it is, where it settles
    bool block = false, manual = false; int deco = 0, style = 0; float grow[5] = {1, 1, 1, 1, 1};
    vector<uint32_t> pic; float kx = 0, ky = 0, kr = 0, ka = 0; int px0 = 0, py0 = 0, pw = 0, ph = 0; bool kb = false;   // its last painting
    float lean = 0, leanV = 0, rot = 0, wave = 0, hurt = 0, look = 0, lookY = 0, blink = 3, revenge = 0;
};
struct Shot { float x, y, vx, vy, t; }; struct Splat { float x, y, r, age; uint32_t seed; };

static HINSTANCE gInst; static HWND gWnd; static UINT gTaskbarMsg;
static int W, H, OX, OY; static uint32_t *px; static HDC memDC; static HBITMAP dib;
static vector<Win> wins; static vector<std::unique_ptr<Surf>> surfs; static Surf ground;
static vector<Bit> bits; static vector<std::unique_ptr<Ball>> balls; static int nextId = 1;
static int snowfall = 1, depth = 1; static vector<Shot> shots; static vector<Splat> splats; static bool throwBack = true; static vector<int> spanA, spanB;
static bool behind = false, hidden = false, away = false;
static int held = 0; static float grabX, grabY, mouseX, mouseY, lastMX, lastMY; static bool through = true;
struct Trail { float x, y; double t; }; static vector<Trail> trail;
static bool testing = false; static double handing = 0; static float fast = 1; static double now_ = 0;

static uint32_t seed = 2463534242u;
static float rnd() { seed ^= seed << 13; seed ^= seed >> 17; seed ^= seed << 5; return (seed & 0xffffff) / 16777216.f; }
static float rnd(float a, float b) { return a + (b - a) * rnd(); }
static inline float len(float x, float y) { return sqrtf(x * x + y * y); }   // hypotf is far slower
static float clampf(float v, float a, float b) { return v < a ? a : v > b ? b : v; }
static double clockNow() { static LARGE_INTEGER f; if (!f.QuadPart) QueryPerformanceFrequency(&f); LARGE_INTEGER c; QueryPerformanceCounter(&c); return double(c.QuadPart) / f.QuadPart; }

// ---------- settings ----------
static const wchar_t *KEY = L"Software\\SnowDesk", *RUNKEY = L"Software\\Microsoft\\Windows\\CurrentVersion\\Run";
static int getInt(const wchar_t *n, int d) { DWORD v, s = sizeof v; return RegGetValueW(HKEY_CURRENT_USER, KEY, n, RRF_RT_REG_DWORD, nullptr, &v, &s) ? d : int(v); }
static void setInt(const wchar_t *n, int v) { DWORD d = v; RegSetKeyValueW(HKEY_CURRENT_USER, KEY, n, REG_DWORD, &d, sizeof d); }
static bool startsUp() { DWORD s = 0; return !RegGetValueW(HKEY_CURRENT_USER, RUNKEY, L"SnowDesk", RRF_RT_REG_SZ, nullptr, nullptr, &s); }
static void setStartup(bool on) {
    if (!on) { RegDeleteKeyValueW(HKEY_CURRENT_USER, RUNKEY, L"SnowDesk"); return; }
    wchar_t p[MAX_PATH]; GetModuleFileNameW(nullptr, p, MAX_PATH); std::wstring q = L"\"" + std::wstring(p) + L"\"";
    RegSetKeyValueW(HKEY_CURRENT_USER, RUNKEY, L"SnowDesk", REG_SZ, q.c_str(), DWORD((q.size() + 1) * 2));
}

// ---------- wallpaper ----------
static bool setWallpaper(int res) {
    HRSRC r = FindResourceW(gInst, MAKEINTRESOURCEW(res), RT_RCDATA); if (!r) return false;
    wchar_t dir[MAX_PATH]; if (FAILED(SHGetFolderPathW(nullptr, CSIDL_LOCAL_APPDATA, nullptr, 0, dir))) return false;
    std::wstring d = std::wstring(dir) + L"\\SnowDesk"; CreateDirectoryW(d.c_str(), nullptr);
    std::wstring f = d + (res == 101 ? L"\\winter-day.png" : L"\\winter-night.png");
    HANDLE h = CreateFileW(f.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr); if (h == INVALID_HANDLE_VALUE) return false;
    DWORD w, n = SizeofResource(gInst, r); BOOL ok = WriteFile(h, LockResource(LoadResource(gInst, r)), n, &w, nullptr); CloseHandle(h);
    if (!ok || w != n) return false;
    if (!getInt(L"HaveOld", 0)) {   // remember the person's own picture once, never ours
        wchar_t old[MAX_PATH] = L""; SystemParametersInfoW(SPI_GETDESKWALLPAPER, MAX_PATH, old, 0);
        RegSetKeyValueW(HKEY_CURRENT_USER, KEY, L"OldWallpaper", REG_SZ, old, DWORD((wcslen(old) + 1) * 2)); setInt(L"HaveOld", 1);
    }
    return SystemParametersInfoW(SPI_SETDESKWALLPAPER, 0, (void *)f.c_str(), SPIF_UPDATEINIFILE | SPIF_SENDCHANGE);
}
static void restoreWallpaper() {
    wchar_t old[MAX_PATH] = L""; DWORD s = sizeof old;
    if (RegGetValueW(HKEY_CURRENT_USER, KEY, L"OldWallpaper", RRF_RT_REG_SZ, nullptr, old, &s)) return;
    if (SystemParametersInfoW(SPI_SETDESKWALLPAPER, 0, old, SPIF_UPDATEINIFILE | SPIF_SENDCHANGE)) setInt(L"HaveOld", 0);
}

// ---------- snow on surfaces ----------
static float capOf(const Surf &s) { return (s.hw ? 46.f : 140.f) * DEPTHS[depth]; }
static int colAt(const Surf &s, float x) { return int(floorf((x - s.L) / COL)); }
static bool open(const Surf &s, int c) { return c >= 0 && c < (int)s.h.size() && s.vis[c]; }
static float topAt(const Surf &s, float x) { int c = colAt(s, x); return c < 0 || c >= (int)s.h.size() ? s.T : s.T - s.h[c]; }
static void drop(float x, float y, float vx, float vy, float vol) {
    if (bits.size() > 5000 || vol < 0.5f) return;
    bits.push_back({x, y, vx, vy, clampf(sqrtf(vol / PI) * 0.72f, 1.f, 7.f), vol, rnd() * 6.28f, false});
}
// Lumps of mixed size, few big and many small, adding up to vol.
static void spray(float x, float y, float wide, float vx, float vy, float burst, float vol) {
    for (int i = 0; i < 160 && vol > 1; i++) { float q = rnd(), v = min(vol, 6 + 130 * q * q * q * q); vol -= v; float a = rnd() * 2 * PI, s = burst * sqrtf(rnd()); drop(x + rnd(-wide, wide), y + rnd(-3, 3), vx + cosf(a) * s, vy + sinf(a) * s, v); }
}
static void addSnow(Surf &s, float x, float vol, bool capped = true) {   // spread softly, so a landing leaves no spike
    int c = colAt(s, x), n = s.h.size(); float cap = capOf(s); static const float k[9] = {.02f, .06f, .12f, .19f, .22f, .19f, .12f, .06f, .02f};
    for (int i = -4; i <= 4; i++) { int j = c + i; if (j < 0 || j >= n) continue; s.h[j] += vol * k[i + 4] / COL * (capped ? clampf(1.15f - s.h[j] / cap, 0, 1) : 1); }
}
static float takeSnow(Surf &s, float x, float half, float want) {   // lift snow out in a smooth scoop
    int a = max(0, colAt(s, x - half)), b = min((int)s.h.size() - 1, colAt(s, x + half)); float sum = 0;
    auto k = [&](int i) { float d = (s.L + (i + .5f) * COL - x) / (half + COL); return max(0.f, 1 - d * d); };
    for (int i = a; i <= b; i++) if (s.vis[i]) sum += s.h[i] * COL * k(i);
    if (sum <= 0) return 0; float f = min(0.9f, want / sum);
    for (int i = a; i <= b; i++) if (s.vis[i]) s.h[i] *= 1 - f * k(i);
    return sum * f;
}
static void shed(Surf &s, float frac, float vx, float vy) {   // knock a share of the snow loose
    const int step = 6; int n = s.h.size();
    for (int i = 0; i < n; i += step) {
        float v = 0, top = 0, f = clampf(frac * rnd(.5f, 1.5f), 0, 1); if (frac >= 1) f = 1; bool vis = false;
        for (int j = i; j < min(n, i + step); j++) { top = max(top, s.h[j]); v += s.h[j] * f * COL; s.h[j] *= 1 - f; vis |= s.vis[j]; }
        while (vis && v > 1) { float q = min(v, rnd(15, 170)); v -= q; drop(s.L + (i + rnd() * step) * COL, s.T - rnd() * top, vx + rnd(-35, 35), vy + rnd(-50, 10), q); }
    }
}
// Snow holds a steep face until it is too steep, then slides until it lies at a gentle one.
static void slump(Surf &s, float dt) {
    int n = s.h.size(); if (n < 3) return; const float hold = 2.4f, settle = .85f; float k = 1 - expf(-dt * 16); static bool flip; flip = !flip;
    int edge = s.hw ? min(22, n / 2) : 0;
    auto flow = [&](int i) {
        float d = s.h[i] - s.h[i + 1], a = fabsf(d), m = (s.hw && (i < 7 || i > n - 9)) ? 2.6f : 1;
        if (a > hold * m) s.slide[i] = 1; else if (a < settle * m) s.slide[i] = 0; if (!s.slide[i]) return;
        float q = (a - settle * m) * .5f * k + max(0.f, a - 10 * m) * .3f; if (d < 0) q = -q; s.h[i] -= q; s.h[i + 1] += q;
        if (a > 9 && rnd() < dt * 5 && s.vis[i]) drop(s.L + i * COL, s.T - max(s.h[i], s.h[i + 1]), d > 0 ? rnd(20, 80) : rnd(-80, -20), rnd(-50, 0), 4);
    };
    for (int p = 0; p < 3; p++) if (flip ^ (p & 1)) for (int i = 0; i + 1 < n; i++) flow(i); else for (int i = n - 2; i >= 0; i--) flow(i);
    float soft = min(.24f, dt * 7); float prev = s.h[0]; for (int i = 1; i + 1 < n; i++) { float me = s.h[i]; s.h[i] += (prev + s.h[i + 1] - 2 * me) * soft; prev = me; }
    // On a window the ends round over; what overhangs gathers and drops off as a lump.
    for (int e = 0; e < 2 && edge; e++) {
        for (int i = 0; i < edge; i++) { int c = e ? n - 1 - i : i; float q = 1 - (i + .6f) / edge, most = capOf(s) * sqrtf(1 - q * q), over = s.h[c] - most; if (over > 0) { over *= min(1.f, dt * 3); s.h[c] -= over; s.spill[e] += over * COL; } }
        if (s.spill[e] > 240) { int c = e ? n - 1 : 0; if (s.vis[c]) for (int q = 0; q < 4; q++) drop((e ? s.R : s.L) + rnd(-3, 3), s.T - rnd(0, 10), e ? rnd(5, 40) : rnd(-40, -5), rnd(-10, 20), s.spill[e] * (q ? .15f : .55f)); s.spill[e] = 0; }
    }
    for (int i = 0; i < n; i++) { float t = 0; int m = 0; for (int j = max(0, i - 3); j <= min(n - 1, i + 3); j++) { t += s.h[j]; m++; } s.sm[i] = t / m; }
}
static void crater(Surf &s, float x, float r, float v) {   // a landing pushes snow aside and throws some up
    float half = r * 1.15f, f = min(.6f, v / 2300), sum = 0;
    for (int c = max(0, colAt(s, x - half)); c <= min((int)s.h.size() - 1, colAt(s, x + half)); c++) { float d = (s.L + (c + .5f) * COL - x) / half, t = s.h[c] * f * max(0.f, 1 - d * d); s.h[c] -= t; sum += t * COL; }
    for (int q = -1; q <= 1; q += 2) { for (int i = 0; i < 4; i++) addSnow(s, x + q * half * rnd(1.f, 1.6f), sum * .075f, false); float y = topAt(s, x + q * half); spray(x + q * half * .8f, y - 2, 5, q * v * .13f, -v * .2f, v * .1f, sum * .2f); }
}

// ---------- windows ----------
static BOOL CALLBACK onWindow(HWND h, LPARAM) {
    if (h == gWnd || !IsWindowVisible(h) || IsIconic(h)) return TRUE;
    LONG ex = GetWindowLongW(h, GWL_EXSTYLE); if (ex & (WS_EX_TOOLWINDOW | WS_EX_TRANSPARENT | WS_EX_NOACTIVATE)) return TRUE;
    if (!GetWindowTextLengthW(h)) return TRUE;
    wchar_t c[64] = L""; GetClassNameW(h, c, 64);
    for (auto s : {L"Progman", L"WorkerW", L"Shell_TrayWnd", L"Shell_SecondaryTrayWnd", L"Windows.UI.Core.CoreWindow", L"XamlExplorerHostIslandWindow"}) if (!wcscmp(c, s)) return TRUE;
    DWORD cloaked = 0; DwmGetWindowAttribute(h, DWMWA_CLOAKED, &cloaked, sizeof cloaked); if (cloaked) return TRUE;
    RECT r; if (FAILED(DwmGetWindowAttribute(h, DWMWA_EXTENDED_FRAME_BOUNDS, &r, sizeof r)) || r.right <= r.left) GetWindowRect(h, &r);
    if (r.right - r.left < 120 || r.bottom - r.top < 60) return TRUE;
    wins.push_back({h, float(r.left - OX), float(r.top - OY), float(r.right - OX), float(r.bottom - OY), !!IsZoomed(h)});
    return TRUE;
}
static Surf *surfOf(HWND h) { if (!h) return &ground; for (auto &s : surfs) if (s->hw == h) return s.get(); return nullptr; }
static bool coveredAbove(size_t z, float x, float y) { for (size_t i = 0; i < z; i++) if (x >= wins[i].L && x < wins[i].R && y >= wins[i].T && y < wins[i].B) return true; return false; }

static void moveSurf(Surf &s, float dx, float dy) {
    for (auto &b : balls) if (!b->parent && b->st == Ball::REST && b->on == s.hw) {
        if (fabsf(dx) + fabsf(dy) > 70) { b->st = Ball::FREE; b->idle = 0; b->vx = clampf(dx * 6, -600, 600); b->vy = clampf(dy * 6, -400, 0); } else { b->x += dx; b->y += dy; b->leanV -= clampf(dx, -40, 40) * .05f; }
    }
}
static void trackWindows() {
    wins.clear(); EnumWindows(onWindow, 0);
    for (auto &s : surfs) s->seen = false;
    for (size_t z = 0; z < wins.size(); z++) {
        Win &w = wins[z]; bool lies = !w.zoomed && w.T > 8 && w.T < H - 4;
        Surf *s = surfOf(w.hw);
        if (!lies) continue;
        int n = max(1, int((w.R - w.L) / COL));
        if (!s) { surfs.emplace_back(new Surf); s = surfs.back().get(); s->hw = w.hw; s->L = w.L; s->T = w.T; s->R = w.R; s->size(n); }
        float dL = w.L - s->L, dT = w.T - s->T, dR = w.R - s->R;
        if (dL || dT || dR) {
            bool resized = fabsf(dL - dR) > 0.5f;
            if (resized) {   // keep each bit of snow where it lay on the screen
                vector<float> nh(n, 0.f); int sh = int(lroundf(dL / COL));
                for (int i = 0; i < n; i++) { int j = i + sh; if (j >= 0 && j < (int)s->h.size()) nh[i] = s->h[j]; }
                s->h.swap(nh); s->size(n); moveSurf(*s, 0, dT);
            } else moveSurf(*s, dL, dT);
            s->L = w.L; s->T = w.T; s->R = w.R; s->size(n);
            float sp = (resized ? 0 : fabsf(dL)) + fabsf(dT);
            if (sp > 7) shed(*s, min(0.45f, (sp - 7) / 110), -dL * 2, 0);
        }
        for (int i = 0; i < n; i++) { float x = w.L + (i + .5f) * COL; s->vis[i] = x >= 0 && x < W && !coveredAbove(z, x, w.T - 3); }
        s->seen = true;
    }
    for (size_t i = 0; i < surfs.size();) {
        if (surfs[i]->seen) { i++; continue; }
        Surf &s = *surfs[i]; shed(s, 1, 0, 0);   // closed or minimised: everything on it falls
        for (auto &b : balls) if (b->on == s.hw && b->st == Ball::REST) { b->st = Ball::FREE; b->on = nullptr; }
        surfs.erase(surfs.begin() + i);
    }
    for (int i = 0; i < (int)ground.h.size(); i++) ground.vis[i] = !behind || !coveredAbove(wins.size(), (i + .5f) * COL, H - 3.f);
    HWND f = GetForegroundWindow(); bool full = false;
    if (f && f != gWnd && !IsZoomed(f)) {
        wchar_t c[32] = L""; GetClassNameW(f, c, 32); RECT r; GetWindowRect(f, &r); MONITORINFO m{sizeof m}; GetMonitorInfoW(MonitorFromWindow(f, MONITOR_DEFAULTTOPRIMARY), &m);
        full = (m.dwFlags & MONITORINFOF_PRIMARY) && wcscmp(c, L"Progman") && wcscmp(c, L"WorkerW") && f != GetDesktopWindow() && f != GetShellWindow() && r.left <= m.rcMonitor.left && r.top <= m.rcMonitor.top && r.right >= m.rcMonitor.right && r.bottom >= m.rcMonitor.bottom;
    }
    if (full != away) { away = full; ShowWindow(gWnd, away || hidden ? SW_HIDE : SW_SHOWNOACTIVATE); }
}

// ---------- snowballs ----------
// Loose balls are rigid discs: gravity, spin, friction, bounce and weight. Balls that have been stuck
// together form a tree on its lowest ball, which stands still, sways when knocked, and comes apart when hit hard.
static Ball *find(int id) { if (id) for (auto &b : balls) if (b->id == id) return b.get(); return nullptr; }
static Ball *root(Ball *b) { for (int i = 0; b->parent && i < 300; i++) { Ball *p = find(b->parent); if (!p) { b->parent = 0; break; } b = p; } return b; }
static bool inTree(Ball *b, Ball *top) { for (int i = 0; b && i < 300; i++) { if (b == top) return true; b = find(b->parent); } return false; }
static bool hasKids(Ball *b) { for (auto &k : balls) if (k->parent == b->id) return true; return false; }
static bool lone(Ball *b) { return !b->parent && !hasKids(b); }
static Ball *onTop(Ball *b) { for (auto &k : balls) if (k->parent == b->id && k->ty < 0 && fabsf(k->tx) < b->r * .35f) return k.get(); return nullptr; }
static void place(Ball *b, int guard = 0) {
    if (!b->parent) b->rot = b->lean; if (guard > 300) return; float c = cosf(b->rot), s = sinf(b->rot);
    for (auto &k : balls) if (k->parent == b->id) { k->x = b->x + k->ox * c - k->oy * s; k->y = b->y + k->ox * s + k->oy * c; k->rot = b->rot + k->lean; place(k.get(), guard + 1); }
}
static void detach(Ball *b) { if (!b->parent) return; b->parent = 0; b->st = Ball::FREE; b->on = nullptr; b->ang += b->rot - b->lean; b->idle = 0; }
static void puff(float x, float y, float vx, float vy, float area) { spray(x, y, 6, vx * .22f, vy * .1f - 90, 300, area * .8f); }
static void sparkle(Ball *b) { for (int i = 0; i < 26; i++) { float a = rnd() * 2 * PI; drop(b->x + cosf(a) * b->r, b->y + sinf(a) * b->r, cosf(a) * rnd(40, 200), sinf(a) * rnd(40, 200) - 90, 5); } }
static void crumble(Ball *b) {
    int id = b->id; float x = b->x, y = b->y, r = b->r, vx = b->vx, vy = b->vy; if (held == id) { held = 0; ReleaseCapture(); }
    for (auto &k : balls) if (k->parent == id) detach(k.get());
    balls.erase(std::remove_if(balls.begin(), balls.end(), [&](auto &p) { return p->id == id; }), balls.end());
    puff(x, y, vx, vy, PI * r * r);
}
// Two or more balls on top of each other are a snowman: the top one is his head, the next his body.
static void dress(Ball *any) {
    Ball *b = root(any); vector<Ball *> men; for (int i = 0; b && i < 300; i++) { if (b->block) men.clear(); else men.push_back(b); b = onTop(b); }
    if (men.size() < 2) return; int style = men[0]->style;
    for (size_t i = 0; i < men.size(); i++) {
        Ball *m = men[i]; int want = i + 1 == men.size() ? FACE | HAT | SCARF : i + 2 == men.size() ? ARMS | BUTTONS : 0; m->style = style; if (m->manual) continue;
        for (int k = 0; k < 5; k++) if ((want & ~m->deco) >> k & 1) m->grow[k] = -.22f * k;
        m->deco = want; m->ang = 0;
    }
    men.back()->wave = men[men.size() - 2]->wave = 3.2f; sparkle(men.back());
}
static void attach(Ball *b, Ball *to, float tx, float ty) {
    float dx = b->x - to->x, dy = b->y - to->y, c = cosf(to->rot), s = sinf(to->rot);
    b->ox = dx * c + dy * s; b->oy = -dx * s + dy * c; b->tx = tx; b->ty = ty; b->parent = to->id; b->st = Ball::REST; b->on = nullptr; b->vx = b->vy = b->w = 0;
    b->ang = remainderf(b->ang, 2 * PI); root(to)->leanV += clampf(dx, -20, 20) * .03f; place(root(to)); dress(b);
}
// Where a ball held at (x, y) would stick to o, if it is close enough.
static bool spot(Ball *b, Ball *o, float x, float y, float &tx, float &ty, float &off) {
    float sum = b->r + o->r;
    if (b->block || o->block) {   // blocks line up on any free side
        float s = sum * .985f, best = sum * .42f + 8; bool ok = false; const float side[4][2] = {{0, -s}, {-s, o->r - b->r}, {s, o->r - b->r}, {0, s}};
        for (auto &q : side) { bool used = false; for (auto &k : balls) used |= k->parent == o->id && k.get() != b && len(k->tx - q[0], k->ty - q[1]) < sum * .5f; float d = len(x - o->x - q[0], y - o->y - q[1]); if (!used && d < best) { best = off = d; tx = q[0]; ty = q[1]; ok = true; } }
        return ok;
    }
    Ball *t = onTop(o); if (!t || t == b) { tx = 0; ty = -sum * .86f; off = len(x - o->x, (y - o->y - ty) * .8f); if (off < sum * .58f + 16 && y < o->y) return true; }
    if (b->r < o->r * .5f) { float dx = x - o->x, dy = y - o->y, d = len(dx, dy) + .01f; off = fabsf(d - sum); if (off < 13) { tx = dx / d * sum * .88f; ty = dy / d * sum * .88f; return true; } }   // small lumps stick anywhere
    return false;
}
static float depthAt(const Surf &s, float x) { int c = colAt(s, x); return c < 0 || c >= (int)s.sm.size() ? 0 : s.sm[c]; }
// Deepest overlap of a ball with the snow (or window edge) under it; n points out of the surface.
static bool touch(const Ball &b, const Surf &s, float &nx, float &ny, float &pen) {
    if (s.hw && (b.y > s.T || b.x + b.r < s.L || b.x - b.r > s.R)) return false;
    float best = b.r * b.r, bx = 0, by = 0; bool hit = false; float sink = min(depthAt(s, b.x) * .5f, b.r * .24f);
    for (int c = max(0, colAt(s, b.x - b.r)), e = min((int)s.h.size() - 1, colAt(s, b.x + b.r)); c <= e; c++) {
        if (s.hw && !s.vis[c]) continue; float px = s.L + (c + .5f) * COL, py = s.T - max(0.f, s.sm[c] - sink), dx = b.x - px, dy = b.y - py;
        if (dy > 0 && fabsf(dx) < COL) { nx = 0; ny = -1; pen = dy + b.r; return true; }   // centre is under the surface: straight up
        float d = dx * dx + dy * dy; if (d < best) { best = d; bx = dx; by = dy; hit = true; }
    }
    if (!hit) return false; float d = sqrtf(best) + 1e-4f; nx = bx / d; ny = by / d; pen = b.r - d; return true;
}
// Push off a surface moving at (sx, sy): bounce, then friction, which also makes the ball roll.
static float bounce(Ball &b, float nx, float ny, float sx, float sy, float mu, bool spins) {
    float vn = (b.vx - sx) * nx + (b.vy - sy) * ny; if (vn >= 0) return 0; float jn = -vn * (vn < -260 ? 1.16f : 1.f); b.vx += nx * jn; b.vy += ny * jn;
    float tx = -ny, ty = nx, px = -nx * b.r, py = -ny * b.r, vt = (b.vx - sx - b.w * py) * tx + (b.vy - sy + b.w * px) * ty;
    float jt = clampf(-vt * (spins ? .3333f : 1.f), -mu * jn, mu * jn); b.vx += tx * jt; b.vy += ty * jt; if (spins) b.w += (px * ty - py * tx) * jt / (.5f * b.r * b.r);
    return -vn;
}
static void gather(Ball *b, Surf &s, float moved) {   // rolling picks up snow
    if (b->r >= RMAX || moved < .05f) return; float got = takeSnow(s, b->x, b->r * .55f, min(depthAt(s, b->x) * .45f, 8.f) * min(moved, 40.f));
    b->r = min(RMAX, sqrtf(b->r * b->r + got * 1.25f / PI));
}
static float standOn(Ball &b, const Surf &s) { float h = depthAt(s, b.x); b.sunk = min(h, max(b.sunk, h - b.r * .3f)); return s.T - b.sunk; }

// A ball hits o at speed sp along n (from o towards the ball). Says whether the ball broke.
static bool strike(Ball *b, Ball *o, float nx, float ny, float sp) {
    float mb = b->r * b->r, mo = o->r * o->r; bool part = !lone(o), breaks = sp > (b->r < 34 ? 880.f : 1650.f); int oid = o->id;
    if (part) {
        Ball *top = root(o); float push = mb * sp / mo;
        if (push > 620 && o->parent) { detach(o); o->vx = -nx * push * .45f; o->vy = -ny * push * .3f - 130; o->w = o->vx / o->r; }   // knocked off
        else if (push > 1300) { vector<int> kids; for (auto &k : balls) if (inTree(k.get(), o) && k.get() != o) kids.push_back(k->id); for (int k : kids) if (Ball *q = find(k)) { detach(q); q->vx = -nx * push * rnd(.1f, .3f); q->vy = -rnd(60, 200); } }
        else { o->leanV -= nx * min(push, 700.f) * .009f; top->leanV -= nx * min(push, 700.f) * .004f; }
        if (sp > 260) for (auto &k : balls) if (root(k.get()) == top && (k->deco & (FACE | ARMS))) { k->hurt = .7f; if (throwBack && (k->deco & ARMS) && !k->revenge) k->revenge = 1.1f; }
    }
    if (breaks) { if (!part && (o = find(oid))) { float k = mb / (mb + mo) * sp * .9f; o->st = Ball::FREE; o->idle = 0; o->vx -= nx * k; o->vy -= ny * k; if (mb * sp > mo * 1500) crumble(o); } crumble(b); }
    return breaks;
}
static void stepLoose(int id, float h) {   // one small step of one loose ball
    Ball *b = find(id); if (!b || b->st != Ball::FREE || b->parent) return; bool tree = hasKids(b), spins = !tree && !b->block;
    b->vy += GRAV * h; float drag = expf(-h * .12f); b->vx *= drag; b->x += b->vx * h; b->y += b->vy * h; if (spins) b->ang += b->w * h; else { b->w = 0; b->ang += (roundf(b->ang / (PI / 2)) * (PI / 2) - b->ang) * min(1.f, h * 12); }
    if ((b->x < b->r && b->vx < 0) || (b->x > W - b->r && b->vx > 0)) { float sp = fabsf(b->vx), n = b->x < b->r ? 1.f : -1.f; if (sp > (b->deco & FACE ? 3000 : 1250) && !tree) { b->x = clampf(b->x, b->r, W - b->r); crumble(b); return; } b->x = clampf(b->x, b->r, W - b->r); bounce(*b, n, 0, 0, 0, .4f, spins); }
    bool rests = false;
    auto surface = [&](Surf &s) {   // true if the ball is gone
        float nx, ny, pen; if (!touch(*b, s, nx, ny, pen)) return false; b->x += nx * min(pen, 14.f); b->y += ny * min(pen, 14.f);
        float x0 = b->vx, y0 = b->vy, sp = bounce(*b, nx, ny, 0, 0, tree || b->block ? .9f : .7f, spins), deep = min(1.f, depthAt(s, b->x) / 30);
        if (sp > 230) { crater(s, b->x, b->r, sp * clampf(b->r / 26, .35f, 1.2f)); }
        if (sp > (b->deco & FACE ? 3000.f : b->r < 24 ? 1500.f : 1900.f) - 500 * (1 - deep) && !tree) { b->vx = x0; b->vy = -fabsf(y0) * .3f; crumble(b); return true; }
        if (tree && sp > 1050) { vector<int> all; for (auto &k : balls) if (inTree(k.get(), b)) all.push_back(k->id); for (int q : all) if (Ball *k = find(q)) { detach(k); k->vx = rnd(-220, 220); k->vy = rnd(-260, -80); } return true; }
        float roll = expf(-h * (.5f + 2.2f * deep)); b->w *= roll; b->vx *= expf(-h * (.25f + 1.1f * deep)); rests = true; b->on = s.hw;
        if (spins && fabsf(b->vx) > 25) gather(b, s, fabsf(b->vx) * h);
        return false;
    };
    if (surface(ground)) return;
    bool inside = false;
    for (auto &w : wins) {
        Surf *s = surfOf(w.hw); if (!s || !s->hw || !s->seen) continue;
        if (b->x > w.L && b->x < w.R && b->y > w.T && b->y < w.B) { if (!b->skip) b->skip = w.hw; if (b->skip == w.hw) inside = true; continue; }
        if (b->skip == w.hw) continue;
        if (surface(*s)) return;
        if (b->y > w.T && b->y < w.B) {   // the window's sides are solid too
            float n = b->x <= w.L && b->x + b->r > w.L ? -1.f : b->x >= w.R && b->x - b->r < w.R ? 1.f : 0; if (!n || coveredAbove(&w - &wins[0], n < 0 ? w.L + 2 : w.R - 2, b->y)) continue;
            if (-b->vx * n > 900 && !tree) { crumble(b); return; } b->x = n < 0 ? w.L - b->r : w.R + b->r; bounce(*b, n, 0, 0, 0, .4f, spins);
        }
    }
    if (!inside) b->skip = nullptr;
    vector<int> near; for (auto &o : balls) if (o.get() != b && (!tree || root(o.get()) != b)) { float d = b->r + o->r; if (fabsf(o->x - b->x) < d && fabsf(o->y - b->y) < d) near.push_back(o->id); }
    for (int oid : near) {
        Ball *o = find(oid); if (!o || !(b = find(id))) return; float dx = b->x - o->x, dy = b->y - o->y, d = len(dx, dy) + 1e-4f, sum = b->r + o->r; if (d >= sum) continue;
        float nx = dx / d, ny = dy / d; Ball *top = root(o); bool fixed = top->st != Ball::FREE; float ovx = fixed ? 0 : top->vx, ovy = fixed ? 0 : top->vy;
        float sp = -((b->vx - ovx) * nx + (b->vy - ovy) * ny);
        if (top->st == Ball::HELD) { fixed = true; }
        else if (top->st == Ball::REST && ny < -.74f && sp > 0 && sp < 820 && b->r < o->r * 1.9f && !onTop(o) && !b->block == !o->block) { spray(b->x, b->y + b->r * .8f, b->r * .5f, 0, -30, 90, 40); attach(b, o, 0, -sum * (b->block ? .985f : .86f)); return; }   // landed on top: it sticks
        if (sp > 200 && top->st != Ball::HELD && strike(b, o, nx, ny, sp)) return;
        if (!(o = find(oid))) continue; if (lone(o) && o->st == Ball::REST && sp > 45) { o->st = Ball::FREE; o->idle = 0; fixed = false; }
        float mb = 1 / (b->r * b->r), mo = fixed || !lone(o) ? 0 : 1 / (o->r * o->r), k = mb / (mb + mo), over = (sum - d); b->x += nx * over * k; b->y += ny * over * k; if (mo) { o->x -= nx * over * (1 - k); o->y -= ny * over * (1 - k); }
        if (sp > 0) {
            float jn = sp * (sp > 200 ? 1.14f : 1.f), tx = -ny, ty = nx, vt = (b->vx - ovx) * tx + (b->vy - ovy) * ty + b->w * b->r + (mo ? o->w * o->r : 0), jt = clampf(-vt / 3, -.55f * jn, .55f * jn);
            b->vx += (nx * jn + tx * jt) * k; b->vy += (ny * jn + ty * jt) * k; if (spins) b->w += 2 * jt * k / b->r;
            if (mo) { o->vx -= (nx * jn + tx * jt) * (1 - k); o->vy -= (ny * jn + ty * jt) * (1 - k); o->w += 2 * jt * (1 - k) / o->r; o->idle = 0; }
        }
        if (ny < -.3f) rests = true;
    }
    if (rests && len(b->vx, b->vy) < 42) { b->idle += h; if (b->idle > .16f) { Surf *s = surfOf(b->on); float nx, ny, pen; b->y += 1.5f; bool g = s && touch(*b, *s, nx, ny, pen); b->y -= 1.5f; b->vx = b->vy = b->w = 0; if (g) { b->st = Ball::REST; b->sunk = 0; b->sunk = max(0.f, s->T - (b->y + b->r)); } } }
    else b->idle = 0;
}
static int magnet = 0; static float magX, magY;
static void stepBalls(float dt) {
    for (auto &p : balls) {   // stuck balls ease into place; knocked ones sway
        Ball *b = p.get(); if (b->parent) { float k = 1 - expf(-dt * 13); b->ox += (b->tx - b->ox) * k; b->oy += (b->ty - b->oy) * k; if (!b->block) b->ang *= 1 - k * .6f; }
        b->leanV += (-150 * b->lean - 7.5f * b->leanV) * dt; b->lean = clampf(b->lean + b->leanV * dt, -.42f, .42f);
        for (float &g : b->grow) if (g < 1) g = min(1.f, g + dt * 2.4f); b->wave = max(0.f, b->wave - dt); b->hurt = max(0.f, b->hurt - dt);
        if (b->deco & FACE) { float dx = mouseX - b->x, dy = mouseY - b->y, d = len(dx, dy) + 60, k = min(1.f, dt * 7); b->look += (dx / d - b->look) * k; b->lookY += (dy / d - b->lookY) * k; b->blink -= dt; if (b->blink < 0) b->blink = rnd(1.8f, 6); if (!b->wave && rnd() < dt * .02f) for (auto &q : balls) if (root(q.get()) == root(b)) q->wave = 2.4f; }
        if (b->revenge > 0 && (b->revenge -= dt) <= 0) { b->revenge = 0; float T = clampf(len(mouseX - b->x, mouseY - b->y) / 900, .45f, 1.1f), sx = b->x + b->r * (mouseX > b->x ? 1.6f : -1.6f), sy = b->y - b->r * .7f; shots.push_back({sx, sy, (mouseX - sx) / T, (mouseY - sy) / T - .5f * GRAV * T, T}); b->wave = .5f; }
    }
    vector<int> roots; for (auto &b : balls) if (!b->parent) roots.push_back(b->id);
    for (int id : roots) {
        Ball *b = find(id); if (!b || b->parent) continue;
        if (b->st == Ball::HELD) {
            float wx = mouseX + grabX, wy = mouseY + grabY, quick = len(mouseX - lastMX, mouseY - lastMY) / max(dt, .001f); magnet = 0;
            if (quick < 1500) { float best = 1e9f, tx, ty, off; for (auto &o : balls) if (!inTree(o.get(), b) && root(o.get())->st == Ball::REST && spot(b, o.get(), wx, wy, tx, ty, off) && off < best) { best = off; magnet = o->id; magX = tx; magY = ty; } }
            if (Ball *o = find(magnet)) { wx = o->x + magX; wy = o->y + magY; }
            float k = 1 - expf(-dt * (magnet ? 20 : 46 - b->r * .22f)), ox = b->x, oy = b->y, vx0 = b->vx; b->x += (wx - b->x) * k; b->y += (wy - b->y) * k;
            Surf *under = nullptr; float nx, ny, pen;   // it rides on the snow, not through it
            if (!magnet) { for (auto &s : surfs) if (oy < s->T && touch(*b, *s, nx, ny, pen)) { b->y -= pen; under = s.get(); } if (touch(*b, ground, nx, ny, pen)) { b->y -= pen; under = &ground; } }
            float moved = b->x - ox; if (under && !hasKids(b)) { if (!b->block) b->ang += moved / b->r; gather(b, *under, fabsf(moved)); if (fabsf(moved) > 5 && rnd() < .5f) drop(b->x - (moved > 0 ? b->r : -b->r) * .6f, b->y + b->r * .7f, -moved * 5, rnd(-120, -30), 8); }
            b->vx = (b->x - ox) / max(dt, .001f); b->vy = (b->y - oy) / max(dt, .001f); for (auto &q : balls) if (q.get() != b && inTree(q.get(), b)) q->leanV -= clampf(b->vx - vx0, -500, 500) * .004f;
            place(b); continue;
        }
        if (b->st == Ball::REST) {
            Surf *s = surfOf(b->on); int c = s ? colAt(*s, b->x) : -1;
            if (!s || (b->on && (c < 0 || c >= (int)s->h.size()))) { b->st = Ball::FREE; b->on = nullptr; b->idle = 0; }
            else {
                float slope = (depthAt(*s, b->x + b->r) - depthAt(*s, b->x - b->r)) / (2 * b->r); if (lone(b) && !b->block && fabsf(slope) > .95f) { b->st = Ball::FREE; b->idle = 0; continue; }   // too steep to stay
                b->y += (standOn(*b, *s) - b->r - b->y) * min(1.f, dt * 9); place(b);
            }
        }
    }
    float fastest = 0, least = RMAX; roots.clear(); for (auto &b : balls) if (!b->parent && b->st == Ball::FREE) { roots.push_back(b->id); fastest = max(fastest, len(b->vx, b->vy)); least = min(least, b->r); }
    if (!roots.empty()) { int n = int(clampf(ceilf(dt * max(240.f, fastest / (least * .5f))), 1, 24)); for (int i = 0; i < n; i++) for (int id : roots) stepLoose(id, dt / n); for (int id : roots) if (Ball *b = find(id)) if (!b->parent) place(b); }
    for (size_t i = 0; i < shots.size();) {   // snowballs the snowmen throw
        Shot &s = shots[i]; s.vy += GRAV * dt; s.x += s.vx * dt; s.y += s.vy * dt; s.t -= dt; if (s.t > 0) { i++; continue; }
        splats.push_back({s.x, s.y, rnd(24, 34), 0, uint32_t(rnd() * 1e6f)}); spray(s.x, s.y, 8, s.vx * .1f, -60, 240, 420); shots.erase(shots.begin() + i);
    }
    for (size_t i = 0; i < splats.size();) { splats[i].age += dt; if (splats[i].age > 2.2f) splats.erase(splats.begin() + i); else i++; }
}

// ---------- falling snow ----------
static void newFlake(Bit &f, bool any) {
    float z = rnd(); z *= z * z; f = {rnd(-60.f, W + 60.f), any ? rnd(0.f, float(H)) : rnd(-60.f, -4.f), 0, 36 + z * 88, 1.f + z * 4.2f, 24 + z * 44, rnd() * 6.28f, true};
}
static void stepBits(float dt) {
    int want = FLAKES[snowfall] * max(1, W) / 1920, have = 0; float t = float(now_), gust = powf(max(0.f, sinf(t * .13f)), 8) * 130 * (sinf(t * .05f) > 0 ? 1 : -1), wind = sinf(t * .11f) * 16 + gust + (snowfall == 2 ? 90 : 0);
    float mvx = clampf((mouseX - lastMX) / max(dt, .004f), -2500, 2500), mvy = clampf((mouseY - lastMY) / max(dt, .004f), -2500, 2500);
    for (size_t i = 0; i < bits.size();) {
        Bit b = bits[i]; bool dead = false, big = !b.flake && b.r > 3.3f; float py = b.y;
        if (b.flake) {
            if (++have > want) dead = true;
            float dx = b.x - mouseX, dy = b.y - mouseY, near = expf(-(dx * dx + dy * dy) / 6000);   // the cursor stirs the air
            b.vx += mvx * near * dt * 5; float lift = mvy * near * .25f;
            float eddy = sinf(b.y * .009f + t * .8f + b.ph) * 20 + sinf(b.x * .006f - t * .5f) * 16, fall = (snowfall == 2 ? 1.7f : 1.f) * (1 + .22f * sinf(t * 1.7f + b.ph * 3));
            b.vx *= expf(-dt * 1.8f); b.x += (b.vx + wind * (.4f + b.r * .22f) + eddy) * dt; b.y += (b.vy * fall + lift) * dt;
            if (b.x < -70) b.x += W + 130; if (b.x > W + 70) b.x -= W + 130;
        } else {
            float air = 2.6f / b.r; b.vy += (GRAV * .75f - b.vy * air * 1.6f) * dt; b.vx += (wind * .3f - b.vx) * min(1.f, air * dt); b.x += b.vx * dt; b.y += b.vy * dt; if (b.x < 0 || b.x > W) { b.x = clampf(b.x, 0.f, W - 1.f); b.vx *= -.3f; }
            for (auto &o : balls) { float dx = b.x - o->x, dy = b.y - o->y, d = dx * dx + dy * dy; if (d < o->r * o->r) { d = sqrtf(d) + .01f; float nx = dx / d, ny = dy / d, vn = b.vx * nx + b.vy * ny; b.x = o->x + nx * o->r; b.y = o->y + ny * o->r; if (vn < 0) { b.vx -= nx * vn * 1.15f; b.vy -= ny * vn * 1.15f; } break; } }   // runs off a ball
        }
        float vol = b.vol * (b.flake ? fast : 1);
        auto settle = [&](Surf &s) { addSnow(s, b.x, big ? vol * .7f : vol, b.flake); if (big) for (int q = 0; q < 3; q++) drop(b.x, py - 3, rnd(-90, 90) + b.vx * .2f, rnd(-150, -40), vol * .1f); dead = true; };
        if (!dead) for (auto &w : wins) {
            Surf *s = surfOf(w.hw); if (!s || !s->hw || b.x < s->L || b.x >= s->R) continue; int c = colAt(*s, b.x); if (!open(*s, c)) continue;
            float top = s->T - s->h[c]; if (b.y >= top && py < top + 12) { settle(*s); break; }
        }
        if (!dead && b.x >= 0 && b.x < W && b.y >= topAt(ground, b.x)) settle(ground);
        if (!dead && b.flake) {
            for (auto &w : wins) if (b.x >= w.L && b.x < w.R && b.y >= w.T && b.y < w.B) { dead = behind || !w.zoomed; break; }
            if (!dead) for (auto &o : balls) { float dx = b.x - o->x, dy = b.y - o->y; if (dx * dx + dy * dy < o->r * o->r) { dead = true; break; } }
        }
        if (b.y > H + 80) dead = true;
        if (!dead) { bits[i++] = b; continue; }
        if (b.flake && have <= want) { newFlake(bits[i], false); i++; } else { bits[i] = bits.back(); bits.pop_back(); if (b.flake) have--; }
    }
    for (; have < want; have++) { Bit f; newFlake(f, now_ < 1); bits.push_back(f); }
}

// ---------- drawing (premultiplied BGRA) ----------
struct Rgb { float r, g, b; };
static Rgb mixc(Rgb a, Rgb b, float t) { return {a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t}; }
static inline void put(int x, int y, Rgb c, float a) {
    uint32_t &p = px[y * W + x]; if (a >= .996f) { p = 0xff000000u | uint32_t(c.r) << 16 | uint32_t(c.g) << 8 | uint32_t(c.b); return; }
    float k = 1 - a; uint32_t q = p;
    p = uint32_t(a * 255 + (q >> 24) * k) << 24 | uint32_t(c.r * a + ((q >> 16) & 255) * k) << 16 | uint32_t(c.g * a + ((q >> 8) & 255) * k) << 8 | uint32_t(c.b * a + (q & 255) * k);
}
static void mark(int x0, int y0, int x1, int y1);
template <class F> static void paint(float x0, float y0, float x1, float y1, F f) {
    int a = max(0, int(x0)), b = min(W - 1, int(x1) + 1), c = max(0, int(y0)), d = min(H - 1, int(y1) + 1);
    if (b < a || d < c) return; mark(a, c, b + 1, d + 1);
    for (int y = c; y <= d; y++) for (int x = a; x <= b; x++) f(x, y, x + .5f, y + .5f);
}
static void dot(float cx, float cy, float r, Rgb c, float a = 1) { paint(cx - r - 1, cy - r - 1, cx + r + 1, cy + r + 1, [&](int x, int y, float X, float Y) { float v = clampf(r + .5f - len(X - cx, Y - cy), 0, 1) * a; if (v > .01f) put(x, y, c, v); }); }
static void stick(float ax, float ay, float bx, float by, float w0, float w1, Rgb c) {   // a line that tapers from w0 to w1
    float m = max(w0, w1) + 1, dx = bx - ax, dy = by - ay, l = dx * dx + dy * dy + .001f;
    paint(min(ax, bx) - m, min(ay, by) - m, max(ax, bx) + m, max(ay, by) + m, [&](int x, int y, float X, float Y) { float t = clampf(((X - ax) * dx + (Y - ay) * dy) / l, 0, 1); float v = clampf(w0 + (w1 - w0) * t + .5f - len(X - ax - dx * t, Y - ay - dy * t), 0, 1); if (v > .01f) put(x, y, c, v); });
}
static void mark(int x0, int y0, int x1, int y1) { for (int y = max(0, y0); y < min(H, y1); y++) { spanA[y] = min(spanA[y], max(0, x0)); spanB[y] = max(spanB[y], min(W, x1)); } }
static uint32_t grit(int x, int y) { uint32_t h = x * 374761393u + y * 668265263u; h = (h ^ (h >> 13)) * 1274126177u; return (h ^ (h >> 16)) & 255; }
static float grain(int x, int y) { uint32_t h = x * 374761393u + y * 668265263u; h = (h ^ (h >> 13)) * 1274126177u; return ((h ^ (h >> 16)) & 255) / 255.f; }
static const Rgb WHITE{255, 255, 255}, COOL{190, 209, 238}, RIM{150, 174, 212};

static void drawDrift(const Surf &s) {
    int n = s.h.size(), x0 = max(0, int(s.L)), x1 = min(W, int(s.R)); float tw = float(now_);
    static uint8_t tone[18][512][3]; static bool made = false;   // colour by slope and depth, worked out once
    if (!made) { made = true; for (int k = 0; k < 18; k++) for (int d = 0; d < 512; d++) { Rgb c = mixc(WHITE, COOL, clampf(clampf((d - 4) / 60.f, 0, 1) + k * .02f * expf(-d / 15.f) * 1.3f, 0, 1)); tone[k][d][0] = uint8_t(c.r); tone[k][d][1] = uint8_t(c.g); tone[k][d][2] = uint8_t(c.b); } }
    for (int x = x0; x < x1; x++) {
        float f = (x + .5f - s.L) / COL - .5f; int i = int(floorf(f)); float t = f - i; int a = clampf(i, 0, n - 1), b = clampf(i + 1, 0, n - 1);
        if (!s.vis[a]) continue; float h = s.h[a] + (s.h[b] - s.h[a]) * t; if (h < .4f) continue;
        float slope = clampf((s.sm[b] - s.sm[a]) / COL + (s.sm[min(n - 1, b + 2)] - s.sm[max(0, a - 2)]) / (COL * 5), -1.2f, 1.2f), lit = 1 - clampf(.10f - slope * .16f, 0, .34f);   // light from the upper left
        float top = s.T - h; int y0 = max(0, int(top)), y1 = min(H, int(ceilf(s.T))); mark(x, y0, x + 1, y1);
        const auto &col = tone[int(clampf((1 - lit) * 50, 0, 17))]; int gx = x - int(s.L), gy = int(s.T);
        for (int y = y0; y < y1; y++) {
            float d = y + 1 - top; const uint8_t *q = col[min(511, int(d))];
            if (d < 2.4f) { put(x, y, mixc(RIM, {float(q[0]), float(q[1]), float(q[2])}, clampf((d - .5f) / 1.8f, 0, 1)), clampf(d, 0, 1)); continue; }
            uint32_t g = grit(gx, gy - y); int k = int(g & 7) - 3, R = min(255, q[0] + k), G = min(255, q[1] + k), B = q[2];
            if (g > 253 && d < 40 && sinf(tw * 2.2f + (x * 7 + y * 13) % 63) > .2f) R = G = B = 255;
            px[size_t(y) * W + x] = 0xff000000u | uint32_t(R) << 16 | uint32_t(G) << 8 | uint32_t(B);
        }
    }
}
static const Rgb SCARVES[6] = {{205, 52, 58}, {42, 122, 92}, {44, 96, 178}, {226, 142, 38}, {130, 70, 160}, {30, 140, 160}};
static Rgb shade(Rgb c, float k) { return {c.r * k, c.g * k, c.b * k}; }
static void drawBall(Ball &b, bool glow) {
    float r = b.r, A = b.ang + b.rot, ca = cosf(A), sa = sinf(A), t = float(now_); const Rgb dark{38, 40, 52}, wood{104, 70, 48}, red = SCARVES[b.style / 3 % 6];
    float g = 1, au = 0, av = 0; auto pop = [&](int k, float u, float v) { float q = clampf(b.grow[k], 0, 1), z = q - 1; g = q <= 0 ? 0 : 1 + 2.7f * z * z * z + 1.7f * z * z; au = u; av = v; return b.deco >> k & 1 && g > .02f; };   // pops in with a little overshoot
    auto P = [&](float u, float v, float &X, float &Y) { u = au + (u - au) * g; v = av + (v - av) * g; X = b.x + (u * ca - v * sa) * r; Y = b.y + (u * sa + v * ca) * r; };
    auto S = [&](float u0, float v0, float u1, float v1, float w0, float w1, Rgb c) { float a, d, e, f; P(u0, v0, a, d); P(u1, v1, e, f); stick(a, d, e, f, w0 * r * g, w1 * r * g, c); };
    auto D = [&](float u, float v, float w, Rgb c) { float X, Y; P(u, v, X, Y); dot(X, Y, max(1.1f, w * r * g), c); };
    if (pop(3, 0, 0)) for (float q : {-1.f, 1.f}) {
        float lift = b.hurt > 0 ? -.7f : b.wave > 0 && q > 0 ? -.55f + .38f * sinf(t * 11) : .05f * sinf(t * 1.3f + q), c = cosf(lift), s = sinf(lift);
        auto J = [&](float u0, float v0, float u1, float v1, float w0, float w1) { auto R = [&](float &u, float &v) { float a = u, d = v + .1f; u = .82f + a * c - d * s; v = -.1f + a * s + d * c; }; R(u0, v0); R(u1, v1); S(q * u0, v0, q * u1, v1, w0, w1, wood); };
        J(-.1f, -.1f, .92f, -.6f, .05f, .03f); J(.62f, -.45f, .72f, -.92f, .03f, .018f); J(.72f, -.5f, 1.1f, -.46f, .03f, .018f);
    }
    if (glow) paint(b.x - r - 12, b.y - r - 12, b.x + r + 12, b.y + r + 12, [&](int x, int y, float X, float Y) { float d = len(X - b.x, Y - b.y) - r; if (d > 0 && d < 11) put(x, y, {120, 190, 255}, (1 - d / 11) * (.5f + .2f * sinf(t * 9))); });
    float seed_ = b.id * 1.7f; auto same = [](float p, float q) { return fabsf(p - q) < .03f; };
    if (!(same(b.kx, b.x) && same(b.ky, b.y) && same(b.kr, r) && fabsf(b.ka - A) * r < .1f && b.kb == b.block && !b.pic.empty())) {
        b.kx = b.x; b.ky = b.y; b.kr = r; b.ka = A; b.kb = b.block; b.px0 = int(floorf(b.x - r * 1.05f)) - 1; b.py0 = int(floorf(b.y - r * 1.05f)) - 1; b.pw = b.ph = int(r * 2.1f) + 4; b.pic.assign(size_t(b.pw) * b.ph, 0);
        auto fill = [&](auto f) { for (int y = 0; y < b.ph; y++) for (int x = 0; x < b.pw; x++) f(x, y, b.px0 + x + .5f, b.py0 + y + .5f); };
        auto put = [&](int x, int y, Rgb c, float a) { b.pic[size_t(y) * b.pw + x] = uint32_t(a * 255) << 24 | uint32_t(c.r) << 16 | uint32_t(c.g) << 8 | uint32_t(c.b); };
    fill([&](int x, int y, float X, float Y) {
        float dx = X - b.x, dy = Y - b.y, lx = dx * ca + dy * sa, ly = -dx * sa + dy * ca, d;
        if (b.block) { float q = r * .14f, ax = max(0.f, fabsf(lx) - (r - q)), ay = max(0.f, fabsf(ly) - (r - q)); d = len(ax, ay) - q; }
        else { float l = len(dx, dy); d = l - r; if (d > r * .06f + 1) return; if (d > -r * .1f - 2) { float a = atan2f(ly, lx); d -= r * (.010f * sinf(a * 3 + seed_) + .006f * sinf(a * 7 + seed_ * 2) + .004f * sinf(a * 13 + seed_)); } }   // hand-packed, not perfectly round
        float a = clampf(.5f - d, 0, 1); if (a <= 0) return;
        float nx = dx / r, ny = dy / r, nz = sqrtf(max(0.f, 1 - nx * nx - ny * ny)), l = b.block ? .82f - ny * .16f - nx * .1f : clampf(.34f - nx * .42f - ny * .56f + nz * .42f, 0, 1), bounce_ = clampf(ny * .5f, 0, .3f);
        Rgb c = mixc({146, 170, 214}, WHITE, clampf(l + bounce_ * .5f, 0, 1));
        float gr = r > 9 ? 2.f : 1.5f, k = (grain(int(floorf(lx / gr)), int(floorf(ly / gr))) - .5f) * 12 + (grain(int(floorf(lx / 6)) + 99, int(floorf(ly / 6)) + b.id) - .5f) * 7; c.r = clampf(c.r + k, 0, 255); c.g = clampf(c.g + k, 0, 255); c.b = clampf(c.b + k * .4f, 0, 255);
        if (d > -1.6f) c = mixc(c, RIM, .5f); put(x, y, c, a);
    });
    }
    mark(b.px0, b.py0, b.px0 + b.pw, b.py0 + b.ph);
    for (int y = max(0, b.py0); y < min(H, b.py0 + b.ph); y++) for (int x = max(0, b.px0); x < min(W, b.px0 + b.pw); x++) {
        uint32_t c = b.pic[size_t(y - b.py0) * b.pw + x - b.px0], a = c >> 24; if (a == 255) px[size_t(y) * W + x] = c; else if (a) put(x, y, {float(c >> 16 & 255), float(c >> 8 & 255), float(c & 255)}, a / 255.f);
    }
    for (auto &k : balls) if (k->parent == b.id && !k->block && k->oy < 0) paint(k->x - k->r, k->y, k->x + k->r, k->y + k->r * 1.25f, [&](int x, int y, float X, float Y) {   // the shadow of the ball above
        if (len(X - b.x, Y - b.y) > r - 1) return; float d = len(X - k->x, Y - k->y) - k->r; if (d > -2 && d < k->r * .22f) put(x, y, {112, 138, 186}, .42f * (1 - max(0.f, d) / (k->r * .22f))); });
    if (pop(4, 0, 0)) for (float v : {-.36f, .02f, .4f}) { D(.02f, v + .015f, .088f, {24, 26, 34}); D(0, v, .08f, dark); D(-.025f, v - .03f, .022f, {130, 136, 155}); }
    if (pop(0, 0, 0)) {
        float u = b.look * .13f, v = b.lookY * .07f, open_ = b.blink < .13f ? .25f : 1;
        for (float q : {-1.f, 1.f}) { float ex = u + q * .3f, ey = -.24f + v; if (b.hurt > 0) { S(ex - .08f, ey - .08f, ex + .08f, ey + .08f, .03f, .03f, dark); S(ex - .08f, ey + .08f, ex + .08f, ey - .08f, .03f, .03f, dark); } else if (open_ < 1) S(ex - .08f, ey, ex + .08f, ey, .03f, .03f, dark); else { D(ex, ey, .1f, dark); D(ex - .03f, ey - .04f, .03f, WHITE); } }
        if (b.hurt > 0) D(u, .46f + v, .12f, dark); else { float smile = b.wave > 0 ? .075f : .05f; for (int i = -3; i <= 3; i++) D(u + i * .115f, .5f + v - i * i * smile * .42f, .045f, dark); }
        float s = b.look >= 0 ? 1.f : -1.f, nose = .3f + .42f * fabsf(b.look); S(u * 1.3f, .1f + v, u * 1.3f + s * nose, .15f + v * 1.6f, .125f, .02f, {232, 116, 34}); S(u * 1.3f - .02f, .06f + v, u * 1.3f + s * nose * .7f, .115f + v * 1.6f, .045f, .01f, {252, 160, 84});
    }
    if (pop(2, 0, .8f)) { float f = sinf(t * 2.1f + b.id) * .05f - b.lean * 1.5f; S(.42f, .84f, .55f + f, 1.4f, .13f, .15f, shade(red, .8f)); S(.55f + f, 1.4f, .56f + f, 1.44f, .15f, .15f, shade(red, .72f)); S(-.72f, .72f, 0, .92f, .15f, .165f, red); S(0, .92f, .72f, .72f, .165f, .15f, red); for (float q : {-.45f, 0.f, .45f}) S(q, .72f + .1f * (1 - fabsf(q) * 1.6f), q + .04f, .98f + .03f * (1 - fabsf(q)), .028f, .028f, mixc(red, WHITE, .75f)); }
    if (pop(1, 0, -.75f)) {
        float hop = b.hurt > 0 ? -.5f * sinf(min(1.f, b.hurt / .7f) * PI) : 0; int kind = b.style % 3; Rgb band = red;
        auto H_ = [&](float u0, float v0, float u1, float v1, float w0, float w1, Rgb c) { S(u0, v0 + hop, u1, v1 + hop, w0, w1, c); };
        if (kind == 0) { for (float v = -.8f; v > -1.6f; v -= .05f) H_(-.42f - (v + .8f) * .05f, v, .42f + (v + .8f) * .05f, v, .06f, .06f, dark); H_(-.34f, -1.5f, -.34f, -1.05f, .035f, .035f, {74, 78, 96}); H_(-.43f, -.96f, .43f, -.96f, .07f, .07f, band); H_(-.78f, -.78f, .78f, -.78f, .07f, .07f, dark); }
        else if (kind == 1) { for (float v = -.78f; v > -1.32f; v -= .05f) { float q = (v + .74f) / .6f, w = .66f * sqrtf(max(0.f, 1 - q * q)); H_(-w, v, w, v, .055f, .055f, band); } H_(-.7f, -.74f, .7f, -.74f, .13f, .13f, mixc(band, WHITE, .72f)); for (float q : {-.5f, -.25f, 0.f, .25f, .5f}) H_(q, -.83f, q, -.65f, .022f, .022f, mixc(band, WHITE, .4f)); H_(0, -1.42f, 0, -1.43f, .17f, .17f, WHITE); H_(.03f, -1.38f, .03f, -1.38f, .1f, .1f, {226, 234, 248}); }
        else { float sway = sinf(t * 1.6f) * .05f - b.lean; for (int i = 0; i <= 14; i++) { float q = i / 14.f, w = .6f * (1 - q) + .06f, cx = q * q * (.62f + sway); H_(cx - w, -.82f - q * .72f + q * q * .2f, cx + w, -.82f - q * .72f + q * q * .2f, .075f, .075f, {200, 34, 44}); } H_(-.66f, -.76f, .66f, -.76f, .14f, .14f, {246, 249, 255}); H_(.68f + sway, -1.3f, .69f + sway, -1.29f, .15f, .15f, WHITE); }
    }
}
static void drawTree(Ball *b, int magnetised, int guard = 0) { drawBall(*b, b->id == magnetised); if (guard < 300) for (size_t i = 0; i < balls.size(); i++) if (balls[i]->parent == b->id) drawTree(balls[i].get(), magnetised, guard + 1); }
static void drawFlake(const Bit &b) {
    if (b.flake && b.r > 3.6f) { float a = b.ph + float(now_) * .5f * sinf(b.ph * 7), r = b.r * 1.35f; for (int i = 0; i < 3; i++, a += PI / 3) { float c = cosf(a) * r, s = sinf(a) * r; stick(b.x - c, b.y - s, b.x + c, b.y + s, .75f, .75f, WHITE); } dot(b.x, b.y, r * .34f, WHITE); return; }
    if (!b.flake && b.r > 3.3f) { float a = b.ph + b.x * .03f; dot(b.x + cosf(a) * b.r * .35f, b.y + sinf(a) * b.r * .35f, b.r * .75f, {214, 226, 246}); dot(b.x - 1, b.y - 1, b.r * .8f, {246, 250, 255}); return; }
    dot(b.x, b.y, b.r, b.r > 1.6f ? WHITE : Rgb{235, 242, 255}, b.flake ? .5f + b.r * .13f : .95f);
}
static void render() {
    for (int y = 0; y < H; y++) if (spanB[y] > spanA[y]) { memset(px + size_t(y) * W + spanA[y], 0, size_t(spanB[y] - spanA[y]) * 4); spanA[y] = W; spanB[y] = 0; }
    for (auto &b : bits) if (b.flake) drawFlake(b);
    Ball *h = find(held); int glow = magnet && h ? h->id : 0;
    for (size_t i = 0; i < balls.size(); i++) if (!balls[i]->parent && balls[i].get() != h) drawTree(balls[i].get(), 0);
    for (auto it = surfs.rbegin(); it != surfs.rend(); ++it) drawDrift(**it);
    drawDrift(ground);
    for (auto &b : bits) if (!b.flake) drawFlake(b);
    if (h) drawTree(h, glow);
    for (auto &s : shots) { dot(s.x, s.y, 10, {190, 208, 238}); dot(s.x - 1.5f, s.y - 1.5f, 8.5f, WHITE); }
    for (auto &s : splats) {   // a snowball that hit the glass, sliding down as it fades
        float fade = clampf((2.2f - s.age) / .9f, 0, 1), slip = s.age * s.age * 9; uint32_t q = s.seed;
        for (int i = 0; i < 15; i++) { q = q * 1664525u + 1013904223u; float a = (q >> 8 & 255) / 40.6f, d = i ? (.35f + (q >> 16 & 255) / 300.f) * s.r : 0, z = i ? s.r * (.14f + (q >> 24) / 900.f) : s.r * .72f; dot(s.x + cosf(a) * d, s.y + sinf(a) * d + slip * (1 + (i % 4) * .5f), z, i % 3 ? WHITE : Rgb{226, 236, 252}, fade * .92f); }
    }
    POINT src{0, 0}, dst{OX, OY}; SIZE sz{W, H}; BLENDFUNCTION bf{AC_SRC_OVER, 0, 255, AC_SRC_ALPHA};
    double t = clockNow(); UpdateLayeredWindow(gWnd, nullptr, &dst, &sz, memDC, &src, 0, &bf, ULW_ALPHA); handing += clockNow() - t;
}

// ---------- the mouse ----------
static Ball *ballAt(float x, float y) { for (size_t i = balls.size(); i--;) { Ball *b = balls[i].get(); if (b->block ? max(fabsf(x - b->x), fabsf(y - b->y)) < b->r : len(x - b->x, y - b->y) < b->r) return b; } return nullptr; }
static Surf *driftAt(float x, float y) {
    auto in = [&](Surf &s) { int c = colAt(s, x); return open(s, c) && s.h[c] > 3.5f && y >= s.T - s.h[c] && y <= s.T; };
    if (in(ground)) return &ground; for (auto &s : surfs) if (in(*s)) return s.get(); return nullptr;
}
static void setThrough(bool t) {
    if (t == through) return; through = t; LONG ex = GetWindowLongW(gWnd, GWL_EXSTYLE);
    SetWindowLongW(gWnd, GWL_EXSTYLE, t ? ex | WS_EX_TRANSPARENT : ex & ~WS_EX_TRANSPARENT);
}
static void readMouse() {
    lastMX = mouseX; lastMY = mouseY; POINT p; if (GetCursorPos(&p)) { mouseX = p.x - OX; mouseY = p.y - OY; }
    double c = clockNow(); trail.push_back({mouseX, mouseY, c}); while (trail.size() > 2 && c - trail[0].t > .075) trail.erase(trail.begin());
    // Clicks go straight to whatever is underneath, unless the cursor is on snow you can grab.
    bool buttonDown = (GetAsyncKeyState(VK_LBUTTON) | GetAsyncKeyState(VK_RBUTTON)) & 0x8000;
    if (!held && !(buttonDown && through)) setThrough(!(ballAt(mouseX, mouseY) || driftAt(mouseX, mouseY)));
}
static void grab() {
    if (Ball *b = ballAt(mouseX, mouseY)) { detach(b); b->st = Ball::HELD; b->on = nullptr; b->vx = b->vy = b->w = 0; held = b->id; grabX = b->x - mouseX; grabY = b->y - mouseY; }
    else if (Surf *s = driftAt(mouseX, mouseY)) {
        float got = takeSnow(*s, mouseX, 26, 620); if (got < 40) return;
        auto n = std::make_unique<Ball>(); n->id = nextId++; n->x = mouseX; n->y = mouseY; n->r = clampf(sqrtf(got * 1.2f / PI), 7, 15); n->st = Ball::HELD; n->style = int(rnd() * 17.99f); held = n->id; grabX = grabY = 0; spray(mouseX, mouseY - 6, 10, 0, -70, 90, 60); balls.push_back(std::move(n));
        if (balls.size() > 250) for (auto &o : balls) if (lone(o.get()) && o->id != held) { crumble(o.get()); break; }
    }
    if (held) { SetCapture(gWnd); trail.clear(); trail.push_back({mouseX, mouseY, clockNow()}); }
}
static void letGo() {
    Ball *b = find(held); held = 0; if (!b) return; b->st = Ball::FREE; b->on = nullptr; b->idle = 0; b->vx = b->vy = 0;
    if (Ball *o = find(magnet)) { magnet = 0; attach(b, o, magX, magY); return; }
    if (trail.size() > 1) { float t = max(.02f, float(clockNow() - trail[0].t)), k = clampf(1.15f - b->r / 170, .55f, 1.1f); b->vx = clampf((mouseX - trail[0].x) / t * k, -3200, 3200); b->vy = clampf((mouseY - trail[0].y) / t * k, -3200, 3200); b->w = b->vx / b->r * .35f; }
    if (len(b->vx, b->vy) < 60) b->vx = b->vy = b->w = 0;
    for (auto &w : wins) if (b->x > w.L && b->x < w.R && b->y > w.T && b->y < w.B) { b->skip = w.hw; break; }   // let go over a window: it falls in front of it
}

static bool keep = true; static bool installed(); static void uninstall();
// ---------- menus ----------
static void ballMenu(int id) {
    Ball *b = find(id); if (!b) return; HMENU m = CreatePopupMenu(); auto item = [&](int i, const wchar_t *t, int f) { AppendMenuW(m, MF_STRING | (b->deco & f ? MF_CHECKED : 0), i, t); };
    item(ID_FACE, L"Face and carrot nose", FACE); item(ID_HAT, L"Hat", HAT); item(ID_SCARF, L"Scarf", SCARF); item(ID_ARMS, L"Stick arms", ARMS); item(ID_BUTTONS, L"Buttons", BUTTONS);
    AppendMenuW(m, MF_SEPARATOR, 0, nullptr); AppendMenuW(m, MF_STRING, ID_SHAPE, b->block ? L"Turn into a ball" : L"Turn into a building block"); AppendMenuW(m, MF_STRING, ID_CRUMBLE, L"Crumble it"); if (b->deco & (HAT | SCARF)) AppendMenuW(m, MF_STRING, ID_STYLE, L"Change his outfit");
    POINT p; GetCursorPos(&p); SetForegroundWindow(gWnd); int c = TrackPopupMenu(m, TPM_RETURNCMD | TPM_NONOTIFY, p.x, p.y, 0, gWnd, nullptr); DestroyMenu(m);
    b = find(id); if (!b || !c) return;
    if (c == ID_CRUMBLE) crumble(b); else if (c == ID_SHAPE) { b->block = !b->block; b->ang = 0; } else if (c == ID_STYLE) { int s = (b->style + 4) % 18; Ball *t = root(b); for (auto &k : balls) if (root(k.get()) == t) { k->style = s; k->grow[1] = k->grow[2] = 0; } } else { b->deco ^= 1 << (c - ID_FACE); b->grow[c - ID_FACE] = 0; b->ang = 0; b->manual = true; }
}
static void help() {
    MessageBoxW(gWnd, L"Snow falls and piles up along the bottom of your screen and on top of your open windows.\n\n"
        L"\x2022  Scoop: click a pile of snow and drag to pick up a snowball.\n\x2022  Grow it: keep rolling it along the snow.\n"
        L"\x2022  Snowman: hold a ball over another. When it glows blue, let go. Two or three balls make a snowman.\n"
        L"\x2022  Throw: let go while the mouse is moving. Careful, snowmen throw back.\n\x2022  Right-click a ball to change his outfit or make it a square building block.\n"
        L"\x2022  Shake: drag a window quickly and the snow falls off.\n\nYour snowmen are still there next time.\n\nClick the snowflake by the clock for settings or to exit.", L"SnowDesk", MB_OK | MB_ICONINFORMATION | MB_TOPMOST);
}
static NOTIFYICONDATAW nid{};
static void addTray() { nid.cbSize = sizeof nid; nid.hWnd = gWnd; nid.uID = 1; nid.uFlags = NIF_ICON | NIF_MESSAGE | NIF_TIP; nid.uCallbackMessage = TRAY; nid.hIcon = LoadIconW(gInst, MAKEINTRESOURCEW(1)); lstrcpyW(nid.szTip, L"SnowDesk: click for settings"); Shell_NotifyIconW(NIM_ADD, &nid); }
static void trayMenu() {
    HMENU m = CreatePopupMenu(), a = CreatePopupMenu(), d = CreatePopupMenu(), w = CreatePopupMenu();
    const wchar_t *fall[] = {L"Light", L"Normal", L"Blizzard"}, *deep[] = {L"Shallow", L"Medium", L"Deep"};
    for (int i = 0; i < 3; i++) { AppendMenuW(a, MF_STRING | (snowfall == i ? MF_CHECKED : 0), ID_LIGHT + i, fall[i]); AppendMenuW(d, MF_STRING | (depth == i ? MF_CHECKED : 0), ID_SHALLOW + i, deep[i]); }
    AppendMenuW(w, MF_STRING, ID_DAY, L"Snowy sunrise"); AppendMenuW(w, MF_STRING, ID_NIGHT, L"Snowy night"); AppendMenuW(w, MF_STRING | (getInt(L"HaveOld", 0) ? 0 : MF_GRAYED), ID_RESTORE, L"Put my old wallpaper back");
    AppendMenuW(m, MF_POPUP, (UINT_PTR)a, L"Snowfall"); AppendMenuW(m, MF_POPUP, (UINT_PTR)d, L"How deep it piles"); AppendMenuW(m, MF_POPUP, (UINT_PTR)w, L"Winter wallpaper");
    AppendMenuW(m, MF_SEPARATOR, 0, nullptr); AppendMenuW(m, MF_STRING | (behind ? MF_CHECKED : 0), ID_BEHIND, L"Keep the bottom pile behind windows"); AppendMenuW(m, MF_STRING | (hidden ? MF_CHECKED : 0), ID_HIDE, L"Hide the snow"); AppendMenuW(m, MF_STRING | (throwBack ? MF_CHECKED : 0), ID_THROW, L"Snowmen throw back"); AppendMenuW(m, MF_STRING, ID_CLEAR, L"Shovel it all away");
    AppendMenuW(m, MF_SEPARATOR, 0, nullptr); AppendMenuW(m, MF_STRING | (startsUp() ? MF_CHECKED : 0), ID_STARTUP, L"Start with Windows"); AppendMenuW(m, MF_STRING, ID_HELP, L"How to play"); if (installed()) AppendMenuW(m, MF_STRING, ID_REMOVE, L"Uninstall SnowDesk..."); AppendMenuW(m, MF_STRING, ID_EXIT, L"Exit (keeps your snowmen)");
    POINT p; GetCursorPos(&p); SetForegroundWindow(gWnd); int c = TrackPopupMenu(m, TPM_RETURNCMD | TPM_NONOTIFY | TPM_BOTTOMALIGN, p.x, p.y, 0, gWnd, nullptr); PostMessageW(gWnd, WM_NULL, 0, 0); DestroyMenu(m);
    if (c >= ID_LIGHT && c <= ID_BLIZZARD) setInt(L"Snowfall", snowfall = c - ID_LIGHT);
    else if (c >= ID_SHALLOW && c <= ID_DEEP) { setInt(L"Depth", depth = c - ID_SHALLOW); auto trim = [](Surf &s) { for (auto &h : s.h) h = min(h, capOf(s)); }; trim(ground); for (auto &s : surfs) trim(*s); }
    else if (c == ID_BEHIND) setInt(L"Behind", behind = !behind);
    else if (c == ID_THROW) setInt(L"ThrowBack", throwBack = !throwBack);
    else if (c == ID_HIDE) { hidden = !hidden; ShowWindow(gWnd, hidden || away ? SW_HIDE : SW_SHOWNOACTIVATE); }
    else if (c == ID_CLEAR) { balls.clear(); held = 0; std::fill(ground.h.begin(), ground.h.end(), 0.f); for (auto &s : surfs) std::fill(s->h.begin(), s->h.end(), 0.f); bits.erase(std::remove_if(bits.begin(), bits.end(), [](Bit &b) { return !b.flake; }), bits.end()); }
    else if (c == ID_DAY || c == ID_NIGHT) { if (!setWallpaper(c == ID_DAY ? 101 : 102)) MessageBoxW(gWnd, L"Windows didn't let me change the wallpaper.", L"SnowDesk", MB_OK | MB_TOPMOST); }
    else if (c == ID_RESTORE) restoreWallpaper();
    else if (c == ID_STARTUP) setStartup(!startsUp());
    else if (c == ID_HELP) help();
    else if (c == ID_REMOVE) uninstall();
    else if (c == ID_EXIT) DestroyWindow(gWnd);
}

// ---------- keeping the snow between runs ----------
static std::wstring dataDir() { wchar_t d[MAX_PATH]; if (FAILED(SHGetFolderPathW(nullptr, CSIDL_LOCAL_APPDATA, nullptr, 0, d))) return L""; std::wstring p = std::wstring(d) + L"\\SnowDesk"; CreateDirectoryW(p.c_str(), nullptr); return p; }
struct SavedBall { int id, parent, block, deco; float x, r, ang, ox, oy, sunk; int style, manual; };   // files from the first version end at sunk
static const uint32_t OLD = 0x31574e53, MAGIC = 0x32574e53;   // "SNW1", "SNW2"
static void save() {
    std::wstring d = dataDir(); if (d.empty()) return; std::wstring f = d + L"\\snow.dat", t = d + L"\\snow.tmp";
    FILE *o = _wfopen(t.c_str(), L"wb"); if (!o) return;
    uint32_t head[3] = {MAGIC, uint32_t(balls.size()), uint32_t(ground.h.size())}; bool ok = fwrite(head, sizeof head, 1, o) == 1;
    for (auto &b : balls) { SavedBall v{b->id, b->parent, b->block, b->deco, b->x, b->r, b->ang, b->tx, b->ty, b->on || b->st != Ball::REST ? 0 : b->sunk, b->style, b->manual}; ok &= fwrite(&v, sizeof v, 1, o) == 1; }
    ok &= fwrite(ground.h.data(), sizeof(float), ground.h.size(), o) == ground.h.size(); ok &= fclose(o) == 0;
    if (ok) MoveFileExW(t.c_str(), f.c_str(), MOVEFILE_REPLACE_EXISTING);   // swap in whole, so a crash never leaves half a file
}
static void load() {
    FILE *i = _wfopen((dataDir() + L"\\snow.dat").c_str(), L"rb"); if (!i) return;
    uint32_t head[3]; auto fine = [](float v, float a, float b) { return v >= a && v <= b; };
    if (fread(head, sizeof head, 1, i) == 1 && (head[0] == MAGIC || head[0] == OLD) && head[1] <= 300 && head[2] <= 20000) {
        for (uint32_t k = 0; k < head[1]; k++) {
            SavedBall v{}; if (fread(&v, head[0] == OLD ? offsetof(SavedBall, style) : sizeof v, 1, i) != 1) break; if (head[0] == OLD) v.style = v.id * 5;
            if (v.id <= 0 || find(v.id) || !fine(v.r, 3, RMAX) || !fine(v.x, -20000, 20000) || !fine(v.ang, -1e6f, 1e6f) || !fine(v.ox, -500, 500) || !fine(v.oy, -500, 500) || !fine(v.sunk, 0, 1000)) continue;
            auto b = std::make_unique<Ball>(); b->id = v.id; b->parent = v.parent; b->block = v.block; b->deco = v.deco & 31; b->r = v.r; b->ang = v.ang; b->ox = b->tx = v.ox; b->oy = b->ty = v.oy; b->style = abs(v.style) % 18; b->manual = v.manual; b->sunk = v.sunk;
            b->x = clampf(v.x, v.r * .5f, W - v.r * .5f); b->y = H - v.r; b->st = Ball::REST; nextId = max(nextId, v.id + 1); balls.push_back(std::move(b));
        }
        vector<float> h(head[2]); size_t got = fread(h.data(), sizeof(float), h.size(), i);
        for (size_t k = 0; k < min(got, ground.h.size()); k++) if (fine(h[k], 0, 1000)) ground.h[k] = min(h[k], capOf(ground));
    }
    fclose(i);
    for (auto &b : balls) { Ball *p = b.get(); int n = 0; while (p && p->parent && n++ < 300) p = find(p->parent); if (!p || n >= 300) b->parent = 0; }
    ground.sm = ground.h; for (auto &b : balls) if (!b->parent) { b->y = standOn(*b, ground) - b->r; place(b.get()); if (hasKids(b.get())) dress(b.get()); }   // what stood on a window now stands on the ground
}

// ---------- installing ----------
static std::wstring exePath() { wchar_t p[MAX_PATH]; GetModuleFileNameW(nullptr, p, MAX_PATH); return p; }
static std::wstring homeExe() { wchar_t d[MAX_PATH]; if (FAILED(SHGetFolderPathW(nullptr, CSIDL_LOCAL_APPDATA, nullptr, 0, d))) return L""; return std::wstring(d) + L"\\Programs\\SnowDesk\\SnowDesk.exe"; }
static std::wstring linkPath(int where) { wchar_t d[MAX_PATH]; if (FAILED(SHGetFolderPathW(nullptr, where, nullptr, 0, d))) return L""; return std::wstring(d) + L"\\SnowDesk.lnk"; }
static bool installed() { return !lstrcmpiW(exePath().c_str(), homeExe().c_str()); }
static bool makeLink(int where, const std::wstring &to) {
    IShellLinkW *l = nullptr; IPersistFile *f = nullptr; bool ok = false; std::wstring at = linkPath(where); if (at.empty()) return false;
    if (SUCCEEDED(CoCreateInstance(CLSID_ShellLink, nullptr, CLSCTX_INPROC_SERVER, IID_IShellLinkW, (void **)&l))) {
        l->SetPath(to.c_str()); l->SetDescription(L"Snow for your desktop");
        if (SUCCEEDED(l->QueryInterface(IID_IPersistFile, (void **)&f))) { ok = SUCCEEDED(f->Save(at.c_str(), TRUE)); f->Release(); } l->Release();
    }
    return ok;
}
static bool stopOther() {   // ask a SnowDesk that is already running to save and close
    HWND o = FindWindowW(L"SnowDesk", L"SnowDesk"); if (!o) return true; PostMessageW(o, WM_CLOSE, 0, 0);
    for (int i = 0; i < 50; i++) { Sleep(100); if (!FindWindowW(L"SnowDesk", L"SnowDesk")) { Sleep(300); return true; } } return false;
}
static bool install() {
    std::wstring to = homeExe(); if (to.empty()) return false; std::wstring dir = to.substr(0, to.rfind(L'\\')); SHCreateDirectoryExW(nullptr, dir.c_str(), nullptr);
    FILE *in = _wfopen(exePath().c_str(), L"rb"); if (!in) return false; vector<char> me; char buf[65536]; size_t n; while ((n = fread(buf, 1, sizeof buf, in)) > 0) me.insert(me.end(), buf, buf + n); fclose(in);
    FILE *out = nullptr; for (int i = 0; i < 20 && !(out = _wfopen(to.c_str(), L"wb")); i++) Sleep(150);   // an old copy may still be closing
    if (!out) return false; bool ok = fwrite(me.data(), 1, me.size(), out) == me.size(); ok &= fclose(out) == 0; if (!ok) return false;
    makeLink(CSIDL_DESKTOPDIRECTORY, to); makeLink(CSIDL_PROGRAMS, to);
    std::wstring q = L"\"" + to + L"\""; RegSetKeyValueW(HKEY_CURRENT_USER, RUNKEY, L"SnowDesk", REG_SZ, q.c_str(), DWORD((q.size() + 1) * 2));
    return (INT_PTR)ShellExecuteW(nullptr, L"open", to.c_str(), nullptr, dir.c_str(), SW_SHOWNORMAL) > 32;
}
static void uninstall() {
    if (MessageBoxW(gWnd, L"Remove SnowDesk from this computer? Your snowmen will be deleted too.", L"SnowDesk", MB_YESNO | MB_ICONQUESTION | MB_TOPMOST) != IDYES) return;
    if (getInt(L"HaveOld", 0)) restoreWallpaper();
    keep = false; setStartup(false); DeleteFileW(linkPath(CSIDL_DESKTOPDIRECTORY).c_str()); DeleteFileW(linkPath(CSIDL_PROGRAMS).c_str());
    std::wstring d = dataDir(); for (auto n : {L"\\snow.dat", L"\\snow.tmp", L"\\winter-day.png", L"\\winter-night.png"}) DeleteFileW((d + n).c_str()); RemoveDirectoryW(d.c_str());
    RegDeleteTreeW(HKEY_CURRENT_USER, KEY);
    std::wstring e = homeExe(), dir = e.substr(0, e.rfind(L'\\'));   // a running program can't delete itself, so leave that last step to the person
    MessageBoxW(gWnd, L"SnowDesk is off and won't start again. The folder that opens next holds the last file, SnowDesk.exe. You can delete it.", L"SnowDesk", MB_OK | MB_ICONINFORMATION | MB_TOPMOST);
    ShellExecuteW(nullptr, L"open", dir.c_str(), nullptr, nullptr, SW_SHOWNORMAL);
    DestroyWindow(gWnd);
}

// ---------- the window ----------
static void fit() {   // cover the desktop down to the taskbar
    RECT r; SystemParametersInfoW(SPI_GETWORKAREA, 0, &r, 0); int w = r.right - r.left, h = r.bottom - r.top;
    if (w == GetSystemMetrics(SM_CXSCREEN) && h == GetSystemMetrics(SM_CYSCREEN)) h--;   // a window the full size of the screen counts as a full-screen app
    if (w <= 0 || h <= 0 || (px && w == W && h == H && r.left == OX && r.top == OY)) return;
    float dy = float(h - H); bool had = px; OX = r.left; OY = r.top; W = w; H = h;
    if (dib) { DeleteDC(memDC); DeleteObject(dib); }
    BITMAPINFO bi{}; bi.bmiHeader = {sizeof(BITMAPINFOHEADER), W, -H, 1, 32, BI_RGB}; memDC = CreateCompatibleDC(nullptr); dib = CreateDIBSection(memDC, &bi, DIB_RGB_COLORS, (void **)&px, nullptr, 0); SelectObject(memDC, dib);
    ground.L = 0; ground.T = float(H); ground.R = float(W); size_t n = W / int(COL) + 1, was = ground.h.size(); ground.size(n); spanA.assign(H, 0); spanB.assign(H, W);
    for (size_t i = was; i < n; i++) ground.h[i] = 26 + 8 * sinf(i * .021f) + 5 * sinf(i * .053f + 1);   // a little to play with straight away
    if (had) for (auto &b : balls) { b->x = clampf(b->x, b->r, W - b->r); if (!b->on) b->y += dy; }
}
static void tick() {
    static double last = clockNow(); double t = clockNow();
    float dt = float(min(.05, t - last)); last = t; now_ += dt;
    double t0 = clockNow(); trackWindows(); double t1 = clockNow(); if (hidden || away) { if (held) { held = 0; ReleaseCapture(); } return; }
    readMouse();
    stepBits(dt); slump(ground, dt); for (auto &s : surfs) slump(*s, dt); stepBalls(dt); double t2 = clockNow(); render(); double t3 = clockNow();
    if (testing) { static double a, b, c; static int k; a += t1 - t0; b += t2 - t1; c += t3 - t2; if (++k == 200) { fprintf(stderr, "windows %.2f  motion %.2f  drawing %.2f ms, of which handing over %.2f; bits %d balls %d\n", a * 5, b * 5, c * 5, handing * 5, int(bits.size()), int(balls.size())); a = b = c = handing = 0; k = 0; } }
    static int n = 0; if (++n % 60 == 0 && !held) SetWindowPos(gWnd, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
    static double saved = t; if (t - saved > 20 && !held) { saved = t; save(); }
}
// A steady beat: WM_TIMER alone is too coarse for smooth motion.
static volatile LONG beatWaiting = 0;
static DWORD WINAPI beat(void *) {
    timeBeginPeriod(1); double next = clockNow();
    for (;;) { double step = hidden || away ? .1 : W * H > 5000000 ? 1 / 40. : 1 / 60.; next = max(next + step, clockNow()); while (clockNow() < next) Sleep(1); if (!InterlockedExchange(&beatWaiting, 1)) PostMessageW(gWnd, WM_APP + 2, 0, 0); }
}
static LRESULT CALLBACK proc(HWND h, UINT m, WPARAM w, LPARAM l) {
    if (m == gTaskbarMsg && m) { addTray(); return 0; }
    switch (m) {
    case WM_APP + 2: tick(); InterlockedExchange(&beatWaiting, 0); return 0;
    case WM_MOUSEACTIVATE: return MA_NOACTIVATE;
    case WM_SETCURSOR: SetCursor(LoadCursorW(nullptr, IDC_HAND)); return TRUE;
    case WM_LBUTTONDOWN: { POINT p{GET_X_LPARAM(l), GET_Y_LPARAM(l)}; ClientToScreen(h, &p); mouseX = lastMX = p.x - OX; mouseY = lastMY = p.y - OY; grab(); return 0; }
    case WM_LBUTTONUP: if (held) { ReleaseCapture(); letGo(); } return 0;
    case WM_CAPTURECHANGED: if (held && (HWND)l != h) letGo(); return 0;
    case WM_RBUTTONUP: { POINT p; GetCursorPos(&p); if (Ball *b = ballAt(float(p.x - OX), float(p.y - OY))) ballMenu(b->id); return 0; }
    case WM_DISPLAYCHANGE: case WM_SETTINGCHANGE: fit(); return 0;
    case TRAY: if (l == WM_LBUTTONUP || l == WM_RBUTTONUP) trayMenu(); return 0;
    case WM_ENDSESSION: if (w && keep) save(); return 0;
    case WM_DESTROY: if (keep) save(); Shell_NotifyIconW(NIM_DELETE, &nid); PostQuitMessage(0); return 0;
    }
    return DefWindowProcW(h, m, w, l);
}
int WINAPI wWinMain(HINSTANCE inst, HINSTANCE, PWSTR cmd, int) {
    gInst = inst; CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED); bool wantsTest = wcsstr(cmd, L"--test");
    if (!wantsTest && !installed()) {   // the downloaded copy only installs; the installed copy is the one that runs
        if (MessageBoxW(nullptr, L"Put SnowDesk on this computer and turn it on?\n\nIt adds a shortcut to your desktop and starts snowing each time you sign in. You can change that, or uninstall it, from the snowflake by the clock.", L"SnowDesk", MB_YESNO | MB_ICONQUESTION | MB_TOPMOST) != IDYES) return 0;
        if (!stopOther() || !install()) { MessageBoxW(nullptr, L"SnowDesk couldn't be installed. If it is already running, exit it from the snowflake by the clock and try again.", L"SnowDesk", MB_OK | MB_ICONWARNING | MB_TOPMOST); return 1; }
        return 0;
    }
    CreateMutexW(nullptr, TRUE, L"SnowDeskRunning");
    if (GetLastError() == ERROR_ALREADY_EXISTS) { MessageBoxW(nullptr, L"SnowDesk is already running. Look for the snowflake by the clock.", L"SnowDesk", MB_OK); return 0; }
    typedef BOOL(WINAPI * Aware)(HANDLE); auto aware = (Aware)(void *)GetProcAddress(GetModuleHandleW(L"user32"), "SetProcessDpiAwarenessContext"); if (!aware || !aware((HANDLE)-4)) SetProcessDPIAware();
    seed ^= GetTickCount() | 1; if (!seed) seed = 1; bool test = testing = wcsstr(cmd, L"--test"); if (test) fast = 14;
    snowfall = clampf(getInt(L"Snowfall", 1), 0, 2); depth = clampf(getInt(L"Depth", 1), 0, 2); behind = getInt(L"Behind", 0); throwBack = getInt(L"ThrowBack", 1);
    gTaskbarMsg = RegisterWindowMessageW(L"TaskbarCreated");
    WNDCLASSW wc{}; wc.lpfnWndProc = proc; wc.hInstance = inst; wc.lpszClassName = L"SnowDesk"; wc.hIcon = LoadIconW(inst, MAKEINTRESOURCEW(1)); RegisterClassW(&wc);
    fit(); gWnd = CreateWindowExW(WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_TOPMOST | WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE, L"SnowDesk", L"SnowDesk", WS_POPUP, OX, OY, W, H, nullptr, nullptr, inst, nullptr);
    if (!gWnd || !px) return 1;
    load(); ShowWindow(gWnd, SW_SHOWNOACTIVATE); addTray(); CloseHandle(CreateThread(nullptr, 0, beat, nullptr, 0, nullptr));
    if (!test && !getInt(L"Welcomed", 0)) {
        setInt(L"Welcomed", 1); help();
        if (MessageBoxW(gWnd, L"Want a snowy winter picture as your wallpaper too?\n\nYou can put your old wallpaper back any time from the snowflake menu.", L"SnowDesk", MB_YESNO | MB_ICONQUESTION | MB_TOPMOST) == IDYES) setWallpaper(102);
    }
    MSG m; while (GetMessageW(&m, nullptr, 0, 0) > 0) { TranslateMessage(&m); DispatchMessageW(&m); }
    return 0;
}
