const vscode = acquireVsCodeApi();
const app = document.getElementById('app');
const logEl = document.getElementById('log');
const MAX_LOG_CHARS = 60000;
let state = null;

const KIND_LABELS = {
  xcode: 'Xcode',
  flutter: 'Flutter',
  expo: 'Expo',
  'react-native': 'React Native',
};

function esc(s) {
  return String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
}

function setupCard(env) {
  let title;
  let steps;
  if (!env.xcodeAppFound) {
    title = 'Xcode setup needed';
    steps = `<p>Building for iPhone needs the full Xcode app (free from the Mac App Store).</p>
       <button class="primary" data-action="getXcode">Get Xcode</button>
       <p class="hint">After it installs, click Refresh.</p>`;
  } else if (!env.xcodeReady || !env.firstLaunchDone) {
    title = 'Finish Xcode setup';
    steps = `<p>Xcode is installed but hasn't finished its one-time setup (license and system components).</p>
       <button class="primary" data-action="finishXcodeSetup">Finish setup</button>
       <p class="hint">Opens a terminal and asks for your Mac password. Click Refresh when it's done.</p>`;
  } else if (!env.iosRuntimeFound) {
    title = 'Download the iOS Simulator';
    steps = `<p>Xcode is ready, but the iOS Simulator isn't downloaded yet, so there are no iPhones to simulate.</p>
       <button class="primary" data-action="downloadIOS">Download iOS Simulator</button>
       <p class="hint">Several GB; runs in a terminal. Click Refresh when it finishes.</p>`;
  } else {
    return '';
  }
  return `<div class="card warn"><div class="card-title">${title}</div>${steps}</div>`;
}

function projectSection(project, selection) {
  if (!project) {
    return `<section><div class="section-head"><span>App</span></div>
      <p class="empty">No app found in this workspace. Open a folder containing an Xcode, React Native, Expo or Flutter project.</p></section>`;
  }
  let controls = '';
  if (project.kind === 'xcode') {
    const schemes = project.schemes.length
      ? project.schemes.map((s) => `<option ${s === selection.scheme ? 'selected' : ''}>${esc(s)}</option>`).join('')
      : '<option disabled selected>No shared schemes</option>';
    controls = `
      <label>Scheme<select data-select="scheme">${schemes}</select></label>
      <label>Configuration<select data-select="configuration">
        ${['Debug', 'Release'].map((c) => `<option ${c === selection.configuration ? 'selected' : ''}>${c}</option>`).join('')}
      </select></label>`;
  }
  return `<section><div class="section-head"><span>App</span></div>
    <div class="project"><span class="project-name">${esc(project.label)}</span><span class="badge">${KIND_LABELS[project.kind]}</span></div>
    ${controls}</section>`;
}

function deviceRow(d, selectedId) {
  const live = d.state === 'Connected' || d.state === 'Booted';
  return `<button class="device ${d.id === selectedId ? 'selected' : ''}" data-device="${esc(d.id)}" aria-pressed="${d.id === selectedId}">
    <span class="dot ${live ? 'live' : ''}" title="${esc(d.state)}"></span>
    <span class="device-name">${esc(d.name)}</span>
    <span class="device-meta">${esc(d.os)}</span>
  </button>`;
}

function devicesSection(devices, selectedId, loading) {
  const phones = devices.filter((d) => d.kind === 'device');
  const sims = devices.filter((d) => d.kind === 'simulator');
  const group = (title, list, empty) => `<div class="group-title">${title}</div>
    ${list.length ? list.map((d) => deviceRow(d, selectedId)).join('') : `<p class="empty">${empty}</p>`}`;
  return `<section>
    <div class="section-head"><span>Device</span>
      <button class="link" data-action="refresh" ${loading ? 'disabled' : ''}>${loading ? 'Scanning…' : 'Refresh'}</button></div>
    ${group('iPhones', phones, 'Plug in your iPhone with a cable, tap “Trust”, and turn on Developer Mode in Settings → Privacy &amp; Security.')}
    ${group('Simulators', sims, 'No simulators yet. They come with Xcode.')}
  </section>`;
}

function actionsSection(s) {
  const device = s.devices.find((d) => d.id === s.selection.deviceId);
  const canRun = !s.loading && !s.running && s.project && device
    && (s.project.kind !== 'xcode' || (s.env.xcodeReady && s.selection.scheme));
  const status = s.running
    ? `<div class="status running"><span class="spinner"></span>${esc(s.running.step)}…</div>`
    : s.lastResult
      ? `<div class="status ${s.lastResult.ok ? 'ok' : 'fail'}">${s.lastResult.ok ? '✓' : '✗'} ${esc(s.lastResult.message)}</div>`
      : '';
  return `<section class="actions">
    <button class="primary big" data-action="run" ${canRun ? '' : 'disabled'}>▶ Run on ${esc(device ? device.name : 'iPhone')}</button>
    <div class="row">
      ${s.project?.kind === 'xcode' ? `<button data-action="build" ${canRun ? '' : 'disabled'}>Build only</button>` : ''}
      ${s.running ? '<button class="danger" data-action="stop">Stop</button>' : ''}
      <button data-action="openSimulator" ${s.env?.xcodeReady ? '' : 'disabled'}>Open Simulator</button>
    </div>
    ${status}
    ${device?.kind === 'device' && s.project?.kind === 'xcode'
      ? '<p class="hint">Real iPhones need code signing. <button class="link" data-action="openSettings">Set your Team ID</button></p>'
      : ''}
  </section>`;
}

function render() {
  if (!state || !state.env) {
    app.innerHTML = '<p class="empty"><span class="spinner"></span> Checking your Mac…</p>';
    return;
  }
  app.innerHTML = setupCard(state.env)
    + projectSection(state.project, state.selection)
    + devicesSection(state.devices, state.selection.deviceId, state.loading)
    + actionsSection(state)
    + (state.env.xcodeVersion ? `<p class="footer">${esc(state.env.xcodeVersion)}</p>` : '');
}

document.body.addEventListener('click', (e) => {
  const actionEl = e.target.closest('[data-action]');
  if (actionEl && !actionEl.disabled) return vscode.postMessage({ type: actionEl.dataset.action });
  const deviceEl = e.target.closest('[data-device]');
  if (deviceEl) vscode.postMessage({ type: 'select', selection: { deviceId: deviceEl.dataset.device } });
});

document.body.addEventListener('change', (e) => {
  const key = e.target.dataset.select;
  if (key) vscode.postMessage({ type: 'select', selection: { [key]: e.target.value } });
});

window.addEventListener('message', (e) => {
  const msg = e.data;
  if (msg.type === 'state') {
    state = msg.state;
    render();
  } else if (msg.type === 'log') {
    const atBottom = logEl.scrollHeight - logEl.scrollTop - logEl.clientHeight < 24;
    logEl.textContent = (logEl.textContent + msg.text).slice(-MAX_LOG_CHARS);
    if (atBottom) logEl.scrollTop = logEl.scrollHeight;
  } else if (msg.type === 'clearLog') {
    logEl.textContent = '';
  }
});

render();
vscode.postMessage({ type: 'ready' });
