import React, { useState } from 'react';
import { useAuth } from '../_core/AuthContext';
import { useTheme } from '../_core/ThemeContext';
import { AuthShell } from './AuthShell';
import { Mail, KeyRound, ArrowRight, Eye, EyeOff, CheckCircle2 } from 'lucide-react';

interface ResetPasswordPageProps {
  initialEmail?: string;
  onNavigateLogin?: () => void;
}

export const ResetPasswordPage: React.FC<ResetPasswordPageProps> = ({
  initialEmail = '',
  onNavigateLogin
}) => {
  const { resetPassword } = useAuth();
  const { isDark } = useTheme();
  const [email, setEmail] = useState(initialEmail);
  const [otpCode, setOtpCode] = useState('');
  const [newPassword, setNewPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [isLoading, setIsLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [successMessage, setSuccessMessage] = useState<string | null>(null);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setSuccessMessage(null);
    setIsLoading(true);

    try {
      await resetPassword(email, otpCode, newPassword);
      setSuccessMessage('Password reset successfully! Redirecting to sign in...');
      setTimeout(() => {
        onNavigateLogin?.();
      }, 1200);
    } catch (err: any) {
      setError(err?.message || 'Failed to reset password');
    } finally {
      setIsLoading(false);
    }
  };

  return (
    <AuthShell
      title="Create New Password"
      subtitle="Enter the 6-digit code from your email and choose a new password"
      footerLink={{
        text: 'Remember your password?',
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
          <label className={`block text-xs font-semibold mb-1.5 font-apple-text ${
            isDark ? 'text-zinc-300' : 'text-zinc-700'
          }`}>
            6-Digit Code
          </label>
          <input
            type="text"
            required
            maxLength={6}
            value={otpCode}
            onChange={(e) => setOtpCode(e.target.value.replace(/\D/g, ''))}
            placeholder="000000"
            className={`w-full text-center tracking-[0.45em] font-apple-mono font-semibold text-xl h-12 rounded-2xl transition-all focus:outline-none focus:ring-2 focus:ring-[#0071e3]/30 border ${
              isDark
                ? 'bg-black/50 border-white/[0.12] text-zinc-100 placeholder:text-zinc-600 focus:border-[#0071e3]'
                : 'bg-zinc-50 border-zinc-300/80 text-zinc-950 placeholder:text-zinc-400 focus:bg-white focus:border-[#0071e3]'
            }`}
          />
        </div>

        <div>
          <label className={`block text-xs font-semibold mb-1.5 font-apple-text ${
            isDark ? 'text-zinc-300' : 'text-zinc-700'
          }`}>
            New Password
          </label>
          <div className="relative">
            <KeyRound className={`w-4 h-4 absolute left-3.5 top-4 stroke-[1.75] ${
              isDark ? 'text-zinc-400' : 'text-zinc-500'
            }`} />
            <input
              type={showPassword ? 'text' : 'password'}
              required
              minLength={8}
              value={newPassword}
              onChange={(e) => setNewPassword(e.target.value)}
              placeholder="Minimum 8 characters"
              className={`w-full pl-10 pr-12 h-12 rounded-2xl text-base sm:text-sm font-apple-text transition-all focus:outline-none focus:ring-2 focus:ring-[#0071e3]/30 border ${
                isDark
                  ? 'bg-black/50 border-white/[0.12] text-zinc-100 placeholder:text-zinc-500 focus:border-[#0071e3]'
                  : 'bg-zinc-50 border-zinc-300/80 text-zinc-950 placeholder:text-zinc-400 focus:bg-white focus:border-[#0071e3]'
              }`}
            />
            <button
              type="button"
              onClick={() => setShowPassword(!showPassword)}
              className="absolute right-2 top-2 min-h-[36px] min-w-[36px] flex items-center justify-center text-zinc-400 hover:text-zinc-700 dark:hover:text-zinc-200 focus:outline-none"
              aria-label="Toggle password visibility"
            >
              {showPassword ? <EyeOff className="w-4 h-4" /> : <Eye className="w-4 h-4" />}
            </button>
          </div>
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
              <span>Update Password</span>
              <ArrowRight className="w-4 h-4" />
            </>
          )}
        </button>
      </form>
    </AuthShell>
  );
};
