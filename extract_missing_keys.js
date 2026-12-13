const fs = require("fs");

const files = [
  "frontend/lib/features/admin/presentation/screens/admin_panel_screen.dart",
  "frontend/lib/features/demo/presentation/demo_dashboard.dart",
  "frontend/lib/features/learning/presentation/student_book_reader.dart",
];
const localizations = fs.readFileSync(
  "frontend/lib/core/localization/app_localizations.dart",
  "utf8",
);

const keys = new Set();
for (const filename of files) {
  const source = fs.readFileSync(filename, "utf8");
  const regex = /context\.tr\s*\(\s*(['"])(.*?)\1/gis;
  for (const match of source.matchAll(regex)) {
    keys.add(match[2]);
  }
}

const existing = new Set();
const existingRegex = /^\s*(['"])(.*?)\1\s*:/gm;
for (const match of localizations.matchAll(existingRegex)) {
  existing.add(match[2]);
}

const missing = [...keys].filter((key) => !existing.has(key)).sort();
console.log("COUNT", missing.length);
console.log(missing.join("\n"));
