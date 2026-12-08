/* Exercise the SDL event policy without opening a window. */
#define main viewer_entry_point
#include "Viewer.c"
#undef main

int reef_main(int argc, char **argv) { (void)argc; (void)argv; return 0; }

static bool check(Uint32 type, SDL_Keycode key, int dx, int expected) {
    SDL_Event event = {0};
    SDL_FlushEvents(SDL_FIRSTEVENT, SDL_LASTEVENT);
    event.type = type;
    if (type == SDL_KEYDOWN) event.key.keysym.sym = key;
    if (type == SDL_MOUSEMOTION) event.motion.xrel = dx;
    return SDL_PushEvent(&event) == 1 && viewer_events() == expected;
}

int main(void) {
    if (SDL_Init(SDL_INIT_EVENTS | SDL_INIT_TIMER) != 0) return 1;
    dismiss_on_input = true;
    dismiss_on_mouse = false;
    dismiss_on_any_key = false;
    bool ok = check(SDL_MOUSEMOTION, 0, 3, REEF_CONTINUE)
        && check(SDL_MOUSEBUTTONDOWN, 0, 0, REEF_CONTINUE)
        && check(SDL_MOUSEWHEEL, 0, 0, REEF_CONTINUE)
        && check(SDL_KEYDOWN, SDLK_a, 0, REEF_CONTINUE)
        && check(SDL_KEYDOWN, SDLK_RETURN, 0, REEF_QUIT)
        && check(SDL_KEYDOWN, SDLK_KP_ENTER, 0, REEF_QUIT)
        && check(SDL_KEYDOWN, SDLK_ESCAPE, 0, REEF_QUIT);
    dismiss_on_mouse = true;
    opened = SDL_GetTicks64() - 1500;
    ok = ok && check(SDL_MOUSEMOTION, 0, 3, REEF_QUIT)
        && check(SDL_MOUSEBUTTONDOWN, 0, 0, REEF_QUIT)
        && check(SDL_MOUSEWHEEL, 0, 0, REEF_QUIT)
        && check(SDL_KEYDOWN, SDLK_a, 0, REEF_CONTINUE);
    dismiss_on_any_key = true;
    ok = ok && check(SDL_KEYDOWN, SDLK_a, 0, REEF_QUIT);
    SDL_Quit();
    if (!ok) { fputs("Input policy test failed\n", stderr); return 1; }
    puts("OK: mouse dismissal, any key, and Enter/Escape");
    return 0;
}
