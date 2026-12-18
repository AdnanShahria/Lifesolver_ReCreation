import { defineConfig, type Plugin } from 'vite';
import react from '@vitejs/plugin-react';
import tailwindcss from '@tailwindcss/vite';
import fs from 'node:fs';
import path from 'node:path';

/**
 * Stamps each production build's `dist/sw.js` with a unique build token and
 * updates CACHE_VERSION so Cloudflare / browsers immediately detect every new push.
 */
function swBuildStampPlugin(): Plugin {
  return {
    name: 'lifesolver-sw-build-stamp',
    apply: 'build',
    closeBundle() {
      const swPath = path.resolve(__dirname, 'dist', 'sw.js');
      if (!fs.existsSync(swPath)) return;
      const pkgPath = path.resolve(__dirname, 'package.json');
      let pkgVer = '3.2.0';
      try {
        pkgVer = JSON.parse(fs.readFileSync(pkgPath, 'utf8')).version || pkgVer;
      } catch {
        // Fallback to default version
      }
      const stamp = `${pkgVer}-${Date.now().toString(36)}`;
      const raw = fs.readFileSync(swPath, 'utf8');
      const stamped = raw.replace(
        /const CACHE_VERSION = '[^']+';/,
        `const CACHE_VERSION = 'ls-v${stamp}';`
      );
      fs.writeFileSync(swPath, stamped, 'utf8');
    }
  };
}

export default defineConfig({
  plugins: [
    react(),
    tailwindcss(),
    swBuildStampPlugin()
  ],
  resolve: {
    alias: {
      '@': path.resolve(__dirname, './src')
    }
  },
  build: {
    target: 'es2022',
    cssCodeSplit: true,
    chunkSizeWarningLimit: 900,
    rollupOptions: {
      output: {
        manualChunks(id) {
          if (!id.includes('node_modules')) return;

          if (id.includes('pdfjs-dist') || id.includes('jspdf') || id.includes('html2canvas')) {
            return 'vendor-pdf';
          }
          if (id.includes('recharts') || id.includes('d3-')) {
            return 'vendor-charts';
          }
          if (id.includes('@dnd-kit')) {
            return 'vendor-dnd';
          }
          if (id.includes('motion') || id.includes('framer-motion')) {
            return 'vendor-motion';
          }
          if (id.includes('@tanstack/react-query') || id.includes('idb-keyval')) {
            return 'vendor-query';
          }
          if (id.includes('react-markdown') || id.includes('remark-') || id.includes('unified') || id.includes('mdast')) {
            return 'vendor-markdown';
          }
          if (id.includes('@radix-ui') || id.includes('react-aria-components') || id.includes('@internationalized') || id.includes('lucide-react') || id.includes('@remixicon')) {
            return 'vendor-ui';
          }
          if (id.includes('react-dom') || id.includes('react-router') || id.includes('/react/')) {
            return 'vendor-react';
          }
        }
      }
    }
  },
  server: {
    host: '127.0.0.1',
    port: 5173,
    proxy: {
      '/api': {
        target: 'http://127.0.0.1:8788',
        changeOrigin: true
      },
      '/adm/api': {
        target: 'http://127.0.0.1:8788',
        changeOrigin: true
      }
    }
  }
});
