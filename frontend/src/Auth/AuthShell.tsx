import React from 'react';
import { AlertCircle, CheckCircle2 } from 'lucide-react';
import { cx } from '@/utils/cx';
import { LinkButton } from '@/components/base/buttons/link-button';
import { SpotlightCard } from '@/components/libraries/aceternity/SpotlightCard';
import { AuthCardHeader } from './AuthCardHeader';

interface AuthShellProps {
  title: string;
  subtitle: string;
  icon?: React.ReactNode;
  useOfficialLogo?: boolean;
  children: React.ReactNode;
  footerLink?: {
    text: string;
    actionText: string;
    onClick: () => void;
  };
  className?: string;
}

/**
 * BoardUI AuthCard + Aceternity Spotlight container for standalone Auth pages.
 */
export const AuthShell: React.FC<AuthShellProps> = ({
  title,
  subtitle,
  icon,
  useOfficialLogo = true,
  children,
  footerLink,
  className,
}) => {
  return (
    <SpotlightCard
      spotlightColor="rgba(6, 182, 212, 0.14)"
      className={cx(
        'w-full rounded-3xl p-6 sm:p-8 relative overflow-hidden',
        'border border-border-button-default',
        'bg-background-primary-default/95 dark:bg-background-secondary-default/92',
        'backdrop-blur-2xl shadow-xl',
        className,
      )}
    >
      {/* Top 1px cyan specular hairline */}
      <div
        aria-hidden="true"
        className="pointer-events-none absolute top-0 inset-x-0 h-px bg-linear-to-r from-transparent via-accent-400/55 to-transparent"
      />

      {/* Horizontal header row: icon/logo + 2 stacked lines */}
      <div className="mb-6">
        <AuthCardHeader
          title={title}
          subtitle={subtitle}
          icon={icon}
          useOfficialLogo={useOfficialLogo}
        />
      </div>

      {/* Form content */}
      <div className="space-y-4">{children}</div>

      {/* Switcher footer link */}
      {footerLink && (
        <div className="mt-6 pt-4 border-t border-separator-border text-center text-body-2-regular text-text-secondary">
          {footerLink.text}{' '}
          <LinkButton
            type="button"
            size="small"
            variant="primary"
            onClick={footerLink.onClick}
          >
            {footerLink.actionText}
          </LinkButton>
        </div>
      )}
    </SpotlightCard>
  );
};

export interface AuthFieldProps extends React.InputHTMLAttributes<HTMLInputElement> {
  label: string;
  labelTrailing?: React.ReactNode;
  leadingIcon?: React.ReactNode;
  trailingAddon?: React.ReactNode;
  helperText?: React.ReactNode;
  containerClassName?: string;
}

/**
 * BoardUI Input-styled field shell with top label, rounded-2lg filled surface,
 * 150ms animated cyan focus ring, and leading icon highlight.
 */
export const AuthField: React.FC<AuthFieldProps> = ({
  label,
  labelTrailing,
  leadingIcon,
  trailingAddon,
  helperText,
  containerClassName,
  className,
  id,
  ...inputProps
}) => {
  const generatedId = React.useId();
  const fieldId = id ?? generatedId;

  return (
    <div className={cx('flex w-full flex-col gap-1.5', containerClassName)}>
      <div className="flex items-center justify-between gap-2">
        <label
          htmlFor={fieldId}
          className="text-body-2-medium text-text-primary select-none"
        >
          {label}
        </label>
        {labelTrailing}
      </div>

      <div
        className={cx(
          'group relative flex h-11.5 w-full items-center gap-2 rounded-2lg px-3',
          'bg-background-tertiary-default/80 dark:bg-background-tertiary-default',
          'border border-border-button-default/70',
          'ring-2 ring-inset ring-transparent',
          'transition-[background-color,box-shadow,border-color,color] duration-150 ease',
          'hover:border-border-button-hover',
          'focus-within:ring-border-focus-ring focus-within:border-accent-500/40 focus-within:bg-background-primary-default/80',
          inputProps.disabled && 'opacity-60 cursor-not-allowed',
        )}
      >
        {leadingIcon ? (
          <span
            aria-hidden="true"
            className="shrink-0 text-foreground-icon-tertiary group-focus-within:text-accent-500 transition-colors duration-150"
          >
            {leadingIcon}
          </span>
        ) : null}

        <input
          id={fieldId}
          {...inputProps}
          className={cx(
            'min-w-0 flex-1 bg-transparent border-0 outline-none p-0 m-0',
            'font-sans text-body-regular text-text-primary',
            'placeholder:text-text-tertiary',
            'disabled:cursor-not-allowed disabled:text-input-disabled-text',
            className,
          )}
        />

        {trailingAddon ? <div className="shrink-0 flex items-center">{trailingAddon}</div> : null}
      </div>

      {helperText}
    </div>
  );
};

export interface AuthStatusAlertProps {
  message: string;
  tone?: 'error' | 'success';
  className?: string;
}

/**
 * BoardUI Notification-style inline status alert with circular icon disc.
 */
export const AuthStatusAlert: React.FC<AuthStatusAlertProps> = ({
  message,
  tone = 'error',
  className,
}) => {
  const isError = tone === 'error';
  return (
    <div
      role={isError ? 'alert' : 'status'}
      className={cx(
        'flex items-center gap-3 rounded-2xl p-3 border',
        isError
          ? 'bg-notification-error-background/60 border-rose-500/30 text-text-primary'
          : 'bg-emerald-500/10 border-emerald-500/30 text-text-primary',
        className,
      )}
    >
      <span
        className={cx(
          'size-7 shrink-0 rounded-full flex items-center justify-center',
          isError
            ? 'bg-notification-error-background text-notification-error-foreground'
            : 'bg-emerald-500/15 text-emerald-500',
        )}
      >
        {isError ? <AlertCircle className="size-4" /> : <CheckCircle2 className="size-4" />}
      </span>
      <span className="text-caption-1-medium leading-snug">{message}</span>
    </div>
  );
};
