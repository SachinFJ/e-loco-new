import { pool } from './db.js';
import { migrateSchema } from './schema.js';

try {
  await migrateSchema();
  console.log('MySQL schema ready.');
} finally {
  await pool.end();
}
