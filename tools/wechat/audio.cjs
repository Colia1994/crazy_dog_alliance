// Godot's single-threaded mixer writes PCM on the main thread. The WeChat
// adapter has no real AudioWorklet. Use standard queued Web Audio only in
// DevTools, leaving the tested device driver untouched. No microphone input.
const fs = require('node:fs');

function previewMixer(ctx, frames, inputs, channels) {
  const bufferSize = frames || 4096;
  const queue = new Set();
  let next = 0;
  let driver;
  function clear() {
    for (const source of queue) {
      source.onended = null;
      source.stop();
      source.disconnect();
    }
    queue.clear();
  }
  function enqueue(dest) {
    const outputBuffer = ctx.createBuffer(channels, bufferSize, ctx.sampleRate);
    mixer.onaudioprocess({outputBuffer});
    const source = ctx.createBufferSource();
    source.buffer = outputBuffer;
    source.connect(dest);
    source.onended = () => {
      if (!queue.delete(source)) return;
      source.disconnect();
      enqueue(dest);
    };
    next = Math.max(next, ctx.currentTime);
    source.start(next);
    queue.add(source);
    next += bufferSize / ctx.sampleRate;
  }
  const mixer = {
    bufferSize,
    connect(dest) {
      // Avoid re-entering Godot during audio driver initialization.
      driver = setTimeout(() => {
        try {
          for (let i = 0; i < 3; i++) enqueue(dest);
        } catch (error) {
          clear();
          console.warn('[Audio] DevTools PCM scheduling failed, using native mixer', error);
          driver = ctx.createScriptProcessor(bufferSize, inputs, channels);
          driver.onaudioprocess = mixer.onaudioprocess;
          driver.connect(dest);
        }
      }, 0);
    },
    disconnect() {
      if (driver && typeof driver.disconnect === 'function') {
        driver.onaudioprocess = null;
        driver.disconnect();
      } else {
        clearTimeout(driver);
      }
      clear();
    }
  };
  return mixer;
}

function patch(source) {
  const marker = '  createScriptProcessor(a,b,c){';
  if (source.includes('function previewMixer(')) return source;
  if (source.split(marker).length !== 2) throw Error('Unexpected Godot adapter revision');
  return source.replace(marker, marker + `
    if (PlatformRuntime.platform === "wechat" && _sysInfo.platform === "devtools"
        && this._native && typeof this._native.createBuffer === "function"
        && typeof this._native.createBufferSource === "function") {
      return previewMixer(this._native, a, b, c);
    }`) + '\n' + previewMixer.toString() + '\n';
}
if (require.main === module) {
  const file = process.argv[2];
  fs.writeFileSync(file, patch(fs.readFileSync(file, 'utf8')));
}
module.exports = {previewMixer, patch};
