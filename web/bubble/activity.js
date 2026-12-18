'use strict';

/** Paper_Wings-aligned actions (lowercase) via Flutter iosapp bridge. */
const send = (action, params = {}) =>
  window.iosapp?.postMessage(String(action).toLowerCase(), JSON.stringify(params));
const sendToUnity = send;

let isMaximized = false;
window.onFlutterMessage = action => { document.body.dataset.state = action; };
send('ready');
document.querySelector('#resize').onclick = () => send('setSize', {width:340,height:420});
document.querySelector('#maximize').onclick = () => {
  isMaximized = !isMaximized;
  send(isMaximized ? 'maximize' : 'minimize');
};
document.querySelector('#close').onclick = () => send('close');
document.querySelector('#notify').onclick = async () => {
  await send('notify',{messageId:String(Date.now()),count:1});
  await send('close');
};