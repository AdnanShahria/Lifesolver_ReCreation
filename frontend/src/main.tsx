import React from 'react';
import ReactDOM from 'react-dom/client';
import { PersistQueryClientProvider } from '@tanstack/react-query-persist-client';
import { queryClient } from './_core/queryClient';
import { idbPersister, requestPersistentStorage } from './_core/offline/idbPersister';
import { initOfflineSyncLifecycle } from './_core/offline/syncQueue';
import { registerServiceWorker } from './_core/offline/registerSw';
import { PwaProvider } from './_core/pwa/PwaContext';
import { AuthProvider } from './_core/AuthContext';
import { ThemeProvider } from './_core/ThemeContext';
import { AIProvider } from './_core/AIContext';
import { LanguageProvider } from './_core/LanguageContext';
import { DirectionProvider } from './components/foundations/direction/direction';
import { Toaster } from './components/base/toast/toast';
import App from './App';
import './index.css';
import { setupVisualViewportSync } from './utils/visual-viewport';

setupVisualViewportSync();
initOfflineSyncLifecycle();
registerServiceWorker();
void requestPersistentStorage();

ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>
    <PersistQueryClientProvider
      client={queryClient}
      persistOptions={{
        persister: idbPersister,
        maxAge: 1000 * 60 * 60 * 24 * 30,
        buster: 'ls-v3.2',
        dehydrateOptions: {
          shouldDehydrateQuery: (query) => query.state.status === 'success'
        }
      }}
    >
      <PwaProvider>
        <ThemeProvider>
          <AuthProvider>
            <AIProvider>
              <LanguageProvider>
                <DirectionProvider locale="en-US">
                  <App />
                  <Toaster position="bottom-end" limit={3} />
                </DirectionProvider>
              </LanguageProvider>
            </AIProvider>
          </AuthProvider>
        </ThemeProvider>
      </PwaProvider>
    </PersistQueryClientProvider>
  </React.StrictMode>
);
