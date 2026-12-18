'use strict';
const ball = document.getElementById('bubble');
const badge = document.getElementById('badge');
const send = (action, data = {}) => window.iosapp?.postMessage(action, JSON.stringify(data));
const activity = new URL('activity.html', location.href);
let stop;
function stopJump() {
  clearTimeout(stop);
  ball.classList.remove('jump');
}
window.onFlutterMessage = (action, p = {}) => {
  if (Number.isInteger(p.count)) {
    badge.hidden = p.count === 0;
    badge.textContent = p.count > 99 ? '99+' : String(p.count);
  }
  if (p.bubbleSize) ball.style.width = p.bubbleSize + 'px';
  if (action === 'restore' || action === 'collapse') {
    ball.style.transitionDuration = (p.animated === false ? 0 : p.ms) + 'ms';
    ball.style.opacity = String(p.opacity);
  }
  if (['pause','hide','collapse','show','opened','dragStart','snap'].includes(action)) stopJump();
  if (action === 'notify') {
    clearTimeout(stop);
    ball.classList.add('jump');
    stop = setTimeout(stopJump, p.remainingMs);
  }
};
window.onBubbleTap = () => send('openactivity', {url: activity.href});
async function initialize() {
  await send('ready');
  await send('show');
  await send('notify', {messageId:'demo-1', count:3});
}
initialize();
