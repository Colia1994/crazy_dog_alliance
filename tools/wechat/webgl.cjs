// The WeChat simulator can force preserveDrawingBuffer even when requested
// false. Register the already negotiated value with Emscripten on reuse.
const fs = require('node:fs');
const path = process.argv[2];
const source = fs.readFileSync(path, 'utf8');
const marker = '      for (const [key, requested] of Object.entries(attrs)) {';
if (source.split(marker).length !== 2) throw Error('Unexpected WebGL adapter');
fs.writeFileSync(path, source.replace(marker, `      if (actual?.preserveDrawingBuffer === true &&
          attrs.preserveDrawingBuffer === false && cached.attrs.preserveDrawingBuffer === false) {
        attrs.preserveDrawingBuffer = true;
      }
` + marker));
