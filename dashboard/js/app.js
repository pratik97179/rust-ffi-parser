/** Shows the selected section and responds to the reader. */
import {
  DAYS,
  DOCS,
  EXPERIMENTS,
  RUN_COUNT,
  chapterOf,
  fullDate,
  plural,
  weekday,
} from './data.js';
import { $, $$, calm, clamp } from './dom.js';
import { S } from './state.js';
import { put } from './controls.js';
import { decisionsScene } from './decisions.js';
import { folder } from './folder.js';
import {
  goToDay,
  journalScene,
  playback,
  playbackButtons,
  stop,
} from './journal.js';
import {
  W,
  aim,
  cam,
  cv,
  draw,
  refit,
  resize,
  setFaces,
  setScene,
  view,
  wake,
} from './room.js';
import {
  experimentsScene,
  landscapeScene,
  measurementsScene,
  overviewScene,
  systemScene,
} from './scenes.js';

const SECTIONS = [
  [
    'overview',
    'Overview',
    'M4 20V9l5-2v13zM9 20V4l6-2v18M15 20v-9l5 2v7z',
    overviewScene,
  ],
  ['journal', 'Journal', 'M3 7l12-4v14L3 21zM7 8.5V22l12-4V5', journalScene],
  [
    'experiments',
    'Experiments',
    'M3 14l5-2 5 2-5 2zM3 14v5l5 2 5-2v-5M12 6l5-2 5 2-5 2zM12 6v5M22 6v9l-5 2',
    experimentsScene,
  ],
  [
    'measurements',
    'Measurements',
    'M2 21h20M4 21v-4h3v4M9 21v-8h3v8M14 21V9h3v12M19 21V4h3v17',
    measurementsScene,
  ],
  [
    'landscape',
    'Landscape',
    'M2 21L9 14l5 3 8-9M2 21V4M2 21h20M9 14v7M14 17v4',
    landscapeScene,
  ],
  [
    'system',
    'System',
    'M12 2l9 4-9 4-9-4zM3 12l9 4 9-4M3 18l9 4 9-4',
    systemScene,
  ],
  [
    'decisions',
    'Decisions',
    'M4 21V6h4v15zM10 21V3h4v18zM16 21V6h4v15z',
    decisionsScene,
  ],
];
const SCENES = Object.fromEntries(
  SECTIONS.map(([key, , , scene]) => [key, scene]),
);

let lastSection = '';

export function show() {
  const scene = SCENES[S.section]();
  if (S.section !== 'journal') stop();
  if (lastSection !== S.section) {
    for (const part of ['#right', '#left', '#dial']) $(part).replaceChildren();
  }
  put('#say', `<h1>${scene.say[0]}</h1><p>${scene.say[1]}</p>`);
  put('#right', scene.right);
  put('#left', scene.left ?? '');
  put('#dial', scene.dial ?? '');

  const date = scene.date ?? DAYS.at(-1)?.date;
  $('#c1').textContent = date ? weekday(date) : '';
  $('#c2').textContent = date ? fullDate(date) : '';
  $('#c3').textContent = RUN_COUNT
    ? `${plural(RUN_COUNT, 'run')} recorded`
    : 'Nothing measured yet';

  document.body.dataset.sec = S.section;
  document.body.classList.toggle('hasdial', Boolean(scene.dial));
  for (const button of $$('#sec button')) {
    if (button.dataset.sec === S.section)
      button.setAttribute('aria-current', 'page');
    else button.removeAttribute('aria-current');
  }

  setScene(scene);
  if (view.yaw || view.pitch) refit(true);
  setFaces(scene.faces);
  cv.setAttribute('aria-label', scene.say[0]);
  folder.sync();
  drawPlayback();
  lastSection = S.section;
  showSelectedDay();

  const address = `#${S.section}${addressOf[S.section]?.() ?? ''}`;
  if (location.hash !== address) history.replaceState(null, '', address);
}

/* Addresses use dates and ids, so they stay valid as the journal grows. */
const addressOf = {
  journal: () => (DAYS.length ? `/${DAYS[S.day].date}` : ''),
  experiments: () =>
    EXPERIMENTS.length ? `/${EXPERIMENTS[S.experiment].id}` : '',
  decisions: () => (S.open ? `/${S.document}-${S.open}` : ''),
};

function route() {
  const [section, detail = ''] = location.hash.slice(1).split('/');
  if (Object.hasOwn(SCENES, section)) S.section = section;
  if (section === 'journal') {
    const index = DAYS.findIndex((day) => day.date === detail);
    if (index >= 0) S.day = index;
  } else if (section === 'experiments') {
    S.experiment = Math.max(
      0,
      EXPERIMENTS.findIndex((item) => item.id === detail),
    );
  } else if (section === 'decisions') {
    const [doc, open] = detail.split('-').map(Number);
    S.document = clamp(doc || 0, 0, Math.max(0, DOCS.length - 1));
    S.open = DOCS.length ? clamp(open || 0, 0, 2) : 0;
  }
  show();
}

/** On a phone the timeline is wider than the screen, so it follows the day. */
function showSelectedDay() {
  const selected = $('.rail [aria-pressed=true]');
  if (!selected || W >= 760) return;
  $('#dial').scrollTo({
    left: selected.offsetLeft - W / 2,
    behavior: calm ? 'auto' : 'smooth',
  });
}

function drawPlayback() {
  const holder = $('#pc');
  const markup = playbackButtons(
    Math.abs(view.yaw) + Math.abs(view.pitch) > 0.02,
  );
  if (drawPlayback.last !== markup) {
    const focused = document.activeElement?.dataset?.play;
    holder.innerHTML = markup;
    drawPlayback.last = markup;
    if (focused) {
      const same = $(`[data-play="${focused}"]`, holder);
      (same ?? $('button', holder))?.focus({ preventScroll: true });
    }
  }
  const right = W < 760 ? W - 14 : W - ($('#right').offsetWidth || 0) - 62;
  const top = $('#say').getBoundingClientRect().bottom + 10;
  holder.style.transform = `translate(${right}px,${top}px) translateX(-100%)`;
}

function select(key, value) {
  if (key === 'day') return goToDay(value);
  if (key === 'chapter') {
    return goToDay(DAYS.findIndex((day) => chapterOf(day.date) === value));
  }
  if (key === 'experiment') S.experiment = value;
  show();
}

function openSection(section) {
  view.yaw = view.pitch = 0;
  S.section = section;
  show();
}

$('#sec').innerHTML = SECTIONS.map(
  ([key, name, path]) =>
    `<button data-sec="${key}"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="${path}"/></svg>${name}</button>`,
).join('');

document.addEventListener('click', (event) => {
  const target = event.target.closest('button,[data-set]');
  if (!target) return;
  const { sec, set, val, play } = target.dataset;
  if (sec) openSection(sec);
  else if (set) select(set, Number(val));
  else if ('latest' in target.dataset) {
    S.day = DAYS.length - 1;
    openSection('journal');
  } else if ('back' in target.dataset) folder.go(S.open - 1);
  else if (play === 'view') {
    view.yaw = view.pitch = 0;
    refit();
    wake();
    drawPlayback();
  } else if (play) {
    playback(play);
    drawPlayback();
  }
});

/* The timeline can be dragged as well as clicked. */
let dragged = null;
const pickNearest = (x) => {
  const distance = (button) => {
    const box = button.getBoundingClientRect();
    return Math.abs(box.left + box.width / 2 - x);
  };
  const nearest = $$('button', dragged).sort(
    (a, b) => distance(a) - distance(b),
  )[0];
  select(nearest.dataset.set, Number(nearest.dataset.val));
};
document.addEventListener('pointerdown', (event) => {
  const rail = event.target.closest('.rail');
  if (!rail || event.pointerType !== 'mouse') return;
  dragged = rail;
  pickNearest(event.clientX);
});
addEventListener('pointermove', (event) => {
  if (dragged) pickNearest(event.clientX);
});
addEventListener('pointerup', () => (dragged = null));

/* Dragging the room turns it. */
let turning = null;
cv.addEventListener('pointerdown', (event) => {
  cv.setPointerCapture(event.pointerId);
  turning = { x: event.clientX, y: event.clientY, ...view };
});
cv.addEventListener('pointermove', (event) => {
  if (!turning) return;
  const decisions = S.section === 'decisions';
  const limits = decisions
    ? [-0.8, 0.6]
    : S.section === 'journal'
      ? [-0.7, 0.45]
      : [-1.1, Math.min(1.1, 1.12 - aim.yaw)];
  view.yaw = clamp(turning.yaw + (event.clientX - turning.x) / 320, ...limits);
  if (decisions) {
    view.pitch = clamp(
      turning.pitch + (event.clientY - turning.y) / 500,
      -0.2,
      0.5,
    );
  }
  refit(true);
  wake();
  draw();
});
for (const type of ['pointerup', 'pointercancel']) {
  cv.addEventListener(type, () => {
    turning = null;
    drawPlayback();
    wake();
  });
}

addEventListener('keydown', (event) => {
  if (event.metaKey || event.ctrlKey || event.altKey) return;
  const section = SECTIONS[Number(event.key) - 1];
  if (section) return openSection(section[0]);
  const step = { ArrowRight: 1, ArrowLeft: -1 }[event.key];
  if (!step) return;
  if (S.section === 'journal') goToDay(S.day + step);
  else if (S.section === 'experiments' && EXPERIMENTS.length) {
    select('experiment', clamp(S.experiment + step, 0, EXPERIMENTS.length - 1));
  } else if (S.section === 'decisions' && S.open) {
    folder.go(S.open, clamp(S.document + step, 0, DOCS.length - 1));
  }
});

addEventListener('resize', () => {
  resize();
  folder.lay();
  show();
});
addEventListener('hashchange', route);

resize();
folder.lay();
Object.assign(cam, { yaw: 1.3, pitch: 0.4, dist: 17 });
route();
document.fonts.ready.then(show);
