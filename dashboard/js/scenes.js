/** Sections that describe planned work. Outlined blocks have no measurement. */
import { DAYS, EXPERIMENTS, PROJECT, longDate } from './data.js';
import { S } from './state.js';
import { list } from './controls.js';
import { ISO, box } from './room.js';

const outline = (id, x, z, width, height) =>
  box(id, x, 0, z, width, height, width, { fill: 'wire', dash: 1, lw: 1.6 });

const label = (at, title, note = '') => ({
  at,
  c: 'c',
  must: true,
  dy: -30,
  h: `<b>${title}</b>${note ? `<br>${note}` : ''}`,
});

const bullets = (items) =>
  `<ul class="plain">${items.map((item) => `<li>${item}</li>`).join('')}</ul>`;

const EMPTY = {
  say: ['No journal data yet', 'The README explains how to build it.'],
  boxes: [],
  right: '',
};

export function overviewScene() {
  if (!PROJECT) return EMPTY;
  const { phases } = PROJECT;
  const current = phases.findIndex((phase) => phase.status === 'current');
  const next = phases.findIndex((phase) => phase.status === 'next');
  const latest = DAYS.at(-1);
  const state = { done: 'Done', current: 'In progress', next: 'Not started' };
  return {
    say: [
      PROJECT.question,
      'Three ways to decode the same document. An outline means it has not been measured.',
    ],
    boxes: PROJECT.strategies.map((_, i) =>
      outline(`strategy${i}`, (i - 1) * 2.75, 0, 1.7, 3),
    ),
    tags: PROJECT.strategies.map((name, i) =>
      label([(i - 1) * 2.75, 3, 0], name, 'Not measured yet'),
    ),
    cam: { ...ISO, yaw: 0.5, pitch: 0.3, dist: 13.4, cy: 1.75 },
    right: `${current < 0 ? '' : `<div><h2>Working on now</h2><p class="big">${phases[current].name}</p>${next < 0 ? '' : `<p>Next: ${phases[next].name}</p>`}</div>`}${
      latest
        ? `<div><h2>Latest day, ${longDate(latest.date)}</h2><p>${latest.headline}.</p><button class="turn" data-latest>Read the day</button></div>`
        : ''
    }<div><h2>Phases</h2><dl class="kv">${phases.map((phase, i) => `<dt>${i}. ${phase.name}</dt><dd>${state[phase.status]}</dd>`).join('')}</dl></div>`,
  };
}

export function experimentsScene() {
  const experiment = EXPERIMENTS[S.experiment];
  if (!experiment) return EMPTY;
  const spread = experiment.compares.length === 2 ? 4.4 : 2.75;
  const x = (i) => (i - (experiment.compares.length - 1) / 2) * spread;
  const status = {
    planned: 'Not run yet',
    running: 'Running now',
    decided: experiment.verdict,
  }[experiment.status];
  const detail = (title, text) =>
    text ? `<div><h2>${title}</h2><p>${text}</p></div>` : '';
  return {
    date: experiment.at?.slice(0, 10),
    say: [experiment.question, experiment.title],
    boxes: experiment.compares.map((_, i) =>
      outline(`compare${i}`, x(i), 0, 1.9, 3),
    ),
    tags: experiment.compares.map((name, i) => label([x(i), 3, 0], name)),
    cam: { ...ISO, yaw: 0.42, pitch: 0.26, dist: 13, cy: 1.85 },
    right: `<div><h2>${experiment.id.toUpperCase()}</h2><p class="big">${status}</p></div>${detail('What changes', experiment.change)}${detail('What we expect', experiment.expectation)}${detail('What got worse', experiment.gotWorse)}${detail('What we learned', experiment.lesson)}`,
    left: `<h2>Experiments</h2>${list(
      'experiment',
      S.experiment,
      EXPERIMENTS.map((item) => [item.id.toUpperCase(), item.title]),
    )}`,
  };
}

export function measurementsScene() {
  if (!PROJECT) return EMPTY;
  const { sizes, devices, measures } = PROJECT;
  const x = (i) => (i - (sizes.length - 1) / 2) * 1.45;
  return {
    say: [
      'Nothing has been measured yet',
      `Each strategy will be timed on these ${sizes.length} document sizes.`,
    ],
    boxes: sizes.map((_, i) => outline(`size${i}`, x(i), 0, 0.95, 0.95)),
    tags: sizes.map((size, i) => label([x(i), 0.95, 0], size)),
    cam: { ...ISO, yaw: 0.3, pitch: 0.34, dist: 13, cy: 0.6 },
    right: `<div><h2>What will be measured</h2>${bullets(measures)}</div><div><h2>Where</h2>${bullets(devices)}</div>`,
  };
}

export function landscapeScene() {
  if (!PROJECT) return EMPTY;
  const { shapes, shapeSizes } = PROJECT;
  const x = (i) => (i - (shapes.length - 1) / 2) * 2.5;
  const z = (j) => (j - (shapeSizes.length - 1) / 2) * 1.7;
  const last = shapeSizes.length - 1;
  return {
    say: [
      'Size is not the only thing that matters',
      'Each shape of document will be tested at three sizes. None has been measured yet.',
    ],
    boxes: shapes.flatMap((_, i) =>
      shapeSizes.map((_, j) =>
        outline(`shape${i}_${j}`, x(i), z(j), 0.95, 0.95),
      ),
    ),
    tags: [
      ...shapes.map((shape, i) => label([x(i), 0.95, z(last)], shape.name)),
      ...shapeSizes.map((size, j) => ({
        at: [x(shapes.length - 1) + 0.9, 0, z(j)],
        ax: 0,
        ay: 0.5,
        h: size,
      })),
    ],
    cam: { ...ISO, yaw: 0.34, pitch: 0.5, dist: 14, cy: 0.5 },
    right: shapes
      .map((shape) => `<div><h2>${shape.name}</h2><p>${shape.values}</p></div>`)
      .join(''),
  };
}

/* The parts that exist today: a byte buffer that travels to Rust and back. */
export function systemScene() {
  const solid = (id, x, y, colours) =>
    box(id, x, y, 0, 2, 0.9, 1.5, {
      fill: 'hue',
      col: colours,
      edge: colours[2],
    });
  const dart = ['#0175C2', '#3D9FDF', '#02569B'];
  const rust = ['#CE422B', '#E9765F', '#8F2A1A'];
  const top = 2.9;
  const floor = (y, fill, edge) => ({
    x0: -4.6,
    x1: 4.6,
    z0: -1.6,
    z1: 1.6,
    y,
    fill,
    edge,
    lw: 1.8,
    under: 1,
  });
  return {
    say: [
      'Bytes travel to Rust and back',
      'This is what exists today. The decoder is not built yet.',
    ],
    boxes: [
      solid('sent', -3, top, dart),
      solid('copy', 0, 0, rust),
      solid('returned', 3, top, dart),
    ],
    floors: [
      floor(top, 'rgba(1,117,194,.14)', dart[2]),
      floor(0, 'rgba(206,66,43,.14)', rust[2]),
    ],
    tags: [
      label([-3, top + 0.9, 0], 'Bytes in Dart'),
      label([0, 0.9, 0], 'Copy owned by Rust'),
      label([3, top + 0.9, 0], 'Bytes back in Dart'),
    ],
    cam: { ...ISO, yaw: 0.3, pitch: 0.34, dist: 13.6, cy: 1.9 },
    right:
      '<div><h2>One call</h2><p>Dart copies its bytes into memory that Rust can read, then waits.</p></div><div><h2>Clear ownership</h2><p>Rust owns the returned buffer until Dart asks for it to be freed.</p></div><div><h2>Failures stay contained</h2><p>If Rust panics, Dart receives a status code and the app keeps running.</p></div>',
  };
}
