import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import {
  mkdirSync,
  mkdtempSync,
  readFileSync,
  rmSync,
  writeFileSync,
} from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { afterEach, beforeEach, test } from 'node:test';
import { fileURLToPath } from 'node:url';

const tool = fileURLToPath(new URL('../tool/journal.mjs', import.meta.url));

const valid = {
  'project.json': '{"question":"Q"}',
  'days/2026-01-01.md': '---\nquestion: Q\nheadline: H\nevening: E\n---\n',
  'days/2026-01-02.md': '---\nquestion: Q\nheadline: H\nevening: E\n---\n',
  'entries/first.md':
    '---\nat: 2026-01-01T10:00+05:30\nkind: result\nmeaning: M\n---\n# First\n\nWhat happened.\n',
  'entries/second.md':
    '---\nat: 2026-01-02T10:00+05:30\nkind: note\nmeaning: M\n---\n# Second\n\nMore.\n',
  'experiments/x0.md':
    '---\norder: 0\ntitle: T\nquestion: Q\nchange: C\ncompares: A, B\nstatus: planned\n---\n',
  'documents/buffer.md': '---\norder: 1\nquestion: Q\nanswer: A\nwhy: W\n---\n',
  'decisions/d01.md':
    '---\nat: 2026-01-01T11:00+05:30\ndocument: buffer\ntitle: T\nsituation: S\noutcome: kept\nfollowed: F\n---\n## One (chosen)\nGain: G\nCost: C\n\n## Two\nGain: G\nCost: C\n',
};

let root;

beforeEach(() => {
  root = mkdtempSync(join(tmpdir(), 'journal-'));
  for (const [path, text] of Object.entries(valid)) write(path, text);
});

afterEach(() => rmSync(root, { recursive: true }));

function write(path, text) {
  mkdirSync(dirname(join(root, path)), { recursive: true });
  writeFileSync(join(root, path), text);
}

function run(command) {
  const output = join(root, 'site.json');
  const result = spawnSync(process.execPath, [tool, command, root, output], {
    encoding: 'utf8',
  });
  return { status: result.status, errors: result.stderr };
}

function assertFails(command, message) {
  const result = run(command);
  assert.equal(result.status, 1, result.errors);
  assert.match(result.errors, message);
}

const site = () => JSON.parse(readFileSync(join(root, 'site.json'), 'utf8'));

test('a valid journal builds', () => {
  assert.equal(run('build').status, 0);
  assert.deepEqual(
    site().days.map((day) => day.entries.map((entry) => entry.title)),
    [['First'], ['Second']],
  );
});

test('editing a published entry stops the build', () => {
  assert.equal(run('publish').status, 0);
  write(
    'entries/first.md',
    valid['entries/first.md'].replace('happened', 'changed'),
  );
  assertFails('build', /entries\/first\.md: published record was edited/);
  assertFails('publish', /published record was edited/);
});

test('removing a published entry stops the build', () => {
  run('publish');
  rmSync(join(root, 'entries/first.md'));
  assertFails('build', /entries\/first\.md: published record is missing/);
});

test('the latest day can change until another day follows', () => {
  run('publish');
  const edit = (path) =>
    write(path, valid[path].replace('headline: H', 'headline: New'));
  edit('days/2026-01-02.md');
  assert.equal(run('build').status, 0);
  edit('days/2026-01-01.md');
  assertFails('build', /days\/2026-01-01\.md: published record was edited/);
});

test('a correction appears beside the entry it corrects', () => {
  run('publish');
  write(
    'entries/fix.md',
    '---\nat: 2026-01-02T12:00+05:30\nkind: correction\ncorrects: first\nmeaning: M\n---\n# Fixed\n\nRight value.\n',
  );
  assert.equal(run('build').status, 0);
  const original = site().days[0].entries[0];
  assert.equal(original.text, 'What happened.');
  assert.deepEqual(original.corrections, [
    { date: '2026-01-02', title: 'Fixed', text: 'Right value.' },
  ]);
});

test('a decision can be replaced without editing it', () => {
  run('publish');
  write(
    'decisions/d02.md',
    valid['decisions/d01.md'].replace('title: T', 'title: Newer'),
  );
  write(
    'decisions/d01.md',
    valid['decisions/d01.md'].replace(
      'outcome:',
      'supersededBy: d02\noutcome:',
    ),
  );
  assert.equal(run('build').status, 0);
  assert.equal(site().documents[0].decisions[0].replacedBy, 'Newer');
});

const broken = [
  [
    'an unknown kind',
    'entries/first.md',
    'kind: result',
    'kind: rumour',
    /unknown kind "rumour"/,
  ],
  [
    'a missing run',
    'entries/first.md',
    'meaning: M',
    'meaning: M\nruns: r9',
    /runs "r9" does not exist/,
  ],
  [
    'a broken link',
    'decisions/d01.md',
    'document: buffer',
    'document: gone',
    /document "gone" does not exist/,
  ],
  [
    'a link to an object property',
    'entries/first.md',
    'meaning: M',
    'meaning: M\ncorrects: toString',
    /corrects "toString" does not exist/,
  ],
  [
    'a missing field',
    'days/2026-01-01.md',
    'evening: E',
    '',
    /"evening" is missing/,
  ],
  [
    'an unknown field',
    'entries/first.md',
    'meaning: M',
    'meaning: M\nmood: good',
    /unknown field "mood"/,
  ],
  [
    'an impossible date',
    'entries/first.md',
    '2026-01-01T10',
    '2026-13-01T10',
    /"at" must look like/,
  ],
  [
    'a correction without a target',
    'entries/first.md',
    'kind: result',
    'kind: correction',
    /must name the entry/,
  ],
  [
    'two chosen options',
    'decisions/d01.md',
    '## Two',
    '## Two (chosen)',
    /exactly one option/,
  ],
  [
    'a decided experiment without evidence',
    'experiments/x0.md',
    'status: planned',
    'status: decided',
    /"runs" is required/,
  ],
];

for (const [name, path, from, to, message] of broken) {
  test(`${name} stops the build`, () => {
    write(path, valid[path].replace(from, to));
    assertFails('build', message);
  });
}
