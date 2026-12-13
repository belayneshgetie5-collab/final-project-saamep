import 'package:flutter/widgets.dart';

class AppLocalizations {
  const AppLocalizations(this.languageCode);

  final String languageCode;
  bool get isAmharic => languageCode == 'am';

  static AppLocalizations of(BuildContext context) {
    final value = Localizations.of<AppLocalizations>(
      context,
      AppLocalizations,
    );
    return value ?? const AppLocalizations('en');
  }

  String text(String english) {
    final practiceExam = RegExp(
      r'^Grade(?: 8)? Practice Exam \((\d{4}) E\.C\.\)$',
    ).firstMatch(english);
    if (practiceExam != null) {
      final year = practiceExam.group(1)!;
      return isAmharic
          ? 'የ8ኛ ክፍል ልምምድ ፈተና ($year ዓ.ም.)'
          : 'Grade 8 Practice Exam ($year E.C.)';
    }
    if (!isAmharic) return english;
    final translation = _amharic[english];
    if (translation != null) return translation;
    final separator = english.indexOf(': ');
    if (separator > 0) {
      final prefix = _amharic[english.substring(0, separator)];
      if (prefix != null) {
        return '$prefix: ${english.substring(separator + 2)}';
      }
    }
    return english;
  }

  String content(String english, [String? amharic]) {
    final translation = amharic?.trim();
    return isAmharic && translation != null && translation.isNotEmpty
        ? translation
        : text(english);
  }

  String subject(String canonicalSubject) {
    if (!isAmharic) return canonicalSubject;
    return const {
          'Mathematics': 'ሒሳብ',
          'English': 'እንግሊዝኛ',
          'General Science': 'አጠቃላይ ሳይንስ',
          'Social Studies': 'ሕብረተሰብ',
          'ሕብረተሰብ': 'ሕብረተሰብ',
          'Citizenship': 'ዜግነት',
          'Amharic': 'አማርኛ',
          'አማርኛ': 'አማርኛ',
        }[canonicalSubject] ??
        canonicalSubject;
  }

  String examYear(String year) =>
      isAmharic ? year.replaceAll('E.C.', 'ዓ.ም.') : year;

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const Map<String, String> _amharic = {
    'Language': 'ቋንቋ',
    'English': 'እንግሊዝኛ',
    'Amharic': 'አማርኛ',
    'Student': 'ተማሪ',
    'Teacher': 'መምህር',
    'Parent': 'ወላጅ',
    'Admin': 'አስተዳዳሪ',
    'System Admin': 'የስርዓት አስተዳዳሪ',
    'Login': 'ግባ',
    'Register': 'ይመዝገቡ',
    'Register here': 'እዚህ ይመዝገቡ',
    "Don't have an account? ": 'መለያ የለዎትም? ',
    'Forgot Password?': 'የይለፍ ቃል ረሱ?',
    'Username': 'የተጠቃሚ ስም',
    'USERNAME.': 'የተጠቃሚ ስም',
    'PASSWORD.': 'የይለፍ ቃል',
    'Password': 'የይለፍ ቃል',
    'Show password': 'የይለፍ ቃሉን አሳይ',
    'Hide password': 'የይለፍ ቃሉን ደብቅ',
    'SAAMEP': 'ሳአምኢፕ',
    'MAU Community School': 'መቅደላ አምባ ዩኒቨርሲቲ ማህበረሰብ ት/ቤት',
    'Smart Android Application for Ministry Exam Preparation':
        'ለሚኒስቴር ፈተና ዝግጅት የስማርት አንድሮይድ መተግበሪያ',
    'LOCAL DEMO MODE — choose a role or quick-launch an actor. Changes are saved only in this browser/device, not the shared database.':
        'የአካባቢ ሙከራ ሁነታ — ሚና ይምረጡ። ለውጦች በዚህ መሣሪያ ላይ ብቻ ይቀመጣሉ።',
    'Sign up': 'ይመዝገቡ',
    'Already have an account? ': 'መለያ አለዎት? ',
    'Login here': 'እዚህ ይግቡ',
    'Register / Sign Up': 'ይመዝገቡ',
    'Student accounts are Pending until approved by the System Administrator.':
        'የተማሪ መለያዎች በስርዓት አስተዳዳሪው እስኪጸድቁ ድረስ በመጠባበቅ ላይ ይሆናሉ።',
    'Parent accounts require an exact student match and Admin approval.':
        'የወላጅ መለያ ትክክለኛ የተማሪ መለያ እና የአስተዳዳሪ ማጽደቅ ይፈልጋል።',
    'Confirm Password': 'የይለፍ ቃሉን ያረጋግጡ',
    'Female': 'ሴት',
    'Male': 'ወንድ',
    'Other': 'ሌላ',
    'Prefer not to say': 'መግለጽ አልፈልግም',
    'Student ID / Slip / Proof file name': 'የተማሪ መታወቂያ / ደረሰኝ / የማስረጃ ፋይል ስም',
    'Parent ID (optional)': 'የወላጅ መታወቂያ (አማራጭ)',
    "Child's Student Username": 'የልጁ የተማሪ የተጠቃሚ ስም',
    'Parent ID': 'የወላጅ መታወቂያ',
    'School': 'ትምህርት ቤት',
    'Teacher accounts are created by the System Administrator.':
        'የመምህር መለያዎችን የስርዓት አስተዳዳሪ ይፈጥራል።',
    'What was the name of your first school?': 'የመጀመሪያ ትምህርት ቤትዎ ስም ማን ይባላል?',
    'What is the name of your favorite teacher?': 'የሚወዱት መምህር ስም ማን ይባላል?',
    'What city were you born in?': 'የትኛው ከተማ ነው የተወለዱት?',
    'Quick Demo Login (MAU Community School)': 'ፈጣን የሙከራ መግቢያ (MAU ትምህርት ቤት)',
    'Demo Student': 'የሙከራ ተማሪ',
    'Demo Teacher': 'የሙከራ መምህር',
    'Demo Parent': 'የሙከራ ወላጅ',
    'Demo Admin': 'የሙከራ አስተዳዳሪ',
    'Username:': 'የተጠቃሚ ስም:',
    'Password updated. Sign in again to continue.':
        'የይለፍ ቃሉ ተዘምኗል። ለመቀጠል እንደገና ይግቡ።',
    'Invalid Credentials': 'የተሳሳተ የተጠቃሚ ስም ወይም የይለፍ ቃል',
    'Invalid username or password.': 'የተሳሳተ የተጠቃሚ ስም ወይም የይለፍ ቃል።',
    'Your account is pending Admin approval.':
        'መለያዎ የአስተዳዳሪ ማጽደቂያን በመጠበቅ ላይ ነው።',
    'Your account has been suspended. Contact the school administrator.':
        'መለያዎ ታግዷል። እባክዎ የትምህርት ቤቱን አስተዳዳሪ ያነጋግሩ።',
    'This account does not match the selected sign-in role.':
        'ይህ መለያ ከተመረጠው የመግቢያ ሚና ጋር አይዛመድም።',
    'That username is already in use.': 'ይህ የተጠቃሚ ስም ቀድሞውኑ ተይዟል።',
    'Student Username not found': 'የተማሪው የተጠቃሚ ስም አልተገኘም።',
    'The security answer did not match.': 'የደህንነት መልሱ አልተዛመደም።',
    'Network unavailable. Check your connection and try again.':
        'ኔትወርክ አይገኝም። ግንኙነትዎን ያረጋግጡና እንደገና ይሞክሩ።',
    'Could not safely access the local session store.':
        'የአካባቢውን የመግቢያ መረጃ በደህና ማግኘት አልተቻለም።',
    'The authentication service could not process the request.':
        'የመግቢያ አገልግሎቱ ጥያቄውን ማስኬድ አልቻለም።',
    'Account Pending Admin Approval.': 'መለያዎ የአስተዳዳሪ ማጽደቂያን በመጠበቅ ላይ ነው።',
    'Account Blocked by Administrator.': 'መለያዎ በአስተዳዳሪው ታግዷል።',
    'Full Name': 'ሙሉ ስም',
    'Parent Full Name': 'የወላጅ ሙሉ ስም',
    'Email': 'ኢሜይል',
    'Grade': 'ክፍል',
    'Grade 8': '8ኛ ክፍል',
    'Section': 'ምድብ',
    'Gender': 'ጾታ',
    'Proof': 'ማስረጃ',
    'Security Question': 'የደህንነት ጥያቄ',
    'Security Answer': 'የደህንነት መልስ',
    'One leading @ is removed; then use 3–32 letters/numbers with single . _ or - separators. Uniqueness is checked on submit.':
        'ከፊት ያለው @ ይወገዳል፤ ከዚያ 3–32 ፊደላት/ቁጥሮችን እና አንድ . _ ወይም - ይጠቀሙ።',
    'Get Security Question': 'የደህንነት ጥያቄ ያግኙ',
    'New Password': 'አዲስ የይለፍ ቃል',
    'Confirm New Password': 'አዲሱን የይለፍ ቃል ያረጋግጡ',
    'Reset Password': 'የይለፍ ቃል ዳግም ያቀናብሩ',
    'Update account credentials': 'የመለያ መረጃዎችን ያዘምኑ',
    'Log out': 'ውጣ',
    'Save and continue': 'አስቀምጥ እና ቀጥል',
    'Subjects': 'ትምህርቶች',
    'Analytics': 'ትንታኔ',
    'Study Plan': 'የጥናት ዕቅድ',
    'Content': 'ይዘት',
    'Planner': 'ዕቅድ አውጪ',
    'Settings': 'ቅንብሮች',
    'Profile': 'መገለጫ',
    'Children': 'ልጆች',
    'Progress': 'እድገት',
    'Books': 'መጻሕፍት',
    'Videos': 'ቪዲዮዎች',
    'Quizzes': 'ፈተናዎች',
    'Exams': 'ፈተናዎች',
    'Exam Year': 'የፈተና ዓመት',
    'Past Exams': 'ያለፉ ፈተናዎች',
    'Past Exam': 'ያለፈ ፈተና',
    'Quiz': 'ፈተና',
    'Practice assessment': 'የልምምድ ፈተና',
    'No past exams yet': 'እስካሁን ያለፉ ፈተናዎች የሉም',
    'No chapters attempted yet.': 'እስካሁን ምንም ምዕራፍ አልተፈተነም።',
    'Mock Exam': 'የሙከራ ፈተና',
    'Regional Exam': 'ክልላዊ ፈተና',
    'Attempted': 'ተፈትኗል',
    'Not attempted': 'አልተፈተነም',
    'time': 'ጊዜ',
    'times': 'ጊዜያት',
    'correct': 'ትክክል',
    'Retake Exam': 'ፈተናውን እንደገና ውሰድ',
    'Recent assessment results': 'የቅርብ ጊዜ የፈተና ውጤቶች',
    'At-Risk: your latest score is below the school threshold. Check your Study Plan for revision guidance.':
        'በአደጋ ስጋት ላይ ነዎት፦ የቅርብ ጊዜ ውጤትዎ ከትምህርት ቤቱ የውጤት ገደብ በታች ነው። ለክለሳ መመሪያ የጥናት ዕቅድዎን ይመልከቱ።',
    'Grade 8 Ministry Practice': '8ኛ ክፍል የሚኒስቴር ልምምድ',
    'No published Exams are available for this year.':
        'ለዚህ ዓመት የታተሙ ፈተናዎች የሉም።',
    'Review & Explain': 'ገምግም እና አብራራ',
    'Explain This': 'ይህን አብራራ',
    'Excellent': 'እጅግ ጥሩ',
    'Good': 'ጥሩ',
    'At-Risk': 'የአደጋ ስጋት ላይ',
    'Not Started': 'አልተጀመረም',
    'Not started': 'አልተጀመረም',
    'Approve': 'አጽድቅ',
    'Reject': 'ከልክል',
    'Block': 'አግድ',
    'Unblock': 'እገዳ አንሳ',
    'Students': 'ተማሪዎች',
    'Parents': 'ወላጆች',
    'Teachers': 'መምህራን',
    'All Assessments': 'ሁሉም ፈተናዎች',
    'Chapter Quizzes': 'የምዕራፍ ፈተናዎች',
    'Ministry Exam Readiness': 'የሚኒስቴር ፈተና ዝግጁነት',
    'Academic Performance & Analytics': 'የትምህርት ውጤትና ትንታኔ',
    'Grade 8 • MAU Community School': '8ኛ ክፍል • የMAU ማህበረሰብ ትምህርት ቤት',
    'Subject Performance': 'የትምህርት ውጤት',
    'Subject Performance Bar Chart': 'የትምህርት ውጤት አሞሌ ገበታ',
    'Mastery Breakdown': 'የብቃት ክፍፍል',
    'Mastery Breakdown & Score Trend': 'የብቃት ክፍፍልና የውጤት አዝማሚያ',
    'Score Trend': 'የውጤት አዝማሚያ',
    'Recent Results': 'የቅርብ ጊዜ ውጤቶች',
    'Results': 'ውጤቶች',
    'Overall status': 'አጠቃላይ ሁኔታ',
    'Promoted / Passed': 'ተሻግሯል / አልፏል',
    'Needs Support': 'ድጋፍ ያስፈልገዋል',
    'Published Grade 8 Official Regional Results':
        'የታተሙ የ8ኛ ክፍል ይፋዊ የክልል ፈተና ውጤቶች',
    'View published official Grade 8 Regional Exam results.':
        'የታተሙ የ8ኛ ክፍል ይፋዊ የክልል ፈተና ውጤቶችን ይመልከቱ።',
    'Official Regional Results are for Grade 8.':
        'ይፋዊ የክልል ውጤቶች ለ8ኛ ክፍል ብቻ ናቸው።',
    'Roll number': 'የፈተና ቁጥር',
    'Grade / Section': 'ክፍል / ምድብ',
    'Exam year': 'የፈተና ዓመት',
    'Overall Average': 'አጠቃላይ አማካይ',
    'Official subject results': 'ይፋዊ የትምህርት ውጤቶች',
    'Grade 8 • six canonical subjects': '8ኛ ክፍል • ስድስቱ ዋና ዋና ትምህርቶች',
    'No published result': 'የታተመ ውጤት የለም',
    'Pending official results': 'ይፋዊ ውጤት በመጠባበቅ ላይ',
    'Your answers are recorded; scores appear after publication.':
        'መልሶችዎ ተመዝግበዋል፤ ውጤቱ ከታተመ በኋላ ይታያል።',
    'Date unavailable': 'ቀኑ አልተገኘም',
    'No official results or pending submissions for this year.':
        'ለዚህ ዓመት ይፋዊ ውጤት ወይም በመጠባበቅ ላይ ያለ ማስረከቢያ የለም።',
    'Refresh results': 'ውጤቶችን አድስ',
    'Could not load official results:': 'ይፋዊ ውጤቶችን መጫን አልተቻለም፦',
    'Official Regional Results': 'ይፋዊ የክልል ውጤቶች',
    'Loading published results...': 'የታተሙ ውጤቶችን በመጫን ላይ...',
    'Published results': 'የታተሙ ውጤቶች',
    'Regional Exam Submitted & Sealed': 'የክልል ፈተና ተላክቷል እና ተዘግቷል',
    'Your answers are securely recorded. Check your Results section once the Administrator publishes official results.':
        'መልሶችዎ በደህና ተመዝግበዋል። አስተዳዳሪው ይፋዊ ውጤቶችን ካተመ በኋላ የውጤት ክፍሉን ይመልከቱ።',
    'Return to dashboard': 'ወደ ዳሽቦርድ ተመለስ',
    'Chapter Mastery Map': 'የምዕራፍ ብቃት ካርታ',
    'Color-Coded Subject & Chapter Mastery Map':
        'በቀለም የተለየ የትምህርትና የምዕራፍ ብቃት ካርታ',
    'Expand a subject to identify chapters that need review.':
        'ክለሳ የሚፈልጉ ምዕራፎችን ለማየት ትምህርቱን ያስፋፉ።',
    'Actionable Recent Results': 'ሊወሰድባቸው የሚችል የቅርብ ጊዜ ውጤት',
    'Review answers or open your generated remediation plan.':
        'መልሶችን ይከልሱ ወይም የተዘጋጀውን የማሻሻያ ዕቅድ ይክፈቱ።',
    'Complete an assessment to see your progress here.':
        'እድገትዎን እዚህ ለማየት ፈተና ያጠናቅቁ።',
    'Recent score trajectory': 'የቅርብ ጊዜ የውጤት አዝማሚያ',
    'Overall Average Score': 'አጠቃላይ አማካይ ውጤት',
    'Assessments Completed': 'የተጠናቀቁ ፈተናዎች',
    'Passing Threshold': 'የማለፊያ ውጤት',
    'Available Exams': 'ያሉ ፈተናዎች',
    'Official Timings': 'ይፋዊ የጊዜ ገደቦች',
    'Exam Navigation': 'የፈተና ሰሌዳ',
    'Submit Exam': 'ፈተናውን አስገባ',
    'Previous': 'ቀዳሚ',
    'Next': 'ቀጣይ',
    'Cancel': 'ሰርዝ',
    'Search': 'ፈልግ',
    'Export CSV': 'CSV አውርድ',
    'Verification Console': 'የማረጋገጫ ማዕከል',
    'Admin Panel': 'የአስተዳዳሪ ፓነል',
    'Exam Results': 'የፈተና ውጤቶች',
    'Admin Exam Results / የፈተና ውጤቶች': 'የአስተዳዳሪ የፈተና ውጤቶች',
    'Grade 8 only • Official Regional Exam results':
        '8ኛ ክፍል ብቻ • ይፋዊ የክልል ፈተና ውጤቶች',
    'Official results require a connected administrator session.':
        'ይፋዊ ውጤቶችን ለማስተዳደር ከአስተዳዳሪ መለያ ጋር መገናኘት ያስፈልጋል።',
    'All years': 'ሁሉም ዓመታት',
    'All statuses': 'ሁሉም ሁኔታዎች',
    'Subject': 'ትምህርት',
    'Status': 'ሁኔታ',
    'Published': 'ታትሟል',
    'Apply filters': 'ማጣሪያዎችን ተግብር',
    'Publish selected': 'የተመረጡትን አትም',
    'Publish all matching': 'የሚዛመዱትን ሁሉ አትም',
    'Manual entry': 'በእጅ ማስገባት',
    'Upload CSV': 'CSV አስገባ',
    'Official result manual entry': 'ይፋዊ ውጤት በእጅ ማስገባት',
    'Score': 'ውጤት',
    'Total questions / marks': 'ጠቅላላ ጥያቄዎች / ነጥቦች',
    'Upload result': 'ውጤቱን አስገባ',
    'Enter a student username or roll number and a valid score/total.':
        'የተማሪ የተጠቃሚ ስም ወይም የፈተና ቁጥር እና ትክክለኛ ውጤት/ጠቅላላ ያስገቡ።',
    'Pending queue': 'በመጠባበቅ ላይ ያሉ ውጤቶች',
    'No regional results match these filters.':
        'ከእነዚህ ማጣሪያዎች ጋር የሚዛመድ የክልል ውጤት የለም።',
    'No pending results to publish.': 'ለማተም በመጠባበቅ ላይ ያለ ውጤት የለም።',
    'CSV has no result rows.': 'CSV ፋይሉ የውጤት መረጃ የለውም።',
    'CSV is missing student_username.': 'በCSV ውስጥ student_username የለም።',
    'CSV is missing subject.': 'በCSV ውስጥ ትምህርት የለም።',
    'CSV is missing score.': 'በCSV ውስጥ ውጤት የለም።',
    'CSV is missing total_questions.': 'በCSV ውስጥ ጠቅላላ ጥያቄዎች የሉም።',
    'CSV is missing exam_year.': 'በCSV ውስጥ የፈተና ዓመት የለም።',
    'CSV needs student_username or roll_no.':
        'CSV የተማሪ የተጠቃሚ ስም ወይም የፈተና ቁጥር ሊኖረው ይገባል።',
    'CSV contains an invalid student, subject, score, or exam year.':
        'CSV ትክክል ያልሆነ ተማሪ፣ ትምህርት፣ ውጤት ወይም የፈተና ዓመት ይዟል።',
    'Official results published.': 'ይፋዊ ውጤቶች ታትመዋል።',
    'Official result rows uploaded.': 'ይፋዊ የውጤት መረጃዎች ተጭነዋል።',
    'Stats': 'ስታቲስቲክስ',
    'Database': 'ዳታቤዝ',
    'Dashboard': 'ዳሽቦርድ',
    'Refresh': 'አድስ',
    'Dashboard refreshed.': 'ዳሽቦርዱ ታድሷል።',
    'Refresh live admin data': 'የአስተዳዳሪ መረጃን አድስ',
    'Account actions': 'የመለያ እርምጃዎች',
    'Open teacher navigation': 'የመምህር አሰሳን ክፈት',
    'Open parent navigation': 'የወላጅ አሰሳን ክፈት',
    'Offline demo data saved on this device':
        'ከመስመር ውጭ የሙከራ መረጃ በዚህ መሣሪያ ተቀምጧል',
    'Retry': 'እንደገና ሞክር',
    'Logout': 'ውጣ',
    'Switch Demo Actor': 'የሙከራ ሚና ቀይር',
    'Open student navigation': 'የተማሪ አሰሳን ክፈት',
    'Sync learning progress': 'የትምህርት እድገትን አመሳስል',
    'Some learning data may be cached offline. Tap to sync.':
        'አንዳንድ መረጃዎች ከመስመር ውጭ ተቀምጠው ሊሆን ይችላል። ለማመሳሰል ይጫኑ።',
    'Open student profile': 'የተማሪ መገለጫን ክፈት',
    'Refresh learning data': 'የትምህርት መረጃን አድስ',
    'Log out / switch actor': 'ውጣ / ሚና ቀይር',
    'Academic Year': 'የትምህርት ዘመን',
    'Back to Subjects': 'ወደ ትምህርቶች ተመለስ',
    'Mekdela Amba Community School • Grade 8 Regional Exam':
        'የመከደላ አምባ ዩኒቨርሲቲ ማህበረሰብ ትምህርት ቤት • 8ኛ ክፍል የክልል ፈተና',
    'MEKDELA AMBA UNIVERSITY COMMUNITY SCHOOL • GRADE 8 REGIONAL EXAM':
        'የመከደላ አምባ ዩኒቨርሲቲ ማህበረሰብ ትምህርት ቤት • 8ኛ ክፍል የክልል ፈተና',
    'Official Regional Ministry Timed Mock Exams':
        'ይፋዊ የክልል ሚኒስቴር የጊዜ ገደብ ያላቸው የልምምድ ፈተናዎች',
    'English Language': 'የእንግሊዝኛ ቋንቋ',
    'Citizenship Education': 'የዜግነት ትምህርት',
    'questions': 'ጥያቄዎች',
    'Start Exam': 'ፈተና ጀምር',
    'Official Ministry Exam Papers': 'ይፋዊ የሚኒስቴር ፈተና ወረቀቶች',
    'Verified Candidate': 'የተረጋገጠ ተፈታኝ',
    'Candidate Name': 'የተፈታኝ ስም',
    'Registration No': 'የምዝገባ ቁጥር',
    'Section / Room': 'ክፍል / ክፍለ ክፍል',
    'Exam Center Code': 'የፈተና ማዕከል ኮድ',
    'Ministry Examination Security Gateway': 'የሚኒስቴር ፈተና ደህንነት መግቢያ',
    'Invigilator Room Session PIN': 'የተቆጣጣሪ ክፍል ክፍለ ጊዜ PIN',
    'Ethics & Anti-Cheating Certification': 'የሥነ ምግባር እና ማጭበርበርን የመከላከል ማረጋገጫ',
    'At least 12 characters.': 'ቢያንስ 12 ፊደላት ይጠቀሙ።',
    'New permanent password': 'አዲስ ቋሚ የይለፍ ቃል',
    'Confirm password': 'የይለፍ ቃሉን ያረጋግጡ',
    'Recovery question': 'የመልሶ ማግኛ ጥያቄ',
    'Recovery answer': 'የመልሶ ማግኛ መልስ',
    'System Analysis': 'የስርዓት ትንታኔ',
    'View-only access': 'የማየት ብቻ መብት',
    'Parents have view-only access.': 'ወላጆች ውጤት የማየት መብት ብቻ አላቸው።',
    'Learning Dashboard': 'የትምህርት ዳሽቦርድ',
    'The learning service is not configured for this session. Use local demo mode or configure the authenticated API.':
        'ለዚህ ክፍለ ጊዜ የትምህርት አገልግሎቱ አልተዋቀረም። የአካባቢ ሙከራ ሁነታን ይጠቀሙ ወይም የተረጋገጠውን API ያዋቅሩ።',
    'Return to sign in': 'ወደ መግቢያ ተመለስ',
    'System Admin Dashboard': 'የስርዓት አስተዳዳሪ ዳሽቦርድ',
    'Back to sign in': 'ወደ መግቢያ ተመለስ',
    'The Admin data provider is not configured. Set up the Admin API or use local demo mode.':
        'የአስተዳዳሪው የውሂብ አቅራቢ አልተዋቀረም። የአስተዳዳሪውን API ያዋቅሩ ወይም የአካባቢ ሙከራ ሁነታን ይጠቀሙ።',
    'Could not restore your previous session. Please sign in.':
        'ያለፈውን ክፍለ ጊዜ መመለስ አልተቻለም። እባክዎ ይግቡ።',
    'Go to Login': 'ወደ መግቢያ ይሂዱ',
    'Language preference could not be synced': 'የቋንቋ ምርጫውን ማመሳሰል አልተቻለም',
    'Grade 8 / Section A': '8ኛ ክፍል / ክፍል A',
    'Grade 8 / Section B': '8ኛ ክፍል / ክፍል B',
    'Grade 8 / Section C': '8ኛ ክፍል / ክፍል C',
    'Local demo sign-in is disabled. Launch with SAAMEP_DEMO_MODE=true to enable it.':
        'የአካባቢ ሙከራ መግቢያ ተሰናክሏል። ለማንቃት SAAMEP_DEMO_MODE=true በመጠቀም ያስጀምሩ።',
    'Your administrator issued a temporary password. Set a permanent password and recovery question to continue.':
        'አስተዳዳሪዎ ጊዜያዊ የይለፍ ቃል ሰጥተውዎታል። ለመቀጠል ቋሚ የይለፍ ቃልና የመልሶ ማግኛ ጥያቄ ያዘጋጁ።',
    'Use a matching password of at least 12 characters and complete both recovery fields.':
        'ቢያንስ 12 ቁምፊዎች ያሉትን ተመሳሳይ የይለፍ ቃል ይጠቀሙና ሁለቱንም የመልሶ ማግኛ መስኮች ይሙሉ።',
    'Credential setup is unavailable in this session.':
        'በዚህ ክፍለ ጊዜ የመለያ መረጃ ማዘጋጀት አይገኝም።',
    'Password and recovery question updated.': 'የይለፍ ቃሉና የመልሶ ማግኛ ጥያቄው ተዘምነዋል።',
    'Credential setup failed': 'የመለያ መረጃ ማዘጋጀት አልተሳካም',
    'Enter your username or email and password.':
        'የተጠቃሚ ስምዎን ወይም ኢሜይልዎን እና የይለፍ ቃልዎን ያስገቡ።',
    'Enter a valid username or email address.': 'ትክክለኛ የተጠቃሚ ስም ወይም ኢሜይል ያስገቡ።',
    'Local demo session active. No real account was authenticated.':
        'የአካባቢ ሙከራ ክፍለ ጊዜ ንቁ ነው። እውነተኛ መለያ አልተጠቀመም።',
    'Welcome to MAU Community School.': 'ወደ MAU Community School እንኳን በደህና መጡ።',
    'Full name is required.': 'ሙሉ ስም ያስፈልጋል።',
    'Full name must be 120 characters or fewer.':
        'ሙሉ ስሙ ከ120 ቁምፊዎች መብለጥ የለበትም።',
    'Username is required.': 'የተጠቃሚ ስም ያስፈልጋል።',
    'Username must be 3–32 characters after removing one leading @.':
        'ከፊት ያለውን @ ካስወገዱ በኋላ የተጠቃሚ ስሙ 3–32 ቁምፊዎች መሆን አለበት።',
    'Use letters and numbers with single . _ or - separators.':
        'ፊደላትና ቁጥሮችን ከአንድ . _ ወይም - መለያያ ጋር ይጠቀሙ።',
    'Enter a valid email address.': 'ትክክለኛ የኢሜይል አድራሻ ያስገቡ።',
    'Password is required.': 'የይለፍ ቃል ያስፈልጋል።',
    'Password must be 12–128 characters.': 'የይለፍ ቃሉ 12–128 ቁምፊዎች መሆን አለበት።',
    'Password confirmation is required.': 'የይለፍ ቃሉን ማረጋገጥ ያስፈልጋል።',
    'Passwords do not match.': 'የይለፍ ቃሎቹ አይዛመዱም።',
    'Security question is required.': 'የደህንነት ጥያቄ ያስፈልጋል።',
    'Choose a security question from the list.': 'ከዝርዝሩ ውስጥ የደህንነት ጥያቄ ይምረጡ።',
    'Security question must be 200 characters or fewer.':
        'የደህንነት ጥያቄው ከ200 ቁምፊዎች መብለጥ የለበትም።',
    'Security answer is required.': 'የደህንነት መልስ ያስፈልጋል።',
    'Security answer must contain at least 2 characters.':
        'የደህንነት መልሱ ቢያንስ 2 ቁምፊዎች ሊኖሩት ይገባል።',
    'Security answer must be 200 characters or fewer.':
        'የደህንነት መልሱ ከ200 ቁምፊዎች መብለጥ የለበትም።',
    'Choose a gender option.': 'የጾታ አማራጭ ይምረጡ።',
    'Enter an ID, slip reference, or proof file name.':
        'መታወቂያ፣ የደረሰኝ ማጣቀሻ ወይም የማስረጃ ፋይል ስም ያስገቡ።',
    'Grade / Section is required.': 'ክፍል / ምድብ ያስፈልጋል።',
    'Choose Grade 8, with an optional section.':
        '8ኛ ክፍልን ይምረጡ፤ ምድቡን መምረጥ አማራጭ ነው።',
    'Grade / Section must be 80 characters or fewer.':
        'ክፍል / ምድብ ከ80 ቁምፊዎች መብለጥ የለበትም።',
    'Parent ID must be 80 characters or fewer.':
        'የወላጅ መታወቂያ ከ80 ቁምፊዎች መብለጥ የለበትም።',
    "Child's student username is required.": 'የልጁ የተማሪ የተጠቃሚ ስም ያስፈልጋል።',
    'Student username must be 3–32 characters.':
        'የተማሪው የተጠቃሚ ስም 3–32 ቁምፊዎች መሆን አለበት።',
    'Use single . _ or - separators between letters and numbers.':
        'በፊደላትና ቁጥሮች መካከል አንድ . _ ወይም - መለያያ ይጠቀሙ።',
    'Teacher and Admin accounts are managed by the school.':
        'የመምህርና የአስተዳዳሪ መለያዎች በትምህርት ቤቱ ይተዳደራሉ።',
    'Registration complete. Your account is active for MAU Community School.':
        'ምዝገባው ተጠናቋል። የMAU Community School መለያዎ ንቁ ነው።',
    'Registration submitted — Account Pending Admin Approval for MAU Community School.':
        'ምዝገባው ቀርቧል — መለያው የአስተዳዳሪ ማጽደቅን እየጠበቀ ነው።',
    'Enter your username first.': 'መጀመሪያ የተጠቃሚ ስምዎን ያስገቡ።',
    'Request your registered security question first.':
        'መጀመሪያ የተመዘገበውን የደህንነት ጥያቄ ይጠይቁ።',
    'Enter a security answer and a password of at least 12 characters.':
        'የደህንነት መልስና ቢያንስ 12 ቁምፊዎች ያሉት የይለፍ ቃል ያስገቡ።',
    'Password updated. You can now sign in.': 'የይለፍ ቃሉ ተዘምኗል። አሁን መግባት ይችላሉ።',
    'Registration saved securely on this device. It will sync once the SAAMEP registration service is configured and reachable; login is not enabled yet.':
        'ምዝገባው በዚህ መሣሪያ ላይ በደህና ተቀምጧል። የSAAMEP ምዝገባ አገልግሎት ሲዋቀርና ሲገኝ ይመሳሰላል፤ ግን መግባት ገና አልተነቃም።',
    'Online sign-in requires Firebase Web configuration and the SAAMEP API.':
        'በመስመር ላይ ለመግባት የFirebase Web ውቅርና የSAAMEP API ያስፈልጋሉ።',
    'Enter a valid name and teaching specialization.':
        'ትክክለኛ ስምና የማስተማሪያ ዘርፍ ያስገቡ።',
    'Enter a valid student name.': 'ትክክለኛ የተማሪ ስም ያስገቡ።',
    'Profile update failed': 'መገለጫውን ማዘመን አልተሳካም',
    'Enter a valid recovery question and answer.':
        'ትክክለኛ የመልሶ ማግኛ ጥያቄና መልስ ያስገቡ።',
    'Recovery question update failed': 'የመልሶ ማግኛ ጥያቄውን ማዘመን አልተሳካም',
    'Use your current password and a new password of at least 12 characters.':
        'የአሁኑን የይለፍ ቃል እና ቢያንስ 12 ቁምፊዎች ያሉትን አዲስ የይለፍ ቃል ይጠቀሙ።',
    'Password update failed': 'የይለፍ ቃሉን ማዘመን አልተሳካም',
    'Enter a valid name and relation.': 'ትክክለኛ ስምና ዝምድና ያስገቡ።',
    '1-N quick jump bottom sheet': 'በታችኛው ሉህ ውስጥ ከ1 እስከ N ፈጣን መዝለያ',
    '50 - 90 Mins': '50–90 ደቂቃ',
    '50% Minimum': 'ቢያንስ 50%',
    '6 Subjects + 1 Comprehensive': '6 ትምህርቶች + 1 አጠቃላይ ፈተና',
    '7 Full Papers': '7 ሙሉ የፈተና ወረቀቶች',
    '< 50% triggers Study Plan': 'ከ50% በታች ከሆነ የጥናት ዕቅድ ይጀምራል',
    'ALL-SUBJECT COMPREHENSIVE MODEL EXAM': 'የሁሉም ትምህርቶች አጠቃላይ ሞዴል ፈተና',
    'Additional chapter practice': 'ተጨማሪ የምዕራፍ ልምምድ',
    'All Subjects': 'ሁሉም ትምህርቶች',
    'All Years': 'ሁሉም ዓመታት',
    'All subjects': 'ሁሉም ትምህርቶች',
    'All-Subject Comprehensive Model Exam': 'የሁሉም ትምህርቶች አጠቃላይ ሞዴል ፈተና',
    'Answer': 'መልስ',
    'Answered': 'የተመለሰ',
    'Book': 'መጽሐፍ',
    'Bookmark chapter': 'ምዕራፉን ዕልባት አድርግ',
    'Center: 04-2016-MA • Mekdela Amba Community School':
        'ማዕከል፦ 04-2016-MA • የመከደላ አምባ ዩኒቨርሲቲ ማህበረሰብ ትምህርት ቤት',
    'Change password': 'የይለፍ ቃል ቀይር',
    'Chapters': 'ምዕራፎች',
    'Close': 'ዝጋ',
    'Close navigation': 'የፈተና ሰሌዳውን ዝጋ',
    'Close reader': 'አንባቢውን ዝጋ',
    'Confirm the examination ethics certification.':
        'የፈተና ሥነ ምግባር ማረጋገጫውን ያረጋግጡ።',
    'Could not load the digital library:': 'ዲጂታል ቤተ መጻሕፍቱን መጫን አልተቻለም፦',
    'Could not load this book:': 'ይህን መጽሐፍ መጫን አልተቻለም፦',
    'Could not sync learning progress:': 'የትምህርት እድገትን ማመሳሰል አልተቻለም፦',
    'Could not update offline book:': 'ከመስመር ውጭ የመጽሐፍ ማስቀመጫን ማዘመን አልተቻለም፦',
    'Current password': 'የአሁኑ የይለፍ ቃል',
    'Dark Mode (Night Mode)': 'ጨለማ ሁነታ (የሌሊት ሁነታ)',
    'Decrease font size': 'የፊደል መጠን ቀንስ',
    'Demo PIN': 'የሙከራ PIN',
    'Detailed answer review is unavailable for this saved attempt.':
        'ለዚህ የተቀመጠ ሙከራ ዝርዝር የመልስ ግምገማ አይገኝም።',
    'Dismiss': 'ዝጋ',
    'Edit name': 'ስም አርትዕ',
    'Edit security question': 'የደህንነት ጥያቄን አርትዕ',
    'Enter the invigilator session PIN.': 'የተቆጣጣሪውን የክፍለ ጊዜ PIN ያስገቡ።',
    'Exam Desk': 'የፈተና ዴስክ',
    'Exam unavailable': 'ፈተናው አይገኝም',
    'Excellent work — all answers are correct.': 'በጣም ጥሩ! ሁሉም መልሶች ትክክል ናቸው።',
    'Full name': 'ሙሉ ስም',
    'Go to question': 'ወደ ጥያቄ ይሂዱ',
    'Grade 8 Official Regional Ministry Examination':
        '8ኛ ክፍል ይፋዊ የክልል ሚኒስቴር ፈተና',
    'Grade 8 Regional Examination': '8ኛ ክፍል የክልል ፈተና',
    'Grid Palette': 'የፍርግርግ ምርጫ',
    'High Contrast': 'ከፍተኛ ንፅፅር',
    'I certify that I will follow examination rules and will not use unauthorized assistance.':
        'የፈተና ህጎችን እንደምከተልና ያልተፈቀደ እገዛ እንደማልጠቀም አረጋግጣለሁ።',
    'If playback cannot connect, Internet Connection Required for Video Streaming.':
        'ቪዲዮው መገናኘት ካልቻለ፣ ለማስተላለፍ የኢንተርኔት ግንኙነት ያስፈልጋል።',
    'Increase font size': 'የፊደል መጠን ጨምር',
    'Internet Connection Required for Video Streaming.':
        'ለቪዲዮ ማስተላለፍ የኢንተርኔት ግንኙነት ያስፈልጋል።',
    'Invalid URL Format': 'የURL ቅርጸቱ ትክክል አይደለም',
    'Key takeaways': 'ዋና ነጥቦች',
    'Learning data refreshed.': 'የትምህርት መረጃ ታድሷል።',
    'Learning progress synced.': 'የትምህርት እድገት ተመሳስሏል።',
    'Leave exam': 'ከፈተናው ውጣ',
    'Leave exam?': 'ከፈተናው መውጣት ይፈልጋሉ?',
    'Log out?': 'መውጣት ይፈልጋሉ?',
    'MCQs': 'ባለብዙ ምርጫ ጥያቄዎች',
    'MINISTRY OF EDUCATION • SOUTH WOLLO EXAMINATION BOARD':
        'የትምህርት ሚኒስቴር • ደቡብ ወሎ የፈተና ቦርድ',
    'Mins': 'ደቂቃ',
    'Name': 'ስም',
    'New password (12+ characters)': 'አዲስ የይለፍ ቃል (12+ ፊደላት)',
    'Next Chapter': 'ቀጣዩ ምዕራፍ',
    'No Regional Exam papers are published for this year.':
        'ለዚህ ዓመት የክልል ፈተና ወረቀቶች አልታተሙም።',
    'No past exams': 'ያለፉ ፈተናዎች የሉም',
    'Not assessed': 'አልተገመገመም',
    'Not assigned': 'አልተመደበም',
    'Not provided': 'አልተሰጠም',
    'Official Candidate Examination Pass': 'ይፋዊ የተፈታኝ መታወቂያ',
    'Offline - Connect to Internet to Read this uncached book.':
        'ከመስመር ውጭ ነው፤ ያልተቀመጠውን መጽሐፍ ለማንበብ ኢንተርኔት ያገናኙ።',
    'Offline Mode': 'ከመስመር ውጭ ሁነታ',
    'Offline Mode is active': 'ከመስመር ውጭ ሁነታ ንቁ ነው',
    'Saved Offline': 'ከመስመር ውጭ ተቀምጧል',
    'Saved Offline.': 'ከመስመር ውጭ ተቀምጧል።',
    'Removed from Offline storage': 'ከመስመር ውጭ ማከማቻ ተወግዷል',
    'Removed from Offline storage.': 'ከመስመር ውጭ ማከማቻ ተወግዷል።',
    'Download PDF': 'PDF አውርድ',
    'Download DOCX': 'DOCX አውርድ',
    'Step-by-Step Explanation': 'ደረጃ በደረጃ ማብራሪያ',
    'Cached': 'በመሸጎጫ ተቀምጧል',
    'Groq AI': 'Groq AI',
    'Offline Mode is active. Cached books remain available.':
        'ከመስመር ውጭ ሁነታ ንቁ ነው። የተቀመጡ መጻሕፍት ይገኛሉ።',
    'Offline Mode is active. Unsaved books need an internet connection.':
        'ከመስመር ውጭ ሁነታ ንቁ ነው። ያልተቀመጡ መጻሕፍት ኢንተርኔት ይፈልጋሉ።',
    'Open attached file': 'የተያያዘውን ፋይል ክፈት',
    'Open chapter list': 'የምዕራፎችን ዝርዝር ክፈት',
    'Previous Chapter': 'ቀዳሚው ምዕራፍ',
    'Profile update failed.': 'መገለጫውን ማዘመን አልተሳካም።',
    'Profile updated.': 'መገለጫው ታድሷል።',
    'Progress will not be submitted.': 'እድገትዎ አይመዘገብም።',
    'Question': 'ጥያቄ',
    'Questions': 'ጥያቄዎች',
    'Reading progress could not be saved:': 'የንባብ እድገትን ማስቀመጥ አልተቻለም፦',
    'Recovery question set': 'የመልሶ ማግኛ ጥያቄ ተዘጋጅቷል',
    'Remove chapter bookmark': 'የምዕራፉን ዕልባት አስወግድ',
    'Review': 'ገምግም',
    'Review & Explain This': 'ገምግም እና ይህን አብራራ',
    'Review questions': 'ጥያቄዎቹን ገምግም',
    'Role and status': 'ሚና እና ሁኔታ',
    'Roll No': 'የመዝገብ ቁጥር',
    'Room': 'ክፍል',
    'Save': 'አስቀምጥ',
    'Saved books are available without internet.':
        'የተቀመጡ መጻሕፍት ያለ ኢንተርኔት ይገኛሉ።',
    'Search books and notes': 'መጻሕፍትና ማስታወሻዎችን ፈልግ',
    'Security question': 'የደህንነት ጥያቄ',
    'Security question update failed.': 'የደህንነት ጥያቄውን ማዘመን አልተሳካም።',
    'Security question updated.': 'የደህንነት ጥያቄው ታድሷል።',
    'Start': 'ጀምር',
    'Stay': 'ቆይ',
    'Student analytics are available only for Grade 8 at MAU Community School.':
        'የተማሪ ትንታኔ በMAU Community School 8ኛ ክፍል ብቻ ይገኛል።',
    'Student · Active (read-only)': 'ተማሪ · ንቁ (ማየት ብቻ)',
    'Subject-calibrated countdown': 'በትምህርቱ መሠረት የተዘጋጀ ቆጣሪ',
    'Submit': 'አስገባ',
    'Submit exam?': 'ፈተናውን ማስገባት ይፈልጋሉ?',
    'TARGET EXAMINATION PAPER': 'የታለመው የፈተና ወረቀት',
    'The exam could not be unlocked. Check the PIN and try again.':
        'ፈተናውን መክፈት አልተቻለም። PIN-ውን ያረጋግጡና እንደገና ይሞክሩ።',
    'This book has no structured chapter text yet.':
        'ይህ መጽሐፍ ገና የተደራጀ የምዕራፍ ጽሑፍ የለውም።',
    'This exam has no questions yet.': 'ይህ ፈተና ገና ጥያቄዎች የሉትም።',
    'This will end your session and clear the active account from this device.':
        'ይህ ክፍለ ጊዜዎን ያቋርጣል፤ ንቁውን መለያም ከዚህ መሣሪያ ያስወግዳል።',
    'Try again': 'እንደገና ሞክር',
    'Unanswered': 'ያልተመለሰ',
    'Unlock & Start Examination': 'ክፈት እና ፈተናውን ጀምር',
    'Unlock Exam': 'ፈተናውን ክፈት',
    'Update': 'አዘምን',
    'Update security question': 'የደህንነት ጥያቄን አዘምን',
    'Use high contrast theme': 'ከፍተኛ ንፅፅር ገጽታን ተጠቀም',
    'Use standard theme': 'መደበኛ ገጽታን ተጠቀም',
    'Use the System Admin panel for administration.':
        'ለአስተዳደር የስርዓት አስተዳዳሪ ፓነሉን ይጠቀሙ።',
    'VERIFIED': 'የተረጋገጠ',
    'Verify your current password first.': 'መጀመሪያ የአሁኑን የይለፍ ቃል ያረጋግጡ።',
    'Video lesson': 'የቪዲዮ ትምህርት',
    'Watch lesson': 'ትምህርቱን ይመልከቱ',
    'Welcome': 'እንኳን ደህና መጡ',
    'Worked examples': 'የተሰሩ ምሳሌዎች',
    'books': 'መጻሕፍት',
    'days': 'ቀናት',
    'mastery': 'ብቃት',
    'min': 'ደቂቃ',
    'mins': 'ደቂቃዎች',
    'minutes': 'ደቂቃዎች',
    'of': 'ከ',
    'questions answered': 'የተመለሱ ጥያቄዎች',
    'quizzes': 'ፈተናዎች',
    'read': 'ተነብቧል',
    'unanswered': 'ያልተመለሱ',
    'videos': 'ቪዲዮዎች',
    'Turn light mode on': 'የብርሃን ሁነታን አብራ',
    'Turn dark mode on': 'ጨለማ ሁነታን አብራ',
    'Turn high contrast off': 'ከፍተኛ ንፅፅርን አጥፋ',
    'Turn high contrast on': 'ከፍተኛ ንፅፅርን አብራ',
    'Your Children': 'ልጆችዎ',
    'Family learning insights • MAU Community School':
        'የቤተሰብ የትምህርት መረጃ • የMAU ማህበረሰብ ትምህርት ቤት',
    'Not available': 'አይገኝም',
    'Readiness': 'ዝግጁነት',
    'At-Risk Alert': 'የአደጋ ስጋት ማስጠንቀቂያ',
    'assessment': 'ፈተና',
    'assessments': 'ፈተናዎች',
    'Awaiting System Admin approval': 'የስርዓት አስተዳዳሪ ማጽደቅን በመጠበቅ ላይ',
    'Request rejected': 'ጥያቄው ውድቅ ተደርጓል',
    'No approved children are linked yet. Submit a username request below.':
        'እስካሁን የጸደቀ ልጅ አልተገናኘም። ከታች የተጠቃሚ ስም ጥያቄ ያስገቡ።',
    'Requests remain pending until System Admin approval.':
        'ጥያቄዎች የስርዓት አስተዳዳሪ እስኪያጸድቃቸው ድረስ በመጠባበቅ ላይ ይቆያሉ።',
    'Selected child': 'የተመረጠው ልጅ',
    'View-Only Mode': 'የማየት ብቻ ሁነታ',
    'Parents can monitor progress only; quizzes and edits are disabled':
        'ወላጆች እድገትን ብቻ ማየት ይችላሉ፤ ፈተናዎችና ማስተካከያዎች ተሰናክለዋል።',
    'Overall Readiness': 'አጠቃላይ ዝግጁነት',
    'Support Alert': 'የድጋፍ ማስጠንቀቂያ',
    'recent low-scoring attempts.': 'የቅርብ ጊዜ ዝቅተኛ ውጤት ሙከራዎች።',
    'chapters assessed': 'የተገመገሙ ምዕራፎች',
    'No chapter results yet.': 'እስካሁን የምዕራፍ ውጤት የለም።',
    'Home Support Summary': 'የቤት ድጋፍ ማጠቃለያ',
    'No subjects currently need extra support at home.':
        'በአሁኑ ጊዜ ምንም ትምህርት ተጨማሪ የቤት ድጋፍ አይፈልግም።',
    'Provide extra practice in': 'ተጨማሪ ልምምድ ያድርጉ',
    'saved attempts': 'የተቀመጡ ሙከራዎች',
    'Recent Quiz & Exam Attempts': 'የቅርብ ጊዜ የፈተና ሙከራዎች',
    'Pending': 'በመጠባበቅ ላይ',
    'Active': 'ንቁ',
    'Rejected': 'ውድቅ ተደርጓል',
    'Parent Profile': 'የወላጅ መገለጫ',
    'Role & Status': 'ሚና እና ሁኔታ',
    'Linked children': 'የተገናኙ ልጆች',
    'Saved answers are never displayed.': 'የተቀመጡ መልሶች ፈጽሞ አይታዩም።',
    'Edit Parent Profile': 'የወላጅ መገለጫን አርትዕ',
    'New security answer': 'አዲስ የደህንነት መልስ',
    'Update failed.': 'ማዘመን አልተሳካም።',
    'Recovery question updated.': 'የመልሶ ማግኛ ጥያቄው ታድሷል።',
    'New passwords must match and be at least 12 characters.':
        'አዲሶቹ የይለፍ ቃሎች መመሳሰልና ቢያንስ 12 ቁምፊዎች መሆን አለባቸው።',
    'Password update failed.': 'የይለፍ ቃሉን ማዘመን አልተሳካም።',
    'Enter the student username.': 'የተማሪውን የተጠቃሚ ስም ያስገቡ።',
    'Link request sent. Pending System Admin approval.':
        'የማገናኘት ጥያቄው ተልኳል። የስርዓት አስተዳዳሪ ማጽደቅን ይጠብቁ።',
    'Student username': 'የተማሪ የተጠቃሚ ስም',
    'Send request': 'ጥያቄውን ላክ',
    'Weak topic': 'ደካማ ርዕስ',
    'Auto-Generated (<50%)': 'በራስ-ሰር የተዘጋጀ (<50%)',
    'Assigned by Teacher': 'በመምህር የተመደበ',
    'Triggered by': 'የተነሳው በ',
    'in': 'በ',
    'Teacher guidance': 'የመምህር መመሪያ',
    'Day': 'ቀን',
    'Attached Books & Videos': 'የተያያዙ መጻሕፍትና ቪዲዮዎች',
    'attached practice quizzes': 'የተያያዙ የልምምድ ፈተናዎች',
    'Chapter': 'ምዕራፍ',
    'Unit': 'ክፍል',
    'Results available': 'ውጤቶች ይገኛሉ',
    '6-Subject Mastery Map': 'የ6 ትምህርቶች ብቃት ካርታ',
    'Mastery is calculated from saved results and performance.':
        'ብቃት የሚሰላው ከተቀመጡ ውጤቶችና አፈጻጸም ነው።',
    'Expand a subject to review chapter results.':
        'የምዕራፍ ውጤቶችን ለማየት ትምህርቱን ያስፋፉ።',
    'Read-only adaptive roadmaps and completion progress.':
        'ሊቀየሩ የማይችሉ ተለዋዋጭ የጥናት መመሪያዎችና የማጠናቀቂያ እድገት።',
    'No teacher-assigned study plans are available yet.':
        'እስካሁን በመምህር የተመደበ የጥናት ዕቅድ የለም።',
    'No completed assessments are available.': 'የተጠናቀቁ ፈተናዎች አይገኙም።',
    'Link an approved child to view read-only insights.':
        'ሊታዩ የሚችሉ የእድገት መረጃዎችን ለማየት የጸደቀ ልጅ ያገናኙ።',
    'Link an approved child to view plans.': 'ዕቅዶችን ለማየት የጸደቀ ልጅ ያገናኙ።',
    'Study Plans': 'የጥናት ዕቅዶች',
  };
}

extension AppLocalizationContext on BuildContext {
  String tr(String english) => AppLocalizations.of(this).text(english);

  String localizedContent(String english, [String? amharic]) =>
      AppLocalizations.of(this).content(english, amharic);

  String localizedSubject(String canonicalSubject) =>
      AppLocalizations.of(this).subject(canonicalSubject);

  String localizedExamYear(String year) =>
      AppLocalizations.of(this).examYear(year);
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'en' || locale.languageCode == 'am';

  @override
  Future<AppLocalizations> load(Locale locale) async =>
      AppLocalizations(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}
