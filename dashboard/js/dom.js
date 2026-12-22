export const $ = (selector, root = document) => root.querySelector(selector);
export const $$ = (selector, root = document) => [
  ...root.querySelectorAll(selector),
];
export const clamp = (value, low, high) => Math.max(low, Math.min(high, value));

/** True when the reader asked for reduced motion. */
export const calm = matchMedia('(prefers-reduced-motion:reduce)').matches;
