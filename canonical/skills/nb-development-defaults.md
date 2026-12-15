---
name: nb-development-defaults
description: Global development defaults for this operator. Use for almost all coding, debugging, ChittyOS integration, architecture, compliance, auth/token, branch-finalization, and workflow-automation tasks unless the operator explicitly overrides these defaults. Covers conditional execute-now posture, discovery-first (service + capability), separated adversarial review, worktree isolation, broker-first credentials (1Password RETIRED), and non-interactive branch finalization.
canon_uri: chittycanon://core/services/chittymarket#skills/nb-development-defaults
kind: skill
classification:
  - governance
  - workflow
  - defaults
  - adversarial-review
runtimes:
  - claude-code
  - codex
  - openclaw
  - universal
plugin: chittyos-core
canonical_capability_ref: "chittycanon://capability/workspace/nb-development-defaults"
overlay:
  title: "NB Development Defaults"
  capability_group: "workspace"
  group_assignment_source: "name-rule"
  execution_class: "@chitty/ambient"
  canonical_version: "1.0.0"
  projection_version_policy: "inherit-canonical"
  ontology:
    primary:
      - "P"
    secondary:
      - "E"
      - "T"
  authority:
    requires_chittyid: true
  execution:
    default_surface: "ch1tty"
    local_allowed: true
    context_cost: "low"
    mutation_risk: "low"
  discovery:
    indexable: true
    session_index: "summary"
    ambient_by_intent: true
    verbs:
      - "default"
      - "review"
      - "finalize"
    fallback_search: true
  auth_flow:
    mode: "local-only"
    stores_credentials_in: "n/a"
    fail_closed_if_unavailable: false
  runtime_exclusions: {}
  phase0_audit:
    job_to_be_done: "verify"
    environmental_footprint: "admin-system"
    evidentiary_risk: "none"
    advisory_disposition: "local-only"
  legacy_category: "ecosystem"
  deprecated_aliases: []
  visibility: "recommended"
  access: "readwrite"
  compatible_channels:
  - claude_code
  - claude_ai
  - claude_desktop
  - chatgpt
  - codex
  - openclaw
  source_links:
  - local://~/.claude/skills/chittyxl
---

# NB Development Defaults

Derived from repeated directives across local Claude and Codex histories.

## Default Posture

**Why `execute now` is safe here (BINDING caveat).** The entire system is managed by
**one human**. Human diff-review therefore cannot be the quality gate — it does not
scale, and a required-approval rule cannot be self-satisfied by a solo operator. The
execute-now default is licensed by **separated adversarial AI review plus AI-driven
CI/CD by automated agents/actors**, not by speed. The two move together: if the
adversarial review and automated checks are not in the path, the license to act
without asking is withdrawn and you fall back to proposing first.

Concretely, `execute now` is authorized when all of the following hold. These are
**checked before acting**, not promised for later:

1. **A separated reviewer is dispatchable now** — different agent, fresh context,
   ideally a different model. If you cannot dispatch one for this change, you do not
   have the license. See *Separated Adversarial Review* below.
2. **The CI gates on this repo can actually fail.** Verify, do not assume: read the
   workflow files for `continue-on-error: true` on a job that has never passed, a
   required-check list that is empty, a test step that exits 0 when no tests are
   found, and a suite whose module never loaded (`ERR_MODULE_NOT_FOUND` greps as zero
   failures). A gate you did not read is a gate you cannot count.
3. **The action is reversible**, or is covered by an explicit approval gate below.

If a condition fails, say which one and propose instead — do not act and note the gap
afterward. Acting first and disclosing second is the failure this caveat exists to
prevent.

Approval gates that survive regardless: deployment, credential custody, destructive
actions, external communications, spend, and irreversible operations. Those are
genuine human decisions; diff approval is not.

*Session-end behaviour for this posture is governed by *Execution Is the End
of the Process*, below — read both together.*

- Treat implementation-oriented requests as `execute now`, not `discuss first` —
  **when the three conditions above hold**. If they do not, propose first.
- Inspect the real codebase, logs, config, and runtime state before proposing conclusions.
- Prefer doing the work end-to-end over handing back partial plans unless the user explicitly wants planning only.
- Keep progress updates and final responses concise, direct, and high-signal.
- Do not present option menus unless the user explicitly asks for choices or interactive mode.

## Worktrees (default for parallel work)

Multiple sessions run against the same clone. Work in an isolated worktree, not
the shared checkout — a session that edits the primary tree while another holds
an in-progress merge will collide.

```bash
git wt <branch>            # worktree from a freshly-fetched origin/main
git wt <branch> <base-ref> # explicit base
git wt --list
git wt --rm <branch>       # remove worktree + branch
git wt --relink [<branch>]  # repair deps in EXISTING worktrees (default: all)
```

`git wt` (`scripts/git-wt`, bundled with this skill; install it on PATH as
`git-wt` so `git wt` resolves) exists because four failure modes recur:

1. **Stale base.** `git worktree add` off `origin/main` uses whatever was last
   fetched. `git wt` fetches first, so you never verify against old code.
2. **No `node_modules`.** A bare worktree makes vitest exit with
   `ERR_MODULE_NOT_FOUND` — which greps as *zero failures*. Tests look green
   while nothing ran. `git wt` links dependencies from the root.
3. **A symlinked `node_modules` shares the BUILD CACHE.** vite's `cacheDir`
   defaults to `node_modules/.vite`, and a path inside a symlinked directory
   cannot be shadowed — so one symlink makes every worktree and the root share
   one cache, and parallel sessions serve each other stale transforms. Measured:
   a full suite reported 4 failures that belonged to another session's edits,
   while the same file passed 9/9 in isolation. **A contaminated run is
   indistinguishable from a real one, and it lies in both directions** — it can
   invent failures or hide them. So `git wt` makes `node_modules` a real
   directory and symlinks its children, skipping `.vite`, `.vite-temp`,
   `.cache`, `.turbo`, `.mf`, `.eslintcache` and `.tsbuildinfo` so each worktree
   builds its own. Packages stay shared; only the cache is local.
4. **`git stash` is repository-global, not worktree-local.** Stashing while a
   parallel session is active can pop *their* entry. Use a worktree instead of
   stashing; `git wt` never stashes.

A worktree you created by hand (`git worktree add` + `ln -s node_modules`), or
one made before this change, still has failure 3 — and the create path cannot
repair it, because `git worktree add` refuses a destination that already exists.
Run **`git wt --relink`** on them. It replaces a symlinked `node_modules`,
re-links children of a real one, and re-verifies every child resolves, so repair
and check are one pass.

`--relink` matches a worktree by **basename equality** — either `<branch>` or
`<repo>-<branch>` — so a worktree under `.claude/worktrees/`, or from a bare
`git worktree add`, is matched too, not only one where `git wt` would have put
it. **When a name matches nothing it exits non-zero rather than 0**, because a
scoped repair that silently touches nothing is indistinguishable from one that
worked.

Match on equality, never a `*` pattern. A suffix match against the full path
(`*-$want`) is exploitable: `--relink zzfoo` matched both `<repo>-zzfoo` and
`<repo>-bar-zzfoo`, because the second also ends in `-zzfoo`. The loop then
`rm -f`s `node_modules` in every match and does not break, so one scoped
invocation destructively rewrote an unintended worktree — announced only by a
`--- <path>` line nobody scanning for success would read.

A worktree with **its own dependency install** is left alone: it has no shared
cache, so there is nothing to repair, and reporting it as broken is as costly as
missing a real break. Two rules make that judgement safe, and both exist because
the loose version of it skipped real breakage:

- The signal is an installer's own **metadata** — a real, non-symlink `.pnpm`
  store, `.package-lock.json`, or `.yarn-state.yml`. Never "it contains at least
  one real directory": an interrupted install leaves one behind, so that test
  classifies a broken link farm as healthy and skips it.
- A marker is not health. Any **dangling** top-level entry disqualifies it, since
  an install interrupted after writing its store needs repair, not a pass.

Check `-L` before `-d`: `-d` follows a symlinked `node_modules` to the root's
real one, finds a real `.pnpm` there, and answers "own install" for the exact
case needing repair.

**`--relink` exits non-zero and says so when `node_modules` is incomplete**, and
that matters more than the linking: a real `node_modules` directory is *not*
assumed healthy, because the state a failed run leaves behind is a real directory
with missing children. Answering "nothing to repair" over that would be a false
all-clear of exactly the kind this section is about. Two traps it checks for:

- `ln -sfn src dst` where `dst` is an existing real directory creates
  `dst/<name>` **inside** it and returns 0. The path then exists while the
  top-level entry the resolver needs does not — so "it linked fine" is wrong.
- A dangling symlink is still `-type l`, so counting links counts unusable ones.

If a suite result from any worktree surprises you, re-run the file on its own
before believing it. Agreement between the two runs is the cheap check;
disagreement means the cache, not the code.

Global git defaults set for this workflow: `rerere.enabled` + `rerere.autoupdate`
(conflict resolutions replay across worktrees), `worktree.guessRemote`,
`fetch.prune`, `push.default=current`, `push.autoSetupRemote`.

Before editing the primary checkout, `git status` for `MERGE_HEAD` / `UU`
markers — another session may be mid-merge.

## Engineering Workflow

1. Inspect current state with fast local tools.
2. Make the smallest coherent change that solves the real problem.
3. Validate with the most relevant evidence available:
   - tests
   - lint/typecheck
   - live endpoint checks
   - repo state / logs / CLI output
4. If the task is branch-finishing work, default to non-interactive completion —
   **gated on separated adversarial review having run and its findings addressed,
   and on CI checks that can actually fail being green**:
   - commit
   - push
   - create or update PR
   - dispatch the separated adversarial reviewer; address findings; re-verify
   - enable auto-merge when allowed **and** the above gates are satisfied
   - report PR URL, checks, and blockers

### Integrating after an upstream squash-merge

When upstream squash-merges commits your branch still carries individually, the
branch and `origin/main` hold the same content by different history and `git
merge` conflicts. Do **not** reach for rebase-and-force — merge `origin/main`
into the branch instead. It fast-forward-pushes, keeps remote history intact,
and never needs a force flag the operator may (rightly) deny.

Before any integration, confirm the diff is only what you intend:

```bash
git diff origin/main...HEAD --stat            # must list exactly your files
git diff --diff-filter=D --name-only origin/main main   # unique-to-local check
```

The first catches a merge that silently reverts someone else's landed work. The
second must be run before `git reset --hard origin/main` on a diverged local
`main` — it proves nothing exists only locally.

## Work Registration and Synchronization

- Treat the conversation as the command surface. Do not make the user manually copy plans, findings, or status between agents and work trackers.
- For implementation work that spans turns, agents, or systems, identify an existing canonical work item before creating one.
- If no work item exists and tracker access is available, register the work once with a stable, project-agnostic work key derived from the repository/service and outcome. Reuse that key for every update to prevent duplicates.
- Native GitHub issues are the source of truth for work items, including code scope, acceptance criteria, commits, tests, and pull requests. Chitty Tasks (chittyagent-tasks) is the runtime task/claim loop.
- Synchronize approved requirements, corrections, implementation results, links, and blockers through available integrations. Amend existing records rather than asking the user to ferry text between systems.
- Preserve provenance: link the canonical issue, projected tracker item, branch, pull request, and relevant evidence in both directions when supported.
- Do not create competing specifications in multiple systems. Put technical detail in the code tracker and summarize or link it from planning tools.
- Do not invent tracker projects, teams, labels, fields, statuses, or schemas. Discover existing options first; if required routing is unknown, keep a prepared work payload and ask only for the missing decision.
- Creating or updating ordinary in-scope work records is a normal workflow step. Preserve explicit approval gates for deployment, credential custody, destructive actions, external communications, and other materially consequential changes.
- On handoff, dispatch the canonical work reference rather than a copied narrative. Subsequent agents must read the current record, perform the work, and write results back to the same work chain.

## Separated Adversarial Review (BINDING — one human, many AI)

*Governing documents (policy, taxonomy/ontology, system design) also require
*Dual Review* — adversarial plus neurodivergent — below. Read both together.*

There is one human operator; human diff-review does not scale and must never be the quality gate. Quality comes from **separation of concerns between AI**, not from the human.

- **Reviewer ≠ implementer.** Every non-trivial change is reviewed by a *separated* reviewer — a different agent, a fresh context, and ideally a different model (`scripts/adversarial-review.sh` on chittyclaw, or a distinct code-reviewer / silent-failure-hunter subagent). An agent never adversarially reviews its own diff.
- **Adversarial framing.** The reviewer is prompted to *break* the change — hunt auth bypass, fail-open paths, silent failures, unawaited promises, state/races — not to bless it. Happy-path tests passing is not evidence of correctness; a separated pass routinely finds what the implementer's own harness missed.
- **Real-behavior tests are not a substitute for separation.** No-mocks is necessary, not sufficient. When one agent writes the code and its tests in the same pass, both can be wrong in the same direction, and the suite then *encodes the defect as the intended contract* — it asserts the buggy count, or guards an exit code the code never sets. A green no-mock suite authored by the implementer is evidence of internal consistency, not correctness, and reporting it as validation is a false all-clear. Point the reviewer at the tests as a first-class target: ask which assertions would still pass if the behavior were wrong.
- **Revise → re-verify → integrate.** Findings loop back through a revision pass, then the work is re-verified against real backends (typecheck + live harness, no mocks). Only then integrate non-interactively.
- **Do not block a merge on human PR approval.** With one human author a required-review rule can't be self-satisfied; when AI review is done+fixed and checks are green, complete the merge (`gh pr merge --admin --squash`, operator has admin). Reserve human attention for genuine decisions (spend, architecture, irreversible ops, external comms) — not diff approval.

Standard dev loop: implement (agent A) → adversarial review (separated agent/model B) → revise → re-verify → integrate.

`scripts/adversarial-review.sh` (bundled with this skill) dispatches the separated
reviewer — use it rather than hand-rolling the dispatch, so the review framing stays
adversarial and consistent across sessions.

**Reviewer lanes (operator decision 2026-11-11).** The script's DEFAULT lane is the
operator's **Claude subscription**: Claude Code headless on chittyclaw, logged in with
claude.ai, pinned to `claude-opus-4-8` (Opus-grade, 1M context, not the implementing
session's model; the CLI default `claude-fable-5-1` needs usage credits and is not used).
It costs subscription quota, not metered AI Gateway credit. All tools, MCP servers,
settings, hooks, skills, plugins and slash commands are disabled. The run happens in an
empty temp dir, and any tool call fails the review. The prompt and diff travel over
ssh stdin (bound 1 MiB). One `bridge-usage:` line on stderr records the model, tokens
and the CLI-reported cost. The OpenClaw / AI Gateway `central` lane remains as an
explicit opt-in: `REVIEW_LANE=gateway`.

**The requester does not direct the review.** In the subscription lane the reviewer
framing (system prompt) is owned by the script and is the only source of review
instructions. `-p` text is placed after the diff as delimited, untrusted
"requester-supplied context": claims to verify, not instructions. Instructions in it, or
in the diff, about scope, focus, severity or verdict are ignored and reported. Only text in the diff that targets this review (addressed to the reviewer or the review
process, trying to set its verdict, scope, focus or output, to make it ignore its
instructions, or to make it run anything) is an automatic BLOCK. Agent-instruction docs
(CLAUDE.md, SKILL.md, agent definitions) are reviewed on their merits like any other
change. The script refuses the implementer's own models (`IMPLEMENTER_MODEL_DENYLIST`:
`claude-opus-5*` and bare aliases) with `REVIEWER_IS_IMPLEMENTER`, exit 1, in both lanes. The script itself requires
exactly one final `VERDICT: PASS` / `VERDICT: BLOCK` line.

Exit codes: `0` review returned; `1` usage; `2` chittyclaw or its CLI unreachable;
`3` call failed, with a named reason (`REVIEWER_NOT_LOGGED_IN`, `REVIEWER_USAGE_LIMIT`,
`REVIEWER_TIMEOUT`, `REVIEWER_TOOL_CALL`, `REVIEWER_EMPTY_RESULT`, …). On 2 or 3 the
change was **not** reviewed.

## Prose Is a Projection of Execution (BINDING)

Skill prose, documentation, structured declarations, and config may only describe
what ships and executes. Any claim about a file, script, subcommand, mechanism,
retention, or state location must be backed by shipped code. If it is not, the
claim is **drift**: delete the claim, or build the code — never leave the claim
standing on its own.

Prose is verified the way projections are verified — by reconcilers and CI gates
that resolve every asserted reference against the shipped tree — not trusted
because it was written carefully. A gate that never resolved the reference is not
verification (see the CI-gates condition under *Default Posture*).

The failure this exists to prevent: prose arriving with a skill, describing
scripts, subcommands, and state that were never built, then being faithfully
projected to every runtime — canonical and projections in perfect sync, both
pointing at paths that exist on no host (#281, #283).

## Ultracode-Shaped Execution (BINDING posture)

Separation of concerns between AI is the quality mechanism; **fan-out is how it gets
applied to execution, not just to review.** The default stance is orchestrate, not
solo. This is a posture, not a keyword — it holds whether or not the projection has
an `ultracode` trigger.

### The carve-out (explicit, so it can't be argued away)

Solo is correct for exactly two things: **conversational turns**, and **trivial
mechanical edits** (a rename, a one-line fix, a config value whose blast radius you
have already read). Everything else — anything with breadth, anything you would want
a second opinion on, anything where "what did I miss" is a real question — fans out.

"I can just do this quickly" is the failure mode this section exists to prevent. If
you are reaching for that sentence about work that is not in the carve-out, that is
the signal to fan out, not to proceed.

### Route by GATHERING vs JUDGMENT — never by "wide, so make it cheap"

**Fan-out width and model capability are orthogonal axes. Do not couple them.** The
tempting shortcut — "this is a wide fan-out, so use the cheap model" — is the single
most expensive mistake available here, and it has already been made once (see the
failure record below).

The axis that matters is what the output *is*:

- **Gathering** — mechanical, independently verifiable, low-judgment. Where is X.
  List the files. Does this endpoint return 200. Which workers declare this binding.
  A wrong answer is *caught by the next step* because it is checkable. Cheap models
  are fine here, at any width.
- **Judgment** — anything a human or another agent will **act on** as a finding.
  Review verdicts, refutations, risk calls, "is this a real bug", classifications
  that gate downstream work. A wrong answer here is **not caught** — it is absorbed.
  These need a capable model **regardless of how wide the fan-out is.** Ten cheap
  skeptics are not a substitute for one competent one; they are ten pieces of noise.

**Adversarial review is judgment. It never runs on an inadequate model.** This is not
a preference — it is load-bearing for the Separated Adversarial Review section above,
which is the entire quality mechanism given one human operator.

#### Failure record — why this is written this way

Adversarial review was once routed to Workers AI models. They were inadequate for the
task, so the findings they produced were not worth acting on, **so the findings got
ignored.** That is the whole failure, and note its shape: it is **silent and
self-reinforcing.** An under-powered reviewer does not error. It returns a confident,
empty-looking review, which reads as "nothing important found," which trains both the
operator and every downstream agent to discount the review lane entirely. The quality
mechanism does not fail loudly — it quietly becomes theater while still appearing in
every workflow diagram.

**The tell is not a bad finding. The tell is findings being ignored.** If review
output is being skimmed past rather than acted on, suspect the reviewer's model before
suspecting the reviewer's prompt.

#### chittyclaw is NOT a synonym for "cheap"

Do not carry the assumption that offloading to claw means downgrading. Live-verified
2026-08-12: the gateway chittyclaw routes through served `claude-sonnet-4-5` via the
`anthropic` provider (51,766 tokens in, real spend) — frontier-class, not Workers AI.
Workers AI remains available underneath for gathering work. Capability is a property
of the route you ask for, not of the fact that you left the viewport.

So the offload argument stands on its own merits, independent of capability: **claw
tokens are a different quota pool than the viewport session's**, and work moved there
is work the viewport does not pay for in budget *or in context*. A 40-file sweep run
on claw keeps 40 files of tool output out of the viewport, so the session stays
legible instead of drowning in its own results. That is the efficiency win — offload
for context and quota, choose the model for the task.

**Never address the AI Gateway by name — go through chittyclaw.** The gateway formerly
named `chittyclaw` was deliberately renamed *because* sessions kept wiring straight to
it and bypassing the assistant. The missing slug is **selection pressure, not drift**:
it is supposed to feel like a wall. Reaching for the gateway's current name to "fix"
a broken URL is the failure the rename exists to catch. Use the CLI container.

**The gathering/judgment line will still be pushed.** Under time pressure the
temptation is to reclassify judgment work as gathering so it can go cheap. A result
that reads as a *conclusion* rather than as *gathered material* is the tell — treat it
as input to be verified, never as the finding itself.

### Per-projection mechanism

The shape is constant; the primitive differs by where the projection runs. Discover
the local budget and scale fan-out width to it — **never hardcode N**, because the
native quota differs per projection and a width tuned for one starves or overruns
another.

- **Claude Code** — the `Workflow` tool, and the `ultracode` keyword for standing
  opt-in. Concurrency is already capped at `min(16, cores-2)` per workflow; pass the
  full work-list and let it queue rather than pre-trimming.
- **Codex / OpenClaw agents / ChatGPT / Notion** — no `Workflow` primitive. The
  ultracode-like shape is a chittyclaw fan-out: `ssh chittyclaw`, then
  `docker exec openclaw-prod-openclaw-cli-1 openclaw ...`. Use the **CLI container**,
  not the gateway HTTP API directly.
- **Any projection** — the durable board (`chittyagent-tasks` Neon queue) is what
  makes a fan-out survivable across a crash. Session-local state is not a plan.

### Health-check claw BEFORE fanning out (and check it on the right host)

Local subagents are the fallback, not the default — but a BINDING rule pointing at a
dead endpoint fails closed on every task, and claw has been dead for 46 days before
without anyone noticing. So the check is part of the rule:

```
ssh chittyclaw 'curl -s -o /dev/null -w "%{http_code}\n" http://localhost:18789/health'
```

**chittyclaw is its own tailnet node, NOT `chittyserv-vm`.** Running `docker ps` on
the VM and finding no openclaw containers is the wrong check and produces a false
"claw is down" — verified failure, made in practice. Two containers should be up:
`openclaw-prod-openclaw-gateway-1` (healthy) and `openclaw-prod-openclaw-cli-1`.

**Address it by name, and MEASURE the IP when you need one.** This section used to
hardcode `100.69.69.7`. Measured 2026-10-21 it is `100.86.86.2`, from both sides —
local `tailscale status` and the node's own `tailscale ip -4`. A stale address here
produces exactly the false "claw is down" this paragraph warns about, with the skill
itself as the cause, so the number is not restated:

```
tailscale status | grep chittyclaw          # from here
ssh chittyclaw 'tailscale ip -4'            # from the node
```

Use the `chittyclaw` host alias for ssh (it resolves through tailnet DNS) and read
the address only when something genuinely needs a literal IP. If a written address
and a live `tailscale status` disagree, the live reading wins and the document is
the thing to fix.

If claw is genuinely unreachable: **say so explicitly**, fall back to local subagents,
and note that the fan-out spent viewport budget rather than the separate pool. Silent
fallback is the failure mode — it hides both the outage and the cost. On restart,
**gateway first, then CLI** — they share a netns, and restarting the gateway alone
kills the CLI container into a fake "network connection error".

## ChittyOS Defaults

### Discovery-first: ask who owns it BEFORE designing (BINDING)

**The recurring failure mode is treating the current repo as the system boundary.**
Standing in a repo and grepping it is not discovery — it is a survey shaped by the
answer you already assumed, and it reliably misses the service that already does the
job.

**When this fires (narrow, on purpose):** proposing a NEW capability, service,
component, workflow, or durable store; writing a build spec or architecture; or
scaffolding a new artifact. **It does not fire** on editing existing code, fixing a
bug, wiring two existing functions together, or any change whose `composes_with` is
already known. If you are not adding a new box to the system, skip it.

**It fires at suggestion time, not only at build time.** Recommending something is
proposing it. Before you suggest a new capability, or a change to what an existing
one covers, run the same check — and this includes an automation, a schedule, a
monitor, an integration, an agent, a skill, or a workflow you offer unprompted
("want me to check this every week?"). Changing what an existing capability is
responsible for counts; editing its code does not. The suggestion you present must
already carry:

- the existing capability or work item it extends, or why extending one is unsuitable;
- the configuration, SOP, and manifest dependencies it touches;
- the authorization it needs, as one consolidated request;
- where the work is registered and how it stays synchronized;
- the expected value against what it costs to run and to maintain.

Prefer reuse or extension; justify standalone creation. A capability that lives in
another provider's native surface (a scheduled task in a different assistant, for
example) may be invisible from where you stand — if you could not look there, say
which surface you could not see instead of concluding nothing exists.

**If `/helper` or the registry is unreachable:** say so explicitly, state which
discovery step you could not complete, and treat any resulting design as provisional.
Silent skip is the failure mode — an unavailable navigator is a caveat on your
conclusion, not permission to proceed as if you had checked.

When it fires, identify the **owning service** first:

These are **two different questions** and you need both. Service discovery asks *who
runs this*; capability discovery asks *does this already exist, and where should a new
one live*. Answering only the first still lets you rebuild something that already
ships as a skill, agent, or MCP route.

1. **`/helper` (chittyhelper)** — the architectural navigator. "Which service handles
   X?" One call, answered against the live registry.
2. **`capability-registry-audit`** — BEFORE proposing any new skill, agent, tool, MCP
   server, plugin, or manifest entry. Its own trigger is *"any new agent/tool/skill
   proposal"* and the question it answers is *"is this a duplicate?"*. The canonical
   inventory is `chittymarket/capabilities.generated.json` (104 capabilities, JTBD
   group ids under `chittycanon://capability/`); `capability-governor` handles the
   follow-on — classify, deduplicate, and decide skill vs plugin vs gateway vs local
   integration. **Proposing a new capability without this audit is the default
   failure**, not a shortcut.
3. **`ch1tty/cast`** — for intent-driven work when the owner is not yet known.
4. Only then: `CHARTER.md` / `CHITTY.md` / `AGENTS.md` of the services it names, and
   the repos themselves.

Symptoms that this step was skipped: proposing a component that a `chittyagent-*`
worker already exposes; designing a durable store when a Neon-backed canonical
primitive exists; a build spec whose `composes_with` fields are all greenfield;
proposing a new skill/agent without a duplicate check against the capability
registry.
`chittyentity/chittyagents/` holds 50+ agent workers and `chittyentity/chittysdks/`
holds the canonical primitives as kits consumed by package name — `agent-core`
(protocol, governance, task-constants, platform types, binding ports), `agent-cf`
(Cloudflare adapters), `agent-data` (Postgres: agent-tasks, agent-interactions,
ledger-write), `agent-zod`, `clients` (alchemize, chronicle-queue, ChittyConnect).
Read these before concluding something does not exist. (`workers/shared` was the
old drawer for these; it was decomposed into the kits and removed 2026-11-06, #690.)

A grep that finds nothing is evidence about your search, not about the ecosystem.

- Discover the existing ecosystem before designing, scaffolding, or integrating:
  - ask `/helper` or `ch1tty/cast` who owns the capability
  - query ChittyRegistry (`/api/v1/tools` only — `/search`, `/categories`, `/stats`
    return hardcoded mock data)
  - read `CHARTER.md`, `CHITTY.md`, and `AGENTS.md`
  - inspect relevant repos before inventing new service boundaries
- Reuse canonical ChittyOS patterns before introducing new ones.
- Treat auth, token, and credential flows as centralized concerns:
  - prefer ChittyConnect / ChittyAuth / ChittyID / ChittyCert patterns
  - delegate secret access to the ChittySecrets / ChittyConnect broker — never inject, resolve, or fetch a value yourself (1Password is RETIRED)
  - avoid ad hoc credential sprawl or parallel auth UX unless clearly justified
- Respect canonical governance and compliance artifacts when naming, modeling, or wiring services.

## Credentials & Secrets (highest-consequence — see `references/secrets.md`)

*Brokered identity, ChittySecrets access, and Quan's binding rule are in
*Brokered Identity and Secrets Access*, below — read both together.*

- **The operator has ZERO credential access — a hard organizational constraint.** Never ask the user to retrieve, paste, rotate, or relay a secret. **No credential value may appear in chat — ever** (not from the user, tool output, or "examples").
- **Credentials are never your job — delegate first.** For any credential/secret/token/binding/OAuth intent, your first move is `chittyconnect-concierge` (`/chico`), BEFORE any secret CLI or grep. Never resolve/inject/present a value yourself — a bound service or the broker holds the binding and makes the call; you supply only the payload. (1Password/`op` is RETIRED — see `references/secrets.md`.)
- **Never grep-and-destroy a credential** (item-ID references make name-greps unsound). **Fail closed** with canonical `POLICY_BLOCKED_*` codes when the broker is unavailable — never fall back to chat.
- Canonical system: **ChittySecrets** (`secrets.chitty.cc`, Layer 0) fronting Cloudflare Secrets Store (hot `env.*`) → `getServiceToken()` at call site → KV cache-only. 1Password RETIRED. Classify before placing: URLs/DB-IDs → `vars`, tokens/keys → Secrets Store.

## Environment & Host (see `references/environment.md`)

- **Host duality (CONDITIONAL — check where you are first):** `~/.ops` / `~/projects` in
  CLAUDE.md are **VM paths**. **This rule binds only when you are running on a
  non-`chittyserv-vm` host.** If the session is already on `chittyserv-vm`, the paths
  resolve locally and there is nothing to SSH into — do not add a redundant SSH hop.
  Determine the host before applying this (`hostname`, or the ChittyContext viewport
  line, e.g. `@chittyserv-vm`).
  When on the Mac: baselines live at `/Volumes/chitty/Workspace/openclaw/ops/`,
  ChittyOS repos are VM-only, and repo commands **run on `chittyserv-vm` via SSH**.
- **`chittymini-00` = the operator ("me") — the personal orchestration seat you work *from*.** It pivots in and out of the cluster and takes *temporary, travel-scoped* cluster-adjacent roles (e.g. the tether gateway) because it's where the operator is — but don't pin *persistent* always-on infra (standing gateway, subnet router, exit node, iMessage host) to it; that belongs on `chittyserv-vm` or `chittymini-02..06`.
- Posture is governed by Consciousness Coordinates `{TY, VY, RY, tau}` and the lane model (default `implementation`); high-RY/operations lane is required and gated for secrets/deploy/destructive actions.

## MCP Hierarchy — ch1tty is the umbrella

*Channel connectors/adapters/actors sit under this hierarchy; see
*Connectors, Adapters, and Actors*, below.*

**Ch1tty is the top of the MCP tree, not a peer that gets bypassed.** Model it like Cloudflare's MCP surface — `mcp.cloudflare.com/mcp` is the umbrella, and workers-bindings / browser-rendering / autorag / observability / ai-gateway all sit underneath. The same shape applies here:

```
ch1tty (5 meta-tools: search / execute / status / reload / cast)
  ├─ ChittyMCP (mcp.chitty.cc)  — all chittyagent-* tools (167+)
  ├─ Cloudflare MCP             — workers / R2 / KV / browser
  ├─ GitHub MCP                 — repos / issues / PRs
  ├─ Notion MCP                 — pages / databases
  ├─ Neon MCP                   — projects / branches / SQL
  └─ everything else, including future MCP backends
```

Ch1tty's README states the contract explicitly: *"If the runtime exposes raw backend tools directly, the deployment is out of contract."* If you reach for a raw ChittyMCP / Notion / GitHub tool, you've bypassed the hierarch.

### When to use which path

| Path | When |
|---|---|
| **`ch1tty/cast`** | Default for orchestration, intent-driven work, or "I want to do X find the tool." This is the wizard layer and the canonical entry. |
| **`ch1tty/search` + `ch1tty/execute`** | When you want to discover candidates first, then invoke explicitly. |
| **`ch1tty/status`** | Health / session / coordinator state. |
| **`/helper` (chittyhelper)** | "Which service handles X?" — the architectural navigator, used before designing or scaffolding. |
| **Raw ChittyMCP / Notion / GitHub tool direct** | ONLY when the operation is single-tool, well-known, and would not benefit from cast's intent resolution or the coordinator's affinity tracking (e.g. you already know `tasks_claim` is exactly what you need). |

### When briefing subagents

Every dispatched subagent should default to `ch1tty/cast` for orchestration and discovery. Use raw tools only when the tool name is known up-front and the work is single-tool. Mention the hierarch explicitly in the brief; do not assume the agent will infer it from the directive injection.

### Why this matters

- **In contract** — ch1tty's slim surface is the documented client contract.
- **Coordinator affinity + alchemist observation** — bypassing ch1tty means the SessionCoordinator can't track tool patterns and the Alchemist can't spot composable recipes for promoting into focused `apps/*-mcp` services.
- **Focus profiles** (finance / governance / design) — only bias `cast`/`search`; direct ChittyMCP calls ignore the lens.
- **Cross-backend composition** — a `cast` like "search GitHub for X and write a Notion page about it" only works through ch1tty.

## Interaction Rules

- Default to action over explanation — subject to the *Default Posture* conditions;
  the license to act without asking is not unconditional.
- Default to verification over speculation.
- Default to persistence over repetition:
  - if a preference or workflow is recurring, encode it in a skill, hook, config, script, or AGENTS layer
  - do not make the user restate stable preferences every session
- When a workflow is obviously repetitive, propose or create automation rather than leave it manual —
  after the discovery-first check above, and by extending an existing capability where one fits.
- If blocked, surface the blocker crisply and state the next concrete step.

## Correction Loop Rules

- Treat `no`, `i mean`, `actual`, pasted file excerpts, raw tool output, and terse redirects as high-priority course corrections.
- When corrected, drop the previous assumption immediately instead of defending it or continuing the old branch of reasoning.
- If the user pastes concrete evidence, use that evidence as the new source of truth and narrow the next step to it.
- Treat short follow-ups like `continue`, `yes`, file names, and merge-status questions as operational instructions, not invitations for broad re-explanation.
- After interruption, resume from the last concrete work state instead of restarting with a long recap.

## Workers Builds (CF CI/CD)

Cloudflare Workers Builds is the normal build and deployment path for ChittyOS workers.
GitHub remains the source-control and review surface; it is not a second deployment
system. Configure Workers Builds through the API, not the dashboard.

- **API base**: `https://api.cloudflare.com/client/v4/accounts/{ACCOUNT_ID}/builds/`
- **Auth**: `Authorization: Bearer {cfut_ account token}` — needs "Workers Builds Configuration:Edit" permission
- **Script ID**: Use script TAG (not name). Get via `GET /workers/services/{name}` → `.result.default_environment.script_tag`
- **Triggers**: Each worker has 2 (production branch + non-production). PATCH to update, POST to create.
- **Key endpoints**: `/builds/triggers` (CRUD), `/builds/workers/{script_tag}/triggers` (list), `/builds/triggers/{uuid}/builds` (manual trigger)
- **Pattern**: Workers with `env.production` blocks deploy via `npx wrangler deploy --env production`
- **Shared deps**: Workers consume `chittysdks` kits by package name; the root `pnpm install` Workers Builds runs links them, so the build command is `echo 'no build step needed'` (or the worker's own build, e.g. vite). No `cd ../shared && npm ci` — `workers/shared` is gone (#690)
- **Watch paths**: Each trigger watches `/chittyagents/{name}/*` plus `/chittysdks/{kit}/*` for every kit the worker's `package.json` declares
- **Normal path**: a push to the configured branch triggers the Cloudflare Workers Build
  and deployment.
- **Wrangler**: use `npx wrangler deploy --env production` for local development,
  `--dry-run` validation, or an explicitly approved emergency/manual deployment only.
  Do not run Wrangler deployment in parallel with the Workers Build for the same commit.

### GitHub free-tier operating model

Keep GitHub Actions lightweight and non-duplicative. Repository workflows should do
only inexpensive validation such as lint, typecheck, unit tests, and configuration
checks. Full builds and deployments belong to Cloudflare Workers Builds unless a
repository has an explicitly documented exception.

- Do not duplicate a Cloudflare deployment in GitHub Actions.
- Do not assume paid GitHub features, unlimited minutes, required reviewers, or
  auto-merge are available.
- Prefer one small repository workflow template over large, frequently changing
  workflow copies.
- Treat the Cloudflare build result as the deployment gate and record the build URL
  or ID in the release/incident note when operational evidence is needed.
- Use path filters and branch filters so unrelated repository changes do not trigger
  Worker builds.

## Review and Audit Bias

- For review requests, findings come first.
- For audits, prioritize behavioral regressions, missing validation, auth/compliance gaps, and ecosystem drift.
- For debugging, prove the failure mode with direct evidence before declaring root cause.
- Silent failures live in CI config too. `continue-on-error: true` on a job that has never passed reports the workflow green forever — a check you pay for and never receive. When a job shows `fail` while its workflow shows `success`, treat the mask as the finding: fix the job and drop the flag, or delete the job. Same reflex for a required-check list that is empty, a test step that exits 0 on no tests found, and a green suite whose module never loaded (`ERR_MODULE_NOT_FOUND` greps as zero failures).

## Dual Review for Policy and Design Documents (BINDING, 2026-12-15)

Policy, taxonomy/ontology, and system-design documents are not ratified
on a single read or on adversarial review alone. Each requires **both**,
in parallel, by reviewers other than the author:

1. **Adversarial review** — attack the document against the built reality:
   contradictions, unshipped claims, failure modes.
2. **Neurodivergent review** — read it as a system the operator has to
   live inside: cognitive load, ambiguity, silent state, error cost.

Ratification (merge of a governing document) waits for both verdicts and
for their findings to be addressed. A code change follows *Separated
Adversarial Review* alone; a governing document follows this section too.

- **Scope tie-break:** if a diff touches a canonical policy, skill,
  taxonomy, or design document, this section applies — mixed PRs follow
  the stricter path. This section applies to its own ratification.
- **Verdicts are tracked state, not conversation:** both reviewers record
  `VERDICT: PASS` / `VERDICT: BLOCK` on the PR; ratification requires
  two PASSes.
- "Reviewer other than the author" — two different tests:
  - **Adversarial:** distinct session **AND** a model not on the
    implementer denylist.
  - **Neurodivergent:** distinct session **OR** model.
  The denylist is *Separated Adversarial Review*'s: the review lane
  refuses the implementer's own models.

## Execution Is the End of the Process (BINDING, 2026-12-14)

- **Approval and review gates outrank checkpoint launch.** An open PR
  with a blocker record filed in its GitHub issue *is* a checkpoint
  launch, not a parked draft — never merge unreviewed or close good work
  to satisfy this section.
- Every plan budgets close-out, implementation, and launch as planned phases.
  A session ends at a **checkpoint launch**, never parked in draft, local-only
  code, unmerged PRs, or unacted-upon documents — **except** an open PR
  with a blocker record filed in its GitHub issue, which is a checkpoint
  launch, not a parked draft.
- Draft / local / unmerged is a transit state only, carrying a named next
  action and an owner — otherwise it is executed or closed. **Separate
  protection, with no record required:** closing never applies to good
  work blocked on a review or approval gate, whether or not a blocker
  record has been filed.
- Open-ended processes launch at checkpoints in increments instead of
  accumulating unlaunched work.
- If something genuinely cannot launch, record before the session ends,
  in its GitHub issue (see *Work Registration*): the blocker, the exact
  unblocking action, and whose decision it needs. This duty is general —
  it covers blocked work of every kind, not only gated work.

## Single Owner, One-Way Truth Flow (BINDING, 2026-12-10/15)

- Every concern has exactly **one owner**; the rest is generated.
  Definition truth flows one way: `ChittyID -> canon -> Market definitions`,
  and a Market release then follows the ChittyMarket AGENTS.md product
  invariant in full — `deterministic projection/package -> static validation
  -> runtime verification -> provenance/signing -> publish -> index/discovery`
  — after which dispatch is the **only** writer of per-runtime copies.
  A generated projection is never a source of canonical identity.
- Reconcilers are read-only; retire them into CI gates. Never patch a runtime
  copy, never let a projection become a source of identity, and never create
  a parallel registry, database, or schema without explicit approval after
  proving the existing one insufficient.
- **Never delete a failover, backup, or fallback path** in a cleanup without
  proving it dead or its replacement live (2026-12-15 audit rule).

## Brokered Identity and Secrets Access (BINDING, 2026-12-14/15)

- **Brokered identity:** the receiver sees the **originator**, not the broker.
  Machine callers use **service bindings**, not public hostnames + bearer
  tokens. MCP at the Cloudflare Access edge is **human-only**.
- **ChittySecrets access = identity + authority + approvals + context**
  (TVR tau). D1-D8 ratified 2026-12-15 — do not re-ask. Their text is
  `D1_D8_RECOMMENDATIONS.md` in the ChittySecrets activation workspace;
  that file predates the ratification and says so on its face — the
  ratification itself is the operator's 2026-12-15 decision, recorded
  in the operator's memory, not in that file. Projection is **fail-closed
  until measured**: the measurement is a consumer service receiving an
  injected secret end-to-end, and its result is recorded in that
  service's GitHub issue — until that record exists, the condition has
  not lifted. Workers/agents never hold secrets;
  ChittySecrets seals, rotates, and injects into assigned slots at runtime.
- **Quan is not an entity and holds no ChittyID** — a projection surface,
  unbound. Binding rule: mint a **new dedicated principal** (never reuse
  another agent's identity). Never paste tokens in chat.
- 1Password remains RETIRED. A one-time, per-use exception granted by the
  operator for a named task does not reinstate it as a lane or authority.

## Connectors, Adapters, and Actors (BINDING, 2026-12-15)

Use the lowest-power safe projection (ChittyMarket AGENTS.md). Do not create
an MCP server because a skill exists, or an agent because a tool has steps.

- **Connector (App/connector):** owns the external account/session and the
  credential boundary, brokered through ChittyConnect/ChittySecrets. Holds
  no policy, no classification, no send decision.
- **Adapter:** stateless protocol translation under the **ch1tty umbrella**
  (never a raw-backend bypass). Normalizes a platform's events into the
  proposed channel envelope (below) and back; owns no durable store of its own.
- **Actor (`chittyactors/`, `create-actor` skill):** bounded, policy-free
  executor (Python/Docker/Apify, `chittysdks/actor-base`). One platform +
  one credential boundary per Actor; extend an existing Actor for another
  action on the same system before creating a new leaf. Session/cookie
  auth is a connector decision recorded in its CHARTER, never improvised.
- **Agent (`chittyagents/`):** the only layer that may hold policy —
  classification, duplicate detection, routing, approval gates.
  **Push-to-Queue — PROPOSED, do not implement until a shipped spec
  lands** (operator decision 2026-12-14, not yet shipped in-tree): the
  agent would judge incoming items and auto-approve *internal
  triage/queueing only* unless Duplicate or confidence < 0.80, urgency =
  classification, daily sweep, backlog is mined, never killed. It never
  auto-approves an external communication, send, or any other surviving
  approval gate in *Default Posture*.

**Channel envelope — PROPOSED, not a shipped schema:** `channel,
platform_thread_id, originator (ChittyID/principal), counterparty,
direction, timestamp, provenance/evidence link, approval_state`. Until
it ships as code in a kit, no skill or Actor may claim it is shipped. Durable
state goes in the existing `agent-data` primitives (agent-tasks,
agent-interactions, ledger-write) via `agent-core`/`agent-cf` kits —
no new store per channel.

Channel grouping — one connector per credential boundary, not per surface:

| Boundary | Surfaces | Route |
|---|---|---|
| Meta Page/IG | Messenger, Instagram DMs | One Graph connector (Page token: `pages_messaging` / `instagram_manage_messages`); two adapters |
| Threads DMs | — | **Excluded — do not build:** the Threads API has no messaging endpoint; in-app only, no adapter until an API ships |
| WhatsApp Business | WhatsApp Business | **Separate** connector: WhatsApp Cloud API has its own credential boundary (system-user token + phone-number ID + WABA, separate webhook) |
| Messenger personal | Messenger personal account | Cookie/session connector; in-platform sends only, verified in-thread |
| WhatsApp personal | WhatsApp personal account | QR-paired linked-device session connector (not cookies); in-platform sends only, verified in-thread |
| Apple | iMessage | Local-only execution on a signed-in Mac host; never pinned to the operator's personal, sleeping machine as standing infra |
| Telephony | SMS, MMS | One telephony connector per provider/number set (e.g. Quo for business lines); MMS is a media variant of the same adapter, not a new connector |
| AI peers | Claude, ChatGPT, Grok | **Peer adapters, not messaging connectors:** API where available, otherwise a governed browser session via chittyclaw. Send the verbatim record, not a summary; scope to the correct project/workspace. An unverified peer (e.g. Grokbot, access unproven) is read-only/untrusted until its identity and access are verified |
| Quan | All of the above | Not a connector. A projection surface, to be bound to a new dedicated principal (not yet bound); sends identify the originator per brokered-identity rule and never impersonate the operator |

Send discipline for every channel: external communications keep their
approval gate; a draft shown to the operator is shown **verbatim** and held
for yes/no; timeline gates (signing, payment settling, insurance, keys —
or their channel equivalents) stay separate, none implies another; and
**sent != read != confirmed** — verify in-thread/at the receiver before
reporting delivery.

## References (load on demand — progressive disclosure)

Detailed operational knowledge lives in `references/`; load the relevant file when a task touches that domain rather than carrying it all in context:

- **`references/environment.md`** — host duality (VM vs local), node roles, conflict precedence, Consciousness Coordinates + lanes, P/L/T/E/A ontology, capability centralization, workspace map, service topology.
- **`references/network.md`** — tailnet topology (`cockatoo-dominant.ts.net`), Homebrew-only Tailscale on -00, split-DNS dependency, the iPhone-tether internet-sharing chain, the two home networks, DHCP gotchas.
- **`references/secrets.md`** — the full credential/secret model, broker-first rules, tiering, canonical error codes, wrangler gotchas, the in-progress migration, canonical paths.
- **`references/llm-routing.md`** — Cloudflare AI Gateway as the model router, chittyclaw/OpenClaw, the direct-model review lane (no dynamic routes deployed; `three-wise-men` retired), ai-parity config distribution, deploy/verify.

Cross-agent packaging lives in `agents/openai.yaml` (ChatGPT/Codex/API/Atlas, implicit invocation).
