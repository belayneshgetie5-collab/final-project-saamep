const saamepGrade8Subjects = [
  'Mathematics',
  'English',
  'General Science',
  'ሕብረተሰብ',
  'Citizenship',
  'አማርኛ',
];

const saamepPastExamYears = [
  '2015 E.C.',
  '2016 E.C.',
  '2017 E.C.',
  '2018 E.C.',
  '2019 E.C.',
];

String canonicalSaamepSubject(String subject) {
  switch (subject.trim().toLowerCase()) {
    case 'social studies':
      return 'ሕብረተሰብ';
    case 'amharic':
      return 'አማርኛ';
    default:
      return subject.trim();
  }
}
