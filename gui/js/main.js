import {
  registerUiCallbacks,
  connect,
  send,
  togglePlayPause,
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
  toggleNotationTheme,
  toggleScrollFullscreen,
} from './piano-roll.js';
import {
  setGraphVisible,
  toggleGraphWindow,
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
  onNoteOn: (dev, note, vel, beat) => {
    onNoteOn(dev, note, vel, beat);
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
  doSave: () => doSave(),
  doRestart: () => doRestart(),
  togglePlayPause: () => togglePlayPause(),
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
  openShutdown: () => openShutdown(),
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
  toggleNotationTheme: () => toggleNotationTheme(),
  toggleScrollFullscreen: () => toggleScrollFullscreen(),
};

document.addEventListener('click', (e) => {
  const el = e.target.closest('[data-action]');
  if (!el || el.closest('#devicesWrap')) return;
  const handler = ACTIONS[el.dataset.action];
  if (handler) handler(el, e);
});

initDevicesEvents();
initDeviceContextMenu();
initModals();
initSequencerModals();
initUniversalPresetModal();
initKeyboard();
initScrollCanvas();
initFragmentGraph();
initSynthUi();
connect();
setGraphVisible(true);
