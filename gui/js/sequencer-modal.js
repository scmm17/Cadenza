import {
  state,
  esc,
  send,
  syncSequenceButton,
  getInitialFragmentName,
} from './state.js';
import { setGraphPickingMode, updateGraph } from './fragment-graph.js';
import { openWarningModal } from './modals.js';

const SUPPORTS_POPOVER = Object.hasOwn(HTMLElement.prototype, 'popover');
const SUPPORTS_MOVE_BEFORE = Object.hasOwn(Element.prototype, 'moveBefore');
const REDUCED_MOTION_QUERY = window.matchMedia('(prefers-reduced-motion: reduce)');

let nextUid = 1;
let editorDraft = null;
let dragState = null;
let kbGrabState = null;
let liveAnnounceTimer = null;

function seqModalEl() { return document.getElementById('sequenceModal'); }
function editorModalEl() { return document.getElementById('sequenceEditorModal'); }
function editorListEl() { return document.getElementById('sequenceEditorList'); }
function deleteModalEl() { return document.getElementById('deleteSequenceModal'); }

export function isSequenceEditorOpen() {
  const el = editorModalEl();
  if (!el) return false;
  if (SUPPORTS_POPOVER) {
    try { return el.matches(':popover-open'); } catch (_) { return false; }
  }
  return el.open || el.classList.contains('is-open');
}

export function isDraggingSequenceItem() {
  return Boolean(dragState);
}

function sanitizeSequenceName(raw) {
  return String(raw == null ? '' : raw).trim().replace(/[\/\\:*?"<>|]/g, '');
}

function isRandomName(name) {
  return String(name || '').trim().toLowerCase() === 'random';
}

function announceEditor(message) {
  const live = document.getElementById('sequenceEditorLive');
  if (!live) return;
  clearTimeout(liveAnnounceTimer);
  live.textContent = '';
  liveAnnounceTimer = setTimeout(() => {
    live.textContent = message;
  }, 60);
}

function setEditorError(message) {
  const errEl = document.getElementById('sequenceEditorError');
  if (!errEl) return;
  if (message) {
    errEl.textContent = message;
    errEl.hidden = false;
  } else {
    errEl.textContent = '';
    errEl.hidden = true;
  }
}

function positionSequenceEditorModal() {
  const dlg = editorModalEl();
  if (!dlg || !isSequenceEditorOpen()) return;

  const header = document.querySelector('header');
  const graphWin = document.getElementById('graphWindow');
  const graphVisible = graphWin && getComputedStyle(graphWin).display !== 'none';
  const headerBottom = header ? header.getBoundingClientRect().bottom : 84;
  const top = Math.max(16, Math.round(headerBottom + 16));
  const availRight = graphVisible
    ? Math.max(360, Math.round(graphWin.getBoundingClientRect().left - 16))
    : Math.max(360, window.innerWidth - 16);

  const width = Math.min(440, Math.max(300, availRight - 16));
  const left = Math.max(16, Math.round((availRight - width) / 2));
  const maxHeight = Math.max(260, window.innerHeight - top - 16);

  dlg.style.left = left + 'px';
  dlg.style.top = top + 'px';
  dlg.style.width = width + 'px';
  dlg.style.maxHeight = maxHeight + 'px';
}

function updatePickingUi() {
  const banner = document.getElementById('sequencePickingBanner');
  const statusEl = document.getElementById('sequencePickingStatus');
  const listEl = editorListEl();

  const mode = editorDraft ? editorDraft.pickingMode : null;
  if (!mode) {
    state.fragmentPicker = null;
    if (banner) banner.hidden = true;
    setGraphPickingMode(false);
  } else if (mode === 'append') {
    if (banner) banner.hidden = false;
    if (statusEl) statusEl.textContent = 'Click fragments in the Fragment Graph to append them';
    setGraphPickingMode(true, 'Fragment Graph — Pick Fragments');
    state.fragmentPicker = {
      mode: 'append',
      onPick: (fragName) => appendPickedFragment(fragName),
    };
  } else if (mode === 'insertAfter') {
    const targetItem = editorDraft.items.find((it) => it.uid === editorDraft.insertAfterUid);
    const targetLabel = targetItem ? targetItem.name : 'selected item';
    if (banner) banner.hidden = false;
    if (statusEl) statusEl.textContent = `Click a fragment to insert after "${targetLabel}"`;
    setGraphPickingMode(true, `Pick Fragment after "${targetLabel}"`);
    state.fragmentPicker = {
      mode: 'insertAfter',
      onPick: (fragName) => insertPickedFragmentAfter(editorDraft.insertAfterUid, fragName),
    };
  }

  if (listEl) {
    Array.from(listEl.children).forEach((row) => {
      const isInsertTarget = Boolean(
        editorDraft && editorDraft.pickingMode === 'insertAfter' && row.dataset.uid === String(editorDraft.insertAfterUid)
      );
      const btn = row.querySelector('.seq-insert-btn');
      if (btn) {
        btn.classList.toggle('is-picking-target', isInsertTarget);
        btn.setAttribute('aria-pressed', isInsertTarget ? 'true' : 'false');
      }
    });
  }
}

export function enterPickingMode(mode = 'append', insertAfterUid = null) {
  if (!editorDraft) return;
  if (!state.chuckGraph || state.chuckGraph.length === 0) {
    openWarningModal('This song has no fragments to pick.');
    return;
  }
  editorDraft.pickingMode = mode;
  editorDraft.insertAfterUid = mode === 'insertAfter' ? insertAfterUid : null;
  setEditorError('');
  updatePickingUi();
  positionSequenceEditorModal();
}

export function donePickingFragments() {
  if (!editorDraft) {
    state.fragmentPicker = null;
    setGraphPickingMode(false);
    return;
  }
  editorDraft.pickingMode = null;
  editorDraft.insertAfterUid = null;
  updatePickingUi();
}

export function startPickingFromEmpty() {
  enterPickingMode('append');
}

function appendPickedFragment(fragName) {
  if (!editorDraft || !fragName) return;
  const item = { uid: nextUid++, name: fragName };
  editorDraft.items.push(item);
  setEditorError('');
  renderSequenceEditorList(item.uid);
  announceEditor(`Added ${fragName} at position ${editorDraft.items.length}`);
}

function insertPickedFragmentAfter(targetUid, fragName) {
  if (!editorDraft || !fragName) return;
  const idx = editorDraft.items.findIndex((it) => it.uid === targetUid);
  const insertIdx = idx >= 0 ? idx + 1 : editorDraft.items.length;
  const item = { uid: nextUid++, name: fragName };
  editorDraft.items.splice(insertIdx, 0, item);
  editorDraft.pickingMode = null;
  editorDraft.insertAfterUid = null;
  setEditorError('');
  renderSequenceEditorList(item.uid);
  updatePickingUi();
  announceEditor(`Inserted ${fragName} at position ${insertIdx + 1}`);
}

// ─── Song Sequencer List Modal ────────────────────────────────────────────────
export function openSequenceModal() {
  send('getSequences', { songName: state.chuckState ? state.chuckState.songName : '' });
  const modal = seqModalEl();
  if (modal && !modal.open) {
    modal.showModal();
  }
  renderSequenceList(true);
}

export function closeSequenceModal() {
  commitRenameSequence();
  const modal = seqModalEl();
  if (modal && modal.open) {
    modal.close();
  }
}

export function renderSequenceList(syncInput = false) {
  const container = document.getElementById('sequenceListContainer');
  if (!container) return;

  const list = Array.isArray(state.sequencesState.sequences)
    ? state.sequencesState.sequences.slice().sort((a, b) => a.name.toLowerCase().localeCompare(b.name.toLowerCase()))
    : [];
  const defaultName = state.sequencesState.defaultSequence || 'Random';
  const currentName = state.activeSequenceName || defaultName || 'Random';

  const input = document.getElementById('sequenceNameInput');
  if (input) {
    const isRandom = isRandomName(currentName);
    input.disabled = isRandom;
    input.title = isRandom
      ? '"Random" uses the song\'s default random fragment transitions and cannot be renamed'
      : 'Edit current sequence name';
    if (syncInput || document.activeElement !== input) {
      input.value = currentName;
    }
  }

  container.innerHTML = '';

  const buildRow = (seqName, fragCount, isRandom) => {
    const isSelected = seqName === currentName;
    const isDefault = seqName === defaultName;

    const row = document.createElement('div');
    row.className = 'song-item patchset-item' + (isSelected ? ' selected' : '');
    row.dataset.sequence = seqName;
    row.dataset.isRandom = isRandom ? '1' : '0';

    const nameSpan = document.createElement('span');
    nameSpan.className = 'patchset-item-name';
    nameSpan.textContent = seqName;

    const actions = document.createElement('div');
    actions.className = 'patchset-item-actions';

    if (!isRandom) {
      const countSpan = document.createElement('span');
      countSpan.className = 'sequence-count-badge';
      countSpan.textContent = `${fragCount}`;
      countSpan.title = `${fragCount} ${fragCount === 1 ? 'fragment' : 'fragments'}`;
      actions.appendChild(countSpan);

      const editBtn = document.createElement('button');
      editBtn.type = 'button';
      editBtn.className = 'patchset-action-btn sequence-edit-btn';
      editBtn.title = 'Edit sequence';
      editBtn.setAttribute('aria-label', `Edit sequence ${seqName}`);
      editBtn.textContent = '✎';
      editBtn.addEventListener('click', (e) => {
        e.stopPropagation();
        openSequenceEditorForExisting(seqName);
      });
      actions.appendChild(editBtn);
    }

    const checkBtn = document.createElement('button');
    checkBtn.type = 'button';
    checkBtn.className = 'patchset-action-btn patchset-check-btn' + (isDefault ? ' is-default' : '');
    checkBtn.title = isDefault ? 'Default sequence' : 'Set as default sequence';
    checkBtn.setAttribute('aria-label', isDefault ? `${seqName} is default sequence` : `Set ${seqName} as default sequence`);
    checkBtn.textContent = '✓';
    checkBtn.addEventListener('click', (e) => {
      e.stopPropagation();
      setDefaultSequence(seqName);
    });
    actions.appendChild(checkBtn);

    if (!isRandom) {
      const delBtn = document.createElement('button');
      delBtn.type = 'button';
      delBtn.className = 'patchset-action-btn patchset-delete-btn';
      delBtn.title = 'Delete sequence';
      delBtn.setAttribute('aria-label', `Delete sequence ${seqName}`);
      delBtn.textContent = '✕';
      delBtn.addEventListener('click', (e) => {
        e.stopPropagation();
        promptDeleteSequence(seqName);
      });
      actions.appendChild(delBtn);
    }

    row.appendChild(nameSpan);
    row.appendChild(actions);
    container.appendChild(row);
  };

  buildRow('Random', 0, true);
  list.forEach((seq) => {
    if (!seq || !seq.name || isRandomName(seq.name)) return;
    const count = Array.isArray(seq.fragments) ? seq.fragments.length : 0;
    buildRow(seq.name, count, false);
  });
}

export function selectSequence(name, closeAfter = false) {
  const target = (!name || isRandomName(name)) ? 'Random' : name;
  state.activeSequenceName = target;
  if (state.chuckState) {
    state.chuckState.sequenceName = target;
    if (state.isSongReset) {
      const initFrag = getInitialFragmentName();
      if (initFrag) {
        state.chuckState.fragmentName = initFrag;
        state.chuckState.repeatIndex = 1;
      }
    }
  }
  syncSequenceButton();
  renderSequenceList(true);
  updateGraph(false);
  send('selectSequence', { name: target });
  if (closeAfter) {
    closeSequenceModal();
  }
}

function generateNextSequenceName() {
  const existing = new Set(
    (state.sequencesState.sequences || []).map((s) => s.name.toLowerCase())
  );
  let idx = 1;
  while (existing.has(`sequence ${idx}`)) {
    idx++;
  }
  return `Sequence ${idx}`;
}

export function createNewSequence() {
  if (!state.chuckGraph || state.chuckGraph.length === 0) {
    openWarningModal('This song has no fragments to sequence.');
    return;
  }
  commitRenameSequence();
  const modal = seqModalEl();
  if (modal && modal.open) {
    modal.close();
  }
  openSequenceEditor({
    isNew: true,
    originalName: '',
    name: generateNextSequenceName(),
    fragments: [],
    startPicking: true,
  });
}

export function openSequenceEditorForExisting(seqName) {
  const entry = (state.sequencesState.sequences || []).find((s) => s && s.name === seqName);
  if (!entry) return;
  const modal = seqModalEl();
  if (modal && modal.open) {
    modal.close();
  }
  openSequenceEditor({
    isNew: false,
    originalName: entry.name,
    name: entry.name,
    fragments: Array.isArray(entry.fragments) ? entry.fragments.slice() : [],
    startPicking: false,
  });
}

export function onSequenceNameKeydown(e) {
  e.stopPropagation();
  if (e.key === 'Enter') {
    e.preventDefault();
    commitRenameSequence();
    e.target.blur();
  } else if (e.key === 'Escape') {
    e.preventDefault();
    e.target.value = state.activeSequenceName || 'Random';
    e.target.blur();
  }
}

export function commitRenameSequence() {
  const input = document.getElementById('sequenceNameInput');
  if (!input || input.disabled) return;
  const oldName = state.activeSequenceName;
  if (!oldName || isRandomName(oldName)) {
    input.value = 'Random';
    return;
  }
  const newName = sanitizeSequenceName(input.value);
  if (!newName || isRandomName(newName) || newName === oldName) {
    input.value = oldName;
    return;
  }
  const existing = state.sequencesState.sequences || [];
  if (existing.some((s) => s.name.toLowerCase() === newName.toLowerCase() && s.name !== oldName)) {
    input.value = oldName;
    return;
  }
  state.activeSequenceName = newName;
  if (state.chuckState) state.chuckState.sequenceName = newName;
  const entry = existing.find((s) => s.name === oldName);
  if (entry) entry.name = newName;
  if (state.sequencesState.defaultSequence === oldName) {
    state.sequencesState.defaultSequence = newName;
  }
  syncSequenceButton();
  renderSequenceList(true);
  send('renameSequence', { oldName, newName });
}

function setDefaultSequence(name) {
  const target = (!name || isRandomName(name)) ? 'Random' : name;
  state.sequencesState.defaultSequence = target;
  if (state.chuckState) state.chuckState.defaultSequenceName = target;
  renderSequenceList(false);
  send('setDefaultSequence', { name: target });
}

function promptDeleteSequence(name) {
  if (!name || isRandomName(name)) return;
  state.pendingDeleteSequenceName = name;
  const targetEl = document.getElementById('deleteSequenceTargetName');
  if (targetEl) targetEl.textContent = `"${name}"`;
  const modal = deleteModalEl();
  if (modal && !modal.open) {
    modal.showModal();
  }
}

export function closeDeleteSequenceModal() {
  state.pendingDeleteSequenceName = null;
  const modal = deleteModalEl();
  if (modal && modal.open) {
    modal.close();
  }
}

export function confirmDeleteSequence() {
  const name = state.pendingDeleteSequenceName;
  closeDeleteSequenceModal();
  if (!name || isRandomName(name)) return;
  send('deleteSequence', { name });
}

// ─── Sequence Editor Dialog (Non-modal top layer) ────────────────────────────
function openSequenceEditor({ isNew, originalName, name, fragments, startPicking }) {
  cleanupActiveInteractions();
  editorDraft = {
    isNew: Boolean(isNew),
    originalName: originalName || '',
    name: name || '',
    items: (fragments || []).map((f) => ({ uid: nextUid++, name: f })),
    pickingMode: null,
    insertAfterUid: null,
    saving: false,
  };

  const titleEl = document.getElementById('sequenceEditorTitle');
  if (titleEl) {
    titleEl.textContent = isNew ? '🔀 New Sequence' : '🔀 Edit Sequence';
  }
  const nameInput = document.getElementById('sequenceEditorNameInput');
  if (nameInput) {
    nameInput.value = editorDraft.name;
  }
  setEditorError('');
  renderSequenceEditorList();

  const dlg = editorModalEl();
  if (dlg) {
    if (SUPPORTS_POPOVER) {
      if (!isSequenceEditorOpen()) {
        try { dlg.showPopover(); } catch (_) {}
      }
    } else {
      if (!dlg.open) {
        try { dlg.show(); } catch (_) {}
      }
      dlg.classList.add('is-open');
    }
    positionSequenceEditorModal();
  }

  if (startPicking) {
    enterPickingMode('append');
    if (dlg) dlg.focus();
  } else {
    updatePickingUi();
    if (nameInput) {
      nameInput.focus();
      nameInput.select();
    }
  }
}

export function closeSequenceEditor() {
  cleanupActiveInteractions();
  state.fragmentPicker = null;
  setGraphPickingMode(false);
  editorDraft = null;
  const banner = document.getElementById('sequencePickingBanner');
  if (banner) banner.hidden = true;
  setEditorError('');

  const dlg = editorModalEl();
  if (dlg) {
    const active = document.activeElement;
    if (active && dlg.contains(active) && typeof active.blur === 'function') {
      active.blur();
    }
    if (SUPPORTS_POPOVER) {
      if (isSequenceEditorOpen()) {
        try { dlg.hidePopover(); } catch (_) {}
      }
    } else {
      dlg.classList.remove('is-open');
      if (dlg.open) {
        try { dlg.close(); } catch (_) {}
      }
    }
  }
}

export function cancelSequenceEditor() {
  closeSequenceEditor();
}

export function saveSequenceEditor() {
  if (!editorDraft || editorDraft.saving) return;
  const nameInput = document.getElementById('sequenceEditorNameInput');
  const rawName = nameInput ? nameInput.value : editorDraft.name;
  const name = sanitizeSequenceName(rawName);
  if (nameInput) nameInput.value = name;
  editorDraft.name = name;

  if (!name) {
    setEditorError('Please enter a sequence name.');
    if (nameInput) nameInput.focus();
    return;
  }
  if (isRandomName(name)) {
    setEditorError('"Random" is reserved for the default transition mode.');
    if (nameInput) nameInput.focus();
    return;
  }
  if (!editorDraft.items || editorDraft.items.length === 0) {
    setEditorError('Add at least one fragment to the sequence.');
    return;
  }

  const existing = state.sequencesState.sequences || [];
  const dup = existing.find(
    (s) => s.name.toLowerCase() === name.toLowerCase()
      && (!editorDraft.originalName || s.name.toLowerCase() !== editorDraft.originalName.toLowerCase())
  );
  if (dup) {
    setEditorError(`A sequence named "${dup.name}" already exists.`);
    if (nameInput) nameInput.focus();
    return;
  }

  donePickingFragments();
  editorDraft.saving = true;
  setEditorError('');

  const shouldActivate = editorDraft.isNew || editorDraft.originalName === state.activeSequenceName;
  send('saveSequence', {
    name,
    originalName: editorDraft.originalName,
    fragments: editorDraft.items.map((it) => it.name),
    activate: shouldActivate,
  });
}

export function onSequenceSaveResult(result) {
  if (!editorDraft) return;
  editorDraft.saving = false;
  if (result && result.ok) {
    closeSequenceEditor();
  } else {
    setEditorError((result && result.error) || 'Failed to save sequence.');
  }
}

function deleteSequenceItem(uid) {
  if (!editorDraft) return;
  const idx = editorDraft.items.findIndex((it) => it.uid === uid);
  if (idx < 0) return;
  const removed = editorDraft.items[idx];
  editorDraft.items.splice(idx, 1);
  if (editorDraft.pickingMode === 'insertAfter' && editorDraft.insertAfterUid === uid) {
    editorDraft.pickingMode = null;
    editorDraft.insertAfterUid = null;
    updatePickingUi();
  }
  renderSequenceEditorList();
  announceEditor(`Removed ${removed.name} from position ${idx + 1}`);
}

function toggleInsertAfterItem(uid) {
  if (!editorDraft) return;
  if (editorDraft.pickingMode === 'insertAfter' && editorDraft.insertAfterUid === uid) {
    donePickingFragments();
  } else {
    enterPickingMode('insertAfter', uid);
  }
}

function renderSequenceEditorList(flashUid = null) {
  const listEl = editorListEl();
  const emptyEl = document.getElementById('sequenceEditorEmpty');
  if (!listEl || !editorDraft) return;

  const items = editorDraft.items;
  listEl.innerHTML = '';
  listEl.hidden = items.length === 0;
  if (emptyEl) emptyEl.hidden = items.length > 0;

  items.forEach((item, idx) => {
    const row = document.createElement('div');
    row.className = 'seq-editor-item';
    if (flashUid !== null && item.uid === flashUid) {
      row.classList.add('seq-item-just-added');
    }
    row.setAttribute('role', 'listitem');
    row.dataset.uid = String(item.uid);

    const handle = document.createElement('button');
    handle.type = 'button';
    handle.className = 'seq-drag-handle';
    handle.setAttribute('aria-label', `Reorder ${item.name}, position ${idx + 1} of ${items.length}. Press Space to grab`);
    handle.setAttribute('aria-pressed', 'false');
    handle.title = 'Drag to reorder (or Space + Arrow keys)';
    handle.textContent = '⠿';

    const indexSpan = document.createElement('span');
    indexSpan.className = 'seq-item-index';
    indexSpan.textContent = String(idx + 1);

    const nameSpan = document.createElement('span');
    nameSpan.className = 'seq-item-name';
    nameSpan.textContent = item.name;

    const actions = document.createElement('div');
    actions.className = 'seq-item-actions';

    const insertBtn = document.createElement('button');
    insertBtn.type = 'button';
    insertBtn.className = 'patchset-action-btn seq-insert-btn';
    const isTarget = editorDraft.pickingMode === 'insertAfter' && editorDraft.insertAfterUid === item.uid;
    insertBtn.classList.toggle('is-picking-target', isTarget);
    insertBtn.setAttribute('aria-pressed', isTarget ? 'true' : 'false');
    insertBtn.title = 'Pick a single fragment to insert after this item';
    insertBtn.setAttribute('aria-label', `Insert fragment after ${item.name}`);
    insertBtn.textContent = '+';
    insertBtn.addEventListener('click', (e) => {
      e.stopPropagation();
      toggleInsertAfterItem(item.uid);
    });

    const delBtn = document.createElement('button');
    delBtn.type = 'button';
    delBtn.className = 'patchset-action-btn patchset-delete-btn';
    delBtn.title = 'Delete fragment';
    delBtn.setAttribute('aria-label', `Delete ${item.name}`);
    delBtn.textContent = '✕';
    delBtn.addEventListener('click', (e) => {
      e.stopPropagation();
      deleteSequenceItem(item.uid);
    });

    actions.appendChild(insertBtn);
    actions.appendChild(delBtn);

    row.appendChild(handle);
    row.appendChild(indexSpan);
    row.appendChild(nameSpan);
    row.appendChild(actions);
    listEl.appendChild(row);
  });

  if (flashUid !== null) {
    const addedRow = Array.from(listEl.children).find((el) => el.dataset.uid === String(flashUid));
    if (addedRow) {
      addedRow.scrollIntoView({ block: 'nearest', inline: 'nearest' });
    }
  }
}

function updateRowLabelsFromDom() {
  const listEl = editorListEl();
  if (!listEl || !editorDraft) return;
  const rows = Array.from(listEl.children);
  const byUid = new Map(editorDraft.items.map((it) => [String(it.uid), it]));
  const nextItems = [];
  rows.forEach((row, idx) => {
    const item = byUid.get(row.dataset.uid);
    if (!item) return;
    nextItems.push(item);
    const numEl = row.querySelector('.seq-item-index');
    if (numEl) numEl.textContent = String(idx + 1);
    const handle = row.querySelector('.seq-drag-handle');
    if (handle) {
      handle.setAttribute(
        'aria-label',
        `Reorder ${item.name}, position ${idx + 1} of ${rows.length}. Press Space to grab`
      );
    }
  });
  editorDraft.items = nextItems;
}

// ─── Accessible Drag & Drop + Keyboard Reordering ────────────────────────────
function moveDomNode(container, item, refNode) {
  if (SUPPORTS_MOVE_BEFORE) {
    container.moveBefore(item, refNode);
  } else if (refNode) {
    refNode.before(item);
  } else {
    container.append(item);
  }
}

function captureSiblingRects(container, excludeItem = null) {
  const map = new Map();
  for (const child of container.children) {
    if (child === excludeItem) continue;
    child.getAnimations().forEach((a) => a.finish());
    map.set(child, child.getBoundingClientRect());
  }
  return map;
}

function animateFlipRects(oldRects, container, releasedItem = null, releasedStartRect = null) {
  if (REDUCED_MOTION_QUERY.matches) return;
  for (const child of container.children) {
    if (child === releasedItem) continue;
    const oldR = oldRects.get(child);
    if (!oldR) continue;
    const newR = child.getBoundingClientRect();
    const dx = oldR.left - newR.left;
    const dy = oldR.top - newR.top;
    if (Math.abs(dx) < 0.5 && Math.abs(dy) < 0.5) continue;
    child.animate(
      [{ translate: `${dx}px ${dy}px` }, { translate: '0px 0px' }],
      { duration: 180, easing: 'cubic-bezier(0.2, 0.8, 0.2, 1)' }
    );
  }
  if (releasedItem && releasedStartRect) {
    releasedItem.getAnimations().forEach((a) => a.finish());
    const finalRect = releasedItem.getBoundingClientRect();
    const dx = releasedStartRect.left - finalRect.left;
    const dy = releasedStartRect.top - finalRect.top;
    if (Math.abs(dx) >= 0.5 || Math.abs(dy) >= 0.5) {
      releasedItem.classList.add('is-settling');
      const anim = releasedItem.animate(
        [{ translate: `${dx}px ${dy}px` }, { translate: '0px 0px' }],
        { duration: 180, easing: 'cubic-bezier(0.2, 0.8, 0.2, 1)' }
      );
      anim.addEventListener('finish', () => {
        if (!dragState || dragState.item !== releasedItem) {
          releasedItem.classList.remove('is-settling');
        }
      }, { once: true });
    }
  }
}

function computeDropRefNode(listEl, draggedItem, clientY) {
  const listRect = listEl.getBoundingClientRect();
  const clampedY = Math.max(listRect.top, Math.min(listRect.bottom, clientY));
  const yInContent = clampedY - listRect.top - listEl.clientTop + listEl.scrollTop;

  const siblings = Array.from(listEl.children);
  for (const sib of siblings) {
    const mid = sib.offsetTop + sib.offsetHeight / 2;
    if (yInContent < mid) {
      return sib;
    }
  }
  return null;
}

function updateDropMarker(listEl, draggedItem, refNode) {
  const isNoOp = refNode === draggedItem || refNode === draggedItem.nextElementSibling;
  if (isNoOp) {
    delete listEl.dataset.drop;
    listEl.style.removeProperty('--drop-x');
    listEl.style.removeProperty('--drop-y');
    listEl.style.removeProperty('--drop-w');
    listEl.style.removeProperty('--drop-h');
    return;
  }

  const listRect = listEl.getBoundingClientRect();
  const children = Array.from(listEl.children);
  let markerY;
  let refRect = null;

  if (refNode) {
    const idx = children.indexOf(refNode);
    const prev = idx > 0 ? children[idx - 1] : null;
    const nextR = refNode.getBoundingClientRect();
    refRect = nextR;
    if (prev) {
      const prevR = prev.getBoundingClientRect();
      markerY = (prevR.bottom + nextR.top) / 2;
    } else {
      markerY = nextR.top - 2;
    }
  } else if (children.length > 0) {
    const lastR = children[children.length - 1].getBoundingClientRect();
    refRect = lastR;
    markerY = lastR.bottom + 2;
  } else {
    return;
  }

  const clampedMarkerY = Math.max(listRect.top + 1, Math.min(listRect.bottom - 1, markerY));
  const x = refRect ? refRect.left : listRect.left + 8;
  const w = refRect ? refRect.width : Math.max(40, listRect.width - 16);

  listEl.dataset.drop = 'vertical';
  listEl.style.setProperty('--drop-x', `${Math.round(x)}px`);
  listEl.style.setProperty('--drop-y', `${Math.round(clampedMarkerY)}px`);
  listEl.style.setProperty('--drop-w', `${Math.round(w)}px`);
  listEl.style.setProperty('--drop-h', '2px');
}

function clearDropMarker(listEl) {
  if (!listEl) return;
  delete listEl.dataset.drop;
  listEl.style.removeProperty('--drop-x');
  listEl.style.removeProperty('--drop-y');
  listEl.style.removeProperty('--drop-w');
  listEl.style.removeProperty('--drop-h');
}

function updateDraggedTranslate(d) {
  if (!d) return;
  const scrollDelta = d.listEl.scrollTop - d.startScrollTop;
  const dy = (d.lastClientY - d.startClientY) + scrollDelta;
  d.item.style.translate = `0px ${dy}px`;
}

function startAutoScrollLoop(d) {
  let lastTs = performance.now();
  const tick = (now) => {
    if (!dragState || dragState !== d) return;
    const dt = Math.min(0.05, Math.max(0.001, (now - lastTs) / 1000));
    lastTs = now;

    const listRect = d.listEl.getBoundingClientRect();
    const zone = Math.min(d.item.offsetHeight || 36, listRect.height / 3);
    let speed = 0;

    if (d.lastClientY < listRect.top + zone) {
      const dist = (listRect.top + zone) - d.lastClientY;
      speed = -Math.min(540, (dist / Math.max(1, zone)) * 280);
    } else if (d.lastClientY > listRect.bottom - zone) {
      const dist = d.lastClientY - (listRect.bottom - zone);
      speed = Math.min(540, (dist / Math.max(1, zone)) * 280);
    }

    if (speed !== 0) {
      const prevScroll = d.listEl.scrollTop;
      d.listEl.scrollTop += speed * dt;
      if (d.listEl.scrollTop !== prevScroll) {
        updateDraggedTranslate(d);
        const refNode = computeDropRefNode(d.listEl, d.item, d.lastClientY);
        d.dropRefNode = refNode;
        updateDropMarker(d.listEl, d.item, refNode);
      }
    }

    d.rafId = requestAnimationFrame(tick);
  };
  d.rafId = requestAnimationFrame(tick);
}

function finishPointerDrag({ commit = true } = {}) {
  const d = dragState;
  if (!d) return;
  dragState = null;

  if (d.rafId) cancelAnimationFrame(d.rafId);
  document.documentElement.classList.remove('seq-dragging-active');
  clearDropMarker(d.listEl);

  const releasedRect = d.item.getBoundingClientRect();
  d.item.style.translate = '';
  d.item.classList.remove('is-dragging');

  if (commit) {
    const refNode = d.dropRefNode;
    const isNoOp = refNode === d.item || refNode === d.item.nextElementSibling;
    if (!isNoOp) {
      const oldRects = captureSiblingRects(d.listEl, d.item);
      moveDomNode(d.listEl, d.item, refNode);
      updateRowLabelsFromDom();
      d.item.scrollIntoView({ block: 'nearest', inline: 'nearest' });
      animateFlipRects(oldRects, d.listEl, d.item, releasedRect);
      const newIdx = Array.from(d.listEl.children).indexOf(d.item);
      const name = editorDraft && editorDraft.items[newIdx] ? editorDraft.items[newIdx].name : 'fragment';
      announceEditor(`Moved ${name} to position ${newIdx + 1} of ${d.listEl.children.length}`);
    } else {
      animateFlipRects(new Map(), d.listEl, d.item, releasedRect);
    }
  } else {
    d.item.scrollIntoView({ block: 'nearest', inline: 'nearest' });
    animateFlipRects(new Map(), d.listEl, d.item, releasedRect);
    announceEditor('Reorder cancelled');
  }

  try {
    if (d.handle.hasPointerCapture(d.pointerId)) {
      d.handle.releasePointerCapture(d.pointerId);
    }
  } catch (_) {}
}

function endKeyboardGrab({ commit = true } = {}) {
  const g = kbGrabState;
  if (!g) return;
  kbGrabState = null;

  g.ignoreBlur = true;
  if (!commit && g.originalNextSibling !== undefined) {
    const oldRects = captureSiblingRects(g.listEl);
    const ref = (g.originalNextSibling && g.originalNextSibling.parentNode === g.listEl)
      ? g.originalNextSibling
      : null;
    moveDomNode(g.listEl, g.item, ref);
    updateRowLabelsFromDom();
    g.item.scrollIntoView({ block: 'nearest', inline: 'nearest' });
    g.handle.focus({ preventScroll: true });
    animateFlipRects(oldRects, g.listEl);
    announceEditor('Reorder cancelled');
  }

  g.item.classList.remove('is-kb-grabbed');
  g.handle.setAttribute('aria-pressed', 'false');
  g.ignoreBlur = false;
}

function cleanupActiveInteractions() {
  if (dragState) {
    finishPointerDrag({ commit: false });
  }
  if (kbGrabState) {
    endKeyboardGrab({ commit: false });
  }
}

function initSequenceEditorDragAndDrop() {
  const listEl = editorListEl();
  if (!listEl) return;

  listEl.addEventListener('pointerdown', (e) => {
    if (e.button !== 0 || dragState) return;
    const handle = e.target.closest('.seq-drag-handle');
    if (!handle || !listEl.contains(handle)) return;
    const item = handle.closest('.seq-editor-item');
    if (!item || !listEl.contains(item)) return;

    if (kbGrabState) endKeyboardGrab({ commit: true });

    item.getAnimations().forEach((a) => a.finish());
    e.preventDefault();

    try { handle.setPointerCapture(e.pointerId); } catch (_) {}
    document.documentElement.classList.add('seq-dragging-active');
    item.classList.add('is-dragging');

    dragState = {
      pointerId: e.pointerId,
      handle,
      item,
      listEl,
      startClientY: e.clientY,
      lastClientY: e.clientY,
      startScrollTop: listEl.scrollTop,
      dropRefNode: item.nextElementSibling,
      rafId: null,
    };

    startAutoScrollLoop(dragState);
  });

  document.addEventListener('pointermove', (e) => {
    if (!dragState || e.pointerId !== dragState.pointerId) return;
    dragState.lastClientY = e.clientY;
    updateDraggedTranslate(dragState);
    const refNode = computeDropRefNode(dragState.listEl, dragState.item, e.clientY);
    dragState.dropRefNode = refNode;
    updateDropMarker(dragState.listEl, dragState.item, refNode);
  });

  document.addEventListener('pointerup', (e) => {
    if (!dragState || e.pointerId !== dragState.pointerId) return;
    finishPointerDrag({ commit: true });
  });

  document.addEventListener('pointercancel', (e) => {
    if (!dragState || e.pointerId !== dragState.pointerId) return;
    finishPointerDrag({ commit: false });
  });

  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' && dragState) {
      e.preventDefault();
      finishPointerDrag({ commit: false });
    }
  }, true);

  listEl.addEventListener('lostpointercapture', () => {
    if (!dragState) return;
    if (!dragState.handle.hasPointerCapture(dragState.pointerId)) {
      finishPointerDrag({ commit: true });
    }
  });

  listEl.addEventListener('focusin', (e) => {
    const item = e.target.closest('.seq-editor-item');
    if (!item || !e.target.matches(':focus-visible')) return;
    if (item.getAnimations().length > 0) return;
    item.scrollIntoView({ block: 'nearest', inline: 'nearest' });
  });

  listEl.addEventListener('focusout', (e) => {
    if (!kbGrabState || kbGrabState.ignoreBlur) return;
    if (e.target === kbGrabState.handle) {
      endKeyboardGrab({ commit: true });
    }
  });

  listEl.addEventListener('keydown', (e) => {
    const handle = e.target.closest('.seq-drag-handle');
    if (!handle || !listEl.contains(handle)) return;
    const item = handle.closest('.seq-editor-item');
    if (!item) return;

    if (e.key === ' ' || e.key === 'Enter') {
      e.preventDefault();
      e.stopPropagation();
      if (kbGrabState && kbGrabState.handle === handle) {
        const idx = Array.from(listEl.children).indexOf(item);
        const name = editorDraft && editorDraft.items[idx] ? editorDraft.items[idx].name : 'fragment';
        endKeyboardGrab({ commit: true });
        announceEditor(`Dropped ${name} at position ${idx + 1} of ${listEl.children.length}`);
      } else {
        if (kbGrabState) endKeyboardGrab({ commit: true });
        kbGrabState = {
          handle,
          item,
          listEl,
          originalNextSibling: item.nextElementSibling,
          ignoreBlur: false,
        };
        item.classList.add('is-kb-grabbed');
        handle.setAttribute('aria-pressed', 'true');
        const idx = Array.from(listEl.children).indexOf(item);
        const name = editorDraft && editorDraft.items[idx] ? editorDraft.items[idx].name : 'fragment';
        announceEditor(`Grabbed ${name} at position ${idx + 1} of ${listEl.children.length}. Use Up and Down arrows to move, Space to drop, Escape to cancel.`);
      }
      return;
    }

    if (!kbGrabState || kbGrabState.handle !== handle) return;

    if (e.key === 'Escape') {
      e.preventDefault();
      e.stopPropagation();
      endKeyboardGrab({ commit: false });
      return;
    }

    if (e.key === 'ArrowUp' || e.key === 'ArrowDown') {
      e.preventDefault();
      e.stopPropagation();
      const targetSibling = e.key === 'ArrowUp' ? item.previousElementSibling : item.nextElementSibling;
      if (!targetSibling) return;

      const oldRects = captureSiblingRects(listEl);
      kbGrabState.ignoreBlur = true;
      const refNode = e.key === 'ArrowUp' ? targetSibling : targetSibling.nextElementSibling;
      moveDomNode(listEl, item, refNode);
      updateRowLabelsFromDom();
      item.scrollIntoView({ block: 'nearest', inline: 'nearest' });
      handle.focus({ preventScroll: true });
      kbGrabState.ignoreBlur = false;
      animateFlipRects(oldRects, listEl);

      const newIdx = Array.from(listEl.children).indexOf(item);
      const name = editorDraft && editorDraft.items[newIdx] ? editorDraft.items[newIdx].name : 'fragment';
      announceEditor(`Moved ${name} ${e.key === 'ArrowUp' ? 'up' : 'down'} to position ${newIdx + 1} of ${listEl.children.length}`);
    }
  });
}

function attachClosedByAnyFallback(dialog, onOutsideClose) {
  if (!dialog || 'closedBy' in HTMLDialogElement.prototype) return;
  const isOutside = (e) => {
    const r = dialog.getBoundingClientRect();
    return e.clientX < r.left || e.clientX > r.right || e.clientY < r.top || e.clientY > r.bottom;
  };
  let pressedOutside = false;
  dialog.addEventListener('pointerdown', (e) => {
    pressedOutside = isOutside(e);
  });
  dialog.addEventListener('pointerup', (e) => {
    if (pressedOutside && isOutside(e)) onOutsideClose();
    pressedOutside = false;
  });
}

export function initSequencerModals() {
  const sequenceModal = seqModalEl();
  if (sequenceModal) {
    sequenceModal.addEventListener('close', () => {
      commitRenameSequence();
      sequenceModal.returnValue = '';
    });
    attachClosedByAnyFallback(sequenceModal, closeSequenceModal);
  }

  const seqInput = document.getElementById('sequenceNameInput');
  if (seqInput) {
    seqInput.addEventListener('keydown', onSequenceNameKeydown);
    seqInput.addEventListener('blur', commitRenameSequence);
  }

  const seqListContainer = document.getElementById('sequenceListContainer');
  if (seqListContainer) {
    seqListContainer.addEventListener('click', (e) => {
      if (e.target.closest('.patchset-item-actions')) return;
      const row = e.target.closest('.patchset-item');
      const seqName = row && row.dataset.sequence;
      if (seqName) {
        selectSequence(seqName, false);
      }
    });
    seqListContainer.addEventListener('dblclick', (e) => {
      if (e.target.closest('.patchset-item-actions')) return;
      const row = e.target.closest('.patchset-item');
      const seqName = row && row.dataset.sequence;
      if (!seqName) return;
      if (row.dataset.isRandom === '1' || isRandomName(seqName)) {
        selectSequence('Random', true);
      } else {
        openSequenceEditorForExisting(seqName);
      }
    });
  }

  const deleteModal = deleteModalEl();
  if (deleteModal) {
    deleteModal.addEventListener('close', () => {
      state.pendingDeleteSequenceName = null;
      deleteModal.returnValue = '';
    });
    attachClosedByAnyFallback(deleteModal, closeDeleteSequenceModal);
  }

  const editorNameInput = document.getElementById('sequenceEditorNameInput');
  if (editorNameInput) {
    editorNameInput.addEventListener('input', () => {
      if (editorDraft) {
        editorDraft.name = editorNameInput.value;
        setEditorError('');
      }
    });
    editorNameInput.addEventListener('keydown', (e) => {
      if (e.key === 'Enter') {
        e.preventDefault();
        saveSequenceEditor();
      }
    });
  }

  initSequenceEditorDragAndDrop();

  window.addEventListener('resize', () => {
    if (isSequenceEditorOpen()) {
      positionSequenceEditorModal();
    }
  });
}
