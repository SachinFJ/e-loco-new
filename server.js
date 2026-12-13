async function start() {
  process.env.NODE_ENV ??= 'production';
  const { migrateSchema } = await import('./server/src/schema.js');
  await migrateSchema();
  await import('./server/src/index.js');
}

start().catch((error) => {
  console.error('Electric Loco TSD startup failed', error.code || error.name);
  process.exit(1);
});
