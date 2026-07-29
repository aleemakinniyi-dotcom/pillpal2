const pptxgen = require("pptxgenjs");
const pres = new pptxgen();
pres.layout = "LAYOUT_WIDE"; // 13.3 x 7.5
pres.author = "Akinniyi Aleem Akinrinola";
pres.title = "PillPal Final Year Project Defence";

// Palette taken from the application's own theme
const NAVY = "2C3E50";
const BLUE = "4A90E2";
const MINT = "50C878";
const CORAL = "FF6B6B";
const AMBER = "FFC107";
const LIGHT = "F8F9FA";
const WHITE = "FFFFFF";
const GREY = "9E9E9E";

const HEAD = "Cambria";
const BODY = "Calibri";

const W = 13.33;

// ---------- helpers ----------
function titleBar(slide, text, kicker) {
  if (kicker) {
    slide.addText(kicker.toUpperCase(), {
      x: 0.7, y: 0.42, w: 8, h: 0.28, margin: 0,
      fontFace: BODY, fontSize: 12, bold: true, color: BLUE, charSpacing: 2,
    });
  }
  slide.addText(text, {
    x: 0.7, y: kicker ? 0.72 : 0.55, w: 11.9, h: 0.72, margin: 0,
    fontFace: HEAD, fontSize: 34, bold: true, color: NAVY,
  });
}

function circleNum(slide, n, x, y, color) {
  slide.addShape(pres.ShapeType.ellipse, {
    x, y, w: 0.46, h: 0.46, fill: { color },
  });
  slide.addText(String(n), {
    x, y, w: 0.46, h: 0.46, margin: 0,
    align: "center", valign: "middle",
    fontFace: BODY, fontSize: 15, bold: true, color: WHITE,
  });
}

function card(slide, x, y, w, h, fill) {
  slide.addShape(pres.ShapeType.roundRect, {
    x, y, w, h, rectRadius: 0.08,
    fill: { color: fill || WHITE },
    line: { color: "E4E8EC", width: 1 },
    shadow: { type: "outer", angle: 90, blur: 8, offset: 1, color: "AAB4BE", opacity: 0.25 },
  });
}

// =====================================================
// 1. TITLE
// =====================================================
let s = pres.addSlide();
s.background = { color: NAVY };

s.addShape(pres.ShapeType.ellipse, { x: 10.6, y: -1.5, w: 5.2, h: 5.2, fill: { color: BLUE, transparency: 82 } });
s.addShape(pres.ShapeType.ellipse, { x: 11.9, y: 4.6, w: 3.4, h: 3.4, fill: { color: MINT, transparency: 86 } });

s.addText("FINAL YEAR PROJECT DEFENCE", {
  x: 0.85, y: 0.72, w: 9, h: 0.3, margin: 0,
  fontFace: BODY, fontSize: 12, bold: true, color: MINT, charSpacing: 3,
});

s.addText("Cross Platform Mobile Application for Smart Medication Reminders and Adherence Tracking", {
  x: 0.85, y: 1.25, w: 9.9, h: 2.1, margin: 0,
  fontFace: HEAD, fontSize: 33, bold: true, color: WHITE, lineSpacing: 40,
});

s.addShape(pres.ShapeType.rect, { x: 0.85, y: 3.62, w: 1.5, h: 0.035, fill: { color: MINT } });

s.addText("AKINNIYI ALEEM AKINRINOLA", {
  x: 0.85, y: 3.95, w: 8, h: 0.36, margin: 0,
  fontFace: BODY, fontSize: 19, bold: true, color: WHITE,
});
s.addText("Matric No: 2021005229", {
  x: 0.85, y: 4.35, w: 8, h: 0.3, margin: 0,
  fontFace: BODY, fontSize: 14, color: "BFD3E6",
});

s.addText("Department of Information System,\nLadoke Akintola University of Technology", {
  x: 0.85, y: 4.85, w: 8, h: 0.72, margin: 0,
  fontFace: BODY, fontSize: 13, color: "BFD3E6", lineSpacing: 19,
});

s.addText([
  { text: "Supervisor:  ", options: { color: GREY } },
  { text: "Prof. J. O. Emuoyibofarhe", options: { color: WHITE, bold: true } },
], { x: 0.85, y: 5.85, w: 6, h: 0.28, margin: 0, fontFace: BODY, fontSize: 13 });

s.addText([
  { text: "Head of Department:  ", options: { color: GREY } },
  { text: "Prof. O. T. Adedeji", options: { color: WHITE, bold: true } },
], { x: 0.85, y: 6.2, w: 6, h: 0.28, margin: 0, fontFace: BODY, fontSize: 13 });

s.addNotes("Good morning. My name is Akinniyi Aleem Akinrinola, matric number 2021005229. My project is a cross platform mobile application for smart medication reminders and adherence tracking, supervised by Prof. Emuoyibofarhe.");

// =====================================================
// 2. PROJECT OVERVIEW
// =====================================================
s = pres.addSlide();
s.background = { color: LIGHT };
titleBar(s, "Project Overview");

s.addText("PillPal is a mobile application that helps patients take their medication correctly, and gives their doctor visibility into whether they actually do.", {
  x: 0.7, y: 1.55, w: 6.5, h: 1.1, margin: 0,
  fontFace: BODY, fontSize: 16, color: "44525F", lineSpacing: 25,
});

const ov = [
  ["Reminds", "Timezone accurate alerts for every dose, working even when the phone is idle or restarted."],
  ["Records", "Every dose taken or missed is logged, building an objective adherence history."],
  ["Analyses", "Adherence rate, streaks and trends are computed and visualised for the patient."],
  ["Connects", "A consenting doctor sees that history, prescribes remotely and receives automatic alerts."],
];
ov.forEach((row, i) => {
  const y = 2.95 + i * 0.95;
  circleNum(s, i + 1, 0.7, y, [BLUE, MINT, AMBER, CORAL][i]);
  s.addText(row[0], { x: 1.32, y: y - 0.03, w: 2, h: 0.3, margin: 0, fontFace: BODY, fontSize: 15, bold: true, color: NAVY });
  s.addText(row[1], { x: 1.32, y: y + 0.26, w: 5.6, h: 0.5, margin: 0, fontFace: BODY, fontSize: 12, color: "6B7A88" });
});

card(s, 7.7, 1.55, 4.9, 5.1);
s.addText("AT A GLANCE", { x: 8.05, y: 1.85, w: 4, h: 0.28, margin: 0, fontFace: BODY, fontSize: 11, bold: true, color: BLUE, charSpacing: 2 });

const stats = [
  ["2", "user roles: patient and doctor"],
  ["7", "cloud tables, all access controlled"],
  ["29", "Dart source files"],
  ["4", "automatic clinical alert types"],
];
stats.forEach((st, i) => {
  const y = 2.3 + i * 1.05;
  s.addText(st[0], { x: 8.05, y, w: 1.15, h: 0.75, margin: 0, fontFace: HEAD, fontSize: 40, bold: true, color: NAVY });
  s.addText(st[1], { x: 9.2, y: y + 0.22, w: 3.2, h: 0.5, margin: 0, fontFace: BODY, fontSize: 12, color: "6B7A88" });
});

s.addNotes("PillPal does four things: it reminds, it records, it analyses, and in version two it connects the patient to their doctor. The application is built around eight database tables, every one of which enforces access control at the database level rather than in the app.");

// =====================================================
// 3. INTRODUCTION
// =====================================================
s = pres.addSlide();
s.background = { color: WHITE };
titleBar(s, "Introduction");

card(s, 0.7, 1.6, 5.3, 2.1, NAVY);
s.addText("50%", { x: 1.05, y: 1.85, w: 2, h: 0.95, margin: 0, fontFace: HEAD, fontSize: 54, bold: true, color: MINT });
s.addText("of patients with chronic conditions do not take medication as prescribed", {
  x: 1.05, y: 2.8, w: 4.6, h: 0.7, margin: 0, fontFace: BODY, fontSize: 13, color: "C9D6E2",
});

const intro = [
  ["The behaviour", "Non adherence is rarely deliberate. It is forgetting, confusion over complex schedules, and running out of supply unnoticed."],
  ["The blind spot", "Between appointments a clinician has no reliable picture of whether treatment is being followed."],
  ["The opportunity", "A phone is already in the patient's pocket. It can remind, record, and report."],
];
intro.forEach((row, i) => {
  const y = 4.0 + i * 1.0;
  s.addShape(pres.ShapeType.ellipse, { x: 0.7, y: y + 0.06, w: 0.16, h: 0.16, fill: { color: [BLUE, AMBER, MINT][i] } });
  s.addText(row[0], { x: 1.05, y, w: 4.9, h: 0.28, margin: 0, fontFace: BODY, fontSize: 14, bold: true, color: NAVY });
  s.addText(row[1], { x: 1.05, y: y + 0.28, w: 4.9, h: 0.62, margin: 0, fontFace: BODY, fontSize: 11.5, color: "6B7A88" });
});

card(s, 6.6, 1.6, 6.0, 5.1);
s.addText("WHY MOBILE", { x: 6.95, y: 1.9, w: 4, h: 0.28, margin: 0, fontFace: BODY, fontSize: 11, bold: true, color: BLUE, charSpacing: 2 });
s.addText(
  [
    { text: "Always carried, so a reminder reaches the patient wherever they are", options: { bullet: true, breakLine: true } },
    { text: "Can schedule alerts precisely, even with the screen off", options: { bullet: true, breakLine: true } },
    { text: "Stores data locally, so it works without a network connection", options: { bullet: true, breakLine: true } },
    { text: "Can sync to the cloud when connectivity returns", options: { bullet: true, breakLine: true } },
    { text: "One codebase reaches both Android and iOS users", options: { bullet: true } },
  ],
  { x: 6.95, y: 2.4, w: 5.35, h: 3.9, margin: 0, fontFace: BODY, fontSize: 14, color: "44525F", paraSpaceAfter: 14 }
);

s.addNotes("Roughly half of chronic disease patients do not take medication as prescribed. The causes are mundane: forgetting, confusion, running out. Meanwhile the doctor cannot see any of it until the next appointment. A mobile phone is uniquely placed to close that gap.");

// =====================================================
// 4. PROBLEM STATEMENT
// =====================================================
s = pres.addSlide();
s.background = { color: LIGHT };
titleBar(s, "Problem Statement");

s.addText("Existing approaches fail patients and clinicians in four distinct ways.", {
  x: 0.7, y: 1.5, w: 9, h: 0.35, margin: 0, fontFace: BODY, fontSize: 15, color: "6B7A88",
});

const probs = [
  ["Passive tools", "Pill organisers and paper schedules cannot remind anyone. They rely entirely on the patient remembering to look.", CORAL],
  ["Generic apps", "Calendar reminders are not built for medication. They track no doses, no supply, and no adherence.", AMBER],
  ["No clinical visibility", "A prescriber learns about a lapse only when the condition worsens or the patient volunteers it.", BLUE],
  ["Supply runs out silently", "Nothing warns either party that a patient is down to their last few doses.", MINT],
];
probs.forEach((p, i) => {
  const x = 0.7 + (i % 2) * 6.2;
  const y = 2.15 + Math.floor(i / 2) * 2.35;
  card(s, x, y, 5.75, 2.0);
  s.addShape(pres.ShapeType.ellipse, { x: x + 0.35, y: y + 0.35, w: 0.5, h: 0.5, fill: { color: p[2] } });
  s.addText(String(i + 1), { x: x + 0.35, y: y + 0.35, w: 0.5, h: 0.5, margin: 0, align: "center", valign: "middle", fontFace: BODY, fontSize: 16, bold: true, color: WHITE });
  s.addText(p[0], { x: x + 1.05, y: y + 0.38, w: 4.4, h: 0.35, margin: 0, fontFace: BODY, fontSize: 16, bold: true, color: NAVY });
  s.addText(p[1], { x: x + 1.05, y: y + 0.8, w: 4.4, h: 1.0, margin: 0, fontFace: BODY, fontSize: 12, color: "6B7A88", lineSpacing: 17 });
});

s.addNotes("Four failures. Passive tools cannot remind. Generic calendar apps track nothing useful. Clinicians have no visibility between appointments. And nobody is warned when supply runs low.");

// =====================================================
// 5. AIM AND OBJECTIVES
// =====================================================
s = pres.addSlide();
s.background = { color: WHITE };
titleBar(s, "Aim and Objectives");

card(s, 0.7, 1.55, 11.9, 1.15, NAVY);
s.addText("AIM", { x: 1.05, y: 1.78, w: 1, h: 0.26, margin: 0, fontFace: BODY, fontSize: 11, bold: true, color: MINT, charSpacing: 2 });
s.addText("To design and develop a cross platform mobile application that improves medication adherence through intelligent reminders, data driven tracking, and structured coordination between patients and their clinicians.", {
  x: 1.05, y: 2.06, w: 11.2, h: 0.5, margin: 0, fontFace: BODY, fontSize: 14, color: WHITE,
});

const objs = [
  "Implement secure authentication with email verification and role selection",
  "Enable patients to manage medications with customisable reminder schedules",
  "Deliver timezone accurate notifications that survive device restarts",
  "Compute and visualise daily, weekly and monthly adherence",
  "Store data locally first, with cloud synchronisation and backup",
  "Establish consent based doctor and patient connections",
  "Allow clinicians to prescribe, pause and discontinue remotely",
  "Generate automatic alerts for low stock and repeated missed doses",
  "Enforce every access rule at the database layer, not in the client",
];
objs.forEach((o, i) => {
  const x = 0.7 + (i % 3) * 4.07;
  const y = 3.1 + Math.floor(i / 3) * 1.32;
  circleNum(s, i + 1, x, y, i % 3 === 0 ? BLUE : i % 3 === 1 ? MINT : AMBER);
  s.addText(o, { x: x + 0.6, y: y - 0.05, w: 3.3, h: 1.0, margin: 0, fontFace: BODY, fontSize: 12, color: "44525F", lineSpacing: 16 });
});

s.addNotes("The aim is on screen. Nine objectives support it, running from authentication and reminders through to the coordination layer and, importantly, objective nine: enforcing access rules in the database rather than trusting the client.");

// =====================================================
// 6. RESEARCH METHODOLOGY
// =====================================================
s = pres.addSlide();
s.background = { color: LIGHT };
titleBar(s, "Research Methodology");

s.addText("DEVELOPMENT APPROACH", { x: 0.7, y: 1.5, w: 6, h: 0.28, margin: 0, fontFace: BODY, fontSize: 11, bold: true, color: BLUE, charSpacing: 2 });

const steps = ["Requirements\nAnalysis", "System\nDesign", "Iterative\nDevelopment", "Testing and\nAudit", "Deployment\nand Handover"];
steps.forEach((st, i) => {
  const x = 0.7 + i * 2.44;
  s.addShape(pres.ShapeType.roundRect, {
    x, y: 1.95, w: 2.2, h: 1.15, rectRadius: 0.1,
    fill: { color: i < 4 ? WHITE : MINT },
    line: { color: i < 4 ? "D8E0E8" : MINT, width: 1 },
  });
  s.addText(st, {
    x, y: 1.95, w: 2.2, h: 1.15, margin: 0, align: "center", valign: "middle",
    fontFace: BODY, fontSize: 12.5, bold: true, color: i < 4 ? NAVY : WHITE, lineSpacing: 16,
  });
  if (i < 4) {
    s.addText(">", { x: x + 2.2, y: 1.95, w: 0.24, h: 1.15, margin: 0, align: "center", valign: "middle", fontFace: BODY, fontSize: 16, bold: true, color: GREY });
  }
});

s.addText("DEVELOPMENT TOOLS", { x: 0.7, y: 3.45, w: 6, h: 0.28, margin: 0, fontFace: BODY, fontSize: 11, bold: true, color: BLUE, charSpacing: 2 });

const tools = [
  ["Flutter and Dart", "Cross platform UI framework"],
  ["Supabase", "PostgreSQL, authentication, storage"],
  ["SQLite (sqflite)", "Local first device database"],
  ["Android Studio", "Development and emulation"],
  ["Git and GitHub", "Version control"],
  ["GitHub Actions", "Automated schema deployment"],
];
tools.forEach((t, i) => {
  const x = 0.7 + (i % 3) * 4.07;
  const y = 3.95 + Math.floor(i / 3) * 1.35;
  card(s, x, y, 3.8, 1.1);
  s.addShape(pres.ShapeType.ellipse, { x: x + 0.28, y: y + 0.34, w: 0.42, h: 0.42, fill: { color: [BLUE, MINT, AMBER, CORAL, BLUE, MINT][i] } });
  s.addText(t[0], { x: x + 0.88, y: y + 0.25, w: 2.8, h: 0.3, margin: 0, fontFace: BODY, fontSize: 13.5, bold: true, color: NAVY });
  s.addText(t[1], { x: x + 0.88, y: y + 0.58, w: 2.8, h: 0.35, margin: 0, fontFace: BODY, fontSize: 10.5, color: "6B7A88" });
});

s.addNotes("Development followed an iterative approach. Each cycle produced working software that was tested before the next feature began. The tools are listed below: Flutter for the app, Supabase for the backend, SQLite for local storage, and GitHub Actions to deploy database changes automatically.");

// =====================================================
// 7. SYSTEM ARCHITECTURE
// =====================================================
s = pres.addSlide();
s.background = { color: WHITE };
titleBar(s, "System Architecture");

s.addText("A local first design: the device is the source of truth, the cloud provides backup and coordination.", {
  x: 0.7, y: 1.5, w: 11, h: 0.32, margin: 0, fontFace: BODY, fontSize: 14, color: "6B7A88",
});

const layers = [
  ["PRESENTATION LAYER", "Patient screens  ·  Doctor dashboard  ·  Authentication flow  ·  Settings", BLUE],
  ["APPLICATION LAYER", "AuthService  ·  DatabaseService  ·  NotificationService  ·  DoctorPatientService", MINT],
  ["DATA LAYER", "SQLite local store  ·  Supabase PostgreSQL protected by Row Level Security", NAVY],
];
layers.forEach((l, i) => {
  const y = 2.1 + i * 1.62;
  s.addShape(pres.ShapeType.roundRect, {
    x: 0.7, y, w: 8.4, h: 1.2, rectRadius: 0.08,
    fill: { color: i === 2 ? NAVY : WHITE },
    line: { color: i === 2 ? NAVY : "D8E0E8", width: 1.5 },
  });
  s.addShape(pres.ShapeType.ellipse, { x: 1.05, y: y + 0.38, w: 0.44, h: 0.44, fill: { color: l[2] } });
  s.addText(l[0], { x: 1.68, y: y + 0.26, w: 6.5, h: 0.32, margin: 0, fontFace: BODY, fontSize: 14, bold: true, color: i === 2 ? WHITE : NAVY, charSpacing: 1 });
  s.addText(l[1], { x: 1.68, y: y + 0.62, w: 7.1, h: 0.4, margin: 0, fontFace: BODY, fontSize: 11, color: i === 2 ? "C9D6E2" : "6B7A88" });
  if (i < 2) {
    s.addText("v", { x: 4.6, y: y + 1.2, w: 0.5, h: 0.42, margin: 0, align: "center", fontFace: BODY, fontSize: 14, bold: true, color: GREY });
  }
});

card(s, 9.5, 2.1, 3.1, 4.72, LIGHT);
s.addText("KEY PRINCIPLE", { x: 9.8, y: 2.4, w: 2.6, h: 0.26, margin: 0, fontFace: BODY, fontSize: 10.5, bold: true, color: BLUE, charSpacing: 1.5 });
s.addText("Authorisation lives in the database, not the app.", {
  x: 9.8, y: 2.75, w: 2.55, h: 0.8, margin: 0, fontFace: HEAD, fontSize: 17, bold: true, color: NAVY, lineSpacing: 22,
});
s.addText("Every table uses Row Level Security. A doctor can read a patient's records only where an active connection exists, and PostgreSQL checks this on every single query.\n\nThe client is therefore untrusted by design, which is the correct assumption for medical data.", {
  x: 9.8, y: 3.7, w: 2.55, h: 2.9, margin: 0, fontFace: BODY, fontSize: 11, color: "6B7A88", lineSpacing: 16,
});

s.addNotes("Three layers. Presentation, application services, and data. The data layer is split: SQLite on the device is the source of truth so the app works offline, while Supabase provides backup and the channel between doctor and patient. The key principle is on the right: authorisation is enforced by PostgreSQL, not by the app, so it cannot be bypassed.");

// =====================================================
// 8. IMPLEMENTATION: PATIENT
// =====================================================
s = pres.addSlide();
s.background = { color: LIGHT };
titleBar(s, "Implemented Features: The Patient", "Practical Implementation");

const pf = [
  ["Medication management", "Add, edit, pause or complete a medication with dosage, type, schedule, supply count and an optional prescription photograph."],
  ["Intelligent reminders", "Daily, weekly and every other day schedules honoured correctly, with a choice of standard notification or a full screen alarm that wakes the device."],
  ["One tap dose logging", "Mark a dose taken from the home screen or directly from the notification, with an undo action."],
  ["Adherence analytics", "Rolling seven and thirty day adherence rates, a consecutive day streak, a history calendar and a weekly trend chart."],
  ["Appointments", "Scheduled with automatic reminders twenty four hours and one hour beforehand."],
  ["Offline operation and backup", "Everything works without a network. A full JSON export is retained in the cloud for recovery."],
];
pf.forEach((f, i) => {
  const x = 0.7 + (i % 2) * 6.2;
  const y = 1.85 + Math.floor(i / 2) * 1.68;
  s.addShape(pres.ShapeType.ellipse, { x, y: y + 0.02, w: 0.44, h: 0.44, fill: { color: [BLUE, MINT, AMBER, CORAL, BLUE, MINT][i] } });
  s.addText(String(i + 1), { x, y: y + 0.02, w: 0.44, h: 0.44, margin: 0, align: "center", valign: "middle", fontFace: BODY, fontSize: 14, bold: true, color: WHITE });
  s.addText(f[0], { x: x + 0.62, y, w: 5.0, h: 0.32, margin: 0, fontFace: BODY, fontSize: 15, bold: true, color: NAVY });
  s.addText(f[1], { x: x + 0.62, y: y + 0.36, w: 5.1, h: 1.1, margin: 0, fontFace: BODY, fontSize: 11.5, color: "6B7A88", lineSpacing: 16 });
});

s.addNotes("On the patient side: full medication management, reminders that respect the schedule type, one tap logging, adherence analytics, appointments, and complete offline operation with cloud backup.");

// =====================================================
// 9. IMPLEMENTATION: DOCTOR AND PATIENT
// =====================================================
s = pres.addSlide();
s.background = { color: WHITE };
titleBar(s, "Implemented Features: Care Coordination", "Practical Implementation");

s.addText("Version 2.0 extends PillPal from a personal tool into a two sided clinical system.", {
  x: 0.7, y: 1.55, w: 11, h: 0.32, margin: 0, fontFace: BODY, fontSize: 14, color: "6B7A88",
});

const flow = [
  ["Connect", "Either party requests, the other approves. Patients search doctors by name; doctors find patients only by exact username.", BLUE],
  ["Monitor", "The doctor sees the patient's medications, remaining supply, medical information and adherence statistics.", MINT],
  ["Intervene", "Prescribe a new medication, or pause, resume and discontinue an existing one. The patient's reminders update automatically.", AMBER],
  ["Respond", "Automatic alerts for low stock and missed doses, plus refill requests the doctor approves or denies.", CORAL],
];
flow.forEach((f, i) => {
  const x = 0.7 + i * 3.07;
  card(s, x, 2.15, 2.85, 3.0);
  s.addShape(pres.ShapeType.ellipse, { x: x + 0.28, y: 2.45, w: 0.56, h: 0.56, fill: { color: f[2] } });
  s.addText(String(i + 1), { x: x + 0.28, y: 2.45, w: 0.56, h: 0.56, margin: 0, align: "center", valign: "middle", fontFace: BODY, fontSize: 17, bold: true, color: WHITE });
  s.addText(f[0], { x: x + 0.28, y: 3.2, w: 2.3, h: 0.35, margin: 0, fontFace: HEAD, fontSize: 19, bold: true, color: NAVY });
  s.addText(f[1], { x: x + 0.28, y: 3.65, w: 2.3, h: 1.35, margin: 0, fontFace: BODY, fontSize: 11, color: "6B7A88", lineSpacing: 15 });
});

card(s, 0.7, 5.45, 11.9, 1.35, NAVY);
s.addText("EMERGENCY ALERT", { x: 1.05, y: 5.68, w: 3, h: 0.26, margin: 0, fontFace: BODY, fontSize: 10.5, bold: true, color: CORAL, charSpacing: 2 });
s.addText("A patient in distress raises an alert that reaches every connected clinician instantly, carrying their emergency contact name and telephone number. It is documented as an adjunct to, never a replacement for, contacting emergency services.", {
  x: 1.05, y: 5.98, w: 11.2, h: 0.7, margin: 0, fontFace: BODY, fontSize: 12.5, color: "C9D6E2", lineSpacing: 17,
});

s.addNotes("The coordination layer follows four stages: connect, monitor, intervene, respond. Note the asymmetry in stage one, which I will explain on the next slide. At the bottom is the emergency feature, which alerts every connected doctor with the patient's emergency contact details.");

// =====================================================
// 10. SECURITY AND PRIVACY
// =====================================================
s = pres.addSlide();
s.background = { color: LIGHT };
titleBar(s, "Security and Privacy by Design");

card(s, 0.7, 1.6, 5.9, 2.4, WHITE);
s.addText("THE RISK", { x: 1.05, y: 1.88, w: 3, h: 0.26, margin: 0, fontFace: BODY, fontSize: 10.5, bold: true, color: CORAL, charSpacing: 2 });
s.addText("If doctors could search patients freely, anyone could register as a doctor and browse a directory of real patients.", {
  x: 1.05, y: 2.2, w: 5.2, h: 0.85, margin: 0, fontFace: BODY, fontSize: 14.5, bold: true, color: NAVY, lineSpacing: 20,
});
s.addText("The link between a named person and a medical application is itself sensitive data under Nigeria's NDPR, and internationally under GDPR and HIPAA.", {
  x: 1.05, y: 3.12, w: 5.2, h: 0.75, margin: 0, fontFace: BODY, fontSize: 11.5, color: "6B7A88", lineSpacing: 16,
});

card(s, 6.9, 1.6, 5.7, 2.4, WHITE);
s.addText("THE SOLUTION", { x: 7.25, y: 1.88, w: 3, h: 0.26, margin: 0, fontFace: BODY, fontSize: 10.5, bold: true, color: MINT, charSpacing: 2 });
s.addText("Separate browsing from lookup.", {
  x: 7.25, y: 2.2, w: 5.0, h: 0.4, margin: 0, fontFace: BODY, fontSize: 14.5, bold: true, color: NAVY,
});
s.addText("Doctors are semi public professionals, so patients may search them by name. Patients are found only by an exact username they choose to share. No partial matching, one result maximum, and only doctors may call it.", {
  x: 7.25, y: 2.68, w: 5.0, h: 1.2, margin: 0, fontFace: BODY, fontSize: 11.5, color: "6B7A88", lineSpacing: 16,
});

const sec = [
  ["Row Level Security", "Every table. Rules evaluated by PostgreSQL on every query, so a direct API call is restricted exactly as the app is."],
  ["Explicit consent", "No data is shared until the receiving party accepts. Either side may end the connection at any time, revoking access immediately."],
  ["Verified email identity", "Registration requires a one time code delivered by email before an account becomes usable."],
  ["Scoped local storage", "On a shared device, each account's records and notifications are isolated from the others."],
];
sec.forEach((x2, i) => {
  const x = 0.7 + (i % 2) * 6.2;
  const y = 4.35 + Math.floor(i / 2) * 1.3;
  s.addShape(pres.ShapeType.ellipse, { x, y: y + 0.04, w: 0.4, h: 0.4, fill: { color: [BLUE, MINT, AMBER, NAVY][i] } });
  s.addText(x2[0], { x: x + 0.58, y, w: 5.2, h: 0.3, margin: 0, fontFace: BODY, fontSize: 14, bold: true, color: NAVY });
  s.addText(x2[1], { x: x + 0.58, y: y + 0.33, w: 5.2, h: 0.8, margin: 0, fontFace: BODY, fontSize: 11, color: "6B7A88", lineSpacing: 15 });
});

s.addNotes("This is the design decision I am most pleased with. Open patient search would have created a browsable directory of real patients, which is a serious privacy failure. The solution distinguishes browsing from lookup: doctors are searchable because they advertise a practice; patients are findable only by an exact username they choose to disclose. Below that are the four supporting controls.");

// =====================================================
// 11. RESULTS AND FINDINGS
// =====================================================
s = pres.addSlide();
s.background = { color: WHITE };
titleBar(s, "Results and Findings");

const res = [
  ["9", "objectives met in full", BLUE],
  ["10", "database migrations deployed automatically", MINT],
  ["7", "protected cloud tables", AMBER],
  ["3", "release builds, one per processor architecture", CORAL],
];
res.forEach((r, i) => {
  const x = 0.7 + i * 3.07;
  card(s, x, 1.6, 2.85, 1.85);
  s.addText(r[0], { x: x + 0.28, y: 1.82, w: 2.3, h: 0.85, margin: 0, fontFace: HEAD, fontSize: 46, bold: true, color: r[2] });
  s.addText(r[1], { x: x + 0.28, y: 2.68, w: 2.3, h: 0.65, margin: 0, fontFace: BODY, fontSize: 11.5, color: "6B7A88", lineSpacing: 15 });
});

s.addText("KEY OUTCOMES", { x: 0.7, y: 3.75, w: 4, h: 0.28, margin: 0, fontFace: BODY, fontSize: 11, bold: true, color: BLUE, charSpacing: 2 });
s.addText(
  [
    { text: "A working cross platform application was produced from a single codebase and installs successfully on Android devices", options: { bullet: true, breakLine: true } },
    { text: "Reminders fire accurately in the device's own timezone and survive both application closure and device restart", options: { bullet: true, breakLine: true } },
    { text: "The application remains fully usable offline, synchronising automatically once connectivity returns", options: { bullet: true, breakLine: true } },
    { text: "Access control was verified by calling the API directly with real credentials, confirming a doctor cannot reach an unconnected patient's data", options: { bullet: true, breakLine: true } },
    { text: "A structured code audit identified and corrected defects spanning navigation, timezone handling, and data isolation on shared devices", options: { bullet: true, breakLine: true } },
    { text: "Schema changes deploy automatically through continuous integration, making the database reproducible from version control", options: { bullet: true } },
  ],
  { x: 0.7, y: 4.2, w: 11.9, h: 2.6, margin: 0, fontFace: BODY, fontSize: 13, color: "44525F", paraSpaceAfter: 10 }
);

s.addNotes("All twelve objectives were met. Beyond the feature list, three results matter most: reminders are reliably timezone correct and survive restarts; the app is genuinely usable offline; and the access control was verified by attacking it directly through the API rather than only testing the user interface.");

// =====================================================
// 12. CONCLUSION AND RECOMMENDATIONS
// =====================================================
s = pres.addSlide();
s.background = { color: NAVY };

s.addShape(pres.ShapeType.ellipse, { x: 11.2, y: -1.2, w: 4.4, h: 4.4, fill: { color: BLUE, transparency: 85 } });

s.addText("Conclusion and Recommendations", {
  x: 0.7, y: 0.6, w: 11, h: 0.7, margin: 0, fontFace: HEAD, fontSize: 34, bold: true, color: WHITE,
});

s.addText("CONCLUSION", { x: 0.7, y: 1.65, w: 4, h: 0.28, margin: 0, fontFace: BODY, fontSize: 11, bold: true, color: MINT, charSpacing: 2 });
s.addText(
  [
    { text: "Mobile technology can measurably support medication adherence, both by prompting the patient and by restoring the clinician's visibility between appointments", options: { bullet: true, breakLine: true } },
    { text: "Modelling the doctor and patient relationship as an explicit, revocable consent record allows clinical usefulness and patient privacy to coexist", options: { bullet: true, breakLine: true } },
    { text: "Enforcing authorisation inside the database rather than the application produces a system that remains secure even if the client is bypassed", options: { bullet: true, breakLine: true } },
    { text: "A local first architecture keeps the application dependable in exactly the low connectivity conditions where patients most need it", options: { bullet: true } },
  ],
  { x: 0.7, y: 2.1, w: 6.0, h: 3.4, margin: 0, fontFace: BODY, fontSize: 12.5, color: "D3DEE9", paraSpaceAfter: 12 }
);

s.addText("RECOMMENDATIONS", { x: 7.2, y: 1.65, w: 4, h: 0.28, margin: 0, fontFace: BODY, fontSize: 11, bold: true, color: AMBER, charSpacing: 2 });
s.addText(
  [
    { text: "Verify clinician credentials against a medical register before granting the doctor role", options: { bullet: true, breakLine: true } },
    { text: "Add push notification delivery so clinical alerts reach a doctor whose application is closed", options: { bullet: true, breakLine: true } },
    { text: "Encrypt the local database per user for deployment with real patient records", options: { bullet: true, breakLine: true } },
    { text: "Pilot the application with a clinic to measure adherence improvement in practice", options: { bullet: true, breakLine: true } },
    { text: "Extend to caregivers, so a relative can support an elderly patient's routine", options: { bullet: true } },
  ],
  { x: 7.2, y: 2.1, w: 5.4, h: 3.4, margin: 0, fontFace: BODY, fontSize: 12.5, color: "D3DEE9", paraSpaceAfter: 12 }
);

s.addShape(pres.ShapeType.rect, { x: 0.7, y: 6.05, w: 1.5, h: 0.035, fill: { color: MINT } });
s.addText("Thank you. I welcome your questions.", {
  x: 0.7, y: 6.28, w: 8, h: 0.42, margin: 0, fontFace: HEAD, fontSize: 20, bold: true, color: WHITE,
});

s.addNotes("In conclusion, the project shows that clinical usefulness and patient privacy are complementary rather than opposed. The recommendations are honest about what a real deployment would still need: credential verification, push delivery, encryption at rest, and a clinical pilot. Thank you, I welcome your questions.");

pres.writeFile({ fileName: "PillPal_Defence.pptx" }).then(f => console.log("WROTE:", f));
