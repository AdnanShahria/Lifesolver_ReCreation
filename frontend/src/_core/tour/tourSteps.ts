export type TourId =
  | 'overview'
  | 'planner'
  | 'finance'
  | 'mind'
  | 'focus'
  | 'copilot'
  | 'settings';

export interface LocalizedText {
  en: string;
  bn: string;
}

export interface TourStep {
  id: string;
  target?: string; // CSS selector matching [data-tour="..."]
  title: LocalizedText;
  description: LocalizedText;
  ctaLabel?: LocalizedText;
  navigateTo?: string; // Optional route to navigate when completing this step
  placement?: 'top' | 'bottom' | 'left' | 'right' | 'center';
}

export const TOUR_ROUTE_MAP: Record<TourId, string> = {
  overview: '/dashboard',
  planner: '/planner',
  finance: '/finance',
  mind: '/mind',
  focus: '/focus',
  copilot: '/copilot',
  settings: '/settings',
};

export function resolveTourIdFromPath(pathname: string): TourId | null {
  const clean = pathname.toLowerCase();
  if (clean === '/dashboard' || clean.startsWith('/dashboard/')) return 'overview';
  if (clean.startsWith('/planner')) return 'planner';
  if (clean.startsWith('/finance')) return 'finance';
  if (clean.startsWith('/mind')) return 'mind';
  if (clean.startsWith('/focus')) return 'focus';
  if (clean.startsWith('/copilot')) return 'copilot';
  if (clean.startsWith('/settings')) return 'settings';
  return null;
}

export const TOUR_STEPS: Record<TourId, TourStep[]> = {
  overview: [
    {
      id: 'overview-welcome',
      target: '[data-tour="overview-welcome"]',
      placement: 'bottom',
      title: {
        en: 'Welcome to LifeSolver',
        bn: 'লাইফসলভারে স্বাগতম',
      },
      description: {
        en: 'This is your Overview — your calm daily hub connecting Planner, Finance, Mind, Focus, and Orbit AI with real live data.',
        bn: 'এটি আপনার ওভারভিউ — এখান থেকে Planner, Finance, Mind, Focus এবং Orbit AI সবকিছুর লাইভ তথ্য এক নজরে দেখতে পারবেন।',
      },
    },
    {
      id: 'overview-quick-actions',
      target: '[data-tour="overview-quick-actions"]',
      placement: 'bottom',
      title: {
        en: 'One-Tap Quick Actions',
        bn: 'এক ক্লিকে দ্রুত কাজ',
      },
      description: {
        en: 'Add a task, log an expense, write a note, start a focus timer, or ask Orbit AI right from here anytime.',
        bn: 'এখান থেকেই দ্রুত নতুন টাস্ক, খরচ, নোট যোগ করুন, ফোকাস টাইমার শুরু করুন অথবা Orbit AI-কে কিছু জিজ্ঞাসা করুন।',
      },
    },
    {
      id: 'overview-modules',
      target: '[data-tour="overview-modules"]',
      placement: 'top',
      title: {
        en: 'All 5 Core Modules Together',
        bn: 'একসাথে ৫টি মূল মডিউল',
      },
      description: {
        en: 'Every card updates live from your real tasks, wallets, study notes, focus sessions, and AI assistant.',
        bn: 'প্রতিটি কার্ড আপনার আসল টাস্ক, ওয়ালেট, নোট, ফোকাস সেশন ও AI অ্যাসিস্ট্যান্ট থেকে স্বয়ংক্রিয়ভাবে আপডেট হয়।',
      },
    },
    {
      id: 'overview-controls',
      target: '[data-tour="sidebar-preferences"]',
      placement: 'right',
      title: {
        en: 'Theme, Language & Android App',
        bn: 'থিম, ভাষা ও অ্যান্ড্রয়েড অ্যাপ',
      },
      description: {
        en: 'Switch between Light/Dark mode, toggle EN/বাংলা language, download the Android APK, or replay this Guide anytime from the sidebar.',
        bn: 'সাইডবার থেকে যেকোনো সময় লাইট/ডার্ক থিম, EN/বাংলা ভাষা পরিবর্তন, অ্যান্ড্রয়েড APK ডাউনলোড এবং এই গাইড পুনরায় চালু করতে পারবেন।',
      },
    },
    {
      id: 'overview-go-planner',
      target: '[data-tour="nav-planner"]',
      placement: 'right',
      title: {
        en: 'Next Stop: Planner',
        bn: 'পরবর্তী ধাপ: Planner',
      },
      description: {
        en: 'Click Planner to organize your daily tasks, priorities, and goals. We will give you a quick walkthrough there too!',
        bn: 'আপনার দৈনন্দিন কাজ ও লক্ষ্য সাজাতে Planner-এ ক্লিক করুন। সেখানেও একটি সংক্ষিপ্ত গাইড থাকবে!',
      },
      ctaLabel: {
        en: 'Open Planner',
        bn: 'Planner খুলুন',
      },
      navigateTo: '/planner',
    },
  ],

  planner: [
    {
      id: 'planner-add',
      target: '[data-tour="planner-quick-add"]',
      placement: 'bottom',
      title: {
        en: 'Add Tasks in Seconds',
        bn: 'কয়েক সেকেন্ডে টাস্ক যোগ করুন',
      },
      description: {
        en: 'Type any task title and press Enter to add it immediately to your schedule.',
        bn: 'যেকোনো কাজের নাম লিখে Enter চাপলেই সেটি তাৎক্ষণিকভাবে আপনার তালিকায় যোগ হয়ে যাবে।',
      },
    },
    {
      id: 'planner-views',
      target: '[data-tour="planner-views"]',
      placement: 'bottom',
      title: {
        en: 'Organize Your Way',
        bn: 'নিজের মতো সাজিয়ে নিন',
      },
      description: {
        en: 'Switch between List, Board (Kanban), and Priority Matrix views. Tap any task circle to mark it done, or drag & swipe to reschedule or delete.',
        bn: 'লিস্ট, বোর্ড (Kanban) এবং Priority Matrix ভিউয়ের মধ্যে পরিবর্তন করুন। কাজ শেষ হলে টিক দিন, আর সাজাতে বা মুছতে ড্র্যাগ/সয়াইপ করুন।',
      },
    },
    {
      id: 'planner-list',
      target: '[data-tour="planner-task-area"]',
      placement: 'top',
      title: {
        en: 'Complete, Edit & Swipe',
        bn: 'সম্পন্ন, এডিট ও সয়াইপ',
      },
      description: {
        en: 'Check off tasks to build momentum. Click a task to set due dates, subtasks, reminders, or delete it cleanly.',
        bn: 'টাস্ক সম্পন্ন হলে গোল বৃত্তে টিক দিন। তারিখ, সাব-টাস্ক, রিমাইন্ডার বা ডিলিট করতে যেকোনো টাস্কে ক্লিক করুন।',
      },
    },
  ],

  finance: [
    {
      id: 'finance-overview',
      target: '[data-tour="finance-nav"]',
      placement: 'bottom',
      title: {
        en: 'Your Financial Hub',
        bn: 'আপনার ফাইন্যান্স হাব',
      },
      description: {
        en: 'Track your real balance, monthly cashflow, budgets, savings pots, bills, and loans from these clean tabs.',
        bn: 'এই ট্যাবগুলো থেকে আপনার আসল ব্যালেন্স, মাসিক আয়-ব্যয়, বাজেট, সেভিংস, বিল ও ঋণ সহজেই পরিচালনা করুন।',
      },
    },
    {
      id: 'finance-wallets',
      target: '[data-tour="finance-wallets"]',
      placement: 'bottom',
      title: {
        en: 'Add Your Wallets & Cards',
        bn: 'ওয়ালেট ও কার্ড যোগ করুন',
      },
      description: {
        en: 'Start by adding your real wallets, bank accounts, or cash. On mobile, swipe cards left/right to navigate or manage accounts quickly.',
        bn: 'প্রথমে আপনার আসল ওয়ালেট, ব্যাংক অ্যাকাউন্ট বা ক্যাশ যোগ করুন। মোবাইলে কার্ডগুলো বামে/ডানে সয়াইপ করে সহজে পরিচালনা করুন।',
      },
    },
    {
      id: 'finance-tx',
      target: '[data-tour="finance-quick-add"]',
      placement: 'top',
      title: {
        en: 'Log Income & Expenses',
        bn: 'আয় ও খরচ যোগ করুন',
      },
      description: {
        en: 'Tap + Income or - Expense anytime to record a transaction. Every transaction updates your wallet balance and savings automatically.',
        bn: 'যেকোনো সময় + Income বা - Expense চেপে লেনদেন যোগ করুন। এতে আপনার ব্যালেন্স ও সেভিংস স্বয়ংক্রিয়ভাবে আপডেট হবে।',
      },
    },
    {
      id: 'finance-tabs',
      placement: 'center',
      title: {
        en: 'Transactions & Savings',
        bn: 'লেনদেন ও সেভিংস দেখুন',
      },
      description: {
        en: 'Open Activity to search or edit past transactions, and Pots to track your savings goals. All data is private to your account.',
        bn: 'আগের সব লেনদেন দেখতে ও এডিট করতে Activity ট্যাব খুলুন, আর সঞ্চয়ের লক্ষ্য দেখতে Pots ট্যাব ব্যবহার করুন। সব তথ্য শুধু আপনার অ্যাকাউন্টে সংরক্ষিত থাকে।',
      },
    },
  ],

  mind: [
    {
      id: 'mind-folders',
      target: '[data-tour="mind-folders"]',
      placement: 'right',
      title: {
        en: 'Folders & Hierarchy',
        bn: 'ফোল্ডার ও শ্রেণিবিন্যাস',
      },
      description: {
        en: 'Organize notes, PDFs, and subjects into clean nested folders so everything stays easy to find.',
        bn: 'আপনার নোট, পিডিএফ এবং বিষয়গুলো সুন্দরভাবে ফোল্ডারে সাজিয়ে রাখুন যেন সহজেই খুঁজে পাওয়া যায়।',
      },
    },
    {
      id: 'mind-upload',
      target: '[data-tour="mind-actions"]',
      placement: 'bottom',
      title: {
        en: 'Upload PDFs & Create Canvases',
        bn: 'পিডিএফ আপলোড ও ক্যানভাস তৈরি',
      },
      description: {
        en: 'Import PDF files or create a fresh note/whiteboard canvas with one click to start studying and annotating.',
        bn: 'এক ক্লিকে পিডিএফ আপলোড করুন অথবা নতুন নোট ও হোয়াইটবোর্ড ক্যানভাস তৈরি করে পড়া ও নোট নেওয়া শুরু করুন।',
      },
    },
    {
      id: 'mind-canvas-tips',
      placement: 'center',
      title: {
        en: 'Smart Canvas Tools',
        bn: 'স্মার্ট ক্যানভাস টুলস',
      },
      description: {
        en: 'Inside Study Canvas you can pick paper colors (white, dark, grey, cream, mint), toggle Infinite Canvas mode to expand automatically, and pause/enable PDF drawing separately from free canvas notes!',
        bn: 'স্টাডি ক্যানভাসের ভেতরে আপনি পেপারের রঙ বদলাতে, Infinite Canvas মোড চালু করে অসীম জায়গা নিতে এবং ফ্রি ক্যানভাস ও PDF/ছবিতে লেখার টুল আলাদাভাবে চালু বা বন্ধ করতে পারবেন!',
      },
    },
  ],

  focus: [
    {
      id: 'focus-start',
      target: '[data-tour="focus-stage"]',
      placement: 'center',
      title: {
        en: 'Start a Deep Focus Session',
        bn: 'ফোকাস সেশন শুরু করুন',
      },
      description: {
        en: 'Pick a duration, press Start, and focus without distractions. You can also switch modes like Pomodoro, Stopwatch, or Flowtime.',
        bn: 'সময় বেছে নিয়ে Start চাপুন এবং মনোযোগ দিয়ে কাজ করুন। Pomodoro, Stopwatch বা Flowtime মোডও ব্যবহার করতে পারবেন।',
      },
    },
    {
      id: 'focus-sidebar',
      target: '[data-tour="focus-nav"]',
      placement: 'right',
      title: {
        en: 'Presets, Stats & Shield',
        bn: 'প্রিসেট, পরিসংখ্যান ও শিল্ড',
      },
      description: {
        en: 'Create custom timer presets, review your daily focus minutes & streaks in Statistics, and set up Focus Shield to stay on track.',
        bn: 'কাস্টম টাইমার প্রিসেট তৈরি করুন, Statistics-এ প্রতিদিনের ফোকাস সময় ও স্ট্রিক দেখুন এবং Focus Shield চালু করে মনোযোগ ধরে রাখুন।',
      },
    },
  ],

  copilot: [
    {
      id: 'copilot-input',
      target: '[data-tour="copilot-composer"]',
      placement: 'top',
      title: {
        en: 'Speak or Type Naturally',
        bn: 'সহজ ভাষায় লিখুন বা বলুন',
      },
      description: {
        en: 'Just write things like "Breakfast 90 taka today" or "সকালের নাস্তা ৯০ টাকা". Orbit AI understands both English and বাংলা instantly.',
        bn: 'সহজভাবে লিখুন "Breakfast 90 taka today" বা "সকালের নাস্তা ৯০ টাকা"। Orbit AI বাংলা ও ইংরেজি দুটোই সাথে সাথে বুঝতে পারে।',
      },
    },
    {
      id: 'copilot-voice',
      target: '[data-tour="copilot-voice"]',
      placement: 'top',
      title: {
        en: 'Voice Input & Confirm Cards',
        bn: 'ভয়েস ইনপুট ও কনফার্ম কার্ড',
      },
      description: {
        en: 'Tap the microphone to speak hands-free. Every action shows a friendly preview card so you can review and click Confirm & Save.',
        bn: 'মাইক আইকনে চাপ দিয়ে সরাসরি কথা বলুন। সেভ করার আগে প্রতিটি কাজের একটি প্রিভিউ কার্ড দেখাবে, দেখে Confirm & Save চাপুন।',
      },
    },
  ],

  settings: [
    {
      id: 'settings-theme',
      target: '[data-tour="settings-theme"]',
      placement: 'bottom',
      title: {
        en: 'Theme & Appearance',
        bn: 'থিম ও অ্যাপিয়ারেন্স',
      },
      description: {
        en: 'Switch cleanly between Light and Dark mode across the entire workspace anytime.',
        bn: 'যেকোনো সময় সম্পূর্ণ অ্যাপে লাইট ও ডার্ক মোডের মধ্যে পরিবর্তন করুন।',
      },
    },
    {
      id: 'settings-language',
      target: '[data-tour="settings-language"]',
      placement: 'bottom',
      title: {
        en: 'Language & Currency',
        bn: 'ভাষা ও মুদ্রা',
      },
      description: {
        en: 'Choose English or বাংলা for the interface, and configure your preferred currency symbol for Finance.',
        bn: 'ইন্টারফেসের জন্য ইংরেজি বা বাংলা বেছে নিন এবং Finance-এর জন্য আপনার পছন্দের মুদ্রা নির্বাচন করুন।',
      },
    },
    {
      id: 'settings-apk',
      target: '[data-tour="settings-apk"]',
      placement: 'top',
      title: {
        en: 'Android APK & App Updates',
        bn: 'অ্যান্ড্রয়েড APK ও আপডেট',
      },
      description: {
        en: 'Download the latest Android APK, install LifeSolver as an app, apply updates, or replay this tutorial whenever you need.',
        bn: 'এখান থেকে সর্বশেষ অ্যান্ড্রয়েড APK ডাউনলোড করুন, অ্যাপ ইনস্টল করুন, আপডেট নিন অথবা প্রয়োজনে টিউটোরিয়াল পুনরায় চালু করুন।',
      },
    },
  ],
};
