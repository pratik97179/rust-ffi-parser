/** Loads the journal data and prepares it for display. */
const EMPTY = { days: [], experiments: [], documents: [], runCount: 0 };

const ENTITIES = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' };

/** Every view builds markup from these strings, so they are escaped once here. */
function escapeAll(value) {
  if (typeof value === 'string') {
    return value.replace(/[&<>"]/g, (character) => ENTITIES[character]);
  }
  if (Array.isArray(value)) return value.map(escapeAll);
  if (value && typeof value === 'object') {
    return Object.fromEntries(
      Object.entries(value).map(([key, item]) => [key, escapeAll(item)]),
    );
  }
  return value;
}

async function load() {
  const response = await fetch('data/site.json', { cache: 'no-cache' });
  // A fresh clone has no journal data until it is built.
  if (response.status === 404) return EMPTY;
  if (!response.ok) throw new Error(`Journal data: HTTP ${response.status}`);
  return escapeAll(await response.json());
}

const site = await load();

export const PROJECT = site.project ?? null;
export const DAYS = site.days;
export const EXPERIMENTS = site.experiments;
export const DOCS = site.documents;
export const RUN_COUNT = site.runCount;
export const CHAPTERS = PROJECT?.chapters ?? [];

export const KIND = {
  note: 'Note',
  change: 'Change',
  result: 'Result',
  regression: 'Regression',
  decision: 'Decision',
  milestone: 'Milestone',
  correction: 'Correction',
};

export const chosen = (decision) =>
  decision.options.find((option) => option.chosen);

export const plural = (count, noun) =>
  `${count} ${noun}${count === 1 ? '' : 's'}`;

const format = (options) => (date) =>
  new Intl.DateTimeFormat('en-GB', { ...options, timeZone: 'UTC' }).format(
    new Date(date),
  );
export const dayNumber = format({ day: 'numeric' });
export const monthName = format({ month: 'long' });
export const weekday = format({ weekday: 'short' });
export const shortDate = format({ day: 'numeric', month: 'short' });
export const longDate = format({ day: 'numeric', month: 'long' });
export const fullDate = format({
  day: 'numeric',
  month: 'long',
  year: 'numeric',
});

/** The chapter that a date belongs to: the last one that had started. */
export const chapterOf = (date) =>
  Math.max(
    0,
    CHAPTERS.findLastIndex((chapter) => chapter.from <= date),
  );
