# Mobile and responsive

Read when a screen is used on a phone, or when you write the `Visual:` line of a screen. A design system's own breakpoints and sizes win (section 0 of `SKILL.md`). Values marked `G` are common practice, not measured on this team's devices; `W` are WCAG 2.2 (see `accessibility.md`); `S` are the width classes of the Android window size classes, used here for every platform. This file covers a desktop window only where a row or cell says so: for a desktop role the window, menus, shortcuts and the `## Commands` table are in `desktop.md`.

## 1. Decide the primary device first
Per feature, from `Usage:` and the frontend role's `note:`: phone first, desktop first, or both. Self-serve and Customer app default to phone first; Work tool and Back office to desktop first, with a usable phone view when staff use it away from a desk. Unknown goes under `Open questions`. A desktop role is desktop first; its window still resizes, so the minimum width in its `Window:` line decides which size classes it reaches.

## 2. Widths to design and check
Name a layout by the size class of its window, never by a device: a browser window, a tablet split view and a desktop window all pass through every width.

| Size class | Window width (CSS px; pt or dp in a native app) | Check at | Source |
|---|---|---|---|
| compact | under 600 | 320, the reflow floor: the narrowest a page must work at without two-way scrolling (W 1.4.10); and one common phone width, 360-430 (G) | S |
| medium | 600 to 839 | 768: tablet, and a phone turned sideways (G) | S |
| expanded | 840 and up | 1024 (G) | S |
| large | from 1200; part of expanded unless the layout changes there | 1280 or wider (G) | S |
A desktop window is checked at the minimum and the default size of its `Window:` line instead of at 320.
Breakpoints come from the design system or theme; a spec names the breakpoint token, not a pixel number. Design the narrow layout first for phone-first screens and add room as width grows. Page regions and navigation switch on the class of the window; a component inside a pane switches on the width of its container, never on the window.

## 3. Input: touch and pointer
The input decides target size and density, not the width. A web page and a desktop webview serve both: they take the touch sizes when the main pointer is coarse (the `pointer: coarse` media query). An Expo app on a device is always touch.
- Main controls on touch screens at least 44 by 44 CSS px (`team default`; the WCAG minimum is 24 by 24, 2.5.8); small controls get space around them.
- Pointer: a target is never under 24 by 24 CSS px (the same 2.5.8 minimum); rows and controls may be denser than on touch, at the density of the design system or the nearest similar screen.
- Phone only: keep the primary action and navigation inside easy thumb reach: bottom of the screen, not the top corners (`G`); where the repo's layout skill places the primary action, that wins. A fixed bottom bar must not cover the focused control or the last row of content (2.4.11): leave padding equal to the bar, and respect the device safe area (`env(safe-area-inset-bottom)`).
- Nothing important happens on hover only; every hover cue has a tap equivalent. With a pointer, hover may add information but is never the only way to reach it or to act; a right-click menu repeats actions that are visible elsewhere.
- Gestures (swipe, drag, long press) always have a visible, single-tap alternative (2.5.1, 2.5.7).
- The on-screen keyboard covers about half the screen: the focused field and its error stay visible; the right input type (email, number, tel) is set; the submit action does not hide behind the keyboard.
- Desktop: every frequent action has a keyboard shortcut, listed in the screen's `Keys:` line (`desktop.md`).

## 4. Layout that changes with width
- One column in compact for forms and detail pages; regions stack in the order a user needs them, not the order of the expanded layout.

| | Compact (phone, narrow browser) | Desktop window |
|---|---|---|
| **Tables** | become cards or a list with the key facts first, or scroll sideways inside the table only when comparing columns is the task. The page itself never scrolls sideways. | stay tables; columns resize; the arrow keys move between rows |
| **Navigation** | a bottom bar of 5 destinations at most, or a drawer; the current place is marked in text and shape, not color alone | a sidebar plus the menu bar (`desktop.md`); the current place is marked the same way |
| **Dialogs** | a sheet from the bottom or full screen; the close control stays reachable | a centred modal, or the native dialog of the system |
- **Carousels and rows of cards:** show a part of the next card as a cue; arrows and dots stay as tap alternatives.
- **Images:** fixed aspect ratio so the layout does not jump while loading.

## 5. Text
- Text at 16 px or more on phone; Lao text 1-2 px larger with the line heights in `ux-heuristics` B. Do not set a font size in a way that stops 200% text resize (1.4.4).
- No fixed-height boxes for text; a label can grow to two lines or 40% longer (`ux-heuristics` B). Truncate only with a way to read the full text.
- Money, dates and IDs do not wrap.

## 6. Performance on a phone
Test on a mid-range phone or a throttled CPU, not only the developer machine (`motion-performance.md`). Heavy animation and large images are the usual cost.

## 7. In the spec
Per screen: `- Responsive: <primary device, layout at compact / medium / expanded (one line each, named by the theme's breakpoint token; "same as <class>" is allowed; large only when the layout changes there), what the table becomes, where the primary action sits, what a bottom bar covers; touch: gestures and their tap alternative; pointer: what hover adds>`. With several platforms the line is written once for the screen; a class one platform lays out differently goes in `Differs by platform:`; of layout that line holds only the navigation container, the dialog shape, the back behaviour and system UI (an element or action only one platform shows is written there too). A reviewer checks the line exists and matches the design system's breakpoints; the running page is checked with `ui-audit`.
