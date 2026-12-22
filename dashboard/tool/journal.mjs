#!/usr/bin/env node
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

import { allRecords, checkHistory, loadJournal, publish } from './records.mjs';
import { siteData } from './site-data.mjs';

const USAGE = `Usage: node dashboard/tool/journal.mjs <command> <journal folder> [output file]

  check    Validate records, links and published history
  publish  Check, then lock finished records so they cannot change
  build    Check, then write the website data`;

const defaultOutput = join(
  dirname(fileURLToPath(import.meta.url)),
  '../data/site.json',
);

const [command, folder, output = defaultOutput] = process.argv.slice(2);
if (!['check', 'publish', 'build'].includes(command) || !folder) {
  console.error(USAGE);
  process.exit(2);
}

const root = resolve(folder);
const lockPath = join(root, 'published.json');
const published = existsSync(lockPath)
  ? JSON.parse(readFileSync(lockPath, 'utf8'))
  : {};

const { journal, problems } = loadJournal(root);
problems.push(...checkHistory(journal, published));
if (problems.length > 0) {
  console.error(`Journal has ${problems.length} problem(s):`);
  for (const problem of problems) console.error(`  ${problem}`);
  process.exit(1);
}

const waiting = [...allRecords(journal).values()].filter(
  (record) => record.locks && !(record.path in published),
).length;

if (command === 'publish') {
  const locked = publish(journal, published);
  writeFileSync(lockPath, `${JSON.stringify(locked, null, 2)}\n`);
  console.log(`Published ${waiting} new record(s).`);
} else {
  if (command === 'build') {
    mkdirSync(dirname(output), { recursive: true });
    writeFileSync(output, `${JSON.stringify(siteData(journal), null, 2)}\n`);
    console.log(`Wrote ${output}`);
  }
  console.log(
    `Journal is valid. ${waiting} finished record(s) not yet published.`,
  );
}
