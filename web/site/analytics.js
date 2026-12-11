// Google Analytics 4 under Consent Mode: no cookie is set until the reader allows it in the strip at the bottom.
(function () {
    var ID = 'G-SX36PLZ8C9';
    var live = location.hostname === 'ascii-reef.github.io';
    // elsewhere (make serve) events only go to the console, unless ?ga_debug sends them to DebugView
    var debug = /[?&]ga_debug\b/.test(location.search);
    var lang = (document.documentElement.lang || 'en').slice(0, 2);

    var stored;
    try { stored = localStorage.getItem('consent'); } catch (e) {}

    window.dataLayer = window.dataLayer || [];
    function gtag() { dataLayer.push(arguments); }

    if (live || debug) {
        gtag('consent', 'default', {
            analytics_storage: stored === 'granted' ? 'granted' : 'denied',
            ad_storage: 'denied', ad_user_data: 'denied', ad_personalization: 'denied',
        });
        gtag('js', new Date());
        gtag('config', ID, debug ? { debug_mode: true } : {});
        var tag = document.createElement('script');
        tag.async = true;
        tag.src = 'https://www.googletagmanager.com/gtag/js?id=' + ID;
        document.head.appendChild(tag);
    }

    function track(name, params) {
        if (live || debug) gtag('event', name, params || {});
        if (!live) console.debug('[analytics]', name, params || {});
    }

    function consent(choice) {
        try { localStorage.setItem('consent', choice); } catch (e) {}
        if (live || debug) gtag('consent', 'update', { analytics_storage: choice });
        track('consent_choice', { choice: choice });
    }

    var words = {
        en: { ask: 'May this page count visits with Google Analytics cookies?', yes: 'Allow', no: 'No', settings: 'Cookies' },
        pl: { ask: 'Czy ta strona może liczyć wizyty za pomocą plików cookie Google Analytics?', yes: 'Zgoda', no: 'Nie', settings: 'Pliki cookie' },
        de: { ask: 'Darf diese Seite Besuche mit Cookies von Google Analytics zählen?', yes: 'Erlauben', no: 'Nein', settings: 'Cookies' },
        pt: { ask: 'Esta página pode contar visitas com cookies do Google Analytics?', yes: 'Permitir', no: 'Não', settings: 'Cookies' },
        ja: { ask: 'このページで、Google Analytics の Cookie を使って訪問数を計測してもよいですか？', yes: '許可する', no: '許可しない', settings: 'Cookie 設定' },
        zh: { ask: '本页可以使用 Google Analytics Cookie 统计访问量吗？', yes: '允许', no: '不允许', settings: 'Cookie 设置' },
    }[lang] || {};

    var style = '#consent{position:fixed;z-index:50;left:50%;bottom:16px;transform:translateX(-50%);' +
        'width:min(36rem,calc(100% - 32px));box-sizing:border-box;display:flex;flex-wrap:wrap;align-items:center;gap:10px 16px;' +
        'padding:12px 16px;border:1px solid rgba(150,195,230,.3);border-radius:12px;background:rgba(3,11,20,.92);' +
        'backdrop-filter:blur(8px);-webkit-backdrop-filter:blur(8px);color:#a3b5c5;font:500 13px/1.45 ui-monospace,"JetBrains Mono","SF Mono",Menlo,monospace}' +
        '#consent p{flex:1 1 16rem;margin:0}#consent div{display:flex;gap:8px;margin-left:auto}' +
        '#consent button{padding:7px 14px;border:1px solid rgba(150,195,230,.3);border-radius:8px;background:none;color:#e8f0f6;font:inherit;cursor:pointer}' +
        '#consent button:hover{border-color:#e8f0f6}#consent button[data-choice=granted]{border-color:#ff8a3d;background:#ff8a3d;color:#1d0d02}' +
        'html.watching #consent{display:none}';

    function ask() {
        if (document.getElementById('consent')) return;
        var css = document.createElement('style');
        css.textContent = style;
        document.head.appendChild(css);
        var strip = document.createElement('div');
        strip.id = 'consent';
        strip.setAttribute('role', 'region');
        strip.setAttribute('aria-label', words.settings);
        strip.innerHTML = '<p></p><div><button type="button" data-choice="denied"></button>' +
            '<button type="button" data-choice="granted"></button></div>';
        strip.querySelector('p').textContent = words.ask;
        strip.querySelector('[data-choice=denied]').textContent = words.no;
        strip.querySelector('[data-choice=granted]').textContent = words.yes;
        strip.addEventListener('click', function (e) {
            var choice = e.target.closest('button') && e.target.closest('button').dataset.choice;
            if (!choice) return;
            consent(choice);
            strip.remove();
        });
        document.body.appendChild(strip);
    }

    function closest(el, selector) { return el && el.closest ? el.closest(selector) : null; }
    function placement(el) { return closest(el, '.foot') ? 'footer' : closest(el, '.bar') ? 'header' : 'body'; }
    function scene(button) { return button.dataset.scene; }

    function clicked(e) {
        var link = closest(e.target, 'a[href]');
        if (link) {
            var href = link.href;
            if (/buymeacoffee\.com/.test(href)) return track('coffee_click', { placement: placement(link) });
            if (/\.dmg$/.test(href)) return track('dmg_download', { placement: placement(link) });
            if (closest(link, '.lang') && link.hreflang) return track('language_switch', { to_lang: link.hreflang.slice(0, 2) });
            if (/github\.com\/a0s\/ascii-reef/.test(href)) {
                return track('github_click', { placement: placement(link), link_target: href.replace(/^https:\/\/github\.com\/a0s\/ascii-reef/, '') || '/' });
            }
            if (/reddit\.com/.test(href)) return track('reddit_click', { placement: placement(link) });
            return;
        }
        var button = closest(e.target, 'button');
        if (!button) return;
        if (closest(button, '.prompt')) {
            var animal = closest(button, '.prompt').querySelector('input');
            return track('prompt_copy', { animal: animal ? (animal.value.trim() || 'placeholder').slice(0, 100) : '' });
        }
        if (closest(button, '.code')) {
            var panel = closest(button, '[role=tabpanel]');
            var pre = closest(button, '.code').querySelector('pre');
            return track('copy_command', {
                platform: panel ? panel.id.replace('panel-', '') : 'none',
                command: pre ? pre.textContent.trim().split('\n')[0].slice(0, 100) : '',
            });
        }
        if (button.getAttribute('role') === 'tab') return track('install_tab', { platform: button.id.replace('tab-', '') });
        if (closest(button, '#scenes')) return track('scene_select', { scene: scene(button), where: 'hero' });
        if (closest(button, '#stage-scenes')) return track('scene_select', { scene: scene(button), where: 'options' });
        var id = button.id;
        // after the page's own handler has run, so the state read is the new one
        setTimeout(function () {
            if (id === 'anew') track('new_layout', { where: 'hero' });
            else if (id === 'start-over') track('new_layout', { where: 'options' });
            else if (id === 'pause') track('pause_toggle', { state: button.getAttribute('aria-pressed') === 'true' ? 'paused' : 'playing' });
            else if (id === 'sound' || id === 'listen') track('sound_toggle', { state: button.getAttribute('aria-pressed') === 'true' ? 'on' : 'off', where: id === 'sound' ? 'hero' : 'body' });
            else if (id === 'watch') track('just_watch');
        });
    }

    // a command selected and copied by hand
    function copied(e) {
        var node = e.target.nodeType === 1 ? e.target : e.target.parentElement;
        if (closest(node, '.prompt')) return track('prompt_copy', { animal: 'by hand' });
        var block = closest(node, '.code');
        if (!block) return;
        var panel = closest(block, '[role=tabpanel]');
        track('copy_command', { platform: panel ? panel.id.replace('panel-', '') : 'none', command: 'by hand' });
    }

    function toggled(e) {
        var details = e.target;
        if (details.tagName !== 'DETAILS' || !details.open) return;
        var summary = details.querySelector('summary');
        track('details_open', { question: summary ? summary.textContent.trim().slice(0, 100) : '' });
    }

    var settings = {};
    function changed(e) {
        var input = e.target;
        if (!closest(input, '#panel')) return;
        var name = input.dataset.option || input.dataset.flag || input.dataset.scenery || input.id || 'unknown';
        var value = input.type === 'checkbox' ? (input.checked ? 'on' : 'off') : String(input.value);
        // a slider fires change once it is let go; a burst on the same knob counts once
        clearTimeout(settings[name]);
        settings[name] = setTimeout(function () { track('option_change', { option: name.slice(0, 100), setting_value: value }); }, 800);
    }

    function sections() {
        if (!('IntersectionObserver' in window)) return;
        var seen = new IntersectionObserver(function (entries) {
            entries.forEach(function (entry) {
                if (!entry.isIntersecting) return;
                seen.unobserve(entry.target);
                track('section_view', { section: entry.target.id });
            });
        }, { threshold: 0.35 });
        document.querySelectorAll('main section[id]').forEach(function (s) { seen.observe(s); });
    }

    // whether the live scene ran or the page fell back to its still picture
    function engine() {
        var root = document.documentElement, done = false;
        function check() {
            if (done) return;
            var state = root.classList.contains('live') ? 'live' : root.classList.contains('no-live') ? 'still' : '';
            if (!state) return;
            done = true;
            watcher.disconnect();
            track('scene_engine', { state: state });
        }
        var watcher = new MutationObserver(check);
        watcher.observe(root, { attributes: true, attributeFilter: ['class'] });
        check();
    }

    function settingsLink() {
        var nav = document.querySelector('.foot nav');
        if (!nav) return;
        var link = document.createElement('a');
        link.href = '#';
        link.textContent = words.settings;
        link.addEventListener('click', function (e) { e.preventDefault(); ask(); });
        nav.appendChild(link);
    }

    function start() {
        document.addEventListener('click', clicked, true);
        document.addEventListener('copy', copied, true);
        document.addEventListener('toggle', toggled, true);
        document.addEventListener('change', changed, true);
        sections();
        engine();
        settingsLink();
        if (stored !== 'granted' && stored !== 'denied') ask();
    }

    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', start);
    else start();
})();
