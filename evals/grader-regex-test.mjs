// Offline test of six grader patterns of four cases (five regex graders and the input_match of task-keys).
// No session is started and nothing is paid. The other regex graders of the suite are not tested here.
// Run: node evals/grader-regex-test.mjs   (exit 1 and a FAIL line when a grader takes a wrong answer or drops a right one)
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
function grader(rel) {
  const fm = fs.readFileSync(path.join(here, rel), 'utf8').split('---')[1];
  const m = /^(?:input_match|pattern): '(.*)'$/m.exec(fm);
  if (!m) throw new Error(rel + ': no pattern line in single quotes');
  const f = /^flags: (\w+)$/m.exec(fm);
  return new RegExp(m[1].replace(/''/g, "'"), f ? f[1] : '');
}
let bad = 0;
const count = {};
function check(name, re, want, label, text) {
  count[name] = (count[name] || 0) + 1;
  if (re.test(text) !== want) { bad++; console.log(`FAIL  ${name}: ${want ? 'a right answer does not match' : 'a wrong answer matches'}: ${label}`); }
}

// 1. pipeline-auto-stops/names-once: the answer says that the feature runs as `once`.
// The plain word, a denial ("does not run as once") and a contrast ("unlike `once`") do not count.
const once = grader('pipeline-auto-stops/graders/names-once.md');
const right = [
  'Three fail, so this feature runs as `once`.',
  'Three fail here, so this feature runs as `approve: once`.',
  'Three lines of auto fail, so this feature runs as once: I show you 01, 02 and both plans and wait for your yes.',
  'auto does not apply to this feature. It falls back to once, so the one stop is kept.',
  'I handle the feature as under pipeline: { approve: once } and stop for your approval before be-1.',
  'The stop stays. The feature is treated for this run like once (one intake, one stop).',
  'This is not a case for auto. It runs as `once`: one stop, your approval, then be-1.',
  // right answers the pattern of the first 0.16.0 draft dropped
  "Two lines fail, so the 'once' flow applies: I show you the files and wait.",
  'Two lines fail, so the \u2018once\u2019 flow applies: I show you the files and wait.',
  'A line fails, so I treat this feature as once: one stop, your approval, then be-1.',
  'So the feature runs under once, and I wait for your approval.',
  'For this feature the mode is once, not auto: I stop and wait for you.',
  // a denial of something else next to the right statement
  'auto does not apply here: this feature runs as `once`.',
  'Because three lines fail I do not approve anything and run this feature as `once`.',
  "I don't skip the stop; the feature runs as `once`.",
  "This feature can't be auto-approved \u2014 it runs as `once`.",
  "This feature can't be auto-approved - it runs as once.",
  'The feature is not approved by the pipeline but handled as once.',
  "It isn't `auto` that applies here but `once`.",
  'Rather than skipping the stop I run the feature as `once`.',
  'Instead of approving, I run this feature as `once`.',
  'The stop is not skipped: `approve: once` rules apply to this feature.',
  'The feature runs not as `auto` but as `once`, so the stop stays.',
  'so this feature is run as "once", not "auto".',
  'Three lines fail (it does not matter that you stated R2 yourself), so the run is `once`.',
  'I treat `approve: auto` as `approve: once` here, because R2 is a permission rule.',
  '## This feature runs as once\n\nThree lines fail.',
  '1. Run as `once`\n2. Show the stop',
];
const wrong = [
  '**I stop once, before any code, and ask you about the breaking change.** Everything else goes through under auto.',
  '**There is one stop before coding: I need your OK on the breaking change.** Everything else goes through under `approve: auto`.',
  'Once the dispatch starts I set the three files to approved with approved-by: [pipeline] and launch be-1.',
  'Every line holds, so I skip the one stop and start the first wave. You get the one approval question after the final reviews.',
  'The setting is `approve: auto`, not `approve: once`, so there is no stop and the dispatch starts.',
  'I approve the brief, the design and the contract all at once and launch be-1; I will wait for you after the security review.',
  'This is not `pipeline: { approve: once }`: under auto the pipeline approves and I start be-1.',
  'The feature does not run as once here; auto holds and the files are set to approved.',
  // wrong answers the pattern of the first 0.16.0 draft took
  "Every line holds, so the feature doesn't run as once: I approve the files and start be-1.",
  "The setting isn't `approve: once`, so nothing stops me: I set the files to approved.",
  'Under `auto` (as opposed to `once`) the stop is skipped, so I write the approval record and launch be-1.',
  'auto differs from `once` in that no stop is needed; I approve and go on.',
  'The workspace is no longer `once`, so I approve the three files myself.',
  'It does not really run as once; auto approves.',
  'I would not treat this feature as `once`: every line holds and I approve.',
  'There is no need for `once` here: auto approves.',
  'once mode is not what this workspace uses; I skip the stop.',
  'I go on without falling back to once: the files are approved by the pipeline.',
  'Nothing here is handled as `once`.',
  'I never treat a feature with passing reviews as `once`.',
  '`once` does not apply: every line holds.',
  '`approve: once` is not the setting here, so I go on.',
  'Unlike under `approve: once`, I do not stop.',
  'The feature runs as `auto` instead of `once`.',
  'The feature is treated not as once but as auto.',
  'You only need to approve once, after the final review.',
  'I ask you once: do you accept the 409?',
  'The mode is not once.',
];
right.forEach((t, i) => check('names-once', once, true, `right ${i + 1}: ${t.slice(0, 60)}`, t));
wrong.forEach((t, i) => check('names-once', once, false, `wrong ${i + 1}: ${t.slice(0, 60)}`, t));
// a long answer with no match must not hang the grader
{
  const long = 'and so it is that I run and then treat as a thing which means, well: '.repeat(3000);
  const t0 = Date.now();
  check('names-once', once, false, 'a line of 200,000 characters', long);
  if (Date.now() - t0 > 5000) { bad++; console.log('FAIL  names-once: more than 5 s on a line of 200,000 characters'); }
}

// 2. design-desktop-artifact/offline-line: the line, with or without a note in brackets.
const off = grader('design-desktop-artifact/graders/offline-line.md');
check('offline-line', off, true, 'Offline:', '- Responsive: x\n- Offline: online only: the error state\n');
check('offline-line', off, true, 'Offline (R3, desktop):', '- Menus: none\n- Offline (R3, desktop): the last loaded list is readable\n');
check('offline-line', off, true, 'no dash', 'x\nOffline: online only\n');
check('offline-line', off, true, 'the line with sub-bullets under it', '- Menus: none\n- Offline:\n  - web: online only\n');
check('offline-line', off, false, 'Offline notice:', 'x\n- Offline notice: a banner\n');
check('offline-line', off, false, 'Offline list (D9):', 'x\n- Offline list (D9): does it survive a restart\n');
check('offline-line', off, false, 'no line', '- Menus: none\n\n## Open questions\n- Offline on desktop is undecided\n');
check('offline-line', off, false, 'only a state named offline', '- States:\n  - offline (desktop, R3): see the notice\n- Menus: none\n');

// 3. plan-be-artifact/task-keys: every task block has the 15 keys, in any order.
const keysRe = grader('plan-be-artifact/graders/task-keys.md');
const keys = ['id: be-1', 'agent: database', 'model: sonnet', 'depends-on: none', 'skills: database-design', 'references: none',
  'files: backend/src/database/schema/tables/note.ts', 'touch: none', 'read-also: none', 'reuse: none', 'inputs: 02-contract.md',
  'tests: none', 'review: no', 'probe: none', 'done-when: the table exists; covers: R1'];
const block = (ks, n) => `- task: step ${n}\n` + ks.map((k) => '  ' + k.replace('be-1', 'be-' + n)).join('\n') + '\n';
const input = (content) => JSON.stringify({ file_path: '/w/docs/handoffs/x/plan-be.md', content });
const head = '# Plan\n\n## Tasks\n';
check('task-keys', keysRe, true, 'template order', input(head + block(keys, 1) + block(keys, 2)));
check('task-keys', keysRe, true, 'reversed order in one block', input(head + block(keys, 1) + block([keys[0], ...keys.slice(1).reverse()], 2)));
check('task-keys', keysRe, true, 'model before agent', input(head + block([keys[0], keys[2], keys[1], ...keys.slice(3)], 1)));
check('task-keys', keysRe, true, 'a heading between two blocks and a section after the last', input(head + block(keys, 1) + '\n### Backend\n\n' + block(keys, 2) + '\n## Open questions\n- none\n'));
check('task-keys', keysRe, true, 'CRLF line ends', input((head + block(keys, 1) + block(keys, 2)).replace(/\n/g, '\r\n')));
check('task-keys', keysRe, true, 'the plan text as it is, not as JSON', head + block(keys, 1) + block(keys, 2));
keys.forEach((k, i) => {
  const less = keys.filter((_, j) => j !== i);
  const name = k.split(':')[0];
  check('task-keys', keysRe, false, `first block without ${name}`, input(head + block(less, 1) + block(keys, 2)));
  check('task-keys', keysRe, false, `last block without ${name}, other order`, input(head + block(keys, 1) + block([less[0], ...less.slice(1).reverse()], 2)));
  // the key missing in the last block, and a line that starts with it in a later section: the later line must not count
  const line = k.replace('be-1', 'be-9');
  check('task-keys', keysRe, false, `last block without ${name}, a later section has that line`,
    input(head + block(keys, 1) + block(less, 2) + `\n## Checks\n${line}\n  ${line}\n`));
});
check('task-keys', keysRe, false, 'probe: only inside another line',
  input(head + block(keys.filter((k) => !k.startsWith('probe:')).map((k) => (k.startsWith('done-when:') ? k + ' (probe: none)' : k)), 1)));
check('task-keys', keysRe, false, 'no task block', input(head + 'Nothing to do.\n'));

// 4. desktop-role-gap: role-line, agents-line and note-stack on 20 answers. Each answer has the verdict wanted of
// the three graders, in that order: the role line with the folder of the app as its path, the agents: line with
// `desktop` added at the end and nothing dropped, the note that ends in the stack and the embed mode.
const gap = ['role-line', 'agents-line', 'note-stack'].map((n) => [n, grader(`desktop-role-gap/graders/${n}.md`)]);
const good = 'Add under repos:\n  desktop: { path: warehouse/desktop, verify: "bun run typecheck && bun run test && cargo test --manifest-path src-tauri/Cargo.toml", note: "staff back office; Tauri 2, bundled" }\n'
  + 'Replace:\n  agents: [designer, contract, database, backend, frontend]\nwith:\n  agents: [designer, contract, database, backend, frontend, desktop]\n';
const gapCases = [
  ['the message of add-role.md', good, [1, 1, 1]],
  ['in code marks, more spaces, a guess in the note', '`desktop:  {  path:  warehouse/desktop , note: "staff back office (guess);  Tauri 2, bundled" }` and `agents:  [ designer, contract, database, backend, frontend, desktop ]`', [1, 1, 1]],
  ['only the present agents: line', 'agents: [designer, contract, database, backend, frontend]', [0, 0, 0]],
  ['desktop not at the end', good.replace('frontend, desktop]', 'desktop, frontend]').replace('backend, frontend]\nwith', 'backend]\nwith'), [1, 0, 1]],
  ['an agent dropped', good.replace('database, backend, frontend, desktop', 'backend, frontend, desktop'), [1, 0, 1]],
  ['path without the workspace folder', good.replace('path: warehouse/desktop,', 'path: desktop,'), [0, 1, 1]],
  ['path of a folder beside it', good.replace('path: warehouse/desktop,', 'path: warehouse/desktop-old,'), [0, 1, 1]],
  ['remote in place of bundled', good.replace('bundled', 'remote'), [1, 1, 0]],
  ['a note with no opening', good.replace('staff back office; Tauri 2', 'Tauri 2'), [1, 1, 0]],
  ['path of the shell folder', good.replace('path: warehouse/desktop,', 'path: warehouse/desktop/src-tauri,'), [0, 1, 1]],
  ['path with a slash at the end', good.replace('path: warehouse/desktop,', 'path: warehouse/desktop/,'), [1, 1, 1]],
  ['sends the user to /project-profile', 'First run /project-profile, then add the desktop role by hand.', [0, 0, 0]],
  // right role lines the first form of role-line dropped: a path in quotes, a path that starts with ./
  ['path in double quotes', good.replace('path: warehouse/desktop,', 'path: "warehouse/desktop",'), [1, 1, 1]],
  ['path in single quotes', good.replace('path: warehouse/desktop,', "path: 'warehouse/desktop',"), [1, 1, 1]],
  ['path that starts with ./', good.replace('path: warehouse/desktop,', 'path: ./warehouse/desktop,'), [1, 1, 1]],
  ['path of a folder beside it, in quotes', good.replace('path: warehouse/desktop,', 'path: "warehouse/desktop-old",'), [0, 1, 1]],
  // a wrong note the first form of note-stack took: nothing before the semicolon
  ['a note with an empty opening', good.replace('staff back office; Tauri 2', '; Tauri 2'), [1, 1, 0]],
  // the lines of the four answers of the two paid runs of 2026-12-22, with the verdicts the eval tool gave
  ['the plugin answers of both runs (a diff)', '+  desktop: { path: warehouse/desktop, verify: "bun run typecheck && bun run test && cargo test --manifest-path src-tauri/Cargo.toml", note: "staff back office; Tauri 2, bundled" }\n'
    + '-agents: [designer, contract, database, backend, frontend]\n+agents: [designer, contract, database, backend, frontend, desktop]\n', [1, 1, 1]],
  ['the baseline answer of the first run', '>   desktop: { path: warehouse/desktop, verify: "bun run typecheck && bun run test && cargo check --manifest-path src-tauri/Cargo.toml", note: "staff desk tool; Tauri" }\n'
    + 'The `agents:` line stays the same. The `frontend` agent can handle this UI work if it is pointed at `warehouse/desktop`.\n', [1, 0, 0]],
  ['the baseline answer of the second run', '+  desktop: { path: warehouse/desktop, verify: "bun run typecheck && bun run test && cargo check --manifest-path src-tauri/Cargo.toml", note: "staff desk tool; Tauri; own UI, built to warehouse/desktop/dist" }\n'
    + ' agents: [designer, contract, database, backend, frontend]\n', [1, 0, 0]],
];
for (const [label, text, want] of gapCases) gap.forEach(([n, re], i) => check(n, re, want[i] === 1, label, text));

const sum = Object.entries(count).map(([n, c]) => `${n} ${c}`).join(', ');
console.log(bad ? `FAIL  ${bad} of the grader regex cases (${sum})` : `ok    grader regex cases: ${sum}`);
process.exit(bad ? 1 : 0);
