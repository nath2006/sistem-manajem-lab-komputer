// weekly_schedule: null = legacy uniform timetable; otherwise exactly these five
// day keys, each an array of {type: 'lesson'|'break', start: 'HH:mm', end: 'HH:mm'}.
// Lessons may include a manual positive safe-integer lesson_number; omitted = '-'.
// Breaks must omit lesson_number. No DB migration is needed for this JSON field.
// Empty day = closed. Intervals are half-open, non-overlapping; adjacent lessons
// may be booked together. No automatic sample schedule or duration inference.
export function validateWeeklySchedule(value) {
  if (value == null) return '';
  if (typeof value !== 'object' || Array.isArray(value) || Object.keys(value).length !== DAYS.length || DAYS.some(day => !Array.isArray(value[day]))) return 'Jadwal harus memuat Senin–Jumat.';
  for (const day of DAYS) {
    let end = -1;
    const lessonNumbers = new Set();
    for (const interval of [...value[day]].sort((a,b) => String(a?.start).localeCompare(String(b?.start)))) {
      if (!interval || !['lesson','break'].includes(interval.type) || Object.keys(interval).some(key => !['type','start','end','lesson_number'].includes(key)) || !/^([01]\d|2[0-3]):[0-5]\d$/.test(interval.start) || !/^([01]\d|2[0-3]):[0-5]\d$/.test(interval.end) || minutes(interval.end) <= minutes(interval.start)) return `${day}: interval pelajaran/istirahat tidak valid.`;
      if (Object.hasOwn(interval, 'lesson_number') && (interval.type !== 'lesson' || !Number.isSafeInteger(interval.lesson_number) || interval.lesson_number < 1)) return `${day}: nomor pelajaran harus bilangan bulat positif dan hanya untuk pelajaran.`;
      if (interval.lesson_number != null) {
        if (lessonNumbers.has(interval.lesson_number)) return `${day}: nomor pelajaran ${interval.lesson_number} duplikat. Gunakan nomor berbeda atau kosongkan untuk data lama.`;
        lessonNumbers.add(interval.lesson_number);
      }
      if (minutes(interval.start) < end) return `${day}: interval pelajaran dan istirahat tidak boleh tumpang tindih.`;
      end = minutes(interval.end);
    }
  }
  return '';
}
// Pure draft generation: validation completes before any selected day is replaced.
export function generateScheduleDraft(value, {days, start, end, duration, breaks = [], blocks}) {
  const fail = error => ({error});
  if (blocks != null) {
    if (!Array.isArray(blocks) || !blocks.length || !Array.isArray(breaks)) return fail('Tambahkan minimal satu blok waktu.');
    if (blocks.some(block => !block || typeof block !== 'object' || Array.isArray(block) || typeof block.start !== 'string' || typeof block.end !== 'string' || !Number.isSafeInteger(block.duration) || block.duration < 1)) return fail('Blok waktu tidak valid. Isi mulai, selesai, dan durasi positif.');
    if (breaks.some(pause => !pause || typeof pause !== 'object' || Array.isArray(pause) || typeof pause.start !== 'string' || typeof pause.end !== 'string')) return fail('Daftar istirahat tidak valid.');
    const ordered = [...blocks].sort((a,b) => String(a.start).localeCompare(String(b.start)));
    if (ordered[0].start !== start || ordered.at(-1).end !== end || ordered.some((block,i) => i > 0 && ordered[i-1].end !== block.start)) return fail('Blok harus berurutan tanpa celah dari jam buka hingga jam tutup.');
    if (breaks.some(pause => !ordered.some(block => pause.start >= block.start && pause.end <= block.end))) return fail('Letakkan setiap istirahat utuh di dalam satu blok waktu.');
    const intervals = [];
    let number = 1;
    for (const block of ordered) {
      const result = generateScheduleDraft(null, {days, start:block.start, end:block.end, duration:block.duration, breaks:breaks.filter(pause => pause.start >= block.start && pause.end <= block.end)});
      if (result.error) return result;
      intervals.push(...result.value[days[0]].map(row => row.type === 'lesson' ? {...row,lesson_number:number++} : row));
    }
    return {error:'', value:{...(value ?? Object.fromEntries(DAYS.map(day => [day, []]))), ...Object.fromEntries(days.map(day => [day, intervals.map(row => ({...row}))]))}};
  }
  if (!Array.isArray(days) || !days.length || days.some(day => !DAYS.includes(day))) return fail('Pilih hari Senin–Jumat.');
  if (!/^([01]\d|2[0-3]):[0-5]\d$/.test(start) || !/^([01]\d|2[0-3]):[0-5]\d$/.test(end) || minutes(end) <= minutes(start)) return fail('Jam selesai harus setelah jam mulai (HH:mm).');
  if (!Number.isSafeInteger(duration) || duration < 1) return fail('Durasi harus bilangan bulat positif dalam menit.');
  if (!Array.isArray(breaks)) return fail('Daftar istirahat tidak valid.');
  const pauses = breaks.map(row => ({type:'break', start:row?.start, end:row?.end})).sort((a,b) => String(a.start).localeCompare(String(b.start)));
  const validation = validateWeeklySchedule(Object.fromEntries(DAYS.map(day => [day, pauses])));
  if (validation) return fail(validation);
  if (pauses.some(row => minutes(row.start) < minutes(start) || minutes(row.end) > minutes(end))) return fail('Istirahat harus berada dalam jam operasional.');
  const intervals = [];
  let cursor = minutes(start), number = 1;
  for (const pause of [...pauses, {start:end}]) {
    const boundary = minutes(pause.start);
    if ((boundary - cursor) % duration) return fail(`Rentang ${timeLabel(cursor)}–${pause.start} tidak habis dibagi durasi ${duration} menit. Sesuaikan durasi, jam istirahat, atau jam selesai; draf belum diubah.`);
    while (cursor < boundary) {
      intervals.push({type:'lesson', start:timeLabel(cursor), end:timeLabel(cursor + duration), lesson_number:number++});
      cursor += duration;
    }
    if (pause.end) { intervals.push(pause); cursor = minutes(pause.end); }
  }
  return {error:'', value:{...(value ?? Object.fromEntries(DAYS.map(day => [day, []]))), ...Object.fromEntries(days.map(day => [day, intervals.map(row => ({...row}))]))}};
}
export function scheduleDay(date) {
  if (date instanceof Date) return DAYS[date.getDay()-1];
  if (typeof date !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(date)) return undefined;
  const parsed = new Date(`${date}T12:00:00Z`);
  return Number.isFinite(+parsed) && parsed.toISOString().slice(0,10) === date ? DAYS[parsed.getUTCDay()-1] : undefined;
}
export function validateScheduleTime(from, to, settings = {}, date) {
  if (settings.weekly_schedule != null) {
    const error = validateWeeklySchedule(settings.weekly_schedule);
    if (error) return error;
    const intervals = settings.weekly_schedule[scheduleDay(date)];
    const a = minutes(from), b = minutes(to);
    if (!intervals || !Number.isFinite(a) || !Number.isFinite(b) || b <= a) return 'Tanggal atau jam pengajuan tidak valid (Senin–Jumat).';
    let cursor = a;
    for (const interval of [...intervals].sort((x,y) => x.start.localeCompare(y.start))) {
      if (interval.type === 'lesson' && minutes(interval.start) === cursor && minutes(interval.end) <= b) cursor = minutes(interval.end);
      if (cursor === b) return '';
    }
    return 'Jam harus mengikuti pelajaran yang dikonfigurasi dan tidak boleh melewati istirahat atau waktu tidak tersedia.';
  }
  const start = minutes(settings.schedule_start || '07:00');
  const end = minutes(settings.schedule_end || '17:00');
  const a = minutes(from), b = minutes(to);
  if (!Number.isFinite(a) || !Number.isFinite(b) || b <= a) return 'Jam selesai harus setelah jam mulai dengan format HH:MM.';
  if (a < start || b > end) return 'Jam pengajuan harus berada dalam jam operasional sekolah.';
  const duration = Number(settings.lesson_duration ?? 60);
  if (duration > 0 && ((a-start) % duration !== 0 || (b !== end && (b-start) % duration !== 0))) return `Jam harus sesuai kelipatan ${duration} menit dari jam mulai sekolah.`;
  return '';
}
export const DAYS = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'];
export const minutes = value => {
  const match = /^(\d{2}):([0-5]\d)(?::00)?$/.exec(String(value));
  return match && +match[1] < 24 ? +match[1] * 60 + +match[2] : NaN;
};
export const timeLabel = value => `${String(Math.floor(value / 60)).padStart(2, '0')}:${String(value % 60).padStart(2, '0')}`;
export function buildScheduleGrid(items, monday, settings = {}) {
  const start = minutes(settings.schedule_start || '07:00');
  const end = minutes(settings.schedule_end || '17:00');
  const duration = Number(settings.lesson_duration) || 60;
  const weekly = settings.weekly_schedule != null && !validateWeeklySchedule(settings.weekly_schedule) ? settings.weekly_schedule : null;
  const boundaries = new Set(weekly ? [] : [start, end]);
  if (weekly) for (const intervals of Object.values(weekly)) for (const interval of intervals) { boundaries.add(minutes(interval.start)); boundaries.add(minutes(interval.end)); }
  else for (let t = start; t < end; t += duration) boundaries.add(t);
  const weekEnd = new Date(`${monday}T12:00:00`);
  weekEnd.setDate(weekEnd.getDate() + 4);
  const relevant = items.filter(item => {
    const date = String(item.tanggal).slice(0, 10);
    return date >= monday && new Date(`${date}T12:00:00`) <= weekEnd;
  });
  for (const item of relevant) {
    for (const t of [minutes(item.jam_mulai), minutes(item.jam_selesai)]) {
      if (Number.isFinite(t)) boundaries.add(t);
    }
  }
  const points = [...boundaries].sort((a,b) => a-b);
  const slots = points.slice(0,-1).map(timeLabel);
  const grid = Object.fromEntries(DAYS.map(day => [day, Object.fromEntries(slots.map(slot => [slot,null]))]));
  if (weekly) for (const day of DAYS) for (const slot of slots) {
    const interval = weekly[day].find(item => minutes(item.start) <= minutes(slot) && minutes(item.end) > minutes(slot));
    if (!interval || interval.type === 'break') grid[day][slot] = {isUnavailable:true, isBreak:interval?.type === 'break'};
  }
  for (const item of relevant) {
    const day = DAYS[new Date(`${String(item.tanggal).slice(0,10)}T12:00:00`).getDay()-1];
    if (!day) continue;
    const indices = points.slice(0,-1).map((t,i) => t >= minutes(item.jam_mulai) && t < minutes(item.jam_selesai) ? i : -1).filter(i => i >= 0);
    indices.forEach((index,i) => { grid[day][slots[index]] = i === 0 ? {...item, isStartCell:true, rowspan:indices.length} : {isOccupiedByOther:true}; });
  }
  const rows = slots.map((slot, index) => {
    const periods = Object.fromEntries(DAYS.map(day => [day, weekly?.[day].find(item => item.type === 'lesson' && minutes(item.start) <= minutes(slot) && minutes(item.end) > minutes(slot))]));
    const lessons = Object.values(periods).filter(Boolean);
    const shared = lessons.length > 0 && lessons.every(item => item.lesson_number === lessons[0].lesson_number && item.start === lessons[0].start && item.end === lessons[0].end);
    // Different boundaries use one full period label at its start, not repeated split-row numbers.
    const lessonNumber = shared && lessons[0].start === slot ? String(lessons[0].lesson_number ?? '-') : '-';
    const dayPeriods = Object.fromEntries(DAYS.map(day => {
      const period = periods[day];
      return [day, !shared && period?.start === slot ? `JP ${period.lesson_number ?? '-'} · ${period.start}–${period.end}` : ''];
    }));
    const isBreak = !!weekly && DAYS.some(day => grid[day][slot]?.isBreak) && DAYS.every(day => grid[day][slot]?.isUnavailable);
    return {time: `${slot} - ${timeLabel(points[index+1])}`, lessonNumber: isBreak ? '' : lessonNumber, isBreak, dayPeriods};
  });
  return { grid, slots, rows };
}
