import {
  state,
  esc,
  send,
  doSave,
  syncSongInfo,
  syncPatchSetButton,
  computeYamlDiffs,
  resetYamlBaseline,
  beginPatchSetLoad,
  beginSongLoad,
  clearUiForShutdown,
} from './state.js';
import { render } from './devices-table.js';
import { updateGraph } from './fragment-graph.js';
import { DEVICE_COLORS } from './piano-roll.js';

let pendingDiffAction = null;
let presetVolSliderTimer = null;

function blurActiveElement() {
  const el = document.activeElement;
  if (el && el !== document.body && typeof el.blur === 'function') {
    el.blur();
  }
}

function blurInside(container) {
  const el = document.activeElement;
  if (el && container && container.contains(el) && typeof el.blur === 'function') {
    el.blur();
  }
}

// ─── Shutdown Modal ───────────────────────────────────────────────────────────
export function openShutdown() {
  blurActiveElement();
  const m = document.getElementById('shutdownModal');
  if (m) {
    m.classList.add('open');
    const inner = m.querySelector('.modal');
    if (inner) inner.focus();
  }
}
export function closeShutdown() {
  const m = document.getElementById('shutdownModal');
  blurInside(m);
  if (m) m.classList.remove('open');
}
export function confirmShutdown() {
  closeShutdown();
  send('shutdown');
  clearUiForShutdown();
}

// ─── Waiting for Synths Dialog ──────────────────────────────────────────────
export function updateWaitingSynthsModal(detail = '') {
  const detailEl = document.getElementById('waitingSynthsDetail');
  if (!detailEl) return;
  const text = String(detail || '').trim().replace(/^Settling synths(?=[….\s]|$)/i, 'Settling');
  detailEl.textContent = text;
  detailEl.hidden = !text;
}
export function openWaitingSynthsModal(detail = '') {
  updateWaitingSynthsModal(detail);
  const dialog = document.getElementById('waitingSynthsModal');
  if (dialog && !dialog.open) {
    dialog.showModal();
  }
}
export function closeWaitingSynthsModal() {
  const dialog = document.getElementById('waitingSynthsModal');
  if (dialog && dialog.open) {
    dialog.close();
  }
}

// ─── Warning / Info Modal ─────────────────────────────────────────────────────
export function openWarningModal(message, { title = '⚠️ Warning', color = 'var(--amber)' } = {}) {
  const titleEl = document.getElementById('warningModalTitle');
  if (titleEl) {
    titleEl.textContent = title;
    titleEl.style.color = color;
  }
  const msgEl = document.getElementById('warningModalMessage');
  if (msgEl) msgEl.textContent = message || '';
  blurActiveElement();
  const modal = document.getElementById('warningModal');
  if (modal) modal.classList.add('open');
  const okBtn = document.getElementById('btnWarningOk');
  if (okBtn) okBtn.focus();
}
export function closeWarningModal() {
  const modal = document.getElementById('warningModal');
  blurInside(modal);
  if (modal) modal.classList.remove('open');
}

// ─── Open Song Modal ──────────────────────────────────────────────────────────
export function openSongModal() {
  if (state.ws && state.ws.readyState === 1) {
    state.ws.send(JSON.stringify({ type: 'getSongs' }));
  }
  const modal = document.getElementById('openModal');
  if (modal) modal.classList.add('open');
  const searchInput = document.getElementById('songSearchInput');
  if (searchInput) {
    searchInput.value = '';
  }
  state.selectedSongIdx = -1;
  renderSongList();
  if (searchInput) searchInput.focus();
}
export function closeSongModal() {
  const modal = document.getElementById('openModal');
  blurInside(modal);
  if (modal) modal.classList.remove('open');
}
function executeOpenSong(songToLoad) {
  state.isSongReset = true;
  state.lastTransition = null;
  beginSongLoad();
  send('loadSong', songToLoad);
  updateGraph(false);
  syncSongInfo();
}

export function confirmOpenSong(explicitSong = null) {
  let songToLoad = explicitSong;
  if (!songToLoad) {
    const searchInput = document.getElementById('songSearchInput');
    const query = searchInput ? searchInput.value.toLowerCase() : '';
    const filteredSongs = state.songs.filter(song => song.toLowerCase().includes(query));
    if (state.selectedSongIdx >= 0 && state.selectedSongIdx < filteredSongs.length) {
      songToLoad = filteredSongs[state.selectedSongIdx];
    }
  }
  if (!songToLoad) return;
  closeSongModal();
  if (computeYamlDiffs().length > 0) {
    openDiffModal(() => executeOpenSong(songToLoad));
  } else {
    executeOpenSong(songToLoad);
  }
}
export function renderSongList() {
  const container = document.getElementById('songListContainer');
  if (!container) return;
  const searchInput = document.getElementById('songSearchInput');
  const query = searchInput ? searchInput.value.toLowerCase() : '';

  container.innerHTML = '';
  const filteredSongs = state.songs.filter(song => song.toLowerCase().includes(query));

  if (state.selectedSongIdx < 0 || state.selectedSongIdx >= filteredSongs.length) {
    state.selectedSongIdx = filteredSongs.length > 0 ? 0 : -1;
  }

  filteredSongs.forEach((song, idx) => {
    const div = document.createElement('div');
    div.className = 'song-item' + (idx === state.selectedSongIdx ? ' selected' : '');
    div.textContent = song;
    div.addEventListener('click', () => {
      state.selectedSongIdx = idx;
      Array.from(container.children).forEach(el => el.classList.remove('selected'));
      div.classList.add('selected');
    });
    div.addEventListener('dblclick', () => {
      state.selectedSongIdx = idx;
      confirmOpenSong(song);
    });
    container.appendChild(div);
  });
  if (state.selectedSongIdx >= 0) {
    const selectedEl = container.children[state.selectedSongIdx];
    if (selectedEl) selectedEl.scrollIntoView({ block: 'nearest' });
  }
}

// ─── Preset Category Modal ────────────────────────────────────────────────────
export function openPresetModal(devIdx) {
  if (!state.chuckState || !state.chuckState.devices) return;
  const dev = state.chuckState.devices.find(d => d.index === devIdx);
  if (!dev) return;

  const list = (state.presetCatalog && state.presetCatalog[dev.uiName] && state.presetCatalog[dev.uiName].length > 0)
    ? state.presetCatalog[dev.uiName]
    : [];
  if (list.length === 0) return;

  send('device', devIdx);

  const normPatchName = dev.patchName ? String(dev.patchName).replace(/"/g, "'") : '';
  const hasValidBankProg = (dev.bank != null && dev.program != null && dev.bank >= 0 && dev.program >= 0);
  let currentPreset = null;
  if (hasValidBankProg) {
    currentPreset = list.find(p => (p.name === dev.patchName || p.name === normPatchName || p.code === dev.patchName) && p.bank === dev.bank && p.program === dev.program);
  }
  if (!currentPreset) {
    currentPreset = list.find(p => p.name === dev.patchName || p.name === normPatchName || (p.code && p.code === dev.patchName));
  }
  if (!currentPreset && hasValidBankProg) {
    currentPreset = list.find(p => p.bank === dev.bank && p.program === dev.program);
  }

  const category = currentPreset ? currentPreset.category : list[0].category;
  const categories = [...new Set(list.map(p => p.category))];
  const categoryPresets = list.filter(p => p.category === category);
  const currentIdxInCat = currentPreset ? Math.max(0, categoryPresets.indexOf(currentPreset)) : 0;

  const initialSoloDev = state.chuckState.devices.find(d => d && d.soloed === 1);
  state.presetModalState = {
    devIdx,
    uiName: dev.uiName,
    category,
    categories,
    presets: categoryPresets,
    initialPreset: currentPreset,
    initialPatchName: dev.patchName,
    initialBank: dev.bank,
    initialProgram: dev.program,
    initialVolume: dev.volume != null ? Number(dev.volume) : 100,
    initialSoloDevIdx: initialSoloDev ? initialSoloDev.index : null,
    currentPreset,
    selectedIdx: currentIdxInCat,
  };

  syncPresetModalControls();

  const titleEl = document.getElementById('presetModalTitle');
  if (titleEl) titleEl.textContent = '🎹 ' + dev.uiName + ' Presets';
  const catSelect = document.getElementById('presetCategorySelect');
  if (catSelect) {
    catSelect.innerHTML = categories.map(cat => {
      const label = dev.uiName === 'Hydrasynth' ? ('Bank ' + cat) : cat;
      return '<option value="' + esc(cat) + '"' + (cat === category ? ' selected' : '') + '>' + esc(label) + '</option>';
    }).join('');
    catSelect.value = category;
  }

  const searchInput = document.getElementById('presetSearchInput');
  if (searchInput) {
    searchInput.value = '';
  }

  const modal = document.getElementById('presetModal');
  if (modal) modal.classList.add('open');
  renderPresetList(true);
  if (searchInput) searchInput.focus();
}

export function onPresetCategoryChange(newCategory) {
  if (!state.presetModalState) return;
  const list = state.presetCatalog[state.presetModalState.uiName] || [];
  state.presetModalState.category = newCategory;
  state.presetModalState.presets = list.filter(p => p.category === newCategory);

  const searchInput = document.getElementById('presetSearchInput');
  if (searchInput) searchInput.value = '';

  const curIdx = state.presetModalState.presets.indexOf(state.presetModalState.currentPreset);
  state.presetModalState.selectedIdx = curIdx >= 0 ? curIdx : 0;
  renderPresetList(false);
}

export function closePresetModal() {
  const modal = document.getElementById('presetModal');
  blurInside(modal);
  if (modal) modal.classList.remove('open');
  state.presetModalState = null;
}

function syncLocalDevicePreset(devIdx, patchName, bank, program) {
  if (!state.chuckState || !Array.isArray(state.chuckState.devices)) return;
  const dev = state.chuckState.devices.find(d => d.index === devIdx);
  if (!dev) return;
  for (const d of state.chuckState.devices) {
    if (d && (d.index === devIdx || (d.uiName === dev.uiName && d.channel === dev.channel))) {
      d.patchName = patchName;
      d.bank = bank;
      d.program = program;
    }
  }
  render();
}

export function syncPresetModalControls() {
  const ms = state.presetModalState;
  const soloBtn = document.getElementById('btnPresetSolo');
  const slider = document.getElementById('presetVolumeSlider');
  const valEl = document.getElementById('presetVolumeValue');
  const devices = state.chuckState && Array.isArray(state.chuckState.devices)
    ? state.chuckState.devices
    : [];
  const dev = ms ? devices.find(d => d && d.index === ms.devIdx) : null;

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

export function togglePresetSolo() {
  const ms = state.presetModalState;
  if (!ms || !state.chuckState || !Array.isArray(state.chuckState.devices)) return;
  const devices = state.chuckState.devices;
  const dev = devices.find(d => d && d.index === ms.devIdx);
  if (!dev) return;

  const nextSoloed = dev.soloed === 1 ? 0 : 1;
  if (nextSoloed === 1) {
    for (const d of devices) {
      if (d) d.soloed = d.index === ms.devIdx ? 1 : 0;
    }
  } else {
    dev.soloed = 0;
  }

  syncPresetModalControls();
  render();
  send('soloDevice', ms.devIdx);
}

export function cancelPresetModal() {
  if (state.presetModalState) {
    const ms = state.presetModalState;
    const devices = state.chuckState && Array.isArray(state.chuckState.devices)
      ? state.chuckState.devices
      : [];
    const dev = devices.find(d => d && d.index === ms.devIdx);
    let deviceCtrlReverted = false;

    if (dev) {
      const curVol = dev.volume != null ? Number(dev.volume) : ms.initialVolume;
      if (curVol !== ms.initialVolume) {
        dev.volume = ms.initialVolume;
        send('setParam', { devIdx: ms.devIdx, param: 'volume', value: ms.initialVolume });
        deviceCtrlReverted = true;
      }
    }

    const curSoloDev = devices.find(d => d && d.soloed === 1);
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

    if (ms.initialPreset) {
      applyPresetSelection(ms.initialPreset);
    } else if (ms.currentPreset !== null && ms.initialPatchName != null) {
      const { devIdx, initialPatchName, initialBank, initialProgram } = ms;
      send('setPreset', { devIdx, presetName: initialPatchName });
      syncLocalDevicePreset(devIdx, initialPatchName, initialBank, initialProgram);
    }

    if (deviceCtrlReverted) {
      render();
      syncPatchSetButton();
    }
  }
  closePresetModal();
}

function getFilteredCategoryPresets() {
  if (!state.presetModalState) return [];
  const searchInput = document.getElementById('presetSearchInput');
  const query = searchInput ? searchInput.value.trim().toLowerCase() : '';
  if (!query) return state.presetModalState.presets;
  return state.presetModalState.presets.filter(p =>
    p.name.toLowerCase().includes(query) || (p.code && p.code.toLowerCase().includes(query))
  );
}

export function renderPresetList(initialOpen = false) {
  const container = document.getElementById('presetListContainer');
  if (!container || !state.presetModalState) return;

  const filtered = getFilteredCategoryPresets();
  container.innerHTML = '';

  if (initialOpen && state.presetModalState.currentPreset) {
    const idx = filtered.indexOf(state.presetModalState.currentPreset);
    state.presetModalState.selectedIdx = idx >= 0 ? idx : 0;
  } else if (state.presetModalState.selectedIdx < 0 || state.presetModalState.selectedIdx >= filtered.length) {
    state.presetModalState.selectedIdx = filtered.length > 0 ? 0 : -1;
  }

  filtered.forEach((preset, idx) => {
    const div = document.createElement('div');
    const isCurrent = preset === state.presetModalState.currentPreset;
    div.className = 'song-item' + (idx === state.presetModalState.selectedIdx ? ' selected' : '');
    const activeDotHtml = isCurrent ? ' <span class="preset-active-dot" style="color:var(--cyan);font-size:11px;float:right">●</span>' : '';
    if (preset.code) {
      div.innerHTML = '<span class="preset-item-code">' + esc(preset.code) + '</span>' + esc(preset.name) + activeDotHtml;
    } else {
      div.innerHTML = esc(preset.name) + activeDotHtml;
    }
    div.addEventListener('click', () => {
      state.presetModalState.selectedIdx = idx;
      applyPresetSelection(preset);
      Array.from(container.children).forEach((el, i) => {
        el.classList.toggle('selected', i === idx);
        const dot = el.querySelector('.preset-active-dot');
        if (dot) dot.remove();
        if (filtered[i] === state.presetModalState.currentPreset) {
          const span = document.createElement('span');
          span.className = 'preset-active-dot';
          span.style.cssText = 'color:var(--cyan);font-size:11px;float:right';
          span.textContent = '●';
          el.appendChild(span);
        }
      });
    });
    div.addEventListener('dblclick', () => {
      state.presetModalState.selectedIdx = idx;
      confirmPresetModal(preset);
    });
    container.appendChild(div);
  });

  if (state.presetModalState.selectedIdx >= 0) {
    const selectedEl = container.children[state.presetModalState.selectedIdx];
    if (selectedEl) selectedEl.scrollIntoView({ block: 'nearest' });
  }
}

function applyPresetSelection(targetPreset) {
  if (!state.presetModalState || !targetPreset) return;
  const { devIdx, uiName, currentPreset } = state.presetModalState;
  if (currentPreset === targetPreset) return;

  const wirePresetName = (uiName === 'Moog')
    ? (targetPreset.category + ' Program: ' + (targetPreset.program + 1))
    : targetPreset.name;
  send('setPreset', { devIdx, presetName: wirePresetName });

  state.presetModalState.currentPreset = targetPreset;
  syncLocalDevicePreset(devIdx, targetPreset.name, targetPreset.bank, targetPreset.program);
}

export function movePresetSelection(delta) {
  if (!state.presetModalState) return;
  const filtered = getFilteredCategoryPresets();
  if (filtered.length === 0) return;
  const nextIdx = Math.max(0, Math.min(filtered.length - 1, state.presetModalState.selectedIdx + delta));
  state.presetModalState.selectedIdx = nextIdx;
  applyPresetSelection(filtered[nextIdx]);
  renderPresetList();
}

export function confirmPresetModal(explicitPreset = null) {
  if (!state.presetModalState) return;
  let targetPreset = explicitPreset;
  if (!targetPreset) {
    const filtered = getFilteredCategoryPresets();
    if (state.presetModalState.selectedIdx >= 0 && state.presetModalState.selectedIdx < filtered.length) {
      targetPreset = filtered[state.presetModalState.selectedIdx];
    }
  }
  if (targetPreset) {
    applyPresetSelection(targetPreset);
  }
  closePresetModal();
}

// ─── Patch Sets Modal ─────────────────────────────────────────────────────────
export function openPatchSetModal() {
  blurActiveElement();
  send('getPatchSets', { songName: state.chuckState ? state.chuckState.songName : '' });
  const modal = document.getElementById('patchSetModal');
  if (modal) {
    modal.classList.add('open');
    renderPatchSetList(true);
    const inner = modal.querySelector('.modal');
    if (inner) inner.focus();
  } else {
    renderPatchSetList(true);
  }
}

export function closePatchSetModal() {
  commitRenamePatchSet();
  const modal = document.getElementById('patchSetModal');
  blurInside(modal);
  if (modal) modal.classList.remove('open');
}

function updatePatchSetSelectionClasses(container, currentName, isDirty) {
  if (!container) return;
  Array.from(container.children).forEach((el) => {
    const isSelected = el.dataset.patchSet === currentName;
    el.classList.toggle('selected', isSelected);
    el.classList.toggle('is-dirty', isSelected && isDirty);
  });
}

export function renderPatchSetList(syncInput = false) {
  const container = document.getElementById('patchSetListContainer');
  if (!container) return;

  const list = (state.patchSetsState.patchSets && state.patchSetsState.patchSets.length > 0)
    ? state.patchSetsState.patchSets.slice().sort((a, b) => a.toLowerCase().localeCompare(b.toLowerCase()))
    : [state.activePatchSetName || 'Default'];
  const defaultName = state.patchSetsState.defaultPatchSet || list[0] || 'Default';
  const currentName = state.activePatchSetName || defaultName;

  const input = document.getElementById('patchSetNameInput');
  if (input && (syncInput || document.activeElement !== input)) {
    input.value = currentName;
  }

  container.innerHTML = '';
  const isDirty = computeYamlDiffs().length > 0;
  list.forEach((setName) => {
    const isSelected = setName === currentName;
    const isDefault = setName === defaultName;

    const row = document.createElement('div');
    row.className = 'song-item patchset-item'
      + (isSelected ? ' selected' : '')
      + (isSelected && isDirty ? ' is-dirty' : '');
    row.dataset.patchSet = setName;

    const nameSpan = document.createElement('span');
    nameSpan.className = 'patchset-item-name';
    nameSpan.textContent = setName;

    const actions = document.createElement('div');
    actions.className = 'patchset-item-actions';

    const checkBtn = document.createElement('button');
    checkBtn.type = 'button';
    checkBtn.className = 'patchset-action-btn patchset-check-btn' + (isDefault ? ' is-default' : '');
    checkBtn.title = isDefault ? 'Default patch set' : 'Set as default patch set';
    checkBtn.textContent = '✓';
    checkBtn.addEventListener('click', (e) => {
      e.stopPropagation();
      setDefaultPatchSet(setName);
    });

    const delBtn = document.createElement('button');
    delBtn.type = 'button';
    delBtn.className = 'patchset-action-btn patchset-delete-btn';
    delBtn.title = 'Delete patch set';
    delBtn.textContent = '✕';
    delBtn.addEventListener('click', (e) => {
      e.stopPropagation();
      promptDeletePatchSet(setName);
    });

    actions.appendChild(checkBtn);
    actions.appendChild(delBtn);
    row.appendChild(nameSpan);
    row.appendChild(actions);

    container.appendChild(row);
  });
}

function executeSelectPatchSet(name, closeModalAfter = false) {
  state.activePatchSetName = name;
  if (state.chuckState) state.chuckState.patchSetName = name;
  const input = document.getElementById('patchSetNameInput');
  if (input) input.value = name;
  beginPatchSetLoad(name);
  syncPatchSetButton();
  updatePatchSetSelectionClasses(document.getElementById('patchSetListContainer'), name, false);
  send('selectPatchSet', { name });
  if (closeModalAfter) {
    closePatchSetModal();
  }
}

export function selectPatchSet(name, closeModalAfter = false) {
  if (!name) return;
  const diffModal = document.getElementById('diffModal');
  if (diffModal && diffModal.classList.contains('open') && pendingDiffAction && pendingDiffAction.patchSetName === name) {
    if (closeModalAfter) pendingDiffAction.closePatchSetAfter = true;
    return;
  }
  const hasDiffs = computeYamlDiffs().length > 0;
  if (hasDiffs) {
    openDiffModal({
      patchSetName: name,
      closePatchSetAfter: closeModalAfter,
      run: (_didSave, action) => executeSelectPatchSet(name, Boolean(action && action.closePatchSetAfter)),
    });
    return;
  }
  if (name === state.activePatchSetName) {
    if (closeModalAfter) {
      const modal = document.getElementById('patchSetModal');
      if (modal && modal.classList.contains('open')) {
        closePatchSetModal();
      }
    }
    return;
  }
  executeSelectPatchSet(name, closeModalAfter);
}

export function createNewPatchSet() {
  commitRenamePatchSet();
  state.pendingFocusNewPatchSet = true;
  resetYamlBaseline(state.chuckState);
  send('createPatchSet', {});
}

export function onPatchSetNameKeydown(e) {
  e.stopPropagation();
  if (e.key === 'Enter') {
    e.preventDefault();
    commitRenamePatchSet();
    e.target.blur();
  } else if (e.key === 'Escape') {
    e.preventDefault();
    e.target.value = state.activePatchSetName || 'Default';
    e.target.blur();
  }
}

export function commitRenamePatchSet() {
  const input = document.getElementById('patchSetNameInput');
  if (!input) return;
  const newName = input.value.trim().replace(/[\/\\:*?"<>|]/g, '');
  const oldName = state.activePatchSetName;
  if (!newName || !oldName || newName === oldName) {
    input.value = oldName || 'Default';
    return;
  }
  const existing = state.patchSetsState.patchSets || [];
  if (existing.some(s => s.toLowerCase() === newName.toLowerCase() && s !== oldName)) {
    input.value = oldName;
    return;
  }
  state.activePatchSetName = newName;
  if (state.chuckState) state.chuckState.patchSetName = newName;
  if (state.baselineState) state.baselineState.patchSetName = newName;
  const idx = existing.indexOf(oldName);
  if (idx >= 0) existing[idx] = newName;
  if (state.patchSetsState.defaultPatchSet === oldName) {
    state.patchSetsState.defaultPatchSet = newName;
  }
  syncPatchSetButton();
  renderPatchSetList(true);
  send('renamePatchSet', { oldName, newName });
}

function setDefaultPatchSet(name) {
  if (!name) return;
  state.patchSetsState.defaultPatchSet = name;
  if (state.chuckState) state.chuckState.defaultPatchSetName = name;
  renderPatchSetList(false);
  send('setDefaultPatchSet', { name });
}

function promptDeletePatchSet(name) {
  if (!name) return;
  blurActiveElement();
  state.pendingDeletePatchSetName = name;
  const targetEl = document.getElementById('deletePatchSetTargetName');
  if (targetEl) targetEl.textContent = '"' + name + '"';
  const modal = document.getElementById('deletePatchSetModal');
  if (modal) {
    modal.classList.add('open');
    const inner = modal.querySelector('.modal');
    if (inner) inner.focus();
  }
}

export function closeDeletePatchSetModal() {
  state.pendingDeletePatchSetName = null;
  const modal = document.getElementById('deletePatchSetModal');
  blurInside(modal);
  if (modal) modal.classList.remove('open');
  const patchSetModal = document.getElementById('patchSetModal');
  if (patchSetModal && patchSetModal.classList.contains('open')) {
    const inner = patchSetModal.querySelector('.modal');
    if (inner) inner.focus();
  }
}

export function confirmDeletePatchSet() {
  const name = state.pendingDeletePatchSetName;
  closeDeletePatchSetModal();
  if (!name) return;
  if (name === state.activePatchSetName) {
    beginPatchSetLoad();
  }
  send('deletePatchSet', { name });
}

// ─── Diff Modal ───────────────────────────────────────────────────────────────
export function openDiffModal(pending = null) {
  if (computeYamlDiffs().length === 0) return;
  blurActiveElement();
  pendingDiffAction = typeof pending === 'function' ? { run: pending } : pending;
  renderDiffModal();
  const modal = document.getElementById('diffModal');
  if (modal) modal.classList.add('open');
  const focusBtn = document.getElementById(pendingDiffAction ? 'btnDiffSave' : 'btnDiffClose');
  if (focusBtn) focusBtn.focus();
}

export function closeDiffModal() {
  const modal = document.getElementById('diffModal');
  blurInside(modal);
  if (modal) modal.classList.remove('open');
  const action = pendingDiffAction;
  pendingDiffAction = null;
  if (action && typeof action.run === 'function') {
    action.run(false, action);
  }
}

export function saveDiffModal() {
  doSave();
  const modal = document.getElementById('diffModal');
  blurInside(modal);
  if (modal) modal.classList.remove('open');
  const action = pendingDiffAction;
  pendingDiffAction = null;
  if (action && typeof action.run === 'function') {
    setTimeout(() => action.run(true, action), 60);
  }
}

export function renderDiffModal() {
  const tbody = document.getElementById('diffTableBody');
  if (!tbody) return;
  const diffs = computeYamlDiffs();
  if (diffs.length === 0) {
    tbody.innerHTML = '<tr><td colspan="5" style="text-align:center;color:var(--text-dim);padding:18px;">No unsaved changes</td></tr>';
    return;
  }
  tbody.innerHTML = diffs.map(d => {
    let deviceHtml = '<span class="diff-dev-none">—</span>';
    if (d.devIndex != null) {
      const color = DEVICE_COLORS[(d.devIndex - 1) % DEVICE_COLORS.length];
      deviceHtml = '<span class="diff-dev-cell">'
        + '<span class="diff-dev-badge" style="background:' + color + '22;border-color:' + color + '66;color:' + color + '">'
        + esc(d.devIndex)
        + '</span>'
        + '<span>' + esc(d.synthName || '') + '</span>'
        + '</span>';
    }
    const channelHtml = d.channel != null
      ? '<td class="cell-mono">' + esc(d.channel) + '</td>'
      : '<td><span class="diff-dev-none">—</span></td>';
    return '<tr>'
      + '<td>' + deviceHtml + '</td>'
      + channelHtml
      + '<td>' + esc(d.field) + '</td>'
      + '<td class="diff-val-old">' + esc(d.oldValue) + '</td>'
      + '<td class="diff-val-new">' + esc(d.newValue) + '</td>'
      + '</tr>';
  }).join('');
}

// ─── Audio Output Device Modal ────────────────────────────────────────────────
function findMatchingAudioDeviceIdx(devices, name, uid) {
  if (!Array.isArray(devices) || devices.length === 0) return -1;
  if (uid) {
    const byUid = devices.findIndex(d => d && d.uid === uid);
    if (byUid >= 0) return byUid;
  }
  if (name) {
    const lower = name.toLowerCase();
    const byName = devices.findIndex(d => d && d.name && d.name.toLowerCase() === lower);
    if (byName >= 0) return byName;
  }
  return -1;
}

export function syncAudioOutputTooltip() {
  const btn = document.getElementById('btnAudioOutput');
  if (!btn) return;
  const ao = state.audioOutputState;
  const activeName = ao.currentDevice || ao.preferredDevice;
  btn.setAttribute(
    'data-tooltip',
    activeName ? ('Arturia audio output: ' + activeName) : 'Arturia audio output device'
  );
}

export function openAudioOutputModal() {
  state.audioOutputState.loading = true;
  state.audioOutputState.error = null;
  send('getAudioOutputDevices');
  renderAudioOutputList();
  const dialog = document.getElementById('audioOutputModal');
  if (dialog && !dialog.open) {
    dialog.showModal();
  }
}

export function closeAudioOutputModal() {
  const dialog = document.getElementById('audioOutputModal');
  if (dialog && dialog.open) {
    dialog.close();
  }
}

export function onAudioOutputDevices(data) {
  const ao = state.audioOutputState;
  ao.loading = false;
  if (!data || typeof data !== 'object') {
    ao.error = 'Failed to load audio output devices.';
  } else {
    ao.error = data.ok === false ? (data.error || 'Failed to load audio output devices.') : null;
    ao.devices = Array.isArray(data.devices) ? data.devices : [];
    ao.currentDevice = data.currentDevice || '';
    ao.currentDeviceUid = data.currentDeviceUid || '';
    ao.preferredDevice = data.preferredDevice || '';
    ao.preferredDeviceUid = data.preferredDeviceUid || '';
    ao.hasSavedPreference = Boolean(data.hasSavedPreference);
  }

  let nextIdx = -1;
  if (ao.hasSavedPreference) {
    nextIdx = findMatchingAudioDeviceIdx(ao.devices, ao.preferredDevice, ao.preferredDeviceUid);
  }
  if (nextIdx < 0) {
    nextIdx = ao.devices.findIndex(d => d && d.isCurrent);
  }
  if (nextIdx < 0 && ao.devices.length > 0) {
    nextIdx = 0;
  }
  ao.selectedIdx = nextIdx;

  syncAudioOutputTooltip();
  const dialog = document.getElementById('audioOutputModal');
  if (dialog && dialog.open) {
    renderAudioOutputList();
  }
}

export function renderAudioOutputList() {
  const container = document.getElementById('audioOutputListContainer');
  const noteEl = document.getElementById('audioOutputStatusNote');
  const confirmBtn = document.getElementById('btnAudioOutputConfirm');
  const ao = state.audioOutputState;
  if (!container) return;

  if (noteEl) {
    const hasConnectedMatch = findMatchingAudioDeviceIdx(
      ao.devices,
      ao.preferredDevice,
      ao.preferredDeviceUid
    ) >= 0;
    if (!ao.loading && !ao.error && ao.hasSavedPreference && ao.preferredDevice && !hasConnectedMatch) {
      noteEl.textContent = 'Saved device "' + ao.preferredDevice + '" is not currently connected. Currently using "' + (ao.currentDevice || 'System Default') + '".';
      noteEl.hidden = false;
    } else {
      noteEl.textContent = '';
      noteEl.hidden = true;
    }
  }

  container.innerHTML = '';
  container.removeAttribute('aria-activedescendant');

  if (ao.loading) {
    const div = document.createElement('div');
    div.className = 'audio-device-empty';
    div.textContent = 'Loading audio output devices…';
    container.appendChild(div);
    if (confirmBtn) confirmBtn.disabled = true;
    return;
  }

  if (ao.error) {
    const div = document.createElement('div');
    div.className = 'audio-device-empty';
    div.style.color = '#f87171';
    div.textContent = ao.error;
    container.appendChild(div);
    if (confirmBtn) confirmBtn.disabled = true;
    return;
  }

  if (!ao.devices || ao.devices.length === 0) {
    const div = document.createElement('div');
    div.className = 'audio-device-empty';
    div.textContent = 'No audio output devices found.';
    container.appendChild(div);
    if (confirmBtn) confirmBtn.disabled = true;
    return;
  }

  if (ao.selectedIdx < 0 || ao.selectedIdx >= ao.devices.length) {
    ao.selectedIdx = 0;
  }

  ao.devices.forEach((dev, idx) => {
    const isSelected = idx === ao.selectedIdx;
    const row = document.createElement('div');
    row.id = 'audio-output-opt-' + idx;
    row.className = 'song-item audio-device-item' + (isSelected ? ' selected' : '');
    row.setAttribute('role', 'option');
    row.setAttribute('aria-selected', isSelected ? 'true' : 'false');

    const nameSpan = document.createElement('span');
    nameSpan.className = 'audio-device-name';
    nameSpan.textContent = dev.name || 'Unknown Device';

    const metaSpan = document.createElement('span');
    metaSpan.className = 'audio-device-meta';

    if (dev.channels != null) {
      const chSpan = document.createElement('span');
      chSpan.textContent = dev.channels + ' ch';
      metaSpan.appendChild(chSpan);
    }

    if (dev.isDefault) {
      const defBadge = document.createElement('span');
      defBadge.className = 'audio-device-default-badge';
      defBadge.textContent = 'System Default';
      metaSpan.appendChild(defBadge);
    }

    if (dev.isCurrent) {
      const dot = document.createElement('span');
      dot.className = 'audio-device-active-dot';
      dot.title = 'Currently active output device';
      dot.textContent = '●';
      metaSpan.appendChild(dot);
    }

    row.appendChild(nameSpan);
    row.appendChild(metaSpan);

    row.addEventListener('click', () => {
      ao.selectedIdx = idx;
      Array.from(container.children).forEach((el, i) => {
        const sel = i === idx;
        el.classList.toggle('selected', sel);
        el.setAttribute('aria-selected', sel ? 'true' : 'false');
      });
      container.setAttribute('aria-activedescendant', row.id);
    });
    row.addEventListener('dblclick', () => {
      ao.selectedIdx = idx;
      confirmAudioOutputModal(dev);
    });

    container.appendChild(row);
  });

  if (ao.selectedIdx >= 0) {
    const selectedEl = container.children[ao.selectedIdx];
    if (selectedEl) {
      container.setAttribute('aria-activedescendant', selectedEl.id);
      selectedEl.scrollIntoView({ block: 'nearest' });
    }
  }
  if (confirmBtn) confirmBtn.disabled = false;
}

export function moveAudioOutputSelection(delta) {
  const ao = state.audioOutputState;
  if (!ao.devices || ao.devices.length === 0) return;
  const cur = ao.selectedIdx >= 0 ? ao.selectedIdx : 0;
  ao.selectedIdx = Math.max(0, Math.min(ao.devices.length - 1, cur + delta));
  renderAudioOutputList();
}

export function confirmAudioOutputModal(explicitDevice = null) {
  const ao = state.audioOutputState;
  const target = explicitDevice || (ao.selectedIdx >= 0 ? ao.devices[ao.selectedIdx] : null);
  if (!target || !target.name) return;
  ao.preferredDevice = target.name;
  ao.preferredDeviceUid = target.uid || '';
  ao.hasSavedPreference = true;
  syncAudioOutputTooltip();
  send('setAudioOutputDevice', { name: target.name, uid: target.uid || '' });
  closeAudioOutputModal();
}

export function initModals() {
  const songSearch = document.getElementById('songSearchInput');
  if (songSearch) songSearch.addEventListener('input', renderSongList);

  const presetModal = document.getElementById('presetModal');
  if (presetModal) {
    presetModal.addEventListener('click', (e) => {
      if (e.target === presetModal) cancelPresetModal();
    });
  }
  const catSelect = document.getElementById('presetCategorySelect');
  if (catSelect) {
    catSelect.addEventListener('change', (e) => onPresetCategoryChange(e.target.value));
  }
  const presetSearch = document.getElementById('presetSearchInput');
  if (presetSearch) {
    presetSearch.addEventListener('input', () => renderPresetList());
  }
  const presetVolSlider = document.getElementById('presetVolumeSlider');
  if (presetVolSlider) {
    presetVolSlider.addEventListener('input', (e) => {
      const ms = state.presetModalState;
      if (!ms) return;
      const val = Math.max(0, Math.min(127, parseInt(e.target.value, 10) || 0));
      state.isDragging = true;
      e.target.style.setProperty('--pct', Math.round((val / 127) * 100) + '%');
      const valEl = document.getElementById('presetVolumeValue');
      if (valEl) valEl.textContent = String(val);
      const tableLabel = document.getElementById('val-' + ms.devIdx + '-volume');
      if (tableLabel && !tableLabel.querySelector('input')) tableLabel.textContent = val;
      const tableSlider = document.getElementById('slider-' + ms.devIdx + '-volume');
      if (tableSlider) {
        tableSlider.value = val;
        tableSlider.style.setProperty('--pct', Math.round((val / 127) * 100) + '%');
      }
      if (state.chuckState && Array.isArray(state.chuckState.devices)) {
        const dev = state.chuckState.devices.find(d => d && d.index === ms.devIdx);
        if (dev) dev.volume = val;
      }
      syncPatchSetButton();
      send('setParam', { devIdx: ms.devIdx, param: 'volume', value: val });
      clearTimeout(presetVolSliderTimer);
      presetVolSliderTimer = setTimeout(() => { state.isDragging = false; }, 500);
    });
  }

  const patchSetModal = document.getElementById('patchSetModal');
  if (patchSetModal) {
    patchSetModal.addEventListener('mousedown', (e) => {
      if (e.target === patchSetModal) closePatchSetModal();
    });
  }
  const patchSetInput = document.getElementById('patchSetNameInput');
  if (patchSetInput) {
    patchSetInput.addEventListener('keydown', onPatchSetNameKeydown);
    patchSetInput.addEventListener('blur', commitRenamePatchSet);
  }
  const patchSetListContainer = document.getElementById('patchSetListContainer');
  if (patchSetListContainer) {
    patchSetListContainer.addEventListener('click', (e) => {
      if (e.target.closest('.patchset-item-actions')) return;
      const row = e.target.closest('.patchset-item');
      const setName = row && row.dataset.patchSet;
      if (setName) selectPatchSet(setName, e.detail >= 2);
    });
    patchSetListContainer.addEventListener('dblclick', (e) => {
      if (e.target.closest('.patchset-item-actions')) return;
      const row = e.target.closest('.patchset-item');
      const setName = row && row.dataset.patchSet;
      if (setName) selectPatchSet(setName, true);
    });
  }

  const deleteModal = document.getElementById('deletePatchSetModal');
  if (deleteModal) {
    deleteModal.addEventListener('click', (e) => {
      if (e.target === deleteModal) closeDeletePatchSetModal();
    });
  }

  const warningModal = document.getElementById('warningModal');
  if (warningModal) {
    warningModal.addEventListener('click', (e) => {
      if (e.target === warningModal) closeWarningModal();
    });
  }

  const diffModal = document.getElementById('diffModal');
  if (diffModal) {
    diffModal.addEventListener('click', (e) => {
      if (e.target === diffModal) closeDiffModal();
    });
  }

  const audioOutputModal = document.getElementById('audioOutputModal');
  if (audioOutputModal) {
    audioOutputModal.addEventListener('close', () => {
      audioOutputModal.returnValue = '';
    });
    if (!('closedBy' in HTMLDialogElement.prototype)) {
      const isOutsideDialog = (e) => {
        const r = audioOutputModal.getBoundingClientRect();
        return e.clientX < r.left || e.clientX > r.right || e.clientY < r.top || e.clientY > r.bottom;
      };
      let pressedOutside = false;
      audioOutputModal.addEventListener('pointerdown', (e) => {
        pressedOutside = isOutsideDialog(e);
      });
      audioOutputModal.addEventListener('pointerup', (e) => {
        if (pressedOutside && isOutsideDialog(e)) audioOutputModal.close();
        pressedOutside = false;
      });
    }
  }

  const waitingSynthsModal = document.getElementById('waitingSynthsModal');
  if (waitingSynthsModal) {
    waitingSynthsModal.addEventListener('close', () => {
      waitingSynthsModal.returnValue = '';
      state.pendingPlayWhenReady = false;
      state.pendingRecordWhenReady = false;
    });
    if (!('closedBy' in HTMLDialogElement.prototype)) {
      const isOutsideDialog = (e) => {
        const r = waitingSynthsModal.getBoundingClientRect();
        return e.clientX < r.left || e.clientX > r.right || e.clientY < r.top || e.clientY > r.bottom;
      };
      let pressedOutside = false;
      waitingSynthsModal.addEventListener('pointerdown', (e) => {
        pressedOutside = isOutsideDialog(e);
      });
      waitingSynthsModal.addEventListener('pointerup', (e) => {
        if (pressedOutside && isOutsideDialog(e)) waitingSynthsModal.close();
        pressedOutside = false;
      });
    }
  }
}

// ─── Record Mode Modals ───────────────────────────────────────────────────────
export function openRecordLoopWarning(message) {
  const dlg = document.getElementById('recordLoopWarningModal');
  const body = document.getElementById('recordLoopWarningBody');
  if (!dlg) return;
  if (body) body.textContent = message || 'This song may loop continuously. Press Shift+R to stop recording manually.';
  if (!dlg.open) dlg.showModal();
}

export function closeRecordLoopWarning() {
  const dlg = document.getElementById('recordLoopWarningModal');
  if (dlg && dlg.open) dlg.close();
}

function formatBytes(bytes) {
  const b = Number(bytes) || 0;
  if (b < 1024) return `${b} B`;
  if (b < 1024 * 1024) return `${(b / 1024).toFixed(1)} KB`;
  return `${(b / (1024 * 1024)).toFixed(1)} MB`;
}

function formatDuration(sec) {
  const total = Math.max(0, Math.round(Number(sec) || 0));
  const m = Math.floor(total / 60);
  const s = total % 60;
  return `${m}:${String(s).padStart(2, '0')}`;
}

export function openRecordResult(result) {
  const dlg = document.getElementById('recordResultModal');
  const titleEl = document.getElementById('recordResultTitle');
  const msgEl = document.getElementById('recordResultMessage');
  const metaEl = document.getElementById('recordResultMeta');
  const revealBtn = document.getElementById('btnRecordReveal');
  const playBtn = document.getElementById('btnRecordPlay');
  const closeBtn = document.getElementById('btnRecordResultClose');
  if (!dlg) return;

  if (result && result.ok) {
    state.lastRecordResultPath = result.outputPath || null;
    if (titleEl) {
      titleEl.textContent = 'Recording Saved';
      titleEl.style.color = '';
    }
    if (msgEl) {
      msgEl.textContent = 'Your video and audio recording has been saved as an MP4.';
    }
    if (metaEl) {
      const dims = result.width && result.height ? `${result.width}×${result.height}` : '—';
      metaEl.innerHTML = ''
        + '<span class="meta-label">File</span><span class="meta-val">' + esc(result.relativePath || result.fileName || '—') + '</span>'
        + '<span class="meta-label">Duration</span><span class="meta-val">' + esc(formatDuration(result.durationSec)) + '</span>'
        + '<span class="meta-label">Size</span><span class="meta-val">' + esc(formatBytes(result.fileSize)) + '</span>'
        + '<span class="meta-label">Video</span><span class="meta-val">' + esc(dims) + ' (H.264)</span>'
        + '<span class="meta-label">Audio</span><span class="meta-val">' + esc(result.audioDevice || 'USB Audio CODEC') + '</span>';
      metaEl.hidden = false;
    }
    if (revealBtn) revealBtn.hidden = false;
    if (playBtn) playBtn.hidden = false;
    if (closeBtn) closeBtn.textContent = 'Done';
  } else {
    state.lastRecordResultPath = null;
    const err = (result && result.error) || {};
    if (titleEl) {
      titleEl.textContent = 'Recording Failed';
      titleEl.style.color = '#f87171';
    }
    if (msgEl) {
      msgEl.textContent = err.message || 'An unexpected error occurred while recording.';
    }
    if (metaEl) {
      metaEl.hidden = true;
      metaEl.innerHTML = '';
    }
    if (revealBtn) revealBtn.hidden = true;
    if (playBtn) playBtn.hidden = true;
    if (closeBtn) closeBtn.textContent = 'Close';
  }

  if (!dlg.open) dlg.showModal();
}

export function closeRecordResult() {
  const dlg = document.getElementById('recordResultModal');
  if (dlg && dlg.open) dlg.close();
}
