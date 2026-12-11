async function start() {
  process.env.NODE_ENV ??= 'production';
  const { migrateSchema } = await import('./server/src/schema.js');
  await migrateSchema();
  const { createBootstrapAdmin } = await import('./server/src/bootstrap-admin.js');
  await createBootstrapAdmin();
  await import('./server/src/index.js');
}

start().catch((error) => {
  console.error('Lectric Loco THT startup failed', error.code || error.name);
  process.exit(1);
});
