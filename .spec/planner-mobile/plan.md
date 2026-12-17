# Architecture & Implementation Plan: Mobile Planner Parity

## 1. Shared Design Tokens & UI Library Mapping
- **Accent & Semantic Palette**:
  - Primary Action Accent: `#4D6BFE` (TickTick crisp indigo-blue; high contrast with white foreground `4.7:1+`).
  - Priority Flags: High/Urgent `#E03131` (Red), Medium/High `#FFB000` (Amber), Low `#4D6BFE` (Blue), None `#71717A` (Zinc).
  - Surfaces (Dark Mode): Canvas `#000000` / `bg-background-full`, Grouped Card `#141416` (`#18181B`), Elevated Sheet/Popover `#1E1E22` / `#242426`, Hairline Border `rgba(255,255,255,0.08)`.
  - Surfaces (Light Mode): Canvas `#FBFBFD`, Grouped Card `#FFFFFF`, Elevated Sheet/Popover `#FFFFFF`, Hairline Border `rgba(0,0,0,0.08)`.
- **Adnan UI/UX Library Synthesis (Web)**:
  - **BoardUI**: Semantic tokens (`text-text-primary`, `text-text-secondary`, `bg-background-primary-default`, `border-separator-border`), `cx()`.
  - **Transitions.dev**: `.td-popover-enter`, `.td-pressable`, `.td-row-settle` (reduced-motion safe CSS animations).
  - **Bencho**: Tactile spring checkbox (`BenchoTaskCheckbox` or rounded-square TickTick-style spring checkbox), week strip spring selection pill (`motion.span` `layoutId`), `toast`.
  - **Astryx**: Clean surface elevation primitives without glow/slop.

## 2. File Ownership & Parallel Subagent Workstreams

### Workstream A — Web Mobile Planner (`frontend/src/Planner/`)
1. `frontend/src/Planner/components/mobile/quickAddOptions.ts`
   - Shared `QuickAddOptionId` (`date`, `priority`, `tag`, `list`, `image`, `template`, `convert_note`, `fullscreen`), metadata, persistence (`lifesolver.planner.mobile.quickadd.options`), and reorder/toggle helpers.
2. `frontend/src/Planner/components/mobile/MobileWeekStrip.tsx`
   - 7-day swipeable/navigable week strip (`Sun..Sat`), `#4D6BFE` active day circle, task-count dots under days, month label helper.
3. `frontend/src/Planner/components/mobile/MobileQuickAddSheet.tsx`
   - Bottom sheet (`What would you like to do?`), customizable toolbar, Priority popover (4 rows), Tag picker popover, List picker popover, Date quick-picker popover, More (`•••`) popover (`Image`, `Template`, `Convert to Note`, `Full-Screen`, `Settings`), and embedded `MobileQuickAddSettingsView` (`← Settings` with live preview + `Edit Options` + `More` reorderable list).
4. `frontend/src/Planner/components/mobile/MobilePlannerView.tsx`
   - Ultra-minimal mobile experience rendered inside `PlannerPage.tsx` under `md:hidden` (while existing desktop workspace uses `hidden md:flex` / `hidden md:block` so laptop/desktop stays 100% unchanged!).
   - Includes minimal header (`December` + 3 icons: Filter/SmartViews, Layout Mode switcher for List/Board/Matrix/Focus, More `⋮`), `MobileWeekStrip`, clean grouped task cards with rounded-square spring checkboxes, empty state, and floating `#4D6BFE` `+` FAB above `Sidebar`'s bottom nav.
5. `frontend/src/Planner/PlannerPage.tsx`
   - Minimal responsive integration: wrap desktop `<header>` + desktop body in `hidden md:flex` / `hidden md:block` and render `<MobilePlannerView />` in `md:hidden`, sharing all existing state (`tasks`, `lists`, `selectedTaskId`, `isCreateModalOpen`, `isMobileSidebarOpen`, `isCommandOpen`, `focusActiveTask`, `viewMode`, etc.)!

### Workstream B — Flutter / Dart Planner (`flutter/lib/planner/`)
1. `flutter/lib/planner/models/quick_add_option.dart` & `flutter/lib/planner/providers/quick_add_options_provider.dart`
   - `QuickAddOptionId` enum & `QuickAddOptionsNotifier` persisted via `FlutterSecureStorage` (`planner_quick_add_options_v1`), mirroring Web 1:1.
2. `flutter/lib/planner/widgets/minimal_week_strip.dart`
   - 7-day swipeable `PageView` / horizontal week strip with `#4D6BFE` active day circle and task dot indicators.
3. `flutter/lib/planner/sheets/quick_add_task_sheet.dart`
   - Upgraded to match Screenshots 2, 3, 4: `"What would you like to do?"`, dynamic customizable toolbar, anchored Priority menu (`High Priority`, `Medium Priority`, `Low Priority`, `No Priority`), Tag & List & Date pickers, `•••` More menu (`Image`, `Template`, `Convert to Note`, `Full-Screen`, `Settings`), and `#4D6BFE` circular Send button.
4. `flutter/lib/planner/screens/quick_add_settings_screen.dart`
   - Full Screenshot 5 `← Settings` screen with live Preview card, `Edit Options` card (locked `Date`, red `-`, drag handles via `ReorderableListView`), `More` divider, and green `+` addable items.
5. `flutter/lib/planner/widgets/task_list_view.dart` & `flutter/lib/planner/screens/planner_screen.dart`
   - Refactored to the exact minimal TickTick-inspired aesthetic: pure dark canvas (`#000000` in dark mode / clean light support), Month title + 3 minimal header icons (Smart View/Filter, View Mode/Focus, More `⋮`), `MinimalWeekStrip`, grouped rounded cards (`Overdue`, `Today`/selected day, `Upcoming`, collapsible `Completed`) with rounded-square priority checkboxes and right-aligned `Today` accent labels, and `#4D6BFE` `+` FAB!

## 3. Verification Strategy
- Web: `cd frontend; npm run check` (`tsc --noEmit`) + `npm run build` (`vite build`).
- Flutter: `cd flutter; flutter analyze lib/planner lib/home lib/_core` + `flutter test` (if planner tests exist or add unit tests for quick-add options & date strip logic).
- Security & Apple HIG audit pass across all new/modified files.
