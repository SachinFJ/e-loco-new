import { randomUUID } from 'node:crypto';
import { pool, transaction } from './db.js';
import { emailInput, hashPassword, passwordInput, verifyPassword } from './passwords.js';

export function adminEmails() {
  const values = [process.env.ADMIN_EMAIL, ...(process.env.ADMIN_EMAILS || '').split(',')];
  return new Set(values.filter(Boolean).map((email) => email.trim().toLowerCase()));
}

export async function configureAdminAccount() {
  const { ADMIN_EMAIL, ADMIN_PASSWORD, ADMIN_PREVIOUS_EMAIL } = process.env;
  if (ADMIN_EMAIL == null && ADMIN_PASSWORD == null) return createBootstrapAdmin();

  const email = emailInput.safeParse(ADMIN_EMAIL);
  const password = passwordInput.safeParse(ADMIN_PASSWORD);
  const previousEmail = ADMIN_PREVIOUS_EMAIL ? emailInput.safeParse(ADMIN_PREVIOUS_EMAIL) : null;
  if (!email.success || !password.success || previousEmail?.success === false) {
    throw adminError('INVALID_ADMIN_CREDENTIAL_SETTINGS');
  }

  await transaction(async (client) => {
    const [[managed]] = await client.query('SELECT user_id FROM managed_admin_account WHERE id = 1 FOR UPDATE');
    const [[target]] = await client.execute(
      'SELECT id, email, password_hash FROM app_users WHERE email = ? FOR UPDATE', [email.data],
    );
    const [[linked]] = await client.execute(
      'SELECT id, email, password_hash FROM app_users WHERE id = ? OR email = ? FOR UPDATE',
      [managed.user_id, managed.user_id ? null : previousEmail?.data ?? null],
    );
    if (previousEmail && !linked) throw adminError('MANAGED_ADMIN_PREVIOUS_ACCOUNT_MISSING');
    const account = linked || target;
    if (account && target && target.id !== account.id) {
      throw adminError('MANAGED_ADMIN_EMAIL_IN_USE');
    }

    const id = account?.id ?? randomUUID();
    if (!account) {
      await client.execute('INSERT INTO app_users (id, email, password_hash) VALUES (?, ?, ?)', [
        id, email.data, await hashPassword(password.data),
      ]);
    } else {
      const samePassword = await verifyPassword(password.data, account.password_hash);
      if (!samePassword || email.data !== account.email) {
        const hash = samePassword ? account.password_hash : await hashPassword(password.data);
        await client.execute('UPDATE app_users SET email = ?, password_hash = ? WHERE id = ?', [email.data, hash, id]);
        await client.execute('DELETE FROM user_sessions WHERE user_id = ?', [id]);
      }
    }
    if (!managed.user_id) {
      await client.execute('UPDATE managed_admin_account SET user_id = ? WHERE id = 1', [id]);
    }
  });
}

function adminError(code) {
  return Object.assign(new Error(code), { code });
}

async function createBootstrapAdmin() {
  const { BOOTSTRAP_ADMIN_EMAIL, BOOTSTRAP_ADMIN_PASSWORD_HASH } = process.env;
  if (!BOOTSTRAP_ADMIN_EMAIL && !BOOTSTRAP_ADMIN_PASSWORD_HASH) return;
  const email = emailInput.safeParse(BOOTSTRAP_ADMIN_EMAIL);
  if (!email.success || !adminEmails().has(email.data) || !/^[0-9a-f]{32}:[0-9a-f]{128}$/.test(BOOTSTRAP_ADMIN_PASSWORD_HASH || '')) {
    throw adminError('INVALID_BOOTSTRAP_ADMIN_SETTINGS');
  }
  await pool.execute(
    `INSERT INTO app_users (id, email, password_hash) VALUES (?, ?, ?)
     ON DUPLICATE KEY UPDATE email = email`,
    [randomUUID(), email.data, BOOTSTRAP_ADMIN_PASSWORD_HASH],
  );
}
