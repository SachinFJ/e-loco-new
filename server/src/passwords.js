import { randomBytes, scrypt, timingSafeEqual } from 'node:crypto';
import { promisify } from 'node:util';
import { z } from 'zod';

const deriveKey = promisify(scrypt);
const cost = { N: 32768, r: 8, p: 3, maxmem: 64 * 1024 * 1024 };
const emptyHash = '0'.repeat(32) + ':' + '0'.repeat(128);

export const emailInput = z.string().trim().max(254).email().transform((email) => email.toLowerCase());
export const passwordInput = z.string().min(12).max(256);

export async function hashPassword(password) {
  const salt = randomBytes(16).toString('hex');
  const key = await deriveKey(password, salt, 64, cost);
  return `${salt}:${key.toString('hex')}`;
}

export async function verifyPassword(password, passwordHash) {
  const [salt, digest] = (passwordHash || emptyHash).split(':');
  const key = await deriveKey(password, salt, 64, cost);
  return timingSafeEqual(key, Buffer.from(digest, 'hex')) && Boolean(passwordHash);
}
