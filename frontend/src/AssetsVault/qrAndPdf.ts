import { jsPDF } from 'jspdf';
import type { AssetItem, AssetLocation, MaintenanceLog, WarrantyRecord } from './types';

/**
 * Generates a deterministic printable SVG matrix tag (visual asset label)
 * encoding the asset ID/tag for instant print sheets (Homebox / Sortly / Shelf style).
 */
export function buildAssetTagMatrix(seedText: string, size = 15): boolean[][] {
  let hash = 2166136261;
  for (let i = 0; i < seedText.length; i++) {
    hash ^= seedText.charCodeAt(i);
    hash = Math.imul(hash, 16777619);
  }
  const grid: boolean[][] = Array.from({ length: size }, () => Array(size).fill(false));

  const drawFinder = (r0: number, c0: number) => {
    for (let r = 0; r < 5; r++) {
      for (let c = 0; c < 5; c++) {
        const border = r === 0 || r === 4 || c === 0 || c === 4;
        const center = r === 2 && c === 2;
        grid[r0 + r][c0 + c] = border || center;
      }
    }
  };
  drawFinder(0, 0);
  drawFinder(0, size - 5);
  drawFinder(size - 5, 0);

  let state = hash >>> 0;
  for (let r = 0; r < size; r++) {
    for (let c = 0; c < size; c++) {
      const inTL = r < 6 && c < 6;
      const inTR = r < 6 && c >= size - 6;
      const inBL = r >= size - 6 && c < 6;
      if (inTL || inTR || inBL) continue;
      state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
      grid[r][c] = (state & 1) === 1;
    }
  }
  return grid;
}

export interface BarcodeBar {
  x: number;
  width: number;
}

/**
 * Generates deterministic Code-like vertical barcode bars for printable asset labels.
 * Encodes start/stop guards plus character-derived bar/space widths for clean SVG rendering.
 */
export function buildBarcodeBars(code: string): { bars: BarcodeBar[]; width: number } {
  const clean = (code || 'ASSET').trim().toUpperCase().slice(0, 32);
  const pattern: number[] = [];

  // Start guard (bar, space, bar, space, bar, space)
  pattern.push(2, 1, 1, 1, 1, 2);

  // Encode each character into a deterministic 6-element bar/space tuple
  for (let i = 0; i < clean.length; i++) {
    const ch = clean.charCodeAt(i);
    const mixed = ((ch * 31) ^ (i * 17) ^ 0x5a) & 0xff;
    pattern.push(
      ((mixed >> 0) & 1) ? 2 : 1, // bar
      ((mixed >> 1) & 1) ? 2 : 1, // space
      ((mixed >> 2) & 1) ? 3 : 1, // bar
      ((mixed >> 3) & 1) ? 2 : 1, // space
      ((mixed >> 4) & 1) ? 2 : 1, // bar
      1                           // narrow separator space
    );
  }

  // Stop guard
  pattern.push(2, 1, 1, 2, 2);

  const bars: BarcodeBar[] = [];
  let cursor = 4; // quiet zone left
  for (let i = 0; i < pattern.length; i++) {
    const w = pattern[i];
    if (i % 2 === 0) {
      bars.push({ x: cursor, width: w });
    }
    cursor += w;
  }

  return { bars, width: cursor + 4 }; // quiet zone right
}

export function exportInsuranceInventoryPdf(
  items: AssetItem[],
  locations: AssetLocation[]
): void {
  const doc = new jsPDF({ unit: 'pt', format: 'a4' });
  const locMap = new Map(locations.map((l) => [l.id, l.name]));

  doc.setFontSize(18);
  doc.text('LifeSolver Insurance & Asset Inventory Report', 40, 48);
  doc.setFontSize(10);
  doc.setTextColor(100);
  doc.text(`Generated: ${new Date().toISOString().slice(0, 10)}  |  Total Items: ${items.length}`, 40, 66);

  const totalCost = items.reduce((s, i) => s + (i.cost ?? 0) * Math.max(1, i.quantity ?? 1), 0);
  const totalEst = items.reduce((s, i) => s + i.estimatedValue * Math.max(1, i.quantity ?? 1), 0);
  doc.text(
    `Original Purchase Total: $${totalCost.toFixed(2)}  |  Estimated Current Value: $${totalEst.toFixed(2)}`,
    40,
    82
  );

  let y = 112;
  doc.setFontSize(9);
  doc.setTextColor(20);
  doc.text('Tag', 40, y);
  doc.text('Item', 100, y);
  doc.text('Location', 250, y);
  doc.text('Serial #', 350, y);
  doc.text('Value', 465, y);
  doc.text('Warranty', 515, y);
  y += 8;
  doc.setDrawColor(200);
  doc.line(40, y, 555, y);
  y += 14;

  for (const item of items) {
    if (y > 780) {
      doc.addPage();
      y = 48;
    }
    doc.text((item.assetTag || '-').slice(0, 10), 40, y);
    doc.text((item.itemName || '').slice(0, 28), 100, y);
    doc.text((item.locationId ? locMap.get(item.locationId) || '-' : '-').slice(0, 18), 250, y);
    doc.text((item.serialNumber || '-').slice(0, 18), 350, y);
    doc.text(`$${item.estimatedValue.toFixed(0)}`, 465, y);
    doc.text((item.warrantyExpiry || '-').slice(0, 10), 515, y);
    y += 16;
  }

  doc.save(`lifesolver-insurance-inventory-${new Date().toISOString().slice(0, 10)}.pdf`);
}

export function exportProvenancePackPdf(params: {
  item: AssetItem;
  location: AssetLocation | null;
  warranties: WarrantyRecord[];
  maintenance: MaintenanceLog[];
}): void {
  const { item, location, warranties, maintenance } = params;
  const doc = new jsPDF({ unit: 'pt', format: 'a4' });

  doc.setFontSize(18);
  doc.text(`Asset Provenance & Resale Pack`, 40, 48);
  doc.setFontSize(11);
  doc.setTextColor(90);
  doc.text(`${item.assetTag || 'UNTAGGED'}  —  ${item.itemName}`, 40, 68);

  doc.setTextColor(25);
  doc.setFontSize(10);
  const rows: Array<[string, string]> = [
    ['Brand / Model', `${item.brand || '-'} / ${item.modelNumber || '-'}`],
    ['Serial Number', item.serialNumber || '-'],
    ['Barcode', item.barcode || '-'],
    ['Location', location?.name || '-'],
    ['Condition / Status', `${item.condition || '-'} / ${item.status || '-'}`],
    ['Purchase Date & Store', `${item.purchaseDate || '-'}  (${item.store || '-'})`],
    ['Purchase Price', item.cost != null ? `${item.currency || 'USD'} ${item.cost.toFixed(2)}` : '-'],
    ['Estimated Current Value', `${item.currency || 'USD'} ${item.estimatedValue.toFixed(2)}`],
    ['Return Deadline', item.returnDeadline || '-'],
    ['Warranty Expiry', item.warrantyExpiry || '-'],
    ['Heir / Estate Assignee', item.heirAssignee || '-'],
    ['Recall Status', item.recallStatus || 'none']
  ];

  let y = 104;
  for (const [k, v] of rows) {
    doc.setFont('helvetica', 'bold');
    doc.text(k, 40, y);
    doc.setFont('helvetica', 'normal');
    doc.text(v, 200, y);
    y += 18;
  }

  if (warranties.length > 0) {
    y += 12;
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(12);
    doc.text('Warranties', 40, y);
    y += 16;
    doc.setFont('helvetica', 'normal');
    doc.setFontSize(9.5);
    for (const w of warranties) {
      doc.text(`• ${w.providerName} (${w.warrantyType || 'manufacturer'}) — expires ${w.expiryDate}`, 48, y);
      y += 14;
    }
  }

  if (maintenance.length > 0) {
    y += 12;
    doc.setFont('helvetica', 'bold');
    doc.setFontSize(12);
    doc.text('Maintenance & Service History', 40, y);
    y += 16;
    doc.setFont('helvetica', 'normal');
    doc.setFontSize(9.5);
    for (const m of maintenance) {
      doc.text(`• ${m.completedDate || m.dueDate || '-'} — ${m.title} (${m.logType}) $${Number(m.cost ?? 0).toFixed(2)}`, 48, y);
      y += 14;
    }
  }

  doc.save(`provenance-${item.assetTag || item.id}.pdf`);
}
