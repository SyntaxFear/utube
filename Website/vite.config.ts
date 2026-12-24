import tailwindcss from '@tailwindcss/vite'
import react from '@vitejs/plugin-react'
import { defineConfig } from 'vite'

export default defineConfig(({ isSsrBuild }) => ({
  plugins: [tailwindcss(), react()],
  ssr: { noExternal: true },
  build: isSsrBuild ? { copyPublicDir: false } : { rollupOptions: { input: ['index.html', 'support.html', 'privacy.html'] } },
}))
