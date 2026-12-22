# Designer: a screen with a reference

Read when the task's `references:` or `Project type` names a prototype, a Figma file or an image (a prototype folder counts, whichever screens it has a page for). Each entry adds to the step of `designer.md` with the same number, for the screens that have a reference; it replaces none of that step. A screen with no reference follows `designer.md` alone.

3. A Figma reference is read from the files the orchestrator saved (paths in the task's `references:`); record URL and node id in `Reference:`. Do not paste Figma content.

3a. A reference may cover only some screens. A dialog, tab or other view that the reference does not show is a screen of its own: classify it `none`, not as part of the screen that has a reference.

3b. With a reference, fill only what it does not show (a whole screen, or a state such as loading, empty or error) and mark it `not in reference`; write your default into the spec, and step 3c lists it as a question for the user to confirm.

3c. With a reference, follow it and use `ui-design` only for the gaps. Under `Open questions` list what the user must decide: for a screen with a reference, each `not in reference` item. When the reference shows something the repo code does not implement, or the reverse, keep the reference and list the conflict under `Open questions` (a feature already built follows step 2 instead). A text glyph in a reference (for example ✓ ✗ ! • →) counts as an icon: map it to the project's existing icon for that meaning (cite the file) or write `open question`; when the code already shows no icon for it, write `none (code wins)`.

3d. For a screen with a reference, check the reference too; when the reference itself fails an item, record the deviation under `Open questions` and never change the reference silently.

Template, the `Reference:` line: for a prototype or image also `in it: <UI states and data statuses shown>` and `not in reference: <states or the whole screen>`, after the path.
