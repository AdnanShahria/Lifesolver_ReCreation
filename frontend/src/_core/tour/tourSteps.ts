export type TourId =
  | 'overview'
  | 'planner'
  | 'finance'
  | 'mind'
  | 'focus'
  | 'assets'
  | 'copilot'
  | 'settings';

export interface LocalizedText {
  en: string;
  bn: string;
}

export interface LocalizedList {
  en: string[];
  bn: string[];
}

export interface TourStep {
  id: string;
  target?: string; // CSS selector matching [data-tour="..."]
  title: LocalizedText;
  description: LocalizedText;
  details?: LocalizedList; // Optional detailed bullet-point breakdown
  tip?: LocalizedText; // Optional pro tip / warning callout
  ctaLabel?: LocalizedText;
  navigateTo?: string; // Optional route to navigate when completing this step
  tabQuery?: string; // Optional ?tab=... value to activate automatically when entering this step
  placement?: 'top' | 'bottom' | 'left' | 'right' | 'center';
}

export const TOUR_ROUTE_MAP: Record<TourId, string> = {
  overview: '/dashboard',
  planner: '/planner',
  finance: '/finance',
  mind: '/mind',
  focus: '/focus',
  assets: '/assets',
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
  if (clean.startsWith('/assets') && !clean.startsWith('/assets/shared')) return 'assets';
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

  assets: [
    {
      id: 'assets-intro',
      tabQuery: 'overview',
      target: '[data-tour="assets-topnav"]',
      placement: 'bottom',
      title: {
        en: 'Welcome to Assets',
        bn: 'Assets পেজে স্বাগতম',
      },
      description: {
        en: 'Your clean, business-friendly tracker for everything you own — item value, warranties, maintenance, and upcoming reminders in 5 simple tabs.',
        bn: 'আপনার সব জিনিসের মূল্য, ওয়ারেন্টি ও রক্ষণাবেক্ষণ সহজে ট্র্যাক করার জন্য ৫টি পরিষ্কার ট্যাবে সাজানো হয়েছে Assets পেজটি।',
      },
      details: {
        en: [
          '5 Clean Tabs: Overview, Inventory (includes Warranties!), Maintenance, plus Insurance (Coming Soon) and Alerts (Coming Soon).',
          'Need to store receipts, warranties, contracts, or IDs? Open Private Vault inside Second Mind!',
          'PDF icon (top right): downloads a clean printable summary of all your items.',
          '? icon (Guide): replay this guide anytime.',
          '+ Add button: quickly add a new item from any tab.',
        ],
        bn: [
          '৫টি সহজ ট্যাব: Overview, Inventory (ওয়ারেন্টি এখানেই একসাথে!), Maintenance, এবং ভবিষ্যতের জন্য Insurance (Coming Soon) ও Alerts (Coming Soon)।',
          'রসিদ, ওয়ারেন্টি কার্ড, চুক্তিপত্র বা আইডি কার্ড নিরাপদে রাখতে Second Mind → Private Vault ব্যবহার করুন!',
          'উপরের PDF আইকন: আপনার সব আইটেমের প্রিন্টেবল সামারি ডাউনলোড করে।',
          '? আইকন: যেকোনো সময় এই গাইডটি আবার চালু করুন।',
          '+ Add বাটন: যেকোনো ট্যাব থেকে দ্রুত নতুন আইটেম যোগ করুন।',
        ],
      },
    },
    {
      id: 'assets-sidebar',
      tabQuery: 'overview',
      target: '[data-tour="assets-sidebar"]',
      placement: 'right',
      title: {
        en: 'Compact Sidebar & Warranty Badge',
        bn: 'সাইডবার ও ওয়ারেন্টি ব্যাজ',
      },
      description: {
        en: 'Jump quickly between your views or collapse the sidebar for extra space.',
        bn: 'দ্রুত যেকোনো ট্যাবে যান অথবা বেশি জায়গার জন্য সাইডবারটি ছোট (Collapse) করে রাখুন।',
      },
      details: {
        en: [
          'Amber badge next to Inventory: shows how many items have warranties expiring within the next 30 days.',
          '"Soon" tags mark Insurance and Alerts as upcoming features.',
        ],
        bn: [
          'Inventory-র পাশের হলুদ সংখ্যা: আগামী ৩০ দিনে কয়টি আইটেমের ওয়ারেন্টি শেষ হচ্ছে তা দেখায়।',
          '"Soon" ব্যাজ দেখায় যে Insurance এবং Alerts সামনে আসছে।',
        ],
      },
    },
    {
      id: 'assets-overview-kpis',
      tabQuery: 'overview',
      target: '[data-tour="assets-overview-kpis"]',
      placement: 'bottom',
      title: {
        en: 'Portfolio & Value Snapshot',
        bn: 'সম্পদের সারসংক্ষেপ',
      },
      description: {
        en: 'See your total estimated value, active items, expiring warranties, and upcoming maintenance at a glance.',
        bn: 'এক নজরে মোট আনুমানিক মূল্য, সক্রিয় আইটেম, শেষ হতে চলা ওয়ারেন্টি ও পেন্ডিং মেইনটেন্যান্স দেখুন।',
      },
      details: {
        en: [
          'Portfolio Value: current estimated value after depreciation, plus original purchase cost.',
          'Active Items: total tracked items, bundled kits, and lent-out items.',
          'Warranties Expiring (30d): urgent warranties ending soon.',
          'Maintenance Due: upcoming upkeep or repair tasks.',
        ],
        bn: [
          'Portfolio Value: অবচয় বাদ দিয়ে বর্তমান মোট মূল্য এবং আসল কেনা দাম।',
          'Active Items: মোট আইটেম, কিট/বান্ডেল এবং কাউকে ধার দেওয়া আইটেমের সংখ্যা।',
          'Warranties Expiring (30d): আগামী ৩০ দিনে শেষ হতে যাওয়া ওয়ারেন্টি।',
          'Maintenance Due: সামনে থাকা সার্ভিসিং বা মেরামতের কাজ।',
        ],
      },
    },
    {
      id: 'assets-overview-coverage',
      tabQuery: 'overview',
      target: '[data-tour="assets-overview-coverage"]',
      placement: 'top',
      title: {
        en: 'Warranty Snapshot, Return Windows & Activity',
        bn: 'ওয়ারেন্টি স্ন্যাপশট, রিটার্ন উইন্ডো ও অ্যাক্টিভিটি',
      },
      description: {
        en: 'Stay ahead of closing return deadlines, check how many items are protected by warranty, and review recent updates.',
        bn: 'কতগুলো আইটেমে ওয়ারেন্টি চালু আছে, কোনগুলোর রিটার্ন ডেডলাইন শেষ হচ্ছে এবং সর্বশেষ পরিবর্তনগুলো এখানে দেখুন।',
      },
      tip: {
        en: 'Your private documents (receipts, PDFs, IDs, contracts) now live in Second Mind → Private Vault.',
        bn: 'আপনার রসিদ, পিডিএফ, চুক্তিপত্র বা আইডি কার্ড এখন Second Mind → Private Vault-এ নিরাপদে রাখা হয়।',
      },
    },
    {
      id: 'assets-quick-add',
      tabQuery: 'inventory',
      target: '[data-tour="assets-add-btn"]',
      placement: 'bottom',
      title: {
        en: 'Add an Item in 5 Seconds',
        bn: 'মাত্র ৫ সেকেন্ডে আইটেম যোগ করুন',
      },
      description: {
        en: 'Click "+ Add" to open Quick Add Item. Only 4 clean essentials are shown by default — tap any optional chip only when you need it.',
        bn: '"+ Add" চাপলে Quick Add Item খুলবে। শুরুতে মাত্র ৪টি সহজ ঘর থাকে — প্রয়োজনে নিচের অপশনাল চিপগুলোতে ক্লিক করুন।',
      },
      details: {
        en: [
          '4 Essentials: Item Name, Price/Cost (default BDT ৳), Purchase Date, Category + "Covered by insurance" toggle.',
          'Auto Fill (Free): paste any invoice, SMS, or Daraz/Star Tech/Ryans receipt to auto-fill details offline right in your browser.',
          'Brand / Serial: Brand, Model #, Serial #, Item Code (auto), and Barcode/UPC lookup.',
          'Warranty & Return: Store/Vendor, Return Window (days), Currency, and 1-click Warranty buttons (6m, 1 Year, 2 Years, 3 Years, +1 Year, Clear).',
          'Labels & Extra Info: optionally connect a Finance Expense, pick labels, or add simple extras like Order ID, Shop Phone, or Invoice Link.',
          'Notes: a clean box for anything important (advanced safety tracking is tucked cleanly underneath).',
        ],
        bn: [
          '৪টি মূল তথ্য: আইটেমের নাম, দাম (ডিফল্ট BDT ৳), কেনার তারিখ, ক্যাটাগরি এবং "Covered by insurance" টগল।',
          'Auto Fill (Free): যেকোনো SMS, Daraz/Star Tech/Ryans রসিদ পেস্ট করুন — সরাসরি ব্রাউজারেই (১০০% ফ্রি ও অফলাইনে) তথ্যগুলো পূরণ হয়ে যাবে।',
          'Brand / Serial: ব্র্যান্ড, মডেল #, সিরিয়াল #, Item Code (অটো) এবং বারকোড/UPC লুকআপ।',
          'Warranty & Return: দোকান, রিটার্ন দিন, মুদ্রা এবং ১-ক্লিক ওয়ারেন্টি বাটন (6m, 1 Year, 2 Years, 3 Years, +1 Year, Clear)।',
          'Labels & Extra Info: চাইলে Finance-এর কোনো খরচের সাথে যুক্ত করুন, লেবেল দিন, বা Order ID / Shop Phone / Invoice Link লিখুন।',
          'Notes: প্রয়োজনীয় নোট রাখার পরিষ্কার বক্স (অ্যাডভান্সড সেফটি অপশন নিচে আলাদা রাখা হয়েছে)।',
        ],
      },
    },
    {
      id: 'assets-inventory-toolbar',
      tabQuery: 'inventory',
      target: '[data-tour="assets-inventory-toolbar"]',
      placement: 'bottom',
      title: {
        en: 'Filter Warranties & Search Fast',
        bn: 'ওয়ারেন্টি ফিল্টার ও দ্রুত সার্চ',
      },
      description: {
        en: 'Warranties are now built right inside Inventory! Use the horizontal filter pills to instantly find expiring, active, expired, insured, or lent-out items.',
        bn: 'ওয়ারেন্টি এখন আলাদা ট্যাবে নয়, সরাসরি Inventory-র ভেতরেই আছে! উপরের ফিল্টার পিল দিয়ে এক ক্লিকে খুঁজে নিন কোনটির ওয়ারেন্টি আছে, শেষ হচ্ছে, শেষ হয়ে গেছে বা ধার দেওয়া আছে।',
      },
      details: {
        en: [
          'Filter Pills (with live counts): All, Has Warranty, Expiring Soon, Expired, No Warranty, Insured, and Lent Out.',
          'Instant Search: searches Name, Item Code, Brand, Model, Serial, Barcode, Store, Borrower, and Labels.',
          'CSV Export & Import: back up your list or add multiple items at once.',
        ],
        bn: [
          'ফিল্টার পিল (লাইভ সংখ্যাসহ): All, Has Warranty, Expiring Soon, Expired, No Warranty, Insured এবং Lent Out।',
          'দ্রুত সার্চ: নাম, কোড, ব্র্যান্ড, মডেল, সিরিয়াল, বারকোড, দোকান, ধারগ্রহীতার নাম বা লেবেল দিয়ে খুঁজুন।',
          'CSV Export ও Import: ব্যাকআপ রাখুন অথবা একসাথে অনেক আইটেম ইমপোর্ট করুন।',
        ],
      },
    },
    {
      id: 'assets-inventory-cards',
      tabQuery: 'inventory',
      target: '[data-tour="assets-inventory-grid"]',
      placement: 'top',
      title: {
        en: 'Compact Item Rows & Detail Panel',
        bn: 'কমপ্যাক্ট আইটেম রো ও বিস্তারিত প্যানেল',
      },
      description: {
        en: 'Every item sits in a clean, compact row showing its price, warranty countdown badge, and quick icon actions.',
        bn: 'প্রতিটি আইটেম এখন পরিষ্কার ও কমপ্যাক্ট সারিতে দেখায় — দাম, ওয়ারেন্টি কাউন্টডাউন ব্যাজ ও দ্রুত কাজের বাটনসহ।',
      },
      details: {
        en: [
          'Click any item name or Details icon to open the right-side Detail Panel where you can add/delete warranties, print a QR label, download an Ownership Report PDF, run a Safety Check, or link to Planner/Finance.',
          'Check 1 or more items to bring up the bottom Batch Dock (Mark Insured, Recall/Safety Check, Delete).',
          'Use Lend / Return to keep track of items borrowed by friends or family.',
        ],
        bn: [
          'যেকোনো আইটেমের নাম বা Details বাটনে ক্লিক করলে ডান পাশের প্যানেল খুলবে — সেখানে ওয়ারেন্টি যোগ/মুছা, QR লেবেল প্রিন্ট, Ownership Report PDF, Safety Check ও Planner/Finance লিংক করতে পারবেন।',
          '১ বা একাধিক আইটেমে টিক দিলে নিচে Batch Dock আসবে (একসাথে Insured বা Delete করার জন্য)।',
          'কাউকে কোনো জিনিস ধার দিলে Lend / Return দিয়ে নাম ও তারিখ সেভ রাখুন।',
        ],
      },
    },
    {
      id: 'assets-maintenance',
      tabQuery: 'maintenance',
      target: '[data-tour="assets-maintenance-view"]',
      placement: 'top',
      title: {
        en: 'Maintenance & Recurring Care',
        bn: 'মেইনটেন্যান্স ও রিকারিং রিমাইন্ডার',
      },
      description: {
        en: 'Schedule routine servicing, filter changes, repairs, or upgrades for your items or home.',
        bn: 'এসি সার্ভিসিং, ফিল্টার বদলানো, মেরামত বা আপগ্রেডের মতো কাজগুলো সহজে সিডিউল করে রাখুন।',
      },
      details: {
        en: [
          'Set "Repeat (days)" (e.g. 90): when you click Complete, the next cycle schedules automatically!',
          'Click "Planner" on any task to add it straight into your Planner schedule.',
        ],
        bn: [
          '"Repeat (days)" সেট করলে (যেমন ৯০), Complete চাপলেই স্বয়ংক্রিয়ভাবে পরের সাইকেল তৈরি হয়ে যাবে!',
          '"Planner" বাটনে ক্লিক করলে কাজটি সরাসরি আপনার Planner-এ যোগ হবে।',
        ],
      },
    },
    {
      id: 'assets-coming-soon',
      tabQuery: 'insurance',
      target: '[data-tour="assets-insurance-view"]',
      placement: 'center',
      title: {
        en: 'Insurance & Smart Alerts (Coming Soon)',
        bn: 'Insurance ও Alerts (শীঘ্রই আসছে)',
      },
      description: {
        en: 'Insurance tracking and automated Alerts & Sharing are kept intentionally clean as Coming Soon placeholders while we keep your daily workspace fast and uncluttered.',
        bn: 'আপনার দৈনন্দিন কাজ যেন হালকা ও ঝামেলামুক্ত থাকে, তাই Insurance ও Alerts সেকশন দুটি আপাতত Coming Soon হিসেবে রাখা হয়েছে।',
      },
      tip: {
        en: 'You are all set! Replay this guide anytime from the "?" icon in the top bar.',
        bn: 'সব রেডি! উপরের "?" আইকন থেকে যেকোনো সময় এই গাইড আবার দেখতে পারবেন।',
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
