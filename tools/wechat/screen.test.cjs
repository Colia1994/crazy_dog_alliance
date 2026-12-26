const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

// Run the patched adapter with the same logical window and touch events as WeChat.
const source = fs.readFileSync(process.argv[2], 'utf8').replace(/^import { PlatformRuntime } .*$/m, '');
function screen(windowWidth, windowHeight, pixelRatio, benchmarkLevel, maxDpr) {
  const global = { canvas: { getContext() { return {}; } }, __godotMaxDpr: maxDpr };
  const writes = [];
  for (const key of ['width', 'height']) {
    let value;
    Object.defineProperty(global.canvas, key, {
      get() { return value; },
      set(next) { writes.push(key); value = next; },
    });
  }
  const events = {};
  const api = {
    onWindowResize(f) { events.resize = f; },
    onTouchStart(f) { events.start = f; },
    onTouchMove() {}, onTouchEnd() {},
  };
  const PlatformRuntime = {
    global, requireCapabilities: () => api,
    getSystemInfo: () => ({ windowWidth, windowHeight, pixelRatio, benchmarkLevel }),
    getFileSystemManager: () => null, getNativeWebAssemblyApis: () => [],
  };
  vm.runInNewContext(source, {
    PlatformRuntime, setTimeout, clearTimeout, setInterval, clearInterval,
    requestAnimationFrame() {}, cancelAnimationFrame() {},
  });
  const { window, canvas } = global.__adapter;
  let touch;
  canvas.addEventListener('touchstart', event => { touch = event.changedTouches[0]; });
  return {
    resize(event) {
      writes.length = 0;
      events.resize(event);
      return writes.slice();
    },
    check(width, height, w, h) {
      const rect = canvas.getBoundingClientRect();
      assert.deepEqual([window.innerWidth, window.innerHeight, rect.width, rect.height], [width, height, width, height]);
      assert.deepEqual([canvas.width, canvas.height], [w, h]);
      const dpr = window.devicePixelRatio;
      assert.deepEqual([Math.floor(width * dpr), Math.floor(height * dpr)], [w, h]);
      assert.ok(w * h <= 2160 * 960 && dpr <= pixelRatio);
      const clientX = width * 0.75, clientY = height * 0.25;
      events.start({ changedTouches: [{ clientX, clientY }] });
      assert.deepEqual([touch.clientX, touch.clientY], [clientX, clientY]);
    },
  };
}

const phone = screen(844, 390, 3);
phone.check(844, 390, 2077, 960);
assert.deepEqual(phone.resize({ windowWidth: 844, windowHeight: 390 }), []);
assert.deepEqual(phone.resize({ windowWidth: 843, windowHeight: 390 }), ['width']);
phone.check(843, 390, 2075, 960);
assert.deepEqual(phone.resize({ size: { windowWidth: 390, windowHeight: 844 } }), ['width', 'height']);
phone.check(390, 844, 960, 2077);
phone.resize({ windowWidth: 960, windowHeight: 360 });
phone.check(960, 360, 2351, 881);
assert.deepEqual(phone.resize({ windowWidth: 0, windowHeight: NaN }), []);
phone.check(960, 360, 2351, 881);
screen(844, 390, 3, 10).check(844, 390, 1558, 720);
screen(844, 390, 3, -1).check(844, 390, 2077, 960);
screen(844, 390, 3, 20, 1.5).check(844, 390, 1266, 585);
screen(844, 390, 2).check(844, 390, 1688, 780);
screen(800, 360, 2).check(800, 360, 1600, 720);
screen(1280, 720, 1).check(1280, 720, 1280, 720);
screen(1024, 768, 2).check(1024, 768, 1280, 960);
screen(2560, 1440, 1).check(2560, 1440, 1920, 1080);
console.log('WeChat framebuffer budgets, resize and logical touch coordinates passed');
