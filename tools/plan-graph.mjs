#!/usr/bin/env node
// plan-graph.mjs <handoff folder> [--done ids] [--running ids] [--reviewing ids] [--blocked ids] [--max N] [--worktrees] [--waves]
// --reviewing: written and verify passed, review not back yet. It holds no writer, and dependants may start on it.
//   Since 0.19.0 only for a review of one task that the user asked for: no review follows a task by itself.
// Reads the coding tasks of plan-*.md (agent database, backend, frontend, mobile or desktop; ids be-N, fe-N, mobile-N,
// desktop-N, with a role as be-<role>-N) and says which can start now (default) or the whole schedule (--waves).
// Lines it prints: START, RUNNING, REVIEWING, BLOCKED, HOLD <id> <why>, then a count; with --waves one line per wave.
//   SKIP <title>: unknown agent <name>   a task of an agent this tool does not schedule; designer and contract tasks
//                                        are left out without a line
//   VERIFY-AFTER-GROUP <ids>             the tasks of a `Parallel:` group that start or run together (two or more): run
//                                        verify: once when all of them are done
//   NOTE <file>: ...                     a `Parallel:` line that names no group or an unknown task
// Parallel: the header line of a plan file, as plan-mobile writes it: `none`, or groups of task ids, one group per
// `;`, per `group` word, per bracket pair or per indented line below (`group 1: mobile-2, mobile-3; group 2: mobile-5,
// mobile-6`). Two tasks of one group that share no file run together in one area. A database task, a probe task and a
// task marked (runs alone) stay alone.
// Exit 0; 1 for a plan that cannot be scheduled (unknown id, cycle, duplicate id, no tasks); 2 for bad arguments.
// Runs on node or bun. It changes nothing.
import { existsSync, readdirSync, readFileSync, statSync } from "node:fs";
import { join } from "node:path";

const KEYS = new Set(["id", "agent", "model", "database", "depends-on", "skills", "references", "files", "touch", "read-also", "reuse", "inputs", "tests", "review", "owed", "probe", "done-when", "done-file"]);
const AGENTS = new Set(["database", "backend", "frontend", "mobile", "desktop"]);
// Handoff agents: their tasks are in plan-contract.md and are not scheduled here.
const HANDOFF_AGENTS = new Set(["designer", "contract"]);
// Greedy on the role part, so `fe-web-2-1` (role web-2, task 1) is one id and not `fe-web-2`.
const ID = /\b(?:be|fe|mobile|desktop)(?:-[a-z0-9]+)*-\d+\b/g;

const usage = (msg) => {
  console.error(`${msg}\nusage: plan-graph.mjs <handoff folder> [--done ids] [--running ids] [--reviewing ids] [--blocked ids] [--max N] [--worktrees] [--waves]\n  ids: task ids of the plans, comma-separated (be-1,fe-web-2,mobile-3,desktop-1)`);
  process.exit(2);
};
const fail = (msg) => {
  console.error(`ERROR ${msg}`);
  process.exit(1);
};

const args = process.argv.slice(2);
const opts = { done: [], running: [], reviewing: [], blocked: [], max: 3, worktrees: false, waves: false };
let folder;
for (let i = 0; i < args.length; i++) {
  const a = args[i];
  if (a === "--worktrees") opts.worktrees = true;
  else if (a === "--waves") opts.waves = true;
  else if (a === "--done" || a === "--running" || a === "--reviewing" || a === "--blocked") {
    // An empty list is written as nothing at all (`--done --running be-2`): the next flag is not an id.
    const next = args[i + 1];
    const list = next === undefined || next.startsWith("--") ? "" : args[++i];
    opts[a.slice(2)] = list.split(",").map((s) => s.trim()).filter(Boolean);
  } else if (a === "--max") opts.max = Number(args[++i]);
  else if (!a.startsWith("-") && !folder) folder = a;
  else usage(`unknown argument ${a}`);
}
if (!folder || !existsSync(folder)) usage("no handoff folder");
if (!statSync(folder).isDirectory()) usage(`not a folder: ${folder} (pass the handoff folder, not a plan file)`);
if (!Number.isInteger(opts.max) || opts.max < 1) usage("--max needs a whole number of at least 1");

/** file -> the text of its header line `Parallel:`, one entry per line (the line itself, then the lines indented below it). */
const parallelText = new Map();

function parsePlan(file) {
  const tasks = [];
  let task;
  let key;
  let header = true;
  let parallelIndent = -1;
  // \r?\n: a plan saved with Windows line ends used to give "no coding tasks".
  for (const line of readFileSync(join(folder, file), "utf8").split(/\r?\n/)) {
    const start = line.match(/^\s*- task:\s*(.*)$/);
    if (start) {
      task = { file, title: start[1].trim(), fields: {} };
      tasks.push(task);
      key = undefined;
      header = false;
      continue;
    }
    if (header) {
      // `Parallel: ...`, also as a list item or in bold; only above the first task.
      const par = line.match(/^(\s*)(?:[-*]\s+)?[*_`]*Parallel[*_`]*\s*:[*_`]*\s*(.*)$/);
      const indent = line.match(/^\s*/)[0].length;
      if (par) {
        parallelIndent = par[1].length;
        parallelText.set(file, [...(parallelText.get(file) ?? []), par[2]]);
      } else if (parallelIndent >= 0 && line.trim() && indent > parallelIndent) parallelText.get(file).push(line.trim());
      else parallelIndent = -1;
    }
    if (!task) continue;
    if (/^(#|```)/.test(line)) {
      task = undefined;
      continue;
    }
    const field = line.match(/^\s+([a-z-]+):\s*(.*)$/);
    if (field && KEYS.has(field[1])) {
      key = field[1];
      task.fields[key] = field[2];
    } else if (key && line.trim()) task.fields[key] += ` ${line.trim()}`;
  }
  return tasks;
}

function pathsOf(value) {
  return (value ?? "")
    .split(/[\s,;]+/)
    .map((t) => t.replace(/^[`'"<]+|[`'">.:]+$/g, ""))
    .map((t) => (t.startsWith("(") ? t.slice(1) : t))
    .map((t) => (t.endsWith(")") && !t.includes("(") ? t.slice(0, -1) : t))
    .map((t) => t.replace(/^\.\//, ""))
    .filter((t) => t.includes("/") || /\.(ts|tsx|js|mjs|json|sql|md|rs|go|toml|ya?ml)$/.test(t));
}

const planFiles = readdirSync(folder)
  .filter((f) => /^plan-.*\.md$/.test(f) && f !== "plan-notes.md")
  .sort((a, b) => a.localeCompare(b, "en", { numeric: true }));

const agentOf = (t) => (t.fields.agent ?? "").trim().split(/\s/)[0];
const tasks = planFiles
  .flatMap(parsePlan)
  .filter((t) => {
    const agent = agentOf(t);
    if (AGENTS.has(agent)) return true;
    if (!HANDOFF_AGENTS.has(agent)) console.log(`SKIP ${t.title}: unknown agent ${agent || "(none)"}`);
    return false;
  })
  .map((t, order) => {
    const f = t.fields;
    const id = (f.id ?? "").match(ID)?.[0];
    if (!id) fail(`${t.file}: task "${t.title}" has no id`);
    return {
      id,
      order,
      title: t.title,
      file: t.file,
      agent: agentOf(t),
      model: (f.model ?? "inherit").trim().split(/[\s,(]/)[0],
      area: id.replace(/-\d+$/, ""),
      files: pathsOf(f.files),
      probe: /^\s*yes/i.test(f.probe ?? ""),
      review: /^\s*yes/i.test(f.review ?? ""),
      alone: /\(runs alone\)/i.test(t.title),
      // `02-contract.md (approved)`: the status is kept. Dropped with the other bracketed notes, the gate opened on a draft.
      depends: (f["depends-on"] ?? "").replace(/(\.md)`?\s*\(\s*(approved|done)\s*\)/g, "$1 $2").replace(/\([^)]*\)/g, " ").replace(/`/g, ""),
    };
  });
if (tasks.length === 0) fail(`no coding tasks with an id in ${folder}/plan-*.md`);

const byId = new Map();
for (const t of tasks) {
  if (byId.has(t.id)) fail(`id ${t.id} is used twice`);
  byId.set(t.id, t);
}
for (const id of [...opts.done, ...opts.running, ...opts.reviewing, ...opts.blocked]) if (!byId.has(id)) fail(`unknown id on the command line: ${id}`);

// A desktop shell inside a frontend role's folder shares that role's area (parallel.md §2). The shell folder is what
// stands before `src-tauri/` in the files of a desktop plan; a frontend task that writes under it (under `src/` when
// the paths have no folder in front) puts every task of that desktop plan in the frontend area.
for (const area of new Set(tasks.filter((t) => t.agent === "desktop").map((t) => t.area))) {
  const own = tasks.filter((t) => t.area === area);
  const roots = [...new Set(own.flatMap((t) => t.files).filter((p) => p.includes("src-tauri/")).map((p) => p.slice(0, p.indexOf("src-tauri/"))))];
  const host = tasks.find((t) => t.agent === "frontend" && t.files.some((p) => roots.some((r) => p.startsWith(r || "src/"))));
  if (host) for (const t of own) t.area = host.area;
}

// The `Parallel:` groups of each plan file. A group is the ids of one piece of the line: a bracket pair with two or
// more ids, else what stands between `;`, the word `group` and line ends. `none`, or no line, gives no group.
const groups = [];
for (const [file, lines] of parallelText) {
  // `none`, also with a reason after it that names task ids, is no group.
  if (/^[*_`\s]*none\b/i.test(lines.join(" "))) continue;
  const pieces = [];
  for (const text of lines) {
    const rest = text.replace(/[\[({]([^\])}]*)[\])}]/g, (_, inner) => {
      if ((inner.match(ID) ?? []).length >= 2) pieces.push(inner);
      return " ";
    });
    pieces.push(...rest.split(/;|\bgroups?\b/i));
  }
  let found = 0;
  for (const piece of pieces) {
    const ids = [...new Set(piece.match(ID) ?? [])];
    const known = ids.filter((id) => byId.has(id));
    for (const id of ids) if (!byId.has(id)) console.log(`NOTE ${file}: Parallel names unknown task ${id}`);
    if (known.length >= 2) groups.push(known);
    found += ids.length >= 2 ? 1 : 0;
  }
  if (found === 0) console.log(`NOTE ${file}: Parallel line not read: write groups of two or more task ids, or none`);
}
const sameGroup = (a, b) => groups.some((g) => g.includes(a.id) && g.includes(b.id));

// depends-on -> task ids, handoff files, and text we cannot read (which holds the task rather than guessing)
for (const t of tasks) {
  const needs = new Set();
  const handoffs = [];
  const missingPlans = [];
  let rest = t.depends;
  rest = rest.replace(/\b(0\d-[\w.-]*?\.md)(?:\s+(approved|done))?/g, (_, name, status) => {
    handoffs.push({ name, status });
    return " ";
  });
  rest = rest.replace(/\b(plan-[a-z0-9-]+)\s+done\b/g, (_, plan) => {
    const members = tasks.filter((o) => o.file === `${plan}.md` || o.file.startsWith(`${plan}-`));
    if (members.length === 0) missingPlans.push(plan);
    for (const m of members) if (m.id !== t.id) needs.add(m.id);
    return " ";
  });
  rest = rest.replace(ID, (id) => {
    if (!byId.has(id)) fail(`${t.id} depends on unknown task ${id}`);
    needs.add(id);
    return " ";
  });
  t.needs = [...needs];
  t.handoffs = handoffs;
  t.missingPlans = missingPlans;
  t.unread = rest.replace(/\b(none|and)\b|[,;+.\s]/gi, "");
}

// cycle check, and the length of the longest chain that waits on each task
const users = new Map(tasks.map((t) => [t.id, []]));
for (const t of tasks) for (const n of t.needs) users.get(n).push(t.id);
const depth = new Map();
const visiting = new Set();
function chain(id) {
  if (depth.has(id)) return depth.get(id);
  if (visiting.has(id)) fail(`dependency cycle through ${id}`);
  visiting.add(id);
  const d = 1 + Math.max(0, ...users.get(id).map(chain));
  visiting.delete(id);
  depth.set(id, d);
  return d;
}
tasks.forEach((t) => chain(t.id));
const priority = [...tasks].sort((a, b) => Number(b.agent === "database") - Number(a.agent === "database") || depth.get(b.id) - depth.get(a.id) || a.order - b.order);

const overlap = (a, b) => a.files.some((x) => b.files.some((y) => x === y || (x.endsWith("/") && y.startsWith(x)) || (y.endsWith("/") && x.startsWith(y))));

/** Why `a` cannot run beside `b`, or "" when it can. */
function conflict(a, b) {
  if (a.alone || b.alone) return `${a.alone ? a.id : b.id} runs alone`;
  if (overlap(a, b)) return `shares a file with ${b.id}`;
  if (a.area !== b.area) return "";
  // A Parallel group is the plan's word that these tasks share no file, write a done file each and are verified
  // once after the group. Tables and probes stay alone, and so does a task whose files: cannot be compared.
  const solo = (t) => t.agent === "database" || t.probe || t.files.length === 0;
  if (sameGroup(a, b) && !solo(a) && !solo(b)) return "";
  if (!opts.worktrees) return `one writer per area (${b.id})`;
  if (a.agent === "database" || b.agent === "database") return `a database task runs alone in its area (${b.id})`;
  if (a.probe || b.probe) return `a probe task runs alone in its area (${b.id})`;
  if (a.files.length === 0 || b.files.length === 0) return `files unknown (${b.id})`;
  return "";
}

function statusOf(name) {
  const path = join(folder, name);
  if (!existsSync(path)) return undefined;
  // Only the front matter counts. A `status: approved` line in the body (an example, a field list)
  // used to open the gate of a file whose own front matter had no status.
  const front = readFileSync(path, "utf8").match(/^---\r?\n([\s\S]*?)\r?\n---[ \t]*(?:\r?\n|$)/)?.[1] ?? "";
  return front.match(/^status:[ \t]*(\S+)/m)?.[1] ?? "none";
}

const reviewing = new Set(opts.reviewing);
/** May `t` build on `dep` before its review is back? Not on tables, not on what several tasks share, not on files `t` edits. */
function usableInReview(t, dep) {
  return reviewing.has(dep.id) && dep.agent !== "database" && !dep.alone && users.get(dep.id).length < 2 && !overlap(t, dep);
}

/** What `t` still waits for. In a simulation the done files of later tasks do not exist yet, so they are not asked for. */
function waiting(t, done, simulate) {
  const out = t.needs.filter((n) => !done.has(n) && !usableInReview(t, byId.get(n)));
  // A plan that is not written yet holds the task now, but not the forecast: `plan-be done` may be written
  // before plan-be exists (parallel.md §3), and --waves used to end in "nothing can start" for such a plan.
  if (!simulate) out.push(...t.missingPlans.map((p) => `${p} (not written)`));
  if (t.unread) out.push(`unreadable depends-on text "${t.unread}"`);
  for (const h of t.handoffs) {
    if (simulate) continue;
    const have = statusOf(h.name);
    const ok = have !== undefined && (!h.status || have === h.status || (h.status === "approved" && have === "done"));
    if (!ok) out.push(`${h.name}${h.status ? ` ${h.status}` : ""}`);
  }
  return out;
}

function schedule(done) {
  const waves = [];
  // A task under review is written: the forecast counts it as finished (it used to end in "nothing can start").
  const finished = new Set([...done, ...reviewing]);
  while (finished.size < tasks.length) {
    const { start, hold } = pick(finished, new Set(), new Set(), true);
    if (start.length === 0) fail(`nothing can start: ${hold.map(([t, why]) => `${t.id} ${why}`).join("; ")}`);
    waves.push(start);
    start.forEach((t) => finished.add(t.id));
  }
  return waves;
}

function pick(done, running, blocked, simulate) {
  const start = [];
  const hold = [];
  for (const t of priority) {
    if (done.has(t.id) || running.has(t.id) || blocked.has(t.id) || reviewing.has(t.id)) continue;
    const why = waiting(t, done, simulate);
    if (why.length) {
      hold.push([t, `waits for ${why.join(", ")}`]);
      continue;
    }
    const busy = [...[...running].map((id) => byId.get(id)), ...start];
    const clash = busy.map((o) => conflict(t, o)).find(Boolean);
    if (clash) hold.push([t, clash]);
    else if (busy.length >= opts.max) hold.push([t, `cap of ${opts.max} writers`]);
    else start.push(t);
  }
  return { start, hold };
}

const line = (t) => `${t.id} ${t.agent} model=${t.model} review=${t.review ? "yes" : "no"} "${t.title}"`;

if (opts.waves) {
  const before = [...new Set(tasks.flatMap((t) => t.handoffs.filter((h) => /^0[0-2]-/.test(h.name)).map((h) => `${h.name}${h.status ? ` ${h.status}` : ""}`)))];
  if (before.length) console.log(`Needs before the run: ${before.join(", ")}`);
  const unwritten = [...new Set(tasks.flatMap((t) => t.missingPlans))];
  if (unwritten.length) console.log(`Not written yet: ${unwritten.join(", ")} (its tasks are not in this schedule; run --waves again when it is written)`);
  const waves = schedule(opts.done);
  waves.forEach((w, i) => console.log(`Wave ${i + 1}: ${w.map((t) => `${t.id} (${t.agent}, ${t.model})`).join("  |  ")}`));
  console.log(`${tasks.length} tasks in ${waves.length} waves, ${opts.worktrees ? "with worktrees" : "one writer per area"}, at most ${opts.max} at once`);
  if (!opts.worktrees) {
    opts.worktrees = true;
    const faster = schedule(opts.done).length;
    console.log(faster < waves.length ? `Faster: worktrees give ${faster} waves (needs the user's yes, skill parallel-sessions)` : "Worktrees would not shorten this plan");
  }
} else {
  const done = new Set(opts.done);
  const running = new Set(opts.running);
  const { start, hold } = pick(done, running, new Set(opts.blocked), false);
  for (const t of start) console.log(`START ${line(t)}`);
  const active = new Set([...start.map((t) => t.id), ...running]);
  for (const g of groups) {
    const on = g.filter((id) => active.has(id));
    if (on.length >= 2) console.log(`VERIFY-AFTER-GROUP ${on.join(",")}`);
  }
  for (const id of running) console.log(`RUNNING ${id}`);
  for (const id of reviewing) console.log(`REVIEWING ${id}`);
  for (const id of opts.blocked) console.log(`BLOCKED ${id}`);
  for (const [t, why] of hold) console.log(`HOLD ${t.id} ${why}`);
  console.log(`${done.size}/${tasks.length} done, ${start.length} to start, ${running.size} running`);
}
