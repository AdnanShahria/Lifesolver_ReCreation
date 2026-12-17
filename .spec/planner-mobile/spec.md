# Feature Specification: Minimal TickTick-Inspired Mobile Planner (Web Mobile + Flutter)

## 1. Overview & Product Thesis
Users find dense multi-panel task planners overwhelming on mobile screens. This feature introduces an **ultra-minimal, calm, TickTick-inspired Planner mobile experience** across both:
1. **Website Mobile (`< 768px` / `< md`)** inside `frontend/src/Planner/` — leaving the existing laptop/desktop Planner (`>= md`) **100% untouched**.
2. **Flutter Mobile App (`flutter/lib/planner/`)** — delivering 1:1 visual, layout, color, typography, and interaction parity with the Web Mobile design.

## 2. User Stories & Acceptance Criteria

### US-1: Minimal Calendar & Grouped Task List (Screenshot 1)
- **Given** a user opens `/planner` on a mobile viewport (`< 768px`) or opens the Planner tab in the Flutter app,
- **When** the screen renders,
- **Then** they see:
  - A minimal header with the active Month title (e.g., `December`, or active list/smart-view label with quick return) and 3 clean action icons on the right: Filter/Views, Layout/Mode (`List`, `Board`, `Matrix`, `Focus`), and More (`⋮`).
  - A 7-day horizontal week strip (`Sun 13` .. `Sat 19`) with week navigation/swipe, a solid `#4D6BFE` circular highlight on the selected day, and subtle `#4D6BFE` dot indicators beneath dates that have active tasks.
  - Grouped task cards (`Overdue`, `Today` or selected date label, `Tomorrow`/`Upcoming`, collapsible `Completed`) rendered in clean dark elevated cards (`#141416` dark / `#FFFFFF` light) with subtle hairlines.
  - Each task row displays a priority-tinted rounded-square checkbox (`44×44px` tap target), crisp title, and right-aligned date/time tag (`Today` in `#4D6BFE`).
  - A floating circular `+` FAB (`56×56px`, `#4D6BFE`) at bottom-right above the bottom navigation bar.

### US-2: Quick Add Bottom Sheet (Screenshot 2)
- **Given** the user taps the `+` FAB,
- **When** the Quick Add sheet opens,
- **Then**:
  - An autofocused borderless input with placeholder `"What would you like to do?"` appears above the keyboard.
  - A customizable horizontal action toolbar displays enabled tools in user-configured order (`Date`, `Priority`, `Tag`, `List`, plus any promoted tools like `Image`, `Template`, `Convert to Note`, `Full-Screen`) followed by `•••` (More) and the circular `#4D6BFE` Send (`➤`) / Voice-ready button on the right.
  - Pressing Send or `Enter` creates the task via the existing Planner API (`useCreateTask` / `tasksProvider`) with optimistic UI feedback and closes or resets smoothly.

### US-3: Priority Popover Menu (Screenshot 3)
- **Given** the user taps the Flag (`Priority`) icon in the Quick Add toolbar,
- **When** the popover opens directly above the icon,
- **Then** it displays 4 clean options (`min-h-[44px]`):
  - Red Flag: `High Priority` (`urgent`)
  - Amber Flag: `Medium Priority` (`high`)
  - Blue Flag: `Low Priority` (`low`)
  - Gray Flag: `No Priority` (`none`)
  Selecting an option updates the toolbar flag tint and closes the popover immediately.

### US-4: More (`•••`) Popover Menu (Screenshot 4)
- **Given** the user taps `•••` in the Quick Add toolbar,
- **When** the popover opens above `•••`,
- **Then** it displays:
  - `Image` (attach/insert image markdown note or checklist attachment safely)
  - `Template` (pick from `QUICK_ADD_TEMPLATES` to prefill title, priority, tags, subtasks)
  - `Convert to Note` (toggles `kind` between `'TEXT'` and `'NOTE'`)
  - `Full-Screen` (expands into full `CreateTaskModal` / full-screen editor preserving entered title/date/priority/tags/list)
  - `Settings` (opens the **Edit Options** customization view)

### US-5: Quick Add Settings / Edit Options Screen (Screenshot 5)
- **Given** the user selects `Settings` from the `•••` menu,
- **When** the Settings view opens (`← Settings`),
- **Then**:
  - A live Preview card at the top renders `"What would you like to do?"` with the exact active toolbar icons and blue Send button.
  - Below `"Edit Options"`, active options are shown in a rounded card (`Date` locked with gray `-`, removable options with red `-` and drag/reorder controls `≡`).
  - A `"More"` divider separates inactive options shown with green `+` buttons and reorder controls.
  - Tapping `-` / `+` or reordering updates the live preview immediately and persists preferences (`localStorage` on Web, `FlutterSecureStorage` on Flutter).

## 3. Non-Functional, Apple HIG & Security Invariants
- **Desktop Preservation**: `>= 768px` (`md:`+) Web Planner layout must not be altered.
- **Accessibility (Apple HIG Lens 1)**: Minimum `44×44px` (`44×44dp`) hit targets on all mobile interactive controls; `>= 4.5:1` contrast; `prefers-reduced-motion` / `MediaQuery.disableAnimations` respected; `aria-label` / `Semantics` on all icon buttons.
- **Layer & Material Discipline (Lens 2)**: Translucent/blur glass reserved strictly for floating bars, sheets, and popovers—never on content cards/rows.
- **Security (`/claude-red`)**: No `dangerouslySetInnerHTML`, no unvalidated URL injection in note/image attachments, strict input trimming and schema-compliant API payloads, safe error handling without leaking stack traces.
