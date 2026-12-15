// 50 fictional but realistic Indian citizens for the load test. Same list every run (seeded), so a report can be
// repeated. Names are common first-name + surname pairs from across India, not real people. Phone numbers for
// emergency contacts are in the project's own test block (+91 99999 1xxxx) and are never sent an SMS.

const PEOPLE = [
  // [first name, surname, sex, region]
  ["Aarav", "Sharma", "M", "Delhi"], ["Priya", "Iyer", "F", "Chennai"], ["Rohan", "Deshpande", "M", "Pune"],
  ["Ananya", "Banerjee", "F", "Kolkata"], ["Vikram", "Reddy", "M", "Hyderabad"], ["Sneha", "Kulkarni", "F", "Mumbai"],
  ["Arjun", "Nair", "M", "Kochi"], ["Kavya", "Menon", "F", "Thiruvananthapuram"], ["Rahul", "Verma", "M", "Lucknow"],
  ["Pooja", "Patel", "F", "Ahmedabad"], ["Siddharth", "Joshi", "M", "Jaipur"], ["Meera", "Rao", "F", "Bengaluru"],
  ["Karan", "Malhotra", "M", "Chandigarh"], ["Divya", "Pillai", "F", "Kochi"], ["Aditya", "Mishra", "M", "Varanasi"],
  ["Neha", "Gupta", "F", "Delhi"], ["Harsh", "Chauhan", "M", "Indore"], ["Shreya", "Das", "F", "Bhubaneswar"],
  ["Manish", "Yadav", "M", "Patna"], ["Ishita", "Mukherjee", "F", "Kolkata"], ["Suresh", "Gowda", "M", "Mysuru"],
  ["Lakshmi", "Subramanian", "F", "Coimbatore"], ["Amit", "Singh", "M", "Kanpur"], ["Ritu", "Agarwal", "F", "Agra"],
  ["Nikhil", "Pawar", "M", "Nashik"], ["Anjali", "Thakur", "F", "Shimla"], ["Gaurav", "Saxena", "M", "Bhopal"],
  ["Swati", "Jain", "F", "Udaipur"], ["Faisal", "Khan", "M", "Hyderabad"], ["Zoya", "Siddiqui", "F", "Lucknow"],
  ["Harpreet", "Kaur", "F", "Amritsar"], ["Gurpreet", "Singh", "M", "Ludhiana"], ["Joseph", "Fernandes", "M", "Panaji"],
  ["Maria", "D'Souza", "F", "Mangaluru"], ["Deepak", "Choudhary", "M", "Jodhpur"], ["Sunita", "Bhat", "F", "Srinagar"],
  ["Rajesh", "Krishnan", "M", "Madurai"], ["Bhavna", "Shah", "F", "Surat"], ["Pranav", "Hegde", "M", "Udupi"],
  ["Tanvi", "Sawant", "F", "Kolhapur"], ["Abhishek", "Tiwari", "M", "Prayagraj"], ["Nandini", "Bose", "F", "Siliguri"],
  ["Vivek", "Pandey", "M", "Gorakhpur"], ["Ayesha", "Sheikh", "F", "Aurangabad"], ["Sanjay", "Patil", "M", "Sangli"],
  ["Rekha", "Naidu", "F", "Visakhapatnam"], ["Mohit", "Bansal", "M", "Gurugram"], ["Simran", "Arora", "F", "Delhi"],
  ["Ramesh", "Murthy", "M", "Bengaluru"], ["Geeta", "Dubey", "F", "Raipur"],
];

const RELATIVES = {
  M: ["Father", "Mother", "Wife", "Brother", "Sister"],
  F: ["Mother", "Father", "Husband", "Sister", "Brother"],
};
const CONTACT_FIRST = {
  Father: ["Ramesh", "Suresh", "Mahesh", "Prakash", "Ashok", "Vijay", "Mohan", "Rajendra"],
  Mother: ["Sunita", "Kamala", "Usha", "Shobha", "Meena", "Lata", "Asha", "Saroj"],
  Wife: ["Priyanka", "Neha", "Deepika", "Kirti", "Shalini", "Aparna"],
  Husband: ["Rohit", "Anand", "Sandeep", "Varun", "Kunal", "Naveen"],
  Brother: ["Akash", "Rahul", "Ankit", "Saurabh", "Vishal", "Kartik"],
  Sister: ["Pallavi", "Nisha", "Komal", "Shweta", "Aarti", "Megha"],
};

// Blood groups roughly in India's proportions (B+ most common).
const BLOOD = ["B+", "B+", "B+", "O+", "O+", "O+", "A+", "A+", "AB+", "B-", "O-", "A-"];

// A condition and the medicine that usually goes with it.
const CONDITIONS = [
  ["Type 2 diabetes", "Metformin 500 mg"],
  ["Hypertension", "Amlodipine 5 mg"],
  ["Asthma", "Salbutamol inhaler"],
  ["Hypothyroidism", "Levothyroxine 50 mcg"],
  ["Epilepsy", "Levetiracetam 500 mg"],
  ["Coronary artery disease", "Aspirin 75 mg"],
  ["Migraine", "Propranolol 40 mg"],
  ["Chronic kidney disease (stage 2)", "Telmisartan 40 mg"],
  ["Sickle cell trait", ""],
  ["Thalassemia minor", "Folic acid 5 mg"],
];
const ALLERGIES = ["Penicillin", "Sulfa drugs", "Peanuts", "Dust mites", "Ibuprofen", "Shellfish", "Latex", "Aspirin", "Pollen", "Egg"];

const HOSPITAL_KINDS = ["District Hospital", "City Care Hospital", "Government Medical College Hospital", "Lifeline Multispeciality Hospital", "Sunrise Clinic", "Civil Hospital"];

// Small seeded random, so every run makes the same 50 people.
function rng(seed) {
  let s = seed >>> 0;
  return () => {
    s = (s * 1664525 + 1013904223) >>> 0;
    return s / 2 ** 32;
  };
}

const pad = (n) => String(n).padStart(2, "0");
const isoDate = (y, m, d) => `${y}-${pad(m)}-${pad(d)}`;

export function makePerson(index) {
  const [first, surname, sex, city] = PEOPLE[(index - 1) % PEOPLE.length];
  const r = rng(index * 7919);
  const pick = (list) => list[Math.floor(r() * list.length)];

  // Ages 19 to 72.
  const age = 19 + Math.floor(r() * 54);
  const year = 2026 - age;
  const dob = isoDate(year, 1 + Math.floor(r() * 12), 1 + Math.floor(r() * 28));

  // Older people more often have a long-term condition.
  const conditionCount = r() < (age > 45 ? 0.85 : 0.35) ? (r() < 0.3 ? 2 : 1) : 0;
  const conditions = [];
  const medications = [];
  while (conditions.length < conditionCount) {
    const [c, m] = pick(CONDITIONS);
    if (!conditions.includes(c)) {
      conditions.push(c);
      if (m) medications.push(m);
    }
  }
  const allergies = r() < 0.45 ? [pick(ALLERGIES)] : [];
  if (allergies.length && r() < 0.25) {
    const more = pick(ALLERGIES);
    if (!allergies.includes(more)) allergies.push(more);
  }

  const contactCount = r() < 0.6 ? 2 : 1;
  const emergencyContacts = [];
  const usedRelations = new Set();
  for (let c = 0; c < contactCount; c++) {
    let relation = pick(RELATIVES[sex]);
    // Older citizens list a spouse or sibling rather than a parent.
    if (age > 55 && (relation === "Father" || relation === "Mother")) relation = sex === "M" ? "Wife" : "Husband";
    if (usedRelations.has(relation)) continue;
    usedRelations.add(relation);
    const contactSurname = relation === "Wife" || relation === "Husband" || relation === "Father" || relation === "Mother" ? surname : surname;
    emergencyContacts.push({
      name: `${pick(CONTACT_FIRST[relation])} ${contactSurname}`,
      relation,
      phone: `+9199999${String(10000 + index * 10 + c)}`,
    });
  }

  const onTagFields = {
    dob: true,
    sex: r() < 0.5,
    bloodGroup: true,
    allergies: true,
    conditions: r() < 0.3, // most people keep conditions cloud-only
    medications: r() < 0.8,
    organDonor: true,
    emergencyContacts: true,
  };

  const hospital = `${pick(HOSPITAL_KINDS)}, ${city}`;
  const records = makeRecords(r, pick, { year, age, conditions, hospital, city });

  return {
    name: `${first} ${surname}`,
    city,
    profile: {
      name: `${first} ${surname}`,
      dob,
      sex,
      bloodGroup: pick(BLOOD),
      allergies,
      conditions,
      medications,
      organDonor: r() < 0.3,
      emergencyContacts,
      onTagFields,
    },
    records,
  };
}

function makeRecords(r, pick, { year, age, conditions, hospital }) {
  const records = [];
  const when = (fromYear) => {
    const y = Math.max(fromYear, 2015) + Math.floor(r() * (2026 - Math.max(fromYear, 2015)));
    const m = y === 2026 ? 1 + Math.floor(r() * 11) : 1 + Math.floor(r() * 12);
    return isoDate(y, m, 1 + Math.floor(r() * 28));
  };
  // Nearly everyone has COVID-19 vaccination on record.
  if (age >= 18 && r() < 0.85) {
    records.push({ type: "vaccination", title: "COVID-19 vaccine, dose 2 (Covishield)", date: isoDate(2021, 6 + Math.floor(r() * 6), 1 + Math.floor(r() * 28)), hospital: `Primary Health Centre`, notes: "" });
  }
  for (const c of conditions) {
    const diagnosed = when(Math.max(year + 18, 2015));
    records.push({ type: "diagnosis", title: `Diagnosed: ${c}`, date: diagnosed, hospital, notes: "Under regular follow-up." });
    const labs = {
      "Type 2 diabetes": "HbA1c and fasting blood sugar",
      Hypertension: "Lipid profile and ECG",
      Hypothyroidism: "Thyroid function test (TSH)",
      "Chronic kidney disease (stage 2)": "Kidney function test (creatinine, eGFR)",
      "Coronary artery disease": "2D echo and treadmill test",
    };
    if (labs[c]) records.push({ type: "lab", title: labs[c], date: when(Number(diagnosed.slice(0, 4))), hospital, notes: "" });
  }
  const extras = [
    { type: "surgery", title: "Appendectomy (laparoscopic)", notes: "Discharged after 2 days, no complications." },
    { type: "diagnosis", title: "Fracture of the left wrist", notes: "Cast for 6 weeks." },
    { type: "scan", title: "Chest X-ray", notes: "Normal study." },
    { type: "lab", title: "Complete blood count", notes: "Mild anaemia; iron supplements advised." },
    { type: "surgery", title: "Cataract surgery, right eye", notes: "" },
    { type: "prescription", title: "Course of antibiotics for typhoid", notes: "Completed 14 days." },
    { type: "diagnosis", title: "Dengue fever", notes: "Hospitalised 4 days; platelets recovered." },
  ];
  if (r() < 0.6) {
    const e = pick(extras);
    if (!(e.title.startsWith("Cataract") && age < 50)) records.push({ ...e, date: when(year + 10), hospital });
  }
  if (!records.length) records.push({ type: "lab", title: "Annual health check-up", date: when(2024), hospital, notes: "All values within normal range." });
  return records.sort((a, b) => b.date.localeCompare(a.date));
}
