import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Shared GlobalKey registry linking every interactive tutorial step to its
/// real UI widget across LifeSolver mobile & tablet screens — mirroring the
/// web app's `[data-tour="..."]` spotlight selectors.
class TutorialTargets {
  TutorialTargets._();

  // Overview / Home Hub
  static final GlobalKey overviewWelcome = GlobalKey(debugLabel: 'tour_overview_welcome');
  static final GlobalKey overviewQuickActions = GlobalKey(debugLabel: 'tour_overview_quick_actions');
  static final GlobalKey overviewControls = GlobalKey(debugLabel: 'tour_overview_controls');
  static final GlobalKey overviewModules = GlobalKey(debugLabel: 'tour_overview_modules');
  static final GlobalKey overviewPlannerTile = GlobalKey(debugLabel: 'tour_overview_planner_tile');

  // Planner
  static final GlobalKey plannerTopNav = GlobalKey(debugLabel: 'tour_planner_top_nav');
  static final GlobalKey plannerTaskArea = GlobalKey(debugLabel: 'tour_planner_task_area');
  static final GlobalKey plannerActionDock = GlobalKey(debugLabel: 'tour_planner_action_dock');

  // Finance
  static final GlobalKey financeTopNav = GlobalKey(debugLabel: 'tour_finance_top_nav');
  static final GlobalKey financeContent = GlobalKey(debugLabel: 'tour_finance_content');
  static final GlobalKey financeActionDock = GlobalKey(debugLabel: 'tour_finance_action_dock');

  // Mind
  static final GlobalKey mindTopNav = GlobalKey(debugLabel: 'tour_mind_top_nav');
  static final GlobalKey mindActionDock = GlobalKey(debugLabel: 'tour_mind_action_dock');

  // Focus
  static final GlobalKey focusTopNav = GlobalKey(debugLabel: 'tour_focus_top_nav');
  static final GlobalKey focusStage = GlobalKey(debugLabel: 'tour_focus_stage');

  // Copilot (Orbit AI)
  static final GlobalKey copilotHeader = GlobalKey(debugLabel: 'tour_copilot_header');
  static final GlobalKey copilotComposer = GlobalKey(debugLabel: 'tour_copilot_composer');

  // Profile / Settings
  static final GlobalKey profileTheme = GlobalKey(debugLabel: 'tour_profile_theme');
  static final GlobalKey profileLanguage = GlobalKey(debugLabel: 'tour_profile_language');
  static final GlobalKey profileUpdates = GlobalKey(debugLabel: 'tour_profile_updates');
}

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
    this.highlightPadding = 6,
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

  /// Optional GlobalKey to spotlight on screen with a bright cutout and glowing
  /// focus ring. Falls back cleanly to a centered card if null or unmounted.
  final GlobalKey? targetKey;

  /// Padding around the target widget cutout.
  final double highlightPadding;

  /// Optional primary CTA button on the step card (e.g. "Open Planner").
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

/// Bilingual step-by-step tutorial definitions synced with web `tourSteps.ts`
/// and wired to real mobile/tablet GlobalKey targets.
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

  static final List<TutorialStep> _overviewSteps = [
    TutorialStep(
      id: 'overview_welcome',
      module: TutorialModule.overview,
      targetKey: TutorialTargets.overviewWelcome,
      icon: LucideIcons.sparkles,
      titleEn: 'Welcome to LifeSolver',
      titleBn: 'লাইফসলভারে স্বাগতম',
      bodyEn:
          'This is your Overview — your calm daily hub connecting Planner, Finance, Mind, Focus, and Orbit AI with real live data.',
      bodyBn:
          'এটি আপনার ওভারভিউ — এখান থেকে Planner, Finance, Mind, Focus এবং Orbit AI সবকিছুর লাইভ তথ্য এক নজরে দেখতে পারবেন।',
    ),
    TutorialStep(
      id: 'overview_quick_actions',
      module: TutorialModule.overview,
      targetKey: TutorialTargets.overviewQuickActions,
      icon: LucideIcons.zap,
      titleEn: 'One-Tap Quick Actions',
      titleBn: 'এক ক্লিকে দ্রুত কাজ',
      bodyEn:
          'Add a task, log an expense, write a note, start a focus timer, or ask Orbit AI right from here anytime.',
      bodyBn:
          'এখান থেকেই দ্রুত নতুন টাস্ক, খরচ, নোট যোগ করুন, ফোকাস টাইমার শুরু করুন অথবা Orbit AI-কে কিছু জিজ্ঞাসা করুন।',
    ),
    TutorialStep(
      id: 'overview_modules',
      module: TutorialModule.overview,
      targetKey: TutorialTargets.overviewModules,
      icon: LucideIcons.layoutGrid,
      titleEn: 'All 5 Core Modules Together',
      titleBn: 'একসাথে ৫টি মূল মডিউল',
      bodyEn:
          'Every card updates live from your real tasks, wallets, study notes, focus sessions, and AI assistant.',
      bodyBn:
          'প্রতিটি কার্ড আপনার আসল টাস্ক, ওয়ালেট, নোট, ফোকাস সেশন ও AI অ্যাসিস্ট্যান্ট থেকে স্বয়ংক্রিয়ভাবে আপডেট হয়।',
    ),
    TutorialStep(
      id: 'overview_controls',
      module: TutorialModule.overview,
      targetKey: TutorialTargets.overviewControls,
      icon: LucideIcons.refreshCw,
      titleEn: 'Sync, Theme & Guide',
      titleBn: 'সিঙ্ক, থিম ও গাইড',
      bodyEn:
          'Tap the sync pill to refresh instantly, the sun/moon icon to switch Light or Dark mode, and the ? icon anytime to replay this Guide.',
      bodyBn:
          'সিঙ্ক পিল থেকে সাথে সাথে সিঙ্ক করুন, সূর্য/চাঁদ আইকনে লাইট/ডার্ক থিম বদলান, আর ? আইকনে ট্যাপ করে এই গাইড পুনরায় চালু করুন।',
    ),
    TutorialStep(
      id: 'overview_go_planner',
      module: TutorialModule.overview,
      targetKey: TutorialTargets.overviewPlannerTile,
      icon: LucideIcons.calendarClock,
      titleEn: 'Next Stop: Planner',
      titleBn: 'পরবর্তী ধাপ: Planner',
      bodyEn:
          'Tap Planner to organize your daily tasks, priorities, and goals. We will give you a quick walkthrough there too!',
      bodyBn:
          'আপনার দৈনন্দিন কাজ ও লক্ষ্য সাজাতে Planner-এ ট্যাপ করুন। সেখানেও একটি সংক্ষিপ্ত গাইড থাকবে!',
      ctaLabelEn: 'Open Planner',
      ctaLabelBn: 'Planner খুলুন',
      ctaRoute: '/planner',
    ),
  ];

  static final List<TutorialStep> _plannerSteps = [
    TutorialStep(
      id: 'planner_add',
      module: TutorialModule.planner,
      targetKey: TutorialTargets.plannerActionDock,
      icon: LucideIcons.plusCircle,
      titleEn: 'Add Tasks in Seconds',
      titleBn: 'কয়েক সেকেন্ডে টাস্ক যোগ করুন',
      bodyEn:
          'Use this bottom dock to add a task (+), switch between List/Board/Matrix views, open Lists & Folders, or search instantly.',
      bodyBn:
          'নিচের এই ডক থেকে দ্রুত নতুন টাস্ক (+) যোগ করুন, লিস্ট/বোর্ড/ম্যাট্রিক্স ভিউ বদলান, ফোল্ডার খুলুন বা সার্চ করুন।',
    ),
    TutorialStep(
      id: 'planner_views',
      module: TutorialModule.planner,
      targetKey: TutorialTargets.plannerTopNav,
      icon: LucideIcons.layoutGrid,
      titleEn: 'Organize Your Way',
      titleBn: 'নিজের মতো সাজিয়ে নিন',
      bodyEn:
          'Switch between Today, Inbox, Upcoming, and Completed views right from the top capsules.',
      bodyBn:
          'উপরের ক্যাপসুলগুলো থেকে Today, Inbox, Upcoming এবং Completed ভিউয়ের মধ্যে সহজেই পরিবর্তন করুন।',
    ),
    TutorialStep(
      id: 'planner_list',
      module: TutorialModule.planner,
      targetKey: TutorialTargets.plannerTaskArea,
      icon: LucideIcons.checkCircle2,
      titleEn: 'Complete, Edit & Swipe',
      titleBn: 'সম্পন্ন, এডিট ও সয়াইপ',
      bodyEn:
          'Tap the circle beside any task to mark it done. Swipe right to complete fast, or swipe left to move it to Trash.',
      bodyBn:
          'টাস্ক সম্পন্ন হলে গোল বৃত্তে টিক দিন। ডানে সয়াইপ করলে সম্পন্ন হবে, আর বামে সয়াইপ করলে ট্র্যাশে যাবে।',
      tipEn: 'Long-press a task to select multiple tasks at once.',
      tipBn: 'একসাথে অনেক কাজ বেছে নিতে যেকোনো কাজে কিছুক্ষণ চেপে ধরুন।',
    ),
  ];

  static final List<TutorialStep> _financeSteps = [
    TutorialStep(
      id: 'finance_overview',
      module: TutorialModule.finance,
      targetKey: TutorialTargets.financeTopNav,
      icon: LucideIcons.walletCards,
      titleEn: 'Your Financial Hub',
      titleBn: 'আপনার ফাইন্যান্স হাব',
      bodyEn:
          'Track your real balance, monthly cashflow, budgets, savings pots, bills, wallets, and loans from these clean tabs.',
      bodyBn:
          'এই ট্যাবগুলো থেকে আপনার আসল ব্যালেন্স, মাসিক আয়-ব্যয়, বাজেট, সেভিংস, বিল, ওয়ালেট ও ঋণ সহজেই পরিচালনা করুন।',
    ),
    TutorialStep(
      id: 'finance_tx',
      module: TutorialModule.finance,
      targetKey: TutorialTargets.financeActionDock,
      icon: LucideIcons.plus,
      titleEn: 'Log Income & Expenses',
      titleBn: 'আয় ও খরচ যোগ করুন',
      bodyEn:
          'Tap + anytime to record an expense, income, or transfer. Every transaction updates your wallet balance and savings automatically.',
      bodyBn:
          'যেকোনো সময় + চেপে লেনদেন, আয় বা ট্রান্সফার যোগ করুন। এতে আপনার ব্যালেন্স ও সেভিংস স্বয়ংক্রিয়ভাবে আপডেট হবে।',
    ),
    TutorialStep(
      id: 'finance_content',
      module: TutorialModule.finance,
      targetKey: TutorialTargets.financeContent,
      icon: LucideIcons.piggyBank,
      titleEn: 'Swipe Tabs & Manage Wallets',
      titleBn: 'সয়াইপ ও ওয়ালেট পরিচালনা',
      bodyEn:
          'Swipe left or right to switch tabs smoothly. Open Wallets to add bKash, Nagad, Bank or Cash, and Activity to search or edit transactions.',
      bodyBn:
          'ডানে-বামে সয়াইপ করে সহজেই ট্যাব বদলান। বিকাশ, নগদ, ব্যাংক বা ক্যাশ যোগ করতে Wallets এবং সব লেনদেন দেখতে Activity খুলুন।',
    ),
  ];

  static final List<TutorialStep> _mindSteps = [
    TutorialStep(
      id: 'mind_views',
      module: TutorialModule.mind,
      targetKey: TutorialTargets.mindTopNav,
      icon: LucideIcons.folderTree,
      titleEn: 'Notes, Study & Review Tabs',
      titleBn: 'নোট, স্টাডি ও রিভিউ ট্যাব',
      bodyEn:
          'Switch cleanly between Notes, Study Studio, Library, Flashcards, and MCQ Practice from the top bar.',
      bodyBn:
          'উপরের বার থেকে সহজেই নোট, স্টাডি স্টুডিও, লাইব্রেরি, ফ্ল্যাশকার্ড এবং MCQ প্র্যাকটিসে যান।',
    ),
    TutorialStep(
      id: 'mind_upload',
      module: TutorialModule.mind,
      targetKey: TutorialTargets.mindActionDock,
      icon: LucideIcons.fileUp,
      titleEn: 'Folders, Search & PDF Upload',
      titleBn: 'ফোল্ডার, সার্চ ও পিডিএফ আপলোড',
      bodyEn:
          'Open nested folders, toggle grid/list layout, search notes, or tap + to upload PDFs and create a fresh canvas note.',
      bodyBn:
          'ফোল্ডার খুলুন, গ্রিড/লিস্ট লেআউট বদলান, সার্চ করুন অথবা + চেপে পিডিএফ আপলোড ও নতুন ক্যানভাস তৈরি করুন।',
    ),
    TutorialStep(
      id: 'mind_canvas_tips',
      module: TutorialModule.mind,
      icon: LucideIcons.penTool,
      titleEn: 'Smart Canvas Tools',
      titleBn: 'স্মার্ট ক্যানভাস টুলস',
      bodyEn:
          'Inside Study Canvas you can pick paper colors (white, dark, grey, cream, mint), toggle Infinite Canvas mode, and pause/enable PDF drawing separately from free canvas notes!',
      bodyBn:
          'স্টাডি ক্যানভাসের ভেতরে আপনি পেপারের রঙ বদলাতে, Infinite Canvas মোড চালু করে অসীম জায়গা নিতে এবং ফ্রি ক্যানভাস ও PDF/ছবিতে লেখার টুল আলাদাভাবে চালু বা বন্ধ করতে পারবেন!',
    ),
  ];

  static final List<TutorialStep> _focusSteps = [
    TutorialStep(
      id: 'focus_start',
      module: TutorialModule.focus,
      targetKey: TutorialTargets.focusStage,
      icon: LucideIcons.play,
      titleEn: 'Start a Deep Focus Session',
      titleBn: 'ফোকাস সেশন শুরু করুন',
      bodyEn:
          'Pick a duration, press Start, and focus without distractions. You can also switch modes like Pomodoro, Stopwatch, or Flowtime.',
      bodyBn:
          'সময় বেছে নিয়ে Start চাপুন এবং মনোযোগ দিয়ে কাজ করুন। Pomodoro, Stopwatch বা Flowtime মোডও ব্যবহার করতে পারবেন।',
    ),
    TutorialStep(
      id: 'focus_tabs',
      module: TutorialModule.focus,
      targetKey: TutorialTargets.focusTopNav,
      icon: LucideIcons.shield,
      titleEn: 'Presets, Stats & Shield',
      titleBn: 'প্রিসেট, পরিসংখ্যান ও শিল্ড',
      bodyEn:
          'Create custom timer presets, review daily focus minutes & streaks in Statistics, and turn on Focus Shield to stay on track.',
      bodyBn:
          'কাস্টম টাইমার প্রিসেট তৈরি করুন, Statistics-এ প্রতিদিনের ফোকাস সময় ও স্ট্রিক দেখুন এবং Focus Shield চালু করে মনোযোগ ধরে রাখুন।',
    ),
  ];

  static final List<TutorialStep> _copilotSteps = [
    TutorialStep(
      id: 'copilot_input',
      module: TutorialModule.copilot,
      targetKey: TutorialTargets.copilotComposer,
      icon: LucideIcons.messageSquare,
      titleEn: 'Speak or Type Naturally',
      titleBn: 'সহজ ভাষায় লিখুন বা বলুন',
      bodyEn:
          'Just write "Breakfast 90 taka today" or "সকালের নাস্তা ৯০ টাকা". Tap the mic icon to speak hands-free in English or বাংলা!',
      bodyBn:
          'সহজভাবে লিখুন "Breakfast 90 taka today" বা "সকালের নাস্তা ৯০ টাকা"। মাইক আইকনে চাপ দিয়ে বাংলা বা ইংরেজিতে সরাসরি কথা বলুন!',
    ),
    TutorialStep(
      id: 'copilot_confirm',
      module: TutorialModule.copilot,
      targetKey: TutorialTargets.copilotHeader,
      icon: LucideIcons.checkCheck,
      titleEn: 'Threads, Summary & Confirm Cards',
      titleBn: 'থ্রেড, সামারি ও কনফার্ম কার্ড',
      bodyEn:
          'Open past conversations or your daily Summary from the header. Every AI action shows a preview card so you can review and tap Confirm & Save.',
      bodyBn:
          'হেডার থেকে আগের চ্যাট বা দৈনিক সামারি দেখুন। সেভ করার আগে প্রতিটি কাজের একটি প্রিভিউ কার্ড দেখাবে, দেখে Confirm & Save চাপুন।',
    ),
  ];

  static final List<TutorialStep> _profileSteps = [
    TutorialStep(
      id: 'profile_theme',
      module: TutorialModule.profile,
      targetKey: TutorialTargets.profileTheme,
      icon: LucideIcons.palette,
      titleEn: 'Theme & Appearance',
      titleBn: 'থিম ও অ্যাপিয়ারেন্স',
      bodyEn:
          'Switch cleanly between Light and Dark mode across the entire workspace anytime.',
      bodyBn:
          'যেকোনো সময় সম্পূর্ণ অ্যাপে লাইট ও ডার্ক মোডের মধ্যে পরিবর্তন করুন।',
    ),
    TutorialStep(
      id: 'profile_language',
      module: TutorialModule.profile,
      targetKey: TutorialTargets.profileLanguage,
      icon: LucideIcons.languages,
      titleEn: 'Language & Interface',
      titleBn: 'ভাষা ও ইন্টারফেস',
      bodyEn:
          'Choose English or বাংলা for the entire LifeSolver interface whenever you like.',
      bodyBn:
          'যেকোনো সময় সম্পূর্ণ অ্যাপের ইন্টারফেসের জন্য ইংরেজি বা বাংলা বেছে নিন।',
    ),
    TutorialStep(
      id: 'profile_updates',
      module: TutorialModule.profile,
      targetKey: TutorialTargets.profileUpdates,
      icon: LucideIcons.download,
      titleEn: 'App Updates & Replay Guide',
      titleBn: 'অ্যাপ আপডেট ও গাইড',
      bodyEn:
          'Check for the latest app update or replay the complete interactive tutorial whenever you need.',
      bodyBn:
          'এখান থেকে সর্বশেষ আপডেট চেক করুন অথবা প্রয়োজনে সম্পূর্ণ টিউটোরিয়াল পুনরায় চালু করুন।',
    ),
  ];
}
