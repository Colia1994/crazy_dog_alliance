const assert = require('node:assert/strict');
const {patch} = require('./audio.cjs');
const test = require('node:test');
const source = patch('class Audio {\n  createScriptProcessor(a,b,c){return "native";}\n}');
function create(platform, ctx) {
  const Audio = Function('PlatformRuntime','_sysInfo', source + '\nreturn Audio;')({platform:'wechat'}, {platform});
  const audio = new Audio();
  audio._native = ctx;
  return audio.createScriptProcessor(2048,2,2);
}
test('only adapt DevTools with Web Audio', () => {
  assert.equal(patch(source),source);
  assert.throws(()=>patch('unknown adapter'));
  assert.equal(create('android', {createBuffer(){},createBufferSource(){}}),'native');
  assert.equal(create('devtools', {}),'native');
});
test('stream bounded PCM, recover timing after pause, disconnect', async () => {
  const nodes = [];
  const ctx = {
    currentTime: 0, sampleRate: 48000,
    createBuffer(channels, size) {return {channels, size};},
    createBufferSource() {
      return {connect(){},disconnect(){},stop(){this.stopped=true;},
        start(at){this.at=at; nodes.push(this);}};
    }
  };
  const mixer = create('devtools',ctx);
  mixer.onaudioprocess = ({outputBuffer}) => {outputBuffer.sample = 0.5;};
  mixer.connect({});
  await new Promise(resolve=>setTimeout(resolve,5));
  assert.equal(nodes.length,3);
  assert.deepEqual(nodes[0].buffer,{channels:2,size:2048,sample:0.5});
  assert.equal(nodes[1].at,2048/48000);
  ctx.currentTime = 10;
  nodes[0].onended();
  assert.equal(nodes[3].at,10);
  mixer.disconnect();
  assert.ok(nodes.slice(1).every(n=>n.stopped && !n.onended));
});
