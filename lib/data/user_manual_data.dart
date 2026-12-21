import 'package:flutter/material.dart';
import '../theme/app_design.dart';

class ManualTopic {
  final String id;
  final int number;
  final IconData icon;
  final Color color;
  final Color bgColor;
  final String titleEn;
  final String titleHi;
  final String summaryEn;
  final String summaryHi;
  final List<String> stepsEn;
  final List<String> stepsHi;
  final String tipEn;
  final String tipHi;
  final List<String> visualChipsEn;
  final List<String> visualChipsHi;

  const ManualTopic({
    required this.id,
    required this.number,
    required this.icon,
    required this.color,
    required this.bgColor,
    required this.titleEn,
    required this.titleHi,
    required this.summaryEn,
    required this.summaryHi,
    required this.stepsEn,
    required this.stepsHi,
    required this.tipEn,
    required this.tipHi,
    required this.visualChipsEn,
    required this.visualChipsHi,
  });

  String title(bool hi) => hi ? titleHi : titleEn;
  String summary(bool hi) => hi ? summaryHi : summaryEn;
  List<String> steps(bool hi) => hi ? stepsHi : stepsEn;
  String tip(bool hi) => hi ? tipHi : tipEn;
  List<String> visualChips(bool hi) => hi ? visualChipsHi : visualChipsEn;
}

const List<ManualTopic> kUserManualTopics = [
  ManualTopic(
    id: 'registration_login',
    number: 1,
    icon: Icons.person_add_alt_1_rounded,
    color: AppDesign.primary,
    bgColor: AppDesign.purpleBg,
    titleEn: 'Registration & Login',
    titleHi: 'पंजीकरण और लॉगिन (Registration & Login)',
    summaryEn:
        'Set your profile name, 4-digit PIN, preferred app language, and exam stream completely offline.',
    summaryHi:
        'अपनी पसंद की भाषा (हिन्दी/English), नाम, 4-अंकों का PIN और लक्ष्य परीक्षा पूरी तरह ऑफ़लाइन सेट करें।',
    stepsEn: [
      'Open SmartDesk for the first time and choose Hindi or English at the top of the screen.',
      'Swipe through the welcome cards or tap Skip / Get Started to open the Registration Form.',
      'Optionally tap the profile circle to pick a photo from Gallery or Camera.',
      'Enter your Full Name and create a 4-digit security PIN, select your Target Stream, and tap Register & Access SmartDesk.',
      'If locked later, unlock via your 4-digit PIN or enabled Biometric authentication.',
    ],
    stepsHi: [
      'पहली बार SmartDesk खोलने पर सबसे ऊपर हिन्दी या English भाषा चुनें।',
      'स्वागत स्लाइड देखें या Skip / शुरू करें दबाकर पंजीकरण फॉर्म खोलें।',
      'चाहें तो प्रोफ़ाइल आइकन पर टैप करके गैलरी या कैमरा से फ़ोटो लगाएं।',
      'अपना पूरा नाम, 4-अंकों का सुरक्षा PIN और लक्ष्य परीक्षा चुनें, फिर रजिस्टर करें।',
      'लॉगआउट या ऐप लॉक होने पर अपने 4-अंकों के PIN या फ़िंगरप्रिंट से लॉगिन करें।',
    ],
    tipEn: 'Your PIN and profile stay 100% private in local device storage.',
    tipHi:
        'आपका PIN और प्रोफ़ाइल पूरी तरह आपके फ़ोन के लोकल स्टोरेज में सुरक्षित रहते हैं।',
    visualChipsEn: [
      'Language Toggle',
      '4-Digit PIN',
      'Target Stream',
      'Profile Photo'
    ],
    visualChipsHi: [
      'भाषा चयन',
      '4-अंकीय PIN',
      'लक्ष्य परीक्षा',
      'प्रोफ़ाइल फ़ोटो'
    ],
  ),
  ManualTopic(
    id: 'home_dashboard',
    number: 2,
    icon: Icons.home_rounded,
    color: AppDesign.primary,
    bgColor: AppDesign.purpleBg,
    titleEn: 'Home Dashboard',
    titleHi: 'होम डैशबोर्ड (Home Dashboard)',
    summaryEn:
        'Your daily command center with language switch, weather/AQI, exam countdown, alarms, reports & Continue Reading.',
    summaryHi:
        'होम स्क्रीन पर भाषा स्विच, मौसम/AQI, लक्ष्य परीक्षा काउंटडाउन, रिमाइंडर, अलार्म, रिपोर्ट और जारी पठन की सुविधा है।',
    stepsEn: [
      'Use the top EN / हिं button to switch the entire app between English and Hindi anytime.',
      'Tap the weather/city chip to view temperature, live clock, AQI badge, and open the Study Calendar.',
      'View Target Exam remaining days and upcoming Reminder / Next Alarm right from the top cards.',
      'Use the 2×2 tiles (Vault, E Book, Brain Games, Flashcards) and Instant Study Actions (Audio Recorder, AI Quiz, Import CSV, File Viewer).',
      'Pick up recent books or PDFs directly from Continue Reading below Instant Study Actions.',
    ],
    stepsHi: [
      'शीर्ष दाईं ओर EN / हिं बटन दबाकर पूरे ऐप की भाषा कभी भी बदलें।',
      'मौसम/शहर चिप पर टैप करके तापमान, लाइव समय, AQI और स्टडी कैलेंडर खोलें।',
      'लक्ष्य परीक्षा के शेष दिन और अगला अलार्म/रिमाइंडर सीधे होम कार्ड पर देखें।',
      'वॉल्ट, ई-बुक, ब्रेन गेम्स, फ्लैशकार्ड और ऑडियो रिकॉर्डर / AI क्विज़ / फ़ाइल व्यूअर तुरंत खोलें।',
      'त्वरित अध्ययन कार्य के ठीक नीचे "पढ़ना जारी रखें" से अपनी पुस्तकें वहीं से शुरू करें।',
    ],
    tipEn:
        'Pull down on the Home Screen to refresh all study stats, reminders, and weather.',
    tipHi:
        'सभी आंकड़े, रिमाइंडर और मौसम तुरंत अपडेट करने के लिए होम स्क्रीन को नीचे खींचकर रिफ़्रेश करें।',
    visualChipsEn: [
      'EN / हिं Toggle',
      'Exam Countdown',
      'Audio Recorder',
      'Continue Reading'
    ],
    visualChipsHi: [
      'EN / हिं स्विच',
      'परीक्षा काउंटडाउन',
      'ऑडियो रिकॉर्डर',
      'पढ़ना जारी रखें'
    ],
  ),
  ManualTopic(
    id: 'study_section',
    number: 3,
    icon: Icons.school_rounded,
    color: AppDesign.blueAccent,
    bgColor: AppDesign.blueBg,
    titleEn: 'Study Section',
    titleHi: 'अध्ययन अनुभाग (Study Section)',
    summaryEn:
        'Organize subjects, chapters, PDFs, Practice Quizzes, and your Mistake Bank in one structured workspace.',
    summaryHi:
        'विषयों, अध्यायों, PDF, प्रैक्टिस क्विज़ और गलतियों के बैंक (Mistake Bank) को एक जगह व्यवस्थित करें।',
    stepsEn: [
      'Tap the Study tab in the bottom navigation bar or open Study Dashboard from the sidebar.',
      'Browse subject categories and subcategories, or create new ones when Edit Mode is enabled.',
      'Attach PDFs or notes to any subject, switch to Quiz tab for Practice Quizzes & Mock Tests.',
      'Review wrong answers automatically saved in the Mistake Bank.',
    ],
    stepsHi: [
      'नीचे दिए गए "अध्ययन (Study)" टैब या साइडबार से स्टडी डैशबोर्ड खोलें।',
      'विषय और उप-विषय देखें या Edit Mode चालू करके नए विषय जोड़ें।',
      'किसी भी विषय में PDF व नोट्स जोड़ें, और Quiz टैब में जाकर Practice Quiz / Mock Test दें।',
      'गलत हुए प्रश्नों को Mistake Bank में जाकर दोबारा अभ्यास करें।',
    ],
    tipEn:
        'Practice Quiz moved from Home Shortcuts to here and the sidebar so your home stays clutter-free.',
    tipHi:
        'Practice Quiz पहले की तरह Study टैब और साइडबार मेनू में हमेशा उपलब्ध रहता है।',
    visualChipsEn: [
      'Subjects',
      'Subcategories',
      'Practice Quiz',
      'Mistake Bank'
    ],
    visualChipsHi: [
      'विषय श्रेणियाँ',
      'उप-विषय',
      'प्रैक्टिस क्विज़',
      'गलतियाँ बैंक'
    ],
  ),
  ManualTopic(
    id: 'exam_target',
    number: 4,
    icon: Icons.track_changes_rounded,
    color: AppDesign.primary,
    bgColor: AppDesign.purpleBg,
    titleEn: 'Exam Target',
    titleHi: 'लक्ष्य परीक्षा (Exam Target)',
    summaryEn:
        'Track countdown days and receive scheduled countdown notifications for your upcoming exams.',
    summaryHi:
        'अपनी आने वाली परीक्षाओं की तिथि सेट करें और शेष दिनों का काउंटडाउन व रिमाइंडर पाएं।',
    stepsEn: [
      'Tap the Target Exam card on Home or open Target Exam from the sidebar.',
      'Add an exam name, target exam date, and enable daily/countdown reminder alerts.',
      'SmartDesk shows exact Days Left on your dashboard and notifies you reliably.',
    ],
    stepsHi: [
      'होम स्क्रीन के लक्ष्य परीक्षा कार्ड या साइडबार से Target Exam खोलें।',
      'परीक्षा का नाम, परीक्षा की तारीख डालें और रिमाइंडर अलर्ट चालू करें।',
      'होम स्क्रीन पर बचे हुए दिन दिखेंगे और समय पर सूचना मिलेगी।',
    ],
    tipEn: 'You can track multiple target exams at once.',
    tipHi: 'आप एक साथ कई लक्ष्य परीक्षाओं का काउंटडाउन ट्रैक कर सकते हैं।',
    visualChipsEn: ['Days Left', 'Target Date', 'OS Alerts'],
    visualChipsHi: ['शेष दिन', 'परीक्षा तिथि', 'अलर्ट'],
  ),
  ManualTopic(
    id: 'syllabus_tracker',
    number: 5,
    icon: Icons.checklist_rtl_rounded,
    color: AppDesign.greenAccent,
    bgColor: AppDesign.greenBg,
    titleEn: 'Syllabus Tracker',
    titleHi: 'सिलेबस ट्रैकर (Syllabus Tracker)',
    summaryEn:
        'Check off completed syllabus topics, star high-priority chapters for revision, and add custom subjects.',
    summaryHi:
        'पूरे हो चुके सिलेबस टॉपिक पर टिक लगाएं, महत्वपूर्ण अध्यायों को स्टार करें और अपने विषय जोड़ें।',
    stepsEn: [
      'Open Syllabus Tracker from the Sidebar or Utility/Study workspace.',
      'Choose an exam preset or add your own custom exam and subject.',
      'Check completed topics and tap the Star icon to mark topics needing revision.',
    ],
    stepsHi: [
      'साइडबार या स्टडी अनुभाग से सिलेबस ट्रैकर खोलें।',
      'अपनी परीक्षा चुनें या नया कस्टम विषय/अध्याय जोड़ें।',
      'पूरे हुए टॉपिक्स पर चेकबॉक्स टिक करें और रिवीज़न के लिए स्टार चिह्नित करें।',
    ],
    tipEn: 'Progress % updates automatically and is included in Backups.',
    tipHi:
        'सिलेबस की प्रगति प्रतिशत अपने आप सहेजी जाती है और बैकअप में शामिल रहती है।',
    visualChipsEn: ['Topic Checklist', 'Revision Stars', 'Custom Exams'],
    visualChipsHi: ['टॉपिक चेकलिस्ट', 'रिवीज़न स्टार', 'कस्टम परीक्षा'],
  ),
  ManualTopic(
    id: 'reminders',
    number: 6,
    icon: Icons.notifications_active_rounded,
    color: AppDesign.primary,
    bgColor: AppDesign.purpleBg,
    titleEn: 'Reminders',
    titleHi: 'रिमाइंडर (Reminders)',
    summaryEn:
        'Create recurring study/exam/personal reminders with sound choices, snooze, missed tracking & notification controls.',
    summaryHi:
        'दैनिक, साप्ताहिक, मासिक या कस्टम दिनों वाले रिमाइंडर बनाएं और नोटिफिकेशन से ही स्नूज़ या पूर्ण करें।',
    stepsEn: [
      'Tap Reminder on Home or the top notification bell to open Reminders.',
      'Tap Add Reminder and enter Title, Description, Date & Time.',
      'Choose Category (Study, Exam, Revision, Personal, Custom), Repeat rule (Daily, Weekly, Monthly, Custom days), Sound & Snooze interval.',
      'Switch tabs between Upcoming, Completed / Missed, and History.',
      'Directly from the Android notification shade, tap Snooze, Turn Off, or Mark as Completed without opening the app.',
    ],
    stepsHi: [
      'होम स्क्रीन के रिमाइंडर कार्ड या ऊपरी घंटी आइकन से रिमाइंडर खोलें।',
      'नया रिमाइंडर जोड़ें दबाएं और शीर्षक, विवरण, तारीख व समय भरें।',
      'श्रेणी (Study, Exam, Revision, Personal, Custom), दोहराव (दैनिक/साप्ताहिक/मासिक/कस्टम दिन) और ध्वनि चुनें।',
      'आगामी, पूर्ण/छूटे हुए (Completed/Missed) और इतिहास टैब देखें।',
      'नोटिफिकेशन पैनल से सीधे ऐप खोले बिना स्नूज़, बंद या पूर्ण (Mark Completed) करें।',
    ],
    tipEn:
        'All reminders are persisted in SQLite and automatically restored after device restart.',
    tipHi:
        'सभी रिमाइंडर डेटाबेस में सुरक्षित रहते हैं और फ़ोन रीस्टार्ट के बाद भी सक्रिय रहते हैं।',
    visualChipsEn: [
      'Daily/Weekly/Monthly',
      'Categories',
      'Snooze',
      'Notification Actions'
    ],
    visualChipsHi: ['आवर्ती नियम', 'श्रेणियाँ', 'स्नूज़', 'नोटिफिकेशन एक्शन'],
  ),
  ManualTopic(
    id: 'alarm',
    number: 7,
    icon: Icons.alarm_rounded,
    color: AppDesign.greenAccent,
    bgColor: AppDesign.greenBg,
    titleEn: 'Alarm',
    titleHi: 'अलार्म (Alarm)',
    summaryEn:
        'Reliable multi-alarm scheduler with custom Android ringtones, volume control, repeat days & notification Stop/Snooze.',
    summaryHi:
        'कस्टम रिंगटोन, आवाज़ नियंत्रण, दोहराव दिनों और नोटिफिकेशन से Stop/Snooze सुविधा वाला अलार्म सिस्टम।',
    stepsEn: [
      'Tap Set Alarm on Home or open Alarms from the Sidebar / Reminders Hub.',
      'Tap New Alarm, choose Time, Label, Repeat Days, Ringtone from your device, Volume level, and Snooze minutes.',
      'Toggle any alarm ON/OFF anytime; the Next Upcoming Alarm appears right on Home Screen.',
      'When ringing, use Stop Alarm or Snooze directly on the notification panel without launching the app.',
      'Grant Exact Alarm & Notification permissions if prompted on Android 12+.',
    ],
    stepsHi: [
      'होम पर Set Alarm या साइडबार से अलार्म खोलें।',
      'नया अलार्म चुनकर समय, नाम, सप्ताह के दोहराव दिन, फ़ोन की रिंगटोन, वॉल्यूम और स्नूज़ मिनट सेट करें।',
      'स्विच से किसी भी अलार्म को चालू या बंद करें; अगला अलार्म होम स्क्रीन पर दिखता है।',
      'अलार्म बजने पर नोटिफिकेशन पैनल से ही Stop Alarm, Dismiss या Snooze दबाएं।',
      'समय पर अलार्म के लिए Exact Alarm और Notification की अनुमति अवश्य दें।',
    ],
    tipEn:
        'Dismissed or stopped alarms immediately update the local database so they do not re-trigger.',
    tipHi:
        'बंद किए गए अलार्म तुरंत डेटाबेस में अपडेट हो जाते हैं ताकि दोबारा अनचाहे न बजें।',
    visualChipsEn: [
      'Multiple Alarms',
      'Ringtone & Volume',
      'Exact Alarm',
      'Stop in Notif'
    ],
    visualChipsHi: [
      'मल्टी-अलार्म',
      'रिंगटोन/आवाज़',
      'एक्ज़ैक्ट अलार्म',
      'नोटिफिकेशन बंद'
    ],
  ),
  ManualTopic(
    id: 'audio_recorder',
    number: 8,
    icon: Icons.mic_rounded,
    color: AppDesign.primary,
    bgColor: AppDesign.purpleBg,
    titleEn: 'Audio Recorder',
    titleHi: 'ऑडियो रिकॉर्डर (Audio Recorder)',
    summaryEn:
        'Record voice notes & lectures with accurate HH:MM:SS timer, Pause/Resume, background service & playback.',
    summaryHi:
        'सटीक HH:MM:SS टाइमर, पॉज़/रीज़्यूम, बैकग्राउंड रिकॉर्डिंग और प्लेबैक के साथ लेक्चर वॉयस नोट्स रिकॉर्ड करें।',
    stepsEn: [
      'Tap Audio Recorder directly from Home Screen Instant Study Actions.',
      'Grant Microphone permission when asked and tap Start to begin recording.',
      'Watch the live HH:MM:SS elapsed timer — it stays accurate during Pause/Resume, rotation, and background recording.',
      'Tap Stop & Save, optionally give the recording a name, and inspect History below.',
      'Play recordings with speed control (0.75x–2x), Rename, Delete, or Share audio files.',
    ],
    stepsHi: [
      'होम स्क्रीन के "त्वरित अध्ययन कार्य" से सीधे ऑडियो रिकॉर्डर खोलें।',
      'माइक्रोफ़ोन अनुमति देकर रिकॉर्डिंग शुरू करें।',
      'लाइव HH:MM:SS टाइमर पॉज़/रीज़्यूम, स्क्रीन रोटेशन और ऐप बैकग्राउंड में जाने पर भी सटीक चलता है।',
      'रोककर सहेजें पर टैप करें और नीचे अपनी रिकॉर्डिंग हिस्ट्री देखें।',
      'स्पीड कंट्रोल के साथ सुनें, नाम बदलें (Rename), हटाएं या साझा (Share) करें।',
    ],
    tipEn:
        'A foreground notification keeps your lecture recording alive safely even if you switch apps.',
    tipHi:
        'ऐप बदलने या स्क्रीन बंद होने पर भी फ़ोरग्राउंड सेवा रिकॉर्डिंग को सुरक्षित रखती है।',
    visualChipsEn: [
      'HH:MM:SS Timer',
      'Pause / Resume',
      'Playback Speed',
      'Share Audio'
    ],
    visualChipsHi: [
      'HH:MM:SS टाइमर',
      'पॉज़ / रीज़्यूम',
      'स्पीड प्लेबैक',
      'साझा करें'
    ],
  ),
  ManualTopic(
    id: 'stopwatch',
    number: 9,
    icon: Icons.timer_rounded,
    color: AppDesign.blueAccent,
    bgColor: AppDesign.blueBg,
    titleEn: 'Stopwatch',
    titleHi: 'स्टॉपवॉच (Stopwatch)',
    summaryEn:
        'Precision HH:MM:SS.mmm stopwatch with unlimited Laps, Fastest/Slowest highlights & background timekeeping.',
    summaryHi:
        'मिलीसेकंड सटीकता, लैप रिकॉर्ड, सबसे तेज़/धीमे लैप और बैकग्राउंड समर्थन वाली स्टॉपवॉच।',
    stepsEn: [
      'Open Stopwatch from the Utility Hub or Sidebar Study Tools / Utilities.',
      'Tap Start to begin elapsed tracking accurate to milliseconds, even if the app goes to background.',
      'Tap Lap to record split times; Fastest (green) and Slowest (orange) laps are highlighted automatically.',
      'Use Pause, Resume, Reset, or save sessions to your study log.',
    ],
    stepsHi: [
      'यूटिलिटी हब या साइडबार से स्टॉपवॉच खोलें।',
      'Start दबाएं; यह बैकग्राउंड में जाने पर भी वास्तविक समय से मिलीसेकंड तक सटीक गणना करती है।',
      'Lap बटन से विभाजित समय रिकॉर्ड करें; सबसे तेज़ और सबसे धीमा लैप स्वतः चिह्नित होता है।',
      'Pause, Resume, Reset करें या सत्र को स्टडी लॉग में सहेजें।',
    ],
    tipEn:
        'Uses system wall-clock timestamps so background time is never lost.',
    tipHi:
        'यह सिस्टम वॉल-क्लॉक समय का उपयोग करती है, जिससे टाइमर कभी फ्रीज़ नहीं होता।',
    visualChipsEn: [
      'HH:MM:SS.mmm',
      'Lap Splits',
      'Fastest/Slowest',
      'Background Sync'
    ],
    visualChipsHi: [
      'मिलीसेकंड',
      'लैप इतिहास',
      'सबसे तेज़/धीमा',
      'बैकग्राउंड सटीक'
    ],
  ),
  ManualTopic(
    id: 'currency_converter',
    number: 10,
    icon: Icons.currency_exchange_rounded,
    color: AppDesign.greenAccent,
    bgColor: AppDesign.greenBg,
    titleEn: 'Currency Converter',
    titleHi: 'मुद्रा परिवर्तक (Currency Converter)',
    summaryEn:
        'Convert between major world currencies offline/online inside Unit Converters.',
    summaryHi:
        'यूनिट कन्वर्टर के भीतर प्रमुख विश्व मुद्राओं (INR, USD, EUR आदि) को बदलें।',
    stepsEn: [
      'Open Currency Converter from the Sidebar Utilities group or Utility Hub -> Converters.',
      'Select Source and Target currencies and enter the amount to view instant conversion.',
    ],
    stepsHi: [
      'साइडबार के Utilities समूह या Utility Hub -> Converters से मुद्रा परिवर्तक खोलें।',
      'स्रोत और लक्ष्य मुद्रा चुनें व राशि डालकर तुरंत परिणाम देखें।',
    ],
    tipEn:
        'Offline reference rates are always built in, even without internet.',
    tipHi: 'बिना इंटरनेट के भी ऑफ़लाइन संदर्भ दरें उपलब्ध रहती हैं।',
    visualChipsEn: ['INR / USD / EUR', 'Swap Currencies'],
    visualChipsHi: ['मुद्रा विनिमय', 'ऑफ़लाइन दरें'],
  ),
  ManualTopic(
    id: 'qr_generator',
    number: 11,
    icon: Icons.qr_code_2_rounded,
    color: AppDesign.primary,
    bgColor: AppDesign.purpleBg,
    titleEn: 'QR Code Generator',
    titleHi: 'QR कोड जनरेटर (QR Generator)',
    summaryEn:
        'Generate, save, and share custom QR codes for notes, URLs, contacts, or study links.',
    summaryHi:
        'नोट्स, लिंक या टेक्स्ट के लिए कस्टम QR कोड बनाएं, सहेजें और साझा करें।',
    stepsEn: [
      'Open QR Code Generator from Utility Hub or the Sidebar.',
      'Type any text, link, or study resource note and label it.',
      'Save it locally (included in Backups) or export/share as an image.',
    ],
    stepsHi: [
      'साइडबार या यूटिलिटी हब से QR कोड जनरेटर खोलें।',
      'कोई भी टेक्स्ट, लिंक या नोट लिखें और लेबल दें।',
      'QR कोड को स्थानीय रूप से सहेजें या छवि के रूप में साझा करें।',
    ],
    tipEn: 'All saved QR codes are preserved across backups.',
    tipHi: 'सहेजे गए सभी QR कोड डेटा बैकअप में सुरक्षित रहते हैं।',
    visualChipsEn: ['Generate QR', 'Save Locally', 'Share PNG'],
    visualChipsHi: ['QR बनाएं', 'सहेजें', 'PNG साझा'],
  ),
  ManualTopic(
    id: 'age_calculator',
    number: 12,
    icon: Icons.cake_rounded,
    color: AppDesign.orangeAccent,
    bgColor: AppDesign.orangeBg,
    titleEn: 'Age Calculator',
    titleHi: 'आयु कैलकुलेटर (Age Calculator)',
    summaryEn:
        'Calculate exact age in years, months, days for exam eligibility cutoff dates.',
    summaryHi:
        'प्रतियोगी परीक्षाओं की आयु सीमा जांचने के लिए जन्मतिथि से सटीक वर्ष, माह और दिन निकालें।',
    stepsEn: [
      'Open Age Calculator from Sidebar Utilities or Utility Hub -> Calculator.',
      'Pick Date of Birth and Target / As-Of Date (useful for SSC/UPSC/Railway age cutoffs).',
      'Read exact years, months, and remaining days instantly.',
    ],
    stepsHi: [
      'साइडबार या यूटिलिटी हब से आयु कैलकुलेटर खोलें।',
      'जन्म तिथि और परीक्षा कटऑफ तिथि चुनें।',
      'तुरंत सटीक वर्ष, महीने और दिन देखें।',
    ],
    tipEn: 'Ideal for verifying government exam age criteria quickly.',
    tipHi: 'सरकारी परीक्षाओं की आयु पात्रता जांचने के लिए अत्यंत उपयोगी।',
    visualChipsEn: ['DOB Picker', 'Exam Cutoff Date'],
    visualChipsHi: ['जन्मतिथि', 'परीक्षा आयु पात्रता'],
  ),
  ManualTopic(
    id: 'bmi_calculator',
    number: 13,
    icon: Icons.monitor_weight_rounded,
    color: AppDesign.blueAccent,
    bgColor: AppDesign.blueBg,
    titleEn: 'BMI Calculator',
    titleHi: 'BMI कैलकुलेटर (BMI Calculator)',
    summaryEn:
        'Check Body Mass Index using Metric (cm/kg) or Imperial (ft/in/kg) units.',
    summaryHi:
        'सेंटीमीटर/किग्रा या फीट/इंच से बॉडी मास इंडेक्स (BMI) और स्वास्थ्य श्रेणी जानें।',
    stepsEn: [
      'Open BMI Calculator from Sidebar Utilities.',
      'Choose cm or ft/in, enter height & weight, and inspect your BMI score and category.',
    ],
    stepsHi: [
      'साइडबार के उपयोगी टूल्स से BMI कैलकुलेटर खोलें।',
      'अपनी ऊँचाई और वजन दर्ज करें और तुरंत BMI परिणाम देखें।',
    ],
    tipEn: 'Useful for Defence, Police, and physical exam preparation.',
    tipHi:
        'रक्षा, पुलिस और शारीरिक परीक्षा की तैयारी करने वाले छात्रों के लिए उपयोगी।',
    visualChipsEn: ['Metric & Imperial', 'Health Range'],
    visualChipsHi: ['मीट्रिक व फीट', 'स्वास्थ्य स्तर'],
  ),
  ManualTopic(
    id: 'gk_games',
    number: 14,
    icon: Icons.public_rounded,
    color: AppDesign.greenAccent,
    bgColor: AppDesign.greenBg,
    titleEn: 'GK Games (Hindi & English)',
    titleHi: 'सामान्य ज्ञान गेम्स (GK Games)',
    summaryEn:
        'Play bilingual GK quizzes across 8 categories or import CSV/XLSX/JSON questions offline.',
    summaryHi:
        '8 श्रेणियों में हिन्दी और अंग्रेजी GK क्विज़ खेलें और CSV/XLSX/JSON से नए प्रश्न आयात करें।',
    stepsEn: [
      'Open GK Games from Brain Games or Sidebar -> Study & Exams -> GK Games.',
      'Toggle between हिंदी / EN anytime and choose Difficulty (Easy, Medium, Hard).',
      'Select from 8 categories: इतिहास, भूगोल, विज्ञान, भारतीय संविधान, खेल, करेंट अफेयर्स, सामान्य ज्ञान, महत्वपूर्ण दिवस.',
      'Review detailed explanations after each answer and check your Personal History tab.',
      'Tap Upload to preview, detect duplicates, edit, or import custom GK banks from CSV, XLSX, or JSON.',
    ],
    stepsHi: [
      'ब्रेन गेम्स या साइडबार से GK गेम्स खोलें।',
      'ऊपर दिए अनुवाद बटन से हिंदी / English चुनें और कठिनाई स्तर तय करें।',
      'सभी 8 श्रेणियों (इतिहास, भूगोल, विज्ञान, भारतीय संविधान, खेल, करेंट अफेयर्स, सामान्य ज्ञान, महत्वपूर्ण दिवस) में अभ्यास करें।',
      'प्रत्येक उत्तर के बाद व्याख्या पढ़ें और इतिहास टैब में अपना स्कोर देखें।',
      'CSV / XLSX / JSON से नए प्रश्न प्रीव्यू और डुप्लिकेट जाँच के बाद आयात करें।',
    ],
    tipEn:
        'Duplicate import detection protects existing questions from accidental overwrites.',
    tipHi: 'आयात के समय डुप्लिकेट जाँच पुराने प्रश्नों को सुरक्षित रखती है।',
    visualChipsEn: [
      '8 GK Topics',
      'EN & हिंदी',
      'CSV / XLSX / JSON',
      'Explanations'
    ],
    visualChipsHi: [
      '8 विषय',
      'हिंदी व अंग्रेजी',
      'CSV/XLSX/JSON',
      'सविस्तार व्याख्या'
    ],
  ),
  ManualTopic(
    id: 'reasoning_games',
    number: 15,
    icon: Icons.psychology_rounded,
    color: AppDesign.primary,
    bgColor: AppDesign.purpleBg,
    titleEn: 'Reasoning Games',
    titleHi: 'रीज़निंग गेम्स (Reasoning Games)',
    summaryEn:
        '20 bilingual visual & analytical reasoning categories with hints, shortcut tricks, timer & question import.',
    summaryHi:
        '20 हिन्दी और अंग्रेजी रीज़निंग श्रेणियाँ — शॉर्टकट ट्रिक, संकेत, टाइमर और प्रश्न आयात सहित।',
    stepsEn: [
      'Open Reasoning Games from Brain Games or the Sidebar.',
      'Select English or Hindi, filter by Target Exam, and choose a category (Number Series, Syllogism, Blood Relations, Non-Verbal, etc.).',
      'Use Hints and Shortcut Tricks while learning, unlock harder levels, and review full answers at session end.',
      'Use the Imported tab to upload CSV, XLSX, or JSON files with duplicate detection & edit/delete control.',
    ],
    stepsHi: [
      'ब्रेन गेम्स या साइडबार से रीज़निंग गेम्स खोलें।',
      'हिन्दी या अंग्रेजी भाषा चुनें, लक्ष्य परीक्षा फ़िल्टर करें और कोई श्रेणी चुनें।',
      'कठिन प्रश्नों पर Hint और Shortcut Trick देखें व सत्र के बाद पूरी समीक्षा करें।',
      'Imported टैब से CSV / XLSX / JSON प्रश्न आयात, संपादित या डिलीट करें।',
    ],
    tipEn:
        'Visual panels assist Syllogism, Venn Diagrams, Mirror/Water images, Dice & Paper Folding.',
    tipHi:
        'वेन आरेख, न्याय निगमन, दर्पण/जल प्रतिबिंब व पासा प्रश्नों के लिए विशेष विज़ुअल पैनल मिलते हैं।',
    visualChipsEn: [
      '20 Categories',
      'Hints & Tricks',
      'Answer Review',
      'Import Questions'
    ],
    visualChipsHi: [
      '20 श्रेणियाँ',
      'संकेत व ट्रिक',
      'उत्तर समीक्षा',
      'प्रश्न आयात'
    ],
  ),
  ManualTopic(
    id: 'flashcards',
    number: 16,
    icon: Icons.style_rounded,
    color: AppDesign.blueAccent,
    bgColor: AppDesign.blueBg,
    titleEn: 'Flashcards',
    titleHi: 'फ्लैशकार्ड (Flashcards)',
    summaryEn:
        'Spaced-repetition SM-2 flashcards for formulas, vocabulary, and quick recall.',
    summaryHi:
        'सूत्रों, शब्दावली और त्वरित रिवीज़न के लिए स्पेस्ड-रेपिटिशन फ्लैशकार्ड।',
    stepsEn: [
      'Tap Flashcards from Home or Sidebar -> Study & Exams.',
      'Tap a card to flip Front -> Back, rate recall (Easy / Good / Again), or create new decks.',
    ],
    stepsHi: [
      'होम या साइडबार से फ्लैशकार्ड खोलें।',
      'उत्तर देखने के लिए कार्ड पर टैप करें और याद रहने के अनुसार रेटिंग चुनें।',
    ],
    tipEn: 'Review cards scheduled Today first for maximum memory retention.',
    tipHi: 'बेहतर स्मरण के लिए आज निर्धारित (Due) कार्ड सबसे पहले दोहराएं।',
    visualChipsEn: ['Tap to Flip', 'SM-2 Intervals'],
    visualChipsHi: ['फ्लिप कार्ड', 'स्मृति अंतराल'],
  ),
  ManualTopic(
    id: 'ebook_reader',
    number: 17,
    icon: Icons.menu_book_rounded,
    color: AppDesign.greenAccent,
    bgColor: AppDesign.greenBg,
    titleEn: 'E-Book Reader',
    titleHi: 'ई-बुक रीडर (E-Book Reader)',
    summaryEn:
        'Build an offline PDF/image bookshelf with automatic page memory syncing to Continue Reading.',
    summaryHi:
        'अपनी PDF व इमेज किताबों की ऑफ़लाइन लाइब्रेरी बनाएं जहाँ अंतिम पढ़ा गया पृष्ठ स्वतः सहेजा जाता है।',
    stepsEn: [
      'Open E Book from Home or the Sidebar.',
      'Import PDF books or multi-page chapter photos.',
      'As you read, your last page & percentage save automatically to Continue Reading on Home Screen.',
    ],
    stepsHi: [
      'होम या साइडबार से ई-बुक लाइब्रेरी खोलें।',
      'PDF पुस्तकें या नोट्स की तस्वीरें इम्पोर्ट करें।',
      'पढ़ते समय आपका अंतिम पृष्ठ और प्रगति प्रतिशत स्वतः होम के Continue Reading में जुड़ जाता है।',
    ],
    tipEn:
        'Switch between Clear, Sepia, and Night eye-comfort modes while reading.',
    tipHi: 'आँखों के आराम के लिए दिन, सेपिया और नाइट रीडिंग फ़िल्टर बदलें।',
    visualChipsEn: ['PDF & Image Books', 'Auto Bookmark', 'Continue Reading'],
    visualChipsHi: ['PDF व इमेज बुक्स', 'ऑटो बुकमार्क', 'जारी पठन'],
  ),
  ManualTopic(
    id: 'pdf_viewer',
    number: 18,
    icon: Icons.picture_as_pdf_rounded,
    color: AppDesign.roseAccent,
    bgColor: AppDesign.roseBg,
    titleEn: 'PDF Viewer',
    titleHi: 'PDF व्यूअर (PDF Viewer)',
    summaryEn:
        'Fast PDF reading with zoom, text search, eye-comfort filters, page notes & position restore.',
    summaryHi:
        'ज़ूम, टेक्स्ट खोज, नाइट/सेपिया मोड, पेज नोट्स और अंतिम पृष्ठ से शुरू करने वाला तेज़ PDF व्यूअर।',
    stepsEn: [
      'Open any PDF from Vault, Study Notes, File Viewer, or external file apps.',
      'Use top toolbar icons to Search inside the PDF, switch vertical/horizontal scroll, or add Notes.',
      'Your last page is saved locally and restored automatically when reopened.',
    ],
    stepsHi: [
      'वॉल्ट, स्टडी या फ़ाइल व्यूअर से कोई भी PDF खोलें।',
      'ऊपर दिए टूलबार से टेक्स्ट खोजें, पेज नोट्स जोड़ें या रीडिंग मोड बदलें।',
      'दोबारा खोलने पर PDF सीधे आपके अंतिम पढ़े गए पृष्ठ पर खुलेगी।',
    ],
    tipEn:
        'Tap the Edit icon or use PDF Edit Library to annotate or rearrange pages.',
    tipHi:
        'हाइलाइट, ड्रा या पेज एडिट करने के लिए PDF एडिट लाइब्रेरी का उपयोग करें।',
    visualChipsEn: ['In-PDF Search', 'Eye Filters', 'Page Notes'],
    visualChipsHi: ['टेक्स्ट खोज', 'आँख फ़िल्टर', 'पेज नोट्स'],
  ),
  ManualTopic(
    id: 'word_viewer',
    number: 19,
    icon: Icons.description_rounded,
    color: AppDesign.blueAccent,
    bgColor: AppDesign.blueBg,
    titleEn: 'Word Viewer (.docx)',
    titleHi: 'वर्ड व्यूअर (Word Viewer)',
    summaryEn:
        'Formatted DOCX reader rendering headings, bold/italic styles, colors, lists, tables, headers/footers & embedded images.',
    summaryHi:
        'हेडिंग, रंगीन फ़ॉन्ट, बुलेट/नंबरिंग लिस्ट, तालिकाएँ (Tables), चित्र और पेज ब्रेक के साथ DOCX व्यूअर।',
    stepsEn: [
      'Open File Viewer -> Word Viewer from the Sidebar or pick any .docx file.',
      'View structured headings, formatted paragraphs, embedded images, bulleted/numbered lists, and styled tables.',
      'Use toolbar controls to Zoom text, Search inside the document, or jump between page sections.',
      'Legacy binary .doc files show a clear unsupported format notice with conversion guidance.',
    ],
    stepsHi: [
      'साइडबार से वर्ड व्यूअर या फ़ाइल व्यूअर में जाकर कोई भी .docx फ़ाइल चुनें।',
      'फ़ॉर्मेटेड पैराग्राफ, चित्र, बुलेट लिस्ट, टेबल और हेडर/फुटर साफ लेआउट में पढ़ें।',
      'ज़ूम नियंत्रण से आकार बढ़ाएं-घटाएं या दस्तावेज़ में शब्द खोजें।',
      'पुरानी बाइनरी .doc फ़ाइलों पर स्पष्ट सूचना दिखती है कि पहले .docx में सहेजें।',
    ],
    tipEn:
        'You can also convert .docx files to clean PDFs using Word to PDF Converter.',
    tipHi:
        'आप Word to PDF Converter से किसी भी .docx को PDF में भी बदल सकते हैं।',
    visualChipsEn: ['Tables & Images', 'Lists & Headings', 'Zoom & Search'],
    visualChipsHi: ['टेबल व चित्र', 'लिस्ट व हेडिंग', 'ज़ूम व खोज'],
  ),
  ManualTopic(
    id: 'excel_viewer',
    number: 20,
    icon: Icons.table_chart_rounded,
    color: AppDesign.greenAccent,
    bgColor: AppDesign.greenBg,
    titleEn: 'Excel Viewer (.xlsx / .csv)',
    titleHi: 'एक्सेल व्यूअर (Excel Viewer)',
    summaryEn:
        'Multi-sheet spreadsheet grid reader with horizontal/vertical scroll and CSV support.',
    summaryHi:
        'कई शीट (Tabs), पंक्ति-स्तंभ ग्रिड और CSV समर्थन के साथ एक्सेल शीट व्यूअर।',
    stepsEn: [
      'Open Excel Viewer from Sidebar -> Document Tools.',
      'Pick any .xlsx or .csv file to inspect multiple worksheets smoothly.',
      'Switch sheet tabs at the top and search or zoom values cleanly.',
    ],
    stepsHi: [
      'साइडबार से एक्सेल व्यूअर खोलें और .xlsx या .csv फ़ाइल चुनें।',
      'शीर्ष शीट टैब बदलकर अलग-अलग वर्कशीट देखें।',
    ],
    tipEn: 'SmartDesk can also import question banks from Excel and CSV.',
    tipHi:
        'आप Excel और CSV फ़ाइलों से सीधे क्विज़ प्रश्न बैंक भी इम्पोर्ट कर सकते हैं।',
    visualChipsEn: ['Multi-Sheet', 'CSV & XLSX'],
    visualChipsHi: ['मल्टी-शीट', 'CSV व XLSX'],
  ),
  ManualTopic(
    id: 'ppt_viewer',
    number: 21,
    icon: Icons.slideshow_rounded,
    color: AppDesign.orangeAccent,
    bgColor: AppDesign.orangeBg,
    titleEn: 'PowerPoint Viewer (.pptx)',
    titleHi: 'पावरपॉइंट व्यूअर (PowerPoint Viewer)',
    summaryEn:
        'Slide-by-slide presentation reader with fullscreen mode, embedded slide visuals & saved slide memory.',
    summaryHi:
        'स्लाइड-दर-स्लाइड प्रस्तुति, फुलस्क्रीन मोड और अंतिम स्लाइड नंबर सहेजने वाला PPTX व्यूअर।',
    stepsEn: [
      'Open PowerPoint Viewer from Sidebar or open any .pptx file.',
      'Navigate slides smoothly, enter Fullscreen presentation mode, and zoom slide content.',
      'When using Recent Files, "Remove from Recent" immediately removes the PPTX shortcut without deleting the original file.',
    ],
    stepsHi: [
      'साइडबार से पावरपॉइंट व्यूअर खोलें या कोई .pptx फ़ाइल चुनें।',
      'स्लाइड आगे-पीछे करें और फुलस्क्रीन मोड में पढ़ें।',
      'हालिया फ़ाइलों (Recent) से हटाने पर मूल फ़ाइल सुरक्षित रहती है और सूची तुरंत अपडेट होती है।',
    ],
    tipEn: 'Reopening resumes at your last viewed slide number.',
    tipHi: 'दोबारा खोलने पर प्रस्तुति आपकी पिछली पढ़ी गई स्लाइड से खुलती है।',
    visualChipsEn: ['Slide Navigation', 'Fullscreen Mode'],
    visualChipsHi: ['स्लाइड व्यू', 'फुलस्क्रीन'],
  ),
  ManualTopic(
    id: 'pdf_edit_library',
    number: 22,
    icon: Icons.edit_document,
    color: AppDesign.primary,
    bgColor: AppDesign.purpleBg,
    titleEn: 'PDF Editing Library',
    titleHi: 'PDF एडिट लाइब्रेरी (PDF Editing Library)',
    summaryEn:
        'Annotate, highlight, underline, draw, sign, add text boxes/watermarks, rotate, reorder, extract, split & merge PDFs.',
    summaryHi:
        'PDF पर हाइलाइट, रेखांकन, ड्रा, हस्ताक्षर, टेक्स्ट ओवरले, वॉटरमार्क, पेज घुमाना/हटाना और मर्ज/स्प्लिट करें।',
    stepsEn: [
      'Open PDF Edit Library from Sidebar -> Document & File Tools.',
      'Pick a PDF file to enter Edit Studio.',
      'Add Highlights, Underlines, Comments, Freehand Drawings, Saved Signatures, Text Overlays, or Watermarks on any page.',
      'Open Page Organizer to Rotate, Reorder, Delete, Extract selected pages, Split ranges, or Merge multiple PDFs.',
      'Tap Save Copy to write a new edited PDF (preserving the original safely) and Share anytime.',
    ],
    stepsHi: [
      'साइडबार से "PDF एडिट लाइब्रेरी" खोलें और एक PDF चुनें।',
      'किसी भी पृष्ठ पर हाइलाइट, अंडरलाइन, टिप्पणी (Comment), ड्राइंग, हस्ताक्षर (Signature) या टेक्स्ट बॉक्स जोड़ें।',
      'पेज मैनेजर से पृष्ठ घुमाएं (Rotate), क्रम बदलें, डिलीट करें, पेज निकालें, मर्ज या स्प्लिट करें।',
      'मूल फ़ाइल को सुरक्षित रखते हुए "नई कॉपी सहेजें (Save Copy)" चुनें और तुरंत शेयर करें।',
    ],
    tipEn:
        'Note: In-stream reflow text rewriting of baked glyphs inside arbitrary PDFs is unsupported offline; Text Overlays & Annotations are written cleanly as new PDF elements.',
    tipHi:
        'ध्यान दें: पहले से छपे PDF टेक्स्ट को रीफ़्लो एडिट करना ऑफ़लाइन संभव नहीं है, इसके लिए नया टेक्स्ट बॉक्स व एनोटेशन जोड़ा जाता है।',
    visualChipsEn: [
      'Annotate & Draw',
      'Signatures',
      'Rotate / Reorder',
      'Merge & Split'
    ],
    visualChipsHi: [
      'हाइलाइट व ड्रा',
      'हस्ताक्षर',
      'पेज क्रम/रोटेट',
      'मर्ज व स्प्लिट'
    ],
  ),
  ManualTopic(
    id: 'backup_restore',
    number: 23,
    icon: Icons.cloud_sync_rounded,
    color: AppDesign.blueAccent,
    bgColor: AppDesign.blueBg,
    titleEn: 'Backup & Restore',
    titleHi: 'बैकअप और रीस्टोर (Backup & Restore)',
    summaryEn:
        'Versioned, SHA-256 verified, optionally password-encrypted backups with Android native Share & selective restore.',
    summaryHi:
        'SHA-256 सत्यापित, पासवर्ड-एन्क्रिप्टेड बैकअप बनाएं और WhatsApp/Gmail/Drive के माध्यम से साझा करें।',
    stepsEn: [
      'Open Backup & Restore from the Sidebar or Settings.',
      'Choose whether to include Audio Recordings (.zip) and optionally set an encryption password, then tap Create Backup.',
      'From Backup History (showing Date & Size), tap Share to send via WhatsApp, Gmail, Drive, Bluetooth, or Nearby Share.',
      'To restore, select a backup file, verify Integrity Preview counts, pick categories & Safe Merge or Replace, and confirm.',
    ],
    stepsHi: [
      'साइडबार या सेटिंग्स से बैकअप और रीस्टोर खोलें।',
      'ऑडियो रिकॉर्डिंग शामिल करने या पासवर्ड एन्क्रिप्शन का विकल्प चुनें और बैकअप बनाएं।',
      'बैकअप सूची (तारीख और आकार सहित) से शेयर बटन दबाकर WhatsApp, Gmail, Drive आदि पर भेजें।',
      'रीस्टोर करते समय फ़ाइल का प्रीव्यू और अखंडता (SHA-256) जाँचकर चुनिंदा डेटा रीस्टोर करें।',
    ],
    tipEn:
        'Restoring uses Safe Merge by default so existing non-conflicting records are never silently wiped.',
    tipHi:
        'सुरक्षा हेतु डिफ़ॉल्ट रूप से Safe Merge उपयोग होता है ताकि मौजूदा डेटा गलती से न मिटे।',
    visualChipsEn: [
      'SHA-256 Verified',
      'Password Encrypt',
      'Native Share',
      'Selective Restore'
    ],
    visualChipsHi: [
      'SHA-256 जाँच',
      'पासवर्ड सुरक्षा',
      'डायरेक्ट शेयर',
      'चयनात्मक रीस्टोर'
    ],
  ),
  ManualTopic(
    id: 'biometric_auth',
    number: 24,
    icon: Icons.fingerprint_rounded,
    color: AppDesign.primary,
    bgColor: AppDesign.purpleBg,
    titleEn: 'Biometric Authentication',
    titleHi: 'बायोमेट्रिक सुरक्षा (Biometric Lock)',
    summaryEn:
        'Protect SmartDesk with your phone Fingerprint / Face Unlock alongside your 4-digit PIN.',
    summaryHi:
        'अपने 4-अंकों के PIN के साथ फ़िंगरप्रिंट या फेस अनलॉक से ऐप को सुरक्षित रखें।',
    stepsEn: [
      'Open Settings or Sidebar -> Security & Storage -> Biometric Authentication.',
      'Enable 4-Digit PIN Lock first if not already active.',
      'Toggle ON Fingerprint / Face Unlock and verify once with your device sensor.',
    ],
    stepsHi: [
      'सेटिंग्स या साइडबार -> सुरक्षा और स्टोरेज से बायोमेट्रिक लॉक खोलें।',
      'पहले 4-अंकों का PIN लॉक चालू करें।',
      'फिर Fingerprint / Face Unlock को ऑन करके अपने सेंसर से सत्यापित करें।',
    ],
    tipEn:
        'Even if fingerprint fails temporarily, your 4-digit PIN remains as fallback.',
    tipHi:
        'फ़िंगरप्रिंट काम न करने पर आप हमेशा अपने 4-अंकीय PIN से ऐप खोल सकते हैं।',
    visualChipsEn: ['Fingerprint', 'Face Unlock', '4-Digit PIN Fallback'],
    visualChipsHi: ['फ़िंगरप्रिंट', 'फेस अनलॉक', 'PIN विकल्प'],
  ),
  ManualTopic(
    id: 'language_settings',
    number: 25,
    icon: Icons.translate_rounded,
    color: AppDesign.primary,
    bgColor: AppDesign.purpleBg,
    titleEn: 'Language Settings (Hindi & English)',
    titleHi: 'भाषा सेटिंग्स (Language Settings)',
    summaryEn:
        'Instant full-app switching between हिन्दी and English from Registration, Home header, or Settings.',
    summaryHi:
        'रजिस्ट्रेशन, होम स्क्रीन या सेटिंग्स से पूरे ऐप की भाषा एक क्लिक में हिन्दी और अंग्रेजी के बीच बदलें।',
    stepsEn: [
      'Change language on the top EN / हिं button of Home Screen, during Registration, or inside Settings -> Language.',
      'Navigation tabs, Sidebar groups, Study/Utility cards, Manual default language & notifications update immediately.',
      'Your selected language persists permanently across app restarts without resetting any user data.',
    ],
    stepsHi: [
      'होम स्क्रीन के शीर्ष EN / हिं बटन, रजिस्ट्रेशन या सेटिंग्स -> भाषा से अपनी भाषा बदलें।',
      'मेनू, साइडबार, होम डैशबोर्ड, यूज़र मैनुअल और सूचनाएं तुरंत चुनी गई भाषा में बदल जाती हैं।',
      'ऐप बंद करके खोलने पर भी आपकी भाषा सुरक्षित रहती है और कोई डेटा नहीं हटता।',
    ],
    tipEn: 'Switching language never resets notes, quizzes, or study progress.',
    tipHi:
        'भाषा बदलने से आपके नोट्स, क्विज़ या पढ़ाई की प्रगति पर कोई असर नहीं पड़ता।',
    visualChipsEn: ['EN ↔ हिन्दी', 'Home Toggle', 'Persists Offline'],
    visualChipsHi: ['अंग्रेजी ↔ हिन्दी', 'होम स्विच', 'स्थायी सेव'],
  ),
  ManualTopic(
    id: 'theme_modes',
    number: 26,
    icon: Icons.dark_mode_rounded,
    color: AppDesign.blueAccent,
    bgColor: AppDesign.blueBg,
    titleEn: 'Dark Mode & Light Mode',
    titleHi: 'डार्क और लाइट मोड (Dark & Light Mode)',
    summaryEn:
        'Switch between Light Paper, Dark Slate, AMOLED Black, Sepia, Nordic Frost & custom accent themes.',
    summaryHi:
        'दिन में पढ़ने के लिए लाइट मोड व रात में आंखों के आराम के लिए डार्क/AMOLED/सेपिया थीम चुनें।',
    stepsEn: [
      'Toggle Dark Mode quickly from the bottom switch inside the Sidebar Drawer.',
      'Open Settings -> Appearance & Theme Center for 7 surface themes, 8 accent colors, and font size slider (85%–130%).',
    ],
    stepsHi: [
      'साइडबार के निचले हिस्से से एक क्लिक में Dark / Light मोड बदलें।',
      'सेटिंग्स -> Appearance में 7 थीम, 8 रंग और फ़ॉन्ट आकार स्लाइडर उपलब्ध हैं।',
    ],
    tipEn:
        'Devanagari Hindi fonts adapt cleanly across both Light and Dark surfaces.',
    tipHi:
        'हिन्दी देवनागरी फ़ॉन्ट लाइट और डार्क दोनों थीम में स्पष्ट दिखाई देते हैं।',
    visualChipsEn: ['Light Mode', 'Dark & AMOLED', 'Font Scale'],
    visualChipsHi: ['लाइट मोड', 'डार्क व AMOLED', 'फ़ॉन्ट आकार'],
  ),
  ManualTopic(
    id: 'data_import_export',
    number: 27,
    icon: Icons.import_export_rounded,
    color: AppDesign.greenAccent,
    bgColor: AppDesign.greenBg,
    titleEn: 'Data Import & Export',
    titleHi: 'डेटा आयात और निर्यात (Data Import & Export)',
    summaryEn:
        'Bulk import Question Banks, Handbook & Flashcards via CSV/XLSX/JSON and convert Word to PDF / export Backups.',
    summaryHi:
        'CSV, XLSX और JSON द्वारा प्रश्न बैंक आयात करें, DOCX से PDF बनाएं और पूरा डेटा बैकअप एक्सपोर्ट करें।',
    stepsEn: [
      'Use Import CSV on Home or GK/Reasoning Import dialogs to preview and import CSV, XLSX, or JSON question files.',
      'Download ready-made CSV, XLSX, or JSON sample templates directly from the import screen.',
      'Use Backup & Restore to export full SQLite + preferences + audio ZIP archives to another phone.',
      'Use Word to PDF Converter from Sidebar to export formatted .docx files into shareable PDFs.',
    ],
    stepsHi: [
      'होम से Import CSV या GK/Reasoning स्क्रीन से CSV, XLSX व JSON प्रश्न फ़ाइलें आयात करें।',
      'इम्पोर्ट विंडो से तैयार सैंपल टेम्पलेट डाउनलोड या कॉपी करें।',
      'पूरे ऐप का डेटा दूसरे फ़ोन पर ले जाने के लिए Backup & Restore से JSON या ZIP बैकअप एक्सपोर्ट करें।',
      'Word to PDF Converter से किसी भी .docx दस्तावेज़ को PDF में बदलें व साझा करें।',
    ],
    tipEn:
        'Always check the validation preview before confirming imports to skip duplicates.',
    tipHi:
        'आयात की पुष्टि करने से पहले प्रीव्यू में डुप्लिकेट और त्रुटि रिपोर्ट अवश्य देखें।',
    visualChipsEn: [
      'CSV / XLSX / JSON',
      'Sample Templates',
      'DOCX → PDF',
      'Backup ZIP'
    ],
    visualChipsHi: [
      'CSV/XLSX/JSON',
      'सैंपल टेम्पलेट',
      'वर्ड से PDF',
      'बैकअप एक्सपोर्ट'
    ],
  ),
];
