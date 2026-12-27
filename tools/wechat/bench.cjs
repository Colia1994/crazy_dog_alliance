'use strict';
// Run one local, trusted WeChat export using its own Godot Web runtime.
const {readFileSync} = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const {parseArgs} = require('node:util');
const {brotliDecompressSync} = require('node:zlib');
const {createHash} = require('node:crypto');
const assert = require('node:assert/strict');

const root = path.resolve(__dirname, '../..');
// Fixed frame fixtures and seeded runs use different sets of loadouts.
const frameRoles = ['mixed', 'element', 'pellet', 'snow', 'gunner', 'gadget'];
const routes = {
  mixed: ['well_rounded', '', 'hybrid'],
  element: ['well_rounded', 'laser_gun', 'element'],
  juanjuan: ['hunter', '', 'element'],
  mage: ['mage', '', 'element'],
  snow: ['samoyed', '', 'element'],
  sling: ['well_rounded', 'fist', 'melee+ranged'],
  fireclaw: ['well_rounded', 'fist', 'melee+element'],
  tools: ['well_rounded', 'pistol', 'ranged+engineering'],
  gunner: ['well_rounded', 'laser_gun', 'ranged+element'],
  gadget: ['well_rounded', 'laser_gun', 'element+engineering'],
  reverse: ['well_rounded', 'wrench', 'hybrid'],
  gunStart: ['well_rounded', 'pistol', 'ranged+element'],
  samoyedMix: ['samoyed', 'snowball', 'ranged+element'],
  rangerMix: ['ranger', 'pistol', 'ranged+element'],
};

function options() {
  const {values: {pack, role, seed, trace, cadence, wave}} = parseArgs({options: {
    pack: {type: 'string', default: 'build/wechat'},
    role: {type: 'string'}, seed: {type: 'string'}, trace: {type: 'boolean'},
    cadence: {type: 'string'}, wave: {type: 'string'},
  }});
  if (!pack) throw Error('--pack expects a WeChat export directory');
  const dir = path.resolve(root, pack);
  if (seed !== undefined && !/^[1-9]\d{0,8}$/.test(seed)) throw Error('--seed expects a positive 1-9 digit integer');
  if (cadence !== undefined && !['30', '60', '120'].includes(cadence)) throw Error('expected --cadence 30|60|120');
  if (cadence && trace) throw Error('choose either --cadence or --trace');
  if (role === 'entry') {
    if (seed || wave || trace || cadence) throw Error('use --role entry without additional options');
    return {dir, entry:'entry_cost', user:[]};
  }
  if (wave !== undefined) {
    if (!['9', '19'].includes(wave) || !seed || !cadence || role !== undefined) {
      throw Error('use --wave 9|19 with --seed and --cadence, without --role');
    }
    return {dir, entry: 'wave_clock', user: [wave, 'stdout', seed], cadence};
  }
  if (seed === undefined) {
    if (!frameRoles.includes(role)) throw Error('expected --role ' + frameRoles.join('|'));
    const user = ['phone', 'high-damage', 'followup', role];
    if (trace || cadence) user.push(trace ? 'trace' : 'cadence');
    return {dir, entry: 'frame_cost', user, cadence};
  }
  if (trace || cadence) throw Error('omit --seed when using --role with --trace or --cadence');
  if (!Object.hasOwn(routes, role)) throw Error('expected --role ' + Object.keys(routes).join('|') + ' with --seed');
  const [character, weapon, build] = routes[role];
  return {dir, entry: 'round_cost', user: [character, seed, 'miss', '20', weapon, build, 'toys']};
}

function read(file) {
  const bytes = readFileSync(file);
  console.log('INPUT', file, createHash('sha256').update(bytes).digest('hex'));
  return bytes;
}

// Release Web builds have no --script. Adapt the tests' SceneTree entry in
// memory. Forward signals to the real tree without a second processing loop.
const tree = `extends Node
var _case_args := PackedStringArray(JSON.parse_string(FileAccess.get_file_as_string("/tests/options.json")))
var root: Window:
    get: return get_tree().root
var current_scene: Node:
    get: return get_tree().current_scene
var paused: bool:
    get: return get_tree().paused
    set(value): get_tree().paused = value
var process_frame: Signal:
    get: return get_tree().process_frame
var physics_frame: Signal:
    get: return get_tree().physics_frame
var scene_changed: Signal:
    get: return get_tree().scene_changed

func _ready():
    print("WASM TEST ", OS.get_name(), " ", DisplayServer.get_name(), " ", JSON.stringify(_case_args))
    call("_initialize")

func get_nodes_in_group(group):
    return get_tree().get_nodes_in_group(group)

func get_node_count_in_group(group) -> int:
    return get_tree().get_node_count_in_group(group)

func change_scene_to_file(scene):
    return get_tree().change_scene_to_file(scene)

func _report_path(history):
    # Match the JSON spacing used by tests/compare_wave_clock.py.
    var text := JSON.stringify(history).replace(",", ", ")
    print("WASM PATH ", hash(history), " ", text.sha256_text())

func quit(code = 0):
    print("WASM QUIT ", code)
    get_tree().quit(code)
`;

function harness(entry, user) {
  // Keep test-specific arguments outside the Web engine's native startup flags.
  // verify() checks the arguments read by Godot against the original CLI values.
  const files = {
    'engine/override.cfg': `[application]\nrun/main_scene="/tests/blank.tscn"\n[autoload]\nLocalTest="*/tests/${entry}.gd"\n`,
    '/tests/blank.tscn': '[gd_scene format=3]\n[node name="Harness" type="Node"]\n',
    '/tests/tree.gd': tree,
    '/tests/options.json': JSON.stringify(user),
  };
  const dependencies = entry === 'round_cost' ? ['playthrough', 'reaction_input', 'build_runs', 'rooftop_runs'] : [];
  for (const id of [...dependencies, entry]) {
    const source = read(path.join(root, 'tests', id + '.gd')).toString();
    files['/tests/' + id + '.gd'] = source
      .replaceAll('res://tests/', '/tests/')
      .replaceAll('OS.get_cmdline_user_args()', '_case_args')
      .replace(/^extends SceneTree$/m, 'extends "/tests/tree.gd"');
  }
  if (entry === 'frame_cost') {
    const end = 'var drops := get_node_count_in_group("drops")';
    assert(files['/tests/frame_cost.gd'].includes(end), 'frame_cost changed, check the end of the measured loop');
    files['/tests/frame_cost.gd'] = files['/tests/frame_cost.gd'].replace(end,
      'print("WASM STEPS ", Engine.get_physics_frames() - start_physics, " ", Engine.get_process_frames() - start_render)\n\t' +
      'if cadence: _report_path(history)\n\t' + end);
  } else if (entry === 'wave_clock') {
    // The CLI has no access to MEMFS after Godot exits. Keep the exact JSON payload.
    const write = /var file := FileAccess\.open\(args\[1\], FileAccess\.WRITE\)\s+file\.store_string\((.+)\)\s+file\.close\(\)/;
    const source = files['/tests/wave_clock.gd'];
    assert(write.test(source), 'wave_clock changed, check its trace output');
    files['/tests/wave_clock.gd'] = source.replace(write, '_report_path(history)\n\tprint("WAVE_CLOCK ", $1)');
  }
  return files;
}

// In-memory canvas metadata only. Each animation request yields to Node.
function environment(wasm) {
  const noop = () => {};
  class HTMLCanvasElement {
    constructor() {
      Object.assign(this, {id:'canvas', width:2077, height:960, style:{}, tabIndex:0});
    }
    addEventListener() {}
    removeEventListener() {}
    getContext(id) { throw Error('unexpected canvas context request ' + id); }
    getBoundingClientRect() {
      const {width, height} = this;
      return {x:0, y:0, top:0, left:0, right:width, bottom:height, width, height};
    }
    focus() {}
  }
  const canvas = new HTMLCanvasElement();
  const document = {
    title:'', body:{}, head:{}, activeElement:canvas, addEventListener:noop, removeEventListener:noop,
    getElementById:id => id === 'canvas' ? canvas : null,
    querySelector:s => s === '#canvas' ? canvas : null,
    getElementsByTagName:t => t === 'canvas' ? [canvas] : [],
  };
  const navigator = {
    language:'zh-CN', languages:['zh-CN'], platform:'Node', userAgent:'Offline Node',
    hardwareConcurrency:1, getGamepads:() => [],
  };
  return vm.createContext({
    console, performance, document, navigator, HTMLCanvasElement, canvas, ArrayBuffer, Uint8Array, DataView,
    godotMiniGameBridgeV1: Object.freeze({
      getWindowInfo: () => JSON.stringify({windowWidth:844,windowHeight:390,safeArea:{left:44,right:800}}),
      getMenuButtonRect: () => JSON.stringify({left:744,top:8,width:90,height:32}),
    }),
    Response, ReadableStream, TextEncoder, TextDecoder, crypto, Blob, URL, WebAssembly,
    setTimeout, clearTimeout, setInterval, clearInterval, queueMicrotask,
    addEventListener:noop, removeEventListener:noop,
    innerWidth:canvas.width, innerHeight:canvas.height, devicePixelRatio:1, screen:{width:canvas.width,height:canvas.height},
    requestAnimationFrame:callback => setImmediate(() => callback(performance.now())), cancelAnimationFrame:clearImmediate,
    fetch:async file => {
      if (file !== 'engine/godot.wasm') throw Error('unexpected offline asset request ' + file);
      return new Response(wasm,{headers:{'Content-Type':'application/wasm'}});
    }
  });
}

function checkPath(history, renders, expected, cadence, signature) {
  assert(Array.isArray(history) && history.length === expected);
  assert(history.every(x => Number.isInteger(x) && x >= 0 && x <= 0xffffffff));
  assert(Number.isInteger(renders) && Math.abs(renders - expected * cadence / 60) <= 1);
  assert.match(signature, /^\d+ [a-f0-9]{64}$/);
  const [hash, engineDigest] = signature.split(' ');
  assert(Number(hash) <= 0xffffffff);
  const digest = createHash('sha256').update('[' + history.join(', ') + ']').digest('hex');
  assert.equal(digest, engineDigest, 'history does not match the engine digest');
  console.log('CADENCE', cadence, 'physics', expected, 'render', renders, 'path', digest);
  return hash;
}

function verify(lines, entry, user, cadence) {
  function one(prefix) {
    const rows = lines.filter(line => line.startsWith(prefix));
    assert.equal(rows.length, 1, 'expected exactly one ' + prefix + 'record');
    return rows[0].slice(prefix.length);
  }
  assert.deepEqual(JSON.parse(one('WASM TEST Web headless ')), user);
  assert.equal(one('WASM QUIT '), '0');
  if (entry === 'entry_cost') {
    const data = JSON.parse(one('ENTRY_COST '));
    assert.equal(data.dogs,16);
    assert.ok(data.menu > 0 && data.roster > 0 && data.max_step > 0 && data.ready);
    return;
  }
  if (entry === 'wave_clock') {
    const {result, renders, history} = JSON.parse(one('WAVE_CLOCK '));
    assert.equal(result.wave, Number(user[0]));
    assert.equal(result.steps, result.wave === 9 ? 3000 : 3600);
    assert(result.spawned >= result.kills && result.kills > 0 && result.shots > 0 && result.materials > 0);
    checkPath(history, renders, result.steps, cadence, one('WASM PATH '));
    return;
  }
  if (entry === 'frame_cost') {
    if (cadence) {
      const {physics, render, history} = JSON.parse(one('STEPS '));
      assert.equal(physics, 720);
      assert.equal(one('WASM STEPS '), physics + ' ' + render);
      const trace = /^frames=720 hash=(\d+) shots=(\d+) kills=(\d+) drops=(\d+) hp=(\d+)$/.exec(one('TRACE '));
      assert(trace && Number(trace[2]) >= 150 && Number(trace[3]) >= 30 && Number(trace[4]) >= 100);
      assert.equal(trace[1], checkPath(history, render, physics, cadence, one('WASM PATH ')));
      return;
    }
    assert.equal(one('WASM STEPS '), '720 720');
    if (user.includes('trace')) {
      assert.match(one('TRACE '), /^frames=720 hash=\d+ shots=\d+ kills=\d+ drops=\d+ hp=\d+$/);
    } else {
      assert.match(one('ARENA headless '), /^frames=600 median_us=\d+ p95_us=\d+ p99_us=\d+ calls=\d+ primitives=\d+ shots=\d+ kills=\d+ drops=\d+ hp=\d+$/);
    }
    return;
  }
  const [character, seed, policy, waves, weapon, build] = user;
  const run = JSON.parse(one('RUN '));
  assert.equal(run.settled, true);
  assert.equal(typeof run.victory, 'boolean');
  assert.equal(run.seed, Number(seed));
  assert.equal(run.policy, policy);
  assert.equal(run.character, character);
  if (weapon) assert.equal(run.starter, weapon);
  assert.equal(JSON.parse(one('BUILD ')).build, build);
  // A defeat before the boss is a valid result. Never credit absent waves.
  assert(Number.isInteger(run.wave) && run.wave >= 1 && run.wave <= Number(waves));
  if (run.victory) assert.equal(run.wave, Number(waves));
  const stats = JSON.parse(one('ROUND_COST '));
  for (const row of stats) {
    assert(Number.isInteger(row.n) && row.n > 0 && row.wave > 0 && row.wave <= run.wave);
    assert(row.median_us > 0 && row.median_us <= row.p95_us && row.p95_us <= row.p99_us && row.p99_us <= row.max_us);
  }
  const active = stats.filter(row => row.phase === 'WAVE_ACTIVE').map(row => row.wave);
  assert.deepEqual(active, Array.from({length:run.wave}, (_, i) => i + 1));
  const chest = JSON.parse(one('ROUND_CHEST '));
  assert(chest && typeof chest === 'object' && !Array.isArray(chest));
  if (Object.keys(chest).length) {
    const end = stats.find(row => row.phase === 'WAVE_END' && row.wave === chest.wave);
    assert(Number.isInteger(chest.wave) && end, 'missing WAVE_END for first chest');
    assert(Number.isInteger(chest.index) && chest.index >= 0 && chest.index < end.n);
    assert(Number.isInteger(chest.reveal_us) && chest.reveal_us > 0 && chest.reveal_us <= end.max_us);
  }
}

async function main() {
  const {dir, entry, user, cadence} = options();
  console.log('NODE', process.version, 'RUNTIME', dir);
  const js = read(path.join(dir, 'js/libs/godot.js')).toString();
  const zip = read(path.join(dir, 'engine/godot.zip'));
  const wasm = brotliDecompressSync(read(path.join(dir, 'engine/godot.wasm.br')));
  const context = environment(wasm);
  vm.runInContext('globalThis.GameGlobal = globalThis.window = globalThis.self = globalThis;', context);
  vm.runInContext(js, context, {filename:'godot.js'});
  const engine = new context.Engine();
  const round = entry === 'round_cost';
  const limit = {entry_cost:'900', round_cost:'105000', wave_clock:'9000', frame_cost:cadence ? '1800' : '900'}[entry];
  // Use the same explicit offline drivers for all roles and render rates.
  const args = ['--main-pack', 'engine/godot.zip', '--display-driver', 'headless', '--audio-driver', 'Dummy', '--disable-vsync',
    '--fixed-fps', cadence || '60', '--quit-after', limit];
  const output = [];
  const diagnostics = [];
  const timer = setTimeout(() => fail(Error('engine timeout')), round ? 525000 : 90000);
  function log(print, parts) {
    print(...parts);
    for (const line of parts.join(' ').split('\n').map(line => line.trim())) {
      if (!line) continue;
      if (print === console.error || /ERROR|WARNING|Aborted|unreachable/.test(line)) diagnostics.push(line);
      output.push(line);
    }
  }
  engine.config.update({
    canvas:context.canvas, args, executable:'engine/godot', mainPack:'engine/godot.zip',
    persistentPaths:[], focusCanvas:false, canvasResizePolicy:0,
    onPrint:(...v) => log(console.log, v), onPrintError:(...v) => log(console.error, v),
    onExit:code => {
      clearTimeout(timer);
      console.log('EXIT', code);
      assert.equal(code, 0);
      verify(output, entry, user, cadence);
      if (diagnostics.length) {
        const known = 'ERROR: Pages in use exist at exit in PagedAllocator: N16WorkerThreadPool5GroupE';
        assert.deepEqual(diagnostics, [known, 'at: ~PagedAllocator (./core/templates/paged_allocator.h:169)']);
        assert(output.indexOf(known) > output.indexOf('WASM QUIT 0'));
        console.warn('WARNING known Godot Web shutdown diagnostic shown above');
      }
      process.exitCode = 0;
    },
  });
  const files = harness(entry, user);
  await Promise.all([
    engine.init('engine/godot'), engine.preloadFile(zip, 'engine/godot.zip'),
    ...Object.entries(files).map(([name, text]) => engine.preloadFile(new TextEncoder().encode(text), name)),
  ]);
  await engine.start();
}

function fail(error) {
  console.error('FAIL', error?.message || String(error));
  process.exit(1);
}
process.exitCode = 1;
process.on('uncaughtException', fail);
process.on('unhandledRejection', fail);
main().catch(fail);
