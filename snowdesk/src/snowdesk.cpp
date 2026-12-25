// SnowDesk: snow that falls over the Windows desktop, settles on the taskbar edge and on
// the tops of open windows, and can be scooped, rolled, thrown and stacked with the mouse.


#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#define _WIN32_WINNT 0x0A00
#include <windows.h>
#include <windowsx.h>
#include <shellapi.h>
#include <shlobj.h>
#include <dwmapi.h>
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
       ID_FACE = 60, ID_HAT, ID_SCARF, ID_ARMS, ID_BUTTONS, ID_SHAPE, ID_CRUMBLE };
enum { FACE = 1, HAT = 2, SCARF = 4, ARMS = 8, BUTTONS = 16 };

struct Win { HWND hw; float L, T, R, B; bool zoomed; };
// A place snow lies on: the top edge of a window, or the bottom of the screen (hw null).
struct Surf { HWND hw = nullptr; float L = 0, T = 0, R = 0; vector<float> h; vector<uint8_t> vis; bool seen = false; };
struct Bit { float x, y, vx, vy, r, vol, ph; bool flake; };
struct Ball {
    int id; float x, y, vx = 0, vy = 0, r, ang = 0;
    enum { HELD, FREE, REST } st = FREE;
    HWND on = nullptr; float sunk = 0;           // what it rests on, and the snow depth beneath it
    int parent = 0; float ox = 0, oy = 0;        // when stuck to another ball
    bool block = false; int deco = 0;
};

static HINSTANCE gInst; static HWND gWnd; static UINT gTaskbarMsg;
static int W, H, OX, OY; static uint32_t *px; static HDC memDC; static HBITMAP dib;
static vector<Win> wins; static vector<std::unique_ptr<Surf>> surfs; static Surf ground;
static vector<Bit> bits; static vector<std::unique_ptr<Ball>> balls; static int nextId = 1;
static int snowfall = 1, depth = 1; static bool behind = false, hidden = false, away = false;
static int held = 0; static float grabX, grabY, mouseX, mouseY, lastMX, lastMY; static bool through = true;
struct Trail { float x, y; double t; }; static vector<Trail> trail;
static bool testing = false; static double handing = 0; static float fast = 1; static double now_ = 0;

static uint32_t seed = 2463534242u;
static float rnd() { seed ^= seed << 13; seed ^= seed >> 17; seed ^= seed << 5; return (seed & 0xffffff) / 16777216.f; }
static float rnd(float a, float b) { return a + (b - a) * rnd(); }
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
    bits.push_back({x, y, vx, vy, clampf(sqrtf(vol / PI) * 0.6f, 1.f, 3.4f), vol, rnd() * 6.28f, false});
}
static void addSnow(Surf &s, float x, float vol) {
    int c = colAt(s, x), n = s.h.size(); float cap = capOf(s); static const float k[5] = {.1f, .22f, .36f, .22f, .1f};
    for (int i = -2; i <= 2; i++) { int j = c + i; if (j < 0 || j >= n) continue; s.h[j] += vol * k[i + 2] / COL * clampf(1.15f - s.h[j] / cap, 0, 1); }
}
static float takeSnow(Surf &s, float x, float half, float want) {
    int a = max(0, colAt(s, x - half)), b = min((int)s.h.size() - 1, colAt(s, x + half)); float sum = 0;
    for (int i = a; i <= b; i++) if (s.vis[i]) sum += s.h[i] * COL;
    if (sum <= 0) return 0; float f = min(0.9f, want / sum);
    for (int i = a; i <= b; i++) if (s.vis[i]) s.h[i] *= 1 - f;
    return sum * f;
}
static void shed(Surf &s, float frac, float vx, float vy) {   // knock a share of the snow loose
    const int step = 5; int n = s.h.size();
    for (int i = 0; i < n; i += step) {
        float v = 0; bool vis = false; for (int j = i; j < min(n, i + step); j++) { v += s.h[j] * frac * COL; s.h[j] *= 1 - frac; vis |= s.vis[j]; }
        if (vis) for (float left = v; left > 1; left -= 60) drop(s.L + (i + rnd() * step) * COL, s.T - rnd() * 14 - 2, vx + rnd(-40, 40), vy + rnd(-60, 10), min(60.f, left));
    }
}
static void slump(Surf &s) {   // snow steeper than it can stand slides down; past a window's end it falls off
    int n = s.h.size(); if (!n) return; const float lim = 1.9f;
    for (int pass = 0; pass < 3; pass++) {
        for (int i = 0; i + 1 < n; i++) { float d = s.h[i] - s.h[i + 1]; if (d > lim) { d = (d - lim) * .5f; s.h[i] -= d; s.h[i + 1] += d; } else if (d < -lim) { d = (-d - lim) * .5f; s.h[i] += d; s.h[i + 1] -= d; } }
        for (int i = n - 2; i >= 0; i--) { float d = s.h[i] - s.h[i + 1]; if (d > lim) { d = (d - lim) * .5f; s.h[i] -= d; s.h[i + 1] += d; } else if (d < -lim) { d = (-d - lim) * .5f; s.h[i] += d; s.h[i + 1] -= d; } }
    }
    for (int i = 1; i + 1 < n; i++) s.h[i] += (s.h[i - 1] + s.h[i + 1] - 2 * s.h[i]) * 0.2f;
    if (s.hw) for (int e = 0; e < 2; e++) {
        int i = e ? n - 1 : 0; float over = s.h[i] - lim * 1.5f; if (over <= 0) continue;
        s.h[i] -= over; if (s.vis[i]) drop(e ? s.R + 2 : s.L - 2, s.T - 2, e ? rnd(10, 40) : rnd(-40, -10), 0, max(1.f, over * COL));
    }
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
        if (fabsf(dx) + fabsf(dy) > 70) { b->st = Ball::FREE; b->vx = dx * 4; b->vy = min(0.f, dy * 4); } else { b->x += dx; b->y += dy; }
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
        if (!s) { surfs.emplace_back(new Surf); s = surfs.back().get(); s->hw = w.hw; s->L = w.L; s->T = w.T; s->R = w.R; s->h.assign(n, 0); s->vis.assign(n, 1); }
        float dL = w.L - s->L, dT = w.T - s->T, dR = w.R - s->R;
        if (dL || dT || dR) {
            bool resized = fabsf(dL - dR) > 0.5f;
            if (resized) {   // keep each bit of snow where it lay on the screen
                vector<float> nh(n, 0.f); int sh = int(lroundf(dL / COL));
                for (int i = 0; i < n; i++) { int j = i + sh; if (j >= 0 && j < (int)s->h.size()) nh[i] = s->h[j]; }
                s->h.swap(nh); moveSurf(*s, 0, dT);
            } else moveSurf(*s, dL, dT);
            s->L = w.L; s->T = w.T; s->R = w.R; s->vis.resize(n, 1);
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
static Ball *find(int id) { if (id) for (auto &b : balls) if (b->id == id) return b.get(); return nullptr; }
static Ball *root(Ball *b) { for (int i = 0; b->parent && i < 200; i++) { Ball *p = find(b->parent); if (!p) { b->parent = 0; break; } b = p; } return b; }
static bool inTree(Ball *b, Ball *top) { for (int i = 0; b && i < 200; i++) { if (b == top) return true; b = find(b->parent); } return false; }
static void detach(Ball *b) { if (b->parent) { b->parent = 0; b->st = Ball::FREE; b->on = nullptr; } }
static void place(Ball *b, int guard = 0) { if (guard < 200) for (auto &k : balls) if (k->parent == b->id) { k->x = b->x + k->ox; k->y = b->y + k->oy; place(k.get(), guard + 1); } }
static void attach(Ball *b, Ball *to) {
    float dx = b->x - to->x, dy = b->y - to->y, d = sqrtf(dx * dx + dy * dy) + .001f;
    if (b->block || to->block) {   // blocks line up square
        float s = (b->r + to->r) * .97f; if (fabsf(dx) > fabsf(dy)) { b->ox = dx > 0 ? s : -s; b->oy = to->r - b->r; } else { b->ox = 0; b->oy = dy > 0 ? s : -s; }
    } else {
        float s = (b->r + to->r) * .84f; if (dy < 0 && fabsf(dx) < b->r * .55f) { dx = 0; dy = -d; }   // near the top: centre it
        b->ox = dx / d * s; b->oy = dy / d * s;
    }
    b->parent = to->id; b->st = Ball::REST; b->on = nullptr; b->vx = b->vy = 0; b->ang = 0; place(to);
}
static void puff(float x, float y, float vx, float vy, float area) {
    int n = int(clampf(sqrtf(area) * 1.1f, 10, 110));
    for (int i = 0; i < n; i++) { float a = rnd() * 2 * PI, s = rnd(30, 330); drop(x + cosf(a) * 5, y + sinf(a) * 5, cosf(a) * s + vx * .18f, sinf(a) * s - 120 + vy * .05f, area * .75f / n); }
}
static void crumble(Ball *b) {
    int id = b->id; puff(b->x, b->y, b->vx, b->vy, PI * b->r * b->r); if (held == id) { held = 0; ReleaseCapture(); }
    for (auto &k : balls) if (k->parent == id) detach(k.get());
    balls.erase(std::remove_if(balls.begin(), balls.end(), [&](auto &p) { return p->id == id; }), balls.end());
}
static float standOn(Ball &b, const Surf &s) {   // the height snow holds this ball at; it sinks in only so far
    int c = colAt(s, b.x); float h = c < 0 || c >= (int)s.h.size() ? 0 : s.h[c];
    b.sunk = min(h, max(b.sunk, h - b.r * .35f)); return s.T - b.sunk;
}
static void stepBalls(float dt) {
    vector<int> ids; for (auto &b : balls) if (!b->parent) ids.push_back(b->id);
    for (int id : ids) {
        Ball *b = find(id); if (!b || b->parent) continue;
        if (b->st == Ball::HELD) {
            float nx = mouseX + grabX, ny = min(mouseY + grabY, H - b->r * .5f), moved = hypotf(nx - b->x, ny - b->y); b->x = nx; b->y = ny;
            bool lone = true; for (auto &k : balls) lone &= k->parent != id;
            if (lone && moved > .5f && b->r < RMAX) {   // rolling it through snow makes it grow
                float got = 0;
                auto roll = [&](Surf &s) {
                    if (b->y > s.T + b->r * .6f) return;
                    for (int c = max(0, colAt(s, b->x - b->r)); c <= min((int)s.h.size() - 1, colAt(s, b->x + b->r)); c++) if (s.vis[c]) {
                        float dx = s.L + (c + .5f) * COL - b->x, q = b->r * b->r - dx * dx; if (q <= 0) continue;
                        float pen = b->y + sqrtf(q) - (s.T - s.h[c]); if (pen <= 0) continue;
                        float t = min(s.h[c], pen) * clampf(moved / 14, 0, 1) * .3f; s.h[c] -= t; got += t * COL;
                    }
                };
                roll(ground); for (auto &s : surfs) roll(*s);
                if (got > 0) { b->r = min(RMAX, sqrtf(b->r * b->r + got * .8f / PI)); b->ang += (b->x - lastMX - grabX) / b->r; }
            }
            place(b); continue;
        }
        if (b->st == Ball::REST) {
            Surf *s = surfOf(b->on); int c = s ? colAt(*s, b->x) : -1;
            if (!s || (b->on && !open(*s, c) && (c < 0 || c >= (int)s->h.size()))) { b->st = Ball::FREE; b->on = nullptr; }
            else { b->x = clampf(b->x, b->r * .5f, W - b->r * .5f); float want = standOn(*b, *s) - b->r * .93f; b->y += (want - b->y) * min(1.f, dt * 14); place(b); }
            continue;
        }
        int steps = max(1, int(ceilf(hypotf(b->vx, b->vy) * dt / 10))); float st = dt / steps; bool gone = false;
        for (int k = 0; k < steps && !gone; k++) {
            float py = b->y; b->vy += GRAV * st; b->x += b->vx * st; b->y += b->vy * st;
            if ((b->x < b->r && b->vx < 0) || (b->x > W - b->r && b->vx > 0)) { if (fabsf(b->vx) > 1100) { crumble(b); gone = true; break; } b->vx *= -.35f; b->x = clampf(b->x, b->r, W - b->r); }
            float sp = hypotf(b->vx, b->vy);
            for (auto &op : balls) {   // meeting another ball
                Ball *o = op.get(); if (o == b || o->st == Ball::HELD || root(o) == b) continue; if (root(o)->st == Ball::HELD) continue;
                float dx = b->x - o->x, dy = b->y - o->y, d = hypotf(dx, dy); if (d > (b->r + o->r) * .9f) continue;
                if (dx * b->vx + dy * b->vy > 0) continue;   // already leaving
                if (sp > 800) {
                    int oid = o->id; float bx = b->vx, by = b->vy, br = b->r;
                    crumble(b); o = find(oid); gone = true;
                    if (o && sp * br > o->r * 650) { if (o->r < br * 1.3f && sp > 1500) crumble(o); else if (o->parent) { detach(o); o->vx = bx * .3f; o->vy = min(-120.f, by * .2f); } }
                } else if (root(o)->st == Ball::REST) { attach(b, o); gone = true; }
                break;
            }
            if (gone) break;
            auto land = [&](Surf &s) {
                int c = colAt(s, b->x); if (s.hw && !open(s, c)) return false;
                float top = topAt(s, b->x) + min(b->r * .2f, s.T - topAt(s, b->x));
                if (b->vy < 0 || b->y + b->r * .93f < top) return false;
                if (s.hw && py + b->r * .93f > top + 14 + b->r * .3f) return false;   // came from below or the side
                if (b->vy > 1500 || (sp > 1150 && b->r < 34)) { b->y = top - b->r; crumble(b); gone = true; return true; }
                float hit = b->vy; b->y = top - b->r * .93f; b->vy = hit > 500 ? -hit * .12f : 0; b->vx *= expf(-st * 3.2f); b->ang += b->vx * st / b->r;
                bool kids = false; for (auto &q : balls) kids |= q->parent == id;
                if (fabsf(b->vx) < 14 || kids) { if (b->vy == 0) { b->vx = 0; b->st = Ball::REST; b->on = s.hw; b->sunk = 0; standOn(*b, s); } }
                return true;
            };
            bool hit = false; for (auto &w : wins) { Surf *s = surfOf(w.hw); if (s && s->hw && s->seen && land(*s)) { hit = true; break; } }
            if (!hit && !gone) land(ground);
            if (!gone && b->st != Ball::FREE) break;
        }
        if (!gone && (b = find(id))) place(b);
    }
}

// ---------- falling snow ----------
static void newFlake(Bit &f, bool any) {
    float z = rnd(); z *= z; f = {rnd(-40.f, W + 40.f), any ? rnd(0.f, float(H)) : rnd(-60.f, -4.f), 0, 34 + z * 62, 1.1f + z * 2.7f, 24 + z * 40, rnd() * 6.28f, true};
}
static void stepBits(float dt) {
    int want = FLAKES[snowfall] * max(1, W) / 1920, have = 0; float wind = sinf(float(now_) * .11f) * 16 + (snowfall == 2 ? 70 : 0);
    for (size_t i = 0; i < bits.size();) {
        Bit &b = bits[i]; bool dead = false; float py = b.y;
        if (b.flake) {
            if (++have > want) dead = true;
            float dx = b.x - mouseX, dy = b.y - mouseY, d2 = dx * dx + dy * dy;   // the cursor stirs the air
            if (d2 < 4900) { b.vx += (mouseX - lastMX) * 1.6f; }
            b.vx *= expf(-dt * 1.4f); b.x += (b.vx + wind * b.r * .5f + sinf(float(now_) * 1.1f + b.ph) * 14) * dt; b.y += b.vy * (snowfall == 2 ? 1.7f : 1.f) * dt;
            if (b.x < -60) b.x += W + 110; if (b.x > W + 60) b.x -= W + 110;
        } else { b.vy = min(900.f, b.vy + 900 * dt); b.vx *= expf(-dt * 1.1f); b.x += b.vx * dt; b.y += b.vy * dt; if (b.x < 0 || b.x > W) { b.x = clampf(b.x, 0.f, W - 1.f); b.vx *= -.3f; } }
        float vol = b.vol * (b.flake ? fast : 1);
        if (!dead) for (auto &w : wins) {
            Surf *s = surfOf(w.hw); if (!s || !s->hw || b.x < s->L || b.x >= s->R) continue; int c = colAt(*s, b.x); if (!open(*s, c)) continue;
            float t = s->T - s->h[c]; if (b.y >= t && py < t + 9) { addSnow(*s, b.x, vol); dead = true; break; }
        }
        if (!dead && b.x >= 0 && b.x < W && b.y >= topAt(ground, b.x)) { addSnow(ground, b.x, vol); dead = true; }
        if (!dead && b.flake) {
            for (auto &w : wins) if (b.x >= w.L && b.x < w.R && b.y >= w.T && b.y < w.B) { dead = behind || !w.zoomed; break; }
            if (!dead) for (auto &o : balls) { float dx = b.x - o->x, dy = b.y - o->y; if (dx * dx + dy * dy < o->r * o->r) { dead = true; break; } }
        }
        if (b.y > H + 80) dead = true;
        if (!dead) { i++; continue; }
        if (b.flake && have <= want) { newFlake(b, false); i++; } else { bits[i] = bits.back(); bits.pop_back(); }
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
template <class F> static void paint(float x0, float y0, float x1, float y1, F f) {
    int a = max(0, int(x0)), b = min(W - 1, int(x1) + 1), c = max(0, int(y0)), d = min(H - 1, int(y1) + 1);
    for (int y = c; y <= d; y++) for (int x = a; x <= b; x++) f(x, y, x + .5f, y + .5f);
}
static void dot(float cx, float cy, float r, Rgb c, float a = 1) { paint(cx - r - 1, cy - r - 1, cx + r + 1, cy + r + 1, [&](int x, int y, float X, float Y) { float v = clampf(r + .5f - hypotf(X - cx, Y - cy), 0, 1) * a; if (v > .01f) put(x, y, c, v); }); }
static void stick(float ax, float ay, float bx, float by, float w0, float w1, Rgb c) {   // a line that tapers from w0 to w1
    float m = max(w0, w1) + 1, dx = bx - ax, dy = by - ay, l = dx * dx + dy * dy + .001f;
    paint(min(ax, bx) - m, min(ay, by) - m, max(ax, bx) + m, max(ay, by) + m, [&](int x, int y, float X, float Y) { float t = clampf(((X - ax) * dx + (Y - ay) * dy) / l, 0, 1); float v = clampf(w0 + (w1 - w0) * t + .5f - hypotf(X - ax - dx * t, Y - ay - dy * t), 0, 1); if (v > .01f) put(x, y, c, v); });
}
static float grain(int x, int y) { uint32_t h = x * 374761393u + y * 668265263u; h = (h ^ (h >> 13)) * 1274126177u; return ((h ^ (h >> 16)) & 255) / 255.f; }
static const Rgb WHITE{255, 255, 255}, COOL{190, 209, 238}, RIM{150, 174, 212};

static void drawDrift(const Surf &s) {
    int n = s.h.size(), x0 = max(0, int(s.L)), x1 = min(W, int(s.R));
    for (int x = x0; x < x1; x++) {
        float f = (x + .5f - s.L) / COL - .5f; int i = int(floorf(f)); float t = f - i; int a = clampf(i, 0, n - 1), b = clampf(i + 1, 0, n - 1);
        if (!s.vis[a]) continue; float h = s.h[a] + (s.h[b] - s.h[a]) * t; if (h < .4f) continue;
        float top = s.T - h; int y0 = max(0, int(top)), y1 = min(H, int(s.T));
        for (int y = y0; y < y1; y++) {
            float d = y + 1 - top, cov = clampf(d, 0, 1); Rgb c = mixc(WHITE, COOL, clampf((d - 5) / 46, 0, 1));
            if (d < 2.2f) c = mixc(RIM, WHITE, clampf((d - .6f) / 1.6f, 0, 1));
            else { float g = grain(x - int(s.L), int(s.T) - y); if (g > .985f) c = WHITE; else { float k = (g - .5f) * 7; c.r = clampf(c.r + k, 0, 255); c.g = clampf(c.g + k, 0, 255); } }
            put(x, y, c, cov);
        }
    }
}
static void drawBall(const Ball &b) {
    float r = b.r, ca = cosf(b.ang), sa = sinf(b.ang); const Rgb dark{38, 40, 52}, wood{104, 70, 48}, red{205, 52, 58};
    auto P = [&](float u, float v, float &X, float &Y) { X = b.x + (u * ca - v * sa) * r; Y = b.y + (u * sa + v * ca) * r; };
    auto S = [&](float u0, float v0, float u1, float v1, float w0, float w1, Rgb c) { float a, d, e, f; P(u0, v0, a, d); P(u1, v1, e, f); stick(a, d, e, f, w0 * r, w1 * r, c); };
    auto D = [&](float u, float v, float w, Rgb c) { float X, Y; P(u, v, X, Y); dot(X, Y, max(1.1f, w * r), c); };
    if (b.deco & ARMS) for (float q : {-1.f, 1.f}) { S(q * .8f, -.1f, q * 1.75f, -.62f, .05f, .032f, wood); S(q * 1.45f, -.46f, q * 1.62f, -.88f, .03f, .02f, wood); S(q * 1.5f, -.48f, q * 1.86f, -.42f, .03f, .02f, wood); }
    float e = b.block ? 1.f : 1.f;
    paint(b.x - r * e - 1, b.y - r - 1, b.x + r * e + 1, b.y + r + 1, [&](int x, int y, float X, float Y) {
        float dx = X - b.x, dy = Y - b.y, d;
        if (b.block) { float q = r * .16f, ax = max(0.f, fabsf(dx) - (r - q)), ay = max(0.f, fabsf(dy) - (r - q)); d = hypotf(ax, ay) - q; } else d = hypotf(dx, dy) - r;
        float a = clampf(.5f - d, 0, 1); if (a <= 0) return;
        float l = clampf(.62f - (dx * .42f + dy * .62f) / r * (b.block ? .45f : 1), 0, 1); Rgb c = mixc({158, 182, 222}, WHITE, l);
        int u = int(floorf((dx * ca + dy * sa) / 2)), v = int(floorf((-dx * sa + dy * ca) / 2)); float k = (grain(u, v) - .5f) * 13; c.r = clampf(c.r + k, 0, 255); c.g = clampf(c.g + k, 0, 255); c.b = clampf(c.b + k * .4f, 0, 255);
        if (d > -1.8f) c = mixc(c, RIM, .6f); put(x, y, c, a);
    });
    if (b.deco & BUTTONS) for (float v : {-.42f, 0.f, .42f}) D(0, v, .085f, dark);
    if (b.deco & FACE) {
        D(-.32f, -.25f, .105f, dark); D(.32f, -.25f, .105f, dark);
        for (int i = -2; i <= 2; i++) D(i * .17f, .47f - i * i * .045f, .052f, dark);
        S(0, .06f, .72f, .16f, .125f, .015f, {240, 128, 40});
    }
    if (b.deco & SCARF) { S(.42f, .84f, .56f, 1.42f, .13f, .15f, {170, 38, 46}); S(-.72f, .74f, 0, .93f, .15f, .16f, red); S(0, .93f, .72f, .74f, .16f, .15f, red); }
    if (b.deco & HAT) { S(-.78f, -.76f, .78f, -.76f, .075f, .075f, dark); for (float v = -.8f; v > -1.62f; v -= .06f) S(-.42f, v, .42f, v, .08f, .08f, dark); S(-.44f, -.95f, .44f, -.95f, .07f, .07f, red); }
}
static void render() {
    memset(px, 0, size_t(W) * H * 4);
    for (auto &b : bits) dot(b.x, b.y, b.r, b.r > 1.6f ? WHITE : Rgb{235, 242, 255}, b.flake ? .55f + b.r * .1f : .95f);
    for (auto &b : balls) if (!inTree(b.get(), find(held))) drawBall(*b);
    for (auto it = surfs.rbegin(); it != surfs.rend(); ++it) drawDrift(**it);
    drawDrift(ground);
    if (Ball *h = find(held)) for (auto &b : balls) if (inTree(b.get(), h)) drawBall(*b);
    POINT src{0, 0}, dst{OX, OY}; SIZE sz{W, H}; BLENDFUNCTION bf{AC_SRC_OVER, 0, 255, AC_SRC_ALPHA};
    double t = clockNow(); UpdateLayeredWindow(gWnd, nullptr, &dst, &sz, memDC, &src, 0, &bf, ULW_ALPHA); handing += clockNow() - t;
}

// ---------- the mouse ----------
static Ball *ballAt(float x, float y) { for (size_t i = balls.size(); i--;) { Ball *b = balls[i].get(); if (b->block ? max(fabsf(x - b->x), fabsf(y - b->y)) < b->r : hypotf(x - b->x, y - b->y) < b->r) return b; } return nullptr; }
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
    trail.push_back({mouseX, mouseY, now_}); while (trail.size() > 2 && now_ - trail[0].t > .09) trail.erase(trail.begin());
    // Clicks go straight to whatever is underneath, unless the cursor is on snow you can grab.
    bool buttonDown = (GetAsyncKeyState(VK_LBUTTON) | GetAsyncKeyState(VK_RBUTTON)) & 0x8000;
    if (!held && !(buttonDown && through)) setThrough(!(ballAt(mouseX, mouseY) || driftAt(mouseX, mouseY)));
}
static void grab() {
    if (Ball *b = ballAt(mouseX, mouseY)) { detach(b); b->st = Ball::HELD; b->on = nullptr; b->vx = b->vy = 0; held = b->id; grabX = b->x - mouseX; grabY = b->y - mouseY; }
    else if (Surf *s = driftAt(mouseX, mouseY)) {
        float got = takeSnow(*s, mouseX, 20, 560); if (got < 40) return;
        auto n = std::make_unique<Ball>(); n->id = nextId++; n->x = mouseX; n->y = mouseY; n->r = clampf(sqrtf(got * 1.2f / PI), 6, 15); n->st = Ball::HELD; held = n->id; grabX = grabY = 0; balls.push_back(std::move(n));
        if (balls.size() > 250) for (auto &o : balls) if (!o->parent && o->id != held) { crumble(o.get()); break; }
    }
    if (held) { SetCapture(gWnd); trail.clear(); trail.push_back({mouseX, mouseY, now_}); }
}
static void letGo() {
    Ball *b = find(held); held = 0; if (!b) return; b->st = Ball::FREE; b->on = nullptr;
    if (trail.size() > 1) { float t = max(.02f, float(clockNow() - trail[0].t)); b->vx = clampf((mouseX - trail[0].x) / t, -3200, 3200); b->vy = clampf((mouseY - trail[0].y) / t, -3200, 3200); }
    if (hypotf(b->vx, b->vy) > 420) return;
    Ball *best = nullptr; float gap = 16;   // set down gently against another one: it sticks
    for (auto &o : balls) if (root(o.get()) != b) { float g = hypotf(o->x - b->x, o->y - b->y) - o->r - b->r; if (g < gap) { gap = g; best = o.get(); } }
    if (best) attach(b, best); else if (hypotf(b->vx, b->vy) < 60) b->vx = b->vy = 0;
}

static bool keep = true; static bool installed(); static void uninstall();
// ---------- menus ----------
static void ballMenu(int id) {
    Ball *b = find(id); if (!b) return; HMENU m = CreatePopupMenu(); auto item = [&](int i, const wchar_t *t, int f) { AppendMenuW(m, MF_STRING | (b->deco & f ? MF_CHECKED : 0), i, t); };
    item(ID_FACE, L"Face and carrot nose", FACE); item(ID_HAT, L"Top hat", HAT); item(ID_SCARF, L"Scarf", SCARF); item(ID_ARMS, L"Stick arms", ARMS); item(ID_BUTTONS, L"Buttons", BUTTONS);
    AppendMenuW(m, MF_SEPARATOR, 0, nullptr); AppendMenuW(m, MF_STRING, ID_SHAPE, b->block ? L"Turn into a ball" : L"Turn into a building block"); AppendMenuW(m, MF_STRING, ID_CRUMBLE, L"Crumble it");
    POINT p; GetCursorPos(&p); SetForegroundWindow(gWnd); int c = TrackPopupMenu(m, TPM_RETURNCMD | TPM_NONOTIFY, p.x, p.y, 0, gWnd, nullptr); DestroyMenu(m);
    b = find(id); if (!b || !c) return;
    if (c == ID_CRUMBLE) crumble(b); else if (c == ID_SHAPE) { b->block = !b->block; b->ang = 0; } else { b->deco ^= 1 << (c - ID_FACE); b->ang = 0; }
}
static void help() {
    MessageBoxW(gWnd, L"Snow falls and piles up along the bottom of your screen and on top of your open windows.\n\n"
        L"\x2022  Scoop: click a pile of snow and drag to pick up a snowball.\n\x2022  Grow it: keep dragging the ball through the snow.\n\x2022  Throw: let go while the mouse is moving.\n"
        L"\x2022  Build: set a ball down gently against another and it sticks.\n\x2022  Dress up: right-click a ball for a face, hat, scarf, arms and buttons, or to make it a square building block.\n"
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
    AppendMenuW(m, MF_SEPARATOR, 0, nullptr); AppendMenuW(m, MF_STRING | (behind ? MF_CHECKED : 0), ID_BEHIND, L"Keep the bottom pile behind windows"); AppendMenuW(m, MF_STRING | (hidden ? MF_CHECKED : 0), ID_HIDE, L"Hide the snow"); AppendMenuW(m, MF_STRING, ID_CLEAR, L"Shovel it all away");
    AppendMenuW(m, MF_SEPARATOR, 0, nullptr); AppendMenuW(m, MF_STRING | (startsUp() ? MF_CHECKED : 0), ID_STARTUP, L"Start with Windows"); AppendMenuW(m, MF_STRING, ID_HELP, L"How to play"); if (installed()) AppendMenuW(m, MF_STRING, ID_REMOVE, L"Uninstall SnowDesk..."); AppendMenuW(m, MF_STRING, ID_EXIT, L"Exit (keeps your snowmen)");
    POINT p; GetCursorPos(&p); SetForegroundWindow(gWnd); int c = TrackPopupMenu(m, TPM_RETURNCMD | TPM_NONOTIFY | TPM_BOTTOMALIGN, p.x, p.y, 0, gWnd, nullptr); PostMessageW(gWnd, WM_NULL, 0, 0); DestroyMenu(m);
    if (c >= ID_LIGHT && c <= ID_BLIZZARD) setInt(L"Snowfall", snowfall = c - ID_LIGHT);
    else if (c >= ID_SHALLOW && c <= ID_DEEP) { setInt(L"Depth", depth = c - ID_SHALLOW); auto trim = [](Surf &s) { for (auto &h : s.h) h = min(h, capOf(s)); }; trim(ground); for (auto &s : surfs) trim(*s); }
    else if (c == ID_BEHIND) setInt(L"Behind", behind = !behind);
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
struct SavedBall { int id, parent, block, deco; float x, r, ang, ox, oy, sunk; };
static const uint32_t MAGIC = 0x31574e53;   // "SNW1"
static void save() {
    std::wstring d = dataDir(); if (d.empty()) return; std::wstring f = d + L"\\snow.dat", t = d + L"\\snow.tmp";
    FILE *o = _wfopen(t.c_str(), L"wb"); if (!o) return;
    uint32_t head[3] = {MAGIC, uint32_t(balls.size()), uint32_t(ground.h.size())}; bool ok = fwrite(head, sizeof head, 1, o) == 1;
    for (auto &b : balls) { SavedBall v{b->id, b->parent, b->block, b->deco, b->x, b->r, b->ang, b->ox, b->oy, b->on || b->st != Ball::REST ? 0 : b->sunk}; ok &= fwrite(&v, sizeof v, 1, o) == 1; }
    ok &= fwrite(ground.h.data(), sizeof(float), ground.h.size(), o) == ground.h.size(); ok &= fclose(o) == 0;
    if (ok) MoveFileExW(t.c_str(), f.c_str(), MOVEFILE_REPLACE_EXISTING);   // swap in whole, so a crash never leaves half a file
}
static void load() {
    FILE *i = _wfopen((dataDir() + L"\\snow.dat").c_str(), L"rb"); if (!i) return;
    uint32_t head[3]; auto fine = [](float v, float a, float b) { return v >= a && v <= b; };
    if (fread(head, sizeof head, 1, i) == 1 && head[0] == MAGIC && head[1] <= 300 && head[2] <= 20000) {
        for (uint32_t k = 0; k < head[1]; k++) {
            SavedBall v; if (fread(&v, sizeof v, 1, i) != 1) break;
            if (v.id <= 0 || find(v.id) || !fine(v.r, 3, RMAX) || !fine(v.x, -20000, 20000) || !fine(v.ang, -1e6f, 1e6f) || !fine(v.ox, -500, 500) || !fine(v.oy, -500, 500) || !fine(v.sunk, 0, 1000)) continue;
            auto b = std::make_unique<Ball>(); b->id = v.id; b->parent = v.parent; b->block = v.block; b->deco = v.deco & 31; b->r = v.r; b->ang = v.ang; b->ox = v.ox; b->oy = v.oy; b->sunk = v.sunk;
            b->x = clampf(v.x, v.r * .5f, W - v.r * .5f); b->y = H - v.r; b->st = Ball::REST; nextId = max(nextId, v.id + 1); balls.push_back(std::move(b));
        }
        vector<float> h(head[2]); size_t got = fread(h.data(), sizeof(float), h.size(), i);
        for (size_t k = 0; k < min(got, ground.h.size()); k++) if (fine(h[k], 0, 1000)) ground.h[k] = min(h[k], capOf(ground));
    }
    fclose(i);
    for (auto &b : balls) { Ball *p = b.get(); int n = 0; while (p && p->parent && n++ < 300) p = find(p->parent); if (!p || n >= 300) b->parent = 0; }
    for (auto &b : balls) if (!b->parent) { b->y = standOn(*b, ground) - b->r * .93f; place(b.get()); }   // what stood on a window now stands on the ground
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
    ground.L = 0; ground.T = float(H); ground.R = float(W); size_t n = W / int(COL) + 1, was = ground.h.size(); ground.h.resize(n); ground.vis.assign(n, 1);
    for (size_t i = was; i < n; i++) ground.h[i] = 20 + 7 * sinf(i * .021f) + 4 * sinf(i * .053f + 1);   // a little to play with straight away
    if (had) for (auto &b : balls) { b->x = clampf(b->x, b->r, W - b->r); if (!b->on) b->y += dy; }
}
static void tick() {
    static double last = clockNow(); double t = clockNow(); bool busy = held; for (auto &b : balls) busy |= b->st == Ball::FREE;
    if (t - last < (busy ? .010 : W * H > 5000000 ? .040 : .026)) return;
    float dt = float(min(.05, t - last)); last = t; now_ += dt;
    double t0 = clockNow(); trackWindows(); double t1 = clockNow(); if (hidden || away) { if (held) { held = 0; ReleaseCapture(); } return; }
    // trail times must match letGo's clock
    double sim = now_; now_ = t; readMouse(); now_ = sim;
    stepBits(dt); slump(ground); for (auto &s : surfs) slump(*s); stepBalls(dt); double t2 = clockNow(); render(); double t3 = clockNow();
    if (testing) { static double a, b, c; static int k; a += t1 - t0; b += t2 - t1; c += t3 - t2; if (++k == 200) { fprintf(stderr, "windows %.2f  motion %.2f  drawing %.2f ms, of which handing over %.2f; bits %d balls %d\n", a * 5, b * 5, c * 5, handing * 5, int(bits.size()), int(balls.size())); a = b = c = handing = 0; k = 0; } }
    static int n = 0; if (++n % 60 == 0 && !held) SetWindowPos(gWnd, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
    static double saved = t; if (t - saved > 20 && !held) { saved = t; save(); }
}
static LRESULT CALLBACK proc(HWND h, UINT m, WPARAM w, LPARAM l) {
    if (m == gTaskbarMsg && m) { addTray(); return 0; }
    switch (m) {
    case WM_TIMER: tick(); return 0;
    case WM_MOUSEACTIVATE: return MA_NOACTIVATE;
    case WM_SETCURSOR: SetCursor(LoadCursorW(nullptr, IDC_HAND)); return TRUE;
    case WM_LBUTTONDOWN: { POINT p{GET_X_LPARAM(l), GET_Y_LPARAM(l)}; ClientToScreen(h, &p); mouseX = lastMX = p.x - OX; mouseY = lastMY = p.y - OY; double s = now_; now_ = clockNow(); grab(); now_ = s; return 0; }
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
    snowfall = clampf(getInt(L"Snowfall", 1), 0, 2); depth = clampf(getInt(L"Depth", 1), 0, 2); behind = getInt(L"Behind", 0);
    gTaskbarMsg = RegisterWindowMessageW(L"TaskbarCreated");
    WNDCLASSW wc{}; wc.lpfnWndProc = proc; wc.hInstance = inst; wc.lpszClassName = L"SnowDesk"; wc.hIcon = LoadIconW(inst, MAKEINTRESOURCEW(1)); RegisterClassW(&wc);
    fit(); gWnd = CreateWindowExW(WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_TOPMOST | WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE, L"SnowDesk", L"SnowDesk", WS_POPUP, OX, OY, W, H, nullptr, nullptr, inst, nullptr);
    if (!gWnd || !px) return 1;
    load(); ShowWindow(gWnd, SW_SHOWNOACTIVATE); addTray(); SetTimer(gWnd, 1, 10, nullptr);
    if (!test && !getInt(L"Welcomed", 0)) {
        setInt(L"Welcomed", 1); help();
        if (MessageBoxW(gWnd, L"Want a snowy winter picture as your wallpaper too?\n\nYou can put your old wallpaper back any time from the snowflake menu.", L"SnowDesk", MB_YESNO | MB_ICONQUESTION | MB_TOPMOST) == IDYES) setWallpaper(102);
    }
    MSG m; while (GetMessageW(&m, nullptr, 0, 0) > 0) { TranslateMessage(&m); DispatchMessageW(&m); }
    return 0;
}
