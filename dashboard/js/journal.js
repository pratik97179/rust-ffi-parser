/** The journal: a stack of pages. The open day stands in front of later days. */
import {
  CHAPTERS,
  DAYS,
  KIND,
  chapterOf,
  dayNumber,
  longDate,
  monthName,
  shortDate,
} from './data.js';
import { $, calm, clamp } from './dom.js';
import { S } from './state.js';
import { at, rail } from './controls.js';
import { H, W, box, hooks, wake } from './room.js';
import { show } from './app.js';

const CHAPTER_COLOURS = ['#042B59', '#0175C2', '#CE422B', '#00766F'];
const PAPER = ['#F6F9FB', '#FFFFFF', '#C3CFD9'];
const MS_PER_DAY = 3200;

const chapterColour = (date) =>
  CHAPTER_COLOURS[chapterOf(date) % CHAPTER_COLOURS.length];
const hasRegression = (day) =>
  day.entries.some((entry) => entry.kind === 'regression');
const flag = (day) =>
  hasRegression(day) ? '<i class="fl">Regression</i>' : '';

/** A correction is shown with the entry it corrects, never in place of it. */
const corrections = (entry) =>
  entry.corrections
    .map(
      (fix) =>
        `<p class="fix"><b>Corrected on ${longDate(fix.date)}: ${fix.title}</b> ${fix.text}</p>`,
    )
    .join('');

/** A page holds four short entries. A fuller day lists its titles instead. */
function fitsOnPage(day) {
  const lines = day.entries.map((entry) => {
    const fixes = entry.corrections.map((fix) => fix.title + fix.text);
    return Math.ceil([entry.text, ...fixes].join(' ').length / 72);
  });
  return lines.length <= 4 && lines.reduce((sum, count) => sum + count, 0) <= 8;
}

function openPage(day, phone) {
  const chapter = CHAPTERS[chapterOf(day.date)]?.name;
  const header = `<header><span class="n">${dayNumber(day.date)}</span><div><small>${monthName(day.date)}${chapter ? `. ${chapter}` : ''}</small><b>${day.headline}</b></div>${flag(day)}</header>`;
  if (phone) {
    return `${header}<ul class="qq">${day.entries.map((entry) => `<li>${entry.title}</li>`).join('')}</ul>`;
  }
  const full = fitsOnPage(day);
  const items = day.entries.map(
    (entry) =>
      `<li class="${entry.kind}"><time>${entry.time}</time><div><em>${KIND[entry.kind]}</em><b>${entry.title}</b>${full ? `<p>${entry.text}</p>${corrections(entry)}` : ''}</div></li>`,
  );
  return `${header}<ol class="${full ? `e${day.entries.length}` : 'titles'}">${items.join('')}</ol>`;
}

function pageHeight(day, phone) {
  const count = day.entries.length;
  if (phone) return 2 + count * 0.5;
  return fitsOnPage(day)
    ? [3.1, 4.3, 5.5, 5.5][count - 1]
    : Math.min(5.5, 1.5 + count * 0.56);
}

export function journalScene() {
  if (!DAYS.length) {
    return {
      say: [
        'The journal is empty',
        'Build the journal data to see its entries.',
      ],
      boxes: [],
      right: '',
    };
  }
  const phone = W < 760;
  const day = DAYS[S.day];
  const chapter = chapterOf(day.date);
  const width = phone ? 3.7 : 6;
  const height = pageHeight(day, phone);
  const behind = phone ? 3 : H < 800 ? 2 : 4;

  const boxes = [];
  const faces = [];
  DAYS.slice(S.day, S.day + behind + 1).forEach((page, depth) => {
    const index = S.day + depth;
    const id = `d${page.date}`;
    boxes.push(
      box(id, depth * 0.34, 0, depth * 0.62, width, height + depth * 0.5, 0.1, {
        fill: 'hue',
        col: PAPER,
        edge: '#33475A',
        lw: 1.1,
      }),
    );
    const face = { id, w: width, col: chapterColour(page.date), wait: 0 };
    faces.push(
      depth
        ? {
            ...face,
            h: 0.5,
            c: 'jp',
            a: `data-set="day" data-val="${index}"`,
            html: `<span>${shortDate(page.date)}</span><b>${page.headline}</b>${flag(page)}`,
          }
        : { ...face, h: height, c: 'jd', html: openPage(page, phone) },
    );
  });
  // Later pages are painted first so the open day ends up in front.
  boxes.reverse();
  faces.reverse();

  const detailed = phone || !fitsOnPage(day);
  const meaning = day.entries
    .map(
      (entry) =>
        `<li class="${entry.kind}">${detailed ? `<em>${entry.time}, ${KIND[entry.kind]}</em><b>${entry.title}</b><p>${entry.text}</p>${corrections(entry)}` : ''}${entry.corrects ? `<p>Corrects: ${entry.corrects}</p>` : ''}<p>${entry.meaning}</p></li>`,
    )
    .join('');

  return {
    date: day.date,
    say: [
      day.question,
      `Day ${S.day + 1} of ${DAYS.length}. ${phone ? 'Use the arrows or the timeline.' : 'Scroll to move through the days.'}`,
    ],
    boxes,
    faces,
    wide: W < 1100 ? 236 : 310,
    cam: { yaw: 0.2, pitch: 0.1, dist: 21, cy: height / 2, flat: 0 },
    right: `<div><h2>Known by the evening</h2><p class="big">${day.evening}</p></div><div><h2>${detailed ? 'What happened' : 'What it means'}</h2><ul class="mean">${meaning}</ul></div>`,
    left: `<div class="chp" role="group" aria-label="Chapter">${CHAPTERS.map((item, i) => `<button ${at('chapter', i, i === chapter)} style="--c:${CHAPTER_COLOURS[i % CHAPTER_COLOURS.length]}"><i></i>${item.name}</button>`).join('')}</div>`,
    dial: rail('day', timeline(), S.day, 'Day'),
  };
}

function timeline() {
  return DAYS.map((day, i) => ({
    n: dayNumber(day.date),
    m:
      i === 0 || monthName(day.date) !== monthName(DAYS[i - 1].date)
        ? monthName(day.date)
        : '',
    p: DAYS.length === 1 ? 0.5 : i / (DAYS.length - 1),
    c: `day${hasRegression(day) ? ' reg' : ''}`,
    x: `aria-label="${longDate(day.date)}: ${day.headline}" data-tip="${day.headline}"`,
    dc: chapterColour(day.date),
  }));
}

export function goToDay(index) {
  const next = clamp(index, 0, DAYS.length - 1);
  if (next === S.day || !DAYS.length) return;
  stop();
  S.day = next;
  show();
}

/* Scrolling moves one day at a time, however hard the trackpad is pushed. */
let scrolled = 0;
let lastMove = 0;
addEventListener(
  'wheel',
  (event) => {
    if (S.section !== 'journal' || W < 760) return;
    if (event.target.closest?.('#right,#left')) return;
    event.preventDefault();
    const now = performance.now();
    if (now - lastMove < 340) return;
    const { deltaX, deltaY } = event;
    scrolled += Math.abs(deltaY) > Math.abs(deltaX) ? deltaY : deltaX;
    if (Math.abs(scrolled) > 36) {
      goToDay(S.day + Math.sign(scrolled));
      scrolled = 0;
      lastMove = now;
    }
  },
  { passive: false },
);

/* ---- playback ---- */
let playing = null;

const progress = (value) => $('#pc').style.setProperty('--f', value);

export function stop() {
  playing = null;
  progress(0);
}

function play() {
  if (playing) {
    playing.paused = false;
    playing.last = performance.now();
  } else {
    if (S.day >= DAYS.length - 1) S.day = 0;
    playing = {
      from: S.day,
      elapsed: 0,
      last: performance.now(),
      paused: false,
    };
    show();
  }
  wake();
}

hooks.tick = () => {
  if (!playing || playing.paused) return false;
  if (S.section !== 'journal') {
    stop();
    return false;
  }
  const now = performance.now();
  playing.elapsed += Math.min(100, now - playing.last);
  playing.last = now;
  const total = (DAYS.length - 1 - playing.from) * MS_PER_DAY;
  progress(clamp(playing.elapsed / total, 0, 1));
  const day = Math.min(
    DAYS.length - 1,
    playing.from + Math.floor(playing.elapsed / MS_PER_DAY),
  );
  if (day !== S.day) {
    S.day = day;
    queueMicrotask(show);
  }
  if (playing.elapsed >= total) {
    stop();
    queueMicrotask(show);
  }
  return true;
};

const ICONS = {
  prev: '<path d="M14.5 5.5L8 12l6.5 6.5"/>',
  next: '<path d="M9.5 5.5L16 12l-6.5 6.5"/>',
  play: '<path d="M8 5.5v13l10.5-6.5z" fill="currentColor"/>',
  pause: '<path d="M8 6v12M16 6v12" stroke-width="3.2"/>',
  reset: '<path d="M5.5 9A7.5 7.5 0 1 1 4.5 13M5 4.5V9.3h4.8"/>',
  view: '<path d="M12 3l8 4.5v9L12 21l-8-4.5v-9zM12 12l8-4.5M12 12L4 7.5M12 12v9"/>',
};
const RING =
  '<svg class="ring" viewBox="0 0 44 44" aria-hidden="true"><circle cx="22" cy="22" r="20.5"/><circle class="p" cx="22" cy="22" r="20.5" pathLength="1"/></svg>';

const button = (action, label) =>
  `<button data-play="${action}" aria-label="${label}" title="${label}">${action === 'play' || action === 'pause' ? RING : ''}<svg viewBox="0 0 24 24" aria-hidden="true">${ICONS[action]}</svg></button>`;

/** Buttons for moving through the days and for undoing a turned view. */
export function playbackButtons(turned) {
  const buttons = [];
  if (turned) buttons.push(button('view', 'Reset the view'));
  if (S.section === 'journal' && DAYS.length > 1) {
    buttons.push(button('prev', 'Previous day'), button('next', 'Next day'));
    if (!calm) {
      if (playing) buttons.push(button('reset', 'Back to the start'));
      buttons.push(
        playing && !playing.paused
          ? button('pause', 'Pause')
          : button('play', playing ? 'Continue' : 'Play the journal'),
      );
    }
  }
  return buttons.join('');
}

export function playback(action) {
  if (action === 'prev') goToDay(S.day - 1);
  else if (action === 'next') goToDay(S.day + 1);
  else if (action === 'play') play();
  else if (action === 'pause') playing.paused = true;
  else if (action === 'reset') {
    playing = { from: 0, elapsed: 0, last: 0, paused: true };
    progress(0);
    S.day = 0;
    show();
  }
}
