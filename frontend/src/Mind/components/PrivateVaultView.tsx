import React, { useMemo, useRef, useState } from 'react';
import { useQuery, useQueryClient } from '@tanstack/react-query';
import {
  AlertTriangle,
  Calendar,
  Download,
  Eye,
  EyeOff,
  FileText,
  FolderLock,
  Loader2,
  Lock,
  LockOpen,
  Search,
  Trash2,
  Upload,
  X,
} from 'lucide-react';
import { cx } from '@/utils/cx';
import { api } from '../../_core/api';
import { AstryxSurface } from '@/components/libraries/astryx/AstryxPrimitives';
import { toast } from '@/components/base/toast/toast';
import {
  decryptVaultBlob,
  encryptFileForVault,
  formatBytes,
} from '../../AssetsVault/cryptoVault';
import type { VaultDoc } from '../../AssetsVault/types';

const DOC_TYPE_OPTIONS = [
  { value: 'receipt', label: 'Receipt' },
  { value: 'warranty', label: 'Warranty Card' },
  { value: 'manual', label: 'User Manual' },
  { value: 'contract', label: 'Contract' },
  { value: 'certificate', label: 'Certificate' },
  { value: 'id_document', label: 'ID Document' },
  { value: 'insurance', label: 'Insurance Policy' },
  { value: 'other', label: 'Other' },
] as const;

const DOC_TYPE_LABEL_MAP = new Map<string, string>(
  DOC_TYPE_OPTIONS.map((opt) => [opt.value, opt.label]),
);

function getDocTypeLabel(docType: string | null | undefined): string {
  if (!docType) return 'Other';
  const normalized = docType.toLowerCase();
  if (DOC_TYPE_LABEL_MAP.has(normalized)) {
    return DOC_TYPE_LABEL_MAP.get(normalized)!;
  }
  const byLabel = DOC_TYPE_OPTIONS.find(
    (opt) => opt.label.toLowerCase() === normalized,
  );
  if (byLabel) return byLabel.label;
  return docType
    .replace(/_/g, ' ')
    .replace(/\b\w/g, (ch) => ch.toUpperCase());
}

function getExpiryBadge(
  expiryDate: string | null,
  expiryDaysLeft: number | null,
): { text: string; tone: 'neutral' | 'warning' | 'danger' } | null {
  if (!expiryDate) return null;
  let days = expiryDaysLeft;
  if (days === null || days === undefined) {
    const target = new Date(`${expiryDate.slice(0, 10)}T00:00:00`);
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    days = Math.ceil((target.getTime() - today.getTime()) / (1000 * 60 * 60 * 24));
  }
  if (Number.isNaN(days)) {
    return { text: `Expires ${expiryDate.slice(0, 10)}`, tone: 'neutral' };
  }
  if (days < 0) {
    return { text: 'Expired', tone: 'danger' };
  }
  if (days === 0) {
    return { text: 'Expires today', tone: 'danger' };
  }
  if (days <= 30) {
    return { text: `Expires in ${days}d`, tone: 'warning' };
  }
  const formatted = new Date(`${expiryDate.slice(0, 10)}T00:00:00`).toLocaleDateString(
    'en-US',
    { month: 'short', day: 'numeric', year: 'numeric' },
  );
  return { text: `Expires ${formatted}`, tone: 'neutral' };
}

function triggerBrowserDownload(fileBlob: Blob, fileName: string) {
  const url = URL.createObjectURL(fileBlob);
  const link = document.createElement('a');
  link.href = url;
  link.download = fileName;
  document.body.appendChild(link);
  link.click();
  link.remove();
  URL.revokeObjectURL(url);
}

export const PrivateVaultView: React.FC = () => {
  const queryClient = useQueryClient();
  const fileInputRef = useRef<HTMLInputElement | null>(null);

  // Upload form state
  const [selectedFile, setSelectedFile] = useState<File | null>(null);
  const [isDragging, setIsDragging] = useState(false);
  const [title, setTitle] = useState('');
  const [docType, setDocType] = useState<string>('receipt');
  const [expiryDate, setExpiryDate] = useState('');
  const [isLocked, setIsLocked] = useState(true);
  const [password, setPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [isSaving, setIsSaving] = useState(false);

  // List filter state
  const [searchQuery, setSearchQuery] = useState('');
  const [activeFilter, setActiveFilter] = useState<string>('all');

  // Row action states
  const [downloadingId, setDownloadingId] = useState<string | null>(null);
  const [confirmDeleteId, setConfirmDeleteId] = useState<string | null>(null);
  const [deletingId, setDeletingId] = useState<string | null>(null);

  // Unlock modal state (for password-protected files)
  const [unlockDoc, setUnlockDoc] = useState<VaultDoc | null>(null);
  const [unlockPassword, setUnlockPassword] = useState('');
  const [showUnlockPassword, setShowUnlockPassword] = useState(false);
  const [unlockError, setUnlockError] = useState<string | null>(null);
  const [isUnlocking, setIsUnlocking] = useState(false);

  const vaultQuery = useQuery({
    queryKey: ['assets', 'vault'],
    queryFn: () => api.get<{ documents: VaultDoc[] }>('/api/assets/vault'),
  });

  const documents = vaultQuery.data?.documents ?? [];

  const totalSizeBytes = useMemo(
    () => documents.reduce((sum, doc) => sum + (doc.fileSize || 0), 0),
    [documents],
  );

  const filteredDocuments = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    return documents.filter((doc) => {
      if (activeFilter !== 'all') {
        const docTypeKey = (doc.docType || 'other').toLowerCase();
        const filterLabel = getDocTypeLabel(activeFilter).toLowerCase();
        const docLabel = getDocTypeLabel(doc.docType).toLowerCase();
        if (docTypeKey !== activeFilter && docLabel !== filterLabel) {
          return false;
        }
      }
      if (!q) return true;
      const label = getDocTypeLabel(doc.docType).toLowerCase();
      return (
        (doc.title || '').toLowerCase().includes(q) ||
        (doc.fileName || '').toLowerCase().includes(q) ||
        label.includes(q)
      );
    });
  }, [documents, searchQuery, activeFilter]);

  const handleFilePicked = (file: File | null) => {
    if (!file) return;
    setSelectedFile(file);
    if (!title.trim()) {
      setTitle(file.name.replace(/\.[^.]+$/, ''));
    }
  };

  const handleSaveDocument = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!selectedFile) {
      toast.error('Please choose a document to save.');
      return;
    }
    if (isLocked && !password.trim()) {
      toast.error('Please create a password or uncheck the lock option.');
      return;
    }

    setIsSaving(true);
    try {
      const form = new FormData();
      if (isLocked) {
        const protectedFile = await encryptFileForVault(selectedFile, password);
        form.append(
          'file',
          new File([protectedFile.blob], `${selectedFile.name}.enc`, {
            type: 'application/octet-stream',
          }),
        );
        form.append('ivHex', protectedFile.ivHex);
        form.append('isEncrypted', '1');
        form.append('checksumSha256', protectedFile.checksumSha256);
      } else {
        form.append('file', selectedFile);
        form.append('ivHex', 'plain');
        form.append('isEncrypted', '0');
      }
      form.append('originalMime', selectedFile.type || 'application/octet-stream');
      form.append('title', title.trim() || selectedFile.name);
      form.append('docType', docType);
      form.append('category', 'Personal');
      if (expiryDate) form.append('expiryDate', expiryDate);

      await api.post('/api/assets/vault/upload', form);
      await queryClient.invalidateQueries({ queryKey: ['assets', 'vault'] });

      setSelectedFile(null);
      setTitle('');
      setExpiryDate('');
      setPassword('');
      if (fileInputRef.current) fileInputRef.current.value = '';
      toast.success(
        isLocked
          ? 'Document locked and saved to your Private Vault.'
          : 'Document saved to your Private Vault.',
      );
    } catch (err) {
      toast.error(
        err instanceof Error ? err.message : 'Could not save document. Please try again.',
      );
    } finally {
      setIsSaving(false);
    }
  };

  const fetchDocumentBuffer = async (docId: string): Promise<ArrayBuffer> => {
    const token = localStorage.getItem('ls_token');
    const res = await fetch(`/api/assets/vault/${docId}/download`, {
      headers: token ? { Authorization: `Bearer ${token}` } : {},
    });
    if (!res.ok) {
      throw new Error('Could not retrieve this document right now.');
    }
    return res.arrayBuffer();
  };

  const handleDownloadClick = async (doc: VaultDoc) => {
    if (doc.isEncrypted) {
      setUnlockDoc(doc);
      setUnlockPassword('');
      setUnlockError(null);
      setShowUnlockPassword(false);
      return;
    }
    setDownloadingId(doc.id);
    try {
      const buffer = await fetchDocumentBuffer(doc.id);
      const output = new Blob([buffer], {
        type: doc.mimeType || 'application/octet-stream',
      });
      triggerBrowserDownload(
        output,
        doc.fileName?.replace(/\.enc$/i, '') || doc.title || 'document',
      );
      toast.success('Document downloaded.');
    } catch (err) {
      toast.error(
        err instanceof Error ? err.message : 'Could not download document.',
      );
    } finally {
      setDownloadingId(null);
    }
  };

  const handleUnlockAndDownload = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!unlockDoc) return;
    if (!unlockPassword.trim()) {
      setUnlockError('Please enter your password to open this document.');
      return;
    }

    setIsUnlocking(true);
    setUnlockError(null);
    try {
      const buffer = await fetchDocumentBuffer(unlockDoc.id);
      const output = await decryptVaultBlob(
        buffer,
        unlockDoc.ivHex,
        unlockPassword,
        unlockDoc.mimeType || 'application/octet-stream',
      );
      triggerBrowserDownload(
        output,
        unlockDoc.fileName?.replace(/\.enc$/i, '') || unlockDoc.title || 'document',
      );
      toast.success('Document unlocked and downloaded.');
      setUnlockDoc(null);
      setUnlockPassword('');
    } catch {
      setUnlockError("That password doesn't match. Please try again.");
    } finally {
      setIsUnlocking(false);
    }
  };

  const handleDeleteDocument = async (docId: string) => {
    setDeletingId(docId);
    try {
      await api.delete(`/api/assets/vault/${docId}`);
      await queryClient.invalidateQueries({ queryKey: ['assets', 'vault'] });
      setConfirmDeleteId(null);
      toast.success('Document removed from your Private Vault.');
    } catch (err) {
      toast.error(
        err instanceof Error ? err.message : 'Could not remove document.',
      );
    } finally {
      setDeletingId(null);
    }
  };

  return (
    <div className="mx-auto max-w-5xl space-y-4">
      {/* Compact Header */}
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div className="flex items-center gap-3 min-w-0">
          <div className="flex size-10 shrink-0 items-center justify-center rounded-xl border border-indigo-500/20 bg-indigo-500/10 text-indigo-600 dark:border-indigo-400/25 dark:bg-indigo-400/15 dark:text-indigo-300">
            <Lock className="size-4.5" />
          </div>
          <div className="min-w-0">
            <h2 className="text-base font-semibold tracking-tight text-text-primary">
              Private Vault
            </h2>
            <p className="text-xs text-text-secondary">
              Keep receipts, warranties, contracts, IDs, and important documents safely locked in one place.
            </p>
          </div>
        </div>

        <div className="flex items-center gap-2 shrink-0 text-[11px] font-medium text-text-secondary">
          <span className="rounded-lg border border-separator-border bg-background-secondary-default/80 px-2.5 py-1 tabular-nums">
            {documents.length} {documents.length === 1 ? 'file' : 'files'}
          </span>
          {totalSizeBytes > 0 && (
            <span className="rounded-lg border border-separator-border bg-background-secondary-default/80 px-2.5 py-1 tabular-nums">
              {formatBytes(totalSizeBytes)}
            </span>
          )}
        </div>
      </div>

      {/* Main Two-Column Compact Layout */}
      <div className="grid grid-cols-1 gap-4 lg:grid-cols-[310px_1fr] items-start">
        {/* Upload Panel */}
        <AstryxSurface variant="elevated" className="p-4">
          <form onSubmit={handleSaveDocument} className="space-y-3">
            <div className="flex items-center gap-2 pb-0.5">
              <Upload className="size-4 text-indigo-500 dark:text-indigo-400" />
              <h3 className="text-xs font-semibold text-text-primary">
                Add a Document
              </h3>
            </div>

            {/* File Picker */}
            <input
              ref={fileInputRef}
              type="file"
              onChange={(e) => handleFilePicked(e.target.files?.[0] ?? null)}
              className="hidden"
            />
            {selectedFile ? (
              <div className="flex items-center justify-between gap-2 rounded-xl border border-indigo-500/25 bg-indigo-500/6 px-3 py-2">
                <div className="flex items-center gap-2 min-w-0">
                  <FileText className="size-4 shrink-0 text-indigo-500 dark:text-indigo-400" />
                  <div className="min-w-0">
                    <div className="truncate text-xs font-medium text-text-primary">
                      {selectedFile.name}
                    </div>
                    <div className="text-[10px] text-text-tertiary tabular-nums">
                      {formatBytes(selectedFile.size)}
                    </div>
                  </div>
                </div>
                <button
                  type="button"
                  onClick={() => {
                    setSelectedFile(null);
                    if (fileInputRef.current) fileInputRef.current.value = '';
                  }}
                  aria-label="Remove selected file"
                  className="flex size-6 shrink-0 items-center justify-center rounded-lg text-text-tertiary hover:bg-background-secondary-hover hover:text-text-primary"
                >
                  <X className="size-3.5" />
                </button>
              </div>
            ) : (
              <button
                type="button"
                onClick={() => fileInputRef.current?.click()}
                onDragOver={(e) => {
                  e.preventDefault();
                  setIsDragging(true);
                }}
                onDragLeave={() => setIsDragging(false)}
                onDrop={(e) => {
                  e.preventDefault();
                  setIsDragging(false);
                  handleFilePicked(e.dataTransfer.files?.[0] ?? null);
                }}
                className={cx(
                  'flex w-full items-center justify-center gap-2 rounded-xl border border-dashed px-3 py-3 text-xs font-medium transition-colors cursor-pointer',
                  isDragging
                    ? 'border-indigo-500 bg-indigo-500/8 text-indigo-600 dark:text-indigo-300'
                    : 'border-border-button-default bg-background-secondary-default/55 text-text-secondary hover:border-indigo-400 hover:text-text-primary',
                )}
              >
                <Upload className="size-3.5" />
                <span>Choose a file or drop it here</span>
              </button>
            )}

            {/* Title */}
            <div className="space-y-1">
              <label className="block text-[11px] font-medium text-text-secondary">
                Document Name
              </label>
              <input
                type="text"
                value={title}
                onChange={(e) => setTitle(e.target.value)}
                placeholder="e.g. MacBook Warranty Card"
                className="w-full rounded-xl border border-border-button-default bg-background-secondary-default/70 px-3 py-1.5 text-xs text-text-primary outline-none placeholder:text-text-tertiary focus:border-indigo-500"
              />
            </div>

            {/* Type & Optional Expiry Date */}
            <div className="grid grid-cols-1 gap-2.5 sm:grid-cols-2 lg:grid-cols-1">
              <div className="space-y-1">
                <label className="block text-[11px] font-medium text-text-secondary">
                  Document Type
                </label>
                <select
                  value={docType}
                  onChange={(e) => setDocType(e.target.value)}
                  className="w-full rounded-xl border border-border-button-default bg-background-secondary-default/70 px-2.5 py-1.5 text-xs text-text-primary outline-none focus:border-indigo-500"
                >
                  {DOC_TYPE_OPTIONS.map((opt) => (
                    <option key={opt.value} value={opt.value}>
                      {opt.label}
                    </option>
                  ))}
                </select>
              </div>

              <div className="space-y-1">
                <label className="block text-[11px] font-medium text-text-secondary">
                  Expiry Date <span className="text-text-tertiary">(optional)</span>
                </label>
                <input
                  type="date"
                  value={expiryDate}
                  onChange={(e) => setExpiryDate(e.target.value)}
                  className="w-full rounded-xl border border-border-button-default bg-background-secondary-default/70 px-2.5 py-1.5 text-xs text-text-primary outline-none focus:border-indigo-500"
                />
              </div>
            </div>

            {/* Password Lock Option */}
            <div className="rounded-xl border border-separator-border bg-background-secondary-default/45 p-2.5 space-y-2">
              <label className="flex cursor-pointer items-start gap-2 text-xs text-text-primary select-none">
                <input
                  type="checkbox"
                  checked={isLocked}
                  onChange={(e) => setIsLocked(e.target.checked)}
                  className="mt-0.5 size-3.5 rounded border-border-button-default accent-indigo-600"
                />
                <span className="font-medium leading-snug">
                  Lock with a password (only you can open it)
                </span>
              </label>

              {isLocked && (
                <div className="space-y-1.5 pt-0.5">
                  <div className="relative">
                    <input
                      type={showPassword ? 'text' : 'password'}
                      value={password}
                      onChange={(e) => setPassword(e.target.value)}
                      placeholder="Create a private password (never saved on our servers)"
                      className="w-full rounded-lg border border-border-button-default bg-background-primary-default py-1.5 ps-2.5 pe-8 text-xs text-text-primary outline-none placeholder:text-text-tertiary focus:border-indigo-500"
                    />
                    <button
                      type="button"
                      onClick={() => setShowPassword((prev) => !prev)}
                      aria-label={showPassword ? 'Hide password' : 'Show password'}
                      className="absolute right-2 top-1/2 -translate-y-1/2 text-text-tertiary hover:text-text-primary"
                    >
                      {showPassword ? (
                        <EyeOff className="size-3.5" />
                      ) : (
                        <Eye className="size-3.5" />
                      )}
                    </button>
                  </div>
                  <p className="text-[11px] leading-snug text-text-tertiary">
                    Please remember this password — locked files cannot be opened without it.
                  </p>
                </div>
              )}
            </div>

            <button
              type="submit"
              disabled={isSaving || !selectedFile}
              className="flex w-full items-center justify-center gap-1.5 rounded-xl bg-indigo-600 px-3 py-2 text-xs font-semibold text-white shadow-xs transition-colors hover:bg-indigo-500 disabled:cursor-not-allowed disabled:opacity-55"
            >
              {isSaving ? (
                <>
                  <Loader2 className="size-3.5 animate-spin" />
                  <span>Saving...</span>
                </>
              ) : (
                <>
                  <Lock className="size-3.5" />
                  <span>Save Document</span>
                </>
              )}
            </button>
          </form>
        </AstryxSurface>

        {/* Right Side: Search, Filters & Document List */}
        <div className="min-w-0 space-y-3">
          {/* Search + Type Filter Pills */}
          <div className="space-y-2">
            <div className="relative">
              <Search className="pointer-events-none absolute left-3 top-1/2 size-3.5 -translate-y-1/2 text-text-tertiary" />
              <input
                type="text"
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                placeholder="Search saved documents..."
                className="w-full rounded-xl border border-border-button-default bg-background-primary-default/85 py-1.5 ps-8 pe-8 text-xs text-text-primary outline-none placeholder:text-text-tertiary focus:border-indigo-500"
              />
              {searchQuery && (
                <button
                  type="button"
                  onClick={() => setSearchQuery('')}
                  aria-label="Clear search"
                  className="absolute right-2.5 top-1/2 -translate-y-1/2 text-text-tertiary hover:text-text-primary"
                >
                  <X className="size-3.5" />
                </button>
              )}
            </div>

            <div className="flex items-center gap-1.5 overflow-x-auto pb-0.5 no-scrollbar">
              <button
                type="button"
                onClick={() => setActiveFilter('all')}
                className={cx(
                  'shrink-0 rounded-full border px-2.5 py-1 text-[11px] font-medium transition-colors',
                  activeFilter === 'all'
                    ? 'border-indigo-500/35 bg-indigo-500/12 text-indigo-700 dark:border-indigo-400/35 dark:bg-indigo-400/20 dark:text-indigo-200'
                    : 'border-separator-border bg-background-primary-default/70 text-text-secondary hover:text-text-primary',
                )}
              >
                All
              </button>
              {DOC_TYPE_OPTIONS.map((opt) => {
                const isActive = activeFilter === opt.value;
                return (
                  <button
                    key={opt.value}
                    type="button"
                    onClick={() => setActiveFilter(isActive ? 'all' : opt.value)}
                    className={cx(
                      'shrink-0 rounded-full border px-2.5 py-1 text-[11px] font-medium transition-colors',
                      isActive
                        ? 'border-indigo-500/35 bg-indigo-500/12 text-indigo-700 dark:border-indigo-400/35 dark:bg-indigo-400/20 dark:text-indigo-200'
                        : 'border-separator-border bg-background-primary-default/70 text-text-secondary hover:text-text-primary',
                    )}
                  >
                    {opt.label}
                  </button>
                );
              })}
            </div>
          </div>

          {/* Document List */}
          {vaultQuery.isLoading ? (
            <div className="space-y-2">
              {[1, 2, 3].map((i) => (
                <div
                  key={i}
                  className="h-14 animate-pulse rounded-2xl border border-separator-border bg-background-primary-default/60"
                />
              ))}
            </div>
          ) : filteredDocuments.length === 0 ? (
            <AstryxSurface
              variant="inset"
              className="flex flex-col items-center justify-center px-4 py-8 text-center"
            >
              <FolderLock className="mb-2 size-7 text-text-tertiary" />
              <p className="text-xs font-medium text-text-primary">
                {documents.length === 0
                  ? 'Your Private Vault is empty.'
                  : 'No documents match your search.'}
              </p>
              <p className="mt-0.5 text-[11px] text-text-tertiary">
                {documents.length === 0
                  ? 'Add a receipt, warranty card, contract, or ID on the left to keep it safe.'
                  : 'Try clearing the search or choosing another document type.'}
              </p>
            </AstryxSurface>
          ) : (
            <AstryxSurface variant="elevated" className="divide-y divide-separator-border overflow-hidden">
              {filteredDocuments.map((doc) => {
                const expiry = getExpiryBadge(doc.expiryDate, doc.expiryDaysLeft);
                const isConfirming = confirmDeleteId === doc.id;
                const isRowDownloading = downloadingId === doc.id;
                const isRowDeleting = deletingId === doc.id;

                return (
                  <div
                    key={doc.id}
                    className="flex flex-col gap-2.5 p-3 transition-colors hover:bg-background-secondary-default/40 sm:flex-row sm:items-center sm:justify-between"
                  >
                    <div className="flex min-w-0 items-center gap-3">
                      <div
                        className={cx(
                          'flex size-9 shrink-0 items-center justify-center rounded-xl border',
                          doc.isEncrypted
                            ? 'border-amber-500/25 bg-amber-500/10 text-amber-600 dark:border-amber-400/25 dark:bg-amber-400/15 dark:text-amber-300'
                            : 'border-separator-border bg-background-secondary-default text-text-secondary',
                        )}
                        title={doc.isEncrypted ? 'Locked with a password' : 'Ready to download'}
                      >
                        {doc.isEncrypted ? (
                          <Lock className="size-4" />
                        ) : (
                          <FileText className="size-4" />
                        )}
                      </div>

                      <div className="min-w-0 space-y-0.5">
                        <div className="truncate text-xs font-semibold text-text-primary">
                          {doc.title || doc.fileName || 'Untitled Document'}
                        </div>
                        <div className="flex flex-wrap items-center gap-1.5 text-[11px] text-text-tertiary">
                          <span className="rounded-md border border-separator-border bg-background-secondary-default/80 px-1.5 py-0.2 text-[10px] font-medium text-text-secondary">
                            {getDocTypeLabel(doc.docType)}
                          </span>
                          <span className="tabular-nums">{formatBytes(doc.fileSize)}</span>
                          {doc.isEncrypted && (
                            <span className="inline-flex items-center gap-0.5 text-[10px] font-medium text-amber-600 dark:text-amber-400">
                              <Lock className="size-2.5" />
                              Locked
                            </span>
                          )}
                          {expiry && (
                            <span
                              className={cx(
                                'inline-flex items-center gap-1 rounded-md px-1.5 py-0.2 text-[10px] font-medium',
                                expiry.tone === 'danger' &&
                                  'bg-rose-500/12 text-rose-600 dark:text-rose-400',
                                expiry.tone === 'warning' &&
                                  'bg-amber-500/14 text-amber-700 dark:text-amber-300',
                                expiry.tone === 'neutral' &&
                                  'text-text-tertiary',
                              )}
                            >
                              {expiry.tone !== 'neutral' ? (
                                <AlertTriangle className="size-2.5" />
                              ) : (
                                <Calendar className="size-2.5" />
                              )}
                              {expiry.text}
                            </span>
                          )}
                        </div>
                      </div>
                    </div>

                    <div className="flex items-center justify-end gap-1.5 shrink-0">
                      <button
                        type="button"
                        disabled={isRowDownloading}
                        onClick={() => void handleDownloadClick(doc)}
                        className={cx(
                          'inline-flex items-center gap-1.5 rounded-lg border px-2.5 py-1.5 text-[11px] font-semibold transition-colors disabled:opacity-55',
                          doc.isEncrypted
                            ? 'border-indigo-500/30 bg-indigo-500/10 text-indigo-700 hover:bg-indigo-500/18 dark:border-indigo-400/30 dark:bg-indigo-400/15 dark:text-indigo-200'
                            : 'border-border-button-default bg-background-secondary-default text-text-primary hover:bg-background-secondary-hover',
                        )}
                      >
                        {isRowDownloading ? (
                          <Loader2 className="size-3 animate-spin" />
                        ) : doc.isEncrypted ? (
                          <LockOpen className="size-3" />
                        ) : (
                          <Download className="size-3" />
                        )}
                        <span>{doc.isEncrypted ? 'Unlock & Download' : 'Download'}</span>
                      </button>

                      {isConfirming ? (
                        <div className="inline-flex items-center gap-1 rounded-lg border border-rose-500/30 bg-rose-500/8 px-1.5 py-1">
                          <span className="px-1 text-[10px] font-medium text-rose-600 dark:text-rose-400">
                            Delete?
                          </span>
                          <button
                            type="button"
                            disabled={isRowDeleting}
                            onClick={() => void handleDeleteDocument(doc.id)}
                            className="rounded px-1.5 py-0.5 text-[10px] font-semibold bg-rose-600 text-white hover:bg-rose-500 disabled:opacity-55"
                          >
                            {isRowDeleting ? '...' : 'Yes'}
                          </button>
                          <button
                            type="button"
                            onClick={() => setConfirmDeleteId(null)}
                            className="rounded px-1.5 py-0.5 text-[10px] font-medium text-text-secondary hover:text-text-primary"
                          >
                            No
                          </button>
                        </div>
                      ) : (
                        <button
                          type="button"
                          onClick={() => setConfirmDeleteId(doc.id)}
                          aria-label={`Delete ${doc.title}`}
                          title="Delete document"
                          className="flex size-7 items-center justify-center rounded-lg text-text-tertiary transition-colors hover:bg-rose-500/12 hover:text-rose-500"
                        >
                          <Trash2 className="size-3.5" />
                        </button>
                      )}
                    </div>
                  </div>
                );
              })}
            </AstryxSurface>
          )}
        </div>
      </div>

      {/* Password Unlock Modal */}
      {unlockDoc && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/55 p-4 backdrop-blur-xs"
          onClick={() => {
            if (!isUnlocking) setUnlockDoc(null);
          }}
        >
          <div
            onClick={(e) => e.stopPropagation()}
            className="w-full max-w-sm rounded-2xl border border-border-button-default bg-background-primary-default p-4 shadow-sidebar space-y-3"
          >
            <div className="flex items-start justify-between gap-2">
              <div className="flex items-center gap-2.5 min-w-0">
                <div className="flex size-8 shrink-0 items-center justify-center rounded-xl bg-amber-500/12 text-amber-600 dark:text-amber-300">
                  <Lock className="size-4" />
                </div>
                <div className="min-w-0">
                  <h3 className="truncate text-xs font-semibold text-text-primary">
                    Unlock Document
                  </h3>
                  <p className="truncate text-[11px] text-text-tertiary">
                    {unlockDoc.title || unlockDoc.fileName}
                  </p>
                </div>
              </div>
              <button
                type="button"
                onClick={() => setUnlockDoc(null)}
                disabled={isUnlocking}
                className="rounded-lg p-1 text-text-tertiary hover:text-text-primary"
              >
                <X className="size-4" />
              </button>
            </div>

            <form onSubmit={handleUnlockAndDownload} className="space-y-2.5">
              <div className="relative">
                <input
                  autoFocus
                  type={showUnlockPassword ? 'text' : 'password'}
                  value={unlockPassword}
                  onChange={(e) => {
                    setUnlockPassword(e.target.value);
                    if (unlockError) setUnlockError(null);
                  }}
                  placeholder="Enter the password you created"
                  className="w-full rounded-xl border border-border-button-default bg-background-secondary-default/70 py-2 ps-3 pe-9 text-xs text-text-primary outline-none focus:border-indigo-500"
                />
                <button
                  type="button"
                  onClick={() => setShowUnlockPassword((prev) => !prev)}
                  aria-label={showUnlockPassword ? 'Hide password' : 'Show password'}
                  className="absolute right-2.5 top-1/2 -translate-y-1/2 text-text-tertiary hover:text-text-primary"
                >
                  {showUnlockPassword ? (
                    <EyeOff className="size-3.5" />
                  ) : (
                    <Eye className="size-3.5" />
                  )}
                </button>
              </div>

              {unlockError && (
                <p className="text-[11px] font-medium text-rose-600 dark:text-rose-400">
                  {unlockError}
                </p>
              )}

              <div className="flex items-center justify-end gap-2 pt-0.5">
                <button
                  type="button"
                  disabled={isUnlocking}
                  onClick={() => setUnlockDoc(null)}
                  className="rounded-xl border border-border-button-default px-3 py-1.5 text-xs font-medium text-text-secondary hover:text-text-primary"
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  disabled={isUnlocking}
                  className="inline-flex items-center gap-1.5 rounded-xl bg-indigo-600 px-3 py-1.5 text-xs font-semibold text-white hover:bg-indigo-500 disabled:opacity-55"
                >
                  {isUnlocking ? (
                    <>
                      <Loader2 className="size-3.5 animate-spin" />
                      <span>Opening...</span>
                    </>
                  ) : (
                    <>
                      <LockOpen className="size-3.5" />
                      <span>Unlock &amp; Download</span>
                    </>
                  )}
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
};
