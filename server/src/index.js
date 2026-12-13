import { existsSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import compression from 'compression';
import express from 'express';
import helmet from 'helmet';
import { auth } from './auth.js';
import { configureAdminAccount } from './bootstrap-admin.js';
import { books, readerBooks } from './books.js';
import { admin, catalog } from './catalog.js';
import { pool } from './db.js';

const app = express();
app.disable('x-powered-by');
if (process.env.TRUST_PROXY_HOPS) app.set('trust proxy', Number(process.env.TRUST_PROXY_HOPS));
app.use(helmet());
app.use(compression());
app.use('/api', (req, res, next) => {
  res.set('Cache-Control', 'no-store');
  next();
});
app.use('/api/admin/book-slices', books);
app.use(express.json({ limit: '200kb' }));
app.get('/api/health', async (req, res) => {
  await pool.query('SELECT 1');
  res.json({ ready: true });
});
app.use('/api/auth', auth);
app.use('/api/tsd/books', readerBooks);
app.use('/api/tsd', catalog);
app.use('/api/admin', admin);
app.use('/api', (req, res) => res.status(404).json({ error: 'route_missing' }));

const adminBuild = fileURLToPath(new URL('../../admin/dist', import.meta.url));
if (existsSync(adminBuild)) app.use(express.static(adminBuild));
app.use((error, req, res, next) => {
  if (res.headersSent) return next(error);
  if (error.type === 'entity.too.large') return res.status(413).json({ error: 'request_too_large' });
  if (error instanceof SyntaxError && error.status === 400) return res.status(400).json({ error: 'invalid_json' });
  console.error('Request failed', req.method, req.path, error.code || error.name);
  return res.status(500).json({ error: 'server_error' });
});

const host = process.env.HOST || (process.env.NODE_ENV === 'production' ? '0.0.0.0' : '127.0.0.1');
const port = Number(process.env.PORT || 8100);
await configureAdminAccount();
app.listen(port, host, () => console.log(`Electric Loco TSD API listening on http://${host}:${port}`));
