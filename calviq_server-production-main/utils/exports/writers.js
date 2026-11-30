// Streaming CSV and XLSX writers: rows are written as they arrive and never
// accumulated in memory.
const fs = require('fs');
const ExcelJS = require('exceljs');

const EXCEL_MAX_ROWS = 1048575; // per sheet, excluding the header

// Text cells beginning with = + - @ (or tab/CR) would run as formulas when
// opened in a spreadsheet; prefix them with an apostrophe (OWASP CSV injection).
function safeText(v) {
  const s = String(v);
  return /^[=+\-@\t\r]/.test(s) ? "'" + s : s;
}

function csvCell(v, type) {
  if (v === null || v === undefined) return '';
  if (type === 'bool') return v ? 'Yes' : 'No';
  if (type === 'number' || type === 'money' || type === 'int') return String(v);
  const s = safeText(v);
  return /[",\r\n]|^\s|\s$/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s;
}

class CsvWriter {
  constructor(path, columns) {
    this.columns = columns;
    this.out = fs.createWriteStream(path, { encoding: 'utf8' });
    // UTF-8 BOM so Excel opens names in any language correctly
    this.out.write('﻿' + columns.map(c => csvCell(c.header, 'text')).join(',') + '\r\n');
  }
  async writeRows(rows) {
    let chunk = '';
    for (const r of rows) chunk += this.columns.map(c => csvCell(r[c.key], c.type)).join(',') + '\r\n';
    if (!this.out.write(chunk)) await new Promise(res => this.out.once('drain', res));
  }
  finish() { return new Promise((res, rej) => { this.out.on('error', rej); this.out.end(res); }); }
  abort() { try { this.out.destroy(); } catch (_) {} }
}

function xlsxValue(v, type) {
  if (v === null || v === undefined || v === '') return null;
  switch (type) {
    case 'bool': return v ? 'Yes' : 'No';
    case 'number': case 'money': case 'int': { const n = Number(v); return Number.isFinite(n) ? n : String(v); }
    case 'date': { const [y, m, d] = String(v).split('-').map(Number); return new Date(Date.UTC(y, m - 1, d)); }
    case 'datetime': { const [dp, tp = '00:00'] = String(v).split(' '); const [y, m, d] = dp.split('-').map(Number); const [hh, mm] = tp.split(':').map(Number); return new Date(Date.UTC(y, m - 1, d, hh, mm)); }
    default: return safeText(v);
  }
}

const NUMFMT = { date: 'yyyy-mm-dd', datetime: 'yyyy-mm-dd hh:mm', money: '#,##0.00', number: '#,##0.##', int: '0' };

class XlsxWriter {
  constructor(path, columns, title) {
    this.columns = columns;
    this.title = title.replace(/[\\/?*\[\]:]/g, ' ').slice(0, 28);
    this.wb = new ExcelJS.stream.xlsx.WorkbookWriter({ filename: path, useStyles: true, useSharedStrings: false });
    this.wb.creator = 'CalviQ';
    this.sheetNo = 0;
    this._newSheet();
  }
  _newSheet() {
    if (this.sheet) this.sheet.commit();
    this.sheetNo++;
    this.rowsInSheet = 0;
    this.sheet = this.wb.addWorksheet(this.sheetNo === 1 ? this.title : `${this.title} ${this.sheetNo}`, { views: [{ state: 'frozen', ySplit: 1 }] });
    this.sheet.columns = this.columns.map(c => ({
      header: c.header, key: c.key,
      width: Math.min(40, Math.max(12, c.header.length + 4, c.type === 'datetime' ? 17 : 0)),
      style: NUMFMT[c.type] ? { numFmt: NUMFMT[c.type] } : {},
    }));
    const h = this.sheet.getRow(1);
    h.font = { bold: true, color: { argb: 'FF14532D' } };
    h.fill = { type: 'pattern', pattern: 'solid', fgColor: { argb: 'FFE6EDE2' } };
    h.commit();
  }
  async writeRows(rows) {
    for (const r of rows) {
      if (this.rowsInSheet >= EXCEL_MAX_ROWS) this._newSheet();
      const vals = {};
      for (const c of this.columns) vals[c.key] = xlsxValue(r[c.key], c.type);
      this.sheet.addRow(vals).commit();
      this.rowsInSheet++;
    }
  }
  async finish() { this.sheet.commit(); await this.wb.commit(); }
  abort() { try { this.wb.stream && this.wb.stream.destroy && this.wb.stream.destroy(); } catch (_) {} }
}

module.exports = { CsvWriter, XlsxWriter, csvCell, safeText, xlsxValue };
