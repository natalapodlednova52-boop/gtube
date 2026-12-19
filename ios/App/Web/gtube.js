(function () {
  'use strict';

  var SUBSCRIBE_TEXTS = [
    'subscribe', 'подписаться', 'suscribirse', "s'abonner", 'abonnieren',
    'iscriversi', 'inscrever-se', '登録', '구독', '订阅', '訂閱'
  ];
  var SUBSCRIBED_TEXTS = [
    'subscribed', 'вы подписаны', 'подписан', 'suscrito', 'abonné',
    'abonniert', 'iscritto', 'inscrito', '登録済み', '구독중', '已订阅', '已訂閱'
  ];
  var CANDIDATE_SELECTOR = 'button, [role="button"], ytm-button-renderer, yt-button-shape';
  var PALETTE_MAP = [
    ['primary', '--gt-primary'],
    ['onPrimary', '--gt-on-primary'],
    ['primaryContainer', '--gt-primary-container'],
    ['onPrimaryContainer', '--gt-on-primary-container'],
    ['secondaryContainer', '--gt-secondary-container'],
    ['onSecondaryContainer', '--gt-on-secondary-container'],
    ['surface', '--gt-surface'],
    ['onSurface', '--gt-on-surface'],
    ['surfaceContainerLow', '--gt-surface-low'],
    ['surfaceContainer', '--gt-surface-container'],
    ['surfaceContainerHigh', '--gt-surface-high'],
    ['surfaceContainerHighest', '--gt-surface-highest'],
    ['outline', '--gt-outline'],
    ['outlineVariant', '--gt-outline-variant'],
    ['red', '--gt-red']
  ];
  var PALETTE_DEFAULTS = {
    light: {
      primary: '#6750A4', onPrimary: '#FFFFFF', primaryContainer: '#EADDFF',
      onPrimaryContainer: '#21005D', secondaryContainer: '#E8DEF8',
      onSecondaryContainer: '#1D192B', surface: '#FEF7FF', onSurface: '#1D1B20',
      surfaceContainerLow: '#F7F2FA', surfaceContainer: '#F3EDF7',
      surfaceContainerHigh: '#ECE6F0', surfaceContainerHighest: '#E6E0E9',
      outline: '#79747E', outlineVariant: '#CAC4D0', red: '#CC0000'
    },
    dark: {
      primary: '#D0BCFF', onPrimary: '#381E72', primaryContainer: '#4F378B',
      onPrimaryContainer: '#EADDFF', secondaryContainer: '#4A4458',
      onSecondaryContainer: '#E8DEF8', surface: '#141218', onSurface: '#E6E0E9',
      surfaceContainerLow: '#1D1B20', surfaceContainer: '#211F26',
      surfaceContainerHigh: '#2B2930', surfaceContainerHighest: '#36343B',
      outline: '#938F99', outlineVariant: '#49454F', red: '#FF4E45'
    }
  };

  var state = {
    settings: null,
    speed: 1,
    rawPalette: null,
    hasExplicitScheme: false,
    observer: null,
    observerConnected: false,
    markTimer: null,
    mutating: false,
    lastFullscreen: false,
    lastNavAt: 0,
    lastRouteKey: '',
    lastRouteAt: 0,
    mediaBound: false
  };

  function post(message) {
    try {
      var handlers = window.webkit && window.webkit.messageHandlers;
      var gtube = handlers && handlers.gtube;
      if (gtube && typeof gtube.postMessage === 'function') {
        gtube.postMessage(message);
      }
    } catch (e) {}
  }

  function isWordChar(ch) {
    return /[0-9a-z\u00c0-\u024f\u0400-\u04ff\u3040-\u30ff\u3400-\u9fff\uac00-\ud7af]/i.test(ch);
  }

  function matchList(t, list) {
    for (var i = 0; i < list.length; i++) {
      var term = list[i];
      if (t === term) return true;
      if (t.indexOf(term) === 0 && t.length > term.length && !isWordChar(t.charAt(term.length))) {
        return true;
      }
    }
    return false;
  }

  function classifyValue(raw) {
    if (raw === null || raw === undefined) return null;
    var t = String(raw).replace(/\s+/g, ' ').trim().toLowerCase();
    if (!t) return null;
    if (matchList(t, SUBSCRIBED_TEXTS)) return 'subscribed';
    if (matchList(t, SUBSCRIBE_TEXTS)) return 'sub';
    return null;
  }

  function classifyElement(el) {
    var kind = classifyValue(el.textContent);
    if (kind) return kind;
    var aria = el.getAttribute ? el.getAttribute('aria-label') : null;
    if (aria) {
      kind = classifyValue(aria);
      if (kind) return kind;
    }
    return null;
  }

  function toggleClass(el, cls, on) {
    try {
      if (!el.classList) return;
      if (on) {
        if (!el.classList.contains(cls)) el.classList.add(cls);
      } else if (el.classList.contains(cls)) {
        el.classList.remove(cls);
      }
    } catch (e) {}
  }

  function prefersDark() {
    try {
      return !!(window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches);
    } catch (e) {
      return false;
    }
  }

  function isHexColor(value) {
    return typeof value === 'string' && /^#([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(value.trim());
  }

  function setRootAttr(name, value) {
    var root = document.documentElement;
    if (!root) return;
    try {
      if (root.getAttribute(name) !== value) root.setAttribute(name, value);
    } catch (e) {}
  }

  function writePalette(rawPalette, scheme) {
    var root = document.documentElement;
    if (!root || !root.style) return;
    var source = rawPalette && typeof rawPalette === 'object' ? rawPalette : {};
    var defaults = PALETTE_DEFAULTS[scheme === 'dark' ? 'dark' : 'light'];
    for (var i = 0; i < PALETTE_MAP.length; i++) {
      var key = PALETTE_MAP[i][0];
      var cssVar = PALETTE_MAP[i][1];
      var value = source[key];
      if (!isHexColor(value)) value = defaults[key];
      try { root.style.setProperty(cssVar, value); } catch (e) {}
    }
  }

  function markLegacyButtons() {
    if (!document.body) return;
    var retro = !!(state.settings && state.settings.retro);
    if (!retro) {
      var stray = document.querySelectorAll('.gt-legacy-sub, .gt-legacy-subscribed');
      for (var s = 0; s < stray.length; s++) {
        toggleClass(stray[s], 'gt-legacy-sub', false);
        toggleClass(stray[s], 'gt-legacy-subscribed', false);
      }
      return;
    }
    var nodes = document.querySelectorAll(CANDIDATE_SELECTOR);
    for (var i = 0; i < nodes.length; i++) {
      var el = nodes[i];
      var kind = classifyElement(el);
      toggleClass(el, 'gt-legacy-sub', kind === 'sub');
      toggleClass(el, 'gt-legacy-subscribed', kind === 'subscribed');
    }
  }

  function disconnectObserver() {
    if (state.observer && state.observerConnected) {
      try { state.observer.disconnect(); } catch (e) {}
      state.observerConnected = false;
    }
  }

  function connectObserver() {
    if (!state.observer || !document.body || state.observerConnected || state.mutating) return;
    try {
      state.observer.observe(document.body, { childList: true, subtree: true });
      state.observerConnected = true;
    } catch (e) {}
  }

  function safeMark() {
    if (!document.body || state.mutating) return;
    if (state.markTimer) {
      clearTimeout(state.markTimer);
      state.markTimer = null;
    }
    disconnectObserver();
    state.mutating = true;
    try {
      markLegacyButtons();
    } catch (e) {
    } finally {
      state.mutating = false;
    }
    connectObserver();
  }

  function scheduleMark(delay) {
    if (state.markTimer) return;
    state.markTimer = setTimeout(function () {
      state.markTimer = null;
      safeMark();
      bindVideos();
    }, typeof delay === 'number' ? delay : 150);
  }

  function setupObserver() {
    if (state.observer || typeof MutationObserver === 'undefined') return;
    state.observer = new MutationObserver(function (mutations) {
      if (state.mutating) return;
      for (var i = 0; i < mutations.length; i++) {
        var m = mutations[i];
        if (m.type === 'childList' && ((m.addedNodes && m.addedNodes.length) || (m.removedNodes && m.removedNodes.length))) {
          scheduleMark(150);
          return;
        }
      }
    });
    connectObserver();
  }

  function getVideos() {
    try { return document.querySelectorAll('video'); } catch (e) { return []; }
  }

  function firstVideo() {
    var list = getVideos();
    return list && list.length ? list[0] : null;
  }

  function applySpeedToVideo(v) {
    if (!v || !state.speed) return;
    try {
      if (Math.abs(v.playbackRate - state.speed) > 0.001) v.playbackRate = state.speed;
      if (Math.abs(v.defaultPlaybackRate - state.speed) > 0.001) v.defaultPlaybackRate = state.speed;
    } catch (e) {}
  }

  function applySpeedToVideos() {
    var list = getVideos();
    for (var i = 0; i < list.length; i++) applySpeedToVideo(list[i]);
  }

  function onVideoEvent() {
    applySpeedToVideo(this);
  }

  function onRateChange() {
    if (state.speed && Math.abs(this.playbackRate - state.speed) > 0.001) {
      applySpeedToVideo(this);
    }
  }

  function isFullscreen() {
    try {
      if (document.fullscreenElement || document.webkitFullscreenElement) return true;
      var list = getVideos();
      for (var i = 0; i < list.length; i++) {
        if (list[i].webkitDisplayingFullscreen) return true;
      }
    } catch (e) {}
    return false;
  }

  function reportFullscreen() {
    var value = isFullscreen();
    if (value !== state.lastFullscreen) {
      state.lastFullscreen = value;
      post({ type: 'fullscreen', value: value });
    }
  }

  function onFullscreenEvent() {
    setTimeout(reportFullscreen, 60);
  }

  function bindVideo(v) {
    if (!v || v.__gtubeBound) return;
    v.__gtubeBound = true;
    try {
      v.addEventListener('loadedmetadata', onVideoEvent);
      v.addEventListener('play', onVideoEvent);
      v.addEventListener('ratechange', onRateChange);
      v.addEventListener('webkitbeginfullscreen', onFullscreenEvent);
      v.addEventListener('webkitendfullscreen', onFullscreenEvent);
      v.addEventListener('fullscreenchange', onFullscreenEvent);
      v.addEventListener('webkitfullscreenchange', onFullscreenEvent);
    } catch (e) {}
    applySpeedToVideo(v);
  }

  function bindVideos() {
    var list = getVideos();
    for (var i = 0; i < list.length; i++) bindVideo(list[i]);
    applySpeedToVideos();
  }

  function getVideoId() {
    var href = '';
    try { href = String(location.href || ''); } catch (e) {}
    var patterns = [
      /[?&]v=([A-Za-z0-9_-]{6,})/,
      /\/shorts\/([A-Za-z0-9_-]{6,})/,
      /youtu\.be\/([A-Za-z0-9_-]{6,})/,
      /\/live\/([A-Za-z0-9_-]{6,})/,
      /\/embed\/([A-Za-z0-9_-]{6,})/
    ];
    for (var i = 0; i < patterns.length; i++) {
      var m = patterns[i].exec(href);
      if (m && m[1]) return m[1];
    }
    return '';
  }

  function reportRoute() {
    var url = '';
    var title = '';
    try {
      url = String(location.href || '');
      title = String(document.title || '');
    } catch (e) {}
    var key = url + '|' + title;
    var now = Date.now();
    if (key === state.lastRouteKey && now - state.lastRouteAt < 800) return;
    state.lastRouteKey = key;
    state.lastRouteAt = now;
    post({ type: 'route', url: url, title: title });
  }

  function onNavigate() {
    var now = Date.now();
    if (now - state.lastNavAt < 100) return;
    state.lastNavAt = now;
    reportRoute();
    var url = location.href;
    var title = document.title;
    setTimeout(function () {
      try {
        if (location.href === url && document.title !== title) reportRoute();
      } catch (e) {}
    }, 500);
    safeMark();
    bindVideos();
    scheduleMark(180);
  }

  function onHistoryChange() {
    reportRoute();
    safeMark();
    bindVideos();
    scheduleMark(180);
  }

  function setupMediaListener() {
    if (state.mediaBound || !window.matchMedia) return;
    state.mediaBound = true;
    try {
      var mq = window.matchMedia('(prefers-color-scheme: dark)');
      var handler = function () {
        var s = state.settings;
        if (!s || s.theme !== 'system' || state.hasExplicitScheme) return;
        var next = mq.matches ? 'dark' : 'light';
        if (next === s.scheme) return;
        s.scheme = next;
        setRootAttr('data-gtube-scheme', next);
        writePalette(state.rawPalette, next);
      };
      if (typeof mq.addEventListener === 'function') mq.addEventListener('change', handler);
      else if (typeof mq.addListener === 'function') mq.addListener(handler);
    } catch (e) {}
  }

  function apply(settings) {
    var raw = settings && typeof settings === 'object' ? settings : {};
    var theme = raw.theme === 'light' || raw.theme === 'dark' ? raw.theme : 'system';
    var explicit = raw.scheme === 'light' || raw.scheme === 'dark';
    var scheme = explicit ? raw.scheme : (theme === 'light' || theme === 'dark' ? theme : (prefersDark() ? 'dark' : 'light'));
    var speed = Number(raw.speed);
    if (!isFinite(speed) || speed <= 0) speed = state.speed > 0 ? state.speed : 1;
    var normalized = {
      theme: theme,
      scheme: scheme,
      material: raw.material === undefined ? true : !!raw.material,
      retro: !!raw.retro,
      focus: !!raw.focus,
      hideShorts: !!raw.hideShorts,
      compact: !!raw.compact,
      speed: speed
    };
    state.settings = normalized;
    state.speed = speed;
    state.rawPalette = raw.palette && typeof raw.palette === 'object' ? raw.palette : null;
    state.hasExplicitScheme = explicit;
    setRootAttr('data-gtube-material', normalized.material ? 'true' : 'false');
    setRootAttr('data-gtube-retro', normalized.retro ? 'true' : 'false');
    setRootAttr('data-gtube-focus', normalized.focus ? 'true' : 'false');
    setRootAttr('data-gtube-hide-shorts', normalized.hideShorts ? 'true' : 'false');
    setRootAttr('data-gtube-compact', normalized.compact ? 'true' : 'false');
    setRootAttr('data-gtube-scheme', normalized.scheme);
    writePalette(state.rawPalette, normalized.scheme);
    setupMediaListener();
    if (document.body) safeMark();
    bindVideos();
    applySpeedToVideos();
    scheduleMark(150);
    return normalized;
  }

  function pause() {
    var v = firstVideo();
    if (!v) return false;
    try { v.pause(); return true; } catch (e) { return false; }
  }

  function play() {
    var v = firstVideo();
    if (!v) return false;
    try {
      var p = v.play();
      if (p && typeof p.catch === 'function') p.catch(function () {});
      return true;
    } catch (e) { return false; }
  }

  function setSpeed(rate) {
    var value = Number(rate);
    if (!isFinite(value) || value <= 0) value = 1;
    if (value < 0.1) value = 0.1;
    if (value > 4) value = 4;
    state.speed = value;
    if (state.settings) state.settings.speed = value;
    applySpeedToVideos();
    return value;
  }

  function seekBy(seconds) {
    var v = firstVideo();
    if (!v) return 0;
    var delta = Number(seconds);
    if (!isFinite(delta)) delta = 0;
    try {
      var duration = v.duration;
      var target = v.currentTime + delta;
      if (target < 0) target = 0;
      if (isFinite(duration) && duration > 0 && target > duration) target = duration;
      v.currentTime = target;
      return target;
    } catch (e) { return 0; }
  }

  function ping() {
    var v = firstVideo();
    var duration = 0;
    var currentTime = 0;
    var paused = true;
    var speed = state.speed || 1;
    if (v) {
      try {
        duration = isFinite(v.duration) ? v.duration : 0;
        currentTime = isFinite(v.currentTime) ? v.currentTime : 0;
        paused = !!v.paused;
        speed = isFinite(v.playbackRate) ? v.playbackRate : speed;
      } catch (e) {}
    }
    var url = '';
    var title = '';
    try {
      url = String(location.href || '');
      title = String(document.title || '');
    } catch (e) {}
    return {
      url: url,
      title: title,
      videoId: getVideoId(),
      hasVideo: !!v,
      paused: paused,
      currentTime: currentTime,
      duration: duration,
      speed: speed,
      fullscreen: isFullscreen()
    };
  }

  function scrollTop() {
    try {
      window.scrollTo({ top: 0, left: 0, behavior: 'smooth' });
    } catch (e) {
      try { window.scrollTo(0, 0); } catch (e2) {}
    }
    try {
      var se = document.scrollingElement || document.documentElement;
      if (se && typeof se.scrollTo === 'function') se.scrollTo({ top: 0, left: 0, behavior: 'smooth' });
    } catch (e3) {}
    try {
      if (document.body && typeof document.body.scrollTo === 'function' && document.body.scrollHeight > window.innerHeight) {
        document.body.scrollTo({ top: 0, left: 0, behavior: 'smooth' });
      }
    } catch (e4) {}
  }

  function init() {
    setupObserver();
    setupMediaListener();
    safeMark();
    bindVideos();
  }

  function onReady() {
    init();
  }

  function tick() {
    try {
      if (!document.body) return;
      if (!state.observer) setupObserver();
      if (!state.observerConnected && !state.mutating) connectObserver();
      bindVideos();
      var retro = !!(state.settings && state.settings.retro);
      if (retro || document.querySelector('.gt-legacy-sub, .gt-legacy-subscribed')) {
        safeMark();
      }
    } catch (e) {}
  }

  window.addEventListener('yt-navigate-finish', onNavigate);
  document.addEventListener('yt-navigate-finish', onNavigate);
  window.addEventListener('popstate', onHistoryChange);
  window.addEventListener('hashchange', onHistoryChange);
  document.addEventListener('fullscreenchange', onFullscreenEvent, true);
  document.addEventListener('webkitfullscreenchange', onFullscreenEvent, true);
  document.addEventListener('webkitbeginfullscreen', onFullscreenEvent, true);
  document.addEventListener('webkitendfullscreen', onFullscreenEvent, true);
  window.addEventListener('load', onReady);
  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', onReady);
  } else {
    setTimeout(init, 0);
  }
  setInterval(tick, 1500);

  window.gtube = {
    apply: apply,
    pause: pause,
    play: play,
    setSpeed: setSpeed,
    seekBy: seekBy,
    ping: ping,
    scrollTop: scrollTop
  };
})();
