import { readdir, readFile } from 'node:fs/promises';
import { pool } from './db.js';

export async function migrateSchema() {
  const directory = new URL('../migrations/', import.meta.url);
  const migrations = (await readdir(directory)).filter((name) => name.endsWith('.sql')).sort();
  const client = await pool.getConnection();
  const lockName = `loco-schema:${process.env.DB_NAME}`;
  try {
    const [[{ acquired }]] = await client.execute('SELECT GET_LOCK(?, 30) AS acquired', [lockName]);
    if (acquired !== 1) throw new Error('Could not acquire the schema lock');
    for (const name of migrations) {
      const sql = await readFile(new URL(name, directory), 'utf8');
      for (const statement of sql.split(';').map((text) => text.trim()).filter(Boolean)) {
        await client.query(statement);
      }
    }
    // Older catalogs use an enum. Append at the end so the stored locomotive
    // values retain their ordinal positions. Never narrow an unfamiliar enum.
    const [[family]] = await client.query("SHOW COLUMNS FROM tsd_entries LIKE 'family'");
    if (family.Type === "enum('three-phase','conventional','emu-memu')") {
      await client.query(
        "ALTER TABLE tsd_entries MODIFY family ENUM('three-phase','conventional','emu-memu','traffic') NOT NULL",
      );
    }
  } finally {
    try {
      await client.execute('SELECT RELEASE_LOCK(?)', [lockName]);
    } finally {
      client.release();
    }
  }
}
