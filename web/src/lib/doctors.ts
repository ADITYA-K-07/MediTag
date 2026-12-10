// Shared by the doctor pages and the admin page.
export interface DoctorApplication {
  name: string;
  registrationNumber: string;
  council: string;
  hospital: string;
  specialty?: string;
  licencePath: string;
  licenceName: string;
  status: "pending" | "verified" | "rejected";
  rejectionReason?: string | null;
  submittedAt?: { toDate(): Date };
  reviewedAt?: { toDate(): Date };
}

/** National Medical Commission and the State Medical Councils that register doctors in India. */
export const COUNCILS = [
  "National Medical Commission (NMC)",
  "Andhra Pradesh Medical Council",
  "Assam Medical Council",
  "Bihar Medical Council",
  "Chhattisgarh Medical Council",
  "Delhi Medical Council",
  "Goa Medical Council",
  "Gujarat Medical Council",
  "Haryana Medical Council",
  "Himachal Pradesh Medical Council",
  "Jammu & Kashmir Medical Council",
  "Jharkhand Medical Council",
  "Karnataka Medical Council",
  "Kerala (Travancore-Cochin) Medical Council",
  "Madhya Pradesh Medical Council",
  "Maharashtra Medical Council",
  "Odisha Council of Medical Registration",
  "Punjab Medical Council",
  "Rajasthan Medical Council",
  "Tamil Nadu Medical Council",
  "Telangana State Medical Council",
  "Uttar Pradesh Medical Council",
  "Uttarakhand Medical Council",
  "West Bengal Medical Council",
  "Other",
];

/** Why POST /api/access said no, in words for the doctor. */
export const ACCESS_DENIALS: Record<string, string> = {
  "doctor-not-verified": "Your account isn't verified yet. Log out and back in if an admin just approved you.",
  "tag-not-found": "This isn't a registered MediTag.",
  "tag-inactive": "This tag has been deactivated by its owner.",
  "tag-mismatch": "This tag's chip doesn't match our records. It may be a copy, or a QR code (QR codes can't give doctor access).",
  "tap-expired": "The tap is too old. Tap the tag again (and check your phone's clock).",
};

/** The tag id from a MediTag link, https://…/e/<tagId>. */
export const tagIdFromUrl = (url?: string) => url?.match(/\/e\/([A-Za-z0-9_-]{16})(?:[?#]|$)/)?.[1] ?? null;

export function ageFrom(dob?: string): number | null {
  if (!dob) return null;
  const b = new Date(`${dob}T00:00:00`);
  const n = new Date();
  let age = n.getFullYear() - b.getFullYear();
  if (n.getMonth() < b.getMonth() || (n.getMonth() === b.getMonth() && n.getDate() < b.getDate())) age--;
  return age >= 0 ? age : null;
}
