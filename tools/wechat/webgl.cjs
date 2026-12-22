// The WeChat simulator can force preserveDrawingBuffer even when requested
// false. Register the already negotiated value with Emscripten on reuse.
const fs = require('node:fs');
const path = process.argv[2];
const original = fs.readFileSync(path, 'utf8');
const dpr = 'const _configuredMaxDpr = Number(_global.__godotMaxDpr);';
if (original.split(dpr).length !== 2) throw Error('Unexpected adapter DPR policy');
// Keep touch coordinates logical. Render approximately one pixel per design
// pixel on phones, without supersampling a 720p arena at native 3x density.
const source = original.replace(dpr, `
const shortSide = Math.min(_winInfo.windowWidth || _winInfo.screenWidth || 360,
                           _winInfo.windowHeight || _winInfo.screenHeight || 360);
const _configuredMaxDpr = Number(_global.__godotMaxDpr) || Math.max(1, 720 / shortSide);
`);
const marker = '      for (const [key, requested] of Object.entries(attrs)) {';
if (source.split(marker).length !== 2) throw Error('Unexpected WebGL adapter');
fs.writeFileSync(path, source.replace(marker, `      if (actual?.preserveDrawingBuffer === true &&
          attrs.preserveDrawingBuffer === false && cached.attrs.preserveDrawingBuffer === false) {
        attrs.preserveDrawingBuffer = true;
      }
` + marker));
