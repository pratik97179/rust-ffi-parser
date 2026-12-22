import { DAYS } from './data.js';

/** What the reader has selected. */
export const S = {
  section: 'overview',
  day: Math.max(0, DAYS.length - 1),
  experiment: 0,
  document: 0,
  /** 0: folder closed, 1: document raised, 2: options shown. */
  open: 0,
};
