import React from 'react';
import ReactDOM from 'react-dom/client';
import { QueryClientProvider } from '@tanstack/react-query';
import { queryClient } from './_core/queryClient';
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

ReactDOM.createRoot(document.getElementById('root')!).render(
  <React.StrictMode>
    <QueryClientProvider client={queryClient}>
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
    </QueryClientProvider>
  </React.StrictMode>
);
