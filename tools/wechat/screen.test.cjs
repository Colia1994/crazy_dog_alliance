const assert = require('node:assert/strict');
const fs = require('node:fs');
const source = fs.readFileSync(process.argv[2], 'utf8');
const metrics = source.slice(source.indexOf('const _reportedDpr'), source.indexOf('_mainCanvas.width = _backingSize'));
const screen = Function('_winInfo', '_global', metrics + '\nreturn [_backingSize(_viewportWidth), _backingSize(_viewportHeight), _viewportWidth, _viewportHeight];');
for (const [width,height,scale,w,h] of [[844,390,3,1558,720],[800,360,2,1600,720],[1280,720,1,1280,720],[390,844,3,720,1558]]) {
  const result = screen({windowWidth:width,windowHeight:height,pixelRatio:scale},{});
  assert.deepEqual(result,[w,h,width,height]);
  console.log(width,height,scale,result);
}
