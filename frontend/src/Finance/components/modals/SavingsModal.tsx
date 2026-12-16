import React, { useId, useState } from 'react';
import { parseDate } from '@internationalized/date';
import { RiAddLine } from '@remixicon/react';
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
import { useCreateSavingsPot } from '../../hooks/useFinance';

interface SavingsModalProps {
  isOpen: boolean;
  onClose: () => void;
}

export const SavingsModal: React.FC<SavingsModalProps> = ({ isOpen, onClose }) => {
  const formId = useId();
  const [name, setName] = useState('');
  const [targetAmount, setTargetAmount] = useState('');
  const [category, setCategory] = useState('Emergency Fund');
  const [deadlineDate, setDeadlineDate] = useState('');
  const [isSpecial, setIsSpecial] = useState('0');

  const createMutation = useCreateSavingsPot();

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

      setName('');
      setTargetAmount('');
      setDeadlineDate('');
      onClose();
    } catch (err) {
      toast.error('Could not create savings pot', {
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
      isDismissable={!createMutation.isPending}
    >
      <ModalHeader
        title="New Savings Pot"
        description="Set aside funds for an objective without mixing into daily spend."
      />

      <ModalBody>
        <form id={formId} onSubmit={handleSubmit} className="space-y-4 py-0.5">
          <Input
            label="Goal or pot name"
            placeholder="e.g. 6-Month Emergency Runway"
            value={name}
            onChange={setName}
            isRequired
          />

          <Input
            label="Target goal"
            type="number"
            inputMode="decimal"
            placeholder="10000.00"
            value={targetAmount}
            onChange={setTargetAmount}
            inputClassName="font-mono font-semibold tabular-nums"
            isRequired
          />

          <Input
            label="Category"
            placeholder="e.g. Emergency, Travel, Hardware"
            value={category}
            onChange={setCategory}
          />

          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div className="flex flex-col gap-1">
              <Label>Target date (optional)</Label>
              <DatePicker
                aria-label="Target date"
                value={deadlineDate ? parseDate(deadlineDate) : null}
                onChange={(d) => setDeadlineDate(d ? d.toString() : '')}
              />
            </div>

            <Select
              label="Vault type"
              selectedKey={isSpecial}
              onSelectionChange={(key) => {
                if (key != null) setIsSpecial(String(key));
              }}
              triggerClassName="w-full"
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
        <Button variant="secondary" onClick={onClose} disabled={createMutation.isPending}>
          Cancel
        </Button>
        <Button
          type="submit"
          form={formId}
          variant="primary"
          leadingIcon={RiAddLine}
          disabled={createMutation.isPending}
          className="text-text-white"
        >
          {createMutation.isPending ? 'Creating...' : 'Create Pot'}
        </Button>
      </ModalFooter>
    </Modal>
  );
};
