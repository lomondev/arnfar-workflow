# Designer: a screen with motion beyond built-in

Read when a screen has an element whose motion goes beyond its component's built-in motion. These add to steps 1 and 1a of `designer.md`. Built-in motion is not listed in the spec and needs none of this.

- Read `references/motion.md` of `ui-design` and list it under Skills read. It is read only in this case: a screen has motion beyond its components' built-in motion.
- Resolve the motion level of each screen with `ui-design` `references/motion.md` section 1a (a missing level is not `default`: the Personality sets it). Never raise a level yourself; a needed raise goes under `Open questions`. The level matters only for motion beyond built-in.
- Step 1, Resolved stack: when it does not state `motion:`, check `package.json` for a motion library only when a screen has an element whose motion goes beyond its component's built-in motion; name it in that element's `Motion:` line, and never write it into the brief.
