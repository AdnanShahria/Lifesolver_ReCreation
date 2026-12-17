# Tasks Breakdown: Mobile Planner Parity

- [x] **T1 [Research]**: Inspect existing Web Planner, Flutter Planner, backend API schemas, and design systems.
- [x] **T2 [Spec]**: Write `.spec/planner-mobile/spec.md`, `plan.md`, and `tasks.md`.
- [x] **T3 [Web-Logic]**: Implement `quickAddOptions.ts` (option registry, localStorage persistence, reorder/toggle helpers) & week date utilities.
- [x] **T4 [Web-UI]**: Implement `MobileWeekStrip.tsx`, `MobileQuickAddSheet.tsx` (with Priority popover, More popover, Templates, Note toggle, Full-Screen handoff, and `Edit Options` Settings view), and `MobilePlannerView.tsx`.
- [x] **T5 [Web-Integration]**: Integrate `MobilePlannerView` into `PlannerPage.tsx` under `md:hidden` while keeping desktop (`>= md`) 100% preserved.
- [x] **T6 [Flutter-Logic]**: Implement `quick_add_option.dart` and `quick_add_options_provider.dart` with persistent storage, plus selected date state in `planner_providers.dart`.
- [x] **T7 [Flutter-UI]**: Implement `minimal_week_strip.dart`, `quick_add_settings_screen.dart`, upgrade `quick_add_task_sheet.dart` (Screenshots 2–5), and update `task_list_view.dart` & `planner_screen.dart` (Screenshot 1).
- [x] **T8 [Security & HIG]**: Run `/claude-red` AppSec check (XSS, input validation, URL sanitization) & `apple-design` 5-lens + `unslop` audit across Web Mobile and Flutter files.
- [x] **T9 [QA]**: Run `npm run check`, `npm run build`, `flutter analyze`, and unit tests; update tasks & verify zero errors.
