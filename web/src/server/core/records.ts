// Medical history entries: medicalRecords/{uid}/entries/{id}. Citizens add their own entries from the
// website (firestore.rules check authorType/authorId); doctors add notes through the API while their
// 24-hour access is active. Shared by the website, the server and the tests.

export const RECORD_TYPES = ['diagnosis', 'surgery', 'lab', 'scan', 'prescription', 'vaccination', 'other', 'note'] as const;
export type RecordType = (typeof RECORD_TYPES)[number];

/** Types a citizen can choose; "note" is for doctors only. */
export const CITIZEN_RECORD_TYPES = RECORD_TYPES.filter((t) => t !== 'note');

export const RECORD_TYPE_LABELS: Record<RecordType, string> = {
  diagnosis: 'Diagnosis',
  surgery: 'Surgery',
  lab: 'Lab report',
  scan: 'Scan / X-ray',
  prescription: 'Prescription',
  vaccination: 'Vaccination',
  other: 'Other',
  note: "Doctor's note",
};

export interface FileRef {
  /** Supabase Storage path, `<uid>/<uuid>-<name>`. Opened through POST /api/files/download. */
  path: string;
  name: string;
  type: string;
  size: number;
}

export interface MedicalEntry {
  type: RecordType;
  title: string;
  /** YYYY-MM-DD */
  date: string;
  hospital?: string;
  notes?: string;
  fileRefs?: FileRef[];
  authorType: 'citizen' | 'doctor';
  authorId: string;
  /** Doctor notes: who wrote it. */
  authorName?: string;
}

export const MAX_FILES_PER_ENTRY = 5;
const DATE = /^\d{4}-\d{2}-\d{2}$/;

/** Problems with an entry, as short sentences for the form. Empty when it can be saved. */
export function entryProblems(e: Pick<MedicalEntry, 'type' | 'title' | 'date' | 'hospital' | 'notes' | 'fileRefs'>, today: string): string[] {
  const problems: string[] = [];
  if (!RECORD_TYPES.includes(e.type)) problems.push('Choose what kind of record this is.');
  if (!e.title.trim()) problems.push('Add a title, e.g. "Appendix removed".');
  if (e.title.length > 80) problems.push('Keep the title under 80 characters.');
  if (!DATE.test(e.date)) problems.push('Add the date.');
  else if (e.date > today) problems.push("The date can't be in the future.");
  if ((e.hospital ?? '').length > 80) problems.push('Keep the hospital name under 80 characters.');
  if ((e.notes ?? '').length > 2000) problems.push('Keep the notes under 2000 characters.');
  if ((e.fileRefs ?? []).length > MAX_FILES_PER_ENTRY) problems.push(`Attach at most ${MAX_FILES_PER_ENTRY} files.`);
  return problems;
}

/** Newest first; entries on the same day keep their order. */
export const byDateDesc = <T extends { date: string }>(a: T, b: T) => (a.date < b.date ? 1 : a.date > b.date ? -1 : 0);
