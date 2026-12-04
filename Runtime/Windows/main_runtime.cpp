// ZRE Standalone Windows Game Runtime (zre_player.exe)
// Strictly separated from editor UI, asset browser, and MCP server.

#include "CAPI/zre_c_api.h"
#include "Core/Json.hpp"
#include "Core/Math.hpp"
#include "Renderer/RHI.hpp"

#include <chrono>
#include <cmath>
#include <cstring>
#include <iostream>
#include <string>
#include <vector>

#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <GL/gl.h>
#endif

static int RunSmokeTest(ZREContext* ctx) {
    std::cout << "[zre_player] Running standalone runtime smoke test...\n";
    if (!zre_race_set_config_json(ctx, "{\"mode\":\"Circuit Race\",\"totalLaps\":2,\"aiCount\":2,\"aiDifficulty\":0.85,\"countdownSec\":0.0}")) {
        std::cerr << "[zre_player] Failed to configure race\n";
        return 1;
    }
    if (!zre_play_start(ctx)) {
        std::cerr << "[zre_player] Failed to start runtime play session\n";
        return 1;
    }
    zre_play_set_input(ctx, 1.0f, 0.0f, 0.0f, false);
    for (int i = 0; i < 120; ++i) {
        zre_play_step(ctx, 1.0f / 60.0f);
    }

    const char* telStr = zre_play_get_telemetry_json(ctx);
    zre::JsonValue tel;
    bool ok = zre::JsonValue::Parse(telStr, tel);
    zre_free_string(telStr);
    if (!ok || !tel.Get("active").AsBool()) {
        std::cerr << "[zre_player] Telemetry invalid\n";
        return 1;
    }
    float spd = tel.Get("speedKmh").AsFloat();
    std::cout << "[zre_player] Telemetry OK: speed=" << spd << " km/h, racers="
              << tel.Get("standings").AsArray().size() << "\n";
    if (spd < 20.0f) {
        std::cerr << "[zre_player] Vehicle failed to accelerate in smoke test\n";
        return 1;
    }
    zre_play_stop(ctx);
    std::cout << "[zre_player] Smoke test PASSED\n";
    return 0;
}

#ifdef _WIN32
static bool gRunning = true;

static LRESULT CALLBACK WndProc(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp) {
    if (msg == WM_CLOSE || msg == WM_DESTROY) {
        gRunning = false;
        PostQuitMessage(0);
        return 0;
    }
    if (msg == WM_KEYDOWN && wp == VK_ESCAPE) {
        gRunning = false;
        PostQuitMessage(0);
        return 0;
    }
    return DefWindowProcA(hwnd, msg, wp, lp);
}

static void SetPerspective(float fovDeg, float aspect, float zNear, float zFar) {
    float fH = std::tan(fovDeg * 3.14159265f / 360.0f) * zNear;
    float fW = fH * aspect;
    glFrustum(-fW, fW, -fH, fH, zNear, zFar);
}

static int RunInteractiveWin32GL(ZREContext* ctx) {
    WNDCLASSA wc{};
    wc.style = CS_OWNDC;
    wc.lpfnWndProc = WndProc;
    wc.hInstance = GetModuleHandleA(nullptr);
    wc.lpszClassName = "ZREPlayerWindow";
    wc.hCursor = LoadCursorA(nullptr, IDC_ARROW);
    RegisterClassA(&wc);

    HWND hwnd = CreateWindowExA(
        0, "ZREPlayerWindow", "ZRE Standalone Game Runtime (WASD/Arrows + Space, Esc to Exit)",
        WS_OVERLAPPEDWINDOW | WS_VISIBLE,
        CW_USEDEFAULT, CW_USEDEFAULT, 1280, 720,
        nullptr, nullptr, wc.hInstance, nullptr);
    if (!hwnd) return 1;

    HDC hdc = GetDC(hwnd);
    PIXELFORMATDESCRIPTOR pfd{};
    pfd.nSize = sizeof(pfd);
    pfd.nVersion = 1;
    pfd.dwFlags = PFD_DRAW_TO_WINDOW | PFD_SUPPORT_OPENGL | PFD_DOUBLEBUFFER;
    pfd.iPixelType = PFD_TYPE_RGBA;
    pfd.cColorBits = 32;
    pfd.cDepthBits = 24;
    int pf = ChoosePixelFormat(hdc, &pfd);
    SetPixelFormat(hdc, pf, &pfd);
    HGLRC hglrc = wglCreateContext(hdc);
    wglMakeCurrent(hdc, hglrc);

    glEnable(GL_DEPTH_TEST);
    glEnable(GL_LIGHTING);
    glEnable(GL_LIGHT0);
    glEnable(GL_COLOR_MATERIAL);
    float lightDir[] = {0.45f, 0.85f, 0.35f, 0.0f};
    glLightfv(GL_LIGHT0, GL_POSITION, lightDir);

    zre_race_set_config_json(ctx, "{\"mode\":\"Circuit Race\",\"totalLaps\":3,\"aiCount\":2,\"aiDifficulty\":0.85,\"countdownSec\":1.0}");
    zre_play_start(ctx);

    auto lastTime = std::chrono::steady_clock::now();
    MSG msg{};
    while (gRunning) {
        while (PeekMessageA(&msg, nullptr, 0, 0, PM_REMOVE)) {
            TranslateMessage(&msg);
            DispatchMessageA(&msg);
        }

        auto now = std::chrono::steady_clock::now();
        float dt = std::chrono::duration<float>(now - lastTime).count();
        lastTime = now;

        float thr = (GetAsyncKeyState('W') & 0x8000 || GetAsyncKeyState(VK_UP) & 0x8000) ? 1.0f : 0.0f;
        float brk = (GetAsyncKeyState('S') & 0x8000 || GetAsyncKeyState(VK_DOWN) & 0x8000) ? 1.0f : 0.0f;
        float str = 0.0f;
        if (GetAsyncKeyState('A') & 0x8000 || GetAsyncKeyState(VK_LEFT) & 0x8000) str -= 1.0f;
        if (GetAsyncKeyState('D') & 0x8000 || GetAsyncKeyState(VK_RIGHT) & 0x8000) str += 1.0f;
        bool hb = (GetAsyncKeyState(VK_SPACE) & 0x8000) != 0;

        zre_play_set_input(ctx, thr, brk, str, hb);
        zre_play_step(ctx, dt);

        RECT rc;
        GetClientRect(hwnd, &rc);
        int w = (rc.right - rc.left) > 0 ? (rc.right - rc.left) : 1;
        int h = (rc.bottom - rc.top) > 0 ? (rc.bottom - rc.top) : 1;
        glViewport(0, 0, w, h);
        glClearColor(0.10f, 0.14f, 0.22f, 1.0f);
        glClear(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);

        glMatrixMode(GL_PROJECTION);
        glLoadIdentity();
        SetPerspective(60.0f, static_cast<float>(w) / static_cast<float>(h), 0.2f, 600.0f);

        const char* telStr = zre_play_get_telemetry_json(ctx);
        zre::JsonValue tel;
        zre::JsonValue::Parse(telStr, tel);
        zre_free_string(telStr);

        glMatrixMode(GL_MODELVIEW);
        glLoadIdentity();
        const auto& cp = tel.Get("chaseCamPos").AsArray();
        const auto& ct = tel.Get("chaseCamTarget").AsArray();
        if (cp.size() == 3 && ct.size() == 3) {
            zre::Mat4 viewM = zre::Mat4::LookAtRH(
                {cp[0].AsFloat(), cp[1].AsFloat(), cp[2].AsFloat()},
                {ct[0].AsFloat(), ct[1].AsFloat(), ct[2].AsFloat()},
                {0.0f, 1.0f, 0.0f});
            glLoadMatrixf(viewM.m);
        }

        const char* rlStr = zre_render_list_get_json(ctx);
        zre::JsonValue rl;
        zre::JsonValue::Parse(rlStr, rl);
        zre_free_string(rlStr);

        for (const auto& item : rl.Get("items").AsArray()) {
            std::string mkey = item.Get("meshKey").AsString();
            ZREMeshView mv{};
            if (!zre_mesh_get_render_data(ctx, mkey.c_str(), &mv)) continue;

            float wm[16]{};
            const auto& ma = item.Get("worldMatrix").AsArray();
            if (ma.size() == 16) for (int i = 0; i < 16; ++i) wm[i] = ma[i].AsFloat();
            const auto& bc = item.Get("baseColor").AsArray();
            float r = bc.size() > 0 ? bc[0].AsFloat(1.0f) : 1.0f;
            float g = bc.size() > 1 ? bc[1].AsFloat(1.0f) : 1.0f;
            float b = bc.size() > 2 ? bc[2].AsFloat(1.0f) : 1.0f;

            glPushMatrix();
            glMultMatrixf(wm);
            glBegin(GL_TRIANGLES);
            for (uint32_t i = 0; i < mv.indexCount; ++i) {
                const ZREVertex& v = mv.vertices[mv.indices[i]];
                glColor3f(v.color[0] * r, v.color[1] * g, v.color[2] * b);
                glNormal3f(v.normal[0], v.normal[1], v.normal[2]);
                glVertex3f(v.pos[0], v.pos[1], v.pos[2]);
            }
            glEnd();
            glPopMatrix();
        }

        SwapBuffers(hdc);
    }

    zre_play_stop(ctx);
    wglMakeCurrent(nullptr, nullptr);
    wglDeleteContext(hglrc);
    ReleaseDC(hwnd, hdc);
    DestroyWindow(hwnd);
    return 0;
}
#endif

int main(int argc, char** argv) {
    bool smokeTest = false;
    std::string projDir;
    for (int i = 1; i < argc; ++i) {
        std::string arg = argv[i];
        if (arg == "--smoke-test") smokeTest = true;
        else if (arg == "--project" && i + 1 < argc) projDir = argv[++i];
    }

    ZREContext* ctx = zre_create();
    if (!ctx) return 1;
    if (!projDir.empty() && !zre_project_open(ctx, projDir.c_str())) {
        std::cerr << "[zre_player] Failed to open project: " << projDir << "\n";
        zre_destroy(ctx);
        return 1;
    }

    int rc = 0;
    if (smokeTest) {
        rc = RunSmokeTest(ctx);
    } else {
#ifdef _WIN32
        rc = RunInteractiveWin32GL(ctx);
#else
        rc = RunSmokeTest(ctx);
#endif
    }

    zre_destroy(ctx);
    return rc;
}
