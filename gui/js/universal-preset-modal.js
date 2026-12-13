import {
  state,
  esc,
  send,
  syncPatchSetButton,
} from './state.js';
import { render, resolveChannelForSynthChange } from './devices-table.js';
import { clearDrumCache } from './piano-roll.js';
import { getSelectedSynthUiDevIdx, selectDeviceForSynthUi } from './synth-ui.js';
import { openWarningModal } from './modals.js';

const ROW_HEIGHT = 36;
const OVERSCAN = 8;
const PREVIEW_DEBOUNCE_MS = 100;
const COUNT_LIVE_DEBOUNCE_MS = 150;

let cachedIndex = null;
let cachedCatalogVersion = -1;
let cachedCatalogRef = null;
let previewTimer = null;
let countTimer = null;
let universalVolSliderTimer = null;

export function normalizePresetCategory(synthName, rawCategory) {
  const trimmed = rawCategory == null ? '' : String(rawCategory).trim();
  if (!trimmed) return '';
  if (synthName === 'Hydrasynth' && !/^Bank\s+/i.test(trimmed)) {
    return 'Bank ' + trimmed;
  }
  return trimmed;
}

export function buildUniversalPresetIndex(catalog) {
  if (!catalog || typeof catalog !== 'object') {
    return { entries: [], categories: [] };
  }

  const synthOrder = [];
  const seenSynths = new Set();
  if (Array.isArray(catalog.synths)) {
    for (const s of catalog.synths) {
      if (s && !seenSynths.has(s)) {
        seenSynths.add(s);
        synthOrder.push(s);
      }
    }
  }
  for (const [key, val] of Object.entries(catalog)) {
    if (key === 'synths' || key === 'moogBanks' || key === 'synthMeta') continue;
    if (Array.isArray(val) && val.length > 0 && !seenSynths.has(key)) {
      seenSynths.add(key);
      synthOrder.push(key);
    }
  }

  const entries = [];
  const categorySet = new Set();

  for (const synthName of synthOrder) {
    const list = catalog[synthName];
    if (!Array.isArray(list) || list.length === 0) continue;
    for (const p of list) {
      if (!p || typeof p !== 'object') continue;
      const name = String(p.name || '');
      if (!name) continue;
      const code = p.code ? String(p.code) : '';
      const rawCategory = p.category ? String(p.category) : '';
      const category = normalizePresetCategory(synthName, rawCategory);
      if (category) categorySet.add(category);
      entries.push({
        synth: synthName,
        name,
        code,
        bank: p.bank != null ? p.bank : -1,
        program: p.program != null ? p.program : -1,
        rawCategory,
        category,
        nameLower: name.toLowerCase(),
        codeLower: code.toLowerCase(),
        categoryLower: category.toLowerCase(),
      });
    }
  }

  const categories = [...categorySet].sort((a, b) =>
    a.localeCompare(b, undefined, { sensitivity: 'base' })
  );

  return { entries, categories };
}

export function filterUniversalPresets(entries, selectedCategory, query) {
  if (!Array.isArray(entries) || entries.length === 0) return [];
  const cat = selectedCategory ? String(selectedCategory) : '';
  const q = String(query || '').trim().toLowerCase();
  const tokens = q ? q.split(/\s+/) : null;

  if (!cat && !tokens) return entries;

  return entries.filter((e) => {
    if (cat && e.category !== cat) return false;
    if (!tokens) return true;
    return tokens.every(
      (t) =>
        e.nameLower.includes(t) ||
        e.categoryLower.includes(t) ||
        (e.codeLower && e.codeLower.includes(t))
    );
  });
}

export function findMatchingUniversalPreset(entries, dev) {
  if (!Array.isArray(entries) || !dev || !dev.uiName) return null;
  const synthEntries = entries.filter((e) => e.synth === dev.uiName);
  if (synthEntries.length === 0) return null;

  const patchName = dev.patchName != null ? String(dev.patchName) : '';
  const normPatchName = patchName ? patchName.replace(/"/g, "'") : '';
  const hasValidBankProg =
    dev.bank != null && dev.program != null && dev.bank >= 0 && dev.program >= 0;

  if (hasValidBankProg) {
    const exact = synthEntries.find(
      (e) =>
        (e.name === patchName ||
          e.name === normPatchName ||
          (e.code && e.code === patchName)) &&
        e.bank === dev.bank &&
        e.program === dev.program
    );
    if (exact) return exact;
  }

  const byName = synthEntries.find(
    (e) =>
      e.name === patchName ||
      e.name === normPatchName ||
      (e.code && e.code === patchName)
  );
  if (byName) return byName;

  if (hasValidBankProg) {
    const byBankProg = synthEntries.find(
      (e) => e.bank === dev.bank && e.program === dev.program
    );
    if (byBankProg) return byBankProg;
  }

  return null;
}

export function formatWirePresetName(entry) {
  if (!entry) return '';
  if (entry.synth === 'Moog') {
    return (entry.rawCategory || entry.category) + ' Program: ' + (entry.program + 1);
  }
  return entry.name;
}

function getUniversalPresetIndex() {
  if (
    cachedIndex &&
    cachedCatalogVersion === state.presetCatalogVersion &&
    cachedCatalogRef === state.presetCatalog
  ) {
    return cachedIndex;
  }
  cachedIndex = buildUniversalPresetIndex(state.presetCatalog);
  cachedCatalogVersion = state.presetCatalogVersion;
  cachedCatalogRef = state.presetCatalog;
  return cachedIndex;
}

function formatDeviceWirePreset(snap, entries) {
  if (!snap) return '';
  const match = findMatchingUniversalPreset(entries, snap);
  if (match) return formatWirePresetName(match);
  if (snap.uiName === 'S-1' || snap.uiName === 'RD-6') return '';
  if (snap.uiName === 'SH-4d' && /^Channel \d+$/.test(snap.patchName || '')) return '';
  if (snap.uiName === 'Moog' && snap.patchName) {
    return String(snap.patchName).replace(/:\s*(\d+)$/, ' Program: $1');
  }
  return snap.patchName || '';
}

function updateCountLabel(immediate = false) {
  clearTimeout(countTimer);
  const applyText = () => {
    const countEl = document.getElementById('universalPresetCount');
    const ms = state.universalPresetModalState;
    if (!countEl || !ms) return;
    const total = ms.entries.length;
    const shown = ms.filtered.length;
    countEl.textContent =
      shown === total
        ? `${total.toLocaleString()} presets`
        : `${shown.toLocaleString()} of ${total.toLocaleString()} presets`;
  };
  if (immediate) {
    applyText();
  } else {
    countTimer = setTimeout(applyText, COUNT_LIVE_DEBOUNCE_MS);
  }
}

function renderVisibleRows() {
  const container = document.getElementById('universalPresetListContainer');
  const ms = state.universalPresetModalState;
  if (!container || !ms) return;

  const filtered = ms.filtered;
  if (filtered.length === 0) {
    container.removeAttribute('aria-activedescendant');
    container.innerHTML = '<div class="universal-preset-empty">No matching presets</div>';
    return;
  }

  let spacer = container.querySelector('.universal-preset-spacer');
  if (!spacer) {
    spacer = document.createElement('div');
    spacer.className = 'universal-preset-spacer';
    container.replaceChildren(spacer);
  }
  spacer.style.height = filtered.length * ROW_HEIGHT + 'px';

  const viewportH = container.clientHeight || 380;
  const scrollTop = container.scrollTop || 0;
  const startIdx = Math.max(0, Math.floor(scrollTop / ROW_HEIGHT) - OVERSCAN);
  const endIdx = Math.min(
    filtered.length - 1,
    Math.ceil((scrollTop + viewportH) / ROW_HEIGHT) + OVERSCAN
  );

  const frag = document.createDocumentFragment();
  for (let i = startIdx; i <= endIdx; i++) {
    const entry = filtered[i];
    const isSelected = i === ms.selectedIdx;
    const isActive = entry === ms.appliedEntry;

    const row = document.createElement('div');
    row.id = 'universal-preset-opt-' + i;
    row.className = 'song-item universal-preset-row' + (isSelected ? ' selected' : '');
    row.dataset.idx = String(i);
    row.setAttribute('role', 'option');
    row.setAttribute('aria-selected', isSelected ? 'true' : 'false');
    row.style.top = i * ROW_HEIGHT + 'px';

    const synthSpan = document.createElement('span');
    synthSpan.className = 'universal-preset-synth';
    synthSpan.textContent = entry.synth;

    const nameSpan = document.createElement('span');
    nameSpan.className = 'universal-preset-name';
    nameSpan.textContent = entry.code ? `${entry.code}  ${entry.name}` : entry.name;
    nameSpan.title = entry.name;

    const catSpan = document.createElement('span');
    catSpan.className = 'universal-preset-cat';
    catSpan.textContent = entry.category;
    catSpan.title = entry.category;

    const dotSpan = document.createElement('span');
    dotSpan.className = 'universal-preset-dot';
    dotSpan.textContent = isActive ? '●' : '';

    row.appendChild(synthSpan);
    row.appendChild(nameSpan);
    row.appendChild(catSpan);
    row.appendChild(dotSpan);
    frag.appendChild(row);
  }

  spacer.replaceChildren(frag);

  if (ms.selectedIdx >= 0 && ms.selectedIdx < filtered.length) {
    container.setAttribute('aria-activedescendant', 'universal-preset-opt-' + ms.selectedIdx);
  } else {
    container.removeAttribute('aria-activedescendant');
  }
}

function updateRenderedRowStatesInPlace() {
  const container = document.getElementById('universalPresetListContainer');
  const ms = state.universalPresetModalState;
  if (!container || !ms) return;
  const rows = container.querySelectorAll('.universal-preset-row');
  for (const row of rows) {
    const idx = parseInt(row.dataset.idx, 10);
    const entry = ms.filtered[idx];
    const isSelected = idx === ms.selectedIdx;
    const isActive = entry === ms.appliedEntry;
    row.classList.toggle('selected', isSelected);
    row.setAttribute('aria-selected', isSelected ? 'true' : 'false');
    const dot = row.querySelector('.universal-preset-dot');
    if (dot) dot.textContent = isActive ? '●' : '';
  }
  if (ms.selectedIdx >= 0 && ms.selectedIdx < ms.filtered.length) {
    container.setAttribute('aria-activedescendant', 'universal-preset-opt-' + ms.selectedIdx);
  } else {
    container.removeAttribute('aria-activedescendant');
  }
}

function scrollSelectedIntoView(center = false) {
  const container = document.getElementById('universalPresetListContainer');
  const ms = state.universalPresetModalState;
  if (!container || !ms || ms.selectedIdx < 0 || ms.filtered.length === 0) return;

  const viewportH = container.clientHeight || 380;
  const itemTop = ms.selectedIdx * ROW_HEIGHT;
  const itemBottom = itemTop + ROW_HEIGHT;

  if (center) {
    const maxScroll = Math.max(0, ms.filtered.length * ROW_HEIGHT - viewportH);
    container.scrollTop = Math.max(0, Math.min(maxScroll, itemTop - (viewportH - ROW_HEIGHT) / 2));
  } else if (itemTop < container.scrollTop) {
    container.scrollTop = itemTop;
  } else if (itemBottom > container.scrollTop + viewportH) {
    container.scrollTop = itemBottom - viewportH;
  }
}

export function renderUniversalPresetList({
  resetScroll = false,
  scrollToSelected = false,
  centerSelected = false,
  debounceCount = false,
} = {}) {
  const container = document.getElementById('universalPresetListContainer');
  const confirmBtn = document.getElementById('btnUniversalPresetConfirm');
  const ms = state.universalPresetModalState;
  if (!container || !ms) return;

  if (ms.filtered.length === 0) {
    ms.selectedIdx = -1;
  } else if (ms.selectedIdx < 0 || ms.selectedIdx >= ms.filtered.length) {
    ms.selectedIdx = 0;
  }

  if (confirmBtn) {
    confirmBtn.disabled = ms.filtered.length === 0;
  }

  updateCountLabel(!debounceCount);

  if (resetScroll) {
    container.scrollTop = 0;
  }
  if (scrollToSelected || centerSelected) {
    scrollSelectedIntoView(centerSelected);
  }

  renderVisibleRows();
}

function applyFilterChange({ debounceCount = false } = {}) {
  const ms = state.universalPresetModalState;
  if (!ms) return;
  ms.filtered = filterUniversalPresets(ms.entries, ms.selectedCategory, ms.query);
  if (ms.filtered.length === 0) {
    ms.selectedIdx = -1;
  } else {
    const activeIdx = ms.appliedEntry ? ms.filtered.indexOf(ms.appliedEntry) : -1;
    ms.selectedIdx = activeIdx >= 0 ? activeIdx : 0;
  }
  renderUniversalPresetList({
    resetScroll: true,
    scrollToSelected: true,
    debounceCount,
  });
}

function applyUniversalPresetSelection(entry) {
  clearTimeout(previewTimer);
  previewTimer = null;
  const ms = state.universalPresetModalState;
  if (!ms || !entry || ms.appliedEntry === entry) return;
  const devices = state.chuckState && Array.isArray(state.chuckState.devices)
    ? state.chuckState.devices
    : [];
  const dev = devices.find((d) => d && d.index === ms.devIdx);
  if (!dev) return;

  let targetChannel = dev.channel;
  let sharedInfo = null;

  if (dev.uiName === entry.synth) {
    targetChannel = dev.channel;
    sharedInfo = null;
  } else if (entry.synth === ms.initialUiName) {
    targetChannel = ms.initialChannel;
    const existing = devices.find(
      (d) =>
        d &&
        d.index !== ms.devIdx &&
        d.uiName &&
        d.uiName.toLowerCase() === entry.synth.toLowerCase() &&
        d.channel === targetChannel
    );
    sharedInfo = existing
      ? `${entry.synth} is already in use on Device ${existing.index}. Assigned to channel ${targetChannel}, sharing the synth and patch.`
      : null;
  } else {
    const res = resolveChannelForSynthChange(ms.devIdx, entry.synth);
    targetChannel = res.channel;
    sharedInfo = res.info;
  }

  for (const d of devices) {
    if (!d) continue;
    if (d.index === ms.devIdx || (d.uiName === entry.synth && d.channel === targetChannel)) {
      if (d.index !== ms.devIdx) {
        ms.dirtySiblings.add(d.index);
      }
      d.uiName = entry.synth;
      d.channel = targetChannel;
      d.patchName = entry.name;
      d.bank = entry.bank;
      d.program = entry.program;
    }
  }

  clearDrumCache();
  render();
  syncPatchSetButton();

  send('setSynthAndPreset', {
    devIdx: ms.devIdx,
    synthName: entry.synth,
    channel: targetChannel,
    presetName: formatWirePresetName(entry),
    patchName: entry.name,
    bank: entry.bank,
    program: entry.program,
  });

  ms.appliedEntry = entry;
  ms.hasAppliedChange = true;
  ms.pendingSharedInfo = sharedInfo;
  updateRenderedRowStatesInPlace();
}

function schedulePreviewForSelection(entry) {
  clearTimeout(previewTimer);
  previewTimer = null;
  const ms = state.universalPresetModalState;
  if (!ms || !entry) return;
  const devices = state.chuckState && Array.isArray(state.chuckState.devices)
    ? state.chuckState.devices
    : [];
  const dev = devices.find((d) => d && d.index === ms.devIdx);
  if (dev && dev.uiName === entry.synth) {
    applyUniversalPresetSelection(entry);
  } else {
    previewTimer = setTimeout(() => {
      previewTimer = null;
      applyUniversalPresetSelection(entry);
    }, PREVIEW_DEBOUNCE_MS);
  }
}

function restoreUniversalPresetInitialState(ms) {
  if (!ms) return;
  const devices = state.chuckState && Array.isArray(state.chuckState.devices)
    ? state.chuckState.devices
    : [];
  const dev = devices.find((d) => d && d.index === ms.devIdx);
  let deviceCtrlReverted = false;

  if (dev) {
    const curVol = dev.volume != null ? Number(dev.volume) : ms.initialVolume;
    if (curVol !== ms.initialVolume) {
      dev.volume = ms.initialVolume;
      send('setParam', { devIdx: ms.devIdx, param: 'volume', value: ms.initialVolume });
      deviceCtrlReverted = true;
    }
  }

  const curSoloDev = devices.find((d) => d && d.soloed === 1);
  const curSoloDevIdx = curSoloDev ? curSoloDev.index : null;
  if (curSoloDevIdx !== ms.initialSoloDevIdx) {
    if (ms.initialSoloDevIdx != null) {
      for (const d of devices) {
        if (d) d.soloed = d.index === ms.initialSoloDevIdx ? 1 : 0;
      }
      send('soloDevice', ms.initialSoloDevIdx);
    } else if (curSoloDevIdx != null) {
      for (const d of devices) {
        if (d) d.soloed = 0;
      }
      send('soloDevice', curSoloDevIdx);
    }
    deviceCtrlReverted = true;
  }

  if (!ms.hasAppliedChange) {
    if (deviceCtrlReverted) {
      render();
      syncPatchSetButton();
    }
    return;
  }

  if (dev) {
    dev.uiName = ms.initialUiName;
    dev.channel = ms.initialChannel;
    dev.patchName = ms.initialPatchName;
    dev.bank = ms.initialBank;
    dev.program = ms.initialProgram;
  }

  const origByIdx = new Map(ms.initialOtherDevices.map((o) => [o.index, o]));
  for (const sibIdx of ms.dirtySiblings) {
    const sibDev = devices.find((d) => d && d.index === sibIdx);
    const orig = origByIdx.get(sibIdx);
    if (sibDev && orig) {
      sibDev.uiName = orig.uiName;
      sibDev.channel = orig.channel;
      sibDev.patchName = orig.patchName;
      sibDev.bank = orig.bank;
      sibDev.program = orig.program;
    }
  }

  clearDrumCache();
  render();
  syncPatchSetButton();

  const restoreWireName = ms.initialEntry
    ? formatWirePresetName(ms.initialEntry)
    : formatDeviceWirePreset(
        {
          uiName: ms.initialUiName,
          channel: ms.initialChannel,
          patchName: ms.initialPatchName,
          bank: ms.initialBank,
          program: ms.initialProgram,
        },
        ms.entries
      );

  send('setSynthAndPreset', {
    devIdx: ms.devIdx,
    synthName: ms.initialUiName,
    channel: ms.initialChannel,
    presetName: restoreWireName,
    patchName: ms.initialPatchName,
    bank: ms.initialBank,
    program: ms.initialProgram,
  });

  for (const sibIdx of ms.dirtySiblings) {
    const orig = origByIdx.get(sibIdx);
    const sibWireName = formatDeviceWirePreset(orig, ms.entries);
    if (orig && sibWireName) {
      send('setPreset', { devIdx: sibIdx, presetName: sibWireName });
    }
  }
}

export function openUniversalPresetModal(devIdx) {
  if (!state.chuckState || !Array.isArray(state.chuckState.devices)) return;
  const dev = state.chuckState.devices.find((d) => d && d.index === devIdx);
  if (!dev) return;

  const { entries, categories } = getUniversalPresetIndex();
  if (entries.length === 0) return;

  const dialog = document.getElementById('universalPresetModal');
  if (!dialog) return;

  send('device', devIdx);

  const initialEntry = findMatchingUniversalPreset(entries, dev);
  const initialIdx = initialEntry ? entries.indexOf(initialEntry) : 0;

  const initialSoloDev = state.chuckState.devices.find((d) => d && d.soloed === 1);
  state.universalPresetModalState = {
    devIdx,
    entries,
    categories,
    selectedCategory: '',
    query: '',
    filtered: entries,
    selectedIdx: initialIdx,
    initialEntry,
    initialUiName: dev.uiName,
    initialChannel: dev.channel,
    initialPatchName: dev.patchName,
    initialBank: dev.bank,
    initialProgram: dev.program,
    initialVolume: dev.volume != null ? Number(dev.volume) : 100,
    initialSoloDevIdx: initialSoloDev ? initialSoloDev.index : null,
    initialOtherDevices: state.chuckState.devices
      .filter((d) => d && d.index !== devIdx)
      .map((d) => ({
        index: d.index,
        uiName: d.uiName,
        channel: d.channel,
        patchName: d.patchName,
        bank: d.bank,
        program: d.program,
      })),
    appliedEntry: initialEntry,
    hasAppliedChange: false,
    pendingSharedInfo: null,
    dirtySiblings: new Set(),
  };

  const titleEl = document.getElementById('universalPresetModalTitle');
  if (titleEl) {
    titleEl.textContent = '🎹 Select Preset — Device ' + devIdx;
  }

  const catSelect = document.getElementById('universalPresetCategorySelect');
  if (catSelect) {
    catSelect.innerHTML =
      '<option value="">All Categories</option>' +
      categories
        .map((cat) => '<option value="' + esc(cat) + '">' + esc(cat) + '</option>')
        .join('');
    catSelect.value = '';
  }

  const searchInput = document.getElementById('universalPresetSearchInput');
  if (searchInput) {
    searchInput.value = '';
  }

  syncUniversalPresetControls();

  if (!dialog.open) {
    dialog.showModal();
  }

  renderUniversalPresetList({
    resetScroll: !initialEntry,
    centerSelected: Boolean(initialEntry),
  });

  if (searchInput) {
    searchInput.focus();
  }
}

export function syncUniversalPresetControls() {
  const soloBtn = document.getElementById('btnUniversalPresetSolo');
  const slider = document.getElementById('universalPresetVolumeSlider');
  const valEl = document.getElementById('universalPresetVolumeValue');
  const ms = state.universalPresetModalState;
  const devices = state.chuckState && Array.isArray(state.chuckState.devices)
    ? state.chuckState.devices
    : [];
  const dev = ms ? devices.find((d) => d && d.index === ms.devIdx) : null;

  const isSoloed = Boolean(dev && dev.soloed === 1);
  if (soloBtn) {
    soloBtn.classList.toggle('on', isSoloed);
    soloBtn.setAttribute('aria-pressed', isSoloed ? 'true' : 'false');
  }

  if (!state.isDragging) {
    const vol = dev && dev.volume != null ? Math.max(0, Math.min(127, Number(dev.volume))) : 100;
    if (slider) {
      slider.value = vol;
      slider.style.setProperty('--pct', Math.round((vol / 127) * 100) + '%');
    }
    if (valEl) {
      valEl.textContent = String(vol);
    }
  }
}

export function syncUniversalPresetSoloButton() {
  syncUniversalPresetControls();
}

export function toggleUniversalPresetSolo() {
  const ms = state.universalPresetModalState;
  if (!ms) return;
  const devices = state.chuckState && Array.isArray(state.chuckState.devices)
    ? state.chuckState.devices
    : [];
  const dev = devices.find((d) => d && d.index === ms.devIdx);
  if (!dev) return;

  const nextSoloed = dev.soloed === 1 ? 0 : 1;
  if (nextSoloed === 1) {
    for (const d of devices) {
      if (d) d.soloed = d.index === ms.devIdx ? 1 : 0;
    }
  } else {
    dev.soloed = 0;
  }

  syncUniversalPresetSoloButton();
  render();
  send('soloDevice', ms.devIdx);
}

export function moveUniversalPresetSelection(delta) {
  const ms = state.universalPresetModalState;
  if (!ms || ms.filtered.length === 0) return;
  const baseIdx = ms.selectedIdx >= 0 ? ms.selectedIdx : 0;
  const nextIdx = Math.max(0, Math.min(ms.filtered.length - 1, baseIdx + delta));
  if (nextIdx === ms.selectedIdx) return;
  ms.selectedIdx = nextIdx;
  scrollSelectedIntoView(false);
  renderVisibleRows();
  schedulePreviewForSelection(ms.filtered[nextIdx]);
}

export function confirmUniversalPresetModal(explicitEntry = null) {
  clearTimeout(previewTimer);
  previewTimer = null;
  const ms = state.universalPresetModalState;
  if (!ms) return;

  const target =
    explicitEntry ||
    (ms.selectedIdx >= 0 && ms.selectedIdx < ms.filtered.length
      ? ms.filtered[ms.selectedIdx]
      : null);
  if (!target) return;

  applyUniversalPresetSelection(target);

  const devIdx = ms.devIdx;
  const sharedInfo = ms.pendingSharedInfo;

  const dialog = document.getElementById('universalPresetModal');
  if (dialog && dialog.open) {
    dialog.close('select');
  }

  if (getSelectedSynthUiDevIdx() === devIdx) {
    selectDeviceForSynthUi(devIdx);
  }
  if (sharedInfo) {
    openWarningModal(sharedInfo, { title: 'ℹ️ Shared Channel', color: 'var(--cyan)' });
  }
}

export function cancelUniversalPresetModal() {
  clearTimeout(previewTimer);
  previewTimer = null;
  const dialog = document.getElementById('universalPresetModal');
  if (dialog && dialog.open) {
    dialog.close('cancel');
  }
}

export function initUniversalPresetModal() {
  const dialog = document.getElementById('universalPresetModal');
  const catSelect = document.getElementById('universalPresetCategorySelect');
  const searchInput = document.getElementById('universalPresetSearchInput');
  const listContainer = document.getElementById('universalPresetListContainer');
  const volSlider = document.getElementById('universalPresetVolumeSlider');

  if (volSlider) {
    volSlider.addEventListener('input', (e) => {
      const ms = state.universalPresetModalState;
      if (!ms) return;
      const val = Math.max(0, Math.min(127, parseInt(e.target.value, 10) || 0));
      state.isDragging = true;
      e.target.style.setProperty('--pct', Math.round((val / 127) * 100) + '%');
      const valEl = document.getElementById('universalPresetVolumeValue');
      if (valEl) valEl.textContent = String(val);
      const tableLabel = document.getElementById('val-' + ms.devIdx + '-volume');
      if (tableLabel && !tableLabel.querySelector('input')) tableLabel.textContent = val;
      const tableSlider = document.getElementById('slider-' + ms.devIdx + '-volume');
      if (tableSlider) {
        tableSlider.value = val;
        tableSlider.style.setProperty('--pct', Math.round((val / 127) * 100) + '%');
      }
      if (state.chuckState && Array.isArray(state.chuckState.devices)) {
        const dev = state.chuckState.devices.find((d) => d && d.index === ms.devIdx);
        if (dev) dev.volume = val;
      }
      syncPatchSetButton();
      send('setParam', { devIdx: ms.devIdx, param: 'volume', value: val });
      clearTimeout(universalVolSliderTimer);
      universalVolSliderTimer = setTimeout(() => { state.isDragging = false; }, 500);
    });
  }

  if (catSelect) {
    catSelect.addEventListener('change', (e) => {
      const ms = state.universalPresetModalState;
      if (!ms) return;
      ms.selectedCategory = e.target.value;
      applyFilterChange({ debounceCount: false });
    });
  }

  if (searchInput) {
    searchInput.addEventListener('input', (e) => {
      const ms = state.universalPresetModalState;
      if (!ms) return;
      ms.query = e.target.value;
      applyFilterChange({ debounceCount: true });
    });
  }

  if (listContainer) {
    listContainer.addEventListener('scroll', () => {
      renderVisibleRows();
    });

    listContainer.addEventListener('click', (e) => {
      const row = e.target.closest('.universal-preset-row');
      const ms = state.universalPresetModalState;
      if (!row || !ms) return;
      const idx = parseInt(row.dataset.idx, 10);
      if (isNaN(idx) || idx < 0 || idx >= ms.filtered.length) return;
      ms.selectedIdx = idx;
      updateRenderedRowStatesInPlace();
      applyUniversalPresetSelection(ms.filtered[idx]);
    });

    listContainer.addEventListener('dblclick', (e) => {
      const row = e.target.closest('.universal-preset-row');
      const ms = state.universalPresetModalState;
      if (!row || !ms) return;
      const idx = parseInt(row.dataset.idx, 10);
      if (isNaN(idx) || idx < 0 || idx >= ms.filtered.length) return;
      ms.selectedIdx = idx;
      confirmUniversalPresetModal(ms.filtered[idx]);
    });
  }

  if (dialog) {
    dialog.addEventListener('close', () => {
      const returnVal = dialog.returnValue;
      dialog.returnValue = '';
      clearTimeout(previewTimer);
      previewTimer = null;
      clearTimeout(countTimer);
      countTimer = null;

      const ms = state.universalPresetModalState;
      state.universalPresetModalState = null;

      if (ms && returnVal !== 'select') {
        restoreUniversalPresetInitialState(ms);
      }
    });

    if (!('closedBy' in HTMLDialogElement.prototype)) {
      const isOutsideDialog = (e) => {
        const r = dialog.getBoundingClientRect();
        return (
          e.clientX < r.left ||
          e.clientX > r.right ||
          e.clientY < r.top ||
          e.clientY > r.bottom
        );
      };
      let pressedOutside = false;
      dialog.addEventListener('pointerdown', (e) => {
        pressedOutside = isOutsideDialog(e);
      });
      dialog.addEventListener('pointerup', (e) => {
        if (pressedOutside && isOutsideDialog(e) && dialog.open) {
          dialog.close('cancel');
        }
        pressedOutside = false;
      });
    }
  }
}
