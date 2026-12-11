import { createHash, randomBytes } from 'node:crypto';
import { Router } from 'express';
import { rateLimit } from 'express-rate-limit';
import { z } from 'zod';
import { pool, transaction } from './db.js';
import { emailInput, passwordInput, verifyPassword } from './passwords.js';

const adminEmails = new Set((process.env.ADMIN_EMAILS || '').split(',').map((email) => email.trim().toLowerCase()));
const cookieName = 'lectric_loco_admin';
const cookieFlags = { httpOnly: true, sameSite: 'strict', secure: process.env.NODE_ENV === 'production', path: '/api' };
const loginInput = z.object({
  email: emailInput,
  password: passwordInput,
  audience: z.enum(['app', 'admin']).default('app'),
});
const loginLimit = rateLimit({
  windowMs: 15 * 60_000,
  limit: 20,
  standardHeaders: 'draft-8',
  legacyHeaders: false,
  message: { error: 'too_many_requests' },
});

const tokenHash = (token) => createHash('sha256').update(token).digest('hex');

function publicUser(user) {
  return { id: user.id, email: user.email, name: user.name, cmsId: user.cms_id };
}

function requestToken(req, audience) {
  if (audience === 'admin') {
    return (req.headers.cookie || '').split(';').map((part) => part.trim())
      .find((part) => part.startsWith(cookieName + '='))?.slice(cookieName.length + 1);
  }
  return req.get('Authorization')?.match(/^Bearer ([A-Za-z0-9_-]+)$/i)?.[1];
}

export function requireSession(audience = 'app') {
  return async (req, res, next) => {
    const token = requestToken(req, audience);
    if (!token || !/^[A-Za-z0-9_-]{43}$/.test(token)) return res.status(401).json({ error: 'sign_in_required' });
    const digest = tokenHash(token);
    const [[user]] = await pool.execute(
      `SELECT u.id, u.email, u.name, u.cms_id FROM app_users u JOIN user_sessions s ON s.user_id = u.id
       WHERE s.token_hash = ? AND s.audience = ? AND s.expires_at > UTC_TIMESTAMP(3)`, [digest, audience],
    );
    if (!user || (audience === 'admin' && !adminEmails.has(user.email))) {
      return res.status(401).json({ error: 'sign_in_required' });
    }
    req.user = user;
    req.sessionHash = digest;
    next();
  };
}

export const auth = Router();

auth.post('/login', loginLimit, async (req, res) => {
  const input = loginInput.safeParse(req.body);
  if (!input.success) return res.status(401).json({ error: 'invalid_credentials' });
  const { email, audience, password } = input.data;
  const [[candidate]] = await pool.execute(
    'SELECT id, password_hash FROM app_users WHERE email = ?', [email],
  );
  const valid = await verifyPassword(password, candidate?.password_hash);
  if (!valid || (audience === 'admin' && !adminEmails.has(email))) {
    return res.status(401).json({ error: 'invalid_credentials' });
  }

  const days = audience === 'admin' ? 1 : 30;
  const token = randomBytes(32).toString('base64url');
  const expiresAt = new Date(Date.now() + days * 86_400_000);
  const result = await transaction(async (client) => {
    const [[user]] = await client.execute(
      'SELECT id, email, name, cms_id FROM app_users WHERE id = ? AND password_hash = ? LOCK IN SHARE MODE',
      [candidate.id, candidate.password_hash],
    );
    if (!user) return null;
    await client.execute(
      `INSERT INTO user_sessions (token_hash, user_id, audience, expires_at)
       VALUES (?, ?, ?, ?)`,
      [tokenHash(token), user.id, audience, expiresAt],
    );
    return { user: publicUser(user), expiresAt };
  });
  if (!result) return res.status(401).json({ error: 'invalid_credentials' });
  if (audience === 'admin') {
    res.cookie(cookieName, token, { ...cookieFlags, maxAge: days * 86_400_000 });
    return res.json(result);
  }
  return res.json({ ...result, token });
});

auth.get('/me', requireSession(), (req, res) => res.json({ user: publicUser(req.user) }));
auth.get('/admin/me', requireSession('admin'), (req, res) => res.json({ user: publicUser(req.user) }));

const profileInput = z.object({ name: z.string().trim().max(120), cmsId: z.string().trim().max(40) });

auth.patch('/profile', requireSession(), async (req, res) => {
  const input = profileInput.safeParse(req.body);
  if (!input.success) return res.status(400).json({ error: 'invalid_profile' });
  await pool.execute(
    'UPDATE app_users SET name = ?, cms_id = ? WHERE id = ?',
    [input.data.name, input.data.cmsId, req.user.id],
  );
  res.json({ user: { ...publicUser(req.user), ...input.data } });
});

auth.post('/logout', requireSession(), async (req, res) => {
  await pool.execute('DELETE FROM user_sessions WHERE token_hash = ?', [req.sessionHash]);
  res.sendStatus(204);
});

auth.post('/admin/logout', requireSession('admin'), async (req, res) => {
  await pool.execute('DELETE FROM user_sessions WHERE token_hash = ?', [req.sessionHash]);
  res.clearCookie(cookieName, cookieFlags).sendStatus(204);
});
