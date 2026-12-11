import { randomUUID } from 'node:crypto';
import { pool } from './db.js';
import { emailInput } from './passwords.js';

export async function createBootstrapAdmin() {
  const { BOOTSTRAP_ADMIN_EMAIL, BOOTSTRAP_ADMIN_PASSWORD_HASH, ADMIN_EMAILS } = process.env;
  if (!BOOTSTRAP_ADMIN_EMAIL && !BOOTSTRAP_ADMIN_PASSWORD_HASH) return;
  const email = emailInput.parse(BOOTSTRAP_ADMIN_EMAIL);
  const admins = (ADMIN_EMAILS || '').split(',').map((value) => value.trim().toLowerCase());
  if (!admins.includes(email) || !/^[0-9a-f]{32}:[0-9a-f]{128}$/.test(BOOTSTRAP_ADMIN_PASSWORD_HASH || '')) {
    throw new Error('Bootstrap admin email and password hash are invalid');
  }
  await pool.execute(
    `INSERT INTO app_users (id, email, password_hash) VALUES (?, ?, ?)
     ON DUPLICATE KEY UPDATE email = email`,
    [randomUUID(), email, BOOTSTRAP_ADMIN_PASSWORD_HASH],
  );
}
