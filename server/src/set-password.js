import { randomUUID } from 'node:crypto';
import { pool, transaction } from './db.js';
import { emailInput, hashPassword, passwordInput } from './passwords.js';

try {
  const email = emailInput.safeParse(process.env.ACCOUNT_EMAIL);
  const password = passwordInput.safeParse(process.env.ACCOUNT_PASSWORD);
  if (!email.success || !password.success) {
    throw new Error('Set ACCOUNT_EMAIL and ACCOUNT_PASSWORD (12–256 characters).');
  }
  const hash = await hashPassword(password.data);
  await transaction(async (client) => {
    await client.execute(
      `INSERT INTO app_users (id, email, password_hash) VALUES (?, ?, ?)
       ON DUPLICATE KEY UPDATE password_hash = VALUES(password_hash)`,
      [randomUUID(), email.data, hash],
    );
    await client.execute(
      'DELETE FROM user_sessions WHERE user_id IN (SELECT id FROM app_users WHERE email = ?)',
      [email.data],
    );
  });
  console.log('Account password set. Existing sessions revoked.');
} finally {
  await pool.end();
}
