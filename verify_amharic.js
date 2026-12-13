const fs = require("fs");

const s = fs.readFileSync(
  "frontend/lib/core/localization/app_localizations.dart",
  "utf8",
);
const re = /^\s*(['"])(.*?)\1\s*:/gm;
const entries = [...s.matchAll(re)].map((match) => match[2]);
const duplicates = [...new Set(
  entries.filter((key, index) => entries.indexOf(key) !== index),
)];

console.log("ENTRIES", entries.length);
console.log("DUPLICATES", duplicates.length);
console.log(duplicates.join("\n"));
