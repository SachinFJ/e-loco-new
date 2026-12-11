import { defineConfig } from 'vite';

export default defineConfig({
  server: {
    port: 8173,
    strictPort: true,
    proxy: { '/api': 'http://127.0.0.1:8100' },
  },
});
