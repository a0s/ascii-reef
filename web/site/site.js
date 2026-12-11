import { loadEngine, Tank, Clock } from './reef.js';

const root = document.documentElement;
root.classList.add('js');
const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;
const $ = (selector, within = document) => within.querySelector(selector);
const $$ = (selector, within = document) => [...within.querySelectorAll(selector)];
const pick = (list) => list[Math.floor(Math.random() * list.length)];

// the words the script writes, in the language of the page
const words = {
    en: {
        copy: 'copy', copied: 'copied', selected: 'selected', copyLabel: 'Copy the command', promptLabel: 'Copy the line',
        soundOn: 'Sound on', soundOff: 'Sound off', listen: 'Listen', stop: 'Stop', play: 'Play', pause: 'Pause',
        live: 'live · ', chars: 'chars', paused: 'paused',
        anemone: 'Anemone and its mound', fans: 'Red sea fans', stones: 'Stones', grass: 'Sea grass', clam: 'Clam', kelp: 'Kelp',
    },
    pl: {
        copy: 'kopiuj', copied: 'skopiowano', selected: 'zaznaczono', copyLabel: 'Skopiuj polecenie', promptLabel: 'Skopiuj linijkę',
        soundOn: 'Dźwięk wł.', soundOff: 'Dźwięk wył.', listen: 'Posłuchaj', stop: 'Zatrzymaj', play: 'Wznów', pause: 'Pauza',
        live: 'na żywo · ', chars: 'znaki', paused: 'pauza',
        anemone: 'Ukwiał i jego kopiec', fans: 'Czerwone gorgonie', stones: 'Kamienie', grass: 'Trawa morska', clam: 'Przydacznia', kelp: 'Kelp',
    },
    de: {
        copy: 'kopieren', copied: 'kopiert', selected: 'markiert', copyLabel: 'Befehl kopieren', promptLabel: 'Zeile kopieren',
        soundOn: 'Ton an', soundOff: 'Ton aus', listen: 'Anhören', stop: 'Stopp', play: 'Weiter', pause: 'Pause',
        live: 'live · ', chars: 'Zeichen', paused: 'pausiert',
        anemone: 'Anemone mit Hügel', fans: 'Rote Seefächer', stones: 'Steine', grass: 'Seegras', clam: 'Riesenmuschel', kelp: 'Kelp',
    },
    pt: {
        copy: 'copiar', copied: 'copiado', selected: 'selecionado', copyLabel: 'Copiar o comando', promptLabel: 'Copiar a linha',
        soundOn: 'Som ligado', soundOff: 'Som desligado', listen: 'Ouvir', stop: 'Parar', play: 'Continuar', pause: 'Pausar',
        live: 'ao vivo · ', chars: 'caracteres', paused: 'pausado',
        anemone: 'Anêmona e seu montículo', fans: 'Gorgônias vermelhas', stones: 'Pedras', grass: 'Capim-marinho', clam: 'Ostra-gigante', kelp: 'Kelp',
    },
    ja: {
        copy: 'コピー', copied: 'コピー済', selected: '選択済', copyLabel: 'コマンドをコピー', promptLabel: 'この行をコピー',
        soundOn: 'サウンド オン', soundOff: 'サウンド オフ', listen: '聴いてみる', stop: '止める', play: '再開', pause: '一時停止',
        live: 'ライブ · ', chars: '文字', paused: '一時停止中',
        anemone: 'イソギンチャクとその土台', fans: '赤いウミウチワ', stones: '石', grass: '海草', clam: 'シャコガイ', kelp: 'ケルプ',
    },
    zh: {
        copy: '复制', copied: '已复制', selected: '已选中', copyLabel: '复制命令', promptLabel: '复制这一行',
        soundOn: '声音开', soundOff: '声音关', listen: '听一听', stop: '停止', play: '继续', pause: '暂停',
        live: '实时 · ', chars: '字符', paused: '已暂停',
        anemone: '海葵和它的礁石', fans: '红色海扇', stones: '石头', grass: '海草', clam: '砗磲', kelp: '海藻',
    },
}[root.lang.slice(0, 2)] ?? {};

// the language menu closes on a click elsewhere or on Escape
const languages = $('details.lang');
if (languages) {
    document.addEventListener('click', (e) => { if (!languages.contains(e.target)) languages.open = false; });
    document.addEventListener('keydown', (e) => {
        if (e.key === 'Escape' && languages.open) { languages.open = false; $('summary', languages).focus(); }
    });
}

// a language picked by hand is kept, and the English page sends the reader on to it next time
for (const link of $$('.lang a[hreflang]')) {
    link.addEventListener('click', (e) => {
        try { localStorage.setItem('lang', link.hreflang.slice(0, 2)); } catch {}
        if (link.hasAttribute('aria-current')) return e.preventDefault();
        link.href = new URL(link.getAttribute('href') + location.hash, location.href).href;
    });
}

// what is on the page arrives as it is scrolled to

const arriving = new IntersectionObserver((entries) => {
    for (const e of entries) {
        if (!e.isIntersecting) continue;
        arriving.unobserve(e.target);
        if (e.target.matches('[data-decode]')) decode(e.target); else e.target.classList.add('in');
    }
}, { rootMargin: '0px 0px -8% 0px', threshold: 0.08 });
$$('.reveal, [data-decode]').forEach((el) => arriving.observe(el));

/// A label settles out of the characters the scenes are drawn with.
function decode(el) {
    if (calm) return;
    const text = el.textContent, ramp = '.:;-=+*/|ox08#%@', steps = 22;
    let step = 0;
    const timer = setInterval(() => {
        step++;
        const settled = Math.floor(text.length * step / steps);
        el.textContent = [...text].map((c, i) => (i < settled || c === ' ' ? c : pick([...ramp]))).join('');
        if (step >= steps) clearInterval(timer);
    }, 32);
}

if (!calm) {
    const bubbles = $('.bubbles');
    for (let i = 0; i < 18; i++) {
        const b = document.createElement('span');
        b.textContent = pick(['o', 'o', 'O', '.', '°']);
        const seconds = 20 + Math.random() * 26;
        b.style.cssText = `left:${(Math.random() * 100).toFixed(1)}%;font-size:${(11 + Math.random() * 13).toFixed(0)}px;` +
            `animation-duration:${seconds.toFixed(1)}s;animation-delay:${(-Math.random() * seconds).toFixed(1)}s;` +
            `--sway:${(Math.random() * 80 - 40).toFixed(0)}px`;
        bubbles.append(b);
    }
}

// sand along the bottom of the page

function sand() {
    const wave = $('.wave'), cols = Math.ceil(wave.clientWidth / 7.4) + 4;
    wave.textContent = [0.3, 0.72, 1].map((share) =>
        Array.from({ length: cols }, () => (Math.random() < share ? pick(':.:.:_') : ' ')).join('')).join('\n');
}
sand();
let sanded;
addEventListener('resize', () => { clearTimeout(sanded); sanded = setTimeout(sand, 200); });

// commands to copy

for (const block of $$('.code')) {
    const button = document.createElement('button');
    button.type = 'button';
    button.textContent = words.copy;
    button.setAttribute('aria-label', words.copyLabel);
    button.addEventListener('click', async () => {
        try {
            await navigator.clipboard.writeText($('pre', block).textContent.trim());
            button.textContent = words.copied;
        } catch {
            getSelection().selectAllChildren($('pre', block));
            button.textContent = words.selected;
        }
        button.classList.add('done');
        setTimeout(() => { button.textContent = words.copy; button.classList.remove('done'); }, 1600);
    });
    block.append(button);
}

// the line that adds an animal, with the one typed into it

const prompt = $('.prompt');
if (prompt) {
    const input = $('input', prompt);
    const button = $('button', prompt);
    const wide = (text) => [...text].reduce((n, c) => n + (c.codePointAt(0) >= 0x2e80 ? 2 : 1), 0);
    const fit = () => { input.style.width = `${Math.max(wide(input.value), wide(input.placeholder)) + 1}ch`; };
    const line = () => `${$('span', prompt).textContent} ${input.value.trim() || input.placeholder}.`;
    const copy = async () => {
        try {
            await navigator.clipboard.writeText(line());
            button.textContent = words.copied;
        } catch {
            const scratch = Object.assign(document.createElement('textarea'), { value: line() });
            document.body.append(scratch);
            scratch.select();
            button.textContent = document.execCommand('copy') ? words.copied : words.selected;
            scratch.remove();
        }
        button.classList.add('done');
        setTimeout(() => { button.textContent = words.copy; button.classList.remove('done'); }, 1600);
    };
    button.textContent = words.copy;
    button.setAttribute('aria-label', words.promptLabel);
    button.addEventListener('click', copy);
    input.addEventListener('input', fit);
    input.addEventListener('keydown', (e) => { if (e.key === 'Enter') button.click(); });
    fit();
}

// a platform at a time

const tabs = $$('[role=tab]');
function choose(tab, focus = false) {
    for (const t of tabs) {
        const on = t === tab;
        t.setAttribute('aria-selected', on);
        t.tabIndex = on ? 0 : -1;
        document.getElementById(t.getAttribute('aria-controls')).hidden = !on;
    }
    if (focus) tab.focus();
}
tabs.forEach((tab, i) => {
    tab.addEventListener('click', () => {
        choose(tab);
        history.replaceState(null, '', `#${tab.id.slice(4)}`);
    });
    tab.addEventListener('keydown', (e) => {
        const by = { ArrowRight: 1, ArrowDown: 1, ArrowLeft: -1, ArrowUp: -1 }[e.key];
        if (!by) return;
        e.preventDefault();
        choose(tabs[(i + by + tabs.length) % tabs.length], true);
    });
});
const platform = navigator.userAgentData?.platform || navigator.platform || '';
const named = document.getElementById(`tab-${location.hash.slice(1)}`);
if (named) { choose(named); $('#install').scrollIntoView(); }
else if (/linux/i.test(platform) && !/android/i.test(navigator.userAgent)) choose($('#tab-linux'));

// the ambient loop

const ambient = $('#ambient'), soundButtons = [$('#sound'), $('#listen')];
function sound(on) {
    ambient.volume = 0.5;
    if (on) ambient.play().catch(() => sound(false)); else ambient.pause();
    $('#sound').textContent = on ? words.soundOn : words.soundOff;
    $('#listen').textContent = on ? words.stop : words.listen;
    soundButtons.forEach((b) => b.setAttribute('aria-pressed', on));
}
soundButtons.forEach((b) => b.addEventListener('click', () => sound(ambient.paused)));

// the scenes, live

function press(group, button) {
    $$('button', group).forEach((b) => b.setAttribute('aria-pressed', b === button));
}

const docs = 'https://raw.githubusercontent.com/a0s/ascii-reef/main/docs/';
const stills = { crab: `${docs}crab.gif`, jellyfish: `${docs}jelly.gif`, manta: new URL('img/manta.jpg', import.meta.url).href };

function withoutEngine() {
    root.classList.add('no-live');
    $('.still').hidden = false;
    for (const canvas of $$('canvas[data-tank]')) {
        const picture = new Image();
        picture.loading = 'lazy';
        picture.alt = canvas.getAttribute('aria-label');
        picture.src = stills[canvas.dataset.tank];
        canvas.replaceWith(picture);
    }
    $$('.glass figcaption').forEach((caption) => { caption.textContent = caption.textContent.replace(words.live, ''); });
}

async function live() {
    const engine = await loadEngine(new URL('reef.wasm', import.meta.url));
    await document.fonts.load('500 16px "JetBrains Mono"').catch(() => {});
    const clock = new Clock();
    clock.paused = calm;
    const settle = (tank) => { for (let i = 0; i < 75; i++) tank.frame(1 / 30); };

    // a visit opens on the reef or under the surface, one as often as the other
    const first = Math.random() < 0.5 ? 'reef' : 'surface';
    const hero = new Tank($('#sea'), engine, { kind: first });
    press($('#scenes'), $(`#scenes [data-scene="${first}"]`));
    if (calm) settle(hero);
    clock.add(hero, { lead: true });
    hero.frame(1 / 30);
    root.classList.add('live');

    const status = $('#status');
    clock.onRate = (rate) => {
        status.textContent = `${words.chars} ${hero.chars}   ${clock.paused ? words.paused : `${Math.round(rate)} fps`}`;
    };

    $('#scenes').addEventListener('click', (e) => {
        const button = e.target.closest('button');
        if (!button) return;
        press($('#scenes'), button);
        hero.show(button.dataset.scene);
        if (clock.paused) settle(hero);
    });
    $('#anew').addEventListener('click', () => { hero.show(hero.kind); if (clock.paused) settle(hero); });

    const pause = $('#pause');
    const paused = (on) => {
        clock.paused = on;
        pause.textContent = on ? words.play : words.pause;
        pause.setAttribute('aria-pressed', on);
    };
    paused(calm);
    pause.addEventListener('click', () => paused(!clock.paused));

    watching(hero.canvas.parentElement);

    const later = window.requestIdleCallback ?? ((run) => setTimeout(run, 300));
    later(() => {
        // close up: one animal alone, larger than the scene makes it
        const closer = { crab: { crabSize: 0.5 }, jellyfish: { jellySize: 0.9 } };
        const alone = { crab: 'crab', jellyfish: 'jelly', manta: 'manta' };
        for (const canvas of $$('canvas[data-tank]')) {
            const options = { ...closer[canvas.dataset.tank] };
            for (const s of engine.species) options[s.key] = s.key === alone[canvas.dataset.tank] ? 1 : 0;
            const tank = new Tank(canvas, engine, { kind: canvas.dataset.tank, options });
            if (calm) settle(tank);
            clock.add(tank);
        }
        options(new Tank($('#stage'), engine, { kind: 'reef' }), clock, settle);
    });
}

/// "Just watch", and the page left alone: what is written over the scene goes away, as a screen saver's desktop does.
function watching(hero) {
    let since = 0, from = null, resting;
    const leave = () => {
        if (!root.classList.contains('watching')) return;
        root.classList.remove('watching');
        if (document.fullscreenElement) document.exitFullscreen().catch(() => {});
    };
    $('#watch').addEventListener('click', () => {
        root.classList.add('watching');
        since = performance.now();
        from = null;
        hero.requestFullscreen?.().catch(() => {});
    });
    document.addEventListener('fullscreenchange', () => { if (!document.fullscreenElement) leave(); });

    const stir = (e) => {
        if (root.classList.contains('watching')) {
            // the pointer rests where the button was: only a real move ends it
            if (performance.now() - since < 700) return;
            if (e.type === 'pointermove') {
                from ??= [e.clientX, e.clientY];
                if (Math.hypot(e.clientX - from[0], e.clientY - from[1]) < 12) return;
            }
            leave();
        }
        root.classList.remove('idle');
        clearTimeout(resting);
        if (!calm) resting = setTimeout(() => { if (scrollY < 80 && !document.hidden) root.classList.add('idle'); }, 25000);
    };
    for (const type of ['pointermove', 'pointerdown', 'keydown', 'wheel', 'touchstart', 'scroll']) {
        addEventListener(type, stir, { passive: true });
    }
    stir({ type: 'start' });
}

/// The options beside the scene they belong to, as in the screen saver's own window.
function options(stage, clock, settle) {
    const panel = $('#panel'), scenes = $('#stage-scenes'), scenery = $('#scenery');
    const sceneryOf = {
        reef: ['anemone', 'fans'],
        aquarium: ['stones', 'grass', 'clam'],
        forest: ['kelp'],
        surface: [],
    };
    const floorless = new Set(['forest', 'surface']);
    const shown = (input) => {
        const v = Number(input.value), out = input.parentElement.querySelector('output');
        if (out) {
            out.textContent = 'percent' in input.dataset ? `${v > 0 ? '+' : ''}${Math.round(v * 100)}%`
                : 'degrees' in input.dataset ? `${v}°` : String(v);
        }
    };
    const changed = () => { if (clock.paused) stage.frame(1 / 30); };

    // a group for every species the page has none for, in the words the species gives; the page's own are translated
    const make = (tag, attrs = {}, ...children) => {
        const e = document.createElement(tag);
        for (const [k, v] of Object.entries(attrs)) e.setAttribute(k, v);
        e.append(...children);
        return e;
    };
    const row = (title, input) => make('label', { class: 'row' }, make('span', { class: 'name' }, title), input,
                                       ...(input.tagName === 'INPUT' ? [make('output')] : []));
    const range = (key, min, max, step, unit) =>
        make('input', { type: 'range', 'data-option': key, min, max, step, ...(unit ? { [`data-${unit}`]: '' } : {}) });
    const sceneryGroup = scenery.closest('fieldset');
    for (const s of stage.species) {
        const count = $(`[data-option="${s.count}"]`, panel);
        if (count) { count.max = s.most; continue; }
        if ($(`fieldset[data-group="${s.key}"]`, panel)) continue;
        const group = make('fieldset', { 'data-group': s.key },
            make('legend', {}, make('label', {}, make('input', { type: 'checkbox', 'data-flag': s.key }), ` ${s.title}`)),
            row('How many', range(s.count, 1, s.most, 1, '')));
        for (const r of s.rows) {
            if (r.items) {
                group.append(row(r.title, make('select', { 'data-option': r.key },
                    ...r.items.map((item, i) => make('option', { value: i }, item)))));
            } else {
                group.append(row(r.title, range(r.key, r.min, r.max, Math.max(r.step, 0.01), r.percent ? 'percent' : '')));
            }
        }
        panel.insertBefore(group, sceneryGroup);
    }
    const walks = new Set(stage.species.filter((s) => s.walks).map((s) => s.key));
    // the knobs of a scene's own place, over the animals: the page's own group is translated, one it has none for is
    // in the words the place gives; either way the ranges are the engine's
    for (const p of stage.places) {
        let group = $(`fieldset[data-place="${p.scene}"]`, panel);
        if (!group) {
            group = make('fieldset', { 'data-place': p.scene }, make('legend', {}, p.title));
            panel.insertBefore(group, $('fieldset[data-group]', panel));
        }
        for (const r of p.rows) {
            let input = $(`[data-option="${r.key}"]`, group);
            if (!input) {
                input = r.items ? make('select', { 'data-option': r.key }, ...r.items.map((item, i) => make('option', { value: i }, item)))
                    : range(r.key, r.min, r.max, r.step, r.unit);
                group.append(row(r.title, input));
            }
            if (!r.items) Object.assign(input, { min: r.min, max: r.max, step: r.step });
        }
    }

    function sync() {
        for (const flag of $$('[data-flag]', panel)) {
            const group = flag.closest('fieldset');
            const none = walks.has(flag.dataset.flag) && floorless.has(stage.kind);
            flag.checked = !none && stage.get(flag.dataset.flag) !== 0;
            flag.disabled = none;
            group.disabled = !flag.checked;
            const note = $('.note', group);
            if (note) note.hidden = !none;
        }
        for (const input of $$('[data-option]', panel)) {
            input.value = stage.get(input.dataset.option);
            shown(input);
        }
        for (const group of $$('fieldset[data-place]', panel)) group.hidden = group.dataset.place !== stage.kind;
        const names = sceneryOf[stage.kind];
        sceneryGroup.hidden = names.length === 0;
        scenery.replaceChildren(...names.map((name) => {
            const label = document.createElement('label'), box = document.createElement('input');
            box.type = 'checkbox';
            box.dataset.scenery = name;
            box.checked = !stage.hidden.has(name);
            box.addEventListener('change', () => { stage.hide(name, !box.checked); if (clock.paused) settle(stage); });
            label.append(box, ` ${words[name]}`);
            return label;
        }));
    }

    panel.addEventListener('input', (e) => {
        const input = e.target;
        if (input.dataset.flag) {
            stage.set(input.dataset.flag, input.checked ? 1 : 0);
            input.closest('fieldset').disabled = !input.checked;
        } else if (input.dataset.option) {
            stage.set(input.dataset.option, input.value);
            shown(input);
        } else return;
        changed();
    });

    const size = $('#char-size');
    let sizing;
    size.addEventListener('input', () => {
        size.parentElement.querySelector('output').textContent = `${size.value}%`;
        clearTimeout(sizing);
        sizing = setTimeout(() => { stage.setCharSize(size.value / 100); if (clock.paused) settle(stage); }, 90);
    });

    scenes.addEventListener('click', (e) => {
        const button = e.target.closest('button');
        if (!button) return;
        press(scenes, button);
        stage.show(button.dataset.scene);
        if (clock.paused) settle(stage);
        sync();
    });
    $('#start-over').addEventListener('click', () => { stage.show(stage.kind); if (clock.paused) settle(stage); });

    stage.fit();
    if (clock.paused) settle(stage);
    clock.add(stage);
    sync();
}

live().catch((error) => {
    console.warn('ASCII Reef: no live scene here,', error);
    withoutEngine();
});
