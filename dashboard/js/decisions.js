/** An opened decision document: every option stands in the room as a block. */
import { DOCS, plural } from './data.js';
import { S } from './state.js';
import { W, box } from './room.js';

const ROW_COLOURS = [
  ['#174A7C', '#3E6D9A', '#0D2F52'],
  ['#1B5436', '#417759', '#0F3522'],
  ['#602A5C', '#83527F', '#3D183A'],
];

const MARKS = {
  chosen: ['Chosen', '<path d="M2 10l5 5L16 4"/>'],
  rejected: ['Not chosen', '<path d="M3 9h12"/>'],
  undone: [
    'Chosen, then undone',
    '<path d="M6 3L2 7l4 4M2 7h9a4 4 0 010 8H7"/>',
  ],
};

/** Block sizes for a document with one, two or three decisions. */
const LAYOUTS = [
  { width: 2.9, low: 2.75, high: 3.25, gap: 0.5, rise: 0, depth: 0, text: 2.5 },
  {
    width: 2.75,
    low: 2.05,
    high: 2.35,
    gap: 0.45,
    rise: 2.75,
    depth: 1.5,
    text: 2.6,
  },
  {
    width: 2.65,
    low: 1.85,
    high: 2.0,
    gap: 0.42,
    rise: 2.3,
    depth: 1.2,
    text: 2.6,
  },
];

function optionText(option, decision) {
  const state = !option.chosen
    ? 'rejected'
    : decision.outcome === 'reverted'
      ? 'undone'
      : 'chosen';
  const [label, path] = MARKS[state];
  return `<div class="mk"><svg viewBox="0 0 18 18" aria-hidden="true">${path}</svg>${label}</div><h3>${option.name}</h3><p>Gain: ${option.gain}</p><p>Cost: ${option.cost}</p>`;
}

const outcome = (decision) =>
  decision.followed +
  (decision.replacedBy ? ` Replaced by: ${decision.replacedBy}` : '');

export function decisionsScene() {
  const phone = W < 760;
  const total = DOCS.reduce((sum, item) => sum + item.decisions.length, 0);
  const doc = DOCS[S.document];
  const back = S.open
    ? `<button class="turn" data-back>${S.open === 2 ? 'Back to the document' : 'Put it back'}</button>`
    : '';
  const scene = {
    date: doc?.decisions.at(-1).date,
    boxes: [],
    cam: { yaw: 0.34, pitch: 0.2, dist: 13, cy: 2.2, flat: 0 },
    say: [
      [
        total
          ? `${plural(total, 'decision')} in ${plural(DOCS.length, 'document')}`
          : 'No decisions yet',
        total
          ? 'Pick a document to see what was decided.'
          : 'Build the journal data to see them.',
      ],
      ['What was decided', 'Pick the document again to see every option.'],
      [doc?.question, `${doc?.answer}.`],
    ][S.open],
    right: '',
    left: phone
      ? ''
      : back +
        (S.open === 2 ? '<p class="mu hint2">Drag to look around.</p>' : ''),
    dial: phone ? back : '',
  };
  if (S.open < 2) return scene;
  return phone
    ? { ...scene, right: flatOptions(doc) }
    : { ...scene, ...blocks(doc) };
}

function flatOptions(doc) {
  const rows = doc.decisions.map(
    (decision, row) =>
      `<div class="pr" style="--c:${ROW_COLOURS[row][0]}"><h2>${decision.title}</h2><p>${outcome(decision)}</p>${decision.options.map((option) => `<div class="pb ${option.chosen ? 'yes' : ''}">${optionText(option, decision)}</div>`).join('')}</div>`,
  );
  return `<div class="ps">${rows.join('')}</div>`;
}

/* Rows stand on steps, so no row hides another. */
function blocks(doc) {
  const count = doc.decisions.length;
  const size = LAYOUTS[count - 1];
  const most = Math.max(...doc.decisions.map((item) => item.options.length));
  const total = size.text + 0.35 + most * size.width + (most - 1) * size.gap;
  const left = -total / 2;
  const boxes = [];
  const floors = [];
  const faces = [];

  doc.decisions.forEach((decision, row) => {
    const step = count - 1 - row;
    const y = step * size.rise;
    const z = step * size.depth - ((count - 1) * size.depth) / 2;
    const colours = ROW_COLOURS[row];
    floors.push({
      x0: left - 0.2,
      x1: left + total + 0.25,
      z0: z - 0.4,
      z1: z + 0.75,
      y,
      fill: 'rgba(255,255,255,.2)',
      edge: colours[0],
      lw: 1.8,
      under: 1,
    });
    faces.push({
      id: `q${decision.id}`,
      x: left,
      y: y + 0.05,
      z: z - 0.38,
      w: size.text,
      h: size.low - 0.1,
      c: `fq n${count}`,
      col: colours[0],
      wait: row * 110,
      html: `<b>${count === 1 ? decision.situation : decision.title}</b><p>${outcome(decision)}</p>`,
    });
    decision.options.forEach((option, column) => {
      const id = `s${decision.id}_${column}`;
      const height = option.chosen ? size.high : size.low;
      const x =
        left +
        size.text +
        0.35 +
        column * (size.width + size.gap) +
        size.width / 2;
      boxes.push(
        box(
          id,
          x,
          y,
          z,
          size.width,
          height,
          0.55,
          option.chosen
            ? { fill: 'hue', col: colours, edge: colours[2], lw: 1.2 }
            : { fill: 'ghost', dash: 1, edge: colours[0], lw: 2.2 },
        ),
      );
      faces.push({
        id,
        w: size.width,
        h: height,
        c: `fs n${count}${option.chosen ? ' yes' : ''}`,
        col: colours[0],
        wait: row * 110 + column * 50,
        html: optionText(option, decision),
      });
    });
  });

  return {
    boxes,
    floors,
    faces,
    wide: W < 1100 ? 236 : 300,
    cam: {
      yaw: count === 1 ? 0.26 : 0.22,
      pitch: count === 1 ? 0.16 : 0.13,
      dist: 21,
      cy: ((count - 1) * size.rise) / 2 + size.low / 2,
      flat: 0,
    },
  };
}
