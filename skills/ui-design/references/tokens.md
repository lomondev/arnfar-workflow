# Design tokens: one source per product

Read when a feature touches more than one UI role (web, Expo, desktop), when the `Design:` line of `AGENTS.md` names `tokens:`, when a spec needs a token no theme has, or when you plan or review how a theme file is produced. A design system's own token rules win (section 0 of `SKILL.md`). Versions and outside facts below were checked on 2026-12-22; an installed version wins over the one named here.

## 1. The source
- One token source per product, not per app: the file or folder that `AGENTS.md` names as `Design: { system: <path>, prototype: <path>, tokens: <path> }`.
- Without a `tokens:` path each role has its own theme and nothing compares them: the `Platforms:` line of the spec then says `tokens: per role (drift unchecked)`.
- Format: the Design Tokens Format Module 2025.10 (a Final Community Group Report of 28 October 2025, not a W3C Standard). Files end in `.tokens.json` or `.tokens`; a token has `$value` and `$type`; an alias is written `{group.token}`.
- Types of that format: color, dimension (`{ value, unit }` with unit `px` or `rem`), fontFamily, fontWeight, duration (unit `ms` or `s`), cubicBezier, number, strokeStyle, border, transition, shadow, gradient, typography.
- Three tiers: primitive (the raw scale), semantic (the role a value plays), component (only where a component needs its own value). Specs and application code name semantic tokens only.
- Two contexts change values, never names: theme (`light`, `dark`) and density (`touch`, `pointer`; `responsive.md` section 3). The Resolver module of the same version (`.resolver.json`, modifiers with contexts) can hold both in one place; use it only when the build tool of section 5 reads it.
- The size-class boundaries of `responsive.md` section 2 are tokens of the source too: medium 600, expanded 840, large 1200 (CSS px).

## 2. Names in a spec
`01-design.md` writes the semantic name once, in the spelling of the source; the UI skill of each stack gives the spelling in code.

| In the spec | Web, and desktop (it renders the web theme) | Expo |
|---|---|---|
| `text-primary` | class `text-primary` | `colors.textPrimary` |
| `bg-brand-solid` | class `bg-brand-solid` | `colors.bgBrandSolid` |

- Never a hex value, a pixel number or a name that only one theme has.
- A spacing, radius or type name that no theme has is not invented: write the nearest existing token and list `new token: <name>: <why>` under `Open questions`.
- A new color, size or radius is a change of the token source, not of a component.

## 3. The theme of each role
- One theme file per UI role: web `src/styles/theme.css` (a Tailwind `@theme` block), Expo `src/theme` (the object `useTheme()` returns), desktop the web file, unchanged inside the webview. Where `conventions:` or the role's stack skill names another path, that path is the theme.
- Every theme holds the same semantic names with the same values, in one of two ways: generated from the source by a build step, or written by hand and compared with the source by the role's `verify:`.
- A generated file is never edited: change the source and generate again. Its first line says that it is generated and from which file.
- Tailwind 4 reads a theme from CSS variables in these namespaces: `--color-*`, `--font-*`, `--text-*`, `--spacing`, `--breakpoint-*`, `--container-*`, `--radius-*`, `--shadow-*`, `--ease-*`. A generated web theme writes them; a comparison reads them.

## 4. Drift
- A name or a value present in one theme only is drift. In a spec it is one line under `Open questions`: `Token drift: <name>: <role>: <value or missing> | <role>: <value or missing>`. Never write a second value into the spec to cover it.
- The designer checks the names its spec uses against the theme file of every role in `Platforms:`. Values across whole themes are checked only by a script (section 5).
- A reviewer reports a `Visual:`, `Effects:` or `Motion:` line that names a different token or value per platform with no `Token drift:` line.
- Closing drift is a planned task of the roles that own the theme files; a designer or reviewer never edits a theme.

## 5. Tools (options, not requirements)
Adding a build tool is the owner's decision: list the options under `Open questions`. Before installing one, check its current version and its support for the format.

| Option | Gives | Limits |
|---|---|---|
| Compare only: a script in each role's `verify:` diffs the names and values of the theme against the source | no build step, no dependency | drift is found after it is written, not prevented |
| A script of the repo generates every theme from the source | no dependency | the team maintains it |
| Terrazzo (`@terrazzo/cli` 2.11.0) | its changelog states full support of 2025.10 including resolvers; a plugin writes a Tailwind 4 theme; outputs CSS, Sass, JS and TS, Swift | no React Native plugin is listed: check that its JS or TS output fits the object `useTheme()` returns |
| Style Dictionary 5.8.1 | dimension objects, structured color and duration of 2025.10; the larger set of plugins | its own docs call 2025.10 support a work in progress; no Resolver support was found, so one source set per context; needs Node 22 or newer |

- Figma: its help page says variables are imported and exported as Design Tokens JSON per mode, with dimensions in px and durations in s only. The date of that page was not confirmed: check it before planning a round trip.
- NativeWind is not a way to share the web theme with Expo yet: version 5 (on Tailwind 4) is a release candidate marked as not for production, and version 4 is tied to Tailwind 3. Check its status before proposing it.
