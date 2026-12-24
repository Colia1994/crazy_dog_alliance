// Run against the actual exported loader, replacing only platform calls and WebGL.
const assert = require('node:assert/strict');
const source = require('node:fs').readFileSync(process.argv[2], 'utf8');
const paint = source.slice(source.indexOf('function drawSplash('), source.indexOf('const fallbackCrypto'));
const loader = source.slice(source.indexOf('class Loader {'), source.indexOf('export default Loader;'));
const noop = () => {};

async function check(width, height, withProgress, mode = 'patch', dpr = 2) {
  const screen = { innerWidth: width, innerHeight: height, devicePixelRatio: dpr };
  let pending, resize;
  screen.addEventListener = (_, fn) => { resize = fn; };
  screen.removeEventListener = () => { resize = null; };
  screen.requestAnimationFrame = fn => { assert.ok(!pending); pending = fn; return 1; };
  screen.cancelAnimationFrame = () => { pending = null; };
  const flush = () => { const fn = pending; pending = null; fn(); };
  const inset = width === 844 ? 47 : 0;
  const texts = [], images = [], stages = [], regions = [];
  let fullUploads = 0, rejected = 0;
  const gl = {
    viewport: noop, bindTexture: noop, clearColor: noop, clear: noop,
    texImage2D: () => { fullUploads++; },
    texSubImage2D: mode === 'absent' ? null : (_, level, left, top, format, type, patch) => {
      if (mode === 'reject') { rejected++; throw Error('unsupported'); }
      regions.push([left, top, patch.width, patch.height]);
    },
    drawArrays: () => stages.push(view.progress),
  };
  const ctx = {
    createLinearGradient: () => ({ addColorStop: noop }),
    drawImage: (...args) => { if (args[0].src) images.push(args); },
    fillText: (...args) => texts.push(args),
    setTransform: noop, save: noop, restore: noop, fillRect: noop, beginPath: noop,
    arc: noop, closePath: noop, fill: noop, translate: noop, scale: noop, rotate: noop,
  };
  let download, progress, restored = false;
  const api = {
    createCanvas: () => ({ getContext: type => type === 'webgl2' ? gl : ctx }),
    createImage: () => ({ complete: false }),
    loadSubpackage(options) {
      download = options;
      if (withProgress) return { onProgressUpdate(callback) { progress = callback; } };
    },
  };
  const runtime = { getSystemInfo: () => ({ pixelRatio: 3, safeArea: {left: inset, right: width, bottom: height} }) };
  const sdk = {
    set_engine: noop, preloadPersistentPaths: async () => ({}),
    applyPreloadedPersistentPaths: async () => { restored = true; return {}; },
  };
  class Engine {
    constructor() { this.config = { update: noop }; }
    init() {}
    preloadFile() {}
    start() {
      assert.ok(restored);
      assert.equal(view.loadingCanvas, null);
      assert.equal(view._strip, null);
      assert.ok(!pending && !resize);
      assert.equal(view.progress, 100);
    }
  }
  const Loader = Function('_api', '_window', '_global', '_canvas', 'PlatformRuntime', 'godotSdk', '_debugLog',
    'waitForImage', '_persistentWritebackEnabled', '_DEBUG', paint + loader + '\nreturn Loader;')(
    api, screen, { Engine }, api.createCanvas(), runtime, sdk, noop,
    img => new Promise(resolve => { img.onload = resolve; }), false, false);
  Loader.prototype._initWebgl = () => {
    assert.ok(download, 'engine download should begin before shader setup');
    return [null, noop];
  };
  const view = new Loader();
  const pixelWidth = Math.floor(width * dpr), pixelHeight = Math.floor(height * dpr);
  assert.equal(view.loadingCanvas.width, pixelWidth);
  assert.equal(view.loadingCanvas.height, pixelHeight);
  assert.ok(pixelWidth * pixelHeight <= 2160 * 960);
  const started = view.load();
  assert.equal(download.name, 'engine');
  assert.equal(texts[0][0], '汪星人幸存者');
  assert.equal(fullUploads, 1);
  assert.equal(regions.length, 0);
  assert.equal(images.length, 0);
  assert.equal(view.bgImage.src, 'images/rooftop.jpg');
  assert.equal(view.logoImage.src, 'images/logo.png');
  Object.assign(view.bgImage, { width: 1817, height: 866, complete: true }).onload();
  Object.assign(view.logoImage, { width: 780, height: 535, complete: true }).onload();
  await Promise.resolve();
  await Promise.resolve();
  assert.equal(images.length, 2 + rejected * 2);
  const [, x, y, w, h] = images[1];
  assert.ok(x >= inset && x+w <= width && y >= 0 && y+h <= height);
  assert.ok(Math.abs(w/h - 780/535) < 0.001);
  if (mode === 'handoff') {
    progress({progress: 60});
    assert.ok(pending);
  } else if (withProgress) {
    for (const value of [NaN, 20, 45, 45, 10]) progress({progress:value});
    assert.deepEqual(stages, [4, 4]);
    flush();
    for (const value of [100, 101]) progress({progress:value});
    flush();
    assert.deepEqual(stages, [4, 4, 29, 64]);
  }
  if (mode === 'patch') {
    assert.equal(fullUploads, 2);
    assert.equal(images.length, 2, 'progress should not redraw background or logo');
    for (const [left, top, w, h] of regions) {
      assert.ok(left >= 0 && top >= 0 && left + w <= pixelWidth && top + h <= pixelHeight);
      assert.ok(w * h < pixelWidth * pixelHeight * 0.1, 'meter must be under 10% of the canvas');
    }
    screen.innerWidth = width + 12;
    screen.devicePixelRatio = 1.4;
    resize();
    assert.equal(view.loadingCanvas.width, Math.floor((width + 12) * 1.4));
    assert.equal(view.loadingCanvas.height, Math.floor(height * 1.4));
    assert.equal(fullUploads, 3, 'resize refreshes static image');
  }
  download.success();
  await started;
  assert.deepEqual(stages.slice(-3), [70, 90, 100]);
  assert.equal(view.state, 'running');
  assert.ok(texts.every(([,x,y]) => x >= inset && x < width && y > 0 && y < height));
  if (mode === 'handoff') {
    assert.deepEqual(stages, [4, 4, 70, 90, 100]);
  } else if (mode === 'patch') {
    assert.equal(fullUploads, 3);
    assert.equal(regions.length, stages.length - 1);
  } else {
    assert.equal(fullUploads, stages.length + rejected);
    assert.equal(rejected, mode === 'reject' ? 1 : 0);
  }
  const count = stages.length;
  if (progress) progress({ progress: 55 });
  view._drawLoading();
  assert.equal(count, stages.length);
}
(async () => {
  for (const [w,h,dpr] of [[844,390,960/390],[1280,720,1],[1024,768,1.25],[390,844,720/390],[568,320,3],[920,380,2]]) {
    await check(w, h, w >= 800, 'patch', dpr);
  }
  await check(844, 390, true, 'absent');
  await check(844, 390, true, 'reject');
  await check(844, 390, true, 'handoff');
  console.log('Verified splash layout, progress, fallback and engine handoff at 6 sizes');
})().catch(error => { console.error(error); process.exitCode = 1; });
