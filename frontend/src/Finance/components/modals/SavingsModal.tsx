import React, { useEffect, useId, useState } from 'react';
import { parseDate } from '@internationalized/date';
import { RiAddLine, RiCheckLine } from '@remixicon/react';
import { Button } from '@/components/base/buttons/button';
import { DatePicker } from '@/components/base/date-picker/date-picker';
import { Input } from '@/components/base/input/input';
import { Label } from '@/components/base/input/label';
import {
  Modal,
  ModalBody,
  ModalFooter,
  ModalHeader,
} from '@/components/base/modal/modal';
import { Select, SelectItem } from '@/components/base/select/select';
import { toast } from '@/components/base/toast/toast';
import type { SavingsPot } from '../../types';
import { useCreateSavingsPot, useUpdateSavingsPot } from '../../hooks/useFinance';

interface SavingsModalProps {
  isOpen: boolean;
  onClose: () => void;
  potToEdit?: SavingsPot | null;
}

const SOFT_FIELD_LABEL = 'text-caption-1-medium text-text-tertiary/75 font-medium';

export const SavingsModal: React.FC<SavingsModalProps> = ({
  isOpen,
  onClose,
  potToEdit,
}) => {
  const formId = useId();
  const isEditing = Boolean(potToEdit);
  const [name, setName] = useState('');
  const [targetAmount, setTargetAmount] = useState('');
  const [category, setCategory] = useState('Emergency Fund');
  const [deadlineDate, setDeadlineDate] = useState('');
  const [isSpecial, setIsSpecial] = useState('0');

  const createMutation = useCreateSavingsPot();
  const updateMutation = useUpdateSavingsPot();
  const isSaving = createMutation.isPending || updateMutation.isPending;

  useEffect(() => {
    if (!isOpen) return;
    if (potToEdit) {
      setName(potToEdit.name || '');
      setTargetAmount(String(potToEdit.targetAmount ?? ''));
      setCategory(potToEdit.category || 'Emergency Fund');
      setDeadlineDate(potToEdit.deadlineDate || '');
      setIsSpecial(String(potToEdit.isSpecial ?? 0));
    } else {
      setName('');
      setTargetAmount('');
      setCategory('Emergency Fund');
      setDeadlineDate('');
      setIsSpecial('0');
    }
  }, [isOpen, potToEdit]);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    const numAmount = parseFloat(targetAmount);
    if (!name.trim()) {
      toast.error('Enter a pot name');
      return;
    }
    if (isNaN(numAmount) || numAmount <= 0) {
      toast.error('Enter a valid target amount');
      return;
    }

    try {
      if (isEditing && potToEdit) {
        await updateMutation.mutateAsync({
          id: potToEdit.id,
          name: name.trim(),
          targetAmount: numAmount,
          category: category.trim() || 'Savings',
          deadlineDate: deadlineDate || null,
          isSpecial: parseInt(isSpecial, 10),
        });
        toast.success('Savings pot updated', {
          description: name.trim(),
        });
      } else {
        await createMutation.mutateAsync({
          name: name.trim(),
          targetAmount: numAmount,
          category: category.trim() || 'Savings',
          deadlineDate: deadlineDate || null,
          isSpecial: parseInt(isSpecial, 10),
        });
        toast.success('Savings pot created', {
          description: name.trim(),
        });
      }

      setName('');
      setTargetAmount('');
      setDeadlineDate('');
      onClose();
    } catch (err) {
      toast.error(isEditing ? 'Could not update savings pot' : 'Could not create savings pot', {
        description: err instanceof Error ? err.message : 'Please try again.',
      });
    }
  };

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
        title={isEditing ? 'Edit Savings Pot' : 'New Savings Pot'}
        titleClassName="text-text-secondary/75"
      />

      <ModalBody>
        <form id={formId} onSubmit={handleSubmit} className="space-y-3 py-0.5">
          <Input
            label={<span className={SOFT_FIELD_LABEL}>Goal or pot name</span>}
            placeholder="e.g. 6-Month Emergency Runway"
            value={name}
            onChange={setName}
            isRequired
          />

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
            <Input
              label={<span className={SOFT_FIELD_LABEL}>Target goal</span>}
              type="number"
              inputMode="decimal"
              placeholder="10000.00"
              value={targetAmount}
              onChange={setTargetAmount}
              inputClassName="font-mono font-semibold tabular-nums"
              isRequired
            />

            <Input
              label={<span className={SOFT_FIELD_LABEL}>Category</span>}
              placeholder="e.g. Emergency, Travel"
              value={category}
              onChange={setCategory}
            />
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
            <div className="flex flex-col gap-1">
              <Label className={SOFT_FIELD_LABEL}>Target date (optional)</Label>
              <DatePicker
                aria-label="Target date"
                value={deadlineDate ? parseDate(deadlineDate) : null}
                onChange={(d) => setDeadlineDate(d ? d.toString() : '')}
                className="w-full justify-start"
              />
            </div>

            <Select
              label={<span className={SOFT_FIELD_LABEL}>Vault type</span>}
              selectedKey={isSpecial}
              onSelectionChange={(key) => {
                if (key != null) setIsSpecial(String(key));
              }}
              triggerClassName="w-full h-9"
              popoverClassName="w-(--trigger-width)"
            >
              <SelectItem id="0" textValue="Liquid Reserve (Regular)">
                Liquid Reserve (Regular)
              </SelectItem>
              <SelectItem id="1" textValue="Capital Vault (Special)">
                Capital Vault (Special)
              </SelectItem>
            </Select>
          </div>
        </form>
      </ModalBody>

      <ModalFooter>
        <Button variant="secondary" onClick={onClose} disabled={isSaving}>
          Cancel
        </Button>
        <Button
          type="submit"
          form={formId}
          variant="primary"
          leadingIcon={isEditing ? RiCheckLine : RiAddLine}
          disabled={isSaving}
          className="text-text-white"
        >
          {isSaving ? 'Saving...' : isEditing ? 'Update Pot' : 'Create Pot'}
        </Button>
      </ModalFooter>
    </Modal>
  );
};
