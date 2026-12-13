import React, { useState, useEffect } from 'react';
import { useAuth } from '../_core/AuthContext';
import { useTheme } from '../_core/ThemeContext';
import { AuthShell } from './AuthShell';
import { Mail, RefreshCw, ArrowRight, CheckCircle2 } from 'lucide-react';

interface VerifyOtpPageProps {
  initialEmail?: string;
  onNavigateLogin?: () => void;
  onSuccess?: () => void;
}

export const VerifyOtpPage: React.FC<VerifyOtpPageProps> = ({
  initialEmail = '',
  onNavigateLogin,
  onSuccess
}) => {
  const { verifyOtp, resendOtp, user } = useAuth();
  const { isDark } = useTheme();
  const [email, setEmail] = useState(initialEmail || user?.email || '');
  const [otpCode, setOtpCode] = useState('');
  const [isLoading, setIsLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [successMessage, setSuccessMessage] = useState<string | null>(null);
  const [resendCooldown, setResendCooldown] = useState(0);

  useEffect(() => {
    if (resendCooldown > 0) {
      const timer = setTimeout(() => setResendCooldown((prev) => prev - 1), 1000);
      return () => clearTimeout(timer);
    }
  }, [resendCooldown]);

  const handleResend = async () => {
    if (resendCooldown > 0 || !email) return;
    setError(null);
    try {
      await resendOtp(email, 'verification');
      setSuccessMessage('We sent a new 6-digit code to your email.');
      setResendCooldown(60);
    } catch (err: any) {
      setError(err?.message || 'Failed to resend verification code');
    }
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setSuccessMessage(null);
    setIsLoading(true);

    try {
      const verified = await verifyOtp(email, otpCode, 'verification');
      if (verified) {
        setSuccessMessage('Account verified successfully!');
        setTimeout(() => {
          onSuccess?.();
        }, 600);
      }
    } catch (err: any) {
      setError(err?.message || 'Failed to verify code');
    } finally {
      setIsLoading(false);
    }
  };

  return (
    <AuthShell
      title="Verify Email"
      subtitle="Enter the 6-digit code sent to your email"
      footerLink={{
        text: 'Need to use a different email?',
        actionText: 'Return to sign in',
        onClick: () => onNavigateLogin?.()
      }}
    >
      {error && (
        <div className="p-3.5 rounded-2xl bg-rose-500/10 border border-rose-500/25 text-rose-600 dark:text-rose-300 text-xs flex items-center space-x-2.5 font-apple-text">
          <span className="w-2 h-2 rounded-full bg-rose-500 shrink-0" />
          <span>{error}</span>
        </div>
      )}

      {successMessage && (
        <div className="p-3.5 rounded-2xl bg-emerald-500/10 border border-emerald-500/25 text-emerald-600 dark:text-emerald-300 text-xs flex items-center space-x-2.5 font-apple-text">
          <CheckCircle2 className="w-4 h-4 text-emerald-500 shrink-0" />
          <span>{successMessage}</span>
        </div>
      )}

      <form onSubmit={handleSubmit} className="space-y-4">
        <div>
          <label className={`block text-xs font-semibold mb-1.5 font-apple-text ${
            isDark ? 'text-zinc-300' : 'text-zinc-700'
          }`}>
            Email Address
          </label>
          <div className="relative">
            <Mail className={`w-4 h-4 absolute left-3.5 top-4 stroke-[1.75] ${
              isDark ? 'text-zinc-400' : 'text-zinc-500'
            }`} />
            <input
              type="email"
              required
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              placeholder="name@domain.com"
              className={`w-full pl-10 pr-4 h-12 rounded-2xl text-base sm:text-sm font-apple-text transition-all focus:outline-none focus:ring-2 focus:ring-[#0071e3]/30 border ${
                isDark
                  ? 'bg-black/50 border-white/[0.12] text-zinc-100 placeholder:text-zinc-500 focus:border-[#0071e3]'
                  : 'bg-zinc-50 border-zinc-300/80 text-zinc-950 placeholder:text-zinc-400 focus:bg-white focus:border-[#0071e3]'
              }`}
            />
          </div>
        </div>

        <div>
          <div className="flex items-center justify-between mb-1.5">
            <label className={`block text-xs font-semibold font-apple-text ${
              isDark ? 'text-zinc-300' : 'text-zinc-700'
            }`}>
              6-Digit Code
            </label>
            <button
              type="button"
              onClick={handleResend}
              disabled={resendCooldown > 0 || isLoading}
              className="text-xs text-[#0071e3] hover:text-[#005bb5] dark:text-[#64d2ff] dark:hover:text-[#0a84ff] disabled:opacity-50 flex items-center space-x-1.5 font-apple-text focus:outline-none hover:underline cursor-pointer"
            >
              <RefreshCw className={`w-3 h-3 ${isLoading ? 'animate-spin' : ''}`} />
              <span>{resendCooldown > 0 ? `Resend in ${resendCooldown}s` : 'Resend Code'}</span>
            </button>
          </div>
          <input
            type="text"
            required
            maxLength={6}
            value={otpCode}
            onChange={(e) => setOtpCode(e.target.value.replace(/\D/g, ''))}
            placeholder="000000"
            className={`w-full text-center tracking-[0.45em] font-apple-mono font-semibold text-2xl h-13 rounded-2xl transition-all focus:outline-none focus:ring-2 focus:ring-[#0071e3]/30 border ${
              isDark
                ? 'bg-black/50 border-white/[0.12] text-zinc-100 placeholder:text-zinc-600 focus:border-[#0071e3]'
                : 'bg-zinc-50 border-zinc-300/80 text-zinc-950 placeholder:text-zinc-400 focus:bg-white focus:border-[#0071e3]'
            }`}
          />
        </div>

        <button
          type="submit"
          disabled={isLoading || otpCode.length !== 6}
          className="w-full h-12 rounded-2xl bg-[#0071e3] hover:bg-[#0077ed] active:scale-[0.985] text-white font-semibold text-sm flex items-center justify-center space-x-2 transition-all shadow-lg shadow-[#0071e3]/25 disabled:opacity-60 disabled:cursor-not-allowed cursor-pointer"
        >
          {isLoading ? (
            <span className="w-4 h-4 border-2 border-white/20 border-t-white rounded-full animate-spin" />
          ) : (
            <>
              <span>Verify Email</span>
              <ArrowRight className="w-4 h-4" />
            </>
          )}
        </button>
      </form>
    </AuthShell>
  );
};
