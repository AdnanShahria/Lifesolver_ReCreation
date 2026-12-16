import React, { useEffect, useId, useRef, useState } from 'react';
import {
  Check,
  AlertTriangle,
  Trash2,
  Upload,
  Image as ImageIcon,
  X,
} from 'lucide-react';
import { Button } from '@/components/base/buttons/button';
import { Checkbox } from '@/components/base/checkbox/checkbox';
import { Input } from '@/components/base/input/input';
import {
  Modal,
  ModalBody,
  ModalFooter,
  ModalHeader,
} from '@/components/base/modal/modal';
import {
  SegmentedControl,
  SegmentedControlItem,
} from '@/components/base/segmented-control/segmented-control';
import { Select, SelectItem } from '@/components/base/select/select';
import { toast } from '@/components/base/toast/toast';
import { cx } from '@/utils/cx';
import type { FinancialAccount, AccountType, AccountSubtype } from '../../types';
import {
  useCreateAccount,
  useUpdateAccount,
  useDeleteAccount,
  formatCurrency,
} from '../../hooks/useFinance';
import { renderAccountIcon } from '../AccountsCarousel';
import {
  compressImageToDataUrl,
  getAccountVisualMeta,
  saveAccountVisualMeta,
} from '../../utils/financeCustomMeta';

export interface AccountModalProps {
  isOpen: boolean;
  onClose: () => void;
  accountToEdit?: FinancialAccount | null;
  initialSection?: 'details' | 'style';
  onSuccess?: () => void;
}

export const APPLE_COLOR_PALETTE = [
  { name: 'Emerald', hex: '#10b981', desc: 'Cash / Growth' },
  { name: 'Violet', hex: '#8b5cf6', desc: 'Primary' },
  { name: 'Blue', hex: '#0a84ff', desc: 'Checking / PayPal' },
  { name: 'Rose', hex: '#ec4899', desc: 'bKash / Lifestyle' },
  { name: 'Amber', hex: '#f97316', desc: 'Nagad / Crypto' },
  { name: 'Cyan', hex: '#06b6d4', desc: 'Digital' },
  { name: 'Indigo', hex: '#6366f1', desc: 'Vault' },
  { name: 'Slate', hex: '#64748b', desc: 'Neutral' },
];

export const CURRENCY_OPTIONS = [
  { code: 'BDT', symbol: '৳', name: 'BDT (৳)' },
  { code: 'USD', symbol: '$', name: 'USD ($)' },
  { code: 'EUR', symbol: '€', name: 'EUR (€)' },
  { code: 'GBP', symbol: '£', name: 'GBP (£)' },
  { code: 'INR', symbol: '₹', name: 'INR (₹)' },
  { code: 'BTC', symbol: '₿', name: 'BTC (₿)' },
  { code: 'ETH', symbol: 'Ξ', name: 'ETH (Ξ)' },
];

export const ACCOUNT_TYPES: { id: AccountType; label: string }[] = [
  { id: 'bank', label: 'Bank Account' },
  { id: 'mobile_wallet', label: 'Mobile Wallet (bKash/Nagad)' },
  { id: 'online_wallet', label: 'Online Wallet (PayPal/Wise)' },
  { id: 'cash', label: 'Cash' },
  { id: 'credit_card', label: 'Credit Card' },
  { id: 'crypto', label: 'Crypto' },
  { id: 'custom', label: 'Custom' },
];

export const SUBTYPE_OPTIONS: {
  id: AccountSubtype;
  label: string;
  defaultColor: string;
  defaultIcon: string;
}[] = [
  { id: null, label: 'None', defaultColor: '#0a84ff', defaultIcon: 'Wallet' },
  { id: 'bkash', label: 'bKash', defaultColor: '#ec4899', defaultIcon: 'Smartphone' },
  { id: 'nagad', label: 'Nagad', defaultColor: '#f97316', defaultIcon: 'Smartphone' },
  { id: 'paypal', label: 'PayPal', defaultColor: '#0a84ff', defaultIcon: 'Globe' },
  { id: 'wise', label: 'Wise', defaultColor: '#06b6d4', defaultIcon: 'Globe' },
  { id: 'stripe', label: 'Stripe', defaultColor: '#6366f1', defaultIcon: 'CreditCard' },
  { id: 'crypto', label: 'Crypto', defaultColor: '#f97316', defaultIcon: 'Coins' },
  { id: 'revolut', label: 'Revolut', defaultColor: '#8b5cf6', defaultIcon: 'CreditCard' },
];

export const AVAILABLE_ICONS = [
  'Wallet',
  'Building2',
  'Smartphone',
  'Globe',
  'Landmark',
  'Coins',
  'CreditCard',
  'Banknote',
  'ShieldCheck',
];

const SOFT_FIELD_LABEL = 'text-caption-1-medium text-text-tertiary/75 font-medium';

export const AccountModal: React.FC<AccountModalProps> = ({
  isOpen,
  onClose,
  accountToEdit,
  initialSection = 'details',
  onSuccess,
}) => {
  const formId = useId();
  const isEditing = Boolean(accountToEdit);

  const [activeSection, setActiveSection] = useState<'details' | 'style'>('details');
  const [name, setName] = useState('');
  const [type, setType] = useState<AccountType>('mobile_wallet');
  const [subtype, setSubtype] = useState<AccountSubtype | null>('bkash');
  const [currencyMode, setCurrencyMode] = useState<string>('BDT');
  const [customCurrencyCode, setCustomCurrencyCode] = useState<string>('XYZ');
  const [balance, setBalance] = useState<string>('0');
  const [creditLimit, setCreditLimit] = useState<string>('');
  const [color, setColor] = useState('#ec4899');
  const [icon, setIcon] = useState('Smartphone');
  const [excludeFromNetWorth, setExcludeFromNetWorth] = useState(false);

  // Personal Icon & Card Background Image
  const [customIconDataUrl, setCustomIconDataUrl] = useState<string | null>(null);
  const [customCardImageDataUrl, setCustomCardImageDataUrl] = useState<string | null>(null);
  const iconUploadRef = useRef<HTMLInputElement>(null);
  const cardUploadRef = useRef<HTMLInputElement>(null);

  const [confirmDelete, setConfirmDelete] = useState(false);
  const [formError, setFormError] = useState<string | null>(null);

  const createMutation = useCreateAccount();
  const updateMutation = useUpdateAccount();
  const deleteMutation = useDeleteAccount();

  const effectiveCurrency =
    currencyMode === 'CUSTOM'
      ? customCurrencyCode.trim().toUpperCase() || 'XYZ'
      : currencyMode;

  useEffect(() => {
    if (isOpen) {
      setActiveSection(initialSection);
      if (accountToEdit) {
        setName(accountToEdit.name || '');
        setType(accountToEdit.type || 'bank');
        setSubtype(accountToEdit.subtype || null);
        const known = CURRENCY_OPTIONS.some((c) => c.code === accountToEdit.currency);
        if (known) {
          setCurrencyMode(accountToEdit.currency);
          setCustomCurrencyCode('XYZ');
        } else {
          setCurrencyMode('CUSTOM');
          setCustomCurrencyCode(accountToEdit.currency || 'XYZ');
        }
        setBalance(String(accountToEdit.currentBalance ?? 0));
        setCreditLimit(accountToEdit.creditLimit ? String(accountToEdit.creditLimit) : '');
        setColor(accountToEdit.color || '#0a84ff');
        setIcon(accountToEdit.icon || 'Wallet');
        setExcludeFromNetWorth(Boolean(accountToEdit.excludeFromNetWorth));
        const meta = getAccountVisualMeta(accountToEdit.id);
        setCustomIconDataUrl(meta.customIconDataUrl ?? null);
        setCustomCardImageDataUrl(meta.customCardImageDataUrl ?? null);
      } else {
        setName('');
        setType('mobile_wallet');
        setSubtype('bkash');
        setCurrencyMode('BDT');
        setCustomCurrencyCode('XYZ');
        setBalance('0');
        setCreditLimit('');
        setColor('#ec4899');
        setIcon('Smartphone');
        setExcludeFromNetWorth(false);
        setCustomIconDataUrl(null);
        setCustomCardImageDataUrl(null);
      }
      setConfirmDelete(false);
      setFormError(null);
    }
  }, [isOpen, accountToEdit, initialSection]);

  const handleSelectSubtype = (sub: AccountSubtype | null) => {
    setSubtype(sub);
    const preset = SUBTYPE_OPTIONS.find((s) => s.id === sub);
    if (preset) {
      setColor(preset.defaultColor);
      setIcon(preset.defaultIcon);
      if (sub === 'bkash' || sub === 'nagad') {
        setType('mobile_wallet');
        setCurrencyMode('BDT');
      } else if (sub === 'paypal' || sub === 'wise' || sub === 'stripe') {
        setType('online_wallet');
      } else if (sub === 'crypto') {
        setType('crypto');
      }
    }
  };

  const handleIconUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    try {
      const dataUrl = await compressImageToDataUrl(file, 160, 160, 0.85);
      setCustomIconDataUrl(dataUrl);
    } catch {
      toast.error('Could not load icon image');
    }
    e.target.value = '';
  };

  const handleCardImageUpload = async (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (!file) return;
    try {
      const dataUrl = await compressImageToDataUrl(file, 720, 400, 0.82);
      setCustomCardImageDataUrl(dataUrl);
    } catch {
      toast.error('Could not load card background image');
    }
    e.target.value = '';
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim()) {
      setFormError('Please enter an account name.');
      setActiveSection('details');
      return;
    }

    const numBalance = parseFloat(balance);
    if (isNaN(numBalance)) {
      setFormError('Please enter a valid balance.');
      setActiveSection('details');
      return;
    }

    const numCreditLimit = creditLimit ? parseFloat(creditLimit) : undefined;
    setFormError(null);

    try {
      if (isEditing && accountToEdit) {
        await updateMutation.mutateAsync({
          id: accountToEdit.id,
          name: name.trim(),
          type,
          subtype,
          currency: effectiveCurrency,
          creditLimit: numCreditLimit,
          color,
          icon,
          excludeFromNetWorth: excludeFromNetWorth ? 1 : 0,
        });
        saveAccountVisualMeta(accountToEdit.id, {
          customIconDataUrl,
          customCardImageDataUrl,
        });
        toast.success('Account updated', { description: name.trim() });
      } else {
        const res = await createMutation.mutateAsync({
          name: name.trim(),
          type,
          subtype,
          currency: effectiveCurrency,
          initialBalance: numBalance,
          creditLimit: numCreditLimit,
          color,
          icon,
          excludeFromNetWorth: excludeFromNetWorth ? 1 : 0,
        });
        if (res?.account?.id) {
          saveAccountVisualMeta(res.account.id, {
            customIconDataUrl,
            customCardImageDataUrl,
          });
        }
        toast.success('Account created', { description: name.trim() });
      }

      onSuccess?.();
      onClose();
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : 'Failed to save account.';
      setFormError(msg);
    }
  };

  const handleDelete = async () => {
    if (!accountToEdit) return;
    try {
      await deleteMutation.mutateAsync(accountToEdit.id);
      toast.success('Account deleted');
      onSuccess?.();
      onClose();
    } catch (err: unknown) {
      setFormError(err instanceof Error ? err.message : 'Failed to delete account.');
    }
  };

  const isSaving =
    createMutation.isPending || updateMutation.isPending || deleteMutation.isPending;

  return (
    <Modal
      isOpen={isOpen}
      onOpenChange={(open) => {
        if (!open) onClose();
      }}
      size="md"
      isDismissable={!isSaving}
    >
      <ModalHeader
        title={isEditing ? 'Edit Wallet / Card' : 'Create Wallet / Card'}
        titleClassName="text-text-secondary/75"
      />

      <ModalBody>
        <div className="space-y-4 py-0.5">
          {formError && (
            <div className="rounded-xl border border-rose-500/25 bg-rose-500/10 px-3 py-2 text-xs text-rose-600 dark:text-rose-400 flex items-center gap-2">
              <AlertTriangle className="size-4 shrink-0" />
              <span>{formError}</span>
            </div>
          )}

          {/* Compact Live Card Preview */}
          <div
            className="hisab-card relative overflow-hidden rounded-2xl p-4 text-white border border-white/15 shadow-sm transition-all duration-200"
            style={{
              color: '#ffffff',
              backgroundColor: color,
              backgroundImage: customCardImageDataUrl
                ? `linear-gradient(135deg, rgba(10,12,20,0.58), rgba(10,12,20,0.38)), url(${customCardImageDataUrl})`
                : `linear-gradient(135deg, ${color}, #111827)`,
              backgroundSize: 'cover',
              backgroundPosition: 'center',
            }}
          >
            <div className="flex items-center justify-between gap-2">
              <div className="flex items-center gap-2.5 min-w-0">
                <div className="size-9 rounded-xl bg-white/20 border border-white/25 flex items-center justify-center overflow-hidden shrink-0">
                  {customIconDataUrl ? (
                    <img src={customIconDataUrl} alt="" className="size-full object-cover" />
                  ) : (
                    renderAccountIcon(icon, 'size-4 text-white')
                  )}
                </div>
                <div className="min-w-0">
                  <div className="truncate text-body-semibold text-white">
                    {name.trim() || 'Account Name'}
                  </div>
                  <div className="text-[11px] text-white/80 capitalize">
                    {subtype ? subtype : type.replace('_', ' ')}
                  </div>
                </div>
              </div>
              <span className="rounded-full bg-white/20 px-2.5 py-0.5 font-mono text-[11px] font-bold text-white shrink-0">
                {effectiveCurrency}
              </span>
            </div>

            <div className="mt-3 font-mono text-title-2-bold text-white tabular-nums">
              {formatCurrency(parseFloat(balance) || 0, effectiveCurrency)}
            </div>
          </div>

          {/* 2-Tab Compact Switcher (keeps modal short & clean!) */}
          <SegmentedControl
            aria-label="Account configuration section"
            selectedKeys={[activeSection]}
            onSelectionChange={(keys) => {
              const next = Array.from(keys)[0] as 'details' | 'style' | undefined;
              if (next) setActiveSection(next);
            }}
            className="grid w-full grid-cols-2"
          >
            <SegmentedControlItem id="details" className="justify-center">
              Details &amp; Balance
            </SegmentedControlItem>
            <SegmentedControlItem id="style" className="justify-center">
              Icon &amp; Card Design
            </SegmentedControlItem>
          </SegmentedControl>

          <form id={formId} onSubmit={handleSubmit} className="space-y-3.5">
            {activeSection === 'details' ? (
              <div className="td-section-collapse space-y-3">
                <Input
                  label={<span className={SOFT_FIELD_LABEL}>Account name</span>}
                  placeholder="e.g. bKash Personal, Chase, PayPal"
                  value={name}
                  onChange={setName}
                  isRequired
                />

                <div className="space-y-1.5">
                  <div className={SOFT_FIELD_LABEL}>
                    Quick service preset
                  </div>
                  <div className="flex items-center gap-1.5 overflow-x-auto scrollbar-none pb-0.5">
                    {SUBTYPE_OPTIONS.map((sub) => {
                      const active = subtype === sub.id;
                      return (
                        <button
                          key={sub.label}
                          type="button"
                          onClick={() => handleSelectSubtype(sub.id)}
                          className={cx(
                            'td-pressable inline-flex h-8 shrink-0 items-center gap-1.5 rounded-full border px-3 text-caption-1-semibold transition-colors cursor-pointer',
                            active
                              ? 'bg-button-primary border-transparent text-text-white shadow-xs'
                              : 'border-separator-border bg-background-secondary-default text-text-secondary hover:text-text-primary'
                          )}
                        >
                          <span
                            className="size-2 rounded-full"
                            style={{ backgroundColor: sub.defaultColor }}
                          />
                          <span>{sub.label}</span>
                        </button>
                      );
                    })}
                  </div>
                </div>

                <div className="grid grid-cols-2 gap-2.5">
                  <Select
                    label={<span className={SOFT_FIELD_LABEL}>Account type</span>}
                    selectedKey={type}
                    onSelectionChange={(key) => {
                      if (key) setType(String(key) as AccountType);
                    }}
                    triggerClassName="w-full h-9"
                    popoverClassName="w-(--trigger-width)"
                  >
                    {ACCOUNT_TYPES.map((t) => (
                      <SelectItem key={t.id} id={t.id} textValue={t.label}>
                        {t.label}
                      </SelectItem>
                    ))}
                  </Select>

                  <Select
                    label={<span className={SOFT_FIELD_LABEL}>Currency</span>}
                    selectedKey={currencyMode}
                    onSelectionChange={(key) => {
                      if (key) setCurrencyMode(String(key));
                    }}
                    triggerClassName="w-full h-9"
                    popoverClassName="w-(--trigger-width)"
                  >
                    {CURRENCY_OPTIONS.map((c) => (
                      <SelectItem key={c.code} id={c.code} textValue={c.name}>
                        {c.name}
                      </SelectItem>
                    ))}
                    <SelectItem id="CUSTOM" textValue="Custom (XYZ)">
                      Custom (XYZ)
                    </SelectItem>
                  </Select>
                </div>

                {currencyMode === 'CUSTOM' && (
                  <Input
                    label={<span className={SOFT_FIELD_LABEL}>Custom currency code</span>}
                    placeholder="e.g. XYZ, AED, SAR, CAD"
                    value={customCurrencyCode}
                    onChange={(v) => setCustomCurrencyCode(v.toUpperCase().slice(0, 6))}
                    inputClassName="font-mono uppercase"
                  />
                )}

                <div className="grid grid-cols-2 gap-2.5">
                  <Input
                    label={<span className={SOFT_FIELD_LABEL}>{isEditing ? 'Current balance' : 'Initial balance'}</span>}
                    type="number"
                    inputMode="decimal"
                    placeholder="0.00"
                    value={balance}
                    onChange={setBalance}
                    inputClassName="font-mono font-semibold tabular-nums"
                    isRequired
                  />
                  <Input
                    label={<span className={SOFT_FIELD_LABEL}>Credit limit (optional)</span>}
                    type="number"
                    inputMode="decimal"
                    placeholder="5000"
                    value={creditLimit}
                    onChange={setCreditLimit}
                    inputClassName="font-mono tabular-nums"
                  />
                </div>

                <div className="rounded-2xl border border-separator-border bg-background-secondary-default p-3">
                  <Checkbox
                    isSelected={excludeFromNetWorth}
                    onChange={setExcludeFromNetWorth}
                  >
                    <span className="text-body-2-medium text-text-primary">
                      Exclude from Net Worth total
                    </span>
                  </Checkbox>
                </div>
              </div>
            ) : (
              <div className="td-section-collapse space-y-4">
                {/* Personal Icon Upload + Presets */}
                <div className="space-y-2">
                  <div className="flex items-center justify-between">
                    <span className={SOFT_FIELD_LABEL}>
                      Personal Icon
                    </span>
                    <div className="flex items-center gap-1.5">
                      <input
                        ref={iconUploadRef}
                        type="file"
                        accept="image/*"
                        onChange={handleIconUpload}
                        className="hidden"
                      />
                      <button
                        type="button"
                        onClick={() => iconUploadRef.current?.click()}
                        className="inline-flex h-7 items-center gap-1 rounded-full border border-border-button-default bg-background-secondary-default px-2.5 text-[11px] font-semibold text-text-primary hover:bg-background-secondary-hover cursor-pointer"
                      >
                        <Upload className="size-3" aria-hidden />
                        <span>Upload Icon</span>
                      </button>
                      {customIconDataUrl && (
                        <button
                          type="button"
                          onClick={() => setCustomIconDataUrl(null)}
                          className="inline-flex size-7 items-center justify-center rounded-full border border-rose-500/30 bg-rose-500/10 text-rose-600 dark:text-rose-400 cursor-pointer"
                          title="Remove uploaded icon"
                        >
                          <X className="size-3" aria-hidden />
                        </button>
                      )}
                    </div>
                  </div>

                  <div className="flex flex-wrap gap-1.5">
                    {AVAILABLE_ICONS.map((iconKey) => {
                      const active = !customIconDataUrl && icon === iconKey;
                      return (
                        <button
                          key={iconKey}
                          type="button"
                          onClick={() => {
                            setCustomIconDataUrl(null);
                            setIcon(iconKey);
                          }}
                          className={cx(
                            'size-10 rounded-xl flex items-center justify-center border transition-colors cursor-pointer',
                            active
                              ? 'bg-button-primary border-transparent text-text-white shadow-xs'
                              : 'border-separator-border bg-background-secondary-default text-text-secondary hover:text-text-primary'
                          )}
                        >
                          {renderAccountIcon(iconKey, 'size-4.5')}
                        </button>
                      );
                    })}
                  </div>
                </div>

                {/* Color Tone */}
                <div className="space-y-2">
                  <div className={SOFT_FIELD_LABEL}>Card Color Tone</div>
                  <div className="grid grid-cols-4 gap-2">
                    {APPLE_COLOR_PALETTE.map((pal) => {
                      const selected = color.toLowerCase() === pal.hex.toLowerCase();
                      return (
                        <button
                          key={pal.hex}
                          type="button"
                          onClick={() => setColor(pal.hex)}
                          className={cx(
                            'flex items-center gap-1.5 rounded-xl border p-2 text-[11px] font-medium transition-all cursor-pointer',
                            selected
                              ? 'border-border-focus-ring bg-background-primary-default text-text-primary shadow-xs'
                              : 'border-separator-border bg-background-secondary-default text-text-secondary hover:text-text-primary'
                          )}
                        >
                          <span
                            className="size-4 shrink-0 rounded-full flex items-center justify-center text-white"
                            style={{ backgroundColor: pal.hex }}
                          >
                            {selected && <Check className="size-2.5 stroke-3" />}
                          </span>
                          <span className="truncate">{pal.name}</span>
                        </button>
                      );
                    })}
                  </div>
                </div>

                {/* Custom Card Background Design Upload */}
                <div className="space-y-2">
                  <div className="flex items-center justify-between">
                    <span className={SOFT_FIELD_LABEL}>
                      Custom Card Background Image
                    </span>
                    {customCardImageDataUrl && (
                      <button
                        type="button"
                        onClick={() => setCustomCardImageDataUrl(null)}
                        className="text-[11px] font-semibold text-rose-600 dark:text-rose-400 hover:underline cursor-pointer"
                      >
                        Reset to gradient
                      </button>
                    )}
                  </div>

                  <input
                    ref={cardUploadRef}
                    type="file"
                    accept="image/*"
                    onChange={handleCardImageUpload}
                    className="hidden"
                  />
                  <button
                    type="button"
                    onClick={() => cardUploadRef.current?.click()}
                    className="w-full rounded-2xl border border-dashed border-border-button-default bg-background-secondary-default hover:bg-background-secondary-hover p-3.5 flex items-center justify-center gap-2 text-caption-1-semibold text-text-primary transition-colors cursor-pointer"
                  >
                    <ImageIcon className="size-4 text-accent-500" aria-hidden />
                    <span>
                      {customCardImageDataUrl
                        ? 'Change card image'
                        : 'Upload image as card background'}
                    </span>
                  </button>
                </div>
              </div>
            )}
          </form>

          {isEditing && confirmDelete && (
            <div className="rounded-2xl border border-rose-500/25 bg-rose-500/10 p-3.5 space-y-2">
              <div className="text-caption-1-semibold text-rose-600 dark:text-rose-400">
                Delete {accountToEdit?.name}?
              </div>
              <p className="text-[11px] text-text-secondary">
                Transactions stay intact, but this account card will be removed.
              </p>
              <div className="flex items-center gap-2">
                <Button size="small" variant="secondary" onClick={() => setConfirmDelete(false)}>
                  Keep
                </Button>
                <Button
                  size="small"
                  variant="danger"
                  onClick={handleDelete}
                  disabled={isSaving}
                  className="text-text-white"
                >
                  {deleteMutation.isPending ? 'Deleting...' : 'Confirm Delete'}
                </Button>
              </div>
            </div>
          )}
        </div>
      </ModalBody>

      <ModalFooter>
        {isEditing && !confirmDelete && (
          <Button
            variant="ghost"
            leadingIcon={Trash2}
            onClick={() => setConfirmDelete(true)}
            className="mr-auto text-rose-600 dark:text-rose-400"
          >
            Delete
          </Button>
        )}
        <Button variant="secondary" onClick={onClose} disabled={isSaving}>
          Cancel
        </Button>
        <Button
          type="submit"
          form={formId}
          variant="primary"
          disabled={isSaving}
          className="text-text-white"
        >
          {isSaving ? 'Saving...' : isEditing ? 'Update Account' : 'Create Account'}
        </Button>
      </ModalFooter>
    </Modal>
  );
};
