#pragma once

#include <stdint.h>
#include <stdbool.h>

typedef struct Viewer Viewer;
bool viewer_init(bool screensaver, bool mouse_dismiss, bool any_key);
int viewer_displays(void);
const char *viewer_display_name(int index);
Viewer *viewer_open(int width, int height, bool fullscreen, int display);
void viewer_destroy(Viewer *view);
bool viewer_select(Viewer *view);
enum { REEF_QUIT, REEF_CONTINUE, REEF_DISPLAYS_CHANGED };
int viewer_events(void);
void viewer_size(int *width, int *height);
// frames a second the display of a view shows, 0 when it does not say
int viewer_refresh(Viewer *view);
// the grid and where it and the status line start, all from common/Kit's Layout; glow is Compose.glow
bool viewer_layout(int width, int height, int cols, int rows, int cell, int base,
                   int origin_x, int origin_y, int hud_x, int hud_y, float glow);
bool viewer_frame(const uint8_t *cells, const uint8_t *glow, const uint8_t *backdrop,
                  const float *water, const char *hud, const float *hud_tint, const char *snapshot);
void viewer_music(const char *path, int volume);
void viewer_close(void);
