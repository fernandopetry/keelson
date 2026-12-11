# ⚓ Keelson

**Spec-driven development for Claude Code — one portable, verifiable quality standard, applied across languages through automated gates and per-language profiles.**

> A *keelson* is the beam that reinforces a ship's keel from the inside — the structure
> that keeps everything aligned and on course. That's the job of this plugin: keep a
> team's work aligned to one quality bar, no matter the language or the project.

---

## Why

Most quality standards live as tribal knowledge or as a wiki page nobody reads. Keelson
turns *your* standard into something an AI agent applies on every change — and that a
human can verify — while staying **portable across projects and languages**.

It separates two things that usually get tangled:

- **The engine** (generic): a spec-driven workflow (`specify → plan → tasks →
  implement`), quality gates, validators, and a language-agnostic **Quality Charter**.
- **The adapter** (per-project): a small `keelson.config.json` — where your code lives,
  which commands test/lint it, which language profile applies, which gates are on.

Same engine everywhere; only the ~15-line adapter changes.

## Core ideas

| Piece | What it is |
|-------|------------|
| **Quality Charter** | Ten language-agnostic articles that define "good". Each carries a *falsifiable rule* — how you prove it was met. Proof is external (a test), never a self-checklist. |
| **Profile Outline** | The mandatory table of contents every language profile fills in — so a Node profile covers the same ground as the PHP one (parity). |
| **Language profiles** | The Charter *instantiated* for a language/version (`backend/php.md`, `frontend/*`). Ships with PHP — the 8.5 exemplar plus a curated legacy ladder (5.6 · 7.0 · 7.4 · 8.0); other stacks are **generated on install** from your standard, then reviewed by you. |
| **The ficha** (`keelson.config.json`) | The per-project adapter: paths, quality commands, active profile, gates. |
| **Gates** | The definition of done: tests, lint, scope, security, verified behavior — calibrated to *complexity × risk*, not fixed. |
| **The artifact graph** | Every relation the SDD artifacts declare — dependencies, coverage, waves — is extracted and checked *mechanically* (`scripts/graph.sh`): validators cite computed facts instead of re-deriving structure, and the state of a slug renders as a Mermaid diagram on demand. |

## Install

```
/plugin marketplace add fernandopetry/keelson
/plugin install keelson@keelson
```

To update to the latest version (refreshing the marketplace alone does **not**
update installed plugins):

```
/plugin marketplace update keelson
/plugin update keelson
```

## Quick start

In your project, run the interactive setup:

```
/keelson:init
```

It **detects what it can** (language, version, test/lint commands, whether there's a
frontend) and **only asks what it can't infer**. When your stack has no bundled profile,
it offers to **generate one from the Charter** at the same quality bar as the PHP
example — which you then review. It writes `keelson.config.json`, a managed block
into your `AGENTS.md` (the file every agent tool reads — Claude Code, Codex, Cursor,
Amp), and makes sure your `CLAUDE.md` imports it with a single `@AGENTS.md` line —
Claude Code skips `AGENTS.md` whenever a `CLAUDE.md` exists without that import.
A project that still carries the block in `CLAUDE.md` is migrated on the next init.

Then work the cycle:

```
/keelson:specify   # capture the spec
/keelson:plan      # design the change
/keelson:tasks     # break into tasks
/keelson:implement # build, gated
```

or `/keelson:auto` for the autonomous end-to-end cycle.

## Commands

**The cycle** — each step gated by its validator:

| Command | What it does |
|---------|--------------|
| `/keelson:specify` | Capture a functional SPEC (EARS requirements, Given-When-Then ACs), tech-agnostic |
| `/keelson:plan` | Turn an approved SPEC into a technical PLAN (components, DEC decisions with alternatives — inherited choices as sourced one-liners) |
| `/keelson:tasks` | Break a PLAN into atomic TASKs ordered in waves, closure fields prepared |
| `/keelson:implement` | Execute the PLAN wave by wave via subagents (developer → code-reviewer + dedicated gates) |

**Orchestration** — how you enter the cycle:

| Command | What it does |
|---------|--------------|
| `/keelson:auto` | The default: full cycle end-to-end — critical questions once at kickoff, then no per-step approval |
| `/keelson:guided` † | Opt-in paused cycle — checkpoints at SPEC and PLAN for your OK |
| `/keelson:brief` † | Forge a product document into a lapidated BRIEF before the cycle — inventory mirrored on the SPEC sections, code anchoring, one-question-at-a-time interview, formal pendings to product; reentrant by state on disk |
| `/keelson:refine` † | Polish a raw idea into a refined prompt before it becomes a demand |
| `/keelson:triage` | Triage a new demand — routes to SPEC, PLAN, TASK, standalone brief or direct action; `--from=<KEY>` pulls an existing tracker card as the input (classifies, doesn't execute) |
| `/keelson:estimate` | Size a demand before the cycle — predicted waves/tasks and a time range per phase (interview, artifacts, implementation, gates) via the estimator agent, calibrated by the project's estimated-vs-actual history; refuses to guess ("not estimable" with the named gaps) and never decides routing |
| `/keelson:specify-epic` | Decompose an epic-sized request into prioritized independent demands via the PM agent — you confirm the split and the branch strategy (default: one epic branch, synced with main at every slice boundary), the living queue tracks per-slice state, each demand then runs its own cycle |
| `/keelson:continue` † | Resume a slug from wherever it stopped — derives the state from committed artifacts (epic queue, TASK closures, brief statuses), shows "you are here" and proposes the single next step with a default; after a weekend nobody needs to remember anything |
| `/keelson:auto-epic` † | Chain the remaining slices of an epic without you in between — one fresh `claude -p` session per slice (clean context, own session id), launched as a process detached from your terminal; the living queue in the epic BRIEF decides the next slice and the stop (a slice that does not advance the queue ends the relay with its reason on record); it is also the epic's resume door — a slice left partial by a crash, a pause or a `stop` is resumed by the next child session, a slice stopped *waiting for you* is never resumed blind; infrastructure failures retry the same slice; `status`, a live `watch` feed for a terminal (tool calls, Tech Lead text, wave, heartbeat, stall warning) and graceful `stop` (`--now` to interrupt) subcommands, `--notify` for system notifications at every milestone; merge, PR and deploy stay human |
| `/keelson:pause` † | Pause the running cycle at a safe point — waits for the in-flight closure, requires a clean tree, writes a `pausa` mark into the brief's Cronologia, commits and pushes the branch, then closes the run; `/keelson:continue` writes the matching `retomada` mark with the measured stopped time (floor from the last commit when nobody marked the pause), on any machine — the report's `Duração` line gains a `pausas` tail |

**Support:**

| Command | What it does |
|---------|--------------|
| `/keelson:init` | Interactive setup — detects the stack, writes the ficha, the managed block in `AGENTS.md` and the `@AGENTS.md` import in `CLAUDE.md` (migrating a block still living in `CLAUDE.md`), checks the security tooling (`gitleaks`, the ecosystem's CVE auditor) and offers to install what is missing — recommended, never required; `init jira` scopes the run to the Jira integration (enable it late, re-measure a changed board) |
| `/keelson:integrate` | Validate the DoD, run the full suite, open the PR (merge and deploy stay human) |
| `/keelson:merge` † | Merge one or more branches into the current working branch, one at a time — one merge commit per branch; a clean branch (no conflict, no semantic-reconciliation finding, green suite) commits directly with no agent dispatched, otherwise the developer resolves only the triggered files and the code-reviewer audits only that resolution's diff (push, remote merge, PR and deploy stay human) |
| `/keelson:deploy` † | Build the `/keelson:merge` queue from the board's deploy column — the status comes from the project map's `Fila de merge` line (`--status` overrides), issues flagged as impeded (their own flag or one inherited from the flagged parent epic) are left out and listed, each key is matched to its branch by the ficha's `git.branchNaming` pattern (exact `<KEY>` for externally named branches), and the queue runs through the merge contract into the current branch (`--into` overrides); it only decides which branches enter — the Jira connector is mandatory here, the read is JQL-only (never creates or transitions a card), and push, PR and the actual deploy stay human |
| `/keelson:jira-sync` | Reconcile a slug — or a single SPEC subtree — with Jira via the Atlassian MCP connector; `--phase start-dev\|finish-dev` walks the tree across the board — idempotent, best-effort (optional) |
| `/keelson:jira-preview` † | Jira rehearsal — shows, per scenario (SPEC with several features, single-feature SPEC with or without an Epic, standalone brief, epic), which cards would be born, under which parent, and what each cycle milestone and `--phase` verb would do to them under the current ficha and map; lists what is configured and what is missing, each line marked `medido` / `mapa` / `só a prova viva fecha`. Read-only by default; `--live` creates a tagged test tree in the project and walks the milestones for real, after your OK (never deletes) |
| `/keelson:review` † | Review an arbitrary diff (working tree, last commit, N commits, range, branch) against the keelson doctrine via independent reviewers; on your OK, dispatches the fix to the developer agent and re-reviews — for code that arrived without an SDD artifact |
| `/keelson:audit` † | On-demand dependency audit against known vulnerabilities (CVE/NVD); `full` adds hygiene (outdated, abandoned, licenses) |
| `/keelson:status` | Executive summary of a slug's current state — what's done, in flight, planned |
| `/keelson:migrate-legacy` | Migrate a legacy slug (docs without `INDEX.md`) to the SDD layout |
| `/keelson:rebuild-index` | Rebuild a slug's `INDEX.md` from scratch out of its artifacts |
| `/keelson:repair` † | Repair the form of off-contract SDD artifacts (unreadable ID lists, off-vocabulary Status) across the project or in one slug — dry run first, applies on your OK, stops at the diff |
| `/keelson:lessons-audit` | Audit the project lessons archive — migrate the legacy single file to one file per lesson, measure provenance via git, flag expired, obsolete or mechanically absorbed lessons; judgment cuts apply only with your OK |
| `/keelson:conventions` † | House-conventions interview — measures in the code where each act lives (screen, component, endpoint, service, data, job, test, config), shows the "if I had to build X, I'd do it like this" preview with anchors, asks only what the code leaves open, and writes `guidelines/project/conventions.md` for the developer, gate 6 and the TASK forge to read; `--refresh` re-measures what aged |
| `/keelson:warroom` † | Open (`on <motivo>`) or close a warroom window — changes ship with no blocking gate and every commit becomes an open line in `{docsRoot}/DEBT.md`, written by a Stop hook from `git log` so nobody has to remember; gate 8 survives on sensitive surfaces; `close` runs the gates over the accumulated diff and settles each line as resolved or leaves it as the Director's debt (push, PR, merge and deploy stay human) |
| `/keelson:verify-handoff` † | Close a pending screen-verification `HANDOFF` — consolidates the branch, exercises each item in the real environment; no merge (points to `/keelson:integrate`) |
| `/keelson:postmortem` † | End-of-session postmortem — re-reads the whole session's interactions (corrections, retries, failed gates), separates defects from new scope, traces each gap to the mechanism that let it through, and produces the copy-paste maintainer message (with literal diffs via the agile-coach) that evolves the plugin |
| `/keelson:mutation-setup` † | Guided setup of the mutation gate — detects the stack from the ficha, installs the canonical tool with confirmation, generates its config, proves the pipeline with a sample run and writes `quality.mutation` (diff-scoped, no threshold at first) |
| `/keelson:e2e-setup` † | Guided setup of the E2E suite (Playwright) — installs with confirmation, generates the config and a smoke spec from the ficha (auth skeleton per realm, no committed secrets), proves the pipeline with `--list` and writes `quality.e2e` |
| `/keelson:update` † | Update the installed plugin to the latest marketplace version via the Claude Code CLI (marketplace refresh + plugin update, in that order), then say whether `/keelson:init` must be re-run — from the jump's CHANGELOG markers and from measuring the project against the new version (`AGENTS.md` block, `CLAUDE.md` import, ficha blocks), which catches a re-init forgotten on an earlier jump; the running session keeps the old version until restarted |
| `/keelson:version` | Show the keelson version this session actually loaded and where the tree came from (CLI cache, development checkout, Claude Desktop's own store), compare it with the CLI's install record per scope and with the marketplace's local cache, and name the action — restart, `/keelson:update`, or update through the app; read-only, no network |
| `/keelson:report` † | Rebuild the closing report from the session ledger — safety net for a resumed session or a report lost in the scroll; every change already closes with one automatically |

† Human-only (`disable-model-invocation`): never triggered by the model — you invoke
it by typing the slash command.

## How customization works

You never edit the engine. You edit the **ficha**:

```jsonc
{
  "profile": { "backend": { "lang": "php", "version": "8.5" },
               "frontend": { "lang": "none", "version": null } },
  "codePaths": { "backend": ["src"], "frontend": [] },
  "quality":   { "test": "composer test", "lint": "...", "boot": "docker compose up -d" },
  "gates":     { "security": true, "screenVerify": false }
}
```

New language or version? `/keelson:init` generates a candidate profile from your
standard and marks it `reviewed: false` until you sign off. When the language ships
embedded profiles (PHP), the generator starts from the **nearest embedded version
below** the project's and writes only the delta — never from a higher version, whose
recommendations wouldn't exist in your runtime. Profiles you refine can be
contributed back to the plugin — that's how it grows, by curation, not by empty stubs.

## Comments in generated code

keelson's default is **no comments**. Every comment the agents write must pass a single
falsifiable test (Quality Charter, Art. 7): *would deleting it lose information the code
can't give back?*

- **Lost → must exist.** The *why* of a decision — one line, anchored to the artifact
  that holds the reasoning (`// DEC-03: …`, `// FR-07: …`) — a trap or workaround (with
  its removal condition), an invariant that types and names can't express, a path
  already tried that failed.
- **Not lost → must not exist.** Paraphrase, restated signatures, ritual file/class
  headers, docblocks that repeat what native types already say.

The one-line anchors are deliberate: they are the **navigation graph** a future agent
(or human) follows from the code to the decision that shaped it — maximum context per
line, no prose. Comment density is never inherited from verbose legacy neighbors, and
the review gate **blocks** excess instead of excusing it. The only exceptions are
idiomatic and live in the language profile — e.g. a PHP docblock that is the only place
an array shape or a generic can be declared.

## Screen verification (Playwright MCP)

When `gates.screenVerify` is on, the behavior gate isn't satisfied by tests alone: the
`screen-verify` skill logs into your **local** app and exercises the screen for real. It
drives the browser through the **Playwright MCP** server — one engine, one place to
maintain (decision 4.49). It runs **headless by default**: no window steals your focus, and
the same gate works in a worktree or on a machine with no display.

### What it needs

| Requirement | Notes |
|---|---|
| **Node.js ≥ 18** | Required by `@playwright/mcp`. keelson never installs Node for you — a missing runtime is reported as a pending item, not worked around. |
| **The MCP server** | `@playwright/mcp`, configured either in the project's `.mcp.json` or in your personal scope. |
| **A browser binary** | Downloaded into a **per-user cache** (`~/Library/Caches/ms-playwright` on macOS, `~/.cache/ms-playwright` on Linux) — outside the repository, disposable. |

macOS and Linux both work. On Linux the browsers need system libraries, so install with
`--with-deps` (it uses `apt`, so Ubuntu/Debian are the supported path; other distros need
the libraries installed by hand, or the official Playwright Docker image). Headless needs
no Xvfb.

### Setup

`/keelson:init` does this for you and **tells you what it did** — but never in silence.
It asks before writing to a versioned file, and offers two scopes:

**Project scope** (default) — a `mcpServers.playwright` block merged into `.mcp.json`,
versioned, so the whole team inherits the same configuration:

```jsonc
{ "mcpServers": { "playwright": { "command": "npx", "args": [
    "@playwright/mcp@latest", "--headless",
    "--output-dir", "thoughts/screen-verify",   // = gates.screenVerify.artifactsDir
    "--isolated"                                 // required: in-memory profile — without it the first session locks the profile ("Browser is already in use")
] } } }
```

**Personal scope** — nothing touches the repository. The `--` separates the `npx` arguments
from the server's own flags:

```bash
claude mcp add playwright -s user npx -- @playwright/mcp@latest --headless --output-dir thoughts/screen-verify --isolated
```

Replacing an existing personal entry means removing it first — `add` won't overwrite it:

```bash
claude mcp remove playwright -s user
```

Then the browser binary, in either case:

```bash
npx playwright install chromium
```

Restart the session after configuring the server, so the new one is picked up.

Drop `--headless` from the args when you want to watch the run in a real window. The mode
lives **only** in the server config — deliberately *not* mirrored into the ficha, because a
second copy of a setting the server actually owns is a field that lies (the lesson of
decision 4.43). Re-run `/keelson:init` to change it.

### Artifacts

Screenshots and console/network dumps are written under
`gates.screenVerify.artifactsDir` (default `thoughts/screen-verify/<slug>/<session-key>/`),
which is the server's `--output-dir`. The per-session subfolder mirrors the session home
(decision 4.330): the session `gc` lists and removes it together with the session's own
folder, unless a still-pending verification HANDOFF cites it. `thoughts/` is gitignored —
these files are for the developer looking at the problem now, and **never the proof**: the
durable evidence stays textual, in the HANDOFF and the slug INDEX, so a fresh clone doesn't
lose the gate.

Tracing and video are available behind `--caps devtools`, and origin allowlisting behind
`--allowed-origins`. Both are opt-in: extra capabilities add tools to every session's
context, and blocking external origins makes fonts and CDN assets vanish in a way that
reads exactly like a CSS bug.

### When it can't run

The gate never pretends. Unavailability is **proven, then named** — `runtime de browser
ausente`, `credencial ausente` or `app fora do ar` — and the reason travels into the
verification HANDOFF along with the exact command that fixes it. A missing browser runtime
is never silently swapped for another engine: evidence nobody can reproduce is worse than
an honest pending item.

## Jira integration (optional)

If your team runs work on Jira, keelson can mirror the SDD cycle onto it — a SPEC becomes
an issue (or Epic), each **feature** (a QA-testable flow declared in the SPEC, `FEAT-*`)
becomes a Story, its TASKs become sub-tasks, and progress flows back as comments (or
transitions). It's **off by default** and **best-effort**: it never blocks the cycle. The one
declared exception is `/keelson:deploy`, whose input *is* the board: there the connector is
mandatory and an unavailable one stops with a clear error.

- **Connector, not tokens.** It works through the **Atlassian MCP connector** — no API token,
  no SDK, nothing in `keelson.local.json`.
- **Skips are proven and recorded.** "The connector is unavailable" has to be *proven* — the
  tools get loaded (MCP tools arrive deferred; not seeing them is not evidence) and a cheap
  probe call runs first. Whatever the outcome, a skipped sync writes one line into the slug's
  INDEX with the reason and the probe evidence, so "why did Jira never hear about this?" has
  an answer in the repository weeks later, not just in a lost session log.
- **Discovered, never hardcoded.** `/keelson:init` learns your project's issue types, statuses
  and custom fields at runtime (Jira metadata) and stores **IDs** in the ficha's `jira` block.
  No Atlassian site, project key or field ID ever ships in the plugin. Adopted keelson with
  Jira off? `/keelson:init jira` runs just that discovery later — and on a project already
  configured it **re-measures**: types or workflow that changed on the board surface as
  warnings and commented suggestions in the map, never as silent overwrites.
- **Two modes.** `create` (keelson creates the SPEC issue + sub-tasks — ideal for a clean,
  team-managed project) or `link` (it hangs work under an issue you already opened — ideal for
  a governed, company-managed project).
- **Two or three levels.** SPECs with a single deliverable flow stay on the 2-level projection
  (SPEC issue ▸ sub-tasks). SPECs that declare features (`FEAT-*` headings) plus a configured
  `issueType.feature` get the full Epic ▸ Story ▸ Sub-task hierarchy, with a
  "feature ready for QA" milestone per Story. Both opt-ins missing → nothing changes.
- **Epics only where they group something.** With `epicPolicy: "multi-feature"`, a SPEC
  declaring 0–1 features projects **without an Epic**: the single Story is the root, sub-tasks
  under it — no one-child grouping card polluting the roadmap. The signal is the declared
  feature count (a product statement in the SPEC, mechanically countable — never the AI
  guessing "this looks small"). Evaluated once at first creation and recorded by the persisted
  keys; a SPEC that later gains features is never re-parented (the new Story is created as a
  sibling with a link, and the mixed state is reported). Default `"always"` keeps the classic
  one-Epic-per-SPEC behavior.
- **Standalone tasks.** One-off work (a bugfix or chore routed straight to a TASK, or a
  cross-cutting task with no honest primary feature) projects as `issueType.standalone` —
  a level-0 card QA can test on its own, hung under the Epic when the hierarchy allows.
  `/keelson:init` validates that your type mapping actually nests (Jira only links
  strictly adjacent hierarchy levels) and warns with the correct type when a leg doesn't.
- **Feasibility first.** Before creating anything, the sync resolves the projection once
  against the live hierarchy. An epic-level SPEC type over sub-task TASKs with no feature
  layer is structurally impossible in Jira, so it degrades in order: a **Story mirroring the
  SPEC** (a SPEC that declares no features *is* a single feature — QA keeps a flow-level
  card), then standalone cards under the Epic, then a stop with the offending leg named.
  No orphan Epics, no per-issue rejections. `/keelson:jira-sync` reports the projection —
  and any duplicate found by the JQL probe — in its `--dry-run`.
- **Backfill aware.** Reconciling a slug whose work already shipped would otherwise fill the
  board with "to do" cards: the sync says so up front and shows both ways out, without
  touching your transition policy on its own.
- **Required fields checked first.** Before a bulk creation, the sync asks createmeta which
  fields are mandatory for the issue types it is about to use. A missing required field is a
  rejected issue, not a skipped field — you hear about it before the first create, not on the
  fortieth.
- **Custom fields & board columns** live in a per-project map file (`jira.mapFile`, a Markdown
  table) that `init` scaffolds and you fill in — write-enrichment (`fixed`/`from`) and, in
  `link` mode, read-seeding of the SPEC.
- **Status policy.** Default `comment` posts progress without moving the card; moving cards is
  opt-in per project (`transition: auto`), always validated against the live workflow.
- **Phase verbs.** `/keelson:jira-sync <target> --phase start-dev|finish-dev` is your
  imperative act on the board, outside the cycle's automatic milestones: `start-dev` walks
  Epic/Story/sub-tasks into the development columns, `finish-dev` completes the sub-tasks and
  moves the Story to the review column. The verb runs the normal reconciliation first, so
  missing issues are created before anything moves — on a virgin slug, one call creates the
  tree and walks it into development. Targets are declared **per hierarchy level** in the map
  (real boards run different workflows per issue type), and when no direct transition exists
  the sync walks the map's ordered **board rail** status by status — validating every hop live,
  never regressing, stopping-and-commenting on a blocked hop. Because the verb is your explicit
  order, it moves cards even under `transition: comment` (only `off` blocks); the Epic moves
  only via a phase verb *and* a declared `epic` row — automatic hooks still never touch it.
- **The cycle ends reconciled — and the report says so.** `/keelson:auto`'s delivery step runs
  the same idempotent reconciliation as `/keelson:jira-sync` (a cheap no-op when the per-command
  hooks all fired, a repair pass when one didn't), and the delivery report carries a mandatory
  tracker-state line (`Jira: <KEY> (Epic) · Story · sub-tasks K/N · transitions`) measured by
  that pass. Best-effort means it never blocks — it never means it doesn't report. The method
  also pins the end-of-cycle target state: sub-tasks Done, the QA unit (Story) at the
  "ready for QA" status waiting for the human, Epic untouched.

The ficha's `jira` block (all IDs, zero secrets):

```jsonc
"jira": {
  "enabled": false,
  "site": null, "cloudId": null, "projectKey": null,
  "mode": "create",                       // "create" | "link"
  "issueType": { "spec": null, "feature": null, "task": null, "standalone": null },
  "epicPolicy": "always",                 // "always" | "multi-feature" (0–1 FEAT → no Epic)
  "transition": "comment",                // "off" | "comment" | "auto"
  "mapFile": null, "boardId": null
}
```

Re-run `/keelson:jira-sync <slug>` any time to reconcile what a best-effort run skipped —
or point it at a single SPEC (`SPEC-NNN` or its file path) to create/repair just that
subtree (Epic, Stories, sub-tasks).
Governance: decisions 4.22, 4.27, 4.28, 4.53, 4.55, 4.59, 4.60 and 4.61 in `docs/_meta/decisions.md`.

## Commits and release automation

Keelson writes commits in your repository, so it follows **Conventional Commits** unless your
project declares another convention — in which case it follows yours. The type is drawn from a
**closed list** (`feat` `fix` `perf` `refactor` `docs` `test` `build` `ci` `style` `chore`
`revert`), because an invented type is dropped by changelog generators and rejected by message
linters: the commit disappears from the release notes exactly when it matters.

```
feat(portal): PROJ-12 PROJ-34 replace the seven-day window
│    │        └─ tracker keys, when Jira is enabled
│    └─ scope: the area touched
└─ type: drives the version a release tool derives
```

Two rules carry real weight once a project derives releases from its history: `feat` means minor
and `fix` means patch, and a **breaking change is declared, never inferred** — `type(scope)!:` or
a `BREAKING CHANGE:` footer. Omitting the mark publishes a minor where a major was due, and the
damage lands on your consumers.

`/keelson:init` **detects** what your project already uses — `semantic-release`,
`release-please`, `standard-version`, `commitlint`, `git-cliff`, `python-semantic-release` — and
records it in the ficha:

```jsonc
"commit": {
  "convention": "conventional",        // or your project's own, respected as found
  "releaseAutomation": "semantic-release"   // null when none is detected
}
```

It also reports any non-canonical types it finds in your history, mapped to the canonical
equivalent — as information, never as a rewrite.

**Keelson feeds release automation; it does not operate it.** Publishing a release is your act,
in the same class as opening a PR, merging and deploying: it involves credentials, branch
protection and tags that live outside the repository. Setting the tool up is an engineering
decision for your project — the usual routes are `semantic-release` or `release-please` for
Node, `release-please` or `python-semantic-release` for Python, and `release-please` or
`git-cliff` for stacks without a native option (both read the git history rather than a package
manifest). Whichever you pick, the history keelson produces is already consumable by it.

Owner of the rule: `docs/_meta/conventions/commit-convention.md`. Governance: decision 4.80.

## Repository layout

```
keelson/
├── commands/          # /keelson:* slash commands (the cycle)
├── agents/            # subagents (the team): po, pm, developer, code-reviewer, qa, security-engineer, performance-engineer, product-designer… + tools (not roles): code-scout, scribe, tracker-sync, estimator
├── skills/            # spec / plan / task validators + status + screen-verify
├── hooks/             # doc-guard, security-guard, review-guard, stale-background-guard, wave-guard, desc-guard, worktree-guard, agent-guard, jira-guard, noverify-guard, stash-guard, warroom-guard, largada-guard (4.391), compact-anchor, telemetry-export (4.525), contact-marker (4.526), handoff-marker (4.540), window-marker
├── guidelines/
│   ├── _meta/         # QUALITY-CHARTER.md · PROFILE-OUTLINE.md
│   ├── core/          # language-agnostic doctrine (always active)
│   ├── backend/       # php.md (8.5 exemplar) · php-{5.6,7.0,7.4,8.0}.md (legacy ladder) · none.md · _review/ (human-review backlogs)
│   └── frontend/      # none.md (others generated on install)
├── templates/         # keelson.config.example.json · keelson.local.example.json · CLAUDE block
├── scripts/           # update.sh · version.sh · pause.sh (pause/resume marks, 4.382) · publish-wiki.sh · graph.sh (SDD graph facts, 4.82) · state.sh (project state as JSON for external readers, 4.517) · repair-artifacts.sh (repairs the form of off-contract artifacts, 4.530) · ledger.sh (session ledger; `export` writes the telemetry, 4.518) · telemetry-ref.sh (the git ref that carries the telemetry, 4.526) · passagem.sh (work handoffs to each agent, 4.540) · run-feed.sh (timeline of a live run, 4.541) · task-dates.sh (the three dates of a TASK, 4.541) · estimate-facts.sh (estimate and calibration facts, 4.520) · suite-filter-check.sh (suite-filter membership facts, 4.429) · check-release.sh · tests/graph/ (regression suite) · git-hooks/ (main guard + quality guard, 4.83)
├── docs/_meta/        # method guide · conventions/ (runtime contracts: SDD, INDEX, handoff, teams, commits, graph) · decisions · learning log
└── docs/wiki/         # source of the user wiki (generated output: scripts/publish-wiki.sh)
```

The **[wiki](https://github.com/fernandopetry/keelson/wiki)** is user-facing documentation
in Portuguese — install, first steps, concepts, the ficha, troubleshooting, FAQ. It is a
**generated artifact**: its source lives in `docs/wiki/` plus mirrors of the files that
already own their text (method guide, Charter, conventions), and a push to `main`
republishes it. Edit the repository, never the wiki UI (decision 4.81).

## Status

`0.253.0` (Quality Charter `0.6.0`) — early. The engine and the PHP reference profile
are the stable core; the legacy PHP ladder (5.6/7.0/7.4/8.0) ships as reviewed-pending
drafts, and the profile generator and non-PHP profiles are evolving.

New in this release: `/keelson:jira-preview --live` runs `start-dev`, re-runs the last phase verb to prove the no-op, and logs every hop with the transitions Jira offered, so a blocked hop arrives at `/keelson:init jira` with what it needs to fix the board track.

Full history in the [CHANGELOG](CHANGELOG.md); the reasoning behind each change in
`docs/_meta/decisions.md`. Feedback and contributions welcome — see
[CONTRIBUTING.md](CONTRIBUTING.md) for how external PRs are reviewed and absorbed.

## Author & license

Built by [Fernando Petry](https://github.com/fernandopetry). Released under the
[MIT License](LICENSE) — use it, fork it, adapt it to your team.
