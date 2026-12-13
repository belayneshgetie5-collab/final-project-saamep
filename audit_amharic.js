const fs = require("fs");

const files = [
  "frontend/lib/features/admin/presentation/screens/admin_panel_screen.dart",
  "frontend/lib/features/demo/presentation/demo_dashboard.dart",
  "frontend/lib/features/learning/presentation/student_book_reader.dart",
];
const dictionaryPath =
  "frontend/lib/core/localization/app_localizations.dart";
const dictionary = fs.readFileSync(dictionaryPath, "utf8");

const keys = new Set();
for (const filename of files) {
  const source = fs.readFileSync(filename, "utf8");
  const regex = /context\.tr\s*\(\s*(['"])(.*?)\1/gis;
  for (const match of source.matchAll(regex)) keys.add(match[2]);
}

const start = dictionary.indexOf("static const Map<String, String> _amharic");
const end = dictionary.indexOf("\n  };", start);
const section = dictionary.slice(start, end);
const existing = new Set(
  [...section.matchAll(/^\s*(['"])(.*?)\1\s*:/gm)].map((match) => match[2]),
);
const missing = [...keys].filter((key) => !existing.has(key)).sort();
const duplicateKeys = [...new Set(
  [...section.matchAll(/^\s*(['"])(.*?)\1\s*:/gm)]
    .map((match) => match[2])
    .filter((key, index, array) => array.indexOf(key) !== index),
)];

console.log("MISSING", missing.length);
console.log("MAP_DUPLICATES", duplicateKeys.length);
console.log(missing.slice(0, 100).join("\n"));
console.log("DUPLICATES");
console.log(duplicateKeys.join("\n"));
