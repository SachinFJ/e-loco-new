import { createWriteStream } from 'node:fs';
import { readFile } from 'node:fs/promises';
import { Readable } from 'node:stream';
import { pipeline } from 'node:stream/promises';
import { createGzip } from 'node:zlib';
import pg from 'pg';

const [destination] = process.argv.slice(2);
const connectionString = process.env.POSTGRES_URL || process.env.DATABASE_URL;
if (!connectionString || !destination?.endsWith('.sql.gz')) {
  throw new Error('Set POSTGRES_URL and provide a new output path ending in .sql.gz.');
}

const source = new pg.Client({ connectionString });
const columns = [
  'id', 'article_key', 'locale', 'family', 'section', 'title', 'fault_code', 'body_html',
  'search_text', 'source_label', 'source_file', 'published', 'edited_at', 'fault_groups',
  'directory_group', 'directory_order', 'quiz_data',
];

function sqlValue(value) {
  if (value == null) return 'NULL';
  if (typeof value === 'boolean') return Number(value);
  if (typeof value === 'number') return value;
  if (Buffer.isBuffer(value)) return `X'${value.toString('hex')}'`;
  const text = value instanceof Date
    ? value.toISOString().slice(0, 23).replace('T', ' ')
    : typeof value === 'string' ? value : JSON.stringify(value);
  return `CONVERT(X'${Buffer.from(text).toString('hex')}' USING utf8mb4)`;
}

function insert(table, fields, values) {
  return `INSERT INTO ${table} (${fields.join(', ')}) VALUES (${values.map(sqlValue).join(', ')});\n`;
}

async function* exportCatalog() {
  yield await readFile(new URL('../migrations/001-initial.sql', import.meta.url), 'utf8');
  yield '\nSTART TRANSACTION;\n';
  const { rows: [catalog] } = await source.query('SELECT revision FROM tsd_catalog WHERE id = 1');
  const { rows: entries } = await source.query(`SELECT ${columns.join(', ')} FROM tsd_entries ORDER BY id`);
  for (const entry of entries) yield insert('tsd_entries', columns, columns.map((name) => entry[name]));

  const mediaFields = ['id', 'content_type', 'bytes'];
  await source.query('DECLARE media_export CURSOR FOR SELECT id, content_type, bytes FROM tsd_media ORDER BY id');
  let count = 0;
  while (true) {
    const { rows } = await source.query('FETCH FORWARD 8 FROM media_export');
    if (!rows.length) break;
    for (const media of rows) yield insert('tsd_media', mediaFields, mediaFields.map((name) => media[name]));
    count += rows.length;
  }
  yield `UPDATE tsd_catalog SET revision = GREATEST(revision, ${catalog.revision}, 1) WHERE id = 1;\nCOMMIT;\n`;
  console.log(`Exported ${entries.length} catalog entries and ${count} media files.`);
}

try {
  await source.connect();
  await source.query('BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY');
  await pipeline(
    Readable.from(exportCatalog()),
    createGzip(),
    createWriteStream(destination, { flags: 'wx' }),
  );
  await source.query('COMMIT');
} finally {
  await source.end();
}
