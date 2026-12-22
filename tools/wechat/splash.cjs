// Insert the same Canvas2D painter we exercise in tests into the exported WeChat loader.
// Keep the template's WebGL blit, lifecycle, file restore and subpackage startup intact.
const fs = require('node:fs');

function drawSplash(ctx, w, h, background, logo, progress, safe) {
  const short = Math.min(w, h);
  const portrait = w < h;
  const inset = safe && safe.left < w / 4 && safe.right <= w && safe.bottom <= h ? safe : null;
  const left = Math.max(w * 0.077, (inset?.left || 0) + short * 0.038);
  const width = portrait ? w * 0.64 : Math.min(w * 0.354, short * 0.76, w * 0.432 - left);
  const cx = portrait ? w / 2 : left + width / 2;
  const cy = portrait ? h * 0.20 : h * 0.414;
  const height = width * 535 / 780;
  const gradient = (y1, y2, start, end) => {
    const g = ctx.createLinearGradient(0, y1, 0, y2);
    g.addColorStop(0, start);
    g.addColorStop(1, end);
    return g;
  };
  const loading = progress < 70;
  const caption = loading ? '小队集合中' : progress < 90 ? '正在布置天台' : '准备出发';
  ctx.save();
  ctx.fillStyle = gradient(0, h, '#281748', '#4a205d');
  ctx.fillRect(0, 0, w, h);
  if (background?.width && background.height && background.complete !== false) {
    // Limit cropping on tablets. Keep the dog's face clear of the wordmark.
    const aspect = background.width / background.height;
    const iw = portrait ? w * 1.98 : Math.max(w, Math.min(h * aspect, w * 1.31));
    const ih = iw / aspect;
    const ix = portrait ? w * 0.5 - iw * 0.69 : (w - iw) * 0.5;
    const iy = (h - ih) * 0.5 + (portrait ? h * 0.055 : 0);
    ctx.drawImage(background, ix, iy, iw, ih);
    if (iy > 0) {
      const fade = Math.min(ih * 0.18, h * 0.14);
      ctx.fillStyle = gradient(iy, iy + fade, '#281748', 'rgba(40,23,72,0)');
      ctx.fillRect(0, 0, w, iy + fade);
      ctx.fillStyle = gradient(iy + ih - fade, iy + ih, 'rgba(33,19,60,0)', '#21133c');
      ctx.fillRect(0, iy + ih - fade, w, h);
    }
  }
  if (logo?.width && logo.height && logo.complete !== false) {
    ctx.drawImage(logo, cx - width / 2, cy - height / 2, width, height);
  } else {
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillStyle = '#ffedc1';
    ctx.font = 'bold ' + Math.round(width * 0.152) + 'px sans-serif';
    ctx.fillText('汪星人幸存者', cx, cy);
  }

  const track = width * 0.91;
  const unit = Math.min(track / 248, short / 350);
  const x = cx - track / 2;
  const y = portrait ? h * 0.878 : cy + height * 0.5 + h * 0.096;
  function pill(x0, y0, length, radius, fill) {
    ctx.fillStyle = fill;
    ctx.beginPath();
    ctx.arc(x0 + radius, y0, radius, Math.PI / 2, Math.PI * 1.5);
    ctx.arc(x0 + length - radius, y0, radius, -Math.PI / 2, Math.PI / 2);
    ctx.closePath();
    ctx.fill();
  }
  function dot(px, py, radius, fill) {
    ctx.fillStyle = fill;
    ctx.beginPath();
    ctx.arc(px, py, radius, 0, Math.PI * 2);
    ctx.fill();
  }
  pill(x - 3*unit, y, track + 6*unit, 7.5*unit, '#211132');
  pill(x, y, track, 4.5*unit, '#6c497d');
  const filled = 10*unit + (track - 10*unit) * Math.max(0, Math.min(1, progress / 100));
  pill(x, y, filled, 4.5*unit, gradient(y - 4*unit, y + 4*unit, '#ffefa0', '#ff9a31'));
  ctx.save();
  ctx.translate(x + filled - 5*unit, y);
  ctx.scale(unit, unit);
  ctx.rotate(0.21);
  dot(0,0,14,'#27133e');
  dot(0,0,11.7,'#ffbf3c');
  dot(0,-1,10.6,'#ffec93');
  for (const [dx,dy,r] of [[-6,-2,1.85],[-2.4,-5.2,2],[2.4,-5.2,2],[6,-2,1.85],[-2.5,3.7,3.1],[2.5,3.7,3.1],[0,1.95,3.45]]) {
    dot(dx,dy,r,'#5c2942');
  }
  ctx.restore();
  const size = Math.max(12, Math.round(14 * unit));
  ctx.font = 'bold ' + size + 'px sans-serif';
  ctx.textBaseline = 'middle';
  ctx.textAlign = 'center';
  const ty = y + Math.max(24 * unit, 19);
  ctx.fillStyle = '#27133e';
  ctx.fillText(caption + '…', cx, ty + 1.5 * unit);
  ctx.fillStyle = '#fff6dc';
  ctx.fillText(caption + '…', cx, ty);
  ctx.restore();
}

function patchLoader(source) {
  function replace(from, to) {
    if (source.split(from).length !== 2) throw Error('Unexpected loader signature ' + from);
    source = source.replace(from, () => to);
  }
  function section(start, end, replacement) {
    const a = source.indexOf(start), b = source.indexOf(end, a);
    if (a < 0 || b <= a) throw Error('Unexpected loader section ' + start);
    replace(source.slice(a, b), replacement + '\n\n');
  }
  section('const LoaderConfig = {', 'const fallbackCrypto', drawSplash.toString() +
    '\n\nconst LoaderConfig = { logo: "images/logo.png", background: "images/rooftop.jpg" };');
  replace('this.loadingDpr = loadingDpr;', 'this.loadingDpr = Math.min(loadingDpr, Number(_window.devicePixelRatio) || 2);');
  replace('_api.loadSubpackage({ name: "engine", success: resolve, fail: reject });',
    `const task = _api.loadSubpackage({ name: "engine", success: resolve, fail: reject });
      if (typeof task?.onProgressUpdate === "function") {
        task.onProgressUpdate(({ progress }) => {
          // Download occupies the first part of the journey. Avoid repeated full-canvas uploads.
          if (Number.isFinite(progress)) this._step(4 + Math.floor(Math.min(progress, 100) / 8) * 5);
        });
      }`);
  replace('    this._step();\n  }\n\n  _step() {', '    this._step(70);\n  }\n\n  _step(value) {');
  replace('this.progress = Math.min(this.progress + 1, 3);',
    'if (value <= this.progress) return;\n    this.progress = Math.min(100, value);');
  section('    ctx.fillStyle = this.config.backgroundColor;', '    this._blit();',
    '    drawSplash(ctx, w, h, this.bgImage, this.logoImage, this.progress, PlatformRuntime.getSystemInfo().safeArea);');
  replace('this._step();\n      await this.loadSubpackages();', 'this._step(4);\n      await this.loadSubpackages();');
  replace('      this._step();\n      const _Engine', '      const _Engine');
  replace('      const restored = await godotSdk.applyPreloadedPersistentPaths',
    '      this._step(90);\n      const restored = await godotSdk.applyPreloadedPersistentPaths');
  replace('      this._cleanupLoadingSurface();\n      // Restoring above',
    '      this._step(100);\n      this._cleanupLoadingSurface();\n      // Restoring above');
  return source;
}

if (require.main === module) {
  const file = process.argv[2];
  fs.writeFileSync(file, patchLoader(fs.readFileSync(file, 'utf8')));
}
module.exports = { drawSplash, patchLoader };
