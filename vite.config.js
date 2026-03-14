import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'

// https://vite.dev/config/
export default defineConfig({
  plugins: [react()],
  server: {
    port: 5173,
    watch: {
      ignored: ['**/agriscan_plant/**', '**/cls_data/**', '**/corn_data/**', '**/rice_data/**', '**/backend/**', '**/.venv/**', '**/data/**']
    },
    proxy: {
      // All /api/* and /analyze/* calls are forwarded to the FastAPI backend.
      // This eliminates CORS "Network Error" completely — the browser only
      // ever talks to Vite's own origin (localhost:5173).
      '/api': {
        target: 'http://localhost:5000',
        changeOrigin: true,
        secure: false,
      },
      '/analyze': {
        target: 'http://localhost:5000',
        changeOrigin: true,
        secure: false,
      },
      '/static': {
        target: 'http://localhost:5000',
        changeOrigin: true,
        secure: false,
      },
      '/temp': {
        target: 'http://localhost:5000',
        changeOrigin: true,
        secure: false,
      },
      '/docs': {
        target: 'http://localhost:5000',
        changeOrigin: true,
        secure: false,
      },
      '/yield': {
        target: 'http://localhost:5000',
        changeOrigin: true,
        secure: false,
      },
      '/soil': {
        target: 'http://localhost:5000',
        changeOrigin: true,
        secure: false,
      },
    },
  },
})
