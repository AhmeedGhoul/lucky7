import react from '@vitejs/plugin-react';
import { defineConfig } from 'vite';

import { cloudflare } from "@cloudflare/vite-plugin";

// Libraries in their own files: they rarely change, so browsers keep them cached between updates.
export default defineConfig({
  plugins: [react(), cloudflare()],
  build: {
    target: 'es2020',
    rollupOptions: {
      output: {
        manualChunks: {
          react: ['react', 'react-dom', 'react-router-dom'],
          query: ['@tanstack/react-query'],
          decimal: ['decimal.js'],
        },
      },
    },
  },
});