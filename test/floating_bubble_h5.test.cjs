const test = require('node:test');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const fs = require('node:fs');
const path = require('node:path');
const read = name => fs.readFileSync(path.join(__dirname, '..', name), 'utf8');
const bridgeScript = (locationGuard, token = 'test-token') => read('lib/modules/floating_bubble/webview.dart')
  .split("String _bridgeScript(String locationGuard) => '''")[1]
  .split("''';\n")[0]
  .replace(/\$locationGuard/g, locationGuard)
  .replaceAll('${jsonEncode(token)}', JSON.stringify(token));
const bubbleCalls = calls => calls.filter(call => call[0] === 'bubble');

test('document-start queue, H5 presentation and single tap', async () => {
  const events = {}, calls = [], classes = new Set();
  const bubble = {style:{}, classList:{add:x=>classes.add(x),remove:x=>classes.delete(x)}};
  const badge = {};
  const url = 'https://demo.example.com/bubble.html';
  const scope = {
    URL, Event, location:{href:url}, setTimeout, clearTimeout,
    document:{getElementById:id=>id==='bubble'?bubble:badge,
      addEventListener:(name,fn)=>events[name]=fn},
    addEventListener:(name,fn)=>events[name]=fn, dispatchEvent:()=>{},
    flutter_inappwebview:{callHandler:async (...args)=>{calls.push(args);return true;}}
  };
  scope.window=scope.self=scope.top=scope;
  const script = bridgeScript(`location.href!==${JSON.stringify(url)}`);
  const frame = {...scope,window:{},self:{}};
  vm.runInNewContext(script,frame);
  assert.equal(frame.window.iosapp,undefined);
  vm.createContext(scope);
  vm.runInContext(script,scope);
  vm.runInContext(read('web/bubble/bubble.js'),scope);
  assert.equal(bubbleCalls(calls).length,0);
  events.DOMContentLoaded();
  events.flutterInAppWebViewPlatformReady();
  await new Promise(resolve=>setImmediate(resolve));
  assert.deepEqual(bubbleCalls(calls).map(c=>c[2]),['ready','ready','show','notify']);
  scope.onFlutterMessage('notify',{count:4,remainingMs:8000});
  assert.equal(badge.textContent,'4');
  assert.ok(classes.has('jump'));
  scope.onFlutterMessage('collapse',{opacity:.4,ms:300});
  assert.equal(bubble.style.opacity,'0.4');
  assert.equal(classes.size,0);
  assert.equal(badge.hidden,false);
  scope.onFlutterMessage('restore',{opacity:1,ms:200});
  assert.equal(bubble.style.opacity,'1');
  await scope.onBubbleTap();
  assert.deepEqual(bubbleCalls(calls)[4],['bubble','test-token','openactivity','{"url":"https://demo.example.com/activity.html"}']);
});

test('content bridge on navigated HTTP(S) top document', async () => {
  const events = {}, calls = [];
  const other = 'https://other.example.com/checkout';
  const scope = {
    URL, Event, location:{href:other, protocol:'https:'},
    document:{addEventListener:(name,fn)=>events[name]=fn},
    addEventListener:(name,fn)=>events[name]=fn, dispatchEvent:()=>{},
    flutter_inappwebview:{callHandler:async (...args)=>{calls.push(args);return true;}}
  };
  scope.window=scope.self=scope.top=scope;
  const script = bridgeScript(
    "location.protocol!=='https:'&&location.protocol!=='http:'",
    'content-token');
  vm.createContext(scope);
  vm.runInContext(script, scope);
  assert.equal(typeof scope.window.iosapp?.postMessage, 'function');
  events.DOMContentLoaded();
  await new Promise(resolve=>setImmediate(resolve));
  assert.deepEqual(bubbleCalls(calls)[0], ['bubble', 'content-token', 'ready', '{}']);
});

test('non-empty action coerces bad params to {}', async () => {
  const calls = [], events = {};
  const url = 'https://demo.example.com/bubble.html';
  const scope = {
    Event, location:{href:url},
    document:{addEventListener:(name,fn)=>events[name]=fn},
    addEventListener:(name,fn)=>events[name]=fn, dispatchEvent:()=>{},
    flutter_inappwebview:{callHandler:async (...args)=>{calls.push(args);return true;}}
  };
  scope.window=scope.self=scope.top=scope;
  vm.createContext(scope);
  vm.runInContext(bridgeScript(`location.href!==${JSON.stringify(url)}`), scope);
  const post = scope.window.iosapp.postMessage;
  assert.equal(await post(1, '{}'), false);
  assert.equal(await post('', '{}'), false);
  assert.equal(await post('   ', '{}'), false);
  const queued = [
    post('show', {count:1}),
    post('show', 'x'.repeat(4097)),
    post('notify', '{'),
    post('hide', '[]'),
    post('clearbadge', 'null'),
    post('setbadge', '{"count":2}')
  ];
  assert.equal(bubbleCalls(calls).length, 0);
  events.DOMContentLoaded();
  await Promise.all(queued);
  assert.deepEqual(bubbleCalls(calls).map(call => [call[2], call[3]]), [
    ['show', '{}'],
    ['show', '{}'],
    ['notify', '{}'],
    ['hide', '{}'],
    ['clearbadge', '{}'],
    ['setbadge', '{"count":2}'],
    ['ready', '{}']
  ]);
  const traces = calls.filter(call => call[0] === 'bubbleTrace').map(call => call[2]);
  assert.equal(traces.filter(line => line.startsWith('drop invalid')).length, 3);
  assert.equal(traces.filter(line => line.startsWith('coerce params')).length, 5);
});

test('bridge drops calls once the queue is full', async () => {
  const calls = [];
  const url = 'https://demo.example.com/bubble.html';
  const scope = {
    Event, location:{href:url},
    document:{addEventListener:()=>{}},
    addEventListener:()=>{}, dispatchEvent:()=>{},
    flutter_inappwebview:{callHandler:async (...args)=>{calls.push(args);return true;}}
  };
  scope.window=scope.self=scope.top=scope;
  vm.createContext(scope);
  vm.runInContext(bridgeScript(`location.href!==${JSON.stringify(url)}`), scope);
  for (let i = 0; i < 32; i++) scope.window.iosapp.postMessage('notify', '{}');
  assert.equal(await scope.window.iosapp.postMessage('hide', '{}'), false);
  const traces = calls.filter(call => call[0] === 'bubbleTrace').map(call => call[2]);
  assert.equal(traces.filter(line => line.startsWith('drop queue full')).length, 1);
  assert.equal(bubbleCalls(calls).length, 0);
});

test('content bridge skipped on non-http(S) protocol', () => {
  const logs = [];
  const scope = {
    Event, location:{href:'file:///x', protocol:'file:'},
    console:{log:line => logs.push(line)},
    document:{addEventListener:()=>{}},
    addEventListener:()=>{}, dispatchEvent:()=>{},
    flutter_inappwebview:{callHandler:()=>{}}
  };
  scope.window=scope.self=scope.top=scope;
  const script = bridgeScript(
    "location.protocol!=='https:'&&location.protocol!=='http:'");
  vm.createContext(scope);
  vm.runInContext(script, scope);
  assert.equal(scope.window.iosapp, undefined);
  assert.match(logs[0], /drop script guard/);
});
