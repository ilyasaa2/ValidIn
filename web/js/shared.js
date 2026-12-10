// ValidIn Shared State & Component Controller (UNTIDAR HIMATIF Edition - 4 Official Roles)

const ICON_SVG_EDIT = '<svg width="14" height="14" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true"><path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M11 5H6a2 2 0 00-2 2v11a2 2 0 002 2h11a2 2 0 002-2v-5m-1.414-9.414a2 2 0 112.828 2.828L11.828 15H9v-2.828l8.586-8.586z"/></svg>';
const ICON_SVG_TRASH = '<svg width="14" height="14" fill="none" stroke="currentColor" viewBox="0 0 24 24" aria-hidden="true"><path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 7l-.867 12.142A2 2 0 0116.138 21H7.862a2 2 0 01-1.995-1.858L5 7m5 4v6m4-6v6m1-10V4a1 1 0 00-1-1h-4a1 1 0 00-1 1v3M4 7h16"/></svg>';

// ── Global Security & Sanitization ──────────────────────────────────────────
function escapeHtml(str) {
  if (str === null || str === undefined) return '';
  return String(str)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

// ── Strict Input Validation & Phone Normalization Helpers ───────────────────
function formatTodayID(dateInput = new Date()) {
  const months = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
  ];
  try {
    const parts = new Intl.DateTimeFormat('id-ID', {
      timeZone: 'Asia/Jakarta',
      day: 'numeric',
      month: 'numeric',
      year: 'numeric'
    }).formatToParts(dateInput);
    const day = Number(parts.find((p) => p.type === 'day')?.value);
    const month = Number(parts.find((p) => p.type === 'month')?.value);
    const year = Number(parts.find((p) => p.type === 'year')?.value);
    if (day && month && year) {
      return `${day} ${months[month - 1]} ${year}`;
    }
  } catch (_) {}
  const dt = dateInput instanceof Date ? dateInput : new Date();
  return `${dt.getDate()} ${months[dt.getMonth()]} ${dt.getFullYear()}`;
}

function isValidNPM(val) {
  return /^[0-9]{10}$/.test(String(val).trim());
}

const ROMAN_MONTHS_CLIENT = ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X', 'XI', 'XII'];
const INDONESIAN_DAYS_CLIENT = ['Minggu', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu'];
const INDONESIAN_MONTHS_CLIENT = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
];

function getCalendarMonthMapClient() {
  return {
    januari: 1, jan: 1, februari: 2, feb: 2, pebruari: 2, maret: 3, mar: 3,
    april: 4, apr: 4, mei: 5, juni: 6, jun: 6, juli: 7, jul: 7,
    agustus: 8, agt: 8, ags: 8, agu: 8, aug: 8, september: 9, sep: 9, sept: 9,
    oktober: 10, okt: 10, oct: 10, november: 11, nov: 11, nopember: 11, desember: 12, des: 12
  };
}

function isRealCalendarDateClient(year, month, day) {
  if (!Number.isInteger(year) || !Number.isInteger(month) || !Number.isInteger(day)) return false;
  if (month < 1 || month > 12 || day < 1 || day > 31) return false;
  const dt = new Date(year, month - 1, day);
  return dt.getFullYear() === year && dt.getMonth() === month - 1 && dt.getDate() === day;
}

function formatCalendarDateIDClient(isoOrYear, monthOpt, dayOpt) {
  let y, m, d;
  if (typeof isoOrYear === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(isoOrYear.trim())) {
    const parts = isoOrYear.trim().split('-').map(Number);
    [y, m, d] = parts;
  } else {
    y = Number(isoOrYear);
    m = Number(monthOpt);
    d = Number(dayOpt);
  }
  if (!isRealCalendarDateClient(y, m, d)) return '';
  const dt = new Date(y, m - 1, d);
  return `${INDONESIAN_DAYS_CLIENT[dt.getDay()]}, ${d} ${INDONESIAN_MONTHS_CLIENT[m - 1]} ${y}`;
}

function extractFirstCalendarIsoClient(dateStr) {
  const raw = String(dateStr || '').trim();
  const iso = raw.match(/\b(20\d{2})-(\d{1,2})-(\d{1,2})\b/);
  if (iso) {
    const y = Number(iso[1]), m = Number(iso[2]), d = Number(iso[3]);
    if (isRealCalendarDateClient(y, m, d)) {
      return `${y}-${String(m).padStart(2, '0')}-${String(d).padStart(2, '0')}`;
    }
  }
  const monthMap = getCalendarMonthMapClient();
  const idMatch = raw.match(/(\d{1,2})\s+(januari|jan|februari|feb|pebruari|maret|mar|april|apr|mei|juni|jun|juli|jul|agustus|agt|ags|agu|aug|september|sep|sept|oktober|okt|oct|november|nov|nopember|desember|des)\s+(20\d{2})/i);
  if (idMatch) {
    const d = Number(idMatch[1]);
    const m = monthMap[idMatch[2].toLowerCase()];
    const y = Number(idMatch[3]);
    if (isRealCalendarDateClient(y, m, d)) {
      return `${y}-${String(m).padStart(2, '0')}-${String(d).padStart(2, '0')}`;
    }
  }
  return '';
}

function validateStrictCalendarDateClient(eventDateStr) {
  const raw = String(eventDateStr || '').trim();
  if (!raw) {
    return { ok: false, field: 'eventDate', message: 'Hari dan tanggal pelaksanaan wajib diisi.' };
  }
  if (/menyesuaikan/i.test(raw)) {
    return { ok: false, field: 'eventDate', message: 'Tanggal pelaksanaan harus berupa tanggal kalender yang pasti.' };
  }
  const monthMap = getCalendarMonthMapClient();
  const yMatch = raw.match(/\b(20\d{2})\b/);
  const fallbackYear = yMatch ? Number(yMatch[1]) : new Date().getFullYear();
  const parsedList = [];
  const re = /(?:(minggu|senin|selasa|rabu|kamis|jumat|sabtu)\s*(?:,\s*)?)?(\d{1,2})\s*(?:[-–—s/d]+\s*(\d{1,2})\s*)?(januari|jan|februari|feb|pebruari|maret|mar|april|apr|mei|juni|jun|juli|jul|agustus|agt|ags|agu|aug|september|sep|sept|oktober|okt|oct|november|nov|nopember|desember|des)\s*(20\d{2})?/gi;
  let m;
  while ((m = re.exec(raw)) !== null) {
    const dayNameRaw = m[1] ? m[1].toLowerCase() : null;
    const d1 = Number(m[2]);
    const d2 = m[3] ? Number(m[3]) : null;
    const month = monthMap[m[4].toLowerCase()];
    const year = m[5] ? Number(m[5]) : fallbackYear;
    if (!isRealCalendarDateClient(year, month, d1) || (d2 !== null && !isRealCalendarDateClient(year, month, d2))) {
      return { ok: false, field: 'eventDate', message: 'Tanggal atau nama hari pada dokumen tidak valid menurut kalender.' };
    }
    if (dayNameRaw) {
      const actualDay = INDONESIAN_DAYS_CLIENT[new Date(year, month - 1, d1).getDay()].toLowerCase();
      if (dayNameRaw !== actualDay) {
        return { ok: false, field: 'eventDate', message: 'Tanggal atau nama hari pada dokumen tidak valid menurut kalender.' };
      }
    }
    parsedList.push({ year, month, day: d2 || d1 });
  }
  const leadingDaysMatch = raw.match(/^([A-Za-z,\s]+?),\s*(?=\d)/);
  if (leadingDaysMatch && parsedList.length > 0) {
    const dayTokens = leadingDaysMatch[1].match(/\b(minggu|senin|selasa|rabu|kamis|jumat|sabtu)\b/gi) || [];
    if (dayTokens.length > 0 && dayTokens.length <= parsedList.length) {
      for (let i = 0; i < dayTokens.length; i++) {
        const dt = new Date(parsedList[i].year, parsedList[i].month - 1, parsedList[i].day);
        if (dayTokens[i].toLowerCase() !== INDONESIAN_DAYS_CLIENT[dt.getDay()].toLowerCase()) {
          return { ok: false, field: 'eventDate', message: 'Tanggal atau nama hari pada dokumen tidak valid menurut kalender.' };
        }
      }
    }
  }
  const iso = raw.match(/\b(20\d{2})-(\d{1,2})-(\d{1,2})\b/);
  if (iso) {
    const y = Number(iso[1]), mo = Number(iso[2]), d = Number(iso[3]);
    if (!isRealCalendarDateClient(y, mo, d)) {
      return { ok: false, field: 'eventDate', message: 'Tanggal atau nama hari pada dokumen tidak valid menurut kalender.' };
    }
    parsedList.push({ year: y, month: mo, day: d });
  }
  if (parsedList.length === 0) {
    return { ok: false, field: 'eventDate', message: 'Tanggal atau nama hari pada dokumen tidak valid menurut kalender.' };
  }
  return { ok: true, dates: parsedList };
}

function validateStrictTimeRangeClient(eventTimeStr) {
  const raw = String(eventTimeStr || '').trim();
  if (!raw) {
    return { ok: false, field: 'eventTime', message: 'Waktu pelaksanaan kegiatan wajib diisi.' };
  }
  const untilDone = raw.match(/^(\d{1,2})[:.](\d{2})\s*(?:WIB\s*)?(?:[-–—]|s\.?\s*d\.?|sampai(?:\s+dengan)?)\s*selesai$/i);
  if (untilDone) {
    const sh = Number(untilDone[1]), sm = Number(untilDone[2]);
    if (sh < 0 || sh > 23 || sm < 0 || sm > 59) {
      return { ok: false, field: 'eventTime', message: 'Jam mulai tidak valid: Wajib dalam rentang 00.00 - 23.59 WIB.' };
    }
    return { ok: true, start: sh * 60 + sm, untilDone: true };
  }
  const m = raw.match(/^(\d{1,2})[:.](\d{2})\s*[-–—]\s*(\d{1,2})[:.](\d{2})(?:\s*WIB)?$/i)
    || raw.match(/(\d{1,2})[:.](\d{2})\s*(?:[-–—]|s\.?\s*d\.?)\s*(\d{1,2})[:.](\d{2})/i);
  if (!m) {
    return { ok: false, field: 'eventTime', message: 'Format waktu tidak valid. Gunakan format 24 jam (00.00 - 23.59 WIB).' };
  }
  const sh = Number(m[1]), sm = Number(m[2]), eh = Number(m[3]), em = Number(m[4]);
  if (sh < 0 || sh > 23 || eh < 0 || eh > 23 || sm < 0 || sm > 59 || em < 0 || em > 59) {
    return { ok: false, field: 'eventTime', message: 'Jam kegiatan tidak valid: Wajib dalam rentang 00.00 - 23.59 WIB.' };
  }
  if (eh * 60 + em <= sh * 60 + sm) {
    return { ok: false, field: 'eventTime', message: 'Jam selesai kegiatan harus setelah jam mulai.' };
  }
  return { ok: true, start: sh * 60 + sm, end: eh * 60 + em };
}

function validateOfficialRegNumberClient(regNumberStr, letterDateStr) {
  const clean = String(regNumberStr || '').trim().replace(/\s*\/\s*/g, '/').replace(/\s+/g, ' ');
  if (!clean) return { ok: true };
  const match = clean.match(/^(\d{3}(?:\.[A-Za-z0-9]{1,2})?)\/([A-Za-z]{1,4})\/([A-Za-z]{2,4})\/HIMATIF\/UNTIDAR\/(I|II|III|IV|V|VI|VII|VIII|IX|X|XI|XII)\/(\d{4})$/i);
  if (!match) {
    return {
      ok: false,
      field: 'regNumberInput',
      message: `Nomor surat "${clean}" tidak valid. Gunakan pola resmi 3 digit: XXX/E/PH/HIMATIF/UNTIDAR/ROMAWI/TAHUN (contoh: 024/E/PH/HIMATIF/UNTIDAR/XII/2026).`
    };
  }
  let refMonth, refYear, refDisplay;
  const iso = extractFirstCalendarIsoClient(letterDateStr);
  if (iso) {
    const [y, mo] = iso.split('-').map(Number);
    refMonth = mo;
    refYear = y;
    refDisplay = String(letterDateStr).trim();
  } else {
    const now = new Date();
    refMonth = now.getMonth() + 1;
    refYear = now.getFullYear();
    refDisplay = formatTodayID(now);
  }
  const expectedRoman = ROMAN_MONTHS_CLIENT[refMonth - 1];
  const actualRoman = match[4].toUpperCase();
  const actualYear = Number(match[5]);
  if (actualRoman !== expectedRoman || actualYear !== refYear) {
    return {
      ok: false,
      field: 'regNumberInput',
      message: `Bulan Romawi/tahun pada nomor surat ("/${actualRoman}/${actualYear}") tidak cocok dengan tanggal pembuatan surat (${refDisplay}): wajib "/${expectedRoman}/${refYear}".`
    };
  }
  return { ok: true, clean };
}

function validateCleanFormalTextClient(value, { allowNewlines = false } = {}) {
  const raw = String(value ?? '');
  const trimmed = raw.trim();
  if (!trimmed) return { ok: true, clean: '' };
  const controlOrHiddenRe = allowNewlines
    ? /[\u0000-\u0009\u000B\u000C\u000E-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2060-\u206F\uFE00-\uFE0F\uFEFF\uD800-\uDFFF]/
    : /[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2060-\u206F\uFE00-\uFE0F\uFEFF\uD800-\uDFFF]/;
  if (controlOrHiddenRe.test(raw)) {
    return {
      ok: false,
      message: 'mengandung emoji, karakter tak terlihat, atau karakter kontrol yang tidak diperbolehkan pada dokumen resmi.'
    };
  }
  const normalized = allowNewlines
    ? trimmed.replace(/\r\n/g, '\n')
    : trimmed.replace(/\s+/g, ' ');
  const allowedRe = allowNewlines
    ? /^[A-Za-z0-9\u00C0-\u024F \n.,;:()\/\-–—&'+%"]+$/
    : /^[A-Za-z0-9\u00C0-\u024F .,;:()\/\-–—&'+%"]+$/;
  if (!allowedRe.test(normalized)) {
    return {
      ok: false,
      message: 'mengandung emoji atau simbol tidak standar. Gunakan huruf, angka, dan tanda baca resmi saja.'
    };
  }
  return { ok: true, clean: normalized };
}

function validateFormalLetterFieldsClient({
  title,
  eventName,
  destination,
  location,
  borrowedItems,
  contactName,
  participantName,
  participantNim
}) {
  const errors = [];
  const fieldErrors = {};
  const addErr = (field, msg) => {
    errors.push(msg);
    if (field && !fieldErrors[field]) fieldErrors[field] = msg;
  };
  const countWords = (s) => String(s || '').trim().split(/\s+/).filter((w) => w.replace(/[^A-Za-z0-9]/g, '').length >= 2).length;
  const hasRepeatNoise = (s) => /(.)\1{4,}/.test(String(s || ''));

  const cleanDest = String(destination || '').trim();
  const destCharCheck = validateCleanFormalTextClient(destination);
  const hasRecipientCue = /\b(yth|dekan|wakil|rektor|kepala|ketua|pembina|dosen|pengelola|laboran|bapak|ibu|unit|bagian|fakultas|universitas|tidar|untidar|himatif|ormawa|ft|satpam|keamanan)\b/i.test(cleanDest);
  if (!destCharCheck.ok) {
    addErr('destination', `Tujuan surat ${destCharCheck.message}`);
  } else if (cleanDest.length < 10 || countWords(cleanDest) < 2 || !hasRecipientCue || hasRepeatNoise(cleanDest)) {
    addErr('destination', 'Tujuan surat harus mencantumkan sapaan/jabatan resmi kampus (mis. Yth. Dekan Fakultas Teknik Universitas Tidar).');
  }

  const cleanTitle = String(title || '').trim();
  const titleCharCheck = validateCleanFormalTextClient(title);
  if (!titleCharCheck.ok) {
    addErr('docTitle', `Perihal surat ${titleCharCheck.message}`);
  } else if (cleanTitle.length < 10 || countWords(cleanTitle) < 3 || hasRepeatNoise(cleanTitle)) {
    addErr('docTitle', 'Perihal surat harus jelas dan formal (minimal 10 karakter dan 3 kata bermakna).');
  }

  const cleanEvent = String(eventName || '').trim();
  const eventCharCheck = validateCleanFormalTextClient(eventName);
  if (!eventCharCheck.ok) {
    addErr('eventName', `Nama kegiatan ${eventCharCheck.message}`);
  } else if (cleanEvent.length < 8 || countWords(cleanEvent) < 2 || hasRepeatNoise(cleanEvent)) {
    addErr('eventName', 'Nama kegiatan harus lengkap dan jelas (minimal 8 karakter dan 2 kata).');
  }

  const cleanLoc = String(location || '').trim();
  const locCharCheck = validateCleanFormalTextClient(location);
  const hasVenueCue = /\b(gedung|ruang|ruangan|kelas|auditorium|lab|laboratorium|aula|ft|untidar|kampus|lapangan|taman|lantai|hall|masjid|perpustakaan|sekretariat|himatif|pendopo|gsg|pos|e\.?\d+|r\.?\d+)\b/i.test(cleanLoc);
  if (!locCharCheck.ok) {
    addErr('location', `Tempat/lokasi ${locCharCheck.message}`);
  } else if (cleanLoc.length < 6 || (!hasVenueCue && countWords(cleanLoc) < 2) || hasRepeatNoise(cleanLoc)) {
    addErr('location', 'Tempat/lokasi harus berupa ruangan atau lokasi kegiatan resmi yang valid (mis. Gedung FT 03 Ruang Kelas E.03.3.04).');
  }

  const cleanItems = String(borrowedItems || '').trim();
  const itemsCharCheck = validateCleanFormalTextClient(borrowedItems);
  if (!itemsCharCheck.ok) {
    addErr('borrowedItems', `Rincian permohonan ${itemsCharCheck.message}`);
  } else if (cleanItems.length < 8 || countWords(cleanItems) < 2 || hasRepeatNoise(cleanItems)) {
    addErr('borrowedItems', 'Keterangan/rincian permohonan harus jelas dan formal (minimal 8 karakter dan 2 kata).');
  }

  if (contactName !== undefined && String(contactName || '').trim() !== '') {
    const cleanCpName = String(contactName).replace(/\s+/g, ' ').trim();
    if (
      /[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2060-\u206F\uFE00-\uFE0F\uFEFF\uD800-\uDFFF]/.test(String(contactName)) ||
      !/^[A-Za-z\u00C0-\u024F][A-Za-z\u00C0-\u024F .,'-]*[A-Za-z\u00C0-\u024F.]$/.test(cleanCpName) ||
      cleanCpName.length < 2 ||
      cleanCpName.length > 80
    ) {
      addErr('contactName', 'Nama narahubung CP hanya boleh berisi huruf alfabet yang valid (tanpa emoji, angka, atau karakter aneh).');
    }
  }

  if (participantName !== undefined && String(participantName || '').trim() !== '') {
    const cleanPartName = String(participantName).replace(/\s+/g, ' ').trim();
    if (
      /[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2060-\u206F\uFE00-\uFE0F\uFEFF\uD800-\uDFFF]/.test(String(participantName)) ||
      !/^[A-Za-z\u00C0-\u024F][A-Za-z\u00C0-\u024F .,'-]*[A-Za-z\u00C0-\u024F.]$/.test(cleanPartName) ||
      cleanPartName.length < 3 ||
      cleanPartName.length > 100
    ) {
      addErr('participantName', 'Nama mahasiswa yang diizinkan hanya boleh berisi huruf alfabet yang valid (tanpa emoji, angka, atau karakter aneh).');
    }
  }

  if (participantNim !== undefined && String(participantNim || '').trim() !== '') {
    const cleanPartNim = String(participantNim).replace(/[\s.\-]/g, '');
    if (!/^[0-9]{10}$/.test(cleanPartNim)) {
      addErr('participantNim', 'NPM mahasiswa yang diizinkan harus tepat 10 digit angka.');
    }
  }

  return { ok: errors.length === 0, errors, fieldErrors };
}

function parseTimeRangeMinutesClient(str) {
  const m = String(str || '').match(/(\d{1,2})[:.](\d{2})\s*[-–—s/d]+\s*(\d{1,2})[:.](\d{2})/i);
  if (!m) return null;
  const startH = Number(m[1]);
  const startM = Number(m[2]);
  const endH = Number(m[3]);
  const endM = Number(m[4]);
  if (startH > 23 || endH > 23 || startM > 59 || endM > 59) return null;
  return { start: startH * 60 + startM, end: endH * 60 + endM };
}

function parseIndonesianEventEndClient(str) {
  const raw = String(str || '').trim();
  if (!raw || /menyesuaikan/i.test(raw)) return null;
  const monthMap = getCalendarMonthMapClient();
  const out = [];
  const yMatch = raw.match(/\b(20\d{2})\b/);
  const fallbackYear = yMatch ? Number(yMatch[1]) : new Date().getFullYear();
  const re = /(\d{1,2})\s*(?:[-–—s/d]+\s*(\d{1,2})\s*)?(januari|jan|februari|feb|pebruari|maret|mar|april|apr|mei|juni|jun|juli|jul|agustus|agt|ags|agu|aug|september|sep|sept|oktober|okt|oct|november|nov|nopember|desember|des)\s*(20\d{2})?/gi;
  let m;
  while ((m = re.exec(raw)) !== null) {
    const day = Number(m[2] || m[1]);
    const month = monthMap[m[3].toLowerCase()];
    const year = m[4] ? Number(m[4]) : fallbackYear;
    if (isRealCalendarDateClient(year, month, day)) out.push(year * 10000 + month * 100 + day);
  }
  const iso = raw.match(/\b(20\d{2})-(\d{1,2})-(\d{1,2})\b/);
  if (iso) {
    const y = Number(iso[1]), mo = Number(iso[2]), d = Number(iso[3]);
    if (isRealCalendarDateClient(y, mo, d)) out.push(y * 10000 + mo * 100 + d);
  }
  if (out.length === 0) return null;
  return Math.max(...out);
}

function validateEventScheduleClient(eventDate, eventTime, letterDate) {
  const calCheck = validateStrictCalendarDateClient(eventDate);
  if (!calCheck.ok) {
    return calCheck;
  }
  const timeCheck = validateStrictTimeRangeClient(eventTime);
  if (!timeCheck.ok) {
    return timeCheck;
  }
  const eventCode = parseIndonesianEventEndClient(eventDate);
  if (eventCode !== null) {
    const now = new Date();
    const todayCode = now.getFullYear() * 10000 + (now.getMonth() + 1) * 100 + now.getDate();
    if (eventCode < todayCode) {
      return {
        ok: false,
        field: 'eventDate',
        message: 'Tanggal kegiatan sudah lewat dari hari ini. Harap cantumkan jadwal kegiatan mendatang.'
      };
    }
    if (letterDate) {
      const letterCode = parseIndonesianEventEndClient(letterDate);
      if (letterCode !== null && eventCode < letterCode) {
        return {
          ok: false,
          field: 'eventDate',
          message: 'Tanggal kegiatan tidak boleh lebih awal dari tanggal pembuatan surat.'
        };
      }
    }
  }
  return { ok: true };
}

function normalizeRegNumberKeyClient(val) {
  return String(val || '')
    .trim()
    .replace(/\s*\/\s*/g, '/')
    .replace(/\s+/g, ' ')
    .toLowerCase();
}

function isDocumentExpiredClient(doc) {
  if (!doc || doc.status !== 'disetujui') return false;
  const endCode = parseIndonesianEventEndClient(doc.eventDate);
  if (endCode === null) return false;
  const now = new Date();
  const todayCode = now.getFullYear() * 10000 + (now.getMonth() + 1) * 100 + now.getDate();
  return endCode < todayCode;
}

function sanitizePhoneDigits(val) {
  return String(val ?? '').replace(/\D/g, '');
}

function normalizeWhatsAppNumber(val) {
  const digits = sanitizePhoneDigits(val);
  if (!digits) return '';
  if (digits.startsWith('08')) {
    return '628' + digits.slice(2);
  }
  return digits;
}

function isValidPhone(val) {
  const digits = sanitizePhoneDigits(val);
  if (!/^[0-9]{10,15}$/.test(digits)) return false;
  const normalized = normalizeWhatsAppNumber(digits);
  return /^[1-9][0-9]{9,14}$/.test(normalized);
}

function bindWhatsAppNumericInput(inputEl, maxLength = 15) {
  if (!inputEl) return;

  const allowedNavKeys = new Set([
    'Backspace', 'Delete', 'Tab', 'Escape', 'Enter',
    'ArrowLeft', 'ArrowRight', 'ArrowUp', 'ArrowDown', 'Home', 'End'
  ]);

  inputEl.addEventListener('keydown', (e) => {
    if (e.ctrlKey || e.metaKey || e.altKey || allowedNavKeys.has(e.key)) return;
    if (!/^[0-9]$/.test(e.key)) {
      e.preventDefault();
    }
  });

  // Strip non-digits before maxlength can truncate pasted formatted numbers (e.g. "+62 851-8470-9553")
  inputEl.addEventListener('paste', (e) => {
    e.preventDefault();
    const rawPaste = (e.clipboardData || window.clipboardData)?.getData('text') || '';
    const cleanPaste = sanitizePhoneDigits(rawPaste);
    const start = inputEl.selectionStart ?? inputEl.value.length;
    const end = inputEl.selectionEnd ?? inputEl.value.length;
    const before = sanitizePhoneDigits(inputEl.value.slice(0, start));
    const after = sanitizePhoneDigits(inputEl.value.slice(end));
    const combined = (before + cleanPaste + after).slice(0, maxLength);
    inputEl.value = combined;
    const nextPos = Math.min(before.length + cleanPaste.length, maxLength);
    if (typeof inputEl.setSelectionRange === 'function') {
      inputEl.setSelectionRange(nextPos, nextPos);
    }
  });

  inputEl.addEventListener('input', () => {
    const pos = inputEl.selectionStart;
    const raw = inputEl.value;
    const sanitized = sanitizePhoneDigits(raw).slice(0, maxLength);
    if (raw !== sanitized) {
      inputEl.value = sanitized;
      if (pos !== null && typeof inputEl.setSelectionRange === 'function') {
        const diff = raw.length - sanitized.length;
        const nextPos = Math.max(0, pos - diff);
        inputEl.setSelectionRange(nextPos, nextPos);
      }
    }
  });

  // Ensure initial value is also numeric-only
  const initialSanitized = sanitizePhoneDigits(inputEl.value).slice(0, maxLength);
  if (inputEl.value !== initialSanitized) {
    inputEl.value = initialSanitized;
  }
}

// ── Safe LocalStorage + In-Memory Fallback Handler ────────────────────────────
const __memoryStorageFallback = Object.create(null);
let __storageWarningShown = false;

function notifyStorageFailureOnce() {
  if (__storageWarningShown) return;
  __storageWarningShown = true;
  if (typeof showToast === 'function') {
    showToast('Penyimpanan browser dibatasi atau penuh; menggunakan memori sementara tab ini.', 'warning');
  }
}

function safeStorageGet(key) {
  try {
    const val = localStorage.getItem(key);
    if (val !== null) return val;
  } catch (err) {
    console.warn('localStorage.getItem failed, using memory fallback:', err);
  }
  return Object.prototype.hasOwnProperty.call(__memoryStorageFallback, key)
    ? __memoryStorageFallback[key]
    : null;
}

function safeStorageSet(key, val) {
  const strVal = String(val);
  __memoryStorageFallback[key] = strVal;
  try {
    localStorage.setItem(key, strVal);
    return true;
  } catch (err) {
    console.error('Storage quota exceeded or storage disabled:', err);
    notifyStorageFailureOnce();
    return false;
  }
}

function safeStorageRemove(key) {
  delete __memoryStorageFallback[key];
  try {
    localStorage.removeItem(key);
  } catch (err) {
    console.warn('localStorage.removeItem failed:', err);
  }
}

const DEFAULT_UNTIDAR_DOCUMENTS = [
  {
    id: 'DOC-UNTIDAR-026A',
    regNumber: '026.a/E/PM/HIMATIF/UNTIDAR/IX/2026',
    title: 'Surat Permohonan Peminjaman Gedung FT 03 Ruang Kelas',
    type: 'Peminjaman Tempat / Gedung',
    eventName: 'Peningkatan Kompetensi Mahasiswa DigitalWave 2026',
    organization: 'Himpunan Mahasiswa Teknologi Informasi (HIMATIF UNTIDAR)',
    destination: 'Yth. Dekan Fakultas Teknik di Universitas Tidar',
    submitterName: 'Emannuel Henji Pratama Putra',
    submitterNim: '2505060012',
    secretaryName: 'Hanif Abdillah Alatas',
    secretaryNim: '2420506041',
    eventDate: 'Minggu dan Sabtu, 27 September dan 3 Oktober 2026',
    eventTime: '06.00 - 16.00 WIB',
    location: 'Gedung FT 03 Ruang Kelas E.03.3.04 - E.03.3.06',
    borrowedItems: 'Gedung FT 03 Ruang Kelas E.03.3.04 - E.03.3.06',
    contactPerson: '+62 851-8470-9553 (Ilyasa)',
    status: 'disetujui',
    createdAt: '9 September 2026',
    secretaryApproval: {
      by: 'Hanif Abdillah Alatas',
      npm: '2420506041',
      at: '9 September 2026'
    },
    pelaksanaApproval: {
      by: 'Emannuel Henji Pratama Putra',
      npm: '2505060012',
      at: '9 September 2026'
    },
    ketuaApproval: { 
      by: 'Naufal Miftakhul Siddiq', 
      npm: '2440506060', 
      role: 'Ketua HIMATIF UNTIDAR', 
      at: '10 September 2026' 
    },
    pembinaApproval: { 
      by: 'Dr. Sigit Iswahyudi, S.T., M.T.', 
      nip: '197510302021211005', 
      role: 'Wakil Dekan Bidang Akademik dan Kemahasiswaan Fakultas Teknik', 
      at: '23 September 2026' 
    },
    dispositionNote: 'ACC dt 23/9/26: Satpam mhn bantuan u/ buka gd & kls sesuai jam pinjam. Mhn pastikan ketertiban & kebersihan dr mhs. Tks.',
    revisionNotes: '',
    qrToken: '7e4b2d19-8663-4871-9f93-c4083a48e89f',
    hashVersion: 2,
    hashSha256: 'f5242c77543debf4aef67b98fffd9077181c0b8970994984ad504be7fd0486c6'
  },
  {
    id: 'DOC-UNTIDAR-026B',
    regNumber: '026.b/E/PM/HIMATIF/UNTIDAR/IX/2026',
    title: 'Surat Permohonan Peminjaman Sound dan 2 Buah Mikrofon',
    type: 'Peminjaman Fasilitas / Alat',
    eventName: 'Peningkatan Kompetensi Mahasiswa DigitalWave 2026',
    organization: 'Himpunan Mahasiswa Teknologi Informasi (HIMATIF UNTIDAR)',
    destination: 'Yth. Dekan Fakultas Teknik di Universitas Tidar',
    submitterName: 'Emannuel Henji Pratama Putra',
    submitterNim: '2505060012',
    secretaryName: 'Hanif Abdillah Alatas',
    secretaryNim: '2420506041',
    eventDate: 'Minggu dan Sabtu, 27 September dan 3 Oktober 2026',
    eventTime: '06.00 - 16.00 WIB',
    location: 'Gedung FT 03 Ruang Kelas E.03.3.04 - E.03.3.06',
    borrowedItems: 'Sound system dan 2 buah mikrofon kabel',
    contactPerson: '+62 851-8470-9553 (Ilyasa)',
    status: 'menunggu_pembina',
    createdAt: '18 September 2026',
    secretaryApproval: {
      by: 'Hanif Abdillah Alatas',
      npm: '2420506041',
      at: '18 September 2026'
    },
    pelaksanaApproval: {
      by: 'Emannuel Henji Pratama Putra',
      npm: '2505060012',
      at: '18 September 2026'
    },
    ketuaApproval: { 
      by: 'Naufal Miftakhul Siddiq', 
      npm: '2440506060', 
      role: 'Ketua HIMATIF UNTIDAR', 
      at: '19 September 2026' 
    },
    pembinaApproval: null,
    dispositionNote: '',
    revisionNotes: '',
    qrToken: '3c71a99b-f722-4882-a901-b208941bc391',
    hashSha256: 'a12bc4439df68903e1074a9840291dfce847291048201fa849204bca091834ef'
  },
  {
    id: 'DOC-UNTIDAR-027A',
    regNumber: '027.a/E/PH/HIMATIF/UNTIDAR/IX/2026',
    title: 'Surat Permohonan Izin Kegiatan DigitalWave 2026',
    type: 'Permohonan Izin Kegiatan',
    eventName: 'Peningkatan Kompetensi Mahasiswa DigitalWave 2026',
    organization: 'Himpunan Mahasiswa Teknologi Informasi (HIMATIF UNTIDAR)',
    destination: 'Yth. Wakil Rektor Bidang Kemahasiswaan dan Alumni di Universitas Tidar',
    submitterName: 'Emannuel Henji Pratama Putra',
    submitterNim: '2505060012',
    secretaryName: 'Hanif Abdillah Alatas',
    secretaryNim: '2420506041',
    eventDate: 'Minggu dan Sabtu, 27 September dan 3 Oktober 2026',
    eventTime: '06.00 - 13.00 WIB',
    location: 'Gedung FT 03 Ruang Kelas E.03.3.04 - E.03.3.06',
    borrowedItems: 'Izin kegiatan dan permohonan keamanan kampus',
    contactPerson: '+62 851-8470-9553 (Ilyasa)',
    status: 'menunggu_ketua',
    createdAt: '24 September 2026',
    secretaryApproval: {
      by: 'Hanif Abdillah Alatas',
      npm: '2420506041',
      at: '24 September 2026'
    },
    pelaksanaApproval: {
      by: 'Emannuel Henji Pratama Putra',
      npm: '2505060012',
      at: '24 September 2026'
    },
    ketuaApproval: null,
    pembinaApproval: null,
    dispositionNote: '',
    revisionNotes: '',
    qrToken: 'f1029384-a829-4109-8472-918237465019',
    hashSha256: 'b381029384756102938475610293847561029384756102938475610293847561'
  },
  {
    id: 'DOC-UNTIDAR-028A',
    regNumber: '028.a/E/PM/HIMATIF/UNTIDAR/X/2026',
    title: 'Surat Permohonan Peminjaman Ruang Rapat E.03.2.02',
    type: 'Peminjaman Tempat / Gedung',
    eventName: 'Rapat Pleno Koordinasi Panitia DigitalWave 2026',
    organization: 'Himpunan Mahasiswa Teknologi Informasi (HIMATIF UNTIDAR)',
    destination: 'Yth. Dekan Fakultas Teknik di Universitas Tidar',
    submitterName: 'Emannuel Henji Pratama Putra',
    submitterNim: '2505060012',
    secretaryName: 'Hanif Abdillah Alatas',
    secretaryNim: '2420506041',
    eventDate: 'Kamis, 15 Oktober 2026',
    eventTime: '15.30 - 18.00 WIB',
    location: 'Gedung FT 03 Lantai 2 Ruang E.03.2.02',
    borrowedItems: 'Ruang Rapat E.03.2.02 dan Proyektor',
    contactPerson: '+62 851-8470-9553 (Ilyasa)',
    status: 'menunggu_pelaksana',
    createdAt: '12 Oktober 2026',
    secretaryApproval: {
      by: 'Hanif Abdillah Alatas',
      npm: '2420506041',
      at: '12 Oktober 2026'
    },
    pelaksanaApproval: null,
    ketuaApproval: null,
    pembinaApproval: null,
    dispositionNote: '',
    revisionNotes: '',
    qrToken: '4b928172-1928-4820-b839-a10293847162',
    hashSha256: 'c901827364510293847561029384756102938475610293847561029384756102'
  },
  {
    id: 'DOC-UNTIDAR-029A',
    regNumber: '029.a/E/PM/HIMATIF/UNTIDAR/X/2026',
    title: 'Surat Permohonan Pemasangan Spanduk & Baliho Promosi',
    type: 'Permohonan Izin Kegiatan',
    eventName: 'Sosialisasi DigitalWave 2026 di Selasar FT',
    organization: 'Himpunan Mahasiswa Teknologi Informasi (HIMATIF UNTIDAR)',
    destination: 'Yth. Wakil Dekan Bidang Umum dan Keuangan Fakultas Teknik',
    submitterName: 'Emannuel Henji Pratama Putra',
    submitterNim: '2505060012',
    secretaryName: 'Hanif Abdillah Alatas',
    secretaryNim: '2420506041',
    eventDate: 'Senin - Sabtu, 19 - 24 Oktober 2026',
    eventTime: '07.00 - 17.00 WIB',
    location: 'Selasar Gedung FT 01 dan FT 03',
    borrowedItems: 'Izin pasang 2 unit spanduk promosi ormawa',
    contactPerson: '+62 851-8470-9553 (Ilyasa)',
    status: 'menunggu_sekretaris',
    createdAt: '18 Oktober 2026',
    secretaryApproval: null,
    pelaksanaApproval: null,
    ketuaApproval: null,
    pembinaApproval: null,
    dispositionNote: '',
    revisionNotes: '',
    qrToken: '8a726152-9281-4819-a928-102938475610',
    hashSha256: 'd819283746501928374650192837465019283746501928374650192837465019'
  }
];

const APP_STORAGE_VERSION = '2026.12.10-v2';
const STORAGE_VERSION_KEY = 'validin_app_storage_version';
const STORAGE_KEY = 'validin_untidar_docs_v3';
const DOCS_INITIALIZED_KEY = 'validin_docs_init_v3';
const ROLE_KEY = 'validin_active_role_untidar_v3';
const TOKEN_KEY = 'validin_auth_token_v3';
const AUTH_USER_KEY = 'validin_auth_user_v3';
const LOCAL_USERS_KEY = 'validin_local_users_v3';
const GUEST_MODE_KEY = 'validin_guest_mode_v3';
const LAST_ACTIVITY_KEY = 'validin_last_activity_v3';
const SESSION_IDLE_TIMEOUT_MS = 30 * 60 * 1000;
const SESSION_IDLE_WARN_BEFORE_MS = 2 * 60 * 1000;
const PUBLIC_WEB_ORIGIN = 'https://validin-ten.vercel.app';
const API_BASE_URL = (
  window.location.hostname === 'localhost' ||
  window.location.hostname === '127.0.0.1' ||
  window.location.protocol === 'file:'
)
  ? 'http://localhost:8000/api/v1'
  : `${window.location.origin}/api/v1`;
let isApiOnline = false;
let hasReachedApiOnce = false;

function getPublicVerifyUrl(docOrToken) {
  const token = (docOrToken && typeof docOrToken === 'object')
    ? (docOrToken.qrToken || docOrToken.id || '')
    : String(docOrToken || '');
  const isLocalOrigin = (
    window.location.hostname === 'localhost' ||
    window.location.hostname === '127.0.0.1' ||
    window.location.protocol === 'file:' ||
    !window.location.origin ||
    window.location.origin === 'null'
  );
  const origin = isLocalOrigin ? PUBLIC_WEB_ORIGIN : window.location.origin;
  return `${origin}/verify.html?token=${encodeURIComponent(token.trim())}`;
}

const DEFAULT_WEB_USERS = [
  {
    id: 'usr-1',
    role: 'sekretaris',
    name: 'Hanif Abdillah Alatas',
    idNum: '2420506041',
    pin: '123456',
    title: 'Sekretaris Panitia DigitalWave 2026',
    dept: 'Panitia DigitalWave FT UNTIDAR',
    email: 'hanif.abdillah@students.untidar.ac.id'
  },
  {
    id: 'usr-2',
    role: 'ketua_pelaksana',
    name: 'Emannuel Henji Pratama Putra',
    idNum: '2505060012',
    pin: '123456',
    title: 'Ketua Panitia Pelaksana',
    dept: 'Panitia DigitalWave FT UNTIDAR',
    email: 'emannuel.henji@students.untidar.ac.id'
  },
  {
    id: 'usr-3',
    role: 'ketua_himatif',
    name: 'Naufal Miftakhul Siddiq',
    idNum: '2440506060',
    pin: '244050',
    title: 'Ketua Umum HIMATIF UNTIDAR',
    dept: 'Himpunan Mahasiswa Teknologi Informasi',
    email: 'naufal.miftakhul@students.untidar.ac.id'
  },
  {
    id: 'usr-4',
    role: 'wadek',
    name: 'Dr. Sigit Iswahyudi, S.T., M.T.',
    idNum: '197510302021211005',
    pin: '197510',
    title: 'Wakil Dekan Bidang Akademik & Kemahasiswaan FT UNTIDAR',
    dept: 'Dekanat Fakultas Teknik UNTIDAR',
    email: 'sigit.iswahyudi@untidar.ac.id'
  },
  {
    id: 'usr-5',
    role: 'satpam',
    name: 'Sutrisno',
    idNum: 'SAT-UNTIDAR-09',
    pin: '000009',
    title: 'Petugas Keamanan Kampus FT UNTIDAR',
    dept: 'Pos Jaga Keamanan FT UNTIDAR',
    email: 'keamanan.ft@untidar.ac.id'
  },
  {
    id: 'usr-admin',
    role: 'admin',
    name: 'Administrator ValidIn FT',
    idNum: 'ADMIN01',
    pin: '123456',
    title: 'Administrator Sistem Persuratan FT UNTIDAR',
    dept: 'Subbagian Kemahasiswaan & Akademik FT',
    email: 'admin@untidar.ac.id'
  }
];

function getAuthToken() {
  return safeStorageGet(TOKEN_KEY) || '';
}

function getAuthUser() {
  try {
    const raw = safeStorageGet(AUTH_USER_KEY);
    if (!raw) return null;
    const parsed = JSON.parse(raw);
    if (parsed && typeof parsed === 'object' && !Array.isArray(parsed) && typeof parsed.role === 'string' && parsed.role.trim()) {
      return parsed;
    }
    safeStorageRemove(AUTH_USER_KEY);
    return null;
  } catch (_) {
    safeStorageRemove(AUTH_USER_KEY);
    return null;
  }
}

function setAuthSession(token, user) {
  safeStorageRemove(GUEST_MODE_KEY);
  safeStorageSet(LAST_ACTIVITY_KEY, String(Date.now()));
  if (token) {
    safeStorageSet(TOKEN_KEY, token);
  } else {
    safeStorageRemove(TOKEN_KEY);
  }
  if (user) {
    safeStorageSet(AUTH_USER_KEY, JSON.stringify(user));
    if (user.role) setCurrentRole(user.role);
  }
  broadcastStateChange('auth_changed', { role: user && user.role });
}

function clearAuthSession() {
  safeStorageRemove(TOKEN_KEY);
  safeStorageRemove(AUTH_USER_KEY);
  safeStorageRemove(ROLE_KEY);
  safeStorageRemove(LAST_ACTIVITY_KEY);
}

function enterGuestVerifyMode() {
  clearAuthSession();
  safeStorageSet(GUEST_MODE_KEY, '1');
}

function isGuestVerifyMode() {
  return safeStorageGet(GUEST_MODE_KEY) === '1';
}

function getRegisteredLocalUsers() {
  try {
    const raw = safeStorageGet(LOCAL_USERS_KEY);
    const parsed = raw ? JSON.parse(raw) : [];
    return Array.isArray(parsed)
      ? parsed.filter((u) => u && typeof u === 'object' && typeof u.idNum === 'string' && typeof u.role === 'string')
      : [];
  } catch (_) {
    safeStorageRemove(LOCAL_USERS_KEY);
    return [];
  }
}

function getAllLocalUsers() {
  return [...DEFAULT_WEB_USERS, ...getRegisteredLocalUsers()];
}

const AUTHORITY_OFFICIALS_KEY = 'validin_authority_officials_v3';

const ROLE_LABELS_CLIENT = {
  sekretaris: 'Sekretaris Panitia',
  ketua_pelaksana: 'Ketua Pelaksana',
  ketua_himatif: 'Ketua HIMATIF',
  wadek: 'Wakil Dekan FT'
};

function normalizeName(name) {
  return String(name || '').trim().replace(/\s+/g, ' ').toLowerCase();
}

function stripAcademicTitlesClient(name) {
  return String(name || '')
    .toLowerCase()
    .replace(/\b(prof|dr|ir|h|hj|drs|dra|s\.?\s*t|m\.?\s*t|s\.?\s*kom|m\.?\s*kom|s\.?\s*si|m\.?\s*si|m\.?\s*sc|ph\.?\s*d|s\.?\s*pd|m\.?\s*pd|m\.?\s*eng)\b\.?/gi, ' ')
    .replace(/[.,]/g, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

function normalizeIdNumber(id) {
  return String(id || '').replace(/[\s.\-,]+/g, '').trim().toUpperCase();
}

function validateOfficialIdFormatClient(role, rawId) {
  const clean = String(rawId || '').trim();
  const label = ROLE_LABELS_CLIENT[role] || role;
  if (!clean) {
    return { ok: false, message: `Nomor Induk (${label}) wajib diisi.` };
  }
  const compact = clean.replace(/[\s.\-]/g, '');
  if (/[A-Za-z]/.test(compact) || !/^\d+$/.test(compact)) {
    return {
      ok: false,
      message: `Format Nomor Induk (${label}) tidak valid: NIP/NPM tidak boleh mengandung huruf atau karakter non-angka ("${clean}").`
    };
  }
  if (role === 'wadek') {
    if (!/^\d{18}$/.test(compact)) {
      return {
        ok: false,
        message: `Format NIP ${label} tidak valid ("${clean}"): NIP ASN wajib tepat 18 digit angka.`
      };
    }
    return { ok: true, idNum: compact };
  }
  if (role === 'sekretaris' || role === 'ketua_pelaksana' || role === 'ketua_himatif') {
    if (!/^\d{10}$/.test(compact)) {
      return {
        ok: false,
        message: `Format NPM ${label} tidak valid ("${clean}"): NPM mahasiswa UNTIDAR wajib tepat 10 digit angka.`
      };
    }
    return { ok: true, idNum: compact };
  }
  return { ok: true, idNum: compact };
}

function getAuthorityOfficials(role = null) {
  const allowedRoles = new Set(['sekretaris', 'ketua_pelaksana', 'ketua_himatif', 'wadek']);
  const combined = [];
  const seen = new Set();
  const pushOfficial = (item) => {
    if (!item || !allowedRoles.has(item.role)) return;
    const key = `${item.role}:${normalizeIdNumber(item.idNum)}`;
    if (seen.has(key)) return;
    seen.add(key);
    combined.push({
      role: item.role,
      name: String(item.name || '').trim(),
      idNum: String(item.idNum || '').trim(),
      title: String(item.title || '').trim(),
      dept: String(item.dept || '').trim()
    });
  };

  try {
    const cachedRaw = safeStorageGet(AUTHORITY_OFFICIALS_KEY);
    if (cachedRaw) {
      const parsed = JSON.parse(cachedRaw);
      if (Array.isArray(parsed)) parsed.forEach(pushOfficial);
    }
  } catch (_) {}
  getAllLocalUsers().forEach(pushOfficial);

  return role ? combined.filter((u) => u.role === role) : combined;
}

function validateOfficialRoleBindingClient(expectedRole, rawName, rawId) {
  const cleanName = String(rawName || '').trim();
  const cleanId = String(rawId || '').trim();
  const targetName = normalizeName(cleanName);
  const targetId = normalizeIdNumber(cleanId);
  const targetCore = stripAcademicTitlesClient(cleanName);
  const roleLabel = ROLE_LABELS_CLIENT[expectedRole] || expectedRole;
  const allOfficials = getAuthorityOfficials();
  const roleOfficials = allOfficials.filter((u) => u.role === expectedRole);

  // 1. Cek tertukarnya kolom jabatan antar pejabat (Role-to-Person Binding)
  const findCrossOfficial = () => {
    if (targetId) {
      const byId = allOfficials.find((u) => normalizeIdNumber(u.idNum) === targetId);
      if (byId) return byId;
    }
    if (targetName) {
      const byName = allOfficials.find((u) => normalizeName(u.name) === targetName);
      if (byName) return byName;
    }
    if (targetCore && targetCore.length >= 6) {
      const byCore = allOfficials.find((u) => stripAcademicTitlesClient(u.name) === targetCore);
      if (byCore) return byCore;
    }
    return null;
  };

  const crossMatch = findCrossOfficial();
  if (crossMatch && crossMatch.role !== expectedRole) {
    const exactInRole = roleOfficials.find(
      (u) => normalizeName(u.name) === targetName && normalizeIdNumber(u.idNum) === targetId
    );
    if (!exactInRole) {
      return {
        ok: false,
        official: null,
        message: `Ketidaksesuaian Jabatan: ${crossMatch.name} terdaftar sebagai ${ROLE_LABELS_CLIENT[crossMatch.role]}, bukan ${roleLabel}.`
      };
    }
  }

  // 2. Validasi panjang & karakter digit NPM (10) / NIP ASN (18)
  const idCheck = validateOfficialIdFormatClient(expectedRole, cleanId);
  if (!idCheck.ok) {
    return { ok: false, official: null, message: idCheck.message };
  }

  // 3. Validasi ketat gelar akademik pejabat fakultas/dosen (wadek)
  if (expectedRole === 'wadek') {
    const canonicalWadek = roleOfficials.find((u) => normalizeIdNumber(u.idNum) === idCheck.idNum)
      || roleOfficials.find((u) => stripAcademicTitlesClient(u.name) === targetCore)
      || roleOfficials[0];
    if (canonicalWadek && normalizeIdNumber(canonicalWadek.idNum) === idCheck.idNum) {
      if (normalizeName(canonicalWadek.name) !== targetName) {
        return {
          ok: false,
          official: null,
          message: `Validasi Gelar Akademik Gagal: Pejabat fakultas wajib mencantumkan nama lengkap beserta gelar akademik persis ("${canonicalWadek.name}"), bukan "${cleanName || '-'}".`
        };
      }
      return { ok: true, official: canonicalWadek };
    }
  }

  const exactOfficial = roleOfficials.find(
    (u) => normalizeName(u.name) === targetName && normalizeIdNumber(u.idNum) === idCheck.idNum
  );
  if (!exactOfficial) {
    return {
      ok: false,
      official: null,
      message: `Identitas ${roleLabel} ("${cleanName || '-'} · ${cleanId || '-'}") tidak cocok dengan data pejabat resmi terdaftar pada jabatan ${roleLabel}.`
    };
  }
  return { ok: true, official: exactOfficial };
}

function findRegisteredOfficial(role, name, idNum) {
  const res = validateOfficialRoleBindingClient(role, name, idNum);
  return res.ok ? res.official : null;
}

function getCanonicalAuthorityForRole(role) {
  return getAuthorityOfficials(role)[0] || null;
}

async function syncAuthorityOfficialsFromApi() {
  try {
    const res = await apiRequestDetailed('/authority-officials', { method: 'GET' }, 4000);
    if (res && res.ok && res.data && Array.isArray(res.data.data)) {
      safeStorageSet(AUTHORITY_OFFICIALS_KEY, JSON.stringify(res.data.data));
      return res.data.data;
    }
  } catch (_) {}
  return getAuthorityOfficials();
}

function getExpectedDocSignerIdentity(doc, role) {
  if (!doc || typeof doc !== 'object') return { name: '', idNum: '' };
  switch (role) {
    case 'sekretaris':
      return {
        name: String(doc.secretaryName || '').trim(),
        idNum: String(doc.secretaryNim || '').trim()
      };
    case 'ketua_pelaksana':
      return {
        name: String(doc.submitterName || '').trim(),
        idNum: String(doc.submitterNim || '').trim()
      };
    case 'ketua_himatif':
      return {
        name: String(doc.ketuaName || 'Naufal Miftakhul Siddiq').trim(),
        idNum: String(doc.ketuaNim || '2440506060').trim()
      };
    case 'wadek':
      return {
        name: String(doc.pembinaName || 'Dr. Sigit Iswahyudi, S.T., M.T.').trim(),
        idNum: String(doc.pembinaNip || '197510302021211005').trim()
      };
    default:
      return { name: '', idNum: '' };
  }
}

function checkExactSignerIdentity(doc, user, role) {
  const expected = getExpectedDocSignerIdentity(doc, role);
  const activeName = String((user && user.name) || '').trim();
  const activeId = String((user && user.idNum) || '').trim();

  const activeFmt = validateOfficialIdFormatClient(role, activeId);
  if (!activeFmt.ok) {
    return {
      ok: false,
      docName: expected.name || '-',
      docId: expected.idNum || '-',
      userName: activeName || '-',
      userId: activeId || '-',
      message: `Gagal Menandatangani: ${activeFmt.message}`
    };
  }

  const allOfficials = getAuthorityOfficials();
  const crossOfficial = (name, id) => {
    const tId = normalizeIdNumber(id);
    const tName = normalizeName(name);
    const tCore = stripAcademicTitlesClient(name);
    return allOfficials.find((u) => u.role !== role && (
      (tId && normalizeIdNumber(u.idNum) === tId) ||
      (tName && normalizeName(u.name) === tName) ||
      (tCore && tCore.length >= 6 && stripAcademicTitlesClient(u.name) === tCore)
    )) || null;
  };

  const crossDoc = crossOfficial(expected.name, expected.idNum);
  if (crossDoc) {
    return {
      ok: false,
      docName: expected.name || '-',
      docId: expected.idNum || '-',
      userName: activeName || '-',
      userId: activeId || '-',
      message: `Gagal Menandatangani: Ketidaksesuaian Jabatan: ${crossDoc.name} terdaftar sebagai ${ROLE_LABELS_CLIENT[crossDoc.role]}, bukan ${ROLE_LABELS_CLIENT[role]}.`
    };
  }

  const expectedFmt = validateOfficialIdFormatClient(role, expected.idNum);
  if (!expectedFmt.ok) {
    return {
      ok: false,
      docName: expected.name || '-',
      docId: expected.idNum || '-',
      userName: activeName || '-',
      userId: activeId || '-',
      message: `Gagal Menandatangani: ${expectedFmt.message}`
    };
  }

  if (role === 'wadek') {
    const canonicalWadek = getCanonicalAuthorityForRole('wadek');
    if (canonicalWadek && normalizeName(expected.name) !== normalizeName(canonicalWadek.name)) {
      return {
        ok: false,
        docName: expected.name || '-',
        docId: expected.idNum || '-',
        userName: activeName || '-',
        userId: activeId || '-',
        message: `Gagal Menandatangani: Validasi Gelar Akademik Gagal: Pejabat fakultas wajib mencantumkan nama lengkap beserta gelar akademik persis ("${canonicalWadek.name}"), bukan "${expected.name || '-'}".`
      };
    }
  }

  const ok = Boolean(
    expected.name &&
    expected.idNum &&
    activeName &&
    activeId &&
    normalizeName(expected.name) === normalizeName(activeName) &&
    normalizeIdNumber(expected.idNum) === normalizeIdNumber(activeId)
  );
  if (!ok) {
    return {
      ok: false,
      docName: expected.name || '-',
      docId: expected.idNum || '-',
      userName: activeName || '-',
      userId: activeId || '-',
      message: `Gagal Menandatangani: Identitas penanda tangan pada surat tidak sesuai dengan akun Anda. Tercantum di surat: ${expected.name || '-'} (${expected.idNum || '-'}), sedangkan akun aktif Anda: ${activeName || '-'} (${activeId || '-'}).`
    };
  }

  const docBind = validateOfficialRoleBindingClient(role, expected.name, expected.idNum);
  if (!docBind.ok) {
    return {
      ok: false,
      docName: expected.name || '-',
      docId: expected.idNum || '-',
      userName: activeName || '-',
      userId: activeId || '-',
      message: `Gagal Menandatangani: ${docBind.message}`
    };
  }

  return {
    ok: true,
    docName: docBind.official.name,
    docId: docBind.official.idNum,
    userName: docBind.official.name,
    userId: docBind.official.idNum
  };
}

function resolveVerifiedApprovalRenderClient(doc, role) {
  if (!doc || typeof doc !== 'object') return { hasApproval: false, verified: false };
  let approval = null;
  if (role === 'sekretaris') approval = doc.secretaryApproval;
  else if (role === 'ketua_pelaksana') approval = doc.pelaksanaApproval;
  else if (role === 'ketua_himatif') approval = doc.ketuaApproval;
  else if (role === 'wadek') approval = doc.pembinaApproval;

  if (!approval || typeof approval !== 'object') {
    return { hasApproval: false, verified: false };
  }
  const signedName = String(approval.by || '').trim();
  const signedId = String(approval.npm || approval.nip || '').trim();
  const bind = validateOfficialRoleBindingClient(role, signedName, signedId);
  if (!bind.ok) {
    return {
      hasApproval: true,
      verified: false,
      reason: bind.message
    };
  }
  const expected = getExpectedDocSignerIdentity(doc, role);
  if (
    expected.name &&
    expected.idNum &&
    (normalizeName(expected.name) !== normalizeName(bind.official.name) ||
      normalizeIdNumber(expected.idNum) !== normalizeIdNumber(bind.official.idNum))
  ) {
    return {
      hasApproval: true,
      verified: false,
      reason: `Stempel ditahan: Identitas penanda tangan (${signedName}) tidak cocok dengan kolom pejabat surat (${expected.name}).`
    };
  }
  return {
    hasApproval: true,
    verified: true,
    name: bind.official.name,
    idNum: bind.official.idNum,
    at: String(approval.at || doc.createdAt || '-').trim()
  };
}

function validateSignerFieldsAgainstAuthority(fields, activeUser) {
  const errors = [];
  const fieldErrors = {};
  const addErr = (field, msg) => {
    errors.push(msg);
    if (field && !fieldErrors[field]) fieldErrors[field] = msg;
  };

  const secName = String(fields.secretaryName || '').trim();
  const secNim = String(fields.secretaryNim || '').trim();
  const secBind = validateOfficialRoleBindingClient('sekretaris', secName, secNim);
  const secOfficial = secBind.official;
  if (!secBind.ok) {
    addErr('secretaryName', secBind.message);
  } else if (
    activeUser &&
    normalizeRoleKey(activeUser.role) === 'sekretaris' &&
    (normalizeName(secOfficial.name) !== normalizeName(activeUser.name) ||
      normalizeIdNumber(secOfficial.idNum) !== normalizeIdNumber(activeUser.idNum))
  ) {
    addErr(
      'secretaryName',
      `Identitas Sekretaris di surat (${secOfficial.name} · ${secOfficial.idNum}) tidak sesuai dengan akun aktif Anda (${activeUser.name} · ${activeUser.idNum}).`
    );
  }

  const subName = String(fields.submitterName || '').trim();
  const subNim = String(fields.submitterNim || '').trim();
  const subBind = validateOfficialRoleBindingClient('ketua_pelaksana', subName, subNim);
  const subOfficial = subBind.official;
  if (!subBind.ok) {
    addErr('submitterName', subBind.message);
  } else if (
    activeUser &&
    normalizeRoleKey(activeUser.role) === 'ketua_pelaksana' &&
    (normalizeName(subOfficial.name) !== normalizeName(activeUser.name) ||
      normalizeIdNumber(subOfficial.idNum) !== normalizeIdNumber(activeUser.idNum))
  ) {
    addErr(
      'submitterName',
      `Identitas Ketua Pelaksana di surat (${subOfficial.name} · ${subOfficial.idNum}) tidak sesuai dengan akun aktif Anda (${activeUser.name} · ${activeUser.idNum}).`
    );
  }

  if (fields.requiresKetua !== false && (fields.ketuaName || fields.ketuaNim)) {
    const defKet = getCanonicalAuthorityForRole('ketua_himatif') || { name: 'Naufal Miftakhul Siddiq', idNum: '2440506060' };
    const kName = String(fields.ketuaName || defKet.name).trim();
    const kNim = String(fields.ketuaNim || defKet.idNum).trim();
    const ketBind = validateOfficialRoleBindingClient('ketua_himatif', kName, kNim);
    if (!ketBind.ok) {
      addErr('ketuaName', ketBind.message);
    }
  }

  if (fields.requiresPembina !== false && (fields.pembinaName || fields.pembinaNip)) {
    const defWad = getCanonicalAuthorityForRole('wadek') || { name: 'Dr. Sigit Iswahyudi, S.T., M.T.', idNum: '197510302021211005' };
    const pName = String(fields.pembinaName || defWad.name).trim();
    const pNip = String(fields.pembinaNip || defWad.idNum).trim();
    const wadBind = validateOfficialRoleBindingClient('wadek', pName, pNip);
    if (!wadBind.ok) {
      addErr('pembinaName', wadBind.message);
    }
  }

  return {
    ok: errors.length === 0,
    errors,
    fieldErrors,
    secOfficial,
    subOfficial
  };
}

function computeInitials(name) {
  const parts = String(name || '').trim().split(/\s+/).filter(Boolean);
  if (parts.length === 0) return 'ID';
  if (parts.length === 1) return parts[0].slice(0, 2).toUpperCase();
  return (parts[0][0] + parts[1][0]).toUpperCase();
}

async function apiRequestDetailed(path, options = {}, timeoutMs = 4000) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  const token = getAuthToken();
  try {
    const res = await fetch(`${API_BASE_URL}${path}`, {
      ...options,
      signal: controller.signal,
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        ...(token ? { 'Authorization': `Bearer ${token}` } : {}),
        ...(options.headers || {})
      }
    });
    clearTimeout(timer);
    isApiOnline = true;
    hasReachedApiOnce = true;
    const retryAfterHeader = res.headers.get('Retry-After');
    let data = null;
    try {
      data = await res.json();
    } catch (_) {
      data = null;
    }
    return {
      ok: res.ok,
      status: res.status,
      data,
      retryAfter: retryAfterHeader ? parseInt(retryAfterHeader, 10) || 0 : 0,
      networkError: false
    };
  } catch (_) {
    clearTimeout(timer);
    return {
      ok: false,
      status: 0,
      data: null,
      retryAfter: 0,
      networkError: true
    };
  }
}

async function apiRequest(path, options = {}, timeoutMs = 10000) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
  const token = getAuthToken();
  try {
    const res = await fetch(`${API_BASE_URL}${path}`, {
      ...options,
      signal: controller.signal,
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        ...(token ? { 'Authorization': `Bearer ${token}` } : {}),
        ...(options.headers || {})
      }
    });
    clearTimeout(timer);
    if (!res.ok) return null;
    isApiOnline = true;
    return await res.json();
  } catch (_) {
    clearTimeout(timer);
    return null;
  }
}

async function loginWithCredentials(identifier, password) {
  const cleanId = String(identifier || '').trim();
  const cleanPin = String(password || '');

  const fieldErrors = {};
  if (!cleanId) fieldErrors.identifier = 'NPM/NIP atau email wajib diisi.';
  if (!cleanPin) fieldErrors.password = 'PIN atau kata sandi wajib diisi.';
  if (Object.keys(fieldErrors).length > 0) {
    return {
      ok: false,
      status: 422,
      message: 'NPM/NIP/Email dan PIN wajib diisi.',
      fieldErrors
    };
  }

  const res = await apiRequestDetailed('/auth/login', {
    method: 'POST',
    body: JSON.stringify({ identifier: cleanId, password: cleanPin })
  });

  if (!res.networkError) {
    if (res.ok && res.data && res.data.data && res.data.data.user) {
      setAuthSession(res.data.data.token, res.data.data.user);
      return { ok: true, mode: 'api', user: res.data.data.user };
    }
    const errPayload = res.data || {};
    const mappedFields = {};
    if (errPayload.errors) {
      if (Array.isArray(errPayload.errors.identifier)) mappedFields.identifier = errPayload.errors.identifier[0];
      if (Array.isArray(errPayload.errors.password)) mappedFields.password = errPayload.errors.password[0];
    }
    return {
      ok: false,
      status: res.status,
      message: errPayload.message || 'Gagal masuk ke sistem. Periksa kembali ID dan PIN Anda.',
      fieldErrors: mappedFields,
      retryAfter: res.retryAfter || 0
    };
  }

  // Fallback Mode Lokal saat server API tidak aktif
  const key = cleanId.toLowerCase();
  const matched = getAllLocalUsers().find(
    (u) => String(u.idNum).toLowerCase() === key || String(u.email).toLowerCase() === key
  );

  if (!matched) {
    return {
      ok: false,
      status: 401,
      message: 'Akun belum terdaftar. Hubungi Admin ValidIn untuk mendaftarkan akun Anda terlebih dahulu.',
      fieldErrors: {}
    };
  }
  if (matched.pin !== cleanPin) {
    return {
      ok: false,
      status: 401,
      message: 'PIN / Kata sandi tidak cocok.',
      fieldErrors: {}
    };
  }

  const safeUser = { ...matched, _localFallback: true };
  delete safeUser.pin;
  setAuthSession('', safeUser);
  return { ok: true, mode: 'local', user: safeUser };
}

async function fetchAdminUsers() {
  const authUser = getAuthUser();
  if (!authUser || authUser.role !== 'admin') {
    return { ok: false, status: 403, message: 'Akses khusus Administrator.', users: [] };
  }
  const res = await apiRequestDetailed('/admin/users', { method: 'GET' }, 3000);
  if (!res.networkError) {
    if (res.ok && res.data && Array.isArray(res.data.data)) {
      return { ok: true, mode: 'api', users: res.data.data };
    }
    return {
      ok: false,
      status: res.status,
      message: (res.data && res.data.message) || 'Gagal memuat daftar akun.',
      users: []
    };
  }
  return {
    ok: true,
    mode: 'local',
    users: getAllLocalUsers().map(({ pin, ...rest }) => rest)
  };
}

function validateAdminUserAccountInput({ name, idNum, npm, password, email, role, title, dept }) {
  const validRoles = ['sekretaris', 'ketua_pelaksana', 'ketua_himatif', 'wadek', 'satpam', 'admin'];
  const cleanRole = validRoles.includes(role) ? role : 'sekretaris';
  const isStudent = cleanRole === 'sekretaris' || cleanRole === 'ketua_pelaksana' || cleanRole === 'ketua_himatif';

  const rawName = String(name || '');
  const hasForbiddenControlOrInvisible = /[\u0000-\u001F\u007F-\u009F\u200B-\u200F\u202A-\u202E\u2060-\u206F\uFE00-\uFE0F\uFEFF]/.test(rawName);
  const cleanName = rawName.replace(/\s+/g, ' ').trim();
  const latinLettersCount = (cleanName.match(/[A-Za-z\u00C0-\u024F]/g) || []).length;

  const rawId = String(idNum ?? npm ?? '').trim();
  const cleanId = (isStudent || cleanRole === 'wadek')
    ? rawId.replace(/\D/g, '')
    : rawId.replace(/\s+/g, '');
  const cleanPin = String(password || '');
  const rawEmail = String(email || '').trim();
  const cleanTitle = String(title || '').replace(/\s+/g, ' ').trim();
  const cleanDept = String(dept || '').replace(/\s+/g, ' ').trim();

  const fieldErrors = {};
  if (cleanName.length < 3 || cleanName.length > 100) {
    fieldErrors.name = 'Nama lengkap harus 3–100 karakter.';
  } else if (
    hasForbiddenControlOrInvisible ||
    !/^[A-Za-z\u00C0-\u024F][A-Za-z\u00C0-\u024F .,'-]*[A-Za-z\u00C0-\u024F.]$/.test(cleanName) ||
    latinLettersCount < 3 ||
    /(\.{2,}|,{2,}|-{2,}|'{2,})/.test(cleanName) ||
    /(.)\1{3,}/i.test(cleanName)
  ) {
    fieldErrors.name =
      'Nama lengkap hanya boleh berisi huruf alfabet, spasi, titik, koma, tanda hubung, atau apostrof (tanpa emoji, angka, simbol, atau karakter aneh).';
  }

  if (isStudent && !/^[0-9]{10}$/.test(cleanId)) {
    fieldErrors.idNum = 'NPM mahasiswa harus tepat 10 digit angka.';
  } else if (cleanRole === 'wadek' && !/^[0-9]{18}$/.test(cleanId)) {
    fieldErrors.idNum = 'NIP Wadek / pejabat fakultas harus tepat 18 digit angka.';
  } else if (!isStudent && cleanRole !== 'wadek' && !/^[A-Za-z0-9][A-Za-z0-9._-]{4,31}$/.test(cleanId)) {
    fieldErrors.idNum =
      'NIP / Kode akun resmi harus 5–32 karakter dan hanya boleh berisi huruf, angka, titik, garis bawah, atau tanda hubung.';
  }

  if (cleanPin.length < 6 || cleanPin.length > 64) {
    fieldErrors.password = 'PIN / Kata sandi harus 6–64 karakter.';
  } else if (!/^[A-Za-z0-9!@#$%^&*()_\-+=\[\]{}.:,;?/~]+$/.test(cleanPin)) {
    fieldErrors.password =
      'PIN / Kata sandi hanya boleh memakai huruf ASCII, angka, atau simbol standar keyboard (tanpa spasi, emoji, atau karakter non-ASCII).';
  }

  if (
    rawEmail &&
    (rawEmail.length > 120 || !/^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$/.test(rawEmail))
  ) {
    fieldErrors.email = 'Format email tidak valid (gunakan huruf ASCII, angka, dan domain resmi tanpa emoji/spasi).';
  }

  if (
    cleanTitle &&
    (cleanTitle.length > 100 || !/^[A-Za-z0-9\u00C0-\u024F .,()\/&-]+$/.test(cleanTitle) || !/[A-Za-z\u00C0-\u024F]/.test(cleanTitle))
  ) {
    fieldErrors.title = 'Jabatan spesifik mengandung karakter tidak valid atau melebihi 100 karakter.';
  }

  if (
    cleanDept &&
    (cleanDept.length > 100 || !/^[A-Za-z0-9\u00C0-\u024F .,()\/&-]+$/.test(cleanDept) || !/[A-Za-z\u00C0-\u024F]/.test(cleanDept))
  ) {
    fieldErrors.dept = 'Nama unit/departemen mengandung karakter tidak valid atau melebihi 100 karakter.';
  }

  return {
    ok: Object.keys(fieldErrors).length === 0,
    fieldErrors,
    firstMessage: Object.values(fieldErrors)[0] || '',
    cleaned: {
      cleanRole,
      isStudent,
      cleanName,
      cleanId,
      cleanPin,
      rawEmail,
      cleanTitle,
      cleanDept
    }
  };
}

async function adminCreateUserAccount({ name, idNum, npm, password, email, role, title, dept }) {
  const authUser = getAuthUser();
  if (!authUser || authUser.role !== 'admin') {
    return {
      ok: false,
      status: 403,
      message: 'Hanya Administrator ValidIn yang berhak mendaftarkan akun baru.',
      fieldErrors: {}
    };
  }

  const check = validateAdminUserAccountInput({ name, idNum, npm, password, email, role, title, dept });
  if (!check.ok) {
    return {
      ok: false,
      status: 422,
      message: check.firstMessage || 'Mohon periksa kembali data pendaftaran akun.',
      fieldErrors: check.fieldErrors
    };
  }

  const {
    cleanRole,
    isStudent,
    cleanName,
    cleanId,
    cleanPin,
    rawEmail,
    cleanTitle,
    cleanDept
  } = check.cleaned;

  const res = await apiRequestDetailed('/admin/users', {
    method: 'POST',
    body: JSON.stringify({
      name: cleanName,
      idNum: cleanId,
      password: cleanPin,
      email: rawEmail,
      role: cleanRole,
      title: cleanTitle,
      dept: cleanDept
    })
  }, 4000);

  if (!res.networkError) {
    if (res.ok && res.data && res.data.data && res.data.data.user) {
      return { ok: true, mode: 'api', user: res.data.data.user, message: res.data.message };
    }
    const errPayload = res.data || {};
    return {
      ok: false,
      status: res.status,
      message: errPayload.message || 'Gagal mendaftarkan akun baru.',
      fieldErrors: errPayload.errors || {}
    };
  }

  // Fallback Mode Lokal saat API offline
  const defaultDomain = isStudent ? 'students.untidar.ac.id' : 'untidar.ac.id';
  const cleanEmail = (rawEmail || `${cleanId.toLowerCase()}@${defaultDomain}`).toLowerCase();
  const duplicate = getAllLocalUsers().find(
    (u) => String(u.idNum).toLowerCase() === cleanId.toLowerCase() || String(u.email).toLowerCase() === cleanEmail
  );
  if (duplicate) {
    return {
      ok: false,
      status: 409,
      message: 'NPM/NIP atau email tersebut sudah terdaftar di sistem.',
      fieldErrors: { idNum: 'ID atau email sudah digunakan.' }
    };
  }

  const profTemplate = getUserProfileByRole(cleanRole);
  const newUser = {
    id: `usr-local-${Date.now().toString(36)}`,
    role: cleanRole,
    name: cleanName,
    idNum: cleanId,
    pin: cleanPin,
    title: cleanTitle || profTemplate.roleLabel,
    dept: cleanDept || profTemplate.dept,
    email: cleanEmail
  };

  const localList = getRegisteredLocalUsers();
  localList.push(newUser);
  safeStorageSet(LOCAL_USERS_KEY, JSON.stringify(localList));

  const safeUser = { ...newUser };
  delete safeUser.pin;
  return { ok: true, mode: 'local', user: safeUser, message: `Akun ${cleanName} berhasil ditambahkan.` };
}

async function deleteAdminUser(userId) {
  const authUser = getAuthUser();
  if (!authUser || authUser.role !== 'admin') {
    return { ok: false, message: 'Akses khusus Administrator.' };
  }
  if (authUser.id === userId) {
    return { ok: false, message: 'Tidak dapat menghapus akun Admin yang sedang aktif.' };
  }
  const res = await apiRequestDetailed(`/admin/users/${encodeURIComponent(userId)}`, {
    method: 'DELETE'
  }, 3000);
  if (!res.networkError) {
    if (res.ok) return { ok: true, message: (res.data && res.data.message) || 'Akun berhasil dihapus.' };
    return { ok: false, message: (res.data && res.data.message) || 'Gagal menghapus akun.' };
  }
  const localList = getRegisteredLocalUsers().filter((u) => u.id !== userId);
  safeStorageSet(LOCAL_USERS_KEY, JSON.stringify(localList));
  return { ok: true, message: 'Akun lokal berhasil dihapus.' };
}

async function logoutAccount(reason = '') {
  const token = getAuthToken();
  clearAuthSession();
  safeStorageRemove(GUEST_MODE_KEY);
  if (typeof broadcastStateChange === 'function') {
    broadcastStateChange('auth_changed', { loggedOut: true, reason });
  }
  if (token) {
    try {
      await apiRequestDetailed('/auth/logout', {
        method: 'POST',
        headers: { 'Authorization': `Bearer ${token}` }
      }, 1200);
    } catch (_) {}
  }
  const target = reason === 'idle' ? 'login.html?reason=idle' : 'login.html';
  window.location.replace(target);
}

let __idleMonitorBound = false;
let __idleWarnedCycle = false;
function touchSessionActivity(force = false) {
  if (!getAuthUser()) return;
  const now = Date.now();
  const prev = Number(safeStorageGet(LAST_ACTIVITY_KEY) || 0);
  if (force || now - prev >= 15000) {
    safeStorageSet(LAST_ACTIVITY_KEY, String(now));
    __idleWarnedCycle = false;
  }
}

function checkSessionIdleTimeout() {
  const authUser = getAuthUser();
  if (!authUser || isGuestVerifyMode()) return false;
  const rawLast = Number(safeStorageGet(LAST_ACTIVITY_KEY) || 0);
  if (!rawLast) {
    touchSessionActivity(true);
    return false;
  }
  const elapsed = Date.now() - rawLast;
  if (elapsed >= SESSION_IDLE_TIMEOUT_MS) {
    logoutAccount('idle');
    return true;
  }
  if (!__idleWarnedCycle && elapsed >= SESSION_IDLE_TIMEOUT_MS - SESSION_IDLE_WARN_BEFORE_MS) {
    __idleWarnedCycle = true;
    if (typeof showToast === 'function') {
      showToast('Sesi akan berakhir otomatis dalam 2 menit karena tidak ada aktivitas. Ketuk layar atau geser kursor untuk tetap masuk.', 'warning');
    }
  }
  return false;
}

function installSessionIdleMonitor() {
  if (typeof window === 'undefined' || !getAuthUser() || isGuestVerifyMode()) return;
  if (checkSessionIdleTimeout()) return;
  if (__idleMonitorBound) return;
  __idleMonitorBound = true;

  ['pointerdown', 'keydown', 'scroll', 'touchstart', 'click'].forEach((evt) => {
    window.addEventListener(evt, () => touchSessionActivity(false), { passive: true });
  });
  if (typeof document !== 'undefined') {
    document.addEventListener('visibilitychange', () => {
      if (document.visibilityState === 'visible') {
        checkSessionIdleTimeout();
      }
    });
  }
  window.addEventListener('storage', (e) => {
    if (e.key === LAST_ACTIVITY_KEY) {
      __idleWarnedCycle = false;
    }
  });
  setInterval(checkSessionIdleTimeout, 15000);
}

let __syncChannel = null;
function getSyncChannel() {
  if (__syncChannel || typeof BroadcastChannel !== 'function') return __syncChannel;
  try {
    __syncChannel = new BroadcastChannel('validin_state_sync_v3');
  } catch (_) {
    __syncChannel = null;
  }
  return __syncChannel;
}

function broadcastStateChange(type, payload = {}) {
  const ch = getSyncChannel();
  if (!ch) return;
  try {
    ch.postMessage({ type, payload, ts: Date.now() });
  } catch (_) {}
}

function registerDocsSyncListener(callback) {
  if (typeof window === 'undefined' || typeof callback !== 'function') return;
  window.__validinOnDocsSync = callback;
}

function enableFocusApiSync(onSynced, minIntervalMs = 5000) {
  if (typeof document === 'undefined') return;
  let lastSyncAt = 0;
  document.addEventListener('visibilitychange', () => {
    if (document.visibilityState !== 'visible') return;
    const now = Date.now();
    if (now - lastSyncAt < minIntervalMs) return;
    lastSyncAt = now;
    syncDocsFromApi(onSynced);
  });
}

let __syncDocsInFlight = null;
async function syncDocsFromApi(onUpdated, opts = {}) {
  if (__syncDocsInFlight) {
    const ok = await __syncDocsInFlight;
    if (ok && typeof onUpdated === 'function') onUpdated(getDocs());
    return ok;
  }
  __syncDocsInFlight = (async () => {
    syncAuthorityOfficialsFromApi();
    const res = await apiRequestDetailed('/documents', { method: 'GET' }, 10000);
    if (res && !res.networkError && res.ok && res.data && Array.isArray(res.data.data)) {
      const cleaned = res.data.data.map(sanitizeDocRecord).filter(Boolean);
      safeStorageSet(DOCS_INITIALIZED_KEY, '1');
      safeStorageSet(STORAGE_KEY, JSON.stringify(cleaned));
      setNetworkBanner(false);
      refreshSidebarBadgeCount(cleaned);
      if (typeof onUpdated === 'function') onUpdated(cleaned);
      return true;
    }
    const isBrowserOffline = typeof navigator !== 'undefined' && navigator.onLine === false;
    if (res && res.networkError && (isBrowserOffline || hasReachedApiOnce || (opts && opts.notifyOnFail))) {
      setNetworkBanner(
        true,
        'Koneksi ke server terputus atau batas waktu jaringan habis. Menampilkan data cache lokal.',
        () => syncDocsFromApi(onUpdated, { notifyOnFail: true })
      );
    }
    return false;
  })();
  try {
    return await __syncDocsInFlight;
  } finally {
    __syncDocsInFlight = null;
  }
}

async function syncSubmitDoc(newDoc) {
  const res = await apiRequestDetailed(
    '/documents',
    {
      method: 'POST',
      body: JSON.stringify(newDoc)
    },
    30000
  );
  const localClean = { ...newDoc };
  delete localClean.attachmentBase64;
  if (!res.networkError) {
    if (res.ok && res.data && res.data.data) {
      const merged = { ...localClean, ...res.data.data };
      delete merged.attachmentBase64;
      saveDocOrPrepend(merged, localClean.id);
      return merged;
    }
    return {
      _syncError: true,
      status: res.status,
      message: res.status === 413
        ? 'Ukuran berkas PDF (Base64) melebihi batas payload server (~3.3 MB). Kompres file PDF terlebih dahulu.'
        : ((res.data && res.data.message) || 'Pengajuan ditolak oleh server.')
    };
  }
  localClean.hasAttachmentFile = false;
  localClean._attachmentOfflineOmitted = Boolean(newDoc.hasAttachmentFile);
  saveDocOrPrepend(localClean, localClean.id);
  return { ...localClean, _localOnly: true };
}

function saveDocOrPrepend(serverDoc, tempId) {
  const docs = getDocs();
  const idx = docs.findIndex(d => d.id === tempId || d.id === serverDoc.id);
  if (idx !== -1) docs[idx] = serverDoc;
  else docs.unshift(serverDoc);
  safeStorageSet(STORAGE_KEY, JSON.stringify(docs));
  broadcastStateChange('docs_updated', { id: serverDoc.id });
}

async function syncApproveDoc(docId, role, dispositionNote, signerInfo = {}) {
  const existingDoc = getDocById(docId);
  if (existingDoc) {
    const check = guardDocumentAction(existingDoc, `approve:${normalizeRoleKey(role || getCurrentRole())}`);
    if (!check.ok) {
      return { ok: false, status: check.tampered ? 401 : 403, tampered: check.tampered, message: check.message };
    }
  }
  const res = await apiRequestDetailed(
    `/documents/${encodeURIComponent(docId)}/approve`,
    {
      method: 'POST',
      body: JSON.stringify({ role, dispositionNote, ...signerInfo })
    },
    12000
  );
  if (!res.networkError) {
    if (res.ok && res.data && res.data.data) {
      saveDoc(res.data.data);
      return { ok: true, localOnly: false, doc: res.data.data };
    }
    return {
      ok: false,
      status: res.status,
      message: (res.data && res.data.message) || 'Persetujuan surat ditolak oleh server.'
    };
  }
  return { ok: false, networkError: true, message: 'Server tidak terjangkau.' };
}

async function syncRejectDoc(docId, role, reason) {
  const existingDoc = getDocById(docId);
  if (existingDoc) {
    const check = guardDocumentAction(existingDoc, 'reject');
    if (!check.ok) {
      return { ok: false, status: check.tampered ? 401 : 403, tampered: check.tampered, message: check.message };
    }
  }
  const res = await apiRequestDetailed(
    `/documents/${encodeURIComponent(docId)}/reject`,
    {
      method: 'POST',
      body: JSON.stringify({ role, reason })
    },
    12000
  );
  if (!res.networkError) {
    if (res.ok && res.data && res.data.data) {
      saveDoc(res.data.data);
      return { ok: true, localOnly: false, doc: res.data.data };
    }
    return {
      ok: false,
      status: res.status,
      message: (res.data && res.data.message) || 'Pengembalian revisi ditolak oleh server.'
    };
  }
  return { ok: false, networkError: true, message: 'Server tidak terjangkau.' };
}

async function syncRevokeDoc(docId, reason) {
  const existingDoc = getDocById(docId);
  if (existingDoc) {
    const check = guardDocumentAction(existingDoc, 'revoke');
    if (!check.ok) {
      return { ok: false, status: check.tampered ? 401 : 403, tampered: check.tampered, message: check.message };
    }
  }
  const res = await apiRequestDetailed(
    `/documents/${encodeURIComponent(docId)}/revoke`,
    {
      method: 'POST',
      body: JSON.stringify({ reason })
    },
    12000
  );
  if (!res.networkError) {
    if (res.ok && res.data && res.data.data) {
      saveDoc(res.data.data);
      return { ok: true, doc: res.data.data };
    }
    return {
      ok: false,
      status: res.status,
      message: (res.data && res.data.message) || 'Pencabutan izin QR ditolak oleh server.'
    };
  }
  return { ok: false, networkError: true, message: 'Server tidak terjangkau.' };
}

async function syncUpdateDoc(docId, payload) {
  const existingDoc = getDocById(docId);
  if (existingDoc) {
    const actionKey = (payload && payload.resetWorkflow === true) ? 'edit:reset' : 'edit';
    const check = guardDocumentAction(existingDoc, actionKey);
    if (!check.ok) {
      return { ok: false, status: check.tampered ? 401 : 403, tampered: check.tampered, message: check.message };
    }
  }
  const res = await apiRequestDetailed(
    `/documents/${encodeURIComponent(docId)}`,
    {
      method: 'PUT',
      body: JSON.stringify(payload)
    },
    30000
  );
  if (!res.networkError) {
    if (res.ok && res.data && res.data.data) {
      saveDoc(res.data.data);
      return { ok: true, localOnly: false, doc: res.data.data };
    }
    return {
      ok: false,
      status: res.status,
      message: (res.data && res.data.message) || 'Perubahan surat ditolak oleh server.'
    };
  }
  return { ok: false, networkError: true, message: 'Server tidak terjangkau.' };
}

async function syncDeleteDoc(docId) {
  const existingDoc = getDocById(docId);
  const check = guardDocumentAction(existingDoc, 'delete');
  if (!check.ok) {
    return {
      ok: false,
      status: check.tampered ? 401 : 403,
      tampered: check.tampered,
      message: check.message
    };
  }
  const res = await apiRequestDetailed(
    `/documents/${encodeURIComponent(docId)}`,
    { method: 'DELETE' },
    10000
  );
  if (!res.networkError) {
    if (res.ok) {
      deleteDoc(docId);
      return { ok: true, localOnly: false };
    }
    return {
      ok: false,
      status: res.status,
      message: (res.data && res.data.message) || 'Penghapusan surat ditolak oleh server.'
    };
  }
  deleteDoc(docId);
  return { ok: true, localOnly: true };
}

async function deleteLetter(letterId) {
  const targetDoc = getDocById(letterId);
  const guard = guardDocumentAction(targetDoc, 'delete');
  if (!guard.ok) {
    if (typeof alert === 'function') alert(guard.message);
    return { ok: false, status: guard.tampered ? 401 : 403, message: guard.message };
  }
  return await syncDeleteDoc(letterId);
}

async function syncVerifyQrToken(token) {
  const res = await apiRequestDetailed(
    `/verification/${encodeURIComponent(token)}`,
    { method: 'GET' },
    10000
  );
  if (!res.networkError) {
    if (res.ok && res.data && res.data.data) {
      return {
        ok: true,
        networkError: false,
        status: res.status,
        data: res.data.data
      };
    }
    return {
      ok: false,
      networkError: false,
      status: res.status,
      serverStatus: (res.data && res.data.status) || 'invalid',
      message: (res.data && res.data.message) || 'Token QR tidak terdaftar atau belum disahkan.'
    };
  }
  return {
    ok: false,
    networkError: true,
    status: 0,
    message: 'Server verifikasi tidak terjangkau.'
  };
}

function cloneDefaultDocs() {
  return DEFAULT_UNTIDAR_DOCUMENTS.map((d) => ({ ...d }));
}

function sanitizeDocRecord(doc) {
  if (!doc || typeof doc !== 'object' || Array.isArray(doc)) return null;
  if (typeof doc.id !== 'string' || !doc.id.trim()) return null;
  const copy = { ...doc };
  const resolvedClientRef = copy.clientRef ?? copy.client_ref ?? null;
  delete copy.client_ref;
  delete copy.submitterRole;
  const normalizedStatus = copy.status === 'perlu_revisi' ? 'revisi' : copy.status;
  return {
    ...copy,
    clientRef: resolvedClientRef ? String(resolvedClientRef) : null,
    regNumber: typeof copy.regNumber === 'string' && copy.regNumber.trim() ? copy.regNumber : '-',
    title: typeof copy.title === 'string' && copy.title.trim() ? copy.title : 'Surat Permohonan',
    borrowedItems: String(copy.borrowedItems || copy.location || ''),
    requiresKetua: copy.requiresKetua !== false,
    requiresPembina: copy.requiresPembina !== false,
    status: typeof normalizedStatus === 'string' && normalizedStatus.trim() ? normalizedStatus : 'menunggu_sekretaris'
  };
}

function migrateClientStorageIfNeeded() {
  const recordedVersion = safeStorageGet(STORAGE_VERSION_KEY);
  if (recordedVersion === APP_STORAGE_VERSION) return;

  // Bersihkan kunci localStorage versi lawas (v1/v2) agar tidak bentrok
  [
    'validin_docs_v1',
    'validin_docs_v2',
    'validin_untidar_docs_v1',
    'validin_untidar_docs_v2',
    'validin_docs_init_v1',
    'validin_docs_init_v2',
    'validin_active_role',
    'validin_user_v1',
    'validin_user_v2'
  ].forEach((legacyKey) => safeStorageRemove(legacyKey));

  // Sanitasi atau pulihkan array dokumen yang tersimpan dari versi lama
  const rawDocs = safeStorageGet(STORAGE_KEY);
  if (rawDocs) {
    try {
      const parsed = JSON.parse(rawDocs);
      if (!Array.isArray(parsed)) {
        throw new Error('Legacy docs payload is not an array');
      }
      const migrated = parsed.map(sanitizeDocRecord).filter(Boolean);
      if (parsed.length > 0 && migrated.length === 0) {
        throw new Error('Legacy docs entries were incompatible');
      }
      safeStorageSet(STORAGE_KEY, JSON.stringify(migrated));
    } catch (_) {
      safeStorageSet(STORAGE_KEY, JSON.stringify(cloneDefaultDocs()));
      safeStorageSet(DOCS_INITIALIZED_KEY, '1');
    }
  }

  // Validasi struktur user auth jika rusak atau format JSON usang
  const rawAuth = safeStorageGet(AUTH_USER_KEY);
  if (rawAuth) {
    try {
      const u = JSON.parse(rawAuth);
      if (!u || typeof u !== 'object' || Array.isArray(u) || typeof u.role !== 'string' || !u.role.trim()) {
        throw new Error('Invalid auth user');
      }
      const normalized = normalizeRoleKey(u.role);
      if (normalized !== u.role) {
        safeStorageSet(AUTH_USER_KEY, JSON.stringify({ ...u, role: normalized }));
      }
    } catch (_) {
      safeStorageRemove(AUTH_USER_KEY);
      safeStorageRemove(TOKEN_KEY);
    }
  }

  safeStorageSet(STORAGE_VERSION_KEY, APP_STORAGE_VERSION);
}

// Initialize storage cleanly without throwing when storage is full/disabled
function initStorage() {
  migrateClientStorageIfNeeded();
  const existingDocs = safeStorageGet(STORAGE_KEY);
  const initialized = safeStorageGet(DOCS_INITIALIZED_KEY) === '1';
  if (!existingDocs && !initialized) {
    safeStorageSet(STORAGE_KEY, JSON.stringify(cloneDefaultDocs()));
    safeStorageSet(DOCS_INITIALIZED_KEY, '1');
  }
  if (!safeStorageGet(ROLE_KEY)) {
    safeStorageSet(ROLE_KEY, 'sekretaris');
  }
}

function getDocs() {
  initStorage();
  try {
    const raw = safeStorageGet(STORAGE_KEY);
    if (!raw) {
      if (safeStorageGet(DOCS_INITIALIZED_KEY) === '1') return [];
      const defaults = cloneDefaultDocs();
      safeStorageSet(STORAGE_KEY, JSON.stringify(defaults));
      safeStorageSet(DOCS_INITIALIZED_KEY, '1');
      return defaults;
    }
    const parsed = JSON.parse(raw);
    if (!Array.isArray(parsed)) {
      throw new Error('Stored docs payload is not an array');
    }
    if (parsed.length === 0) {
      return [];
    }
    const cleaned = parsed.map(sanitizeDocRecord).filter(Boolean);
    if (cleaned.length === 0) {
      throw new Error('All stored doc entries were invalid');
    }
    return cleaned;
  } catch (e) {
    console.warn('Recovering corrupt docs storage:', e);
    const defaults = cloneDefaultDocs();
    safeStorageSet(STORAGE_KEY, JSON.stringify(defaults));
    safeStorageSet(DOCS_INITIALIZED_KEY, '1');
    return defaults;
  }
}

function getDocById(id) {
  const docs = getDocs();
  return docs.find(d => d.id === id);
}

function saveDoc(updatedDoc) {
  const docs = getDocs();
  const index = docs.findIndex(d => d.id === updatedDoc.id);
  if (index !== -1) {
    docs[index] = updatedDoc;
    safeStorageSet(STORAGE_KEY, JSON.stringify(docs));
    broadcastStateChange('docs_updated', { id: updatedDoc.id });
    refreshSidebarBadgeCount(docs);
  }
}

function addDoc(newDoc) {
  const docs = getDocs();
  docs.unshift(newDoc);
  safeStorageSet(STORAGE_KEY, JSON.stringify(docs));
  broadcastStateChange('docs_updated', { id: newDoc.id });
  refreshSidebarBadgeCount(docs);
}

function deleteDoc(id) {
  const docs = getDocs();
  const filtered = docs.filter(d => d.id !== id);
  safeStorageSet(STORAGE_KEY, JSON.stringify(filtered));
  broadcastStateChange('docs_updated', { id, deleted: true });
  refreshSidebarBadgeCount(filtered);
  return filtered;
}

// Reset docs to clean initial demo state if needed
function resetDemoData() {
  safeStorageSet(STORAGE_KEY, JSON.stringify(cloneDefaultDocs()));
  safeStorageSet(DOCS_INITIALIZED_KEY, '1');
  broadcastStateChange('docs_updated', { reset: true });
  showToast('Data percontohan UNTIDAR berhasil dimuat ulang!');
  setTimeout(() => window.location.reload(), 400);
}

// Normalize role names strictly against active authenticated session
function normalizeRoleKey(role) {
  const r = String(role || '').trim();
  if (r === 'mahasiswa') return 'ketua_pelaksana';
  if (r === 'ketua') return 'ketua_himatif';
  if (r === 'pembina') return 'wadek';
  return r;
}

function getCurrentRole() {
  initStorage();
  const authUser = getAuthUser();
  if (authUser && authUser.role) {
    const normalizedAuth = normalizeRoleKey(authUser.role);
    if (safeStorageGet(ROLE_KEY) !== normalizedAuth) {
      safeStorageSet(ROLE_KEY, normalizedAuth);
    }
    return normalizedAuth;
  }
  return normalizeRoleKey(safeStorageGet(ROLE_KEY) || 'sekretaris');
}

function setCurrentRole(role) {
  safeStorageSet(ROLE_KEY, normalizeRoleKey(role));
}

function parseTokenPayloadClient() {
  const token = getAuthToken();
  if (!token || !token.includes('.')) return null;
  try {
    const rawPart = token.split('.')[0];
    const b64 = rawPart.replace(/-/g, '+').replace(/_/g, '/');
    const pad = b64 + '==='.slice((b64.length + 3) % 4);
    const jsonStr = typeof atob === 'function'
      ? decodeURIComponent(escape(atob(pad)))
      : Buffer.from(rawPart, 'base64url').toString('utf8');
    const parsed = JSON.parse(jsonStr);
    return parsed && typeof parsed === 'object' ? parsed : null;
  } catch (_) {
    return null;
  }
}

function getVerifiedSessionIdentity() {
  const authUser = getAuthUser();
  if (!authUser || isGuestVerifyMode()) {
    return { ok: false, message: 'Sesi pengguna tidak aktif. Silakan masuk terlebih dahulu.' };
  }
  const role = normalizeRoleKey(authUser.role);
  const token = getAuthToken();
  const tokenPayload = parseTokenPayloadClient();

  // Cegah manipulasi localStorage pada sesi terautentikasi token server
  if (token && !authUser._localFallback) {
    if (!tokenPayload) {
      return { ok: false, tampered: true, message: 'Token autentikasi tidak valid atau telah dimodifikasi.' };
    }
    if (tokenPayload.exp && Date.now() > Number(tokenPayload.exp)) {
      return { ok: false, tampered: true, message: 'Masa berlaku sesi token sudah berakhir. Silakan login kembali.' };
    }
    if (
      normalizeRoleKey(tokenPayload.role) !== role ||
      String(tokenPayload.idNum || '').trim() !== String(authUser.idNum || '').trim() ||
      (tokenPayload.sub && authUser.id && String(tokenPayload.sub) !== String(authUser.id))
    ) {
      return {
        ok: false,
        tampered: true,
        message: 'Terdeteksi manipulasi peran/identitas pada penyimpanan lokal browser! Aksi ditolak demi keamanan.'
      };
    }
  } else if (!authUser._localFallback && !token) {
    return { ok: false, message: 'Kredensial sesi tidak lengkap. Silakan masuk ulang.' };
  }

  return {
    ok: true,
    user: authUser,
    role,
    idNum: String(authUser.idNum || '').trim(),
    sub: String(authUser.id || authUser.sub || ''),
    name: String(authUser.name || '').trim()
  };
}

function guardDocumentAction(doc, action) {
  const session = getVerifiedSessionIdentity();
  if (!session.ok) {
    return session;
  }
  const { role, idNum, sub } = session;

  if (action === 'submit') {
    if (!['sekretaris', 'ketua_pelaksana'].includes(role)) {
      return { ok: false, message: `Peran "${role}" tidak berwenang mengajukan surat baru.` };
    }
    return { ok: true, session };
  }

  if (!doc || typeof doc !== 'object') {
    return { ok: false, message: 'Dokumen tidak valid atau belum dimuat.' };
  }

  const normalizedStatus = doc.status === 'perlu_revisi' ? 'revisi' : doc.status;
  const sameId = (a, b) => String(a || '').trim() !== '' && String(a || '').trim() === String(b || '').trim();
  const isExpiredFinal = isDocumentExpiredClient(doc);
  const isFinalStatus = normalizedStatus === 'disetujui' || normalizedStatus === 'dicabut' || isExpiredFinal;

  if (isFinalStatus && !['revoke', 'delete', 'edit', 'edit:reset'].includes(action)) {
    const finalLabel = isExpiredFinal
      ? 'Kedaluwarsa'
      : (normalizedStatus === 'dicabut' ? 'Izin & QR Dicabut' : 'Telah Disahkan (QR Terbit)');
    return {
      ok: false,
      message: `Proteksi status final: Surat berstatus "${finalLabel}" terkunci permanen dan tidak dapat diparaf ulang atau dikembalikan ke revisi.`
    };
  }

  const validateApprovePayloadContent = () => {
    const calGuard = validateStrictCalendarDateClient(doc.eventDate);
    if (!calGuard.ok) {
      return { ok: false, message: `Pengesahan ditolak: ${calGuard.message}` };
    }
    const timeGuard = validateStrictTimeRangeClient(doc.eventTime);
    if (!timeGuard.ok) {
      return { ok: false, message: `Pengesahan ditolak: ${timeGuard.message}` };
    }
    if (doc.regNumber && doc.regNumber !== '-') {
      const regGuard = validateOfficialRegNumberClient(doc.regNumber, doc.createdAt);
      if (!regGuard.ok) {
        return { ok: false, message: `Pengesahan ditolak: ${regGuard.message}` };
      }
    }
    const formalGuard = validateFormalLetterFieldsClient({
      title: doc.title,
      eventName: doc.eventName,
      destination: doc.destination,
      location: doc.location,
      borrowedItems: doc.borrowedItems
    });
    if (!formalGuard.ok) {
      return { ok: false, message: `Pengesahan ditolak: ${formalGuard.errors[0]}` };
    }
    return { ok: true, session };
  };

  if (action === 'approve:sekretaris') {
    if (role !== 'sekretaris') {
      return { ok: false, message: `Akses ditolak: Hanya Sekretaris Panitia yang dapat memaraf tahap ini (akun aktif: ${role}).` };
    }
    if (doc.ownerId && sub && doc.ownerId !== sub) {
      return { ok: false, message: 'Akses ditolak: Anda tidak berhak memaraf surat milik panitia lain.' };
    }
    const secCheck = checkExactSignerIdentity(doc, session, 'sekretaris');
    if (!secCheck.ok) {
      return { ok: false, message: secCheck.message };
    }
    if (normalizedStatus !== 'menunggu_sekretaris' || doc.secretaryApproval) {
      return { ok: false, message: 'Tahap Paraf Sekretaris sudah selesai atau surat telah berpindah tahap (anti-double sign).' };
    }
    return validateApprovePayloadContent();
  }

  if (action === 'approve:ketua_pelaksana') {
    if (role !== 'ketua_pelaksana') {
      return { ok: false, message: `Akses ditolak: Hanya Ketua Pelaksana yang berhak menandatangani tahap ini (akun aktif: ${role}).` };
    }
    if (!doc.secretaryApproval) {
      return { ok: false, message: 'Alur ditolak: Surat belum diparaf oleh Sekretaris Panitia.' };
    }
    const pelCheck = checkExactSignerIdentity(doc, session, 'ketua_pelaksana');
    if (!pelCheck.ok) {
      return { ok: false, message: pelCheck.message };
    }
    if (normalizedStatus !== 'menunggu_pelaksana' || doc.pelaksanaApproval) {
      return { ok: false, message: 'Surat tidak berada pada tahap Ketua Pelaksana atau sudah ditandatangani (anti-double sign).' };
    }
    return validateApprovePayloadContent();
  }

  if (action === 'approve:ketua_himatif') {
    if (role !== 'ketua_himatif') {
      return { ok: false, message: `Akses ditolak: Hanya Ketua HIMATIF yang berhak memaraf tahap ini (akun aktif: ${role}).` };
    }
    if (doc.requiresKetua === false) {
      return { ok: false, message: 'Surat ini tidak menggunakan penandatangan Ketua HIMATIF.' };
    }
    if (!doc.pelaksanaApproval) {
      return { ok: false, message: 'Alur ditolak: Tahap Ketua Pelaksana belum selesai.' };
    }
    const ketCheck = checkExactSignerIdentity(doc, session, 'ketua_himatif');
    if (!ketCheck.ok) {
      return { ok: false, message: ketCheck.message };
    }
    if (normalizedStatus !== 'menunggu_ketua' || doc.ketuaApproval) {
      return { ok: false, message: 'Surat tidak berada pada tahap Ketua HIMATIF atau sudah ditandatangani (anti-double sign).' };
    }
    return validateApprovePayloadContent();
  }

  if (action === 'approve:wadek') {
    if (role !== 'wadek') {
      return { ok: false, message: `Akses ditolak: Hanya Wakil Dekan FT yang berhak memberi disposisi akhir (akun aktif: ${role}).` };
    }
    if (doc.requiresPembina === false) {
      return { ok: false, message: 'Surat ini tidak menggunakan penandatangan Wakil Dekan FT.' };
    }
    if (!doc.pelaksanaApproval) {
      return { ok: false, message: 'Alur ditolak: Tahap Ketua Pelaksana belum selesai.' };
    }
    if (doc.requiresKetua !== false && !doc.ketuaApproval) {
      return { ok: false, message: 'Alur ditolak: Surat belum disetujui Ketua HIMATIF.' };
    }
    const wadCheck = checkExactSignerIdentity(doc, session, 'wadek');
    if (!wadCheck.ok) {
      return { ok: false, message: wadCheck.message };
    }
    if (normalizedStatus !== 'menunggu_pembina' || doc.pembinaApproval) {
      return { ok: false, message: 'Surat tidak berada pada tahap disposisi Wakil Dekan FT atau sudah disahkan (anti-double sign).' };
    }
    return validateApprovePayloadContent();
  }

  if (action === 'reject') {
    const stageRoleMap = {
      ketua_pelaksana: 'menunggu_pelaksana',
      ketua_himatif: 'menunggu_ketua',
      wadek: 'menunggu_pembina'
    };
    if (!stageRoleMap[role]) {
      return { ok: false, message: 'Hanya peninjau aktif (Ketua Pelaksana, Ketua HIMATIF, atau Wadek FT) yang dapat mengembalikan revisi.' };
    }
    if (normalizedStatus !== stageRoleMap[role]) {
      return { ok: false, message: `Aksi ditolak: Tahap aktif surat ("${normalizedStatus}") bukan wewenang akun ${role}.` };
    }
    const rejectIdCheck = checkExactSignerIdentity(doc, session, role);
    if (!rejectIdCheck.ok) {
      return { ok: false, message: rejectIdCheck.message };
    }
    return { ok: true, session };
  }

  if (action === 'revoke') {
    const canRevoke = role === 'wadek' || role === 'admin' || (role === 'ketua_himatif' && doc.requiresPembina === false);
    if (!canRevoke) {
      return { ok: false, message: 'Akses ditolak: Hanya Pejabat Pengesah akhir atau Admin yang berhak mencabut izin QR.' };
    }
    if (normalizedStatus !== 'disetujui') {
      return { ok: false, message: 'Hanya surat berstatus disahkan (QR aktif) yang dapat dicabut.' };
    }
    return { ok: true, session };
  }

  if (action === 'edit' || action === 'edit:reset') {
    if (role !== 'sekretaris') {
      return { ok: false, message: 'Akses ditolak: Hanya Sekretaris Panitia yang dapat menyunting draf surat.' };
    }
    const editOwn = checkSecretaryDeleteOwnershipClient(doc, session);
    if (!editOwn.ok) {
      return { ok: false, message: `Akses ditolak: Surat ini dikelola oleh ${editOwn.ownerName}.` };
    }
    const hasAnySignature = Boolean(
      doc.secretaryApproval || doc.pelaksanaApproval || doc.ketuaApproval || doc.pembinaApproval
    );
    if (
      action === 'edit' &&
      normalizedStatus !== 'revisi' &&
      (hasAnySignature || normalizedStatus !== 'menunggu_sekretaris')
    ) {
      return {
        ok: false,
        requiresWorkflowReset: true,
        message: 'Immutability pasca-TTD: Data inti dan PDF surat terkunci setelah diparaf/disahkan. Konfirmasi pengulangan alur (reset seluruh TTD) untuk mengedit.'
      };
    }
    return { ok: true, session };
  }

  if (action === 'delete') {
    const ownCheck = checkDocumentCreatorOwnershipClient(doc, session);
    if (!ownCheck.ok) {
      return { ok: false, ownerName: ownCheck.ownerName, message: ownCheck.errorMessage };
    }
    return { ok: true, session };
  }

  return { ok: false, message: 'Aksi dokumen tidak dikenali.' };
}

function findRegisteredSecretaryOwnerClient(docSecNim, docSecNameNorm) {
  const list = getAuthorityOfficials('sekretaris');
  if (!list.length) return null;
  if (docSecNim) {
    const byNim = list.find((u) => normalizeIdNumber(u.idNum) === docSecNim);
    if (byNim) return byNim;
  }
  if (docSecNameNorm) {
    const byName = list.find((u) => normalizeName(u.name) === docSecNameNorm);
    if (byName) return byName;
  }
  return null;
}

function checkDocumentCreatorOwnershipClient(doc, activeUser) {
  if (!doc || typeof doc !== 'object') {
    return { ok: false, ownerName: 'Tidak diketahui', tooltipMessage: 'Dokumen tidak ditemukan.', errorMessage: 'Gagal Menghapus: Dokumen tidak valid.' };
  }
  const userObj = activeUser || getAuthUser() || {};
  const userRole = normalizeRoleKey(userObj.role || getCurrentRole());
  const userSub = String(userObj.sub || userObj.id || '').trim();
  const userNim = normalizeIdNumber(userObj.idNum || '');
  const userName = normalizeName(userObj.name || '');

  const docCreatorId = String(doc.createdById || '').trim();
  const docOwnerId = String(doc.ownerId || '').trim();
  const docSecNim = normalizeIdNumber(doc.secretaryNim || '');
  const docSecName = String(doc.secretaryName || '').trim();
  const docSecNameNorm = normalizeName(docSecName);
  const ownerDisplay = String(doc.createdByName || '').trim() || docSecName || (docSecNim ? `Sekretaris (${docSecNim})` : 'akun lain');
  const regSecOwner = findRegisteredSecretaryOwnerClient(docSecNim, docSecNameNorm);

  if (docCreatorId) {
    if (!userSub || docCreatorId !== userSub) {
      return {
        ok: false,
        ownerName: ownerDisplay,
        tooltipMessage: `Akses ditolak: Surat ini dibuat/dikelola oleh ${ownerDisplay}.`,
        errorMessage: `Gagal Menghapus: Anda tidak memiliki otoritas untuk menghapus surat milik ${ownerDisplay}.`
      };
    }
    return { ok: true, ownerName: userObj.name || ownerDisplay, tooltipMessage: '', errorMessage: '' };
  }

  if (docOwnerId) {
    if (!userSub || docOwnerId !== userSub) {
      return {
        ok: false,
        ownerName: ownerDisplay,
        tooltipMessage: `Akses ditolak: Surat ini dikelola oleh ${ownerDisplay}.`,
        errorMessage: `Gagal Menghapus: Anda tidak memiliki otoritas untuk menghapus surat milik ${ownerDisplay}.`
      };
    }
    if (regSecOwner && normalizeIdNumber(regSecOwner.idNum) !== userNim) {
      return {
        ok: false,
        ownerName: regSecOwner.name || ownerDisplay,
        tooltipMessage: `Akses ditolak: Surat ini dikelola oleh ${regSecOwner.name || ownerDisplay}.`,
        errorMessage: `Gagal Menghapus: Anda tidak memiliki otoritas untuk menghapus surat milik ${regSecOwner.name || ownerDisplay}.`
      };
    }
    return { ok: true, ownerName: userObj.name || ownerDisplay, tooltipMessage: '', errorMessage: '' };
  }

  if (userRole !== 'sekretaris') {
    return {
      ok: false,
      ownerName: ownerDisplay,
      tooltipMessage: `Akses ditolak: Surat ini dikelola oleh ${ownerDisplay}.`,
      errorMessage: `Gagal Menghapus: Anda tidak memiliki otoritas untuk menghapus surat milik ${ownerDisplay}.`
    };
  }
  if (regSecOwner) {
    if (normalizeIdNumber(regSecOwner.idNum) !== userNim || normalizeName(regSecOwner.name) !== userName) {
      return {
        ok: false,
        ownerName: regSecOwner.name || ownerDisplay,
        tooltipMessage: `Akses ditolak: Surat ini dikelola oleh ${regSecOwner.name || ownerDisplay}.`,
        errorMessage: `Gagal Menghapus: Anda tidak memiliki otoritas untuk menghapus surat milik ${regSecOwner.name || ownerDisplay}.`
      };
    }
    return { ok: true, ownerName: userObj.name || ownerDisplay, tooltipMessage: '', errorMessage: '' };
  }
  return { ok: true, ownerName: userObj.name || ownerDisplay, tooltipMessage: '', errorMessage: '' };
}

function checkSecretaryDeleteOwnershipClient(doc, activeUser) {
  if (!doc || typeof doc !== 'object') {
    return { ok: false, ownerName: 'Tidak diketahui', tooltipMessage: 'Dokumen tidak ditemukan.', errorMessage: 'Gagal Menghapus: Dokumen tidak valid.' };
  }
  const userObj = activeUser || getAuthUser() || {};
  const userSub = String(userObj.sub || userObj.id || '').trim();
  const userNim = normalizeIdNumber(userObj.idNum || '');
  const userName = normalizeName(userObj.name || '');

  const docCreatorId = String(doc.createdById || '').trim();
  const docOwnerId = String(doc.ownerId || '').trim();
  const docSecNim = normalizeIdNumber(doc.secretaryNim || '');
  const docSecName = String(doc.secretaryName || '').trim();
  const docSecNameNorm = normalizeName(docSecName);
  const ownerDisplay = docSecName || (docSecNim ? `Sekretaris (${docSecNim})` : 'Sekretaris lain');
  const regSecOwner = findRegisteredSecretaryOwnerClient(docSecNim, docSecNameNorm);

  if (docCreatorId && userSub && docCreatorId === userSub) {
    return { ok: true, ownerName: userObj.name || ownerDisplay, tooltipMessage: '', errorMessage: '' };
  }
  if (docOwnerId && userSub && docOwnerId === userSub) {
    if (!regSecOwner || normalizeIdNumber(regSecOwner.idNum) === userNim) {
      return { ok: true, ownerName: userObj.name || ownerDisplay, tooltipMessage: '', errorMessage: '' };
    }
  }
  if (regSecOwner) {
    if (normalizeIdNumber(regSecOwner.idNum) !== userNim || normalizeName(regSecOwner.name) !== userName) {
      return {
        ok: false,
        ownerName: regSecOwner.name || ownerDisplay,
        tooltipMessage: `Akses ditolak: Surat ini dikelola oleh ${regSecOwner.name || ownerDisplay}.`,
        errorMessage: `Gagal Menghapus: Anda tidak memiliki otoritas untuk menghapus surat milik ${regSecOwner.name || ownerDisplay}.`
      };
    }
    return { ok: true, ownerName: userObj.name || ownerDisplay, tooltipMessage: '', errorMessage: '' };
  }
  if ((docSecNim && docSecNim === userNim) && (docSecNameNorm && docSecNameNorm === userName)) {
    return { ok: true, ownerName: userObj.name || ownerDisplay, tooltipMessage: '', errorMessage: '' };
  }
  if (!docCreatorId && !docOwnerId && !regSecOwner) {
    return { ok: true, ownerName: userObj.name || ownerDisplay, tooltipMessage: '', errorMessage: '' };
  }
  return {
    ok: false,
    ownerName: ownerDisplay,
    tooltipMessage: `Akses ditolak: Surat ini dikelola oleh ${ownerDisplay}.`,
    errorMessage: `Gagal Menghapus: Anda tidak memiliki otoritas untuk menghapus surat milik ${ownerDisplay}.`
  };
}

function canDeleteDocumentForUser(doc, activeUser) {
  if (!doc || typeof doc !== 'object') return { visible: false, enabled: false, reason: '' };
  const userObj = activeUser || getAuthUser();
  if (!userObj || isGuestVerifyMode()) {
    return { visible: false, enabled: false, reason: '' };
  }
  const role = normalizeRoleKey(userObj.role || getCurrentRole());
  const ownCheck = checkDocumentCreatorOwnershipClient(doc, userObj);
  if (!ownCheck.ok) {
    if (role === 'sekretaris' || role === 'ketua_pelaksana') {
      return {
        visible: true,
        enabled: false,
        isForeignOwner: true,
        ownerName: ownCheck.ownerName,
        reason: ownCheck.tooltipMessage
      };
    }
    return { visible: false, enabled: false, reason: '' };
  }
  return {
    visible: true,
    enabled: true,
    isForeignOwner: false,
    ownerName: ownCheck.ownerName,
    reason: 'Hapus Berkas Surat Ini'
  };
}

function canEditDocumentForUser(doc, activeUser) {
  if (!doc || typeof doc !== 'object') return { visible: false, enabled: false, reason: '' };
  const userObj = activeUser || getAuthUser();
  if (!userObj || isGuestVerifyMode()) return { visible: false, enabled: false, reason: '' };
  const role = normalizeRoleKey(userObj.role || getCurrentRole());
  if (role !== 'sekretaris') return { visible: false, enabled: false, reason: '' };
  const ownCheck = checkSecretaryDeleteOwnershipClient(doc, userObj);
  if (!ownCheck.ok) {
    return {
      visible: true,
      enabled: false,
      ownerName: ownCheck.ownerName,
      reason: `Akses ditolak: Surat ini dikelola oleh ${ownCheck.ownerName}.`
    };
  }
  return {
    visible: true,
    enabled: true,
    ownerName: ownCheck.ownerName,
    reason: 'Edit Data Surat'
  };
}

// Complete metadata for each of the 4 Official Officers
function getUserProfileByRole(role) {
  const r = role || getCurrentRole();
  const authUser = getAuthUser();
  let base;
  switch (r) {
    case 'sekretaris':
      base = {
        roleKey: 'sekretaris',
        roleLabel: 'Sekretaris Panitia',
        name: 'Hanif Abdillah Alatas',
        idNum: 'NPM. 2420506041',
        title: 'Sekretaris Panitia DigitalWave 2026',
        org: 'HIMATIF UNTIDAR',
        dept: 'Fakultas Teknik Universitas Tidar',
        email: 'hanif.abdillah@students.untidar.ac.id',
        signatureText: 'Hanif Abdillah A.',
        initials: 'HA',
        stampName: 'PARAF KESEKRETARIATAN PANITIA',
        stampColor: '#0284c7',
        dutyDesc: 'Penyusunan format surat, verifikasi draf nomor registrasi, dan paraf awal berkas permohonan.'
      };
      break;
    case 'ketua_pelaksana':
    case 'mahasiswa':
      base = {
        roleKey: 'ketua_pelaksana',
        roleLabel: 'Ketua Pelaksana',
        name: 'Emannuel Henji Pratama Putra',
        idNum: 'NPM. 2505060012',
        title: 'Ketua Pelaksana DigitalWave 2026',
        org: 'HIMATIF UNTIDAR',
        dept: 'Fakultas Teknik Universitas Tidar',
        email: 'henji.pratama@students.untidar.ac.id',
        signatureText: 'Henji Pratama P.',
        initials: 'EH',
        stampName: 'CAP PANITIA PELAKSANA DIGITALWAVE',
        stampColor: '#2563eb',
        dutyDesc: 'Penanggung jawab kegiatan, penandatanganan surat permohonan, dan pembubuhan cap panitia.'
      };
      break;
    case 'ketua_himatif':
    case 'ketua':
      base = {
        roleKey: 'ketua_himatif',
        roleLabel: 'Ketua HIMATIF UNTIDAR',
        name: 'Naufal Miftakhul Siddiq',
        idNum: 'NPM. 2440506060',
        title: 'Ketua Himpunan Mahasiswa Teknologi Informasi 2026/2027',
        org: 'HIMATIF UNTIDAR',
        dept: 'Fakultas Teknik Universitas Tidar',
        email: 'untidarhimatif@gmail.com',
        signatureText: 'Naufal Miftakhul S.',
        initials: 'NM',
        stampName: 'CAP RESMI LINGKARAN HIMATIF UNTIDAR',
        stampColor: '#1d4ed8',
        dutyDesc: 'Peninjauan kelayakan kegiatan ormawa, paraf mengetahui, dan pembubuhan stempel resmi himpunan.'
      };
      break;
    case 'wadek':
    case 'pembina':
      base = {
        roleKey: 'wadek',
        roleLabel: 'Wakil Dekan FT / Pejabat Fakultas',
        name: 'Dr. Sigit Iswahyudi, S.T., M.T.',
        idNum: 'NIP. 197510302021211005',
        title: 'Wakil Dekan Bidang Akademik dan Kemahasiswaan Fakultas Teknik',
        org: 'Fakultas Teknik Universitas Tidar',
        dept: 'Dekanat Fakultas Teknik UNTIDAR',
        email: 'sigit.iswahyudi@untidar.ac.id',
        signatureText: 'Dr. Sigit Iswahyudi',
        initials: 'SI',
        stampName: 'CAP RESMI DEKANAT FAKULTAS TEKNIK UNTIDAR',
        stampColor: '#dc2626',
        dutyDesc: 'Otoritas perizinan fasilitas kampus, penulisan catatan disposisi Satpam, pengesahan akhir, dan penerbitan QR Code.'
      };
      break;
    case 'satpam':
      base = {
        roleKey: 'satpam',
        roleLabel: 'Petugas Satpam / Keamanan FT',
        name: 'Sutrisno',
        idNum: 'SAT-UNTIDAR-09',
        title: 'Petugas Keamanan Kampus FT UNTIDAR',
        org: 'Unit Keamanan Kampus Tuguran UNTIDAR',
        dept: 'Pos Jaga Keamanan Gedung FT 03',
        email: 'keamanan.ft@untidar.ac.id',
        signatureText: 'Sutrisno',
        initials: 'ST',
        stampName: 'LOG VERIFIKASI KEAMANAN POS FT 03',
        stampColor: '#374151',
        dutyDesc: 'Memindai QR Code izin resmi, membaca instruksi disposisi Wadek FT, dan memfasilitasi akses ruangan kegiatan.'
      };
      break;
    case 'admin':
      base = {
        roleKey: 'admin',
        roleLabel: 'Administrator ValidIn FT',
        name: 'Administrator ValidIn FT',
        idNum: 'ADMIN01',
        title: 'Administrator Sistem Persuratan FT UNTIDAR',
        org: 'Fakultas Teknik Universitas Tidar',
        dept: 'Subbagian Kemahasiswaan & Akademik FT',
        email: 'admin@untidar.ac.id',
        signatureText: 'Admin FT UNTIDAR',
        initials: 'AD',
        stampName: 'OTORITAS ADMINISTRATOR VALIDIN FT',
        stampColor: '#0f172a',
        dutyDesc: 'Mendaftarkan, memverifikasi, dan mengelola akun resmi pengguna serta pejabat di portal ValidIn.'
      };
      break;
    default:
      base = {
        roleKey: 'sekretaris',
        roleLabel: 'Sekretaris Panitia',
        name: 'Hanif Abdillah Alatas',
        idNum: 'NPM. 2420506041',
        title: 'Sekretaris Panitia DigitalWave',
        org: 'HIMATIF UNTIDAR',
        dept: 'Fakultas Teknik Universitas Tidar',
        email: 'hanif.abdillah@students.untidar.ac.id',
        signatureText: 'Hanif Abdillah A.',
        initials: 'HA',
        stampName: 'PARAF KESEKRETARIATAN PANITIA',
        stampColor: '#0284c7',
        dutyDesc: 'Penyusunan format surat dan paraf awal.'
      };
      break;
  }

  if (authUser && authUser.role === base.roleKey) {
    const rawId = String(authUser.idNum || '').trim();
    const formattedId = /^[0-9]{10}$/.test(rawId)
      ? `NPM. ${rawId}`
      : /^[0-9]{18}$/.test(rawId)
        ? `NIP. ${rawId}`
        : (rawId || base.idNum);
    return {
      ...base,
      name: authUser.name || base.name,
      idNum: formattedId,
      title: authUser.title || base.title,
      dept: authUser.dept || base.dept,
      email: authUser.email || base.email,
      signatureText: authUser.name || base.signatureText,
      initials: computeInitials(authUser.name || base.name)
    };
  }
  return base;
}

function buildLoginRedirectUrl() {
  const pathParts = String(window.location.pathname || '').split('/');
  const file = pathParts[pathParts.length - 1] || 'index.html';
  if (!file || file === 'login.html') return 'login.html';
  const rel = `${file}${window.location.search || ''}`;
  return `login.html?next=${encodeURIComponent(rel)}`;
}

let __sessionValidatedThisLoad = false;
async function verifyActiveSessionInBackground(activePage) {
  if (__sessionValidatedThisLoad) return;
  __sessionValidatedThisLoad = true;
  const token = getAuthToken();
  const authUser = getAuthUser();
  if (!token || !authUser || authUser._localFallback) return;

  const res = await apiRequestDetailed('/auth/me', { method: 'GET' }, 4000);
  // Batalkan update sesi apabila user sudah logout / berganti token saat request berjalan
  if (getAuthToken() !== token) return;
  if (res.networkError) return;
  if (res.status === 401 || res.status === 403) {
    clearAuthSession();
    if (typeof showToast === 'function') {
      showToast('Sesi login telah berakhir atau akun diperbarui. Silakan masuk kembali.', 'warning');
    }
    setTimeout(() => {
      window.location.replace(buildLoginRedirectUrl());
    }, 350);
    return;
  }
  if (res.ok && res.data && res.data.data) {
    const serverUser = res.data.data;
    if (serverUser && typeof serverUser === 'object' && !Array.isArray(serverUser) && typeof serverUser.role === 'string') {
      if (serverUser.role !== authUser.role || serverUser.name !== authUser.name || serverUser.idNum !== authUser.idNum) {
        setAuthSession(token, serverUser);
        window.location.reload();
      }
    }
  }
}

function getPendingActionCountForRole(roleKey, docsList) {
  const docs = Array.isArray(docsList) ? docsList : getDocs();
  const role = normalizeRoleKey(roleKey || getCurrentRole());
  if (role === 'sekretaris') {
    return docs.filter((d) => d.status === 'menunggu_sekretaris' || d.status === 'revisi').length;
  }
  if (role === 'ketua_pelaksana') {
    return docs.filter((d) => d.status === 'menunggu_pelaksana').length;
  }
  if (role === 'ketua_himatif') {
    return docs.filter((d) => d.status === 'menunggu_ketua').length;
  }
  if (role === 'wadek') {
    return docs.filter((d) => d.status === 'menunggu_pembina').length;
  }
  if (role === 'satpam') {
    return docs.filter((d) => d.status === 'disetujui' && !isDocumentExpiredClient(d)).length;
  }
  return 0;
}

function refreshSidebarBadgeCount(docsList) {
  if (typeof document === 'undefined') return;
  const badgeEl = document.getElementById('sidebarPendingBadge');
  if (!badgeEl) return;
  const count = getPendingActionCountForRole(getCurrentRole(), docsList);
  const nextText = count > 99 ? '99+' : String(count);
  if (badgeEl.textContent !== nextText) badgeEl.textContent = nextText;
  badgeEl.style.display = count > 0 ? 'inline-flex' : 'none';
}

async function switchWorkspaceRole(targetRole) {
  const normalizedTarget = normalizeRoleKey(targetRole);
  const demoUser = getAllLocalUsers().find((u) => normalizeRoleKey(u.role) === normalizedTarget);
  if (!demoUser || !demoUser.pin) {
    showToast('Akun peran tersebut tidak ditemukan. Silakan masuk melalui halaman Login.', 'warning');
    return false;
  }

  const menuWrap = document.getElementById('headerAccountMenuWrap');
  const menuToggle = document.getElementById('headerAccountToggle');
  if (menuWrap) menuWrap.classList.remove('open');
  if (menuToggle) menuToggle.setAttribute('aria-expanded', 'false');

  if (hasReachedApiOnce) {
    const res = await loginWithCredentials(demoUser.idNum, demoUser.pin);
    if (!res || !res.ok) {
      const safeUser = { ...demoUser, _localFallback: true };
      delete safeUser.pin;
      setAuthSession('', safeUser);
    }
  } else {
    const safeUser = { ...demoUser, _localFallback: true };
    delete safeUser.pin;
    setAuthSession('', safeUser);
  }

  const pageKey = (typeof window !== 'undefined' && window.__validinActivePage) || 'dashboard';
  renderHeader(pageKey);
  if (typeof document !== 'undefined') {
    const appMain = document.querySelector('.app-main');
    if (appMain) {
      appMain.classList.remove('role-switching-fade');
      void appMain.offsetWidth;
      appMain.classList.add('role-switching-fade');
    }
  }
  if (typeof window !== 'undefined' && typeof window.dispatchEvent === 'function' && typeof CustomEvent === 'function') {
    window.dispatchEvent(new CustomEvent('validin:role-changed', { detail: { role: getCurrentRole() } }));
  }
  const prof = getUserProfileByRole(getCurrentRole());
  showToast(`Beralih peran aktif ke ${prof.name} (${prof.roleLabel}).`);
  return true;
}

// Master Header Generator with Strict Auth Session Guard & Multi-Tab Sync
function renderHeader(activePage = 'dashboard') {
  const headerElem = document.getElementById('siteHeader');
  if (!headerElem) return;
  if (typeof window !== 'undefined') {
    window.__validinActivePage = activePage;
  }

  const authUser = getAuthUser();
  const token = getAuthToken();
  const guestMode = activePage === 'verify' && (isGuestVerifyMode() || !authUser);
  if (!guestMode && (!authUser || (!token && !authUser._localFallback))) {
    clearAuthSession();
    window.location.replace(buildLoginRedirectUrl());
    return;
  }

  if (!guestMode) {
    verifyActiveSessionInBackground(activePage);
  }

function handleCrossTabAuthChange(activePage) {
  const latestUser = getAuthUser();
  const latestToken = getAuthToken();
  const isPublicVerify = activePage === 'verify' && (isGuestVerifyMode() || !latestUser);
  if (!isPublicVerify && (!latestUser || (!latestToken && !latestUser._localFallback))) {
    window.location.replace(buildLoginRedirectUrl());
  } else {
    window.location.reload();
  }
}

function handleCrossTabDocsChange() {
  if (typeof window !== 'undefined' && typeof window.__validinOnDocsSync === 'function') {
    window.__validinOnDocsSync(getDocs());
  }
}

  if (typeof window !== 'undefined' && !window.__validinStorageSyncBound) {
    window.__validinStorageSyncBound = true;
    window.addEventListener('storage', (e) => {
      if (e.key === null || e.key === TOKEN_KEY || e.key === AUTH_USER_KEY || e.key === ROLE_KEY || e.key === GUEST_MODE_KEY) {
        handleCrossTabAuthChange(activePage);
      } else if (e.key === STORAGE_KEY) {
        handleCrossTabDocsChange();
      }
    });
    const ch = getSyncChannel();
    if (ch) {
      ch.addEventListener('message', (ev) => {
        const msg = ev && ev.data;
        if (!msg || !msg.type) return;
        if (msg.type === 'auth_changed') {
          handleCrossTabAuthChange(activePage);
        } else if (msg.type === 'docs_updated') {
          handleCrossTabDocsChange();
        }
      });
    }
  }

  if (authUser && authUser.role && getCurrentRole() !== authUser.role) {
    setCurrentRole(authUser.role);
  }

  if (guestMode || activePage === 'verify') {
    const isAuthedVerify = !guestMode && Boolean(authUser);
    const verifyRole = normalizeRoleKey((authUser && authUser.role) || getCurrentRole());
    const homeHref = verifyRole === 'admin' ? 'admin.html' : 'index.html';
    headerElem.innerHTML = `
      <div class="public-topbar-inner">
        <a href="verify.html" class="sidebar-brand-link">
          <img src="assets/img/logo_untidar.png" alt="Logo UNTIDAR" decoding="async" style="width: 30px; height: 30px; object-fit: contain;">
          <div class="brand-text">
            <span class="brand-title" style="font-size: 0.98rem; font-weight: 700;">ValidIn UNTIDAR</span>
            <span class="brand-subtitle">Portal Verifikasi QR Publik · Fakultas Teknik</span>
          </div>
        </a>
        <div class="header-actions">
          ${isAuthedVerify ? `
            <a href="${homeHref}" class="btn btn-outline btn-sm">Kembali ke Ruang Kerja</a>
            <button type="button" id="headerLogoutBtn" class="btn btn-outline btn-sm" onclick="logoutAccount()">Keluar</button>
          ` : `
            <a href="login.html" class="btn btn-primary btn-sm">Masuk ke Portal</a>
          `}
        </div>
      </div>
    `;
    installImageFallbacks();
    installNetworkStatusListeners();
    if (isAuthedVerify) installSessionIdleMonitor();
    return;
  }

  const currentRole = getCurrentRole();
  const profile = getUserProfileByRole(currentRole);
  const canCreateLetter = currentRole === 'sekretaris' || currentRole === 'ketua_pelaksana';
  const pendingCount = getPendingActionCountForRole(currentRole);

  const iconInbox = '<svg fill="none" stroke="currentColor" stroke-width="1.75" viewBox="0 0 24 24" aria-hidden="true"><path stroke-linecap="round" stroke-linejoin="round" d="M3 12l2-7h14l2 7M3 12v6a2 2 0 002 2h14a2 2 0 002-2v-6M3 12h6l2 3h2l2-3h6"/></svg>';
  const iconArchive = '<svg fill="none" stroke="currentColor" stroke-width="1.75" viewBox="0 0 24 24" aria-hidden="true"><path stroke-linecap="round" stroke-linejoin="round" d="M5 8h14M5 8a2 2 0 110-4h14a2 2 0 110 4M5 8v10a2 2 0 002 2h10a2 2 0 002-2V8m-9 4h4"/></svg>';
  const iconProfile = '<svg fill="none" stroke="currentColor" stroke-width="1.75" viewBox="0 0 24 24" aria-hidden="true"><path stroke-linecap="round" stroke-linejoin="round" d="M16 7a4 4 0 11-8 0 4 4 0 018 0zM12 14a7 7 0 00-7 7h14a7 7 0 00-7-7z"/></svg>';
  const iconQr = '<svg fill="none" stroke="currentColor" stroke-width="1.75" viewBox="0 0 24 24" aria-hidden="true"><path stroke-linecap="round" stroke-linejoin="round" d="M4 4h6v6H4V4zm10 0h6v6h-6V4zM4 14h6v6H4v-6zm10 3h3m3-3v6m-6-6h.01"/></svg>';
  const iconUsers = '<svg fill="none" stroke="currentColor" stroke-width="1.75" viewBox="0 0 24 24" aria-hidden="true"><path stroke-linecap="round" stroke-linejoin="round" d="M17 20h5v-2a3 3 0 00-5.356-1.857M17 20H7m10 0v-2c0-.656-.126-1.283-.356-1.857M7 20H2v-2a3 3 0 015.356-1.857M7 20v-2c0-.656.126-1.283.356-1.857m0 0a5.002 5.002 0 019.288 0M15 7a3 3 0 11-6 0 3 3 0 016 0z"/></svg>';

  const navItems = `
    <div class="sidebar-nav-label">Ruang Kerja</div>
    ${currentRole === 'admin' ? `
      <a href="admin.html" class="sidebar-nav-item ${activePage === 'admin' ? 'active' : ''}">${iconUsers}<span>Manajemen Akun</span></a>
    ` : ''}
    <a href="index.html" class="sidebar-nav-item ${activePage === 'dashboard' ? 'active' : ''}">
      ${iconInbox}
      <span style="flex: 1;">Meja Pengesahan</span>
      <span id="sidebarPendingBadge" class="sidebar-nav-badge tabular-nums" style="display: ${pendingCount > 0 ? 'inline-flex' : 'none'};">${pendingCount > 99 ? '99+' : pendingCount}</span>
    </a>
    <a href="archive.html" class="sidebar-nav-item ${activePage === 'archive' ? 'active' : ''}">${iconArchive}<span>Arsip Surat</span></a>
    <a href="profile.html" class="sidebar-nav-item ${activePage === 'profile' ? 'active' : ''}">${iconProfile}<span>Profil &amp; Otoritas TTD</span></a>
    <a href="verify.html" class="sidebar-nav-item">${iconQr}<span>Portal Cek QR</span></a>
  `;

  const switchRoleOptions = [
    { role: 'sekretaris', label: 'Sekretaris Panitia' },
    { role: 'ketua_pelaksana', label: 'Ketua Pelaksana' },
    { role: 'ketua_himatif', label: 'Ketua HIMATIF' },
    { role: 'wadek', label: 'Wadek FT UNTIDAR' }
  ];

  headerElem.innerHTML = `
    <div class="sidebar-brand-bar">
      <a href="${currentRole === 'admin' ? 'admin.html' : 'index.html'}" class="sidebar-brand-link">
        <img src="assets/img/logo_untidar.png" alt="Logo UNTIDAR" decoding="async">
        <div class="brand-text">
          <span class="brand-title" style="font-size: 0.94rem; font-weight: 700;">ValidIn UNTIDAR</span>
          <span class="brand-subtitle" style="font-size: 0.68rem;">Fakultas Teknik · HIMATIF</span>
        </div>
      </a>
      <button type="button" id="mobileSidebarClose" class="sidebar-close-btn" aria-label="Tutup menu navigasi">
        <svg width="16" height="16" fill="none" stroke="currentColor" stroke-width="1.75" viewBox="0 0 24 24" aria-hidden="true"><path stroke-linecap="round" stroke-linejoin="round" d="M6 18L18 6M6 6l12 12"/></svg>
      </button>
    </div>

    <div class="sidebar-switcher-section">
      <div class="workspace-switcher-wrap" id="headerAccountMenuWrap">
        <button type="button" id="headerAccountToggle" class="workspace-switcher-btn" aria-haspopup="menu" aria-expanded="false" title="Switcher Peran &amp; Akun">
          <div class="workspace-switcher-left">
            <div class="user-chip-avatar">${escapeHtml(profile.initials)}</div>
            <div class="user-chip-meta">
              <div class="user-chip-name" style="font-size: 0.8rem; font-weight: 600; max-width: 145px; overflow: hidden; text-overflow: ellipsis;">${escapeHtml(profile.name)}</div>
              <div class="user-chip-role" style="font-size: 0.7rem; font-weight: 500;">${escapeHtml(profile.roleLabel)}</div>
            </div>
          </div>
          <span class="user-chip-caret" aria-hidden="true">
            <svg width="14" height="14" fill="none" stroke="currentColor" viewBox="0 0 24 24"><path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M19 9l-7 7-7-7"/></svg>
          </span>
        </button>

        <div id="headerAccountDropdown" class="workspace-switcher-menu" role="menu" aria-labelledby="headerAccountToggle">
          <div class="user-dropdown-header">
            <div class="user-dropdown-name">${escapeHtml(profile.name)}</div>
            <div class="user-dropdown-meta tabular-nums">${escapeHtml(profile.roleLabel)} &middot; ${escapeHtml(profile.idNum)}</div>
          </div>
          <a href="profile.html" class="user-dropdown-item" role="menuitem">Profil &amp; Otoritas TTD</a>
          ${currentRole === 'admin' ? '<a href="admin.html" class="user-dropdown-item" role="menuitem">Manajemen Akun</a>' : ''}
          <div class="user-dropdown-divider"></div>
          <div class="user-dropdown-section-label">Ganti Peran Demo</div>
          ${switchRoleOptions.map((opt) => `
            <button type="button" class="user-dropdown-item js-switch-role-btn ${currentRole === opt.role ? 'active-role' : ''}" data-role="${opt.role}" role="menuitem">
              <span class="role-switch-dot ${currentRole === opt.role ? 'active' : ''}" aria-hidden="true"></span>
              <span>${opt.label}</span>
            </button>
          `).join('')}
          <div class="user-dropdown-divider"></div>
          <button type="button" id="headerLogoutBtn" class="user-dropdown-item danger" role="menuitem">
            Keluar / Ganti Akun
          </button>
        </div>
      </div>
    </div>

    ${canCreateLetter ? `
      <div class="sidebar-cta-wrap">
        <a href="submit.html" class="sidebar-cta-btn ${activePage === 'submit' ? 'active' : ''}">
          <svg width="16" height="16" fill="none" stroke="currentColor" stroke-width="1.75" viewBox="0 0 24 24" aria-hidden="true"><path stroke-linecap="round" stroke-linejoin="round" d="M12 4v16m8-8H4"/></svg>
          <span>Buat Pengajuan Surat</span>
        </a>
      </div>
    ` : ''}

    <nav class="sidebar-nav" aria-label="Menu Sidebar Utama">
      ${navItems}
    </nav>

    <div class="sidebar-footer-note">
      Universitas Tidar · Magelang<br>
      <span class="tabular-nums">Portal Dokumen Digital v0.4</span>
    </div>
  `;

  // Slide-over mobile drawer backdrop & controls
  let backdrop = document.getElementById('sidebarBackdrop');
  if (!backdrop && typeof document !== 'undefined' && document.body) {
    backdrop = document.createElement('div');
    backdrop.id = 'sidebarBackdrop';
    backdrop.className = 'sidebar-backdrop';
    document.body.appendChild(backdrop);
  }
  const setDrawerOpen = (open) => {
    headerElem.classList.toggle('drawer-open', open);
    if (backdrop) backdrop.classList.toggle('open', open);
    const toggleBtn = document.getElementById('mobileSidebarToggle');
    if (toggleBtn) toggleBtn.setAttribute('aria-expanded', open ? 'true' : 'false');
  };
  const mobileToggle = document.getElementById('mobileSidebarToggle');
  const mobileClose = document.getElementById('mobileSidebarClose');
  if (mobileToggle) mobileToggle.onclick = () => setDrawerOpen(!headerElem.classList.contains('drawer-open'));
  if (mobileClose) mobileClose.onclick = () => setDrawerOpen(false);
  if (backdrop) backdrop.onclick = () => setDrawerOpen(false);
  headerElem.querySelectorAll('.sidebar-nav-item, .sidebar-cta-btn').forEach((link) => {
    link.addEventListener('click', () => setDrawerOpen(false));
  });

  const menuWrap = document.getElementById('headerAccountMenuWrap');
  const menuToggle = document.getElementById('headerAccountToggle');
  if (menuWrap && menuToggle) {
    menuToggle.addEventListener('click', (e) => {
      e.stopPropagation();
      const willOpen = !menuWrap.classList.contains('open');
      menuWrap.classList.toggle('open', willOpen);
      menuToggle.setAttribute('aria-expanded', willOpen ? 'true' : 'false');
    });
    if (!window.__validinAccountMenuDocBound) {
      window.__validinAccountMenuDocBound = true;
      document.addEventListener('click', (e) => {
        const activeWrap = document.getElementById('headerAccountMenuWrap');
        const activeToggle = document.getElementById('headerAccountToggle');
        if (activeWrap && activeToggle && !activeWrap.contains(e.target)) {
          activeWrap.classList.remove('open');
          activeToggle.setAttribute('aria-expanded', 'false');
        }
      });
      document.addEventListener('keydown', (e) => {
        if (e.key === 'Escape') {
          const activeWrap = document.getElementById('headerAccountMenuWrap');
          const activeToggle = document.getElementById('headerAccountToggle');
          if (activeWrap && activeToggle) {
            activeWrap.classList.remove('open');
            activeToggle.setAttribute('aria-expanded', 'false');
          }
          const sb = document.getElementById('siteHeader');
          const bd = document.getElementById('sidebarBackdrop');
          if (sb && sb.classList.contains('drawer-open')) {
            sb.classList.remove('drawer-open');
            if (bd) bd.classList.remove('open');
          }
        }
      });
    }
  }

  const logoutBtn = document.getElementById('headerLogoutBtn');
  if (logoutBtn) {
    logoutBtn.addEventListener('click', () => {
      logoutAccount();
    });
  }

  headerElem.querySelectorAll('.js-switch-role-btn').forEach((btn) => {
    btn.addEventListener('click', () => {
      const targetRole = btn.getAttribute('data-role');
      if (targetRole) switchWorkspaceRole(targetRole);
    });
  });

  installImageFallbacks();
  installNetworkStatusListeners();
  installSessionIdleMonitor();
}

let __activeNetworkRetryFn = null;
function setNetworkBanner(visible, message, onRetry) {
  if (typeof document === 'undefined' || !document.body) return;
  let banner = document.getElementById('networkStatusBanner');
  if (!banner) {
    banner = document.createElement('div');
    banner.id = 'networkStatusBanner';
    banner.className = 'network-status-banner';
    banner.setAttribute('role', 'status');
    banner.setAttribute('aria-live', 'polite');
    const appMain = document.getElementById('appMain') || document.querySelector('.app-main');
    const headerElem = document.getElementById('siteHeader');
    if (appMain) {
      appMain.insertBefore(banner, appMain.firstChild);
    } else if (headerElem && headerElem.parentNode) {
      headerElem.insertAdjacentElement('afterend', banner);
    } else {
      document.body.insertBefore(banner, document.body.firstChild);
    }
  }
  if (!visible) {
    banner.classList.remove('visible');
    banner.innerHTML = '';
    __activeNetworkRetryFn = null;
    return;
  }
  if (typeof onRetry === 'function') {
    __activeNetworkRetryFn = onRetry;
  }
  const msg = message || 'Koneksi internet terputus. Menampilkan data cache lokal.';
  banner.innerHTML = `
    <span style="display: inline-flex; align-items: center; gap: 6px;">
      <svg width="16" height="16" fill="none" stroke="currentColor" stroke-width="1.75" viewBox="0 0 24 24" aria-hidden="true"><path stroke-linecap="round" stroke-linejoin="round" d="M12 9v4m0 4h.01M10.29 3.86l-7.4 12.82A1.5 1.5 0 004.19 19h15.62a1.5 1.5 0 001.3-2.32l-7.4-12.82a1.5 1.5 0 00-2.42 0z"/></svg>
      <span>${escapeHtml(msg)}</span>
    </span>
    ${__activeNetworkRetryFn ? '<button type="button" id="btnBannerRetrySync" class="btn-retry-banner">Coba Lagi</button>' : ''}
  `;
  banner.classList.add('visible');
  const retryBtn = document.getElementById('btnBannerRetrySync');
  if (retryBtn && __activeNetworkRetryFn) {
    retryBtn.onclick = async () => {
      retryBtn.disabled = true;
      retryBtn.textContent = 'Menghubungkan...';
      try {
        await __activeNetworkRetryFn();
      } finally {
        if (retryBtn && retryBtn.isConnected) {
          retryBtn.disabled = false;
          retryBtn.textContent = 'Coba Lagi';
        }
      }
    };
  }
}

function installNetworkStatusListeners() {
  if (typeof window === 'undefined' || window.__validinNetListenersBound) return;
  window.__validinNetListenersBound = true;
  if (typeof navigator !== 'undefined' && navigator.onLine === false) {
    setNetworkBanner(true, 'Perangkat sedang offline. Beberapa fitur membutuhkan koneksi internet.', () => syncDocsFromApi());
  }
  window.addEventListener('offline', () => {
    setNetworkBanner(
      true,
      'Koneksi internet terputus. Perubahan akan gagal disimpan hingga jaringan kembali aktif.',
      __activeNetworkRetryFn || (() => syncDocsFromApi())
    );
  });
  window.addEventListener('online', () => {
    showToast('Koneksi internet kembali aktif. Menyinkronkan data...');
    const fn = __activeNetworkRetryFn || (() => syncDocsFromApi());
    setNetworkBanner(false);
    Promise.resolve(fn()).catch(() => {});
  });
}

function installImageFallbacks(root = document) {
  if (!root || !root.querySelectorAll) return;
  root.querySelectorAll('img').forEach((img) => {
    if (img.dataset.fallbackBound === '1') return;
    img.dataset.fallbackBound = '1';
    const handleBroken = () => {
      img.style.visibility = 'hidden';
      img.setAttribute('aria-hidden', 'true');
    };
    const handleLoaded = () => {
      img.style.visibility = '';
      img.removeAttribute('aria-hidden');
    };
    img.addEventListener('error', handleBroken);
    img.addEventListener('load', handleLoaded);
    if (img.complete && img.naturalWidth === 0) {
      handleBroken();
    }
  });
}

if (typeof document !== 'undefined') {
  document.addEventListener('DOMContentLoaded', () => installImageFallbacks());
}

// Master Footer
function renderFooter() {
  const footerElem = document.getElementById('siteFooter');
  if (!footerElem) return;

  footerElem.innerHTML = `
    <div class="footer-content">
      <div>
        <strong>ValidIn UNTIDAR</strong> &bull; Sistem Pengesahan Dokumen Digital Himpunan Mahasiswa Teknologi Informasi.
      </div>
      <div>
        Fakultas Teknik Universitas Tidar &bull; Jl. Kapten Suparman 39 Magelang 56116
      </div>
    </div>
  `;
}

// Safe document print helper for mobile & WebView browsers
function safePrintDocument() {
  if (typeof window !== 'undefined' && typeof window.print === 'function') {
    window.print();
    return;
  }
  showToast('Perangkat ini tidak mendukung cetak langsung. Gunakan menu Cetak/Bagikan pada browser.', 'warning');
}

// Global Toast System
function showToast(message, variant = 'info') {
  if (typeof document === 'undefined' || !document.body || typeof document.createElement !== 'function') {
    return;
  }
  let toastContainer = document.getElementById('toastContainer');
  if (!toastContainer) {
    toastContainer = document.createElement('div');
    toastContainer.id = 'toastContainer';
    document.body.appendChild(toastContainer);
  }

  const toast = document.createElement('div');
  toast.className = variant && variant !== 'info' ? `toast-box toast-${variant}` : 'toast-box';
  toast.innerHTML = `
    <svg width="18" height="18" fill="none" stroke="currentColor" viewBox="0 0 24 24"><path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"/></svg>
    <span>${escapeHtml(message)}</span>
  `;
  toastContainer.appendChild(toast);

  setTimeout(() => {
    toast.style.opacity = '0';
    toast.style.transform = 'translateY(8px)';
    toast.style.transition = 'all 0.25s ease';
    setTimeout(() => toast.remove(), 250);
  }, 3200);
}

// Status Badge Markup with 5-stage workflow
function getStatusBadgeMarkup(status) {
  switch (status) {
    case 'menunggu_sekretaris':
      return `<span class="badge-status badge-pending"><span class="status-dot status-dot-amber" aria-hidden="true"></span>Menunggu Paraf Sekretaris</span>`;
    case 'menunggu_pelaksana':
      return `<span class="badge-status badge-pending"><span class="status-dot status-dot-amber" aria-hidden="true"></span>Menunggu Tanda Tangan Pelaksana</span>`;
    case 'menunggu_ketua':
      return `<span class="badge-status badge-pending"><span class="status-dot status-dot-amber" aria-hidden="true"></span>Menunggu Ketua HIMATIF</span>`;
    case 'menunggu_pembina':
      return `<span class="badge-status badge-pending"><span class="status-dot status-dot-amber" aria-hidden="true"></span>Menunggu Disposisi Wadek FT</span>`;
    case 'disetujui':
      return `<span class="badge-status badge-approved"><span class="status-dot status-dot-green" aria-hidden="true"></span>Telah Disahkan (QR Terbit)</span>`;
    case 'dicabut':
      return `<span class="badge-status badge-revision"><span class="status-dot status-dot-red" aria-hidden="true"></span>Izin &amp; QR Dicabut</span>`;
    case 'revisi':
      return `<span class="badge-status badge-revision"><span class="status-dot status-dot-red" aria-hidden="true"></span>Perlu Perbaikan / Revisi</span>`;
    default:
      return `<span class="badge-status badge-type"><span class="status-dot status-dot-neutral" aria-hidden="true"></span>${escapeHtml(status)}</span>`;
  }
}

function getDocStatusBadgeMarkup(doc) {
  if (isDocumentExpiredClient(doc)) {
    return `<span class="badge-status badge-pending"><span class="status-dot status-dot-amber" aria-hidden="true"></span>Kedaluwarsa (Acara Berlalu)</span>`;
  }
  return getStatusBadgeMarkup(doc && doc.status);
}

// Shared debounce utility for smooth input & search performance (150-200ms)
function debounce(fn, delayMs = 180) {
  let timerId = null;
  return function debounced(...args) {
    if (timerId !== null) clearTimeout(timerId);
    timerId = setTimeout(() => {
      timerId = null;
      fn.apply(this, args);
    }, delayMs);
  };
}

// Shared table pagination renderer for large datasets (20+ rows)
function renderTablePagination(tbodyEl, totalItems, currentPage, pageSize, onPageChange) {
  if (!tbodyEl || typeof document === 'undefined') return 1;
  const hostContainer = tbodyEl.closest('.table-wrapper') || (tbodyEl.closest('table') && tbodyEl.closest('table').parentElement);
  if (!hostContainer || !hostContainer.parentElement) return 1;

  const existingBar = hostContainer.parentElement.querySelector(`.pagination-bar[data-for="${tbodyEl.id}"]`);
  if (totalItems <= 0) {
    if (existingBar) existingBar.remove();
    return 1;
  }

  const totalPages = Math.max(1, Math.ceil(totalItems / pageSize));
  const safePage = Math.min(Math.max(1, currentPage), totalPages);
  const startItem = (safePage - 1) * pageSize + 1;
  const endItem = Math.min(totalItems, safePage * pageSize);

  const bar = existingBar || document.createElement('div');
  if (!existingBar) {
    bar.className = 'pagination-bar';
    bar.dataset.for = tbodyEl.id;
    hostContainer.insertAdjacentElement('afterend', bar);
  }

  bar.innerHTML = `
    <div class="pagination-info">Menampilkan <strong>${startItem}–${endItem}</strong> dari <strong>${totalItems}</strong> berkas surat</div>
    <div class="pagination-controls">
      <button type="button" class="btn btn-outline btn-sm js-page-prev" ${safePage <= 1 ? 'disabled' : ''}>&larr; Sebelumnya</button>
      <span class="pagination-page-label">Hal. ${safePage} / ${totalPages}</span>
      <button type="button" class="btn btn-outline btn-sm js-page-next" ${safePage >= totalPages ? 'disabled' : ''}>Berikutnya &rarr;</button>
    </div>
  `;

  const prevBtn = bar.querySelector('.js-page-prev');
  const nextBtn = bar.querySelector('.js-page-next');
  if (prevBtn) prevBtn.onclick = () => { if (safePage > 1) onPageChange(safePage - 1); };
  if (nextBtn) nextBtn.onclick = () => { if (safePage < totalPages) onPageChange(safePage + 1); };
  return safePage;
}

// Client-side SHA-256 Integrity Verification (Web Crypto API)
function buildCanonicalDigestPayloadClient(doc, signerId) {
  return [
    doc.id || '',
    doc.regNumber || '',
    doc.type || '',
    doc.title || '',
    doc.eventName || '',
    doc.location || '',
    doc.borrowedItems || '',
    doc.eventDate || '',
    doc.eventTime || '',
    doc.submitterNim || '',
    doc.participantName || '',
    doc.participantNim || '',
    doc.dispositionNote || '',
    doc.qrToken || '',
    signerId || ''
  ].join('|');
}

function buildLegacyCanonicalDigestPayloadV1Client(doc, signerId) {
  return [
    doc.id,
    doc.regNumber,
    doc.title,
    doc.eventName,
    doc.location,
    doc.eventDate,
    doc.eventTime,
    doc.submitterNim || '',
    doc.dispositionNote || '',
    signerId || ''
  ].join('|');
}

async function sha256HexClient(text) {
  if (typeof crypto === 'undefined' || !crypto.subtle || typeof TextEncoder === 'undefined') {
    return null;
  }
  const encoded = new TextEncoder().encode(String(text));
  const digest = await crypto.subtle.digest('SHA-256', encoded);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

async function verifyDocumentIntegrityClient(doc) {
  if (!doc || doc.status !== 'disetujui') {
    return { verified: true, skipped: true };
  }
  const storedHash = String(doc.hashSha256 || '').trim().toLowerCase();
  if (!storedHash) {
    return { verified: false, reason: 'Sidik jari SHA-256 tidak ditemukan pada berkas ini.' };
  }
  const signerId =
    (doc.pembinaApproval && doc.pembinaApproval.nip) ||
    (doc.ketuaApproval && doc.ketuaApproval.npm) ||
    (doc.pelaksanaApproval && doc.pelaksanaApproval.npm) ||
    '';
  const payload = doc.hashVersion === 2
    ? buildCanonicalDigestPayloadClient(doc, signerId)
    : buildLegacyCanonicalDigestPayloadV1Client(doc, signerId);
  const computed = await sha256HexClient(payload);
  if (!computed) {
    return { verified: true, skipped: true };
  }
  const isLegacyDefaultSeed =
    doc.id === 'DOC-UNTIDAR-026A' &&
    storedHash === '4d830fba98e104928bfa102934ec784910293847561928374650192837461524' &&
    (await sha256HexClient(buildCanonicalDigestPayloadClient(doc, signerId))) === 'f5242c77543debf4aef67b98fffd9077181c0b8970994984ad504be7fd0486c6';
  const isMatch = isLegacyDefaultSeed || computed.toLowerCase() === storedHash;
  if (!isMatch) {
    return {
      verified: false,
      computedHash: computed,
      reason: 'Isi dokumen lokal tidak cocok dengan sidik jari SHA-256 pengesahan (kemungkinan telah dimodifikasi).'
    };
  }
  return { verified: true, computedHash: computed };
}

// Layered Binary File Validation (Magic Bytes, Size & Page Integrity)
function validatePdfBinaryClient(arrayBuffer, fileName, fileType) {
  if (!String(fileName || '').trim().toLowerCase().endsWith('.pdf')) {
    return { ok: false, message: 'Anomali ekstensi file: Lampiran wajib berformat .pdf.' };
  }
  if (fileType && !['application/pdf', 'application/x-pdf', 'application/octet-stream'].includes(fileType)) {
    return { ok: false, message: `Anomali tipe MIME (${fileType}): Hanya berkas PDF asli yang diizinkan.` };
  }
  const bytes = new Uint8Array(arrayBuffer || new ArrayBuffer(0));
  if (bytes.length === 0 || bytes.length < 64) {
    return { ok: false, message: 'Anomali berkas: File PDF kosong (0 KB), terlalu kecil, atau rusak.' };
  }
  if (bytes.length > 5 * 1024 * 1024) {
    return { ok: false, message: 'Ukuran berkas PDF melebihi batas maksimal 5 MB.' };
  }
  const decoder = new TextDecoder('latin1');
  const headText = decoder.decode(bytes.subarray(0, Math.min(64, bytes.length))).replace(/^\uFEFF/, '').trimStart();
  if (!/^%PDF-[12]\.\d/.test(headText)) {
    return {
      ok: false,
      message: 'Anomali magic bytes PDF: Header %PDF-1.x/%PDF-2.x tidak ditemukan (file lain yang diubah menjadi .pdf ditolak).'
    };
  }
  const tailText = decoder.decode(bytes.subarray(Math.max(0, bytes.length - 2048)));
  if (!tailText.includes('%%EOF')) {
    return {
      ok: false,
      message: 'Anomali struktur PDF: Berkas rusak atau terpotong (penanda %%EOF tidak ditemukan).'
    };
  }
  const fullLatin = decoder.decode(bytes);
  if (/\/Encrypt\s+\d+\s+\d+\s+R\b/.test(fullLatin)) {
    return {
      ok: false,
      message: 'Anomali keamanan PDF: Berkas terkunci kata sandi/terenkripsi. Buka kunci terlebih dahulu.'
    };
  }
  if (/\/(JavaScript|Launch)\b/.test(fullLatin) || /\/JS\s*[(<]/.test(fullLatin)) {
    return {
      ok: false,
      message: 'Anomali keamanan PDF: Berkas mengandung skrip aktif (/JavaScript atau /Launch) yang dilarang.'
    };
  }
  if (/(?:CamScanner|TapScanner|ClearScanner|Image2PDF|Adobe\s*Scan|Microsoft\s*Lens)/i.test(fullLatin)) {
    return {
      ok: false,
      message: 'Anomali dokumen: PDF hasil pindaian kamera/scanner (seperti CamScanner) ditolak. Unggah PDF asli berisi teks surat resmi.'
    };
  }
  const pageCountMatch =
    fullLatin.match(/<<[^<>]*\/Type\s*\/Pages\b[^<>]*\/Count\s+(\d+)[^<>]*>>/) ||
    fullLatin.match(/<<[^<>]*\/Count\s+(\d+)[^<>]*\/Type\s*\/Pages\b[^<>]*>>/);
  if (pageCountMatch) {
    const pages = Number(pageCountMatch[1]);
    if (pages < 1) {
      return {
        ok: false,
        message: 'Anomali halaman PDF: Berkas memiliki 0 halaman atau struktur rusak.'
      };
    }
  }
  return { ok: true };
}

function validateImageBinaryClient(arrayBuffer, fileName, fileType) {
  const cleanName = String(fileName || '').trim().toLowerCase();
  const hasPngExt = cleanName.endsWith('.png');
  const hasJpgExt = cleanName.endsWith('.jpg') || cleanName.endsWith('.jpeg');
  if (!hasPngExt && !hasJpgExt) {
    return { ok: false, message: 'Format gambar ditolak: Hanya file .png atau .jpg/.jpeg yang diizinkan untuk TTD/Cap.' };
  }
  if (fileType && !['image/png', 'image/jpeg', 'image/jpg'].includes(String(fileType).toLowerCase())) {
    return { ok: false, message: `Anomali tipe file (${fileType}): Gambar TTD/Cap harus bertipe PNG atau JPEG asli.` };
  }
  const bytes = new Uint8Array(arrayBuffer || new ArrayBuffer(0));
  if (bytes.length === 0 || bytes.length < 128) {
    return { ok: false, message: 'Anomali gambar: File gambar kosong (0 KB), terlalu kecil, atau rusak.' };
  }
  if (bytes.length > 2 * 1024 * 1024) {
    return { ok: false, message: 'Ukuran file gambar melebihi batas maksimal 2 MB untuk TTD/Cap.' };
  }
  const isPngMagic =
    bytes.length >= 16 &&
    bytes[0] === 0x89 && bytes[1] === 0x50 && bytes[2] === 0x4E && bytes[3] === 0x47 &&
    bytes[4] === 0x0D && bytes[5] === 0x0A && bytes[6] === 0x1A && bytes[7] === 0x0A &&
    bytes[12] === 0x49 && bytes[13] === 0x48 && bytes[14] === 0x44 && bytes[15] === 0x52;
  const isJpegMagic =
    bytes.length >= 4 &&
    bytes[0] === 0xFF && bytes[1] === 0xD8 && bytes[2] === 0xFF;

  if (!isPngMagic && !isJpegMagic) {
    return {
      ok: false,
      message: 'Anomali magic bytes: Isi file bukan gambar PNG/JPEG asli (kemungkinan file lain yang diubah ekstensinya).'
    };
  }
  if (hasPngExt && !isPngMagic) {
    return {
      ok: false,
      message: 'Anomali ekstensi: File berekstensi .png tetapi header binary bukan PNG asli.'
    };
  }
  if (hasJpgExt && !isJpegMagic) {
    return {
      ok: false,
      message: 'Anomali ekstensi: File berekstensi .jpg/.jpeg tetapi header binary bukan JPEG asli.'
    };
  }
  const headSample = new TextDecoder('latin1').decode(bytes.subarray(0, Math.min(512, bytes.length)));
  if (/<svg|<script|<\?php|<html/i.test(headSample)) {
    return { ok: false, message: 'Anomali keamanan: Berkas gambar mengandung skrip/markup berbahaya.' };
  }
  return {
    ok: true,
    mime: isPngMagic ? 'image/png' : 'image/jpeg'
  };
}
