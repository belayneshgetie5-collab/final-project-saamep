import pathlib
import re

files = [
    "frontend/lib/features/admin/presentation/screens/admin_panel_screen.dart",
    "frontend/lib/features/demo/presentation/demo_dashboard.dart",
    "frontend/lib/features/learning/presentation/student_book_reader.dart",
]
localizations = pathlib.Path(
    "frontend/lib/core/localization/app_localizations.dart"
).read_text(encoding="utf-8")

keys = set()
for filename in files:
    source = pathlib.Path(filename).read_text(encoding="utf-8")
    keys.update(match[1] for match in re.findall(
        r"""context\.tr\s*\(\s*(['"])(.*?)\1""", source, re.S
    ))

existing = set(match[1] for match in re.findall(
    r"""^\s*(['"])(.*?)\1\s*:""", localizations, re.M
))
missing = sorted(key for key in keys if key not in existing)
print("COUNT", len(missing))
print("\n".join(missing))
