const fs = require('node:fs');
const path = process.argv[2];
let source = fs.readFileSync(path, 'utf8');
function replaceOnce(marker, replacement) {
  if (source.split(marker).length !== 2) throw Error('Unexpected WebGL adapter near ' + marker);
  source = source.replace(marker, replacement);
}

// Respect the host DPR and any lower GameGlobal.__godotMaxDpr. Keep the
// logical viewport and touch coordinates intact, scaling only the framebuffer.
replaceOnce('const _dpr = Number.isFinite(_configuredMaxDpr)', 'const _baseDpr = Number.isFinite(_configuredMaxDpr)');
const backing = 'function _backingSize(value) {';
replaceOnce(backing, `function _renderDpr() {
  // Unknown benchmark levels (including -1 and 0) use the normal budget.
  const level = Number(_winInfo.benchmarkLevel);
  const shortSide = level > 0 && level <= 10 ? 720 : 960;
  const target = Math.max(1, shortSide / Math.min(_viewportWidth, _viewportHeight));
  const pixelCap = Math.sqrt((2160 * 960) / (_viewportWidth * _viewportHeight));
  return Math.min(_baseDpr, target, pixelCap);
}
let _dpr = _renderDpr();

` + backing);
// Reassigning an unchanged canvas dimension also clears its WebGL buffer.
// Keep dispatching resize for safe-area updates; only resize changed axes.
replaceOnce(`  _mainCanvas.width = _backingSize(_viewportWidth);
  _mainCanvas.height = _backingSize(_viewportHeight);`, `  _dpr = _renderDpr();
  _window.devicePixelRatio = _dpr;
  const bufferWidth = _backingSize(_viewportWidth);
  const bufferHeight = _backingSize(_viewportHeight);
  if (_mainCanvas.width !== bufferWidth) _mainCanvas.width = bufferWidth;
  if (_mainCanvas.height !== bufferHeight) _mainCanvas.height = bufferHeight;`);

// The WeChat simulator can force preserveDrawingBuffer even when requested
// false. Register the already negotiated value with Emscripten on reuse.
const marker = '      for (const [key, requested] of Object.entries(attrs)) {';
replaceOnce(marker, `      if (actual?.preserveDrawingBuffer === true &&
          attrs.preserveDrawingBuffer === false && cached.attrs.preserveDrawingBuffer === false) {
        attrs.preserveDrawingBuffer = true;
      }
` + marker);
fs.writeFileSync(path, source);
