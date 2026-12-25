import {
  registerUiCallbacks,
  connect,
  send,
  togglePlayPause,
  cancelPendingPlay,
  toggleRecord,
  startRecordingNow,
  state,
  doRestart,
  doSave,
} from './state.js';
import {
  clearNotes,
  clearDrumCache,
  onNoteOn,
  onNoteOff,
  onAllNotesOff,
  onBeat,
  onTempoUpdate as onRollTempoUpdate,
  initScrollCanvas,
  toggleScrollMode,
  toggleScrollFullscreen,
} from './piano-roll.js';
import {
  setGraphVisible,
  toggleGraphWindow,
  fitGraph,
  updateGraph,
  flashTransition,
  initFragmentGraph,
} from './fragment-graph.js';
import {
  render,
  syncTempoSlider,
  onTempoUpdate as onTableTempoUpdate,
  resetTempoScale,
  editTempoInline,
  registerDeviceModalCallbacks,
  initDevicesEvents,
  onDeviceNoteOn,
  onDeviceNoteOff,
  onDeviceAllNotesOff,
  clearDeviceNotes,
} from './devices-table.js';
import {
  openShutdown,
  closeShutdown,
  confirmShutdown,
  openWarningModal,
  closeWarningModal,
  openSongModal,
  closeSongModal,
  confirmOpenSong,
  renderSongList,
  openPresetModal,
  cancelPresetModal,
  confirmPresetModal,
  togglePresetSolo,
  syncPresetModalControls,
  openPatchSetModal,
  closePatchSetModal,
  renderPatchSetList,
  createNewPatchSet,
  closeDeletePatchSetModal,
  confirmDeletePatchSet,
  openDiffModal,
  closeDiffModal,
  saveDiffModal,
  renderDiffModal,
  openAudioOutputModal,
  closeAudioOutputModal,
  confirmAudioOutputModal,
  onAudioOutputDevices,
  openWaitingSynthsModal,
  updateWaitingSynthsModal,
  closeWaitingSynthsModal,
  openRecordLoopWarning,
  closeRecordLoopWarning,
  openRecordResult,
  closeRecordResult,
  initModals,
} from './modals.js';
import {
  openUniversalPresetModal,
  cancelUniversalPresetModal,
  confirmUniversalPresetModal,
  toggleUniversalPresetSolo,
  syncUniversalPresetControls,
  initUniversalPresetModal,
} from './universal-preset-modal.js';
import { initKeyboard } from './keyboard.js';
import {
  openSequenceModal,
  closeSequenceModal,
  renderSequenceList,
  createNewSequence,
  donePickingFragments,
  startPickingFromEmpty,
  saveSequenceEditor,
  cancelSequenceEditor,
  closeSequenceEditor,
  onSequenceSaveResult,
  closeDeleteSequenceModal,
  confirmDeleteSequence,
  initSequencerModals,
} from './sequencer-modal.js';
import {
  initSynthUi,
  onSynthUiStatus,
  toggleSynthUiAudio,
  popoutSynthUi,
  closeSynthUi,
} from './synth-ui.js';
import {
  initDeviceContextMenu,
  refreshDeviceContextMenu,
  closeDeviceContextMenu,
  initLogoContextMenu,
  closeLogoContextMenu,
} from './device-context-menu.js';

registerUiCallbacks({
  render: () => {
    render();
    refreshDeviceContextMenu();
  },
  updateGraph,
  clearNotes: () => {
    clearNotes();
    clearDeviceNotes();
  },
  clearDrumCache,
  onNoteOn: (dev, note, vel, beat, durBeats) => {
    onNoteOn(dev, note, vel, beat, durBeats);
    onDeviceNoteOn(dev, note);
  },
  onNoteOff: (dev, note, beat) => {
    onNoteOff(dev, note, beat);
    onDeviceNoteOff(dev, note);
  },
  onAllNotesOff: (dev) => {
    onAllNotesOff(dev);
    onDeviceAllNotesOff(dev);
  },
  onBeat,
  onTempoUpdate: (effectiveBpm, baseBpm, tempoScale) => {
    onTableTempoUpdate(effectiveBpm, baseBpm, tempoScale);
    onRollTempoUpdate(effectiveBpm);
  },
  flashTransition,
  renderSongList,
  renderPatchSetList,
  renderSequenceList,
  onSequenceSaveResult,
  closeSequenceEditor,
  renderDiffModal,
  syncTempoSlider,
  onSynthUiStatus,
  closeSynthUi: () => {
    closeDeviceContextMenu();
    closeSynthUi();
  },
  onAudioOutputDevices,
  onMidiKeyboards: () => {
    refreshDeviceContextMenu();
    render();
  },
  syncPresetModalControls,
  syncUniversalPresetControls,
  openWaitingSynthsModal,
  updateWaitingSynthsModal,
  closeWaitingSynthsModal,
  openRecordLoopWarning,
  openRecordResult,
});

registerDeviceModalCallbacks({
  openPresetModal,
  openUniversalPresetModal,
  openWarningModal,
});

const ACTIONS = {
  openSongModal: () => openSongModal(),
  closeSongModal: () => closeSongModal(),
  confirmOpenSong: () => confirmOpenSong(),
  send: (el) => send(el.dataset.cmd),
  toggleGraphWindow: () => toggleGraphWindow(),
  fitGraph: () => fitGraph(),
  doSave: () => doSave(),
  doRestart: () => doRestart(),
  togglePlayPause: () => togglePlayPause(),
  toggleRecord: () => toggleRecord(),
  cancelRecordLoopWarning: () => closeRecordLoopWarning(),
  confirmRecordLoopWarning: () => {
    closeRecordLoopWarning();
    setTimeout(() => startRecordingNow(), 120);
  },
  revealRecording: () => {
    if (state.lastRecordResultPath) send('revealRecording', { path: state.lastRecordResultPath });
  },
  openRecording: () => {
    if (state.lastRecordResultPath) send('openRecording', { path: state.lastRecordResultPath });
  },
  closeRecordResult: () => closeRecordResult(),
  cancelWaitingSynths: () => cancelPendingPlay(),
  editTempoInline: (el) => editTempoInline(el),
  resetTempoScale: () => resetTempoScale(),
  openPatchSetModal: () => openPatchSetModal(),
  closePatchSetModal: () => closePatchSetModal(),
  createNewPatchSet: () => createNewPatchSet(),
  openSequenceModal: () => openSequenceModal(),
  closeSequenceModal: () => closeSequenceModal(),
  createNewSequence: () => createNewSequence(),
  donePickingFragments: () => donePickingFragments(),
  startPickingFromEmpty: () => startPickingFromEmpty(),
  saveSequenceEditor: () => saveSequenceEditor(),
  cancelSequenceEditor: () => cancelSequenceEditor(),
  closeDeleteSequenceModal: () => closeDeleteSequenceModal(),
  confirmDeleteSequence: () => confirmDeleteSequence(),
  openShutdown: () => {
    closeLogoContextMenu({ restoreFocus: false });
    openShutdown();
  },
  closeShutdown: () => closeShutdown(),
  confirmShutdown: () => confirmShutdown(),
  cancelPresetModal: () => cancelPresetModal(),
  confirmPresetModal: () => confirmPresetModal(),
  togglePresetSolo: () => togglePresetSolo(),
  closeDeletePatchSetModal: () => closeDeletePatchSetModal(),
  confirmDeletePatchSet: () => confirmDeletePatchSet(),
  closeWarningModal: () => closeWarningModal(),
  openDiffModal: () => openDiffModal(),
  closeDiffModal: () => closeDiffModal(),
  saveDiffModal: () => saveDiffModal(),
  toggleSynthUiAudio: () => toggleSynthUiAudio(),
  popoutSynthUi: () => popoutSynthUi(),
  closeSynthUi: () => closeSynthUi(),
  openAudioOutputModal: () => openAudioOutputModal(),
  closeAudioOutputModal: () => closeAudioOutputModal(),
  confirmAudioOutputModal: () => confirmAudioOutputModal(),
  cancelUniversalPresetModal: () => cancelUniversalPresetModal(),
  confirmUniversalPresetModal: () => confirmUniversalPresetModal(),
  toggleUniversalPresetSolo: () => toggleUniversalPresetSolo(),
  toggleScrollMode: () => toggleScrollMode(),
  toggleScrollFullscreen: () => toggleScrollFullscreen(),
};

document.addEventListener('click', (e) => {
  const el = e.target.closest('[data-action]');
  if (!el || el.closest('#devicesWrap')) return;
  const handler = ACTIONS[el.dataset.action];
  if (handler) handler(el, e);
});

function initHeaderCentering() {
  const header = document.querySelector('header');
  if (!header) return;
  const playbackEl = header.querySelector(':scope > .header-playback');
  const commandsEl = header.querySelector(':scope > .header-commands');
  if (!playbackEl || !commandsEl) return;

  const children = Array.from(header.children);
  const pIdx = children.indexOf(playbackEl);
  const cIdx = children.indexOf(commandsEl);
  if (pIdx < 0 || cIdx <= pIdx) return;

  const leftEls = children.slice(0, pIdx);
  const midEls = children.slice(pIdx, cIdx);
  let lastOffset = null;

  const syncHeaderCentering = () => {
    const style = getComputedStyle(header);
    const padL = parseFloat(style.paddingLeft) || 0;
    const padR = parseFloat(style.paddingRight) || 0;
    const gap = parseFloat(style.columnGap) || 0;
    const W = header.clientWidth - padL - padR;

    const sumWidth = (els) => els.reduce((s, el) => s + el.getBoundingClientRect().width, 0)
      + Math.max(0, els.length - 1) * gap;

    const L = sumWidth(leftEls);
    const M = sumWidth(midEls);
    const R = commandsEl.getBoundingClientRect().width;
    const playbackW = playbackEl.getBoundingClientRect().width;
    const idealLeft = (W - M) / 2;

    let offset = 0;
    if (L + gap + M + gap + R <= W - 1) {
      const minLeft = L + gap;
      const maxLeft = W - R - gap - M;
      const targetLeft = Math.max(minLeft, Math.min(idealLeft, maxLeft));
      offset = Math.max(0, Math.floor(targetLeft - minLeft));
    } else if (L + gap + M <= W - 1) {
      const minLeft = L + gap;
      const maxLeft = W - M;
      const targetLeft = Math.max(minLeft, Math.min(idealLeft, maxLeft));
      offset = Math.max(0, Math.floor(targetLeft - minLeft));
    } else if (L <= W - 1 && L + gap + playbackW > W && M + gap + R <= W - 1) {
      const maxLeft = W - R - gap - M;
      offset = Math.max(0, Math.floor(Math.min(idealLeft, maxLeft)));
    } else if (L <= W - 1 && L + gap + playbackW > W && M <= W - 1) {
      offset = Math.max(0, Math.floor(idealLeft));
    }

    if (offset !== lastOffset) {
      lastOffset = offset;
      playbackEl.style.setProperty('--playback-offset', `${offset}px`);
    }
  };

  if (typeof ResizeObserver !== 'undefined') {
    const ro = new ResizeObserver(syncHeaderCentering);
    ro.observe(header);
    for (const child of children) ro.observe(child);
  }
  window.addEventListener('resize', syncHeaderCentering);
  if (document.fonts && document.fonts.ready) {
    document.fonts.ready.then(syncHeaderCentering);
  }
  syncHeaderCentering();
}

initDevicesEvents();
initDeviceContextMenu();
initLogoContextMenu();
initModals();
initSequencerModals();
initUniversalPresetModal();
initKeyboard();
initHeaderCentering();
initScrollCanvas();
initFragmentGraph();
initSynthUi();
connect();
setGraphVisible(true);
