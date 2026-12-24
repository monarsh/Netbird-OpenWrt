import { defineConfig } from 'vite'
import vue from '@vitejs/plugin-vue'

// VuCI gives Vue to its pages as a global variable, so replace the import.
const globalVue = {
  name: 'global-vue',
  renderChunk: code => code.replace(
    /import\s*\{([^}]*)\}\s*from\s*["']vue["'];?/g,
    (_, names) => `const {${names.replace(/\s+as\s+/g, ': ')}} = window.Vue;`
  )
}

export default defineConfig({
  plugins: [vue({ isProduction: true }), globalVue],
  define: { 'process.env.NODE_ENV': '"production"' },
  build: {
    outDir: 'dest',
    minify: false,
    lib: { entry: 'src/Netbird.vue', formats: ['es'], fileName: () => 'Netbird.js' },
    rollupOptions: { external: ['vue'] }
  }
})
