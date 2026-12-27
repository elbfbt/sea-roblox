import fs from 'node:fs';
import path from 'node:path';
import { parseWithRecovery } from 'luau-parser';

const root = path.resolve(import.meta.dirname, '..', 'src');
const failures = [];

function visit(node, file, errors) {
  if (!node || typeof node !== 'object') return;
  if (node.type === 'ErrorStatement') errors.push(`line ${node.line.start}`);
  for (const [key, value] of Object.entries(node)) {
    if (key === 'comments') continue;
    if (Array.isArray(value)) {
      for (const item of value) visit(item, file, errors);
    } else if (value && typeof value === 'object') {
      visit(value, file, errors);
    }
  }
}

function walk(directory) {
  for (const name of fs.readdirSync(directory)) {
    const file = path.join(directory, name);
    const stat = fs.statSync(file);
    if (stat.isDirectory()) {
      walk(file);
    } else if (file.endsWith('.luau')) {
      const errors = [];
      const result = parseWithRecovery(fs.readFileSync(file, 'utf8'));
      visit(result.program || result, file, errors);
      if (errors.length) failures.push(`${path.relative(root, file)}: ${errors.join(', ')}`);
    }
  }
}

walk(root);
if (failures.length) {
  console.error(failures.join('\n'));
  process.exitCode = 1;
} else {
  console.log('All Luau files parsed successfully.');
}
