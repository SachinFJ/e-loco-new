process.env.NODE_ENV ??= 'production';
const { migrateSchema } = await import('./server/src/schema.js');
await migrateSchema();
await import('./server/src/index.js');
