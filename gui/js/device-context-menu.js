import { state, send } from './state.js';

const SUPPORTS_POPOVER = Object.hasOwn(HTMLElement.prototype, 'popover');
const SUPPORTS_ANCHOR = typeof CSS !== 'undefined' && typeof CSS.supports === 'function' && CSS.supports('position-area', 'block-end');
const SUPPORTS_FOCUSGROUP = 'focusGroup' in HTMLElement.prototype;
const SUPPORTS_INVOKER = 'commandForElement' in HTMLButtonElement.prototype;
const CAN_HOVER = typeof window !== 'undefined' && typeof window.matchMedia === 'function'
  ? window.matchMedia('(hover: hover)')
  : { matches: false };

let activeDevIdx = null;
let lastFocusEl = null;
let initialized = false;
let logoInitialized = false;
let logoLastFocusEl = null;
let windowBlurred = false;
let hoverPreviewTimer = null;
let closeAfterCheckTimer = null;

function anchorEl() { return document.getElementById('deviceContextMenuAnchor'); }
function rootMenuEl() { return document.getElementById('deviceContextMenu'); }
function triggerEl() { return document.getElementById('ctxKeyboardTrigger'); }
function submenuEl() { return document.getElementById('ctxKeyboardSubmenu'); }
function submenuListEl() { return document.getElementById('ctxKeyboardSubmenuList'); }
function logoEl() { return document.getElementById('cadenzaLogo'); }
function logoAnchorEl() { return document.getElementById('logoContextMenuAnchor'); }
function logoMenuEl() { return document.getElementById('logoContextMenu'); }

function isPopoverOpen(el) {
  if (!el) return false;
  if (SUPPORTS_POPOVER) {
    try { return el.matches(':popover-open'); } catch (_) { return el.classList.contains('is-open'); }
  }
  return el.classList.contains('is-open');
}

function showPopoverSafe(el, sourceEl) {
  if (!el) return;
  if (SUPPORTS_POPOVER) {
    try {
      if (!el.matches(':popover-open')) {
        el.showPopover(sourceEl ? { source: sourceEl } : undefined);
      }
      return;
    } catch (_) {
      try {
        if (!el.matches(':popover-open')) el.showPopover();
        return;
      } catch (__) {}
    }
  }
  el.classList.add('is-open');
  el.dispatchEvent(new Event('toggle'));
}

function hidePopoverSafe(el) {
  if (!el) return;
  if (SUPPORTS_POPOVER) {
    try {
      if (el.matches(':popover-open')) el.hidePopover();
      return;
    } catch (_) {}
  }
  if (el.classList.contains('is-open')) {
    el.classList.remove('is-open');
    el.dispatchEvent(new Event('toggle'));
  }
}

function positionFallbackAtPoint(menu, x, y) {
  if (!menu) return;
  const vw = window.innerWidth;
  const vh = window.innerHeight;
  menu.style.left = `${Math.max(8, x)}px`;
  menu.style.top = `${Math.max(8, y)}px`;
  const rect = menu.getBoundingClientRect();
  let left = x;
  let top = y;
  if (left + rect.width > vw - 8) left = Math.max(8, vw - rect.width - 8);
  if (top + rect.height > vh - 8) top = Math.max(8, vh - rect.height - 8);
  menu.style.left = `${Math.max(8, left)}px`;
  menu.style.top = `${Math.max(8, top)}px`;
}

function positionFallbackSubmenu(submenu, trigger) {
  if (!submenu || !trigger) return;
  const vw = window.innerWidth;
  const vh = window.innerHeight;
  const tr = trigger.getBoundingClientRect();
  submenu.style.left = `${tr.right + 2}px`;
  submenu.style.top = `${tr.top}px`;
  const sr = submenu.getBoundingClientRect();
  let left = tr.right + 2;
  let top = tr.top;
  if (left + sr.width > vw - 8) {
    left = tr.left - sr.width - 2;
  }
  if (left < 8) {
    left = Math.min(vw - sr.width - 8, tr.left + 16);
  }
  if (top + sr.height > vh - 8) {
    top = Math.max(8, vh - sr.height - 8);
  }
  submenu.style.left = `${Math.max(8, left)}px`;
  submenu.style.top = `${Math.max(8, top)}px`;
}

function startBridge(submenu, event) {
  if (!CAN_HOVER.matches || !isPopoverOpen(submenu)) return;
  const rect = submenu.getBoundingClientRect();
  const left = event.clientX < rect.left;
  if (!left && event.clientX <= rect.right) return;
  submenu.style.setProperty('--pointer-x', `${event.clientX - rect.left}px`);
  submenu.style.setProperty('--pointer-y', `${event.clientY - rect.top}px`);
  submenu.dataset.bridge = '';
  let timer;
  let lastX = event.clientX;
  const stop = () => {
    clearTimeout(timer);
    submenu.removeEventListener('pointermove', extend);
    submenu.removeAttribute('data-bridge');
  };
  const extend = ({ target, clientX }) => {
    if (target !== submenu || (left ? clientX < lastX : clientX > lastX)) return stop();
    lastX = clientX;
    clearTimeout(timer);
    timer = setTimeout(stop, 300);
  };
  timer = setTimeout(stop, 300);
  submenu.addEventListener('pointermove', extend);
  submenu.addEventListener('toggle', stop, { once: true });
}

function getEnabledItems(group) {
  if (!group) return [];
  return [...group.querySelectorAll('button')]
    .filter((item) => item.closest('[focusgroup]') === group)
    .filter((item) => !item.disabled && item.getAttribute('aria-disabled') !== 'true');
}

function focusFirstEnabled(group) {
  const items = getEnabledItems(group);
  if (items.length > 0) {
    items[0].focus({ preventScroll: true });
  }
}

function renderKeyboardSubmenu() {
  const list = submenuListEl();
  if (!list) return;

  const devices = (state.chuckState && Array.isArray(state.chuckState.devices))
    ? state.chuckState.devices
    : [];
  const targetDev = devices.find((d) => d && d.index === activeDevIdx) || null;
  const activeKb = (targetDev && targetDev.keyboard) ? String(targetDev.keyboard) : '';

  const ownerByKeyboard = new Map();
  for (const d of devices) {
    if (d && d.keyboard) {
      ownerByKeyboard.set(String(d.keyboard), d.index);
    }
  }

  const options = Array.isArray(state.midiKeyboards)
    ? state.midiKeyboards.slice()
    : [];

  if (activeKb && !options.some((k) => k && (k.midiName === activeKb || k.id === activeKb))) {
    options.push({ id: activeKb, label: activeKb, midiName: activeKb });
  }

  list.innerHTML = '';

  if (options.length === 0) {
    const emptyBtn = document.createElement('button');
    emptyBtn.type = 'button';
    emptyBtn.className = 'ctx-menu-item';
    emptyBtn.disabled = true;
    if (!SUPPORTS_FOCUSGROUP) emptyBtn.setAttribute('role', 'menuitem');
    emptyBtn.textContent = 'No MIDI keyboards detected';
    list.appendChild(emptyBtn);
    return;
  }

  for (const kb of options) {
    if (!kb) continue;
    const kbId = String(kb.midiName || kb.id || '');
    const kbLabel = String(kb.label || kbId);
    if (!kbId) continue;

    const isChecked = activeKb === kbId;
    const ownerDevIdx = ownerByKeyboard.get(kbId);
    const ownedByOther = ownerDevIdx != null && ownerDevIdx !== activeDevIdx;

    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'ctx-menu-item';
    btn.setAttribute('role', 'menuitemcheckbox');
    btn.setAttribute('aria-checked', isChecked ? 'true' : 'false');
    btn.dataset.keyboardId = kbId;

    const labelSpan = document.createElement('span');
    labelSpan.className = 'ctx-menu-label';
    labelSpan.textContent = kbLabel;
    btn.appendChild(labelSpan);

    if (ownedByOther) {
      const hintSpan = document.createElement('span');
      hintSpan.className = 'hint';
      hintSpan.setAttribute('aria-hidden', 'true');
      hintSpan.textContent = `(Dev ${ownerDevIdx})`;
      btn.appendChild(hintSpan);
      btn.setAttribute('aria-label', `${kbLabel} (currently on Device ${ownerDevIdx})`);
    }

    list.appendChild(btn);
  }
}

function handleKeyboardChoice(btn, { delayClose = false } = {}) {
  const kbId = btn && btn.dataset ? btn.dataset.keyboardId : '';
  if (!kbId || activeDevIdx == null) return;

  const devices = (state.chuckState && Array.isArray(state.chuckState.devices))
    ? state.chuckState.devices
    : [];
  const targetDev = devices.find((d) => d && d.index === activeDevIdx);
  const wasChecked = btn.getAttribute('aria-checked') === 'true';
  const nextKb = wasChecked ? '' : kbId;

  if (targetDev) {
    if (nextKb) {
      for (const d of devices) {
        if (d && d.index !== activeDevIdx && d.keyboard === nextKb) {
          d.keyboard = '';
        }
      }
    }
    targetDev.keyboard = nextKb;
  }

  btn.setAttribute('aria-checked', wasChecked ? 'false' : 'true');
  send('setKeyboard', { devIdx: activeDevIdx, keyboardName: nextKb });
  document.dispatchEvent(new CustomEvent('cadenza:devicesUpdated'));

  if (delayClose) {
    clearTimeout(closeAfterCheckTimer);
    closeAfterCheckTimer = setTimeout(() => closeDeviceContextMenu(), 140);
  } else {
    closeDeviceContextMenu();
  }
}

function openSubmenu({ focusFirst = false } = {}) {
  const sub = submenuEl();
  const trig = triggerEl();
  if (!sub || !trig) return;
  renderKeyboardSubmenu();
  showPopoverSafe(sub, trig);
  if (!SUPPORTS_ANCHOR) {
    positionFallbackSubmenu(sub, trig);
  }
  if (focusFirst) {
    focusFirstEnabled(submenuListEl());
  }
}

function closeSubmenu({ restoreFocus = false } = {}) {
  const sub = submenuEl();
  const trig = triggerEl();
  if (!sub) return;
  if (restoreFocus && trig) {
    trig.focus({ preventScroll: true });
  }
  hidePopoverSafe(sub);
}

export function isDeviceContextMenuOpen() {
  return isPopoverOpen(rootMenuEl());
}

export function openDeviceContextMenu(devIdx, clientX, clientY) {
  const root = rootMenuEl();
  const anchor = anchorEl();
  if (!root || !anchor) return;

  closeLogoContextMenu({ restoreFocus: false });

  clearTimeout(closeAfterCheckTimer);
  clearTimeout(hoverPreviewTimer);

  activeDevIdx = devIdx;
  lastFocusEl = document.activeElement instanceof HTMLElement ? document.activeElement : null;

  renderKeyboardSubmenu();
  send('getMidiKeyboards');

  if (SUPPORTS_ANCHOR) {
    anchor.style.left = `${clientX}px`;
    anchor.style.top = `${clientY}px`;
  } else {
    root.style.removeProperty('right');
    root.style.left = `${clientX}px`;
    root.style.top = `${clientY}px`;
  }

  closeSubmenu();
  showPopoverSafe(root, anchor);

  if (!SUPPORTS_ANCHOR) {
    positionFallbackAtPoint(root, clientX, clientY);
  }

  const trig = triggerEl();
  if (trig) {
    trig.focus({ preventScroll: true });
  }
}

export function closeDeviceContextMenu() {
  clearTimeout(closeAfterCheckTimer);
  clearTimeout(hoverPreviewTimer);
  closeSubmenu();
  const root = rootMenuEl();
  const hadFocusInside = root && root.contains(document.activeElement);
  hidePopoverSafe(root);
  activeDevIdx = null;
  if (hadFocusInside && lastFocusEl && typeof lastFocusEl.focus === 'function' && lastFocusEl.isConnected) {
    lastFocusEl.focus({ preventScroll: true });
  }
  lastFocusEl = null;
}

export function refreshDeviceContextMenu() {
  if (!isDeviceContextMenuOpen()) return;
  const sub = submenuEl();
  const prevFocusedId = (sub && sub.contains(document.activeElement) && document.activeElement.dataset)
    ? document.activeElement.dataset.keyboardId
    : null;
  renderKeyboardSubmenu();
  if (!SUPPORTS_ANCHOR && isPopoverOpen(sub)) {
    positionFallbackSubmenu(sub, triggerEl());
  }
  if (prevFocusedId) {
    const list = submenuListEl();
    if (list) {
      const match = [...list.querySelectorAll('button[data-keyboard-id]')]
        .find((b) => b.dataset.keyboardId === prevFocusedId);
      if (match) match.focus({ preventScroll: true });
    }
  }
}

function setupFocusgroupFallback(group) {
  if (!group || SUPPORTS_FOCUSGROUP) return;
  group.setAttribute('role', 'menu');
  group.querySelectorAll('button:not([role])').forEach((item) => {
    item.setAttribute('role', 'menuitem');
  });
  group.addEventListener('keydown', (event) => {
    if (!['ArrowDown', 'ArrowUp', 'Home', 'End'].includes(event.key)) return;
    const items = getEnabledItems(group);
    if (items.length === 0) return;
    const current = items.indexOf(document.activeElement);
    let next;
    if (event.key === 'Home') next = 0;
    else if (event.key === 'End') next = items.length - 1;
    else if (current < 0) next = 0;
    else next = (current + (event.key === 'ArrowUp' ? -1 : 1) + items.length) % items.length;
    event.preventDefault();
    event.stopImmediatePropagation();
    items[next].focus({ preventScroll: true });
  }, true);
}

export function initDeviceContextMenu() {
  if (initialized) return;
  initialized = true;

  const root = rootMenuEl();
  const trig = triggerEl();
  const sub = submenuEl();
  const subList = submenuListEl();
  if (!root || !trig || !sub || !subList) return;

  const rootGroup = root.querySelector('[focusgroup~="menu"]');
  setupFocusgroupFallback(rootGroup);
  setupFocusgroupFallback(subList);

  sub.addEventListener('toggle', () => {
    const open = isPopoverOpen(sub);
    trig.setAttribute('aria-expanded', open ? 'true' : 'false');
    if (open && !SUPPORTS_ANCHOR) {
      positionFallbackSubmenu(sub, trig);
    }
  });

  root.addEventListener('toggle', () => {
    if (!isPopoverOpen(root)) {
      closeSubmenu();
      activeDevIdx = null;
    }
  });

  if (!SUPPORTS_INVOKER) {
    trig.addEventListener('click', (e) => {
      e.preventDefault();
      if (isPopoverOpen(sub)) {
        closeSubmenu();
      } else {
        openSubmenu({ focusFirst: e.detail === 0 });
      }
    });
  } else {
    trig.addEventListener('click', () => {
      if (!isPopoverOpen(sub)) {
        renderKeyboardSubmenu();
      }
    });
  }

  trig.addEventListener('pointerenter', () => {
    clearTimeout(hoverPreviewTimer);
    hoverPreviewTimer = setTimeout(() => {
      if (isPopoverOpen(root) && !windowBlurred) {
        openSubmenu({ focusFirst: false });
      }
    }, 80);
  });

  trig.addEventListener('pointerleave', (e) => {
    clearTimeout(hoverPreviewTimer);
    startBridge(sub, e);
  });

  trig.addEventListener('focus', (e) => {
    if (windowBlurred) return;
    if (e.relatedTarget && sub.contains(e.relatedTarget)) return;
    if (isPopoverOpen(root) && !isPopoverOpen(sub)) {
      openSubmenu({ focusFirst: false });
    }
  });

  trig.addEventListener('keydown', (e) => {
    if (e.key === 'ArrowRight') {
      e.preventDefault();
      e.stopPropagation();
      openSubmenu({ focusFirst: true });
    }
  });

  subList.addEventListener('click', (e) => {
    const btn = e.target.closest('button[data-keyboard-id]');
    if (!btn || btn.disabled) return;
    e.preventDefault();
    handleKeyboardChoice(btn, { delayClose: true });
  });

  subList.addEventListener('pointermove', (e) => {
    const btn = e.target.closest('button.ctx-menu-item');
    if (!btn || btn.disabled) return;
    const hit = document.elementFromPoint(e.clientX, e.clientY);
    if (hit && btn.contains(hit) && document.activeElement !== btn) {
      btn.focus({ preventScroll: true });
    }
  });

  sub.addEventListener('keydown', (e) => {
    if (e.key === 'ArrowLeft' || e.key === 'Escape') {
      e.preventDefault();
      e.stopPropagation();
      closeSubmenu({ restoreFocus: true });
      return;
    }
    if (e.key === 'Tab') {
      closeDeviceContextMenu();
      return;
    }
    if (e.key === ' ') {
      const btn = document.activeElement && document.activeElement.closest('button[data-keyboard-id]');
      if (btn && !btn.disabled) {
        e.preventDefault();
        e.stopPropagation();
        handleKeyboardChoice(btn, { delayClose: false });
      }
    }
  });

  root.addEventListener('keydown', (e) => {
    if (e.key === 'Escape') {
      e.preventDefault();
      e.stopPropagation();
      closeDeviceContextMenu();
    } else if (e.key === 'Tab') {
      closeDeviceContextMenu();
    }
  });

  document.addEventListener('pointerdown', (e) => {
    if (!isPopoverOpen(root)) return;
    if (!root.contains(e.target) && !sub.contains(e.target)) {
      if (!SUPPORTS_POPOVER) {
        closeDeviceContextMenu();
      }
    }
  }, true);

  document.addEventListener('focusin', (e) => {
    if (!isPopoverOpen(root)) return;
    if (!root.contains(e.target) && !sub.contains(e.target)) {
      closeDeviceContextMenu();
    }
  });

  window.addEventListener('blur', () => { windowBlurred = true; });
  window.addEventListener('focus', () => { setTimeout(() => { windowBlurred = false; }, 0); });
  window.addEventListener('resize', () => {
    if (isPopoverOpen(root)) closeDeviceContextMenu();
  });
}

export function isLogoContextMenuOpen() {
  return isPopoverOpen(logoMenuEl());
}

export function closeLogoContextMenu({ restoreFocus = true } = {}) {
  const menu = logoMenuEl();
  const hadFocusInside = menu && menu.contains(document.activeElement);
  hidePopoverSafe(menu);
  if (restoreFocus && hadFocusInside && logoLastFocusEl && typeof logoLastFocusEl.focus === 'function' && logoLastFocusEl.isConnected) {
    logoLastFocusEl.focus({ preventScroll: true });
  }
  logoLastFocusEl = null;
}

export function openLogoContextMenu(clientX, clientY) {
  const menu = logoMenuEl();
  const anchor = logoAnchorEl();
  if (!menu || !anchor) return;

  closeDeviceContextMenu();
  logoLastFocusEl = document.activeElement instanceof HTMLElement ? document.activeElement : null;

  if (SUPPORTS_ANCHOR) {
    anchor.style.left = `${clientX}px`;
    anchor.style.top = `${clientY}px`;
  } else {
    menu.style.removeProperty('right');
    menu.style.left = `${clientX}px`;
    menu.style.top = `${clientY}px`;
  }

  showPopoverSafe(menu, anchor);

  if (!SUPPORTS_ANCHOR) {
    positionFallbackAtPoint(menu, clientX, clientY);
  }

  focusFirstEnabled(menu.querySelector('[focusgroup~="menu"]'));
}

export function initLogoContextMenu() {
  if (logoInitialized) return;
  logoInitialized = true;

  const logo = logoEl();
  const menu = logoMenuEl();
  if (!logo || !menu) return;

  const group = menu.querySelector('[focusgroup~="menu"]');
  setupFocusgroupFallback(group);

  logo.addEventListener('contextmenu', (e) => {
    e.preventDefault();
    let x = e.clientX;
    let y = e.clientY;
    if (x === 0 && y === 0) {
      const rect = logo.getBoundingClientRect();
      x = rect.left;
      y = rect.bottom;
    }
    openLogoContextMenu(x, y);
  });

  menu.addEventListener('click', (e) => {
    const btn = e.target.closest('button.ctx-menu-item');
    if (!btn || btn.disabled) return;
    closeLogoContextMenu({ restoreFocus: false });
  });

  menu.addEventListener('keydown', (e) => {
    if (e.key === 'Escape') {
      e.preventDefault();
      e.stopPropagation();
      closeLogoContextMenu({ restoreFocus: true });
    } else if (e.key === 'Tab') {
      closeLogoContextMenu({ restoreFocus: false });
    }
  });

  menu.addEventListener('toggle', () => {
    if (!isPopoverOpen(menu)) {
      logoLastFocusEl = null;
    }
  });

  document.addEventListener('pointerdown', (e) => {
    if (!isPopoverOpen(menu)) return;
    if (!menu.contains(e.target) && !SUPPORTS_POPOVER) {
      closeLogoContextMenu({ restoreFocus: false });
    }
  }, true);

  document.addEventListener('focusin', (e) => {
    if (!isPopoverOpen(menu)) return;
    if (!menu.contains(e.target)) {
      closeLogoContextMenu({ restoreFocus: false });
    }
  });

  window.addEventListener('resize', () => {
    if (isPopoverOpen(menu)) closeLogoContextMenu({ restoreFocus: false });
  });
}
