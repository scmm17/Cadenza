import { state, send } from './state.js';
import { DEVICE_COLORS } from './piano-roll.js';

const AU_HOST_BASE = 'http://127.0.0.1:3099';
const SYNTH_UI_WIDTH_KEY = 'cadenza.synthUiWidth';

let selectedDevIdx = null;
let activeViewWidth = 0;
let activeViewHeight = 0;
let midiAudioEnabled = true;
let nativePoppedOut = false;
let isDraggingMouse = false;
let isResizingDivider = false;
let cancelDividerDrag = null;
let lastMouseDragPt = null;
let lastMoveSentAt = 0;
let pendingSelectSynthUi = false;
let needsAutoFit = false;

function bottomRow() { return document.getElementById('bottomRow'); }
function synthUiCard() { return document.getElementById('synthUiCard'); }
function streamImg() { return document.getElementById('synthUiStream'); }
function loadingEl() { return document.getElementById('synthUiLoading'); }
function statusTextEl() { return document.getElementById('synthUiStatusText'); }

function blurActiveElement() {
  const el = document.activeElement;
  if (el && el !== document.body && typeof el.blur === 'function') {
    el.blur();
  }
}

export function synthUiVisible() {
  const row = bottomRow();
  return row ? !row.classList.contains('synth-ui-hidden') : false;
}

export function getSelectedSynthUiDevIdx() {
  return selectedDevIdx;
}

function setSynthUiVisible(on) {
  const row = bottomRow();
  if (row) row.classList.toggle('synth-ui-hidden', !on);
  if (!on) {
    const img = streamImg();
    if (img) img.removeAttribute('src');
  }
}

function setStatusMessage(msg, isError = false) {
  const loading = loadingEl();
  const txt = statusTextEl();
  const viewport = document.getElementById('synthUiViewport');
  if (loading) loading.style.display = 'flex';
  if (viewport) viewport.style.display = 'none';
  if (txt) {
    txt.textContent = msg;
    txt.style.color = isError ? '#f87171' : '';
  }
}

function showStream() {
  const loading = loadingEl();
  const viewport = document.getElementById('synthUiViewport');
  if (loading) loading.style.display = 'none';
  if (viewport) viewport.style.display = 'flex';
}

function updateHeaderForDevice(dev) {
  const badge = document.getElementById('synthUiBadge');
  const title = document.getElementById('synthUiTitle');
  const preset = document.getElementById('synthUiPreset');
  if (badge && dev) {
    const devColor = DEVICE_COLORS[(dev.index - 1) % DEVICE_COLORS.length];
    badge.textContent = String(dev.index);
    badge.style.setProperty('--dev-color', devColor);
    badge.style.setProperty('--dev-bg', devColor + '22');
    badge.style.setProperty('--dev-border', devColor + '66');
  }
  if (title) title.textContent = dev ? dev.uiName : 'Synth UI';
  if (preset) {
    const edits = (state.auUiEdits && dev) ? state.auUiEdits[dev.uiName] : null;
    const isEdited = Boolean(edits && (edits.isDirty || (Array.isArray(edits.unsavedParams) && edits.unsavedParams.length > 0)));
    const presetText = (edits && edits.presetName) || (dev && dev.patchName) || '';
    preset.textContent = presetText ? (isEdited ? `${presetText} • Edited` : presetText) : '';
  }
}

function updateControlButtons() {
  const audioBtn = document.getElementById('btnSynthUiAudio');
  if (audioBtn) {
    audioBtn.textContent = midiAudioEnabled ? '🔊 AU Audio: On' : '🔇 AU Audio: Off';
    audioBtn.classList.toggle('active', midiAudioEnabled);
  }
  const popBtn = document.getElementById('btnSynthUiPopout');
  if (popBtn) {
    popBtn.classList.toggle('active', nativePoppedOut);
  }
}

function clampSynthUiWidth(w) {
  const row = bottomRow();
  const maxW = row ? Math.max(260, row.clientWidth - 254) : 900;
  const minW = Math.min(260, maxW);
  return Math.min(Math.max(w, minW), maxW);
}

function setSynthUiWidth(w, persist) {
  const row = bottomRow();
  if (!row) return;
  const clamped = clampSynthUiWidth(w);
  row.style.setProperty('--synth-ui-w', clamped + 'px');
  if (persist) localStorage.setItem(SYNTH_UI_WIDTH_KEY, String(Math.round(clamped)));
}

function fitSynthUiWidthToAspect(aspectW, aspectH) {
  if (!(aspectW > 0 && aspectH > 0) || !synthUiVisible()) return false;
  const card = synthUiCard();
  const body = document.getElementById('synthUiBody');
  if (!card || !body) return false;
  const availH = body.clientHeight;
  if (availH <= 0) return false;
  const horizChrome = Math.max(0, card.getBoundingClientRect().width - body.clientWidth);
  const idealWidth = Math.ceil(availH * (aspectW / aspectH) + horizChrome);
  setSynthUiWidth(idealWidth, false);
  return true;
}

async function postAuHost(path, body) {
  const res = await fetch(`${AU_HOST_BASE}${path}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(body || {}),
  });
  return res.json();
}

export function onSynthUiStatus(data) {
  if (!data) return;
  if (typeof data.midiEnabled === 'boolean') midiAudioEnabled = data.midiEnabled;
  if (typeof data.poppedOut === 'boolean') nativePoppedOut = data.poppedOut;
  if (data.width > 0 && data.height > 0) {
    activeViewWidth = data.width;
    activeViewHeight = data.height;
    if (needsAutoFit && synthUiVisible()) {
      requestAnimationFrame(() => fitSynthUiWidthToAspect(activeViewWidth, activeViewHeight));
    }
  }
  if (pendingSelectSynthUi && (data.synth || data.ok === false)) {
    pendingSelectSynthUi = false;
    if (data.ok === false) {
      needsAutoFit = false;
      setStatusMessage(data.error || 'Failed to load AudioUnit', true);
    } else if (data.ok) {
      const img = streamImg();
      if (img) {
        img.onload = () => {
          showStream();
          if (needsAutoFit) {
            const w = img.naturalWidth || activeViewWidth;
            const h = img.naturalHeight || activeViewHeight;
            requestAnimationFrame(() => {
              if (fitSynthUiWidthToAspect(w, h)) {
                needsAutoFit = false;
              }
            });
          }
        };
        img.src = `${AU_HOST_BASE}/stream.mjpeg?t=${Date.now()}`;
      }
    }
  }
  if (selectedDevIdx != null) {
    const devices = (state.chuckState && Array.isArray(state.chuckState.devices)) ? state.chuckState.devices : [];
    const dev = devices.find((d) => d && d.index === selectedDevIdx);
    if (dev) updateHeaderForDevice(dev);
  }
  updateControlButtons();
}

export function closeSynthUi() {
  selectedDevIdx = null;
  pendingSelectSynthUi = false;
  needsAutoFit = false;
  if (cancelDividerDrag) cancelDividerDrag();
  setSynthUiVisible(false);
  document.querySelectorAll('#devicesWrap tr.row-selected').forEach((tr) => tr.classList.remove('row-selected'));
}

export function syncAuHostDevicesFromState() {
  // Handled directly by the Node bridge (gui/server/osc-bridge.js) with YAML auParams/auState.
}

export async function selectDeviceForSynthUi(devIdx, { toggleIfSame = false } = {}) {
  const devices = (state.chuckState && Array.isArray(state.chuckState.devices)) ? state.chuckState.devices : [];
  const dev = devices.find((d) => d && d.index === devIdx);
  if (!dev) return;

  if (toggleIfSame && selectedDevIdx === devIdx && synthUiVisible()) {
    closeSynthUi();
    return;
  }

  selectedDevIdx = devIdx;
  document.querySelectorAll('#devicesWrap tr[data-dev]').forEach((tr) => {
    tr.classList.toggle('row-selected', parseInt(tr.dataset.dev, 10) === devIdx);
  });

  const metaMap = state.presetCatalog && state.presetCatalog.synthMeta;
  const meta = metaMap && metaMap[dev.uiName];
  if (!meta || !meta.appName) {
    pendingSelectSynthUi = false;
    needsAutoFit = false;
    setSynthUiVisible(false);
    return;
  }

  setSynthUiVisible(true);
  updateHeaderForDevice(dev);
  setStatusMessage(`Loading ${dev.uiName} AudioUnit…`);

  const selectPayload = {
    uiName: dev.uiName,
    appName: meta.appName,
    deviceName: meta.deviceName || '',
    patchName: dev.patchName || '',
    bank: dev.bank != null ? dev.bank : -1,
    program: dev.program != null ? dev.program : -1,
    volume: dev.volume != null ? dev.volume : -1,
    volumeCc: meta.volumeCc != null ? meta.volumeCc : 7,
    cutoff: dev.filterCutoff != null ? dev.filterCutoff : -1,
    resonance: dev.filterResonance != null ? dev.filterResonance : -1,
  };

  pendingSelectSynthUi = true;
  needsAutoFit = true;
  send('selectSynthUi', selectPayload);
}

export async function toggleSynthUiAudio() {
  const next = !midiAudioEnabled;
  try {
    const data = await postAuHost('/midi', { enabled: next });
    onSynthUiStatus(data);
  } catch (_) {
    send('synthUiMidi', { enabled: next });
  }
}

export async function popoutSynthUi() {
  try {
    const data = await postAuHost('/popout', {});
    onSynthUiStatus(data);
  } catch (_) {
    send('synthUiPopout', {});
  }
}

function getNormalizedImagePoint(img, clientX, clientY) {
  const rect = img.getBoundingClientRect();
  if (rect.width <= 0 || rect.height <= 0) return null;

  const natW = img.naturalWidth || activeViewWidth || rect.width;
  const natH = img.naturalHeight || activeViewHeight || rect.height;
  const imgAspect = natW / natH;
  const boxAspect = rect.width / rect.height;

  let drawW = rect.width;
  let drawH = rect.height;
  let offsetX = 0;
  let offsetY = 0;

  if (boxAspect > imgAspect) {
    drawW = rect.height * imgAspect;
    offsetX = (rect.width - drawW) / 2;
  } else {
    drawH = rect.width / imgAspect;
    offsetY = (rect.height - drawH) / 2;
  }

  const x = (clientX - rect.left - offsetX) / drawW;
  const y = (clientY - rect.top - offsetY) / drawH;
  if (x < 0 || x > 1 || y < 0 || y > 1) return null;
  return { x, y };
}

function sendMouseEvent(type, pt, deltaY = 0, deltaX = 0) {
  if (!pt) return;
  postAuHost('/mouse', { type, x: pt.x, y: pt.y, deltaX, deltaY }).catch(() => {});
}

export function initSynthUi() {
  const savedW = parseFloat(localStorage.getItem(SYNTH_UI_WIDTH_KEY));
  if (!isNaN(savedW) && savedW > 0) {
    setSynthUiWidth(savedW, false);
  }

  const divider = document.getElementById('synthUiDivider');
  const row = bottomRow();
  if (row) {
    new ResizeObserver(() => {
      if (!synthUiVisible()) return;
      const cur = parseFloat(row.style.getPropertyValue('--synth-ui-w'));
      if (!isNaN(cur) && cur > 0) {
        setSynthUiWidth(cur, false);
      }
    }).observe(row);
  }
  if (divider && row) {
    let dragging = false;
    let activePointerId = null;
    let dragOffsetX = 7;

    const onPointerMove = (e) => {
      if (!dragging || e.pointerId !== activePointerId) return;
      if (e.pointerType === 'mouse' && (e.buttons & 1) === 0) {
        endDrag(true);
        return;
      }
      const rowRect = row.getBoundingClientRect();
      setSynthUiWidth(rowRect.right - (e.clientX + dragOffsetX), false);
    };

    const onPointerUp = (e) => {
      if (!dragging || (e && e.pointerId !== activePointerId)) return;
      endDrag(true);
    };

    const onWindowBlur = () => {
      if (dragging) endDrag(true);
    };

    const onLostPointerCapture = (e) => {
      if (!dragging || (e && e.pointerId !== activePointerId)) return;
      endDrag(true);
    };

    const endDrag = (persist = true) => {
      if (!dragging) return;
      const pid = activePointerId;
      dragging = false;
      isResizingDivider = false;
      activePointerId = null;
      window.removeEventListener('pointermove', onPointerMove);
      window.removeEventListener('pointerup', onPointerUp, true);
      window.removeEventListener('pointercancel', onPointerUp, true);
      window.removeEventListener('blur', onWindowBlur);
      divider.classList.remove('dragging');
      document.body.classList.remove('graph-resizing');
      if (pid !== null) {
        try {
          if (divider.hasPointerCapture(pid)) {
            divider.releasePointerCapture(pid);
          }
        } catch (_) {}
      }
      if (persist && synthUiVisible()) {
        const card = synthUiCard();
        if (card) setSynthUiWidth(card.getBoundingClientRect().width, true);
      }
    };

    cancelDividerDrag = () => endDrag(false);

    divider.addEventListener('pointerdown', (e) => {
      if (e.button !== 0 || dragging) return;
      blurActiveElement();
      e.preventDefault();
      needsAutoFit = false;
      dragging = true;
      isResizingDivider = true;
      activePointerId = e.pointerId;
      const card = synthUiCard();
      dragOffsetX = card ? (card.getBoundingClientRect().left - e.clientX) : 7;
      divider.classList.add('dragging');
      document.body.classList.add('graph-resizing');
      window.addEventListener('pointermove', onPointerMove);
      window.addEventListener('pointerup', onPointerUp, true);
      window.addEventListener('pointercancel', onPointerUp, true);
      window.addEventListener('blur', onWindowBlur);
      try { divider.setPointerCapture(e.pointerId); } catch (_) {}
    });
    divider.addEventListener('lostpointercapture', onLostPointerCapture);
    divider.addEventListener('dragstart', (e) => e.preventDefault());
  }

  const img = streamImg();
  if (img) {
    img.addEventListener('mousedown', (e) => {
      if (e.button !== 0) return;
      blurActiveElement();
      e.preventDefault();
      const pt = getNormalizedImagePoint(img, e.clientX, e.clientY);
      if (!pt) return;
      isDraggingMouse = true;
      lastMouseDragPt = pt;
      sendMouseEvent('down', pt);
    });

    window.addEventListener('mousemove', (e) => {
      const pt = getNormalizedImagePoint(img, e.clientX, e.clientY);
      const now = performance.now();
      if (isDraggingMouse) {
        const rect = img.getBoundingClientRect();
        const clamped = pt || {
          x: Math.max(0, Math.min(1, (e.clientX - rect.left) / Math.max(1, rect.width))),
          y: Math.max(0, Math.min(1, (e.clientY - rect.top) / Math.max(1, rect.height))),
        };
        lastMouseDragPt = clamped;
        if ((e.buttons & 1) === 0) {
          isDraggingMouse = false;
          sendMouseEvent('up', clamped);
          return;
        }
        if (now - lastMoveSentAt >= 16) {
          lastMoveSentAt = now;
          sendMouseEvent('drag', clamped);
        }
      } else if (!isResizingDivider && pt && synthUiVisible() && now - lastMoveSentAt >= 35) {
        lastMoveSentAt = now;
        sendMouseEvent('move', pt);
      }
    });

    window.addEventListener('mouseup', (e) => {
      if (!isDraggingMouse) return;
      isDraggingMouse = false;
      const rect = img.getBoundingClientRect();
      const pt = getNormalizedImagePoint(img, e.clientX, e.clientY) || {
        x: Math.max(0, Math.min(1, (e.clientX - rect.left) / Math.max(1, rect.width))),
        y: Math.max(0, Math.min(1, (e.clientY - rect.top) / Math.max(1, rect.height))),
      };
      lastMouseDragPt = pt;
      sendMouseEvent('up', pt);
    });

    window.addEventListener('blur', () => {
      if (!isDraggingMouse) return;
      isDraggingMouse = false;
      sendMouseEvent('up', lastMouseDragPt || { x: 0.5, y: 0.5 });
    });

    let pendingWheelDeltaX = 0;
    let pendingWheelDeltaY = 0;
    let pendingWheelPt = null;
    let wheelFlushTimer = null;
    let lastWheelSentAt = 0;

    const flushWheel = () => {
      if (wheelFlushTimer) {
        clearTimeout(wheelFlushTimer);
        wheelFlushTimer = null;
      }
      if (!pendingWheelPt || (pendingWheelDeltaX === 0 && pendingWheelDeltaY === 0)) {
        pendingWheelDeltaX = 0;
        pendingWheelDeltaY = 0;
        return;
      }
      const pt = pendingWheelPt;
      const dx = pendingWheelDeltaX;
      const dy = pendingWheelDeltaY;
      pendingWheelDeltaX = 0;
      pendingWheelDeltaY = 0;
      lastWheelSentAt = performance.now();
      sendMouseEvent('wheel', pt, dy, dx);
    };

    img.addEventListener('wheel', (e) => {
      const pt = getNormalizedImagePoint(img, e.clientX, e.clientY);
      if (!pt) return;
      e.preventDefault();
      const unitScale = e.deltaMode === 1 ? 16 : (e.deltaMode === 2 ? 120 : 1);
      const dx = (e.deltaX || 0) * unitScale;
      const dy = (e.deltaY || 0) * unitScale;
      if (dx === 0 && dy === 0) return;

      pendingWheelDeltaX += dx;
      pendingWheelDeltaY += dy;
      pendingWheelPt = pt;

      const elapsed = performance.now() - lastWheelSentAt;
      if (elapsed >= 16) {
        flushWheel();
      } else if (!wheelFlushTimer) {
        wheelFlushTimer = setTimeout(flushWheel, 16 - elapsed);
      }
    }, { passive: false });
  }
}
