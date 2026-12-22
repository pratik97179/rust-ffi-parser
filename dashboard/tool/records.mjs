import { createHash } from 'node:crypto';
import { existsSync, readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

export const ENTRY_KINDS = [
  'note',
  'change',
  'result',
  'regression',
  'decision',
  'milestone',
  'correction',
];

const STATUSES = ['planned', 'running', 'decided'];
const OUTCOMES = ['kept', 'reverted'];

/** Required and optional fields for each folder of records. */
const SCHEMA = {
  days: { required: ['question', 'headline', 'evening'], optional: [] },
  entries: {
    required: ['at', 'kind', 'meaning'],
    optional: ['experiment', 'corrects', 'runs'],
    body: true,
  },
  experiments: {
    required: ['title', 'question', 'change', 'compares', 'status', 'order'],
    optional: ['at', 'expectation', 'verdict', 'gotWorse', 'lesson', 'runs'],
  },
  documents: { required: ['question', 'answer', 'why', 'order'], optional: [] },
  decisions: {
    required: ['at', 'document', 'title', 'situation', 'outcome', 'followed'],
    optional: ['supersededBy', 'experiment'],
    body: true,
  },
};

/**
 * Reads every record under `root`.
 *
 * Returns the records with a list of problems. Callers must not use the
 * records when the list is not empty.
 */
export function loadJournal(root) {
  const problems = [];
  const journal = { runs: {} };

  for (const [folder, schema] of Object.entries(SCHEMA)) {
    journal[folder] = {};
    for (const file of filesIn(join(root, folder), '.md')) {
      const path = `${folder}/${file}`;
      const text = readFileSync(join(root, path), 'utf8');
      const record = parseRecord(text, path, schema, problems);
      if (record) journal[folder][record.id] = record;
    }
  }
  for (const file of filesIn(join(root, 'runs'), '.json')) {
    const path = `runs/${file}`;
    const text = readFileSync(join(root, path), 'utf8');
    const id = file.slice(0, -'.json'.length);
    const run = parseJson(text, path, problems);
    if (run && run.runId !== id)
      problems.push(`${path}: runId must be "${id}"`);
    journal.runs[id] = { ...run, id, path, hash: hash(text), locks: true };
  }

  const projectPath = join(root, 'project.json');
  if (existsSync(projectPath)) {
    journal.project = parseJson(
      readFileSync(projectPath, 'utf8'),
      'project.json',
      problems,
    );
  } else {
    problems.push('project.json: file is missing');
  }

  checkValues(journal, problems);
  checkLinks(journal, problems);
  return { journal, problems };
}

/** Compares records with the hashes stored when they were published. */
export function checkHistory(journal, published) {
  const problems = [];
  const current = allRecords(journal);
  for (const [path, expected] of Object.entries(published)) {
    const record = current.get(path);
    if (!record) {
      problems.push(`${path}: published record is missing`);
    } else if (record.hash !== expected) {
      problems.push(
        `${path}: published record was edited. Restore it and add a correction entry instead`,
      );
    }
  }
  return problems;
}

/** Adds hashes for finished records that are not yet published. */
export function publish(journal, published) {
  const result = { ...published };
  for (const [path, record] of allRecords(journal)) {
    if (record.locks && !(path in result)) result[path] = record.hash;
  }
  return result;
}

export function allRecords(journal) {
  const records = new Map();
  for (const folder of [...Object.keys(SCHEMA), 'runs']) {
    for (const record of Object.values(journal[folder])) {
      records.set(record.path, record);
    }
  }
  return records;
}

function filesIn(folder, extension) {
  if (!existsSync(folder)) return [];
  return readdirSync(folder)
    .filter((name) => name.endsWith(extension))
    .sort();
}

function parseJson(text, path, problems) {
  try {
    return JSON.parse(text);
  } catch (error) {
    problems.push(`${path}: ${error.message}`);
    return null;
  }
}

/** Header values are plain text. `runs` and `compares` are comma-separated. */
function parseRecord(text, path, schema, problems) {
  const match = /^---\n([\s\S]*?)\n---\n?([\s\S]*)$/.exec(text);
  if (!match) {
    problems.push(`${path}: must start with a header between --- lines`);
    return null;
  }
  const record = { id: path.split('/')[1].slice(0, -'.md'.length), path };
  const allowed = [...schema.required, ...schema.optional];
  for (const line of match[1].split('\n')) {
    const field = /^(\w+): (.+)$/.exec(line);
    if (!field) {
      problems.push(`${path}: cannot read header line "${line}"`);
      continue;
    }
    const [, key, value] = field;
    if (!allowed.includes(key))
      problems.push(`${path}: unknown field "${key}"`);
    else if (key in record) problems.push(`${path}: "${key}" appears twice`);
    else record[key] = value.trim();
  }
  for (const key of schema.required) {
    if (!record[key]) problems.push(`${path}: "${key}" is missing`);
  }
  for (const key of ['runs', 'compares']) {
    if (record[key]) record[key] = record[key].split(/,\s*/);
  }
  if (schema.body) record.body = match[2].trim();
  else if (match[2].trim())
    problems.push(`${path}: text below the header is not used`);
  if (text.includes('{{')) {
    problems.push(`${path}: measurement references are not supported yet`);
  }

  // Replacing a decision only adds a link, so that line is not part of the hash.
  record.hash = hash(text.replace(/^supersededBy: .*\n/m, ''));
  return record;
}

function checkValues(journal, problems) {
  const oneOf = (record, key, values) => {
    if (record[key] && !values.includes(record[key])) {
      problems.push(
        `${record.path}: unknown ${key} "${record[key]}". Use ${values.join(', ')}`,
      );
    }
  };
  const validTime = (record) => {
    const time = /^\d{4}-\d\d-\d\dT\d\d:\d\d[+-]\d\d:\d\d$/;
    if (
      record.at &&
      (!time.test(record.at) || Number.isNaN(Date.parse(record.at)))
    ) {
      problems.push(
        `${record.path}: "at" must look like 2026-12-22T14:40+05:30`,
      );
    }
  };

  const days = Object.keys(journal.days).sort();
  for (const day of Object.values(journal.days)) {
    if (!/^\d{4}-\d\d-\d\d$/.test(day.id)) {
      problems.push(`${day.path}: file name must be a date`);
    }
    // The latest day is still being written.
    day.locks = day.id !== days.at(-1);
  }
  for (const entry of Object.values(journal.entries)) {
    oneOf(entry, 'kind', ENTRY_KINDS);
    validTime(entry);
    entry.locks = true;
    const [heading, ...rest] = (entry.body ?? '').split('\n');
    entry.title = /^# (.+)$/.exec(heading)?.[1];
    entry.text = rest.join(' ').replace(/\s+/g, ' ').trim();
    if (!entry.title)
      problems.push(`${entry.path}: text must start with "# Title"`);
    if (!entry.text)
      problems.push(`${entry.path}: text below the title is missing`);
    if (entry.kind === 'correction' && !entry.corrects) {
      problems.push(
        `${entry.path}: a correction must name the entry it corrects`,
      );
    }
  }
  for (const experiment of Object.values(journal.experiments)) {
    oneOf(experiment, 'status', STATUSES);
    validTime(experiment);
    experiment.locks = experiment.status === 'decided';
    const needed = {
      planned: [],
      running: ['at', 'expectation'],
      decided: ['at', 'expectation', 'verdict', 'gotWorse', 'lesson', 'runs'],
    }[experiment.status];
    for (const key of needed ?? []) {
      if (!experiment[key]) {
        problems.push(
          `${experiment.path}: "${key}" is required once it is ${experiment.status}`,
        );
      }
    }
  }
  for (const decision of Object.values(journal.decisions)) {
    oneOf(decision, 'outcome', OUTCOMES);
    validTime(decision);
    decision.locks = true;
    decision.options = parseOptions(decision, problems);
  }
}

/** Options are sections: "## Name" or "## Name (chosen)", then Gain and Cost. */
function parseOptions(decision, problems) {
  const options = (decision.body ?? '')
    .split(/^## /m)
    .slice(1)
    .map((section) => {
      const [heading, ...lines] = section.trim().split('\n');
      const find = (label) =>
        lines
          .find((line) => line.startsWith(`${label}: `))
          ?.slice(label.length + 2);
      return {
        name: heading.replace(/ \(chosen\)$/, ''),
        chosen: heading.endsWith(' (chosen)'),
        gain: find('Gain'),
        cost: find('Cost'),
      };
    });
  if (options.length < 2)
    problems.push(`${decision.path}: needs at least two options`);
  if (options.filter((option) => option.chosen).length !== 1) {
    problems.push(
      `${decision.path}: exactly one option must be marked (chosen)`,
    );
  }
  for (const option of options) {
    if (!option.gain || !option.cost) {
      problems.push(
        `${decision.path}: option "${option.name}" needs Gain and Cost`,
      );
    }
  }
  return options;
}

function checkLinks(journal, problems) {
  const link = (record, key, folder) => {
    for (const id of [record[key] ?? []].flat()) {
      if (!Object.hasOwn(journal[folder], id)) {
        problems.push(`${record.path}: ${key} "${id}" does not exist`);
      }
    }
  };
  const hasDay = (record) => {
    if (record.at && !journal.days[record.at.slice(0, 10)]) {
      problems.push(
        `${record.path}: days/${record.at.slice(0, 10)}.md does not exist`,
      );
    }
  };
  for (const entry of Object.values(journal.entries)) {
    link(entry, 'experiment', 'experiments');
    link(entry, 'corrects', 'entries');
    link(entry, 'runs', 'runs');
    hasDay(entry);
  }
  for (const experiment of Object.values(journal.experiments)) {
    link(experiment, 'runs', 'runs');
  }
  for (const decision of Object.values(journal.decisions)) {
    link(decision, 'document', 'documents');
    link(decision, 'supersededBy', 'decisions');
    link(decision, 'experiment', 'experiments');
  }
  for (const document of Object.values(journal.documents)) {
    const count = Object.values(journal.decisions).filter(
      (decision) => decision.document === document.id,
    ).length;
    if (count < 1 || count > 3) {
      problems.push(
        `${document.path}: must hold 1 to 3 decisions, found ${count}`,
      );
    }
  }
  for (const day of Object.values(journal.days)) {
    const used = Object.values(journal.entries).some((entry) =>
      entry.at?.startsWith(day.id),
    );
    if (!used) problems.push(`${day.path}: has no entries`);
  }
}

function hash(text) {
  return createHash('sha256').update(text).digest('hex');
}
