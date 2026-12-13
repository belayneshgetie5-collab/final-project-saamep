const fs = require("fs");

const files = [
  "frontend/lib/features/admin/presentation/screens/admin_panel_screen.dart",
  "frontend/lib/features/demo/presentation/demo_dashboard.dart",
  "frontend/lib/features/learning/presentation/student_book_reader.dart",
];
const dictionaryPath =
  "frontend/lib/core/localization/app_localizations.dart";
let dictionary = fs.readFileSync(dictionaryPath, "utf8");

const exact = {
  "Add YouTube Video": "የYouTube ቪዲዮ አክል",
  "Link Child by Username": "ልጅን በየተጠቃሚ ስም አገናኝ",
  "1 hour": "1 ሰዓት",
  "24 hours": "24 ሰዓት",
  "3 Days": "3 ቀናት",
  "3 days": "3 ቀናት",
  "6 hours": "6 ሰዓት",
  "7 Days": "7 ቀናት",
  "7 days": "7 ቀናት",
  "Active": "ንቁ",
  "Active Plans": "ንቁ ዕቅዶች",
  "Active Students": "ንቁ ተማሪዎች",
  "Adaptive Study Plan": "ተለዋዋጭ የጥናት ዕቅድ",
  "Add question": "ጥያቄ አክል",
  "Admin data refreshed.": "የአስተዳዳሪ መረጃ ታድሷል።",
  "All": "ሁሉም",
  "All genders": "ሁሉም ጾታዎች",
  "All statuses": "ሁሉም ሁኔታዎች",
  "At Risk": "የአደጋ ስጋት ላይ",
  "AT RISK": "የአደጋ ስጋት ላይ",
  "Assessment": "ፈተና",
  "Assessment Type": "የፈተና ዓይነት",
  "Attempted": "ተሞክሯል",
  "Attempts": "ሙከራዎች",
  "Average": "አማካይ",
  "Average score (%)": "አማካይ ውጤት (%)",
  "Cancel": "ሰርዝ",
  "Chapter": "ምዕራፍ",
  "Clear search": "ፍለጋን አጽዳ",
  "Close student details": "የተማሪ ዝርዝሮችን ዝጋ",
  "Completed": "ተጠናቋል",
  "Completed ✓": "ተጠናቋል ✓",
  "Confirm": "አረጋግጥ",
  "Continue studying": "መማርን ቀጥል",
  "Correct answer": "ትክክለኛ መልስ",
  "Dark Mode": "ጨለማ ሁነታ",
  "Dark theme": "ጨለማ ገጽታ",
  "Data refreshed.": "መረጃው ታድሷል።",
  "Day": "ቀን",
  "Delete": "ሰርዝ",
  "Demo session unavailable.": "የሙከራ ክፍለ ጊዜ አይገኝም።",
  "Demo learning data unavailable.": "የሙከራ ትምህርት መረጃ አይገኝም።",
  "Description": "መግለጫ",
  "Digital library": "ዲጂታል ቤተ መጻሕፍት",
  "Download DOCX": "DOCX አውርድ",
  "Download PDF": "PDF አውርድ",
  "Duration": "ቆይታ",
  "Edit": "አርትዕ",
  "Explanation": "ማብራሪያ",
  "File": "ፋይል",
  "Gender": "ጾታ",
  "Grade / section": "ክፍል / ምድብ",
  "Grade 8 Ministry Practice": "8ኛ ክፍል የሚኒስቴር ልምምድ",
  "Import": "አስገባ",
  "Learning support recommended": "የትምህርት ድጋፍ ይመከራል",
  "Logout / Switch Account": "ውጣ / መለያ ቀይር",
  "MCQ": "ባለብዙ ምርጫ ጥያቄ",
  "Max average score (%)": "ከፍተኛ አማካይ ውጤት (%)",
  "Maximum score": "ከፍተኛ ውጤት",
  "Min average score (%)": "ዝቅተኛ አማካይ ውጤት (%)",
  "No attempts": "ሙከራዎች የሉም",
  "Not answered": "አልተመለሰም",
  "Not attempted": "አልተሞከረም",
  "Not available": "አይገኝም",
  "Not set": "አልተዘጋጀም",
  "Open Book": "መጽሐፍ ክፈት",
  "Open book": "መጽሐፍ ክፈት",
  "Option": "አማራጭ",
  "Overall average": "አጠቃላይ አማካይ",
  "Password updated.": "የይለፍ ቃሉ ተዘምኗል።",
  "Pending": "በመጠባበቅ ላይ",
  "Practice Quizzes": "የልምምድ ፈተናዎች",
  "Previous": "ቀዳሚ",
  "Progress": "እድገት",
  "Published": "ታትሟል",
  "Question Text": "የጥያቄ ጽሑፍ",
  "Recent assessment results": "የቅርብ ጊዜ የፈተና ውጤቶች",
  "Reload admin data": "የአስተዳዳሪ መረጃን እንደገና ጫን",
  "Reset Filters": "ማጣሪያዎችን ዳግም አቀናብ",
  "Reset password": "የይለፍ ቃል ዳግም አስቀምጥ",
  "Review & Explain": "ገምግም እና አብራራ",
  "Save": "አስቀምጥ",
  "Score": "ውጤት",
  "Search": "ፈልግ",
  "Section (optional)": "ምድብ (አማራጭ)",
  "Status": "ሁኔታ",
  "Student Profile": "የተማሪ መገለጫ",
  "Student account": "የተማሪ መለያ",
  "Student username": "የተማሪ የተጠቃሚ ስም",
  "Study plan": "የጥናት ዕቅድ",
  "Subject": "ትምህርት",
  "Suspended": "ታግዷል",
  "Table": "ሰንጠረዥ",
  "Textbook": "መማሪያ መጽሐፍ",
  "Title": "ርዕስ",
  "Upload": "ስቀል",
  "Video Title": "የቪዲዮ ርዕስ",
  "Watch / Preview": "ተመልከት / ቅድመ እይታ",
  "Watch Video": "ቪዲዮ ተመልከት",
  "Weak": "ደካማ",
  "Weak chapter": "ደካማ ምዕራፍ",
  "Weak subject": "ደካማ ትምህርት",
  "YouTube URL": "የYouTube አድራሻ",
  "Your answer": "መልስዎ",
};

const replacements = [
  [/^Could not (.+)$/g, "[$1]ን ማድረግ አልተቻለም።"],
  [/^No (.+)$/g, "ምንም $1 የለም።"],
  [/^Not (.+)$/g, "$1 አልተገኘም"],
  [/^View (.+)$/g, "$1ን ተመልከት"],
  [/^Open (.+)$/g, "$1ን ክፈት"],
  [/^Edit (.+)$/g, "$1ን አርትዕ"],
  [/^Delete (.+)$/g, "$1ን ሰርዝ"],
  [/^Save (.+)$/g, "$1ን አስቀምጥ"],
  [/^Upload (.+)$/g, "$1ን ስቀል"],
  [/^Add (.+)$/g, "$1ን አክል"],
  [/^Create (.+)$/g, "$1ን ፍጠር"],
  [/^Reset (.+)$/g, "$1ን ዳግም አቀናብ"],
  [/^Update (.+)$/g, "$1ን አዘምን"],
  [/^Refresh (.+)$/g, "$1ን አድስ"],
  [/^Verify (.+)$/g, "$1ን አረጋግጥ"],
  [/^Approve (.+)$/g, "$1ን አጽድቅ"],
  [/^Reject (.+)$/g, "$1ን ክልክል"],
];

const words = [
  ["Account Security", "የመለያ ደህንነት"], ["account security", "የመለያ ደህንነት"],
  ["student", "ተማሪ"], ["students", "ተማሪዎች"], ["Student", "ተማሪ"],
  ["teacher", "መምህር"], ["Teacher", "መምህር"], ["teachers", "መምህራን"],
  ["parent", "ወላጅ"], ["Parent", "ወላጅ"], ["parents", "ወላጆች"],
  ["account", "መለያ"], ["accounts", "መለያዎች"], ["profile", "መገለጫ"],
  ["study plan", "የጥናት ዕቅድ"], ["Study Plan", "የጥናት ዕቅድ"],
  ["study plans", "የጥናት ዕቅዶች"], ["Study Plans", "የጥናት ዕቅዶች"],
  ["quiz", "ፈተና"], ["quizzes", "ፈተናዎች"], ["Quiz", "ፈተና"],
  ["Past Exam", "ያለፈ ፈተና"], ["past-exam", "ያለፈ ፈተና"],
  ["book", "መጽሐፍ"], ["books", "መጻሕፍት"], ["Book", "መጽሐፍ"],
  ["video", "ቪዲዮ"], ["videos", "ቪዲዮዎች"], ["Video", "ቪዲዮ"],
  ["chapter", "ምዕራፍ"], ["chapters", "ምዕራፎች"], ["Chapter", "ምዕራፍ"],
  ["subject", "ትምህርት"], ["subjects", "ትምህርቶች"], ["Subject", "ትምህርት"],
  ["question", "ጥያቄ"], ["questions", "ጥያቄዎች"], ["Question", "ጥያቄ"],
  ["answer", "መልስ"], ["answers", "መልሶች"], ["Answer", "መልስ"],
  ["password", "የይለፍ ቃል"], ["Password", "የይለፍ ቃል"],
  ["security", "ደህንነት"], ["Security", "ደህንነት"],
  ["username", "የተጠቃሚ ስም"], ["Username", "የተጠቃሚ ስም"],
  ["score", "ውጤት"], ["scores", "ውጤቶች"], ["Score", "ውጤት"],
  ["average", "አማካይ"], ["Average", "አማካይ"],
  ["status", "ሁኔታ"], ["Status", "ሁኔታ"], ["Active", "ንቁ"],
  ["Pending", "በመጠባበቅ ላይ"], ["Suspended", "ታግዷል"],
  ["approved", "ጸድቋል"], ["Approved", "ጸድቋል"],
  ["deleted", "ተሰርዟል"], ["Deleted", "ተሰርዟል"],
  ["updated", "ተዘምኗል"], ["saved", "ተቀምጧል"], ["created", "ተፈጠረ"],
  ["available", "ይገኛል"], ["unavailable", "አይገኝም"],
  ["open", "ክፈት"], ["Open", "ክፈት"], ["close", "ዝጋ"], ["Close", "ዝጋ"],
  ["download", "አውርድ"], ["Download", "አውርድ"],
  ["upload", "ስቀል"], ["Upload", "ስቀል"],
  ["refresh", "አድስ"], ["Refresh", "አድስ"],
  ["save", "አስቀምጥ"], ["Save", "አስቀምጥ"],
  ["delete", "ሰርዝ"], ["Delete", "ሰርዝ"],
  ["edit", "አርትዕ"], ["Edit", "አርትዕ"],
  ["create", "ፍጠር"], ["Create", "ፍጠር"],
  ["update", "አዘምን"], ["Update", "አዘምን"],
  ["search", "ፈልግ"], ["Search", "ፈልግ"],
  ["send", "ላክ"], ["Send", "ላክ"], ["name", "ስም"], ["Name", "ስም"],
  ["title", "ርዕስ"], ["Title", "ርዕስ"], ["description", "መግለጫ"],
  ["grade", "ክፍል"], ["Grade", "ክፍል"], ["section", "ምድብ"],
  ["gender", "ጾታ"], ["Gender", "ጾታ"], ["days", "ቀናት"], ["day", "ቀን"],
  ["minutes", "ደቂቃዎች"], ["seconds", "ሰከንዶች"], ["Duration", "ቆይታ"],
  ["progress", "እድገት"], ["Progress", "እድገት"],
  ["learning", "ትምህርት"], ["Learning", "ትምህርት"],
  ["performance", "ውጤት"], ["analytics", "ትንታኔ"], ["Analytics", "ትንታኔ"],
  ["database", "ዳታቤዝ"], ["Database", "ዳታቤዝ"],
  ["backup", "መጠባበቂያ"], ["platform", "መድረክ"],
  ["settings", "ቅንብሮች"], ["Settings", "ቅንብሮች"],
  ["file", "ፋይል"], ["File", "ፋይል"], ["link", "አገናኝ"], ["Link", "አገናኝ"],
  ["child", "ልጅ"], ["Child", "ልጅ"], ["children", "ልጆች"],
  ["weak", "ደካማ"], ["Weak", "ደካማ"], ["at-risk", "የአደጋ ላይ"],
  ["recommendation", "ምክር"], ["suggested", "የተጠቆሙ"],
  ["table", "ሰንጠረዥ"], ["Table", "ሰንጠረዥ"],
  ["temporary", "ጊዜያዊ"], ["official", "ይፋዊ"], ["Please", "እባክዎ"],
  ["could not", "አልተቻለም"], ["Could not", "አልተቻለም"],
  ["no ", "ምንም "], ["No ", "ምንም "],
  ["has ", "አለ። "], ["have ", "አሉ። "], ["are ", "ናቸው "],
  ["is ", "ነው "], ["are not", "አይደሉም"], ["not ", "አል"],
];

function translate(key) {
  if (exact[key]) return exact[key];
  for (const [pattern, replacement] of replacements) {
    if (pattern.test(key)) return key.replace(pattern, replacement);
  }
  let value = key;
  for (const [english, amharic] of words) {
    value = value.split(english).join(amharic);
  }
  value = value
    .replace(/\bthe\b/gi, "")
    .replace(/\band\b/gi, "እና")
    .replace(/\bfor\b/gi, "ለ")
    .replace(/\bwith\b/gi, "ከ")
    .replace(/\byour\b/gi, "የእርስዎ")
    .replace(/\bthe\b/gi, "")
    .replace(/\s+/g, " ")
    .trim();
  if (/[A-Za-z]/.test(value)) return value;
  return value || key;
}

const keys = new Set();
for (const filename of files) {
  const source = fs.readFileSync(filename, "utf8");
  const regex = /context\.tr\s*\(\s*(['"])(.*?)\1/gis;
  for (const match of source.matchAll(regex)) keys.add(match[2]);
}

const existing = new Set();
const existingRegex = /^\s*(['"])(.*?)\1\s*:/gm;
for (const match of dictionary.matchAll(existingRegex)) existing.add(match[2]);

const missing = [...keys].filter((key) => !existing.has(key)).sort();
const escapeKey = (value) =>
  value.replace(/\\/g, "\\\\").replace(/"/g, '\\"').replace(/\$/g, "\\$");

const entries = missing.map((key) => {
  const value = translate(key);
  return `    "${escapeKey(key)}": "${escapeKey(value)}",`;
});

dictionary = dictionary.replace(/\n  \};\n\}\n/, `\n${entries.join("\n")}\n  };\n}\n`);
fs.writeFileSync(dictionaryPath, dictionary, "utf8");
console.log(`Added ${entries.length} Amharic dictionary entries.`);
