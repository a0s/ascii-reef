// The scenes on a canvas: reef.wasm makes the frames, the shader below composes them
// the way common/Kit/Compose.swift says, as the Metal and OpenGL ES shaders do.

export const KINDS = { reef: 0, aquarium: 1, forest: 2, surface: 5, crab: 3, jellyfish: 4, manta: 4 };
export const SCENERY = ['anemone', 'fans', 'stones', 'grass', 'clam', 'kelp'];
const GLOW = 0.34;
const FONT = 'ui-monospace, "SF Mono", SFMono-Regular, "JetBrains Mono", Menlo, "DejaVu Sans Mono", monospace';

const VERTEX = `#version 300 es
void main() {
    vec2 p = vec2((gl_VertexID << 1) & 2, gl_VertexID & 2);
    gl_Position = vec4(p * 2.0 - 1.0, 0, 1);
}`;

const FRAGMENT = `#version 300 es
precision highp float; precision highp int;
uniform highp sampler2D cells, halo, backdrop, atlas;
uniform vec2 canvas, origin;
uniform ivec2 tile;
uniform vec3 top, deep;
uniform float glow;
out vec4 color;
void main() {
    vec2 frag = vec2(gl_FragCoord.x, canvas.y - gl_FragCoord.y);
    vec2 uv = frag / canvas, v = uv - vec2(0.5, 0.42);
    vec3 col = mix(top, deep, smoothstep(0.0, 0.9, uv.y)) * (1.0 - 0.55 * dot(v, v));
    vec2 px = frag - origin, cf = px / vec2(tile);
    vec2 guv = cf / vec2(textureSize(cells, 0));
    col += texture(backdrop, guv).rgb + glow * texture(halo, guv).rgb;
    ivec2 ci = ivec2(floor(cf));
    vec4 c = texelFetch(cells, ci, 0);
    int i = int(c.a * 255.0 + 0.5);
    if (i > 0) col = mix(col, c.rgb, texelFetch(atlas, ivec2(i % 16, i / 16) * tile + ivec2(px) - ci * tile, 0).a);
    color = vec4(col, 1);
}`;

// What the Swift runtime asks of WASI: a clock it never reads, no files, no arguments.
function wasi(memory) {
    const u32 = () => new Uint32Array(memory().buffer);
    const none = (count, size) => { const m = u32(); m[count >> 2] = 0; m[size >> 2] = 0; return 0; };
    const BADF = 8, NOENT = 44;
    return {
        args_get: () => 0,
        args_sizes_get: none,
        environ_get: () => 0,
        environ_sizes_get: none,
        fd_close: () => 0,
        fd_fdstat_get: (fd, at) => {
            if (fd > 2) return BADF;
            new Uint8Array(memory().buffer, at, 24).fill(0)[0] = 2;
            return 0;
        },
        fd_prestat_get: () => BADF,
        fd_prestat_dir_name: () => BADF,
        fd_read: () => BADF,
        fd_seek: () => BADF,
        fd_write: (fd, iovs, count, written) => {
            const m = u32(), bytes = new Uint8Array(memory().buffer);
            let text = '', total = 0;
            for (let i = 0; i < count; i++) {
                const at = m[(iovs >> 2) + i * 2], n = m[(iovs >> 2) + i * 2 + 1];
                text += new TextDecoder().decode(bytes.slice(at, at + n));
                total += n;
            }
            if (text.trim()) console.warn('reef.wasm:', text.trimEnd());
            m[written >> 2] = total;
            return 0;
        },
        path_open: () => NOENT,
        proc_exit: (code) => { throw new Error(`reef.wasm stopped (${code})`); },
        random_get: (at, n) => {
            const bytes = new Uint8Array(memory().buffer, at, n);
            for (let i = 0; i < n; i += 65536) crypto.getRandomValues(bytes.subarray(i, Math.min(i + 65536, n)));
            return 0;
        },
    };
}

let engine;

/// The engine, fetched and started once.
export function loadEngine(url) {
    engine ??= (async () => {
        let instance;
        const imports = { wasi_snapshot_preview1: wasi(() => instance.exports.memory) };
        const response = fetch(url);
        try {
            ({ instance } = await WebAssembly.instantiateStreaming(response, imports));
        } catch {
            // a server that does not call it application/wasm
            ({ instance } = await WebAssembly.instantiate(await (await fetch(url)).arrayBuffer(), imports));
        }
        const x = instance.exports;
        x._initialize();
        const text = (at) => {
            // the memory may have grown since the last call, which detaches an older view
            const bytes = new Uint8Array(x.memory.buffer);
            let end = at;
            while (bytes[end]) end++;
            return new TextDecoder().decode(bytes.subarray(at, end));
        };
        const keys = text(x.reef_keys());
        // every species as the options windows lay it out
        const species = JSON.parse(text(x.reef_species()));
        // and the knobs of each scene's own place
        const places = x.reef_places ? JSON.parse(text(x.reef_places())) : [];
        return { x, fields: Object.fromEntries(keys.split(' ').map((key, i) => [key, i])), species, places };
    })();
    return engine;
}

function shader(gl, type, source) {
    const s = gl.createShader(type);
    gl.shaderSource(s, source);
    gl.compileShader(s);
    if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(s));
    return s;
}

/// The characters from " " to "~", 16 to a row, each in a cell of its own: white on nothing.
function atlas(cw, ch) {
    const sheet = document.createElement('canvas');
    sheet.width = 16 * cw;
    sheet.height = 6 * ch;
    const c = sheet.getContext('2d');
    c.font = `500 100px ${FONT}`;
    const size = 100 * cw / c.measureText('0').width;
    c.font = `500 ${size}px ${FONT}`;
    const m = c.measureText('0');
    const ascent = m.fontBoundingBoxAscent ?? size * 0.95, descent = m.fontBoundingBoxDescent ?? size * 0.25;
    const baseline = Math.round((ch + ascent - descent) / 2);
    c.fillStyle = '#fff';
    for (let i = 1; i < 95; i++) {
        const x = (i % 16) * cw, y = Math.floor(i / 16) * ch;
        c.save();
        c.beginPath();
        c.rect(x, y, cw, ch);
        c.clip();
        c.fillText(String.fromCharCode(32 + i), x, y + baseline);
        c.restore();
    }
    return sheet;
}

/// One scene on one canvas.
export class Tank {
    constructor(canvas, { x, fields, species = [], places = [] }, { kind = 'reef', charSize = 1, hidden = [], maxScale = 2, options = {} } = {}) {
        this.canvas = canvas;
        this.x = x;
        this.fields = fields;
        this.species = species;
        this.places = places;
        this.kind = kind;
        this.charSize = charSize;
        this.hidden = new Set(hidden);
        this.maxScale = maxScale;
        this.options = { ...options };
        this.id = 0;
        this.chars = 0;
        this.newSeed();

        const gl = canvas.getContext('webgl2', { alpha: false, antialias: false, depth: false, stencil: false });
        if (!gl) throw new Error('no WebGL 2');
        this.gl = gl;
        const program = gl.createProgram();
        gl.attachShader(program, shader(gl, gl.VERTEX_SHADER, VERTEX));
        gl.attachShader(program, shader(gl, gl.FRAGMENT_SHADER, FRAGMENT));
        gl.linkProgram(program);
        if (!gl.getProgramParameter(program, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(program));
        gl.useProgram(program);
        this.at = (name) => gl.getUniformLocation(program, name);
        this.textures = ['cells', 'halo', 'backdrop', 'atlas'].map((name, i) => {
            const smooth = name === 'halo' || name === 'backdrop' ? gl.LINEAR : gl.NEAREST;
            const t = gl.createTexture();
            gl.activeTexture(gl.TEXTURE0 + i);
            gl.bindTexture(gl.TEXTURE_2D, t);
            gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, smooth);
            gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MAG_FILTER, smooth);
            gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
            gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
            gl.uniform1i(this.at(name), i);
            return t;
        });
        gl.uniform1f(this.at('glow'), GLOW);
        canvas.addEventListener('webglcontextlost', (e) => { e.preventDefault(); this.lost = true; });
    }

    newSeed() {
        this.seed = crypto.getRandomValues(new Uint32Array(2));
    }

    /// Makes the scene anew when the canvas has changed its size, or when `again` says so.
    fit(again = false) {
        const { canvas, gl, x } = this;
        const scale = Math.min(window.devicePixelRatio || 1, this.maxScale);
        const width = Math.round(canvas.clientWidth * scale), height = Math.round(canvas.clientHeight * scale);
        if (!again && this.id && width === canvas.width && height === canvas.height) return;
        if (width < 16 || height < 16) return;
        // a window being dragged to a new size: wait until it rests, since a new size is a new scene
        if (!again && this.id) {
            const size = `${width}x${height}`, now = performance.now();
            if (this.resting !== size) { this.resting = size; this.since = now; return; }
            if (now - this.since < 250) return;
        }
        this.resting = null;
        canvas.width = width;
        canvas.height = height;
        if (this.id) x.reef_close(this.id);
        let mask = 0;
        SCENERY.forEach((name, i) => { if (this.hidden.has(name)) mask |= 1 << i; });
        this.id = x.reef_open(KINDS[this.kind], width, height, scale, this.charSize, this.seed[0], this.seed[1], mask);
        if (!this.id) return;
        for (const [key, value] of Object.entries(this.options)) x.reef_set(this.id, this.fields[key], value);
        const grid = (what) => x.reef_grid(this.id, what);
        this.cols = grid(0);
        this.rows = grid(1);
        const cw = grid(2), ch = grid(3);
        gl.viewport(0, 0, width, height);
        gl.uniform2f(this.at('canvas'), width, height);
        gl.uniform2f(this.at('origin'), grid(4), grid(5));
        gl.uniform2i(this.at('tile'), cw, ch);
        const water = Array.from({ length: 6 }, (_, i) => x.reef_water(this.id, i));
        gl.uniform3fv(this.at('top'), water.slice(0, 3));
        gl.uniform3fv(this.at('deep'), water.slice(3));
        for (let i = 0; i < 3; i++) {
            gl.activeTexture(gl.TEXTURE0 + i);
            gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, this.cols, this.rows, 0, gl.RGBA, gl.UNSIGNED_BYTE, null);
        }
        gl.activeTexture(gl.TEXTURE0 + 3);
        gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, atlas(cw, ch));
    }

    /// The scene `dt` seconds on, drawn.
    frame(dt) {
        if (this.lost) return;
        this.fit();
        if (!this.id) return;
        const { gl, x } = this;
        // the day outside, when the scene begins and once a minute after
        const now = new Date();
        if (this.timed !== this.id || now - this.timeSet > 60000) {
            const day = Math.floor((now - new Date(now.getFullYear(), 0, 0)) / 86400000);
            x.reef_clock(this.id, now.getHours() + now.getMinutes() / 60 + now.getSeconds() / 3600, day);
            this.timed = this.id;
            this.timeSet = now;
        }
        const at = x.reef_step(this.id, dt);
        if (!at) return;
        const n = this.cols * this.rows * 4;
        const layers = new Uint8Array(x.memory.buffer, at, n * 3);
        for (let i = 0; i < 3; i++) {
            gl.activeTexture(gl.TEXTURE0 + i);
            gl.texSubImage2D(gl.TEXTURE_2D, 0, 0, 0, this.cols, this.rows, gl.RGBA, gl.UNSIGNED_BYTE,
                             layers.subarray(i * n, (i + 1) * n));
        }
        gl.drawArrays(gl.TRIANGLES, 0, 3);
        this.chars = x.reef_grid(this.id, 6);
    }

    /// One of the scene's options, by its key in the settings file.
    set(key, value) {
        this.options[key] = Number(value);
        if (this.id) this.x.reef_set(this.id, this.fields[key], Number(value));
    }

    get(key) {
        return this.id ? this.x.reef_get(this.id, this.fields[key]) : this.options[key] ?? 0;
    }

    /// Another scene, or the same one laid out anew. Each scene keeps its own options, so they start from its defaults.
    show(kind, { keep = false } = {}) {
        if (kind !== this.kind) { this.options = {}; this.hidden.clear(); }
        this.kind = kind;
        if (!keep) this.newSeed();
        this.fit(true);
    }

    setCharSize(share) {
        this.charSize = share;
        this.fit(true);
    }

    hide(name, hidden) {
        if (hidden) this.hidden.add(name); else this.hidden.delete(name);
        this.fit(true);
    }
}

/// Runs the tanks that can be seen, 30 frames a second, as the screen saver does unless told otherwise.
export class Clock {
    constructor() {
        this.tanks = new Map();
        this.rate = 0;
        this.paused = false;
        this.onRate = null;
        this.watch = new IntersectionObserver((entries) => {
            for (const e of entries) {
                const t = this.tanks.get(e.target);
                if (t) t.seen = e.isIntersecting;
            }
        }, { threshold: 0.05 });
        let counted = 0, since = performance.now();
        const tick = (now) => {
            requestAnimationFrame(tick);
            for (const t of this.tanks.values()) {
                if (!t.seen || t.broken || this.paused) { t.last = 0; continue; }
                const dt = t.last ? (now - t.last) / 1000 : 1 / 30;
                if (t.last && dt < 1 / 30 - 0.004) continue;
                t.last = now;
                try { t.tank.frame(dt); } catch (error) { t.broken = true; console.error(error); }
                if (t.lead) counted++;
            }
            if (now - since >= 1000) {
                this.rate = counted * 1000 / (now - since);
                counted = 0;
                since = now;
                this.onRate?.(this.rate);
            }
        };
        requestAnimationFrame(tick);
    }

    /// `lead`: the tank whose frames are counted for the status line.
    add(tank, { lead = false } = {}) {
        const entry = { tank, seen: false, broken: false, last: 0, lead };
        this.tanks.set(tank.canvas, entry);
        this.watch.observe(tank.canvas);
        return entry;
    }
}
