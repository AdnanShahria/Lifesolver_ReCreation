import React, { createContext, useCallback, useContext, useState } from 'react';
import { translations, type Language } from './translations';
import { api } from './api';

export interface LocaleDefaultsResponse {
  country: string;
  currency: string;
  language: string;
  currencySymbol: string;
}

interface LanguageContextType {
  language: Language;
  setLanguage: (lang: Language) => void;
  autoDetectLanguage: () => Promise<LocaleDefaultsResponse | null>;
  t: (key: keyof typeof translations.en) => string;
}

const LanguageContext = createContext<LanguageContextType | undefined>(undefined);

function normalizeLanguage(val: string | null | undefined): Language {
  return val === 'bn' ? 'bn' : 'en';
}

export const LanguageProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [language, setLanguageState] = useState<Language>(() => {
    try {
      return normalizeLanguage(localStorage.getItem('ls_lang'));
    } catch {
      return 'en';
    }
  });

  const handleSetLanguage = useCallback((lang: Language) => {
    const normalized = normalizeLanguage(lang);
    setLanguageState(normalized);
    try {
      localStorage.setItem('ls_lang', normalized);
    } catch {
      // ignore storage errors
    }
  }, []);

  const autoDetectLanguage = useCallback(async (): Promise<LocaleDefaultsResponse | null> => {
    try {
      const defaults = await api.get<LocaleDefaultsResponse>('/api/settings/locale-defaults');
      if (defaults?.language) {
        const nextLang = normalizeLanguage(defaults.language);
        handleSetLanguage(nextLang);
      }
      return defaults;
    } catch {
      return null;
    }
  }, [handleSetLanguage]);

  const t = useCallback(
    (key: keyof typeof translations.en): string => {
      return translations[language][key] || translations.en[key] || key;
    },
    [language]
  );

  return (
    <LanguageContext.Provider
      value={{ language, setLanguage: handleSetLanguage, autoDetectLanguage, t }}
    >
      {children}
    </LanguageContext.Provider>
  );
};

export const useLanguage = () => {
  const context = useContext(LanguageContext);
  if (!context) throw new Error('useLanguage must be used within a LanguageProvider');
  return context;
};
