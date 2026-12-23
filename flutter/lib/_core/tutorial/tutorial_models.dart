import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Modules that have interactive guided tutorials in LifeSolver.
enum TutorialModule {
  overview,
  planner,
  finance,
  mind,
  focus,
  copilot,
  profile,
}

extension TutorialModuleMeta on TutorialModule {
  String get route => switch (this) {
        TutorialModule.overview => '/home',
        TutorialModule.planner => '/planner',
        TutorialModule.finance => '/finance',
        TutorialModule.mind => '/mind',
        TutorialModule.focus => '/focus',
        TutorialModule.copilot => '/copilot',
        TutorialModule.profile => '/me',
      };

  IconData get icon => switch (this) {
        TutorialModule.overview => LucideIcons.layoutGrid,
        TutorialModule.planner => LucideIcons.calendarClock,
        TutorialModule.finance => LucideIcons.walletCards,
        TutorialModule.mind => LucideIcons.brain,
        TutorialModule.focus => LucideIcons.timer,
        TutorialModule.copilot => LucideIcons.sparkles,
        TutorialModule.profile => LucideIcons.settings,
      };

  String title(String lang) => switch (this) {
        TutorialModule.overview =>
          lang == 'bn' ? 'ড্যাশবোর্ড পরিচিতি' : 'Overview Dashboard',
        TutorialModule.planner =>
          lang == 'bn' ? 'প্ল্যানার গাইড' : 'Planner Guide',
        TutorialModule.finance =>
          lang == 'bn' ? 'ফাইন্যান্স গাইড' : 'Finance Guide',
        TutorialModule.mind => lang == 'bn' ? 'মাইন্ড গাইড' : 'Mind Guide',
        TutorialModule.focus => lang == 'bn' ? 'ফোকাস গাইড' : 'Focus Guide',
        TutorialModule.copilot =>
          lang == 'bn' ? 'এআই অ্যাসিস্ট্যান্ট' : 'AI Assistant',
        TutorialModule.profile =>
          lang == 'bn' ? 'প্রোফাইল ও সেটিংস' : 'Profile & Settings',
      };

  String subtitle(String lang) => switch (this) {
        TutorialModule.overview => lang == 'bn'
            ? 'কুইক অ্যাকশন, সিঙ্ক, থিম ও ভাষা'
            : 'Quick actions, sync, theme & language',
        TutorialModule.planner => lang == 'bn'
            ? 'কাজ যোগ, টিক, সোয়াইপ ও ভিউ'
            : 'Add, complete, swipe & organize tasks',
        TutorialModule.finance => lang == 'bn'
            ? 'ব্যালেন্স, ওয়ালেট, লেনদেন ও সেভিংস'
            : 'Balances, wallets, expenses & savings',
        TutorialModule.mind => lang == 'bn'
            ? 'ফোল্ডার, পিডিএফ, ক্যানভাস ও অ্যানোটেশন'
            : 'Folders, PDFs, canvas & annotations',
        TutorialModule.focus => lang == 'bn'
            ? 'টাইমার, স্ট্যাটস, স্ট্রিক্ট শিল্ড ও সোয়াইপ'
            : 'Timer, stats, strict shield & navigation',
        TutorialModule.copilot => lang == 'bn'
            ? 'বাংলা/ইংরেজিতে চ্যাট করে অ্যাকশন সেভ'
            : 'Chat in EN/BN and save with one tap',
        TutorialModule.profile => lang == 'bn'
            ? 'থিম, ভাষা ও অ্যাপ আপডেট'
            : 'Theme, language & app updates',
      };
}

/// A single coach-mark step inside a guided tutorial.
class TutorialStep {
  const TutorialStep({
    required this.id,
    required this.module,
    required this.titleEn,
    required this.titleBn,
    required this.bodyEn,
    required this.bodyBn,
    required this.icon,
    this.targetKey,
    this.ctaLabelEn,
    this.ctaLabelBn,
    this.ctaRoute,
    this.tipEn,
    this.tipBn,
  });

  final String id;
  final TutorialModule module;
  final String titleEn;
  final String titleBn;
  final String bodyEn;
  final String bodyBn;
  final IconData icon;

  /// Optional GlobalKey to spotlight on screen. Falls back to a centered card
  /// cleanly if null or not currently mounted.
  final GlobalKey? targetKey;

  /// Optional button on the step card (e.g. "Go to Planner").
  final String? ctaLabelEn;
  final String? ctaLabelBn;
  final String? ctaRoute;

  /// Optional short tip line.
  final String? tipEn;
  final String? tipBn;

  String title(String lang) => lang == 'bn' ? titleBn : titleEn;
  String body(String lang) => lang == 'bn' ? bodyBn : bodyEn;
  String? ctaLabel(String lang) => lang == 'bn' ? ctaLabelBn : ctaLabelEn;
  String? tip(String lang) => lang == 'bn' ? tipBn : tipEn;
}

/// Bilingual step-by-step tutorial definitions for all LifeSolver modules.
class TutorialCatalog {
  TutorialCatalog._();

  static const List<TutorialModule> tourOrder = [
    TutorialModule.overview,
    TutorialModule.planner,
    TutorialModule.finance,
    TutorialModule.mind,
    TutorialModule.focus,
    TutorialModule.copilot,
    TutorialModule.profile,
  ];

  static List<TutorialStep> stepsFor(TutorialModule module) => switch (module) {
        TutorialModule.overview => _overviewSteps,
        TutorialModule.planner => _plannerSteps,
        TutorialModule.finance => _financeSteps,
        TutorialModule.mind => _mindSteps,
        TutorialModule.focus => _focusSteps,
        TutorialModule.copilot => _copilotSteps,
        TutorialModule.profile => _profileSteps,
      };

  static const List<TutorialStep> _overviewSteps = [
    TutorialStep(
      id: 'overview_welcome',
      module: TutorialModule.overview,
      icon: LucideIcons.sparkles,
      titleEn: 'Welcome to LifeSolver',
      titleBn: 'লাইফসলভারে স্বাগতম',
      bodyEn:
          'Everything you need lives in one calm dashboard: Planner, Finance, Mind, Focus, and your AI Assistant.',
      bodyBn:
          'আপনার দৈনন্দিন সব কিছু এখন এক জায়গায়: প্ল্যানার, ফাইন্যান্স, মাইন্ড, ফোকাস এবং আপনার এআই অ্যাসিস্ট্যান্ট।',
      tipEn: 'Pull down anytime to refresh live numbers across every module.',
      tipBn: 'যেকোনো সময় নিচে টেনে সব মডিউলের লাইভ তথ্য রিফ্রেশ করতে পারবেন।',
    ),
    TutorialStep(
      id: 'overview_quick_actions',
      module: TutorialModule.overview,
      icon: LucideIcons.zap,
      titleEn: 'Quick Actions & Live Cards',
      titleBn: 'কুইক অ্যাকশন ও লাইভ কার্ড',
      bodyEn:
          'Use the Quick Actions strip to add a task, log an expense, open notes, start a focus timer, or ask the AI assistant in one tap.',
      bodyBn:
          'কুইক অ্যাকশন বার থেকে এক ট্যাপেই নতুন কাজ, খরচ, নোট, ফোকাস টাইমার বা এআই অ্যাসিস্ট্যান্ট চালু করুন।',
      tipEn: 'Tap any task preview or stat card to jump straight there.',
      tipBn: 'যেকোনো টাস্ক বা কার্ডে ট্যাপ করলেই সরাসরি সেই পাতায় চলে যাবেন।',
    ),
    TutorialStep(
      id: 'overview_sync_theme',
      module: TutorialModule.overview,
      icon: LucideIcons.refreshCw,
      titleEn: 'Auto-Sync, Theme & Language',
      titleBn: 'অটো-সিঙ্ক, থিম ও ভাষা',
      bodyEn:
          'Tap the sync pill in the header to sync immediately, the sun/moon icon to switch Light or Dark mode, and the ? icon anytime to replay this guide.',
      bodyBn:
          'উপরের সিঙ্ক বাটনে ট্যাপ করলে সাথে সাথে সিঙ্ক হবে, চাঁদ/সূর্য আইকনে থিম বদলান, আর ? আইকনে ট্যাপ করে এই গাইডটি আবার দেখুন।',
      tipEn: 'You can switch between English and বাংলা anytime from Profile.',
      tipBn: 'প্রোফাইল থেকে যেকোনো সময় English ও বাংলা বদলাতে পারবেন।',
    ),
    TutorialStep(
      id: 'overview_start_planner',
      module: TutorialModule.overview,
      icon: LucideIcons.calendarClock,
      titleEn: 'Ready to Start with Planner?',
      titleBn: 'প্ল্যানার দিয়ে শুরু করবেন?',
      bodyEn:
          'Tap "Go to Planner" below to organize your first task, or continue exploring the dashboard.',
      bodyBn:
          'নিচের "প্ল্যানারে যান" বাটনে ট্যাপ করে আপনার প্রথম কাজ যোগ করুন, অথবা ড্যাশবোর্ড দেখতে থাকুন।',
      ctaLabelEn: 'Go to Planner',
      ctaLabelBn: 'প্ল্যানারে যান',
      ctaRoute: '/planner',
    ),
  ];

  static const List<TutorialStep> _plannerSteps = [
    TutorialStep(
      id: 'planner_add',
      module: TutorialModule.planner,
      icon: LucideIcons.plusCircle,
      titleEn: 'Add Your First Task',
      titleBn: 'প্রথম কাজ যোগ করুন',
      bodyEn:
          'Tap the + button in the bottom dock (or top-right on wide tablets) to create a task with due date, priority, and list.',
      bodyBn:
          'নিচের + বাটনে (বা বড় ট্যাবলেটে উপরে ডানদিকে) ট্যাপ করে তারিখ, অগ্রাধিকার ও লিস্টসহ নতুন কাজ যোগ করুন।',
    ),
    TutorialStep(
      id: 'planner_complete_swipe',
      module: TutorialModule.planner,
      icon: LucideIcons.checkCircle2,
      titleEn: 'Complete & Swipe Gestures',
      titleBn: 'টিক ও সোয়াইপ শর্টকাট',
      bodyEn:
          'Tap the circle beside any task to mark it done. Swipe right on a task to complete it fast, or swipe left to move it to Trash.',
      bodyBn:
          'কাজের পাশের গোল বৃত্তে ট্যাপ করে সম্পন্ন করুন। ডানে সোয়াইপ করলে সম্পন্ন হবে, আর বামে সোয়াইপ করলে ট্র্যাশে যাবে।',
      tipEn: 'Long-press a task to select multiple tasks at once.',
      tipBn: 'একসাথে অনেক কাজ বেছে নিতে যেকোনো কাজে কিছুক্ষণ চেপে ধরুন।',
    ),
    TutorialStep(
      id: 'planner_views_search',
      module: TutorialModule.planner,
      icon: LucideIcons.layoutGrid,
      titleEn: 'Views, Lists & Instant Search',
      titleBn: 'ভিউ, লিস্ট ও সার্চ',
      bodyEn:
          'Switch between List, Board, and Matrix views, open Lists & Folders from the menu icon, and use Search to find any task or #tag instantly.',
      bodyBn:
          'লিস্ট, বোর্ড ও ম্যাট্রিক্স ভিউ বদলান। মেনু আইকন থেকে ফোল্ডার ও লিস্ট দেখুন এবং সার্চ দিয়ে যেকোনো কাজ বা #ট্যাগ খুঁজুন।',
    ),
  ];

  static const List<TutorialStep> _financeSteps = [
    TutorialStep(
      id: 'finance_overview',
      module: TutorialModule.finance,
      icon: LucideIcons.walletCards,
      titleEn: 'Track Your Full Balance',
      titleBn: 'পুরো ব্যালেন্স এক নজরে',
      bodyEn:
          'Overview shows your real net balance, monthly income, spending, and recent activity. Swipe left or right on the screen to switch Finance tabs smoothly.',
      bodyBn:
          'ওভারভিউতে আপনার মোট ব্যালেন্স, মাসিক আয়, খরচ ও সাম্প্রতিক লেনদেন দেখবেন। ডানে-বামে সোয়াইপ করে সহজেই ট্যাব বদলান।',
    ),
    TutorialStep(
      id: 'finance_add_wallet',
      module: TutorialModule.finance,
      icon: LucideIcons.landmark,
      titleEn: 'Add Wallets & Cards',
      titleBn: 'ওয়ালেট ও কার্ড যোগ করুন',
      bodyEn:
          'Go to the Wallets tab and tap + to add bKash, Nagad, Bank accounts, Cash, or Credit Cards so every balance stays accurate.',
      bodyBn:
          'ওয়ালেটস ট্যাবে গিয়ে + বাটনে ট্যাপ করে বিকাশ, নগদ, ব্যাংক, ক্যাশ বা ক্রেডিট কার্ড যোগ করুন।',
    ),
    TutorialStep(
      id: 'finance_add_tx',
      module: TutorialModule.finance,
      icon: LucideIcons.plus,
      titleEn: 'Log Expenses & Income',
      titleBn: 'আয় ও খরচ লিখুন',
      bodyEn:
          'Tap the + button in the bottom toolbar from Overview or Activity to record an expense, income, or transfer in seconds.',
      bodyBn:
          'ওভারভিউ বা অ্যাক্টিভিটি থেকে নিচের + বাটনে ট্যাপ করে কয়েক সেকেন্ডেই খরচ, আয় বা ট্রান্সফার যোগ করুন।',
    ),
    TutorialStep(
      id: 'finance_find_pages',
      module: TutorialModule.finance,
      icon: LucideIcons.piggyBank,
      titleEn: 'Activity, Budgets, Pots & Bills',
      titleBn: 'লেনদেন, বাজেট, সেভিংস ও বিল',
      bodyEn:
          'Use the top capsules (or the menu drawer) to jump to Activity (all transactions), Budget limits, Pots (savings goals), Bills, Loans, and Analytics.',
      bodyBn:
          'উপরের ক্যাপসুল বা মেনু থেকে সহজেই অ্যাক্টিভিটি (সব লেনদেন), বাজেট, পটস (সেভিংস), বিল, লোন ও অ্যানালিটিক্সে যান।',
    ),
  ];

  static const List<TutorialStep> _mindSteps = [
    TutorialStep(
      id: 'mind_tree',
      module: TutorialModule.mind,
      icon: LucideIcons.folderTree,
      titleEn: 'Folders & Hierarchy Tree',
      titleBn: 'ফোল্ডার ও নোট ট্রি',
      bodyEn:
          'Organize subjects, chapters, and study notes inside nested folders from the Mind sidebar or tree drawer.',
      bodyBn:
          'মাইন্ডের সাইডবার বা ট্রি ড্রয়ার থেকে বিষয় ও অধ্যায় অনুযায়ী ফোল্ডারের ভেতর নোট সাজিয়ে রাখুন।',
    ),
    TutorialStep(
      id: 'mind_upload',
      module: TutorialModule.mind,
      icon: LucideIcons.fileUp,
      titleEn: 'Upload PDFs & Study Files',
      titleBn: 'পিডিএফ ও ফাইল আপলোড',
      bodyEn:
          'Import PDFs, slides, and images directly into any folder so you can read, highlight, and annotate in one place.',
      bodyBn:
          'পিডিএফ, স্লাইড ও ছবি সরাসরি যেকোনো ফোল্ডারে ইমপোর্ট করে এক জায়গায় পড়ুন ও দাগান।',
    ),
    TutorialStep(
      id: 'mind_annotate_canvas',
      module: TutorialModule.mind,
      icon: LucideIcons.penTool,
      titleEn: 'PDF Tools vs Infinite Canvas',
      titleBn: 'পিডিএফ টুল বনাম ইনফিনিট ক্যানভাস',
      bodyEn:
          'When a PDF is open, use annotation tools (highlight, pen, notes). On Canvas notes, pick background colors and enjoy smooth infinite scrolling with dedicated drawing tools.',
      bodyBn:
          'পিডিএফে পাবেন হাইলাইট, কলম ও অ্যানোটেশন টুল। আর ক্যানভাস নোটে ব্যাকগ্রাউন্ড কালার ও আনলিমিটেড স্ক্রলের সাথে আলাদা ড্রয়িং টুল পাবেন।',
    ),
    TutorialStep(
      id: 'mind_swipe_nav',
      module: TutorialModule.mind,
      icon: LucideIcons.moveHorizontal,
      titleEn: 'Quick Swipe Navigation',
      titleBn: 'সোয়াইপ নেভিগেশন',
      bodyEn:
          'Swipe between Mind sections (Notes, Library, Study Cards, Quiz) to review faster without extra taps.',
      bodyBn:
          'মাইন্ডের বিভিন্ন অংশ (নোট, লাইব্রেরি, স্টাডি কার্ড, কুইজ) এর মধ্যে দ্রুত সোয়াইপ করে যাতায়াত করুন।',
    ),
  ];

  static const List<TutorialStep> _focusSteps = [
    TutorialStep(
      id: 'focus_timer',
      module: TutorialModule.focus,
      icon: LucideIcons.play,
      titleEn: 'Start a Deep Focus Timer',
      titleBn: 'ফোকাস টাইমার শুরু করুন',
      bodyEn:
          'Pick Pomodoro or Stopwatch mode, link a task or note if you want, and press Start. Background ambient audio can be mixed right from the stage.',
      bodyBn:
          'পমোডোরো বা স্টপওয়াচ বেছে নিন, চাইলে একটি কাজ বা নোট লিংক করুন, এবং স্টার্ট চাপুন। হালকা ব্যাকগ্রাউন্ড সাউন্ডও চালাতে পারবেন।',
    ),
    TutorialStep(
      id: 'focus_stats',
      module: TutorialModule.focus,
      icon: LucideIcons.barChart3,
      titleEn: 'Stats & Session Records',
      titleBn: 'স্ট্যাটস ও সেশন রেকর্ড',
      bodyEn:
          'Swipe across tabs to inspect your daily minutes, streaks, heatmaps, and full session history saved automatically.',
      bodyBn:
          'ট্যাবে সোয়াইপ করে প্রতিদিনের ফোকাস সময়, স্ট্রিক ও সম্পন্ন সেশনের পূর্ণ তালিকা দেখুন।',
    ),
    TutorialStep(
      id: 'focus_shield',
      module: TutorialModule.focus,
      icon: LucideIcons.shield,
      titleEn: 'Strict Shield & Swipe Nav',
      titleBn: 'স্ট্রিক্ট শিল্ড ও নেভিগেশন',
      bodyEn:
          'Turn on Strict Shield to stay distraction-free during critical sessions, and swipe left/right to move between Stage, Records, and Stats.',
      bodyBn:
          'গুরুত্বপূর্ণ পড়ার সময় মনোযোগ ধরে রাখতে স্ট্রিক্ট শিল্ড চালু করুন। ডানে-বামে সোয়াইপ করে স্টেজ, রেকর্ড ও স্ট্যাটসে যান।',
    ),
  ];

  static const List<TutorialStep> _copilotSteps = [
    TutorialStep(
      id: 'copilot_chat',
      module: TutorialModule.copilot,
      icon: LucideIcons.messageSquare,
      titleEn: 'Chat Naturally in English or বাংলা',
      titleBn: 'ইংরেজি বা বাংলায় স্বাভাবিকভাবে লিখুন',
      bodyEn:
          'Type or speak like you text a friend — for example: "Breakfast 90 taka today" or "আগামীকাল অ্যাসাইনমেন্ট জমা দেওয়ার কাজ যোগ কর"।',
      bodyBn:
          'সহজ ভাষায় লিখুন বা বলুন — যেমন: "Breakfast 90 taka today" অথবা "সকালের নাস্তা ৯০ টাকা খরচ"।',
    ),
    TutorialStep(
      id: 'copilot_confirm',
      module: TutorialModule.copilot,
      icon: LucideIcons.checkCheck,
      titleEn: 'Review & Tap Confirm to Save',
      titleBn: 'দেখে Confirm বাটনে ট্যাপ করুন',
      bodyEn:
          'The assistant prepares each item for you first so nothing is saved by mistake. Edit any field if needed, then tap Confirm & Save.',
      bodyBn:
          'ভুল এড়াতে অ্যাসিস্ট্যান্ট আগে তথ্য সাজিয়ে দেখায়। প্রয়োজনে বদলে নিয়ে Confirm & Save বাটনে ট্যাপ করলেই সেভ হবে।',
    ),
  ];

  static const List<TutorialStep> _profileSteps = [
    TutorialStep(
      id: 'profile_preferences',
      module: TutorialModule.profile,
      icon: LucideIcons.palette,
      titleEn: 'Theme, Language & Updates',
      titleBn: 'থিম, ভাষা ও আপডেট',
      bodyEn:
          'Switch between Light and Dark theme, choose English or বাংলা, check for the latest app update, or replay any module tutorial from right here.',
      bodyBn:
          'এখান থেকেই লাইট বা ডার্ক থিম, English বা বাংলা ভাষা বদলান, নতুন আপডেট চেক করুন অথবা যেকোনো গাইড আবার চালু করুন।',
    ),
  ];
}
