import { state, send, esc } from './state.js';
import { DEVICE_COLORS } from './piano-roll.js';
import { getSelectedSynthUiDevIdx, selectDeviceForSynthUi } from './synth-ui.js';

const GRAPH_WIDTH_KEY = 'cadenza.graphWidth';
const HOVER_DELAY_MS = 1000;
const HIDE_GRACE_MS = 160;
const SUPPORTS_POPOVER = Object.hasOwn(HTMLElement.prototype, 'popover');

let cy = null;
let graphSignature = '';
let cachedNormPos = new Map();
let relayoutTimer = null;

let hoverTimer = null;
let hideTimer = null;
let hoveredNodeId = null;
let focusHoverNodeId = null;
let shownNodeId = null;
let isPointerOverTooltip = false;

function mainRow() { return document.getElementById('mainRow'); }
function graphWin() { return document.getElementById('graphWindow'); }
function nodeTooltipEl() { return document.getElementById('graphNodeTooltip'); }

function blurActiveElement() {
  const el = document.activeElement;
  if (el && el !== document.body && typeof el.blur === 'function') {
    el.blur();
  }
}

function isTooltipOpen(tip) {
  if (!tip) return false;
  if (SUPPORTS_POPOVER) {
    try { return tip.matches(':popover-open'); } catch (_) { return false; }
  }
  return tip.classList.contains('is-open');
}

function hideNodeTooltip() {
  clearTimeout(hoverTimer);
  hoverTimer = null;
  clearTimeout(hideTimer);
  hideTimer = null;
  hoveredNodeId = null;
  shownNodeId = null;
  const tip = nodeTooltipEl();
  if (!tip) return;
  if (SUPPORTS_POPOVER) {
    if (isTooltipOpen(tip)) {
      try { tip.hidePopover(); } catch (_) {}
    }
  } else {
    tip.classList.remove('is-open');
  }
}

function renderTooltipContent(tip, fragName) {
  const frag = state.chuckGraph.find(f => f && f.name === fragName);
  const devices = (state.chuckState && Array.isArray(state.chuckState.devices))
    ? state.chuckState.devices
    : [];
  const devByIdx = new Map(devices.map(d => [d.index, d]));

  const hasList = frag && Array.isArray(frag.devices);
  const countLabel = hasList
    ? `${frag.devices.length} ${frag.devices.length === 1 ? 'device' : 'devices'}`
    : '';

  let bodyHtml = '';
  if (!hasList) {
    bodyHtml = '<div class="graph-tooltip-empty">Device list unavailable (reload song)</div>';
  } else if (frag.devices.length === 0) {
    bodyHtml = '<div class="graph-tooltip-empty">No devices used</div>';
  } else {
    const items = frag.devices.map((devIdx) => {
      const dev = devByIdx.get(devIdx);
      const color = DEVICE_COLORS[(devIdx - 1) % DEVICE_COLORS.length];
      const synth = dev && dev.uiName ? dev.uiName : '—';
      const patch = dev && dev.patchName ? dev.patchName : '—';
      return `<li class="graph-tooltip-item">
        <button type="button" class="graph-tooltip-item-btn" data-action="soloAndLoop" data-dev="${esc(devIdx)}" data-frag="${esc(fragName)}" title="Solo device ${esc(devIdx)} and loop ${esc(fragName)}">
          <span class="graph-tooltip-badge" style="color:${color};border-color:${color}66;background:${color}1f;">${esc(devIdx)}</span>
          <span class="graph-tooltip-synth">${esc(synth)}</span>
          <span class="graph-tooltip-patch">${esc(patch)}</span>
        </button>
      </li>`;
    }).join('');
    bodyHtml = `<ul class="graph-tooltip-list">${items}</ul>`;
  }

  let tempoHtml = '';
  if (frag && frag.tempo) {
    const scopeText = frag.tempoScope === 'final' ? ' (final pass)' : '';
    let scaledText = '';
    const sc = state.chuckState && Number(state.chuckState.tempoScale);
    if (Number.isFinite(sc) && Math.abs(sc - 1.0) >= 0.005
        && frag.tempoMin != null && frag.tempoMax != null) {
      const sMin = Math.round(Number(frag.tempoMin) * sc);
      const sMax = Math.round(Number(frag.tempoMax) * sc);
      scaledText = sMin === sMax ? ` → ${sMin} BPM` : ` → ${sMin}–${sMax} BPM`;
    }
    tempoHtml = `<div class="graph-tooltip-tempo">♩ ${esc(frag.tempo)}${esc(scopeText)}${esc(scaledText)}</div>`;
  }

  tip.innerHTML = `<div class="graph-tooltip-header">
    <span>${esc(fragName)}</span>
    ${countLabel ? `<span class="graph-tooltip-count">${esc(countLabel)}</span>` : ''}
  </div>${tempoHtml}${bodyHtml}`;
}

function getGraphCanvasLayer() {
  const canvas = document.getElementById('graphCanvas');
  if (!canvas) return null;
  return canvas.querySelector('canvas[data-id="layer2-node"]') || canvas;
}

function getNodeRenderedBox(node) {
  const pos = node.renderedPosition();
  const hw = node.renderedOuterWidth() / 2;
  const hh = node.renderedOuterHeight() / 2;
  return {
    x1: pos.x - hw,
    x2: pos.x + hw,
    y1: pos.y - hh,
    y2: pos.y + hh,
    cx: pos.x,
    cy: pos.y,
  };
}

function clientPointToCyRendered(clientX, clientY) {
  if (!cy || !graphVisible()) return null;
  const layer = getGraphCanvasLayer();
  if (!layer) return null;
  const rect = layer.getBoundingClientRect();
  if (rect.width <= 0 || rect.height <= 0) return null;
  const cyW = cy.width();
  const cyH = cy.height();
  const sx = cyW > 0 ? cyW / rect.width : 1;
  const sy = cyH > 0 ? cyH / rect.height : 1;
  const x = (clientX - rect.left) * sx;
  const y = (clientY - rect.top) * sy;
  const maxX = cyW > 0 ? cyW : rect.width;
  const maxY = cyH > 0 ? cyH : rect.height;
  if (x < 0 || y < 0 || x > maxX || y > maxY) return null;
  return { x, y };
}

function positionTooltip(tip, node) {
  const layer = getGraphCanvasLayer();
  if (!layer || !cy || !node || node.empty()) return;
  const rect = layer.getBoundingClientRect();
  if (rect.width <= 0 || rect.height <= 0) return;
  const cyW = cy.width();
  const cyH = cy.height();
  const invSx = cyW > 0 ? rect.width / cyW : 1;
  const invSy = cyH > 0 ? rect.height / cyH : 1;
  const bb = getNodeRenderedBox(node);
  const nodeLeft = rect.left + bb.x1 * invSx;
  const nodeRight = rect.left + bb.x2 * invSx;
  const nodeTop = rect.top + bb.y1 * invSy;
  const nodeBottom = rect.top + bb.y2 * invSy;
  const nodeCenterX = (nodeLeft + nodeRight) / 2;

  const tipRect = tip.getBoundingClientRect();
  const margin = 8;
  const gap = 6;

  let left = nodeCenterX - tipRect.width / 2;
  left = Math.max(margin, Math.min(window.innerWidth - tipRect.width - margin, left));

  let top = nodeTop - tipRect.height - gap;
  if (top < margin) {
    top = nodeBottom + gap;
  }
  top = Math.max(margin, Math.min(window.innerHeight - tipRect.height - margin, top));

  tip.style.left = `${Math.round(left)}px`;
  tip.style.top = `${Math.round(top)}px`;
}

function showNodeTooltip(node) {
  const tip = nodeTooltipEl();
  if (!tip || !node || node.empty() || !graphVisible()) return;
  const fragName = node.id();
  renderTooltipContent(tip, fragName);
  shownNodeId = fragName;
  if (SUPPORTS_POPOVER) {
    if (!isTooltipOpen(tip)) {
      try { tip.showPopover(); } catch (_) {}
    }
  } else {
    tip.classList.add('is-open');
  }
  positionTooltip(tip, node);
}

function scheduleHideTooltip() {
  clearTimeout(hideTimer);
  hideTimer = setTimeout(() => {
    hideTimer = null;
    if (!hoveredNodeId && !isPointerOverTooltip) {
      hideNodeTooltip();
    }
  }, HIDE_GRACE_MS);
}

export function graphVisible() {
  const row = mainRow();
  return row ? !row.classList.contains('graph-hidden') : false;
}

function clampGraphWidth(w) {
  return Math.min(Math.max(w, 180), Math.max(180, window.innerWidth - 420));
}

function setGraphWidth(w, persist) {
  const row = mainRow();
  if (!row) return;
  const clamped = clampGraphWidth(w);
  row.style.setProperty('--graph-w', clamped + 'px');
  if (persist) localStorage.setItem(GRAPH_WIDTH_KEY, String(Math.round(clamped)));
}

function syncMainRowHeight() {
  const row = mainRow();
  const h = document.querySelector('header');
  if (!h || !row) return;
  const headerBottom = h.getBoundingClientRect().bottom;
  const availHeight = Math.max(300, window.innerHeight - headerBottom - 44);
  row.style.height = availHeight + 'px';
}

export function setGraphVisible(on) {
  const row = mainRow();
  if (row) row.classList.toggle('graph-hidden', !on);
  const btn = document.getElementById('btnGraph');
  if (btn) btn.classList.toggle('active', on);
  if (on) updateGraph(true);
  else {
    focusHoverNodeId = null;
    hideNodeTooltip();
  }
}

export function toggleGraphWindow() {
  setGraphVisible(!graphVisible());
}

export function fitGraph() {
  if (cy && cy.nodes().length) {
    cy.resize();
    cy.fit(14);
  }
}

export function setGraphPickingMode(active, promptText = '') {
  const win = graphWin();
  const titleEl = document.getElementById('graphTitleText');
  if (active) {
    setGraphVisible(true);
    hideNodeTooltip();
  }
  if (win) {
    win.classList.toggle('picking-mode', Boolean(active));
  }
  if (titleEl) {
    titleEl.textContent = active
      ? (promptText || 'Fragment Graph — Click to Pick')
      : 'Fragment Graph';
  }
  applyGraphFocus();
}

function runGraphLayout(randomize) {
  if (!cy || cy.nodes().length === 0) return;
  const w = Math.max(180, cy.width());
  const h = Math.max(180, cy.height());
  const nodes = cy.nodes().toArray();
  const N = nodes.length;

  if (randomize || cachedNormPos.size !== N) {
    cy.layout({
      name: 'cose',
      animate: false,
      fit: false,
      randomize: true,
      boundingBox: { x1: 0, y1: 0, w, h },
      nodeRepulsion: () => 8000,
      idealEdgeLength: () => 80,
    }).run();

    cachedNormPos.clear();
    if (N === 1) {
      cachedNormPos.set(nodes[0].id(), { u: 0.5, v: 0.5 });
    } else {
      let cols = Math.round(Math.sqrt(N * (w / (h * 1.55))));
      if (N >= 4 && w >= 240) cols = Math.max(2, cols);
      if (N >= 15 && w >= 320) cols = Math.max(3, cols);
      cols = Math.max(1, Math.min(N, cols));
      const rows = Math.ceil(N / cols);

      const byY = nodes.slice().sort((a, b) => a.position('y') - b.position('y'));
      const basePerRow = Math.floor(N / rows);
      const extraRows = N % rows;
      let idx = 0;
      for (let r = 0; r < rows; r++) {
        const rowCols = basePerRow + (r < extraRows ? 1 : 0);
        const rowNodes = byY.slice(idx, idx + rowCols).sort((a, b) => a.position('x') - b.position('x'));
        idx += rowCols;
        const vBase = rows === 1 ? 0.5 : r / (rows - 1);
        const uStagger = (cols > 1 && rows > 1) ? ((r % 2 === 1 ? 1 : -1) * (0.12 / Math.max(1, cols - 1))) : 0;
        for (let c = 0; c < rowNodes.length; c++) {
          const uBase = rowCols === 1 ? 0.5 : c / (rowCols - 1);
          const vWave = (rowCols > 1 && rows > 1) ? ((c % 2 === 1 ? 1 : -1) * (0.10 / Math.max(1, rows - 1))) : 0;
          const u = Math.min(1, Math.max(0, uBase + uStagger));
          const v = Math.min(1, Math.max(0, vBase + vWave));
          cachedNormPos.set(rowNodes[c].id(), { u, v });
        }
      }
    }
  }

  cy.nodes().positions(n => {
    const p = cachedNormPos.get(n.id()) || { u: 0.5, v: 0.5 };
    return { x: p.u * w, y: p.v * h };
  });
  cy.fit(14);
}

function fmtProb(p) {
  return Math.round(p * 100) + '%';
}

function findNodeAtClientPoint(clientX, clientY) {
  const pt = clientPointToCyRendered(clientX, clientY);
  if (!pt) return null;

  let best = null;
  let bestZ = -Infinity;
  let bestOrder = -1;
  const nodes = cy.nodes();
  for (let i = 0; i < nodes.length; i++) {
    const n = nodes[i];
    const box = getNodeRenderedBox(n);
    if (pt.x >= box.x1 && pt.x <= box.x2 && pt.y >= box.y1 && pt.y <= box.y2) {
      const z = parseFloat(n.style('z-index')) || 0;
      if (z > bestZ || (z === bestZ && i > bestOrder)) {
        best = n;
        bestZ = z;
        bestOrder = i;
      }
    }
  }
  return best;
}

function handleHoveredNode(node) {
  const el = document.getElementById('graphCanvas');
  const nodeId = node && !node.empty() ? node.id() : null;
  if (el) el.style.cursor = nodeId ? 'pointer' : '';

  if (focusHoverNodeId !== nodeId) {
    focusHoverNodeId = nodeId;
    applyGraphFocus();
  }

  if (nodeId) {
    clearTimeout(hideTimer);
    hideTimer = null;
    if (state.fragmentPicker) {
      hideNodeTooltip();
      return;
    }
    if (hoveredNodeId === nodeId) return;
    hoveredNodeId = nodeId;
    if (shownNodeId === nodeId) return;
    clearTimeout(hoverTimer);
    hoverTimer = setTimeout(() => {
      hoverTimer = null;
      if (hoveredNodeId === nodeId && graphVisible() && cy) {
        const liveNode = cy.getElementById(nodeId);
        if (liveNode && !liveNode.empty()) {
          showNodeTooltip(liveNode);
        }
      }
    }, HOVER_DELAY_MS);
  } else {
    if (hoveredNodeId !== null) {
      hoveredNodeId = null;
      clearTimeout(hoverTimer);
      hoverTimer = null;
    }
    if (shownNodeId) {
      scheduleHideTooltip();
    }
  }
}

function initCy() {
  if (cy) return;
  cy = cytoscape({
    container: document.getElementById('graphCanvas'),
    wheelSensitivity: 0.3,
    style: [
      { selector: 'node', style: {
          'label': 'data(label)', 'text-wrap': 'wrap', 'text-valign': 'center', 'text-halign': 'center',
          'color': '#ede9ff', 'font-size': 'data(fs)', 'font-family': 'JetBrains Mono, monospace',
          'background-color': '#1a1535', 'border-width': 1.5, 'border-color': '#4a4070',
          'shape': 'round-rectangle', 'width': 'label', 'height': 'label', 'padding': 'data(pad)',
          'z-index': 20 } },
      { selector: 'node.dimmed', style: {
          'opacity': 0.42 } },
      { selector: 'node.neighbor', style: {
          'opacity': 1, 'border-color': '#7c6ab8' } },
      { selector: 'node.hovered', style: {
          'opacity': 1, 'border-color': '#c4b5fd', 'border-width': 2, 'z-index': 950 } },
      { selector: 'node.current', style: {
          'opacity': 1, 'background-color': '#7c3aed', 'border-color': '#c4b5fd', 'border-width': 2.5, 'color': '#fff',
          'underlay-color': '#a78bfa', 'underlay-opacity': 0.45, 'underlay-padding': 6, 'z-index': 999 } },
      { selector: 'node.queued', style: {
          'opacity': 1, 'background-color': '#0e3a47', 'border-color': '#22d3ee', 'border-width': 2.5, 'color': '#ecfeff',
          'underlay-color': '#06b6d4', 'underlay-opacity': 0.38, 'underlay-padding': 5, 'z-index': 998 } },
      { selector: 'node.looping', style: {
          'opacity': 1, 'background-color': '#451a03', 'border-color': '#fbbf24', 'border-width': 3, 'color': '#fef3c7',
          'underlay-color': '#f59e0b', 'underlay-opacity': 0.5, 'underlay-padding': 7, 'z-index': 1000 } },
      { selector: 'node.current.looping', style: {
          'opacity': 1, 'background-color': '#7c3aed', 'border-color': '#fbbf24', 'border-width': 3.5, 'color': '#fff',
          'underlay-color': '#f59e0b', 'underlay-opacity': 0.55, 'underlay-padding': 8, 'z-index': 1001 } },
      { selector: 'node.picked-flash', style: {
          'opacity': 1, 'background-color': '#0891b2', 'border-color': '#67e8f9', 'border-width': 3.5, 'color': '#ffffff',
          'underlay-color': '#22d3ee', 'underlay-opacity': 0.7, 'underlay-padding': 9, 'z-index': 1002 } },
      { selector: 'edge', style: {
          'curve-style': 'bezier', 'control-point-step-size': 50, 'loop-direction': '-45deg', 'loop-sweep': '40deg',
          'width': 'data(w)', 'line-color': '#5b4a9a', 'target-arrow-color': '#5b4a9a', 'target-arrow-shape': 'triangle',
          'arrow-scale': 1.1, 'label': 'data(label)', 'font-size': 'data(fs)', 'color': '#c9bff0', 'min-zoomed-font-size': 5,
          'font-family': 'JetBrains Mono, monospace', 'text-background-color': '#090614',
          'text-background-opacity': 0.9, 'text-background-padding': 2,
          'events': 'no', 'text-events': 'no', 'z-index': 1 } },
      { selector: 'edge.dimmed', style: {
          'opacity': 0.13, 'label': '', 'z-index': 1 } },
      { selector: 'edge.focused-in', style: {
          'opacity': 0.78, 'line-color': '#38bdf8', 'target-arrow-color': '#38bdf8', 'label': 'data(label)', 'color': '#bae6fd', 'z-index': 7 } },
      { selector: 'edge.focused-out', style: {
          'opacity': 0.94, 'line-color': '#a78bfa', 'target-arrow-color': '#a78bfa', 'label': 'data(label)', 'color': '#ede9ff', 'z-index': 8 } },
      { selector: 'edge.taken', style: {
          'opacity': 1, 'line-color': '#22d3ee', 'target-arrow-color': '#22d3ee', 'width': 6, 'label': 'data(label)', 'color': '#22d3ee', 'z-index': 12 } },
    ],
  });

  let tapTimer = null;
  let lastTapNodeId = null;
  function handleNodeClick(fragName) {
    if (!fragName) return;
    hideNodeTooltip();
    if (state.fragmentPicker && typeof state.fragmentPicker.onPick === 'function') {
      if (tapTimer) {
        clearTimeout(tapTimer);
        tapTimer = null;
        lastTapNodeId = null;
      }
      if (cy) {
        const pickedNode = cy.getElementById(fragName);
        if (pickedNode && !pickedNode.empty()) {
          pickedNode.addClass('picked-flash');
          setTimeout(() => {
            if (cy) {
              const live = cy.getElementById(fragName);
              if (live && !live.empty()) live.removeClass('picked-flash');
            }
          }, 320);
        }
      }
      state.fragmentPicker.onPick(fragName);
      return;
    }
    if (tapTimer && lastTapNodeId === fragName) {
      clearTimeout(tapTimer);
      tapTimer = null;
      lastTapNodeId = null;
      const curLoop = state.chuckState && state.chuckState.loopFragmentName;
      const nextVal = (curLoop === fragName) ? '' : fragName;
      if (state.chuckState) {
        state.chuckState.loopFragmentName = nextVal;
        if (nextVal) state.chuckState.nextFragmentName = '';
      }
      send('loopFragment', nextVal);
      updateGraph(false);
      return;
    }
    if (tapTimer) clearTimeout(tapTimer);
    lastTapNodeId = fragName;
    tapTimer = setTimeout(() => {
      tapTimer = null;
      lastTapNodeId = null;
      const curQueued = state.chuckState && state.chuckState.nextFragmentName;
      const nextVal = (curQueued === fragName) ? '' : fragName;
      if (state.chuckState) state.chuckState.nextFragmentName = nextVal;
      send('nextFragment', nextVal);
      updateGraph(false);
    }, 240);
  }

  const canvas = document.getElementById('graphCanvas');
  if (canvas) {
    let downPos = null;
    canvas.addEventListener('pointermove', (e) => {
      if (e.buttons !== 0) return;
      handleHoveredNode(findNodeAtClientPoint(e.clientX, e.clientY));
    });
    canvas.addEventListener('pointerleave', () => {
      handleHoveredNode(null);
    });
    canvas.addEventListener('pointerdown', (e) => {
      blurActiveElement();
      if (cy && cy.renderer && typeof cy.renderer().invalidateContainerClientCoordsCache === 'function') {
        cy.renderer().invalidateContainerClientCoordsCache();
      }
      if (e.button !== 0) return;
      downPos = { x: e.clientX, y: e.clientY };
    });
    canvas.addEventListener('pointerup', (e) => {
      if (e.button !== 0 || !downPos) return;
      const dx = e.clientX - downPos.x;
      const dy = e.clientY - downPos.y;
      downPos = null;
      if (dx * dx + dy * dy <= 36) {
        const node = findNodeAtClientPoint(e.clientX, e.clientY);
        if (node) handleNodeClick(node.id());
      }
    });
  }

  cy.on('pan zoom drag', () => {
    hideNodeTooltip();
  });
}

function nodeLabel(f, isCurrent, s) {
  const subParts = [];
  if (f.repeat > 1) {
    subParts.push(
      isCurrent && s && s.repeatIndex > 0
        ? `${s.repeatIndex}/${f.repeat}`
        : `×${f.repeat}`
    );
  }
  if (f.tempo) {
    subParts.push(f.tempo);
  }
  return subParts.length ? `${f.name}\n${subParts.join(' · ')}` : f.name;
}

export function applyTakenEdge() {
  if (!cy) return;
  if (state.isSongReset || !state.lastTransition) {
    const taken = cy.edges('.taken');
    if (taken.length > 0) taken.removeClass('taken');
    return;
  }
  cy.edges().forEach(e => {
    const shouldBeTaken = e.data('source') === state.lastTransition.from && e.data('target') === state.lastTransition.to;
    if (e.hasClass('taken') !== shouldBeTaken) {
      e.toggleClass('taken', shouldBeTaken);
    }
  });
}

function applyGraphFocus() {
  if (!cy) return;
  const edgeCount = cy.edges().length;
  const isPicking = Boolean(state.fragmentPicker);

  cy.batch(() => {
    cy.nodes().removeClass('dimmed neighbor hovered');
    cy.edges().removeClass('dimmed focused-out focused-in');

    const hoverNode = focusHoverNodeId ? cy.getElementById(focusHoverNodeId) : null;
    if (hoverNode && !hoverNode.empty()) {
      const outEdges = hoverNode.outgoers('edge');
      const inEdges = hoverNode.incomers('edge');
      const neighborNodes = outEdges.targets().union(inEdges.sources());
      const keepEdges = outEdges.union(inEdges).union(cy.edges('.taken'));

      hoverNode.addClass('hovered');
      neighborNodes.addClass('neighbor');
      inEdges.addClass('focused-in');
      outEdges.addClass('focused-out');
      cy.edges().difference(keepEdges).addClass('dimmed');

      if (!isPicking) {
        const keepNodes = hoverNode
          .union(neighborNodes)
          .union(cy.nodes('.current, .queued, .looping, .picked-flash'));
        cy.nodes().difference(keepNodes).addClass('dimmed');
      }
      return;
    }

    const curNodes = cy.nodes('.current');
    let focusNodes = curNodes;
    if (focusNodes.length === 0 && edgeCount > 8) {
      focusNodes = cy.nodes('.looping');
      if (focusNodes.length === 0) focusNodes = cy.nodes('.queued');
    }

    if (focusNodes.length > 0) {
      const outEdges = focusNodes.outgoers('edge');
      const takenEdges = cy.edges('.taken');
      const neighborNodes = outEdges.targets()
        .union(takenEdges.sources())
        .union(takenEdges.targets());
      const keepEdges = outEdges.union(takenEdges);

      neighborNodes.addClass('neighbor');
      outEdges.addClass('focused-out');
      cy.edges().difference(keepEdges).addClass('dimmed');

      if (edgeCount > 8 && !isPicking) {
        const keepNodes = focusNodes
          .union(neighborNodes)
          .union(cy.nodes('.current, .queued, .looping, .picked-flash'));
        cy.nodes().difference(keepNodes).addClass('dimmed');
      }
      return;
    }

    if (edgeCount > 12) {
      cy.edges().difference(cy.edges('.taken')).addClass('dimmed');
    }
  });
}

export function updateGraph(forceLayout) {
  if (!graphVisible()) return;
  const s = state.chuckState;
  const frags = state.chuckGraph;
  const empty = document.getElementById('graphEmpty');
  if (empty) empty.style.display = frags.length ? 'none' : 'flex';
  initCy();

  const recPhase = state.recordingStatus && state.recordingStatus.phase;
  const frozenFrag = ((recPhase === 'postroll' || recPhase === 'finalizing') && state.frozenPostRollFragment)
    ? state.frozenPostRollFragment
    : null;
  const cur = frozenFrag || (state.isSongReset ? null : (s && s.fragmentName));
  const queued = (s && s.nextFragmentName) ? s.nextFragmentName : null;
  const looping = (s && s.loopFragmentName) ? s.loopFragmentName : null;
  const sig = JSON.stringify(frags);
  if (forceLayout || sig !== graphSignature) {
    focusHoverNodeId = null;
    hideNodeTooltip();
    graphSignature = sig;
    cy.elements().remove();
    const fs = Math.min(17, Math.max(10, 19 - 0.32 * frags.length));
    const efs = Math.max(8.5, Math.round(fs * 0.82 * 10) / 10);
    const pad = Math.round(fs * 0.7);
    const nodeIds = new Set();
    const nodeEls = [];
    const edgeEls = [];
    for (const f of frags) {
      if (!f || !f.name || nodeIds.has(f.name)) continue;
      nodeIds.add(f.name);
      nodeEls.push({
        group: 'nodes',
        data: { id: f.name, label: nodeLabel(f, f.name === cur, s), fs, pad },
      });
    }
    for (const f of frags) {
      if (!f || !f.name || !Array.isArray(f.edges)) continue;
      f.edges.forEach((e, i) => {
        if (!e || !e.to) return;
        if (!nodeIds.has(e.to)) {
          nodeIds.add(e.to);
          nodeEls.push({
            group: 'nodes',
            data: { id: e.to, label: e.to, fs, pad },
          });
        }
        const p = Number.isFinite(e.p) ? e.p : 0;
        edgeEls.push({
          group: 'edges',
          data: {
            id: `${f.name}->${e.to}#${i}`,
            source: f.name,
            target: e.to,
            label: fmtProb(p),
            w: 1.5 + 4 * p,
            fs: efs,
          },
        });
      });
    }
    cy.add(nodeEls);
    try {
      cy.add(edgeEls);
    } catch (_) {
      for (const edge of edgeEls) {
        try { cy.add(edge); } catch (_) {}
      }
    }
    if (nodeEls.length) {
      cy.resize();
      if (cy.width() > 0 && cy.height() > 0) {
        runGraphLayout(true);
      } else {
        requestAnimationFrame(() => {
          if (cy && graphVisible()) {
            cy.resize();
            runGraphLayout(true);
          }
        });
      }
    }
    applyTakenEdge();
  }

  if (state.isSongReset) {
    const curNodes = cy.nodes('.current');
    if (curNodes.length > 0) curNodes.removeClass('current');
  }
  for (const f of frags) {
    if (!f || !f.name) continue;
    const n = cy.getElementById(f.name);
    if (!n || n.empty()) continue;
    const isCur = f.name === cur;
    const isQueued = Boolean(queued && f.name === queued);
    const isLooping = Boolean(looping && f.name === looping);
    if (n.hasClass('current') !== isCur) n.toggleClass('current', isCur);
    if (n.hasClass('queued') !== isQueued) n.toggleClass('queued', isQueued);
    if (n.hasClass('looping') !== isLooping) n.toggleClass('looping', isLooping);
    const nextLbl = nodeLabel(f, isCur, s);
    if (n.data('label') !== nextLbl) n.data('label', nextLbl);
  }
  applyTakenEdge();
  applyGraphFocus();
  if (shownNodeId) {
    const tip = nodeTooltipEl();
    const liveNode = cy.getElementById(shownNodeId);
    if (tip && isTooltipOpen(tip) && liveNode && !liveNode.empty()) {
      renderTooltipContent(tip, shownNodeId);
      positionTooltip(tip, liveNode);
    } else {
      hideNodeTooltip();
    }
  }
}

export function flashTransition(from, to) {
  state.lastTransition = { from, to };
  if (graphVisible()) {
    applyTakenEdge();
    applyGraphFocus();
  }
}

export function initFragmentGraph() {
  const saved = parseInt(localStorage.getItem(GRAPH_WIDTH_KEY), 10);
  if (saved > 0) setGraphWidth(saved, false);

  syncMainRowHeight();
  window.addEventListener('resize', () => {
    hideNodeTooltip();
    syncMainRowHeight();
    if (graphVisible()) {
      const win = graphWin();
      if (win) {
        const cur = parseInt(getComputedStyle(win).width, 10);
        setGraphWidth(cur, false);
      }
    }
  });

  const tip = nodeTooltipEl();
  if (tip) {
    tip.addEventListener('pointerenter', () => {
      isPointerOverTooltip = true;
      clearTimeout(hideTimer);
      hideTimer = null;
    });
    tip.addEventListener('pointerleave', () => {
      isPointerOverTooltip = false;
      if (!hoveredNodeId) {
        scheduleHideTooltip();
      }
    });
    tip.addEventListener('click', (e) => {
      const btn = e.target.closest('[data-action="soloAndLoop"]');
      if (!btn || !tip.contains(btn)) return;
      const devIdx = parseInt(btn.dataset.dev, 10);
      const fragName = btn.dataset.frag;
      if (!Number.isInteger(devIdx) || !fragName) return;

      const dev = state.chuckState && Array.isArray(state.chuckState.devices)
        ? state.chuckState.devices.find(d => d.index === devIdx)
        : null;
      if (!dev || !dev.soloed) {
        send('soloDevice', devIdx);
      }
      if (!dev || !dev.active) {
        send('device', devIdx);
      }
      if (getSelectedSynthUiDevIdx() !== devIdx) {
        selectDeviceForSynthUi(devIdx);
      }

      const curLoop = state.chuckState && state.chuckState.loopFragmentName;
      if (curLoop !== fragName) {
        if (state.chuckState) {
          state.chuckState.loopFragmentName = fragName;
          state.chuckState.nextFragmentName = '';
        }
        send('loopFragment', fragName);
        updateGraph(false);
      }

      isPointerOverTooltip = false;
      hideNodeTooltip();
    });
  }

  document.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' && shownNodeId) {
      hideNodeTooltip();
    }
  });

  const graphDiv = document.getElementById('graphDivider');
  if (graphDiv) {
    let dragging = false;
    let activePointerId = null;
    let dragOffsetX = 7;

    const onPointerMove = (e) => {
      if (!dragging || e.pointerId !== activePointerId) return;
      if (e.pointerType === 'mouse' && (e.buttons & 1) === 0) {
        endDrag();
        return;
      }
      const row = mainRow();
      if (!row) return;
      const rowRight = row.getBoundingClientRect().right;
      setGraphWidth(rowRight - (e.clientX + dragOffsetX), false);
    };

    const onPointerUp = (e) => {
      if (!dragging || (e && e.pointerId !== activePointerId)) return;
      endDrag();
    };

    const onWindowBlur = () => {
      if (dragging) endDrag();
    };

    const onLostPointerCapture = (e) => {
      if (!dragging || (e && e.pointerId !== activePointerId)) return;
      endDrag();
    };

    const endDrag = () => {
      if (!dragging) return;
      const pid = activePointerId;
      dragging = false;
      activePointerId = null;
      window.removeEventListener('pointermove', onPointerMove);
      window.removeEventListener('pointerup', onPointerUp, true);
      window.removeEventListener('pointercancel', onPointerUp, true);
      window.removeEventListener('blur', onWindowBlur);
      graphDiv.classList.remove('dragging');
      document.body.classList.remove('graph-resizing');
      if (pid !== null) {
        try {
          if (graphDiv.hasPointerCapture(pid)) {
            graphDiv.releasePointerCapture(pid);
          }
        } catch (_) {}
      }
      const win = graphWin();
      if (win) setGraphWidth(parseInt(getComputedStyle(win).width, 10), true);
    };

    graphDiv.addEventListener('pointerdown', (e) => {
      if (e.button !== 0 || dragging) return;
      blurActiveElement();
      e.preventDefault();
      dragging = true;
      activePointerId = e.pointerId;
      const win = graphWin();
      dragOffsetX = win ? (win.getBoundingClientRect().left - e.clientX) : 7;
      graphDiv.classList.add('dragging');
      document.body.classList.add('graph-resizing');
      window.addEventListener('pointermove', onPointerMove);
      window.addEventListener('pointerup', onPointerUp, true);
      window.addEventListener('pointercancel', onPointerUp, true);
      window.addEventListener('blur', onWindowBlur);
      try { graphDiv.setPointerCapture(e.pointerId); } catch (_) {}
    });
    graphDiv.addEventListener('lostpointercapture', onLostPointerCapture);
    graphDiv.addEventListener('dragstart', (e) => e.preventDefault());
  }

  const headerEl = document.querySelector('header');
  if (headerEl) {
    new ResizeObserver(() => {
      syncMainRowHeight();
      if (cy && graphVisible()) cy.resize();
    }).observe(headerEl);
  }

  const graphBody = document.getElementById('graphBody');
  if (graphBody) {
    new ResizeObserver(() => {
      if (!graphVisible() || !cy) return;
      cy.resize();
      clearTimeout(relayoutTimer);
      relayoutTimer = setTimeout(() => runGraphLayout(false), 120);
    }).observe(graphBody);
  }

  if (document.fonts && document.fonts.ready) {
    document.fonts.ready.then(() => {
      if (cy && graphVisible() && cy.nodes().length > 0) {
        cy.style().update();
        cy.resize();
        runGraphLayout(false);
      }
    });
  }

  document.addEventListener('visibilitychange', () => {
    if (!document.hidden) {
      syncMainRowHeight();
      if (cy && graphVisible()) {
        cy.resize();
        cy.forceRender();
      }
    }
  });
}
