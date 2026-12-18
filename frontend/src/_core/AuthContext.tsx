import React, { createContext, useContext, useState, useEffect, useCallback } from 'react';
import { api, clearApiEtagCache } from './api';
import { queryClient } from './queryClient';
import { broadcastCrossTab, subscribeCrossTab } from './offline/crossTabSync';
import { clearOfflineQueryCache } from './offline/idbPersister';
import { clearOfflineSyncQueue, flushOfflineQueue, resetRemoteSyncVersions } from './offline/syncQueue';
import { clearSwApiCache } from './offline/registerSw';

const CACHE_OWNER_KEY = 'ls_cache_owner_id';

function ensureWebCacheOwner(nextUserId: string): void {
  try {
    const prevOwner = localStorage.getItem(CACHE_OWNER_KEY);
    if (prevOwner && prevOwner !== nextUserId) {
      queryClient.clear();
      clearApiEtagCache();
      clearSwApiCache();
      void clearOfflineQueryCache();
      void clearOfflineSyncQueue();
      resetRemoteSyncVersions();
    }
    localStorage.setItem(CACHE_OWNER_KEY, nextUserId);
  } catch {
    // Ignore storage errors in restricted browsing contexts
  }
}

export interface User {
  id: string;
  name: string;
  email: string;
  avatarUrl?: string | null;
  preferences?: string;
  isVerified?: boolean;
}

export interface UserSettings {
  id: string;
  userId: string;
  theme: string;
  currency: string;
  language: string;
  notificationsEnabled: number;
  monthlyBudget: number;
  dockShortcuts: string;
}

export interface UserSubscription {
  planId: 'free' | 'pro' | 'elite';
  status: string;
  currentPeriodEnd?: string | null;
  cancelAtPeriodEnd?: number;
}

interface AuthResponse {
  token: string;
  user: User;
  settings?: UserSettings | null;
  subscription?: UserSubscription | null;
  requiresVerification?: boolean;
  message?: string;
}

interface RegisterResponse {
  token?: string;
  user?: User;
  email?: string;
  name?: string;
  settings?: UserSettings | null;
  subscription?: UserSubscription | null;
  pendingRegistration?: boolean;
  requiresVerification?: boolean;
  emailDispatched?: boolean;
  message?: string;
}

interface VerifyOtpResponse {
  verified: boolean;
  purpose?: string;
  token?: string;
  user?: User;
  settings?: UserSettings | null;
  subscription?: UserSubscription | null;
  message?: string;
}

interface MeResponse {
  user: User;
  settings: UserSettings | null;
  subscription: UserSubscription | null;
}

interface AuthContextType {
  user: User | null;
  settings: UserSettings | null;
  subscription: UserSubscription | null;
  token: string | null;
  isAuthenticated: boolean;
  isLoading: boolean;
  login: (token: string, user: User) => void;
  logout: () => void;
  loginWithCredentials: (email: string, password: string) => Promise<User>;
  startGoogleAuth: (mode?: 'login' | 'register') => Promise<void>;
  exchangeGoogleOAuthCode: (oauthCode: string) => Promise<User>;
  loginWithGoogleCredential: (credential: string) => Promise<User>;
  register: (
    name: string,
    email: string,
    password: string,
  ) => Promise<{
    user: User | null;
    email: string;
    requiresVerification: boolean;
    emailDispatched: boolean;
  }>;
  verifyOtp: (email: string, otpCode: string, purpose?: 'verification' | 'reset_password' | 'detox') => Promise<boolean>;
  resendOtp: (email: string, purpose?: 'verification' | 'reset_password' | 'detox') => Promise<void>;
  forgotPassword: (email: string) => Promise<void>;
  resetPassword: (email: string, otpCode: string, newPassword: string) => Promise<void>;
  refreshUser: () => Promise<void>;
  updateProfile: (data: { name?: string; avatarUrl?: string | null; preferences?: string }) => Promise<void>;
}

// ── Client-side JWT Token Parser & Validator ─────────────────────
function parseJwtPayload(token: string): { sub?: string; email?: string; name?: string; exp?: number } | null {
  try {
    const parts = token.split('.');
    if (parts.length !== 3) return null;
    const base64Url = parts[1];
    const base64 = base64Url.replace(/-/g, '+').replace(/_/g, '/');
    const jsonPayload = decodeURIComponent(
      atob(base64)
        .split('')
        .map((c) => '%' + ('00' + c.charCodeAt(0).toString(16)).slice(-2))
        .join('')
    );
    return JSON.parse(jsonPayload);
  } catch {
    return null;
  }
}

export function isTokenValid(token: string | null): boolean {
  if (!token) return false;
  const payload = parseJwtPayload(token);
  if (!payload || !payload.exp) return false;
  // Valid if expiration is in the future (with 10-second skew buffer)
  return payload.exp * 1000 > Date.now() + 10_000;
}

const AuthContext = createContext<AuthContextType | undefined>(undefined);
const inFlightOAuthExchanges = new Map<string, Promise<User>>();

export const AuthProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  // Hard Login Session Initialization:
  // Check stored token and restore immediate authenticated state if token is not expired
  const [token, setToken] = useState<string | null>(() => {
    const stored = localStorage.getItem('ls_token');
    if (stored && isTokenValid(stored)) {
      return stored;
    }
    if (stored && !isTokenValid(stored)) {
      // Clean up truly expired token
      localStorage.removeItem('ls_token');
      localStorage.removeItem('ls_user');
    }
    return null;
  });

  const [user, setUser] = useState<User | null>(() => {
    const saved = localStorage.getItem('ls_user');
    if (saved) {
      try {
        return JSON.parse(saved);
      } catch {
        // Fall back to token payload
      }
    }
    const currentToken = localStorage.getItem('ls_token');
    if (currentToken && isTokenValid(currentToken)) {
      const payload = parseJwtPayload(currentToken);
      if (payload?.sub && payload?.email) {
        return {
          id: payload.sub,
          email: payload.email,
          name: payload.name || payload.email.split('@')[0],
          isVerified: true
        };
      }
    }
    return null;
  });

  const [settings, setSettings] = useState<UserSettings | null>(() => {
    const saved = localStorage.getItem('ls_settings');
    return saved ? JSON.parse(saved) : null;
  });

  const [subscription, setSubscription] = useState<UserSubscription | null>(() => {
    const saved = localStorage.getItem('ls_subscription');
    return saved ? JSON.parse(saved) : null;
  });

  const [isLoading, setIsLoading] = useState(false);

  // Explicit user-invoked logout
  const logout = useCallback(() => {
    setToken(null);
    setUser(null);
    setSettings(null);
    setSubscription(null);
    localStorage.removeItem('ls_token');
    localStorage.removeItem('ls_user');
    localStorage.removeItem('ls_settings');
    localStorage.removeItem('ls_subscription');
    localStorage.removeItem(CACHE_OWNER_KEY);
    queryClient.clear();
    clearApiEtagCache();
    clearSwApiCache();
    resetRemoteSyncVersions();
    void clearOfflineQueryCache();
    void clearOfflineSyncQueue();
    broadcastCrossTab({ type: 'AUTH_LOGOUT' });
  }, []);

  const login = useCallback((newToken: string, newUser: User) => {
    ensureWebCacheOwner(newUser.id);
    setToken(newToken);
    setUser(newUser);
    localStorage.setItem('ls_token', newToken);
    localStorage.setItem('ls_user', JSON.stringify(newUser));
    broadcastCrossTab({ type: 'AUTH_LOGIN', userId: newUser.id });
    void flushOfflineQueue();
  }, []);

  // Safe Session Synchronization:
  // Preserves cached session on transient network error, cold start, or offline blips!
  const refreshUser = useCallback(async () => {
    const currentToken = localStorage.getItem('ls_token');
    if (!currentToken) return;

    // Check if token is still locally valid before pinging
    if (!isTokenValid(currentToken)) {
      logout();
      return;
    }

    // Keep cached offline session intact without triggering failed network requests
    if (typeof navigator !== 'undefined' && !navigator.onLine) {
      return;
    }

    try {
      const data = await api.get<MeResponse>('/api/auth/me');
      if (data?.user) {
        ensureWebCacheOwner(data.user.id);
        setUser(data.user);
        localStorage.setItem('ls_user', JSON.stringify(data.user));
        if (data.settings) {
          setSettings(data.settings);
          localStorage.setItem('ls_settings', JSON.stringify(data.settings));
        }
        if (data.subscription) {
          setSubscription(data.subscription);
          localStorage.setItem('ls_subscription', JSON.stringify(data.subscription));
        }
      }
    } catch (err: any) {
      // ONLY log out if the backend explicitly returned a 401 Unauthorized indicating token expiry
      if (err?.message?.includes('401') || err?.message?.toLowerCase().includes('expired token')) {
        console.warn('Session expired by remote server, logging out...');
        logout();
      } else {
        // Network error, backend reboot, or offline mode: Keep the hard session alive!
        console.info('Transient network or server issue; keeping hard session active.');
      }
    }
  }, [logout]);

  useEffect(() => {
    const handleUnauthorized = () => {
      const currentToken = localStorage.getItem('ls_token');
      if (!isTokenValid(currentToken)) {
        logout();
      }
    };
    window.addEventListener('lifesolver:unauthorized', handleUnauthorized);

    const unsubscribeXtab = subscribeCrossTab((msg) => {
      if (msg.type === 'AUTH_LOGOUT') {
        setToken(null);
        setUser(null);
        setSettings(null);
        setSubscription(null);
      } else if (msg.type === 'AUTH_LOGIN') {
        const nextToken = localStorage.getItem('ls_token');
        const nextUserRaw = localStorage.getItem('ls_user');
        if (nextToken && isTokenValid(nextToken)) {
          setToken(nextToken);
          if (nextUserRaw) {
            try {
              setUser(JSON.parse(nextUserRaw));
            } catch {
              // ignore
            }
          }
        }
      }
    });

    return () => {
      window.removeEventListener('lifesolver:unauthorized', handleUnauthorized);
      unsubscribeXtab();
    };
  }, [logout]);

  // Synchronize profile & enforce cache ownership guard on mount
  useEffect(() => {
    if (user?.id) {
      ensureWebCacheOwner(user.id);
    }
    if (token) {
      refreshUser().catch(() => {});
    }
  }, []);

  const applySessionMetadata = useCallback((nextSettings?: UserSettings | null, nextSub?: UserSubscription | null) => {
    if (nextSettings) {
      setSettings(nextSettings);
      localStorage.setItem('ls_settings', JSON.stringify(nextSettings));
    }
    if (nextSub) {
      setSubscription(nextSub);
      localStorage.setItem('ls_subscription', JSON.stringify(nextSub));
    }
  }, []);

  const loginWithCredentials = async (email: string, password: string): Promise<User> => {
    setIsLoading(true);
    try {
      const res = await api.post<AuthResponse>('/api/auth/login', { email, password });
      login(res.token, res.user);
      if (res.settings !== undefined || res.subscription !== undefined) {
        applySessionMetadata(res.settings, res.subscription);
      } else {
        refreshUser().catch(() => {});
      }
      return res.user;
    } finally {
      setIsLoading(false);
    }
  };

  const startGoogleAuth = async (mode: 'login' | 'register' = 'login'): Promise<void> => {
    const origin = window.location.origin;
    const status = await api.get<{ configured: boolean; callbackUrl: string }>(
      `/api/auth/google/status?origin=${encodeURIComponent(origin)}`,
    );
    if (!status.configured) {
      throw new Error('Google sign-in is not configured on the server yet.');
    }
    window.location.assign(
      `/api/auth/google?mode=${encodeURIComponent(mode)}&origin=${encodeURIComponent(origin)}`,
    );
  };

  const exchangeGoogleOAuthCode = (oauthCode: string): Promise<User> => {
    const existing = inFlightOAuthExchanges.get(oauthCode);
    if (existing) {
      return existing;
    }

    setIsLoading(true);
    const promise = api
      .post<AuthResponse>('/api/auth/google/exchange', { oauthCode })
      .then((res) => {
        login(res.token, res.user);
        applySessionMetadata(res.settings, res.subscription);
        return res.user;
      })
      .finally(() => {
        inFlightOAuthExchanges.delete(oauthCode);
        setIsLoading(false);
      });

    inFlightOAuthExchanges.set(oauthCode, promise);
    return promise;
  };

  const loginWithGoogleCredential = async (credential: string): Promise<User> => {
    setIsLoading(true);
    try {
      const res = await api.post<AuthResponse>('/api/auth/google/token', { credential });
      login(res.token, res.user);
      applySessionMetadata(res.settings, res.subscription);
      return res.user;
    } finally {
      setIsLoading(false);
    }
  };

  const register = async (
    name: string,
    email: string,
    password: string,
  ): Promise<{
    user: User | null;
    email: string;
    requiresVerification: boolean;
    emailDispatched: boolean;
  }> => {
    setIsLoading(true);
    try {
      const res = await api.post<RegisterResponse>('/api/auth/register', { name, email, password });
      const requiresVerification = Boolean(
        res.requiresVerification || res.pendingRegistration || !res.token || !res.user,
      );
      if (!requiresVerification && res.token && res.user) {
        login(res.token, res.user);
        applySessionMetadata(res.settings, res.subscription);
      }
      return {
        user: res.user ?? null,
        email: res.email ?? email,
        requiresVerification,
        emailDispatched: res.emailDispatched ?? true,
      };
    } finally {
      setIsLoading(false);
    }
  };

  const verifyOtp = async (
    email: string,
    otpCode: string,
    purpose: 'verification' | 'reset_password' | 'detox' = 'verification'
  ): Promise<boolean> => {
    setIsLoading(true);
    try {
      const res = await api.post<VerifyOtpResponse>('/api/auth/verify-otp', {
        email,
        otpCode,
        purpose
      });
      if (res.verified && res.token && res.user) {
        login(res.token, res.user);
        applySessionMetadata(res.settings, res.subscription);
      } else if (res.verified && user) {
        const updated = { ...user, isVerified: true };
        setUser(updated);
        localStorage.setItem('ls_user', JSON.stringify(updated));
      }
      return Boolean(res.verified);
    } finally {
      setIsLoading(false);
    }
  };

  const resendOtp = async (
    email: string,
    purpose: 'verification' | 'reset_password' | 'detox' = 'verification'
  ): Promise<void> => {
    setIsLoading(true);
    try {
      await api.post('/api/auth/resend-otp', { email, purpose });
    } finally {
      setIsLoading(false);
    }
  };

  const forgotPassword = async (email: string): Promise<void> => {
    setIsLoading(true);
    try {
      await api.post('/api/auth/forgot-password', { email });
    } finally {
      setIsLoading(false);
    }
  };

  const resetPassword = async (email: string, otpCode: string, newPassword: string): Promise<void> => {
    setIsLoading(true);
    try {
      await api.post('/api/auth/reset-password', { email, otpCode, newPassword });
    } finally {
      setIsLoading(false);
    }
  };

  const updateProfile = async (data: { name?: string; avatarUrl?: string | null; preferences?: string }): Promise<void> => {
    setIsLoading(true);
    try {
      const res = await api.put<{ user: User }>('/api/auth/profile', data);
      if (res?.user) {
        setUser(res.user);
        localStorage.setItem('ls_user', JSON.stringify(res.user));
      }
    } finally {
      setIsLoading(false);
    }
  };

  return (
    <AuthContext.Provider
      value={{
        user,
        settings,
        subscription,
        token,
        isAuthenticated: !!token && isTokenValid(token),
        isLoading,
        login,
        logout,
        loginWithCredentials,
        startGoogleAuth,
        exchangeGoogleOAuthCode,
        loginWithGoogleCredential,
        register,
        verifyOtp,
        resendOtp,
        forgotPassword,
        resetPassword,
        refreshUser,
        updateProfile
      }}
    >
      {children}
    </AuthContext.Provider>
  );
};

export const useAuth = () => {
  const context = useContext(AuthContext);
  if (!context) throw new Error('useAuth must be used within an AuthProvider');
  return context;
};
