#!/usr/bin/env node
// Merge multiple Postman v2.1.0 collections into one. Each input collection
// becomes a top-level folder named after the source collection.
//
//   merge-postman-collections.mjs <inputDir> <outputFile> [--name "Merged"]
//
// Yaak imports Postman v2.1.0 natively; after running this, import the output
// file via Yaak: File -> Import -> pick the file, then choose the workspace.

import { readdir, readFile, writeFile } from 'node:fs/promises';
import { join, basename } from 'node:path';
import { randomUUID } from 'node:crypto';

const args = process.argv.slice(2);
const positional = args.filter((a) => !a.startsWith('--'));
const flagIdx = args.indexOf('--name');
const mergedName = flagIdx >= 0 ? args[flagIdx + 1] : 'Merged Postman Collections';

const [inputDir, outputFile] = positional;
if (!inputDir || !outputFile) {
  console.error('Usage: merge-postman-collections.mjs <inputDir> <outputFile> [--name "Merged"]');
  process.exit(1);
}

const SCHEMA = 'https://schema.getpostman.com/json/collection/v2.1.0/collection.json';

const entries = await readdir(inputDir);
const collectionFiles = entries.filter((f) => f.endsWith('.postman_collection.json')).sort();

if (collectionFiles.length === 0) {
  console.error(`No *.postman_collection.json files found in ${inputDir}`);
  process.exit(1);
}

const folders = [];
const collisions = [];

for (const file of collectionFiles) {
  const raw = await readFile(join(inputDir, file), 'utf8');
  const col = JSON.parse(raw);
  const folderName = col?.info?.name ?? basename(file, '.postman_collection.json');

  // Each source collection becomes a folder. We pull through the parts Postman
  // v2.1.0 lets a folder carry: item, auth, event, variable, description.
  const folder = {
    name: folderName,
    description: col?.info?.description,
    item: col?.item ?? [],
  };
  if (col?.auth) folder.auth = col.auth;
  if (col?.event) folder.event = col.event;
  if (Array.isArray(col?.variable) && col.variable.length) {
    folder.variable = col.variable;
    collisions.push({ folder: folderName, variables: col.variable.map((v) => v.key) });
  }

  folders.push(folder);
  console.log(`  + ${file} -> folder "${folderName}" (${folder.item.length} items)`);
}

const merged = {
  info: {
    _postman_id: randomUUID(),
    name: mergedName,
    schema: SCHEMA,
    _exporter_id: 'merge-postman-collections.mjs',
  },
  item: folders,
};

await writeFile(outputFile, JSON.stringify(merged, null, 2));
console.log(`\nWrote ${outputFile}`);
console.log(`  ${folders.length} folders, ${folders.reduce((n, f) => n + f.item.length, 0)} top-level items`);

if (collisions.length) {
  console.log('\nCollection-level variables preserved per-folder (Postman folder scope):');
  for (const c of collisions) {
    console.log(`  ${c.folder}: ${c.variables.join(', ')}`);
  }
  console.log('\nNote: Yaak resolves folder-scoped variables; verify after import.');
}
