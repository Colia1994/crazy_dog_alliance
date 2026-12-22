// Run against the actual exported loader, replacing only platform calls and WebGL.
const assert = require('node:assert/strict');
const source = require('node:fs').readFileSync(process.argv[2], 'utf8');
const paint = source.slice(source.indexOf('function drawSplash('), source.indexOf('const fallbackCrypto'));
const loader = source.slice(source.indexOf('class Loader {'), source.indexOf('export default Loader;'));
const noop = () => {};

async function check(width, height, withProgress) {
  const screen = { innerWidth: width, innerHeight: height, devicePixelRatio: 2 };
  const inset = width === 844 ? 47 : 0;
  const texts = [], images = [], stages = [];
  const ctx = {
    createLinearGradient: () => ({ addColorStop: noop }),
    drawImage: (...args) => images.push(args),
    fillText: (...args) => texts.push(args),
    setTransform: noop, save: noop, restore: noop, fillRect: noop, beginPath: noop,
    arc: noop, closePath: noop, fill: noop, translate: noop, scale: noop, rotate: noop,
  };
  let download, progress, restored = false;
  const api = {
    createCanvas: () => ({ getContext: () => ctx }),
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
      assert.equal(view.progress, 100);
    }
  }
  const Loader = Function('_api', '_window', '_global', '_canvas', 'PlatformRuntime', 'godotSdk', '_debugLog',
    'waitForImage', '_persistentWritebackEnabled', '_DEBUG', paint + loader + '\nreturn Loader;')(
    api, screen, { Engine }, api.createCanvas(), runtime, sdk, noop,
    img => new Promise(resolve => { img.onload = resolve; }), false, false);
  Loader.prototype._initWebgl = () => [null, noop];
  Loader.prototype._blit = function () { stages.push(this.progress); };
  const view = new Loader();
  assert.equal(view.loadingCanvas.height, height * 2);
  const started = view.load();
  assert.equal(download.name, 'engine');
  assert.equal(texts[0][0], '汪星人幸存者');
  assert.equal(images.length, 0);
  assert.equal(view.bgImage.src, 'images/rooftop.jpg');
  assert.equal(view.logoImage.src, 'images/logo.png');
  Object.assign(view.bgImage, { width: 1817, height: 866, complete: true }).onload();
  Object.assign(view.logoImage, { width: 780, height: 535, complete: true }).onload();
  await Promise.resolve();
  await Promise.resolve();
  assert.equal(images.length, 2);
  const [, x, y, w, h] = images[1];
  assert.ok(x >= inset && x+w <= width && y >= 0 && y+h <= height);
  assert.ok(Math.abs(w/h - 780/535) < 0.001);
  if (withProgress) {
    for (const value of [NaN, 45, 45, 10, 100, 101]) progress({progress:value});
    assert.deepEqual(stages, [4, 4, 29, 64]);
  }
  download.success();
  await started;
  assert.deepEqual(stages.slice(-3), [70, 90, 100]);
  assert.equal(view.state, 'running');
  assert.ok(texts.every(([,x,y]) => x >= inset && x < width && y > 0 && y < height));
  const count = stages.length;
  if (progress) progress({ progress: 55 });
  view._drawLoading();
  assert.equal(count, stages.length);
}
(async () => {
  for (const [w,h] of [[844,390],[1280,720],[1024,768],[390,844],[568,320],[920,380]]) {
    await check(w, h, w >= 800);
  }
  console.log('Verified splash layout, progress, fallback and engine handoff at 6 sizes');
})().catch(error => { console.error(error); process.exitCode = 1; });
