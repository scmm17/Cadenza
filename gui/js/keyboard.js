import {
  state,
  send,
  togglePlayPause,
  toggleRecord,
  doRestart,
  doSave,
} from './state.js';
import {
  closeWarningModal,
  confirmDeletePatchSet,
  closeDeletePatchSetModal,
  closePatchSetModal,
  confirmShutdown,
  closeShutdown,
  confirmPresetModal,
  cancelPresetModal,
  movePresetSelection,
  confirmOpenSong,
  closeSongModal,
  renderSongList,
  openShutdown,
  openSongModal,
  closeDiffModal,
  saveDiffModal,
  confirmAudioOutputModal,
  moveAudioOutputSelection,
} from './modals.js';
import {
  confirmUniversalPresetModal,
  moveUniversalPresetSelection,
} from './universal-preset-modal.js';
import { toggleGraphWindow } from './fragment-graph.js';
import {
  isSequenceEditorOpen,
  isDraggingSequenceItem,
  donePickingFragments,
  cancelSequenceEditor,
  confirmDeleteSequence,
} from './sequencer-modal.js';
import { selectDeviceForSynthUi } from './synth-ui.js';
import { isScrollFullscreen, setScrollFullscreen } from './piano-roll.js';
import { isDeviceContextMenuOpen, isLogoContextMenuOpen } from './device-context-menu.js';

const NON_TEXT_INPUT_TYPES = new Set([
  'range',
  'button',
  'checkbox',
  'radio',
  'submit',
  'reset',
  'color',
  'file',
  'image',
  'hidden',
]);

export function isTextEntryElement(el) {
  if (!el || typeof el !== 'object') return false;
  if (el.isContentEditable) return true;
  const tag = el.tagName ? String(el.tagName).toUpperCase() : '';
  if (tag === 'TEXTAREA') return true;
  if (tag === 'INPUT') {
    const type = String(el.type || 'text').toLowerCase();
    return !NON_TEXT_INPUT_TYPES.has(type);
  }
  return false;
}

function blurActiveSelect() {
  const el = document.activeElement;
  if (el && el.tagName === 'SELECT' && typeof el.blur === 'function') {
    el.blur();
  }
}

export function initKeyboard() {
  document.addEventListener('keydown', e => {
    if (e.isComposing || e.keyCode === 229) return;
    const isTextEntry = isTextEntryElement(e.target);
    const k = e.key;

    const isWarningModalOpen = document.getElementById('warningModal').classList.contains('open');
    const isDiffModalOpen = document.getElementById('diffModal').classList.contains('open');
    const isShutdownOpen = document.getElementById('shutdownModal').classList.contains('open');
    const isOpenModalOpen = document.getElementById('openModal').classList.contains('open');
    const isPresetModalOpen = document.getElementById('presetModal').classList.contains('open');
    const isPatchSetModalOpen = document.getElementById('patchSetModal').classList.contains('open');
    const isDeletePatchSetModalOpen = document.getElementById('deletePatchSetModal').classList.contains('open');
    const audioOutputModal = document.getElementById('audioOutputModal');
    const isAudioOutputModalOpen = Boolean(audioOutputModal && audioOutputModal.open);
    const universalPresetModal = document.getElementById('universalPresetModal');
    const isUniversalPresetModalOpen = Boolean(universalPresetModal && universalPresetModal.open);
    const sequenceModal = document.getElementById('sequenceModal');
    const isSequenceModalOpen = Boolean(sequenceModal && sequenceModal.open);
    const deleteSequenceModal = document.getElementById('deleteSequenceModal');
    const isDeleteSequenceModalOpen = Boolean(deleteSequenceModal && deleteSequenceModal.open);
    const isSequenceEditorModalOpen = isSequenceEditorOpen();
    const waitingSynthsModal = document.getElementById('waitingSynthsModal');
    const isWaitingSynthsModalOpen = Boolean(waitingSynthsModal && waitingSynthsModal.open);
    const recordLoopWarningModal = document.getElementById('recordLoopWarningModal');
    const isRecordLoopWarningOpen = Boolean(recordLoopWarningModal && recordLoopWarningModal.open);
    const recordResultModal = document.getElementById('recordResultModal');
    const isRecordResultOpen = Boolean(recordResultModal && recordResultModal.open);

    if (isDeviceContextMenuOpen() || isLogoContextMenuOpen()) {
      return;
    }

    if (isWaitingSynthsModalOpen || isRecordLoopWarningOpen || isRecordResultOpen) {
      return;
    }

    if (isUniversalPresetModalOpen) {
      if (k === 'Escape') {
        return; // Let native <dialog> handle Escape dismissal
      }
      if (k === 'ArrowDown' || k === 'ArrowUp' || k === 'PageDown' || k === 'PageUp') {
        if (
          e.target &&
          (e.target.id === 'universalPresetCategorySelect' ||
            e.target.id === 'universalPresetVolumeSlider')
        ) {
          return;
        }
        e.preventDefault();
        const delta =
          k === 'ArrowDown' ? 1 :
          k === 'ArrowUp' ? -1 :
          k === 'PageDown' ? 10 : -10;
        moveUniversalPresetSelection(delta);
        return;
      }
      if (k === 'Enter') {
        if (
          document.activeElement &&
          (document.activeElement.id === 'btnUniversalPresetCancel' ||
            document.activeElement.id === 'btnUniversalPresetSolo' ||
            document.activeElement.id === 'universalPresetCategorySelect')
        ) {
          return;
        }
        e.preventDefault();
        confirmUniversalPresetModal();
        return;
      }
      return;
    }

    if (isAudioOutputModalOpen) {
      if (k === 'Escape') {
        return; // Let native <dialog> handle Escape dismissal
      }
      if (k === 'ArrowDown') {
        e.preventDefault();
        moveAudioOutputSelection(1);
        return;
      }
      if (k === 'ArrowUp') {
        e.preventDefault();
        moveAudioOutputSelection(-1);
        return;
      }
      if (k === 'Enter') {
        if (document.activeElement && document.activeElement.id === 'btnAudioOutputCancel') {
          return;
        }
        e.preventDefault();
        confirmAudioOutputModal();
        return;
      }
      return;
    }

    if (isDeleteSequenceModalOpen) {
      if (k === 'Escape') {
        return; // Let native <dialog> handle Escape dismissal
      }
      if (k === 'Enter') {
        if (document.activeElement && document.activeElement.dataset && document.activeElement.dataset.action === 'closeDeleteSequenceModal') {
          return;
        }
        e.preventDefault();
        confirmDeleteSequence();
      }
      return;
    }

    if (isSequenceModalOpen) {
      if (k === 'Escape') {
        return; // Let native <dialog> handle Escape dismissal
      }
      return;
    }

    if (isSequenceEditorModalOpen) {
      if (k === 'Escape') {
        e.preventDefault();
        if (isDraggingSequenceItem()) {
          return;
        }
        if (state.fragmentPicker) {
          donePickingFragments();
        } else {
          cancelSequenceEditor();
        }
      }
      return;
    }

    if (isWarningModalOpen) {
      if (k === 'Enter' || k === 'Escape' || k === ' ') {
        e.preventDefault();
        closeWarningModal();
      }
      return;
    }

    if (isDiffModalOpen) {
      if (k === 'Escape') {
        e.preventDefault();
        closeDiffModal();
      } else if (k === 'Enter' || k === ' ') {
        e.preventDefault();
        if (document.activeElement && document.activeElement.id === 'btnDiffSave') {
          saveDiffModal();
        } else {
          closeDiffModal();
        }
      }
      return;
    }

    if (isDeletePatchSetModalOpen) {
      if (k === 'Enter') { e.preventDefault(); confirmDeletePatchSet(); return; }
      if (k === 'Escape') { e.preventDefault(); closeDeletePatchSetModal(); return; }
      return;
    }

    if (isPatchSetModalOpen) {
      if (isTextEntry) return;
      if (k === 'Escape') { e.preventDefault(); closePatchSetModal(); return; }
      return;
    }

    if (isShutdownOpen) {
      if (k === 'Enter') { e.preventDefault(); confirmShutdown(); return; }
      if (k === 'Escape') { e.preventDefault(); closeShutdown(); return; }
      return;
    }

    if (isPresetModalOpen) {
      if (k === 'Enter') {
        if (
          document.activeElement &&
          (document.activeElement.id === 'btnPresetCancel' ||
            document.activeElement.id === 'btnPresetSolo' ||
            document.activeElement.id === 'presetCategorySelect')
        ) {
          return;
        }
        e.preventDefault();
        confirmPresetModal();
        return;
      }
      if (k === 'Escape') { e.preventDefault(); cancelPresetModal(); return; }
      if (k === 'ArrowDown' || k === 'ArrowUp') {
        if (
          e.target &&
          (e.target.id === 'presetCategorySelect' ||
            e.target.id === 'presetVolumeSlider')
        ) {
          return;
        }
        e.preventDefault();
        movePresetSelection(k === 'ArrowDown' ? 1 : -1);
        return;
      }
      return;
    }

    if (isOpenModalOpen) {
      if (k === 'Enter') { e.preventDefault(); confirmOpenSong(); return; }
      if (k === 'Escape') { e.preventDefault(); closeSongModal(); return; }
      if (k === 'ArrowDown') {
        e.preventDefault();
        const filteredLength = document.getElementById('songListContainer').children.length;
        state.selectedSongIdx = Math.min(filteredLength - 1, state.selectedSongIdx + 1);
        renderSongList();
        return;
      }
      if (k === 'ArrowUp') {
        e.preventDefault();
        state.selectedSongIdx = Math.max(0, state.selectedSongIdx - 1);
        renderSongList();
        return;
      }
      return;
    }

    if (isTextEntry) return;
    if (e.ctrlKey || e.altKey || e.metaKey) return;

    if (k === 'Escape') {
      if (isScrollFullscreen()) {
        e.preventDefault();
        setScrollFullscreen(false);
        return;
      }
      if (document.activeElement && document.activeElement.tagName === 'SELECT') {
        e.preventDefault();
        document.activeElement.blur();
        return;
      }
    }

    if (k === ' ' || k === 'p') {
      e.preventDefault();
      if (
        document.activeElement &&
        (document.activeElement.tagName === 'BUTTON' || document.activeElement.tagName === 'SELECT')
      ) {
        document.activeElement.blur();
      }
      togglePlayPause();
      return;
    }

    if (k >= '1' && k <= '8') {
      e.preventDefault();
      blurActiveSelect();
      const devIdx = parseInt(k, 10);
      send('device', devIdx);
      selectDeviceForSynthUi(devIdx);
      return;
    }

    switch (k) {
      case 'r': e.preventDefault(); blurActiveSelect(); doRestart(); break;
      case 'R': e.preventDefault(); blurActiveSelect(); toggleRecord(); break;
      case 'g': e.preventDefault(); blurActiveSelect(); send('golden'); break;
      case 'a': e.preventDefault(); blurActiveSelect(); send('allMode'); break;
      case 'w': e.preventDefault(); blurActiveSelect(); doSave(); break;
      case 'q': e.preventDefault(); blurActiveSelect(); openShutdown(); break;
      case 'o': e.preventDefault(); blurActiveSelect(); openSongModal(); break;
      case 'e': e.preventDefault(); blurActiveSelect(); send('editSong'); break;
      case 'f': e.preventDefault(); blurActiveSelect(); toggleGraphWindow(); break;
    }
  });
}
