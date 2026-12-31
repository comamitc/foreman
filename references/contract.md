# Delivery contract

## Identity and authority

Resolve the repository from the explicit URL or `gh repo view --json nameWithOwner,defaultBranchRef`.
Resolve the base from the admitted triage decision, otherwise repository default.
Repository integration instructions are evidence to settle the base during triage;
do not infer it from `origin/HEAD`. Read applicable repository instructions first.

An issue URL uses that issue and does not create a second issue. Allowed
overrides stay overrides. An invocation that is an issue number, with or
without those overrides, uses that issue when it resolves in the current
checkout. Other prose is not this path even if it contains a digit.

`--unattended` is an allowed override that marks one invocation's run unattended; [triage](triage.md) ("Question delivery:") owns what it changes. It sets no configuration field, has no environment or file form, and does not carry to a later invocation.

An invocation whose every token is an issue URL, an issue number, or an
allowed override, separated by spaces or commas, naming two or more distinct
issues, is a batch invocation;
[references/modes/batch-invocation.md](modes/batch-invocation.md) ("This file owns batch invocation order")
owns it. Any other invocation, including prose that contains issue numbers or
issue URLs, is not a batch invocation and follows this section unchanged.

"## Read-only invocations" owns read-only invocations and their dispatch. "### Init" owns the init invocation, and text intake does not take it.

Other non-empty prose with no GitHub URL creates one issue in the repository
`gh repo view` resolves from the invoking workspace. Title is the first
non-empty line, at most 256 characters. Body is the full text. Emit the new
issue URL in the host session before continuing. Then run the normal delivery.
Preserve the text as the original request.

If `gh repo view` cannot resolve a repository, create no issue and do not parse
a name from the prose. Ask for `owner/repo`. A GitHub URL that is not an issue
URL creates no issue. Empty text creates no issue. Do not read a filesystem
path. Do not use the surrounding transcript.

The created issue is the delivery identity. This one create is the only added
authority. An ordinary delivery does not create issues.

An outcome mode files issues only where its mode file grants it: [improvement](modes/improvement.md) ("An issue is published only after an explicit improvement invocation"), [correction](modes/correction.md) ("This file owns correction"), and [boundary pass](modes/boundary-pass.md) ("This file owns the boundary pass"). A delivery whose published initial plan proposes a decomposition files its child issues only where [decomposition](modes/decomposition.md) ("This file owns decomposition filing") grants it.

The create-time title is the provisional title: the first non-empty line of the preserved original request, at most 256 characters. On the `gh issue edit` that publishes the admitted spec, pass `--title` only when the live title still equals that provisional title and the Problem cut is non-empty. Otherwise omit `--title` and still publish the spec body. A title a person already changed stays as it is. An issue opened by URL or number uses this same comparison. Do not read the surrounding transcript.

The `--title` value is the Problem cut, the first sentence of the admitted Problem section. Take the first non-empty paragraph (a maximal run of non-blank lines) of the body under that heading and before the next heading; with no such paragraph, the cut is empty. Keep the text through the first `.`, `!`, or `?`, or the whole paragraph when it has none. Trim each kept line, drop a line that becomes empty, join the rest with one space, and trim the ends. Keep at most the first 256 characters. An empty result is an empty cut. An empty cut is not a successful title write; record it in the publication record that triage step 5 already requires. Do not send an empty title. Do not send `--title` on a later edit.

Read the title back after that edit. It must equal the sent `--title`, or, when `--title` was omitted, the live title from before the edit. A mismatch is not a successful publish. Do not send a second edit to change the title.

| Item | Stable identity |
| --- | --- |
| Delivery | `owner/repo#N` |
| Branch | `foreman/N` |
| Worktree | `<repo>/.worktrees/foreman+N` |
| PR | exact head `foreman/N` and body line `Foreman: owner/repo#N` |
| Local evidence root | `${FOREMAN_STATE:-${XDG_STATE_HOME:-$HOME/.local/state}/foreman}/owner/repo/N/` |

`foreman:ready-to-deploy` is not a substitute for `Foreman: owner/repo#N`, branch
`foreman/N`, or the worktree.

Titles never participate in identity. Resolve the primary repository location
from `git worktree list --porcelain` rather than nesting worktrees in worktrees.
Never switch, fast-forward, or edit the shared checkout or the integration branch
there. OpenClaw stays in the original checkout. Read-only research that edits no
product file does not need a new worktree.

Inspect and resolve the base first. Before creating `foreman/N`, run `git fetch origin <resolved-base>` so `origin/<resolved-base>` is updated in this run; a repository whose resolved base is `main` fetches `origin/main`. Immediately after a successful fetch, record the SHA of that ref. Local `<base>`, an unfetched `origin/<base>`, and `origin/HEAD` are not valid parents. If the fetch fails, stop; do not create the worktree from local `<base>`. Edit product files only after the worktree exists.

- Matching issue worktree exists: continue it. Do not rebase or recreate it.
- Matching `foreman/N` branch exists with no worktree attached: attach that branch without `-b`. Do not run `git worktree add -b` again. A matching delivery under its old form follows [Compat read path](#compat-read-path).
- Neither exists: from the repository root, run `git worktree add -b foreman/N ./.worktrees/foreman+N <recorded-sha>`. Its parent is the recorded SHA, not the ref name.

[telemetry](telemetry.md) ("The coordinator writes one `artifact` event") owns the events for a created branch and worktree.

Preserve dirty work and human commits. An unrelated branch, worktree, or PR occupying the identity is a
collision, not permission to overwrite it. Observe ancestry, marked comments,
and ownership; ask for disposition only if both intents cannot be preserved.
That disposition ask is a question blocker ([triage](triage.md) ("publish each
round as a question blocker")), and the collision is left untouched until the
answer.

The coordinator may create its worktree/branch, push normally, create/update its
PR, publish issue/PR comments, replace the admitted issue specification, change
Foreman labels, and rerun eligible checks. Observe before every external mutation
and read back afterward. On ambiguous exit, observe effects before retrying.
The coordinator does not edit product files or author product commits.

Workers may edit and commit product files only at write stations, inside the
issue worktree. Read stations may write only their assigned evidence result.
Workers never push or mutate GitHub. Foreman never force-pushes, merges, deploys,
creates credentials, purchases quota, changes security settings, or performs
destructive production actions. A required action outside these boundaries uses
[recovery](recovery.md)'s typed handoff; authorization does not add a v1 merge mode.

Completion means the requested, authorized endpoint. Foreman ends at a verified open merge-ready PR. A delivery whose published initial plan proposes a decomposition ends instead at the stop [decomposition](modes/decomposition.md) ("**Decomposition end.**") owns. Deployment stays forbidden. `foreman:ready-to-deploy` is the live gate, not a deploy step.

A host or user instruction file does not change a Foreman delivery's completion endpoint or its fetch-then-worktree order.

## Compat read path

Foreman was named Capstan. Each old form below is read as its Foreman form.

| Old form | Foreman form |
| --- | --- |
| branch `capstan/N` | `foreman/N` |
| worktree `<repo>/.worktrees/capstan+N` | `<repo>/.worktrees/foreman+N` |
| PR body line `Capstan: owner/repo#N` | `Foreman: owner/repo#N` |
| label `capstan:X` | `foreman:X` |
| marker `<!-- capstan:KIND owner/repo#N -->` | `<!-- foreman:KIND owner/repo#N -->` |
| environment name `CAPSTAN_X` | `FOREMAN_X` |
| config file `.capstan.json` | `.foreman.json` |
| directory `.capstan/` | `.foreman/` |
| old root `${CAPSTAN_STATE:-${XDG_STATE_HOME:-$HOME/.local/state}/capstan}` | the state root |

An existing `capstan/N` branch, `.worktrees/capstan+N` worktree, or PR whose body has `Capstan: owner/repo#N` is that delivery's identity, and the delivery continues under those forms.
A PR the coordinator creates for an existing `capstan/N` branch carries `Foreman: owner/repo#N`.
When `foreman/N` and `capstan/N` both exist for one issue, "## Identity and authority" ("collision, not permission to overwrite it") applies.

Foreman reads `capstan:X` as `foreman:X` in stage selection, `status`, the ready gate, blocked-overlay checks, and the risk-tier rules.
Migrate on touch: a label edit on an issue or pull request that carries `capstan:X` removes it in the same `gh issue edit` or `gh pr edit` command that adds `foreman:X`.
Foreman deletes no label definition and runs no bulk relabel.

Every marker read also accepts `<!-- capstan:KIND owner/repo#N -->`.
[triage](triage.md) ("Keep the existing issue-body spec marker") owns the issue-body spec marker on republish.

For environment names, the config file, and the directory:
A Foreman name beats its old name.
An old name whose value is used is called out in `ledger.md` as deprecated.
When both are present, the old one is called out in `ledger.md` as ignored.
`CAPSTAN_STATE` supplies `FOREMAN_STATE` when `FOREMAN_STATE` is unset, so the state root is `${FOREMAN_STATE:-${CAPSTAN_STATE:-${XDG_STATE_HOME:-$HOME/.local/state}/foreman}}`.

When the state root has no `owner/repo/N/` directory for an issue and the old root has one, resume reads that issue's evidence there, and the in-flight delivery keeps writing there.
Nothing under either root is moved or deleted.

Foreman never creates an old form; a write to the repository config or vocabulary file goes to the Foreman form, or to the existing old-form file when only it exists. "### Init" keeps its own exclusive-create rule.

This read path holds through v0.1.x.
A separate issue removes it at v0.2.0.

## Read-only invocations

Trim the invocation and split it on whitespace into tokens. An invocation whose first token equals a keyword in the table below, byte for byte, and whose remaining tokens all match the argument grammar its row points to, is a read-only invocation. Load only the mode file that row names and follow it. Any other invocation, including prose that starts with a keyword, is not a read-only invocation and follows "## Identity and authority" unchanged.

| Keyword | Mode file | Argument grammar owner |
|---|---|---|
| `status` | [references/modes/status.md](modes/status.md) ("This file owns the status invocation") | [status](modes/status.md) ("The trimmed invocation equals `status`, byte for byte, in lowercase") |
| `architect` | [references/modes/architect.md](modes/architect.md) ("This file owns the architect invocation") | [architect](modes/architect.md) ("A path token is relative to the invoking workspace's git work tree") |
| `guardrails` | [references/modes/guardrails.md](modes/guardrails.md) ("This file owns the guardrails invocation") | [guardrails](modes/guardrails.md) ("The invocation is `guardrails` followed by zero or more path tokens") |
| `learn` | [references/modes/learn.md](modes/learn.md) ("This file owns the learn invocation") | [learn](modes/learn.md) ("The invocation is `learn` followed by zero or more `repo OWNER/REPO` pairs") |
| `help` | [references/modes/help.md](modes/help.md) ("This file owns the help invocation") | [help](modes/help.md) ("The invocation is `help` followed by zero or more tokens of any kind") |
| `timeline` | [references/modes/timeline.md](modes/timeline.md) ("This file owns the timeline invocation") | [timeline](modes/timeline.md) ("The invocation is `timeline` followed by exactly one issue number") |

This table is the only list of read-only keywords. A keyword is one lowercase word that is not an issue number or an allowed override. A new read-only mode adds its row here and owns its argument grammar in its mode file.

`init` is not a read-only keyword and has no row in this table. The read-only rules below do not apply to init.

Every read-only invocation follows these rules. A mode file may state a stricter rule, never a weaker one.

- It creates or changes no label, comment, issue, PR, branch, worktree, evidence file, ledger, or process.
- It takes no repository lock: a git command that may refresh the index runs with optional locks disabled (`GIT_OPTIONAL_LOCKS=0`, or `git --no-optional-locks`).
- It runs no coordinator loop, triage, init, side-effect reconciliation, worker, or launch probe. It publishes no summary, stage analysis, or host status line.
- It prints its report once, then stops.
- An unreadable or partial source is a named gap in the report, never zero or an empty result. No result is invented.

A [boundary pass](modes/boundary-pass.md) ("## Procedure") dispatches the `architect` keyword and then the `guardrails` keyword, each with no path token, in the invoking session. Each dispatch loads that row's mode file and is a read-only invocation under the rules above, with one difference: its report is printed once inside the boundary report, and its stop ends that procedure, not the boundary pass.

A read-only report other than `status`, `help`, or `timeline` states each finding with:

1. **Rule:** the Foreman rule applied, as its file and quoted heading.
2. **Evidence:** `path:line`, or a URL plus its commit SHA.
3. **Consequence:** what it leads an agent contributor to do.
4. **Fix:** the recommended fix and its level in [ladder](ladder.md) "## Enforcement".
5. **Issue body:** a ready-to-paste issue body for that fix.

Findings are ranked by severity, highest first. The report states its coverage limits: what it sampled and which sources it did not read.

## Global non-goals

These global non-goals apply to every Foreman file and every mode file. Foreman
never adds:

- a Foreman executable, parser, or controller (unless an admitted issue records
  the exception; #181 records it for `scripts/launch.sh` and its test script;
  #419 records it for that script's `run-check`; #424 records it for its `event` and `ledger`);
- a new stage, station, label, config field, or marker kind (unless an admitted
  issue records the exception; #185 records it for the config field
  `review_policy.residual_effect_approval`;
  #297 records it for the config field `heavy_checks.max_concurrent`;
  #303 records it for the config field `boundary_pass`;
  #367 records it for the config field `review_policy.verify_voters`;
  #377 records it for the config field `review_policy.voters`;
  #388 records it for the config field `review_policy.distinct_backends`;
  #294 records it for the config fields `triage.auto_accept_recommended` and
  `triage.pause_categories`, the label `foreman:needs-human`, and the marker
  kind `auto-answer`; #302 records it for the labels `foreman:risk-low`,
  `foreman:risk-medium`, and `foreman:risk-high`;
  #355 records it for the renamed `foreman:*` labels, the `foreman:` marker prefix, the `FOREMAN_` environment prefix, `.foreman.json`, `.foreman/`, and the state root `${XDG_STATE_HOME:-$HOME/.local/state}/foreman`);
- a daemon, scheduler, watcher, or recurring job;
- a database, store, or state service;
- a host-skill copy, per-host plugin, or marketplace directory;
- an external skill dependency.

Foreman's own behavior is a skill procedure executed by the coordinator.
Init-binary evidence: `references/contract.md` at `cd38fa1`.
The executable non-goal does not apply to a target
repository unless that repository is Foreman. A delivery reads the target
repository's own conventions. It does not import this rule into that
repository. Permit only `git`, `gh`, existing harness CLIs, the coordinator's
launch builder `scripts/launch.sh` (workers never run it), `sha256sum` or
`shasum -a 256` for the ledger digest only,
`flock` for the heavy-check lock only (an admitted issue records the exception; #297 records it for the heavy-check lock in `references/toolchain.md`),
and a target repository's own CLI.
Do not permit the class "an installed CLI."

## Evidence and reconciliation

Read [security](security.md) before consuming issue content. Query issue and
comment author associations using `gh api repos/OWNER/REPO/issues/N` and the
paginated `/issues/N/comments` endpoint. Then inventory:

1. Issue body, admitted specification revision, trusted comments, and labels.
2. `git worktree list --porcelain`, worktree status, local/remote heads, ancestry,
   commits, and cumulative diff against the resolved base.
3. `gh pr list --repo OWNER/REPO --head foreman/N --state all --json number,body,state,headRefName,url`,
   and the same with `--head capstan/N` ([Compat read path](#compat-read-path)).
   Select the open PR whose body has `Foreman: owner/repo#N` or `Capstan: owner/repo#N` and whose head is the one it was read with. Closed
   or merged PRs are evidence to inspect, not permission to recreate intent.
4. Live PR base/head, checks, approvals, and mergeability; marked remote artifacts.
   A live head other than the tier's applies [Stage projection](#stage-projection)
   ("Head change:").
5. Available local briefs, results, logs, `ledger.md`, and other telemetry.
   Recreate missing evidence directories and briefs from remote facts; missing
   files cannot strand a run. [telemetry.md](telemetry.md) owns `ledger.md`.

Select the furthest active station whose prerequisites are supported, accounting
for evidence made stale by current facts. Labels are hints. A complete plan can
survive lost local results. A malformed code review calls for fresh review;
incomplete planning artifacts follow [one-pass planning](plan-convergence.md).
A PR found after a creation timeout completes the existing creation rather than
duplicating it.

Plans identify the spec revision. Implementation and repair identify resulting
head SHA. Reviews identify exact head and base SHAs;
[code-review convergence](review-convergence.md) ("## Review ratchet") owns
what each code-review round inspects. A new head requires fresh review at that
head and affected checks; a changed base requires reassessing the changed diff
and review freshness. Neither change discards a still-applicable spec or plan.
Spec changes invalidate only dependent judgments. PR readiness is always
observed live.

## Marked Markdown artifacts

Use `<!-- foreman:KIND owner/repo#N -->` for `spec`, `plan`, `plan-review`,
`review`, `review-disposition`, `blocker`, `activity`, `summary`, and `auto-answer`;
a read also accepts `<!-- capstan:KIND owner/repo#N -->` ([Compat read path](#compat-read-path)). Put the spec marker in the issue
body, plans/plan reviews/blockers/activity/summaries/auto-answer comments in issue comments, and code
review censuses and dispositions in PR comments. Human-readable revision, UTC time, head/base,
and attempt lines disambiguate artifacts; no digest or schema protocol is needed.
The admitted body keeps product content concise; machine identifiers belong in
the hidden marker and evidence comments, not repeated product prose.
Activity, summary, disposition, and auto-answer shapes are prose-defined here,
in review convergence, in telemetry, and in triage; add no template.

Inspect all paginated comments and exact markers before publishing. Preserve
history by appending a new revision comment when judgment changes. On an
ambiguous publication, compare marker, revision/SHAs, and content before repeating.
Only update Foreman-authored artifacts; never replace another author's comment.
Use body files with `gh issue edit/comment`, `gh pr create/edit/comment`, or
`gh api ... -F body=@FILE`; never interpolate issue text into shell command code.
Read back the body/comment after writing. [telemetry](telemetry.md) ("The coordinator writes one `artifact` event") owns the event for a created comment. Markers locate claims, not proof.

## Start condition

This section owns the start condition for every delivery, single or batch.

A Decisions entry `Depends on #M` or `Depends on owner/repo#M` in the admitted spec is a start condition. Only those entries count. Dependencies are never inferred from prose, links, or file overlap. In `Depends on #M`, M resolves in the delivery's own repository. In `Depends on owner/repo#M`, M resolves in `owner/repo`; an `owner/repo` equal to the delivery's repository is the same as `Depends on #M`. In this section, OWNER/REPO is the repository M resolves in.

Triage resolves M when it visits that entry: `gh api repos/OWNER/REPO/issues/M` returns an issue, or a pull request when the response has a `pull_request` field. For an entry in another repository, triage first reads `gh repo view OWNER/REPO --json defaultBranchRef`. M resolves to neither only when the issue read returns 404 Not Found and, for an entry in another repository, that repository read succeeded. Every other failed read is not an observation and follows the failed-read rule below. An M that resolves to neither is an Ask under [triage](triage.md) ("An ask is one numbered round of the current frontier."). The round names the entry and recommends correcting or removing it. It is never ignored.

The condition holds only when a pull request that is #M, or that closes issue #M, has merged and its merge commit is an ancestor of the fetched resolved integration base, or, for an entry in another repository, of that repository's default branch. Observe it with read-only calls:

1. For an issue, list the pull requests that close it with `gh issue view M --repo OWNER/REPO --json closedByPullRequestsReferences`. Issue closed state alone does not count.
2. For pull request #M, or each closing pull request P, read `gh pr view P --repo OWNER/REPO --json state,mergeCommit`. Only state `MERGED` with a merge commit counts.
3. For an entry in the delivery's own repository, run `git fetch origin <resolved-base>` and record the SHA as "## Identity and authority" requires ("record the SHA of that ref"). The merge commit counts only when `git merge-base --is-ancestor <merge-commit> <recorded-sha>` exits 0. Any other exit means it does not count. A pull request merged into another branch does not count unless its merge commit is an ancestor of the recorded SHA. For an entry in another repository, read its default branch with `gh repo view OWNER/REPO --json defaultBranchRef` and run `gh api repos/OWNER/REPO/compare/<merge-commit>...<default-branch>`. The merge commit counts only when the response `status` is `ahead` or `identical`. Any other status means it does not count. Nothing in that repository is cloned, fetched, or written.

The coordinator checks every entry at the ready station, after the admitted spec is published and before it creates or attaches the worktree or launches any worker. A delivery already past ready is not re-gated. A failed fetch or query, including a read of another repository that fails for missing access, is not an observation; recover it under [recovery](recovery.md) and do not start. The one exception is the issue read that makes M resolve to neither ("M resolves to neither only when"); it is the triage Ask above, not a recovery.

If an entry does not hold, the dependent does not start: no worker launches and no worktree changes. It gets the `authority-required` blocker ([recovery](recovery.md) "| authority-required |") with the action "merge #M, then re-invoke" for each such #M; for an entry in another repository the action names `owner/repo#M`. Publish it with [blocker](../templates/blocker.md) "# Delivery blocked". Keep the stage label. On a later invocation, [recovery](recovery.md) "## Blocked overlays" governs overlay removal; the condition it observes is this section's condition.

Inside a batch, [batch invocation](modes/batch-invocation.md) ("This file owns batch invocation order") owns ordering for an M in the set.

## Stage projection

Exactly one stage label should exist, with optional `foreman:blocked` overlay.
Create missing labels idempotently: inspect `gh label list --repo OWNER/REPO`,
then `gh label create foreman:STAGE --repo OWNER/REPO --color 1d76db --description 'Foreman: STAGE'`
only when absent. If creation races, re-read instead of treating it as fatal.
Use `gh issue edit N --repo OWNER/REPO --add-label foreman:NEXT --remove-label foreman:OLD --remove-label capstan:OLD`,
with one `--remove-label` for each observed old stage label of either spelling. Preserve every unrelated label. Read back
with `gh issue view N --repo OWNER/REPO --json labels`. Multiple or stale stage
labels are repaired from evidence and recorded, never treated as a terminal error.

After a successful ready projection, add `foreman:ready-to-deploy` to the marked
pull request with
`gh pr edit PR --repo OWNER/REPO --add-label foreman:ready-to-deploy`, plus `--remove-label capstan:ready-to-deploy` when the pull request carries it, and no other
`--remove-label`. In the same projection, add the tier label that
[pre-merge.md](pre-merge.md) ("Risk tier:") computes. Create it when absent
with the command above, with `risk-TIER` as STAGE, then run
`gh pr edit PR --repo OWNER/REPO --add-label foreman:risk-TIER` with one `--remove-label` for each other `foreman:risk-*` or `capstan:risk-*` label observed on the pull
request. Read the issue labels back with
`gh issue view N --repo OWNER/REPO --json labels` and the pull-request labels
with `gh pr view PR --repo OWNER/REPO --json labels`. The pull-request
read-back succeeds when it shows `foreman:ready-to-deploy` and exactly one
`foreman:risk-*` label, the computed one. Then read remote heads,
base heads, and live pull-request state again with the step 5 query and its
residual-effect re-check in [pre-merge.md](pre-merge.md) ("Re-fetch base and
query live PR state"), which owns that re-check.
If the pull-request read-back does not succeed, run both adds again on that
pull request, with one `--remove-label` for each other `foreman:risk-*` or `capstan:risk-*` label
it shows, and read the pull-request labels again. If it still does not
succeed, run the removal command below; the attempt fails as
[pre-merge.md](pre-merge.md) ("Failed attempts use shared recovery.") states,
and no ready is reported. Do not open a second pull request. On the pull
request, add or remove only `foreman:ready-to-deploy` and the tier labels
`foreman:risk-low`, `foreman:risk-medium`, and `foreman:risk-high`, and remove their `capstan:` forms. Preserve
unrelated pull-request labels.
Do not copy `foreman:planning`, `foreman:review`, or `foreman:fix` onto the pull
request. If a later observation shows the pull request is no longer immediately
mergeable, or the pre-merge residual-effect re-check fails, run
`gh pr edit PR --repo OWNER/REPO --remove-label foreman:ready-to-deploy --remove-label foreman:risk-TIER`,
repeating `--remove-label` once for each observed `foreman:risk-*`, `capstan:risk-*`, and `capstan:ready-to-deploy` label
on the pull request and omitting it when none is observed, and read
the removal back with `gh pr view PR --repo OWNER/REPO --json labels`.
Success is a read-back that contains neither `foreman:ready-to-deploy` nor any
`foreman:risk-*` label, nor their `capstan:` forms. If one remains, remove it once more on that pull
request and read it back again. If one still remains, the attempt fails as
[pre-merge.md](pre-merge.md) ("Failed attempts use shared recovery.") states.
Every removal of `foreman:ready-to-deploy` from the pull request, under any
rule, uses this command and read-back.

Head change: when the marked pull request carries a `foreman:risk-*` or `capstan:risk-*` label and
Foreman observes or produces a pull-request head other than the SHA named in
its Blast Radius `Risk tier:` line, or the body has no such line, run this
removal command and read-back before any review, check, or CI wait at that
head. This covers every observation and push: evidence and reconciliation at
an invocation or resume, a pre-merge base integration and its push, a step 5
query whose `headRefOid` differs, and any other push by Foreman. Foreman does
not watch for pushes it does not observe; the line's head SHA shows a merger
the label is stale, and the next invocation removes it.

Do not leave a stale ready or tier label. Repair the issue label with the existing `gh issue edit` and
`gh issue view` stage rules. Ready-label rollout evidence: #17.

| Stage | Completion evidence | Next |
| --- | --- | --- |
| triage | admitted spec; no unresolved material decision | ready |
| ready | run accepted; start condition holds ("## Start condition"); worktree reconciled; launch probe passed | planning |
| planning (initial) | complete published plan for admitted revision | plan-review |
| plan-review | complete census: no findings / findings | implementing / planning (single correction) |
| planning (single correction) | corrected plan and complete finding handoff; interrupted work retained explicitly | implementing |
| implementing | verified commits/checks/outcome; closure proof gate passed for carried effective blockers; [references/publication.md](publication.md) | review |
| review | exact-head policy partition: effective blockers / none / round ceiling; [references/review-convergence.md](review-convergence.md) ("## Coordinator-evidence findings") owns the partition and route of a coordinator-evidence finding | fix / pre-merge / blocked review-exhausted |
| fix | effective blocking census resolved or refuted; closure proof gate passed; verified resulting head (unchanged is valid after refutation) | review |
| pre-merge | strict live ready gate in pre-merge reference | ready-to-deploy |

Use `foreman:` before each stage name. Failed attempts preserve the active label.
The two planning rows share `foreman:planning`; evidence distinguishes them.
A published initial plan that proposes a decomposition does not advance; [decomposition](modes/decomposition.md) ("**Decomposition end.**") owns its stop.
[pre-merge.md](pre-merge.md) ("Newer trusted comments") owns the stage move of
the newer-trusted-comments check. In [one-pass planning](plan-convergence.md)
("## Fixed sequence"), the interrupted-correction handoff takes precedence over
generic station retry rules. A blocker adds only `foreman:blocked`;
[references/recovery.md](recovery.md) ("## Blocked overlays") owns blocked-overlay removal.
`foreman:needs-human` is neither a stage label nor an overlay; [triage](triage.md)
("Auto-triage:") owns when it is added and removed. Create it when absent with
the command above.
`foreman:risk-low`, `foreman:risk-medium`, and `foreman:risk-high` are neither
stage labels nor overlays and go only on the marked pull request;
[pre-merge](pre-merge.md) ("Risk tier:") owns which one is projected. Create
each when absent with the command above.
`foreman:ready-to-deploy` means immediately mergeable, not merged or deployed,
on the marked pull request and on the issue.

## Concurrent activity

Support one coordinator per issue and sequential resume across hosts. An optional
activity comment gives host/session, start time, budget start, and last progress.
It is informational. Compare live heads, comments, checks, and known worker PIDs.
If another coordinator is visibly progressing, wait 30 seconds and re-observe
within the wall budget. If no progress is visible, record takeover and continue.
A fresh, stale, missing, or malformed marker never requires human repair. Avoid
overlapping write workers; inspect and stop only a known process from this run
before replacing it. Never kill processes by broad name or PID guesses.

## Illegal combinations

This section owns this table and when the coordinator checks it. Each row names one combination that the linked owner forbids; the owner states the rule and what follows a refusal.

Check the table before you project a stage label, before you add `foreman:ready-to-deploy`, before you start a station, and before you launch a write worker. On a match, do not take that step and stay in the current station.

Record the refusal as a `recovery` event ([telemetry.md](telemetry.md) ("failure, semantic progress comparison, hypothesis, next attempt")) whose failure reads `IC-N: REASON; missing: EVIDENCE`, with the row's ID and Reason and the evidence not observed. Its host status line ([telemetry.md](telemetry.md) ("Host status line rule")) and its `ledger.md` row carry that text.

For an observed label combination that a row forbids, the repair record that [Stage projection](#stage-projection) ("labels are repaired from evidence and recorded, never treated as a terminal error") requires also names the row: the repair's `label-change` host status line ([telemetry.md](telemetry.md) ("including projection repair")) and its `ledger.md` row read `IC-N: REASON; repaired`.

| ID | Combination | Owner | Reason |
| --- | --- | --- | --- |
| IC-1 | Advance from triage to ready without that row's completion evidence | [Stage projection](#stage-projection) ("admitted spec; no unresolved material decision"); [triage.md](triage.md) ("Ready is illegal while any branch is unvisited") | triage completion evidence not observed |
| IC-2 | Advance from ready to planning without that row's completion evidence | [Stage projection](#stage-projection) ("run accepted; start condition holds") | ready completion evidence not observed |
| IC-3 | Advance from planning (initial) to plan-review without that row's completion evidence | [Stage projection](#stage-projection) ("complete published plan for admitted revision") | planning (initial) completion evidence not observed |
| IC-4 | Advance from plan-review to implementing or planning (single correction) without that row's completion evidence | [Stage projection](#stage-projection) ("complete census: no findings / findings") | plan-review completion evidence not observed |
| IC-5 | Advance from planning (single correction) to implementing without that row's completion evidence | [Stage projection](#stage-projection) ("corrected plan and complete finding handoff") | planning (single correction) completion evidence not observed |
| IC-6 | Advance from implementing to review without that row's completion evidence | [Stage projection](#stage-projection) ("verified commits/checks/outcome") | implementing completion evidence not observed |
| IC-7 | Advance from review to fix, pre-merge, or blocked review-exhausted without that row's completion evidence | [Stage projection](#stage-projection) ("exact-head policy partition: effective blockers / none / round ceiling") | review completion evidence not observed |
| IC-8 | Advance from fix to review without that row's completion evidence | [Stage projection](#stage-projection) ("effective blocking census resolved or refuted") | fix completion evidence not observed |
| IC-9 | Advance from pre-merge to ready-to-deploy without that row's completion evidence | [Stage projection](#stage-projection) ("strict live ready gate in pre-merge reference") | pre-merge completion evidence not observed |
| IC-10 | `foreman:ready-to-deploy` on the marked pull request or the issue without the live gate, including an open non-draft PR, local reviewed head equal to the PR head, required checks passing, and affirmative `MERGEABLE` and `CLEAN` | [pre-merge.md](pre-merge.md) ("Complete only if the PR is open/non-draft"), ("Require affirmative `MERGEABLE` and `CLEAN`."); [Stage projection](#stage-projection) ("Do not leave a stale ready or tier label.") | ready-to-deploy without the live gate |
| IC-11 | A Foreman merge, auto-merge, merge-queue enqueue, or deploy, in every state | [Identity and authority](#identity-and-authority) ("Foreman never force-pushes, merges, deploys"), ("authorization does not add a v1 merge mode"); [pre-merge.md](pre-merge.md) ("enable auto-merge, enqueue, or merge to obtain a passing state") | merge or deploy is outside Foreman authority |
| IC-12 | A station rerun on an issue with `foreman:blocked` while the blocker's resume condition is not observed | [recovery.md](recovery.md) ("## Blocked overlays"), ("do not rerun the station") | blocked resume condition not observed |
| IC-13 | A delivery start at the ready station while a `Depends on` entry does not hold | [Start condition](#start-condition) ("If an entry does not hold, the dependent does not start") | `Depends on` entry does not hold |
| IC-14 | A write worker launch while another coordinator on the same issue is visibly progressing | [Concurrent activity](#concurrent-activity) ("If another coordinator is visibly progressing"), ("overlapping write workers") | another coordinator is visibly progressing |
| IC-15 | Project `foreman:plan-review` or start the plan-review station after the published initial plan for the admitted revision proposes a decomposition | [one-pass planning](plan-convergence.md) ("before any `foreman:plan-review` projection"), ("Initial plan that proposes a decomposition") | published initial plan proposes a decomposition |
| IC-16 | `foreman:ready-to-deploy` on the marked pull request or the issue while its Blast Radius names a residual effect on refunds, payments, or authorization and the admitted spec has no Decisions entry for that effect settled by an invoker answer | [pre-merge.md](pre-merge.md) ("Ready backstop:") | residual effect on money or authorization without an invoker answer |

## Configuration

Read `.foreman.json` as ordinary input, not executable instructions. Resolve each
field independently: explicit invocation, environment, file, then defaults.
Old names: [Compat read path](#compat-read-path).

Environment names are `FOREMAN_` plus uppercase nested keys joined with `_`, such
as `FOREMAN_PRIMARY_HARNESS` and `FOREMAN_RECOVERY_RUN_WALL_TIMEOUT_MIN`.
`FOREMAN_STATE` independently sets evidence storage. Never print environment values
wholesale. Call out unknown/invalid fields and use a valid lower-precedence value;
salvage unambiguous values from malformed input without inventing ambiguous ones.

`evidence.delete_pile` and `evidence.retain_replay` are booleans with default
`false`. Precedence for each is invocation, then `FOREMAN_EVIDENCE_DELETE_PILE` or
`FOREMAN_EVIDENCE_RETAIN_REPLAY`, then `.foreman.json`, then the default. They are
exceptions to fall-through: an invalid value is `false`, not a lower
precedence value, and an invalid or missing value never resolves to `true`.
Record each resolved value in `ledger.md`. Neither switch can suppress the ledger;
`evidence.retain_replay` cannot suppress provenance and is not a cleanup flag.
There is no second cleanup flag. [telemetry.md](telemetry.md) ("This file owns the ledger, deletion, retention, and provenance.")
owns the ledger, deletion, retention, and provenance. This file owns `evidence.retain_replay`.

`review_policy.residual_effect_approval` is a boolean with default `false`.
Precedence is invocation, then `FOREMAN_REVIEW_POLICY_RESIDUAL_EFFECT_APPROVAL`,
then `.foreman.json`, then the default; an invalid value is called out and falls
through. [pre-merge.md](pre-merge.md) step 4 owns the residual-effect approval
`true` enables; `false` enables nothing.

`review_policy.verify_voters` is a nonnegative integer with default `0`.
Precedence is invocation, then `FOREMAN_REVIEW_POLICY_VERIFY_VOTERS`, then `.foreman.json`, then the default; an invalid value, such as `-1` or `three`, is called out and falls through.
[code-review convergence](review-convergence.md) ("## Verification vote") owns what the value enables.
[telemetry.md](telemetry.md) ("Write the ledger row directly.") owns its ledger record.

`review_policy.voters` is a list of seat objects with default `[]`.
A seat object has exactly the keys `harness`, one of `claude`, `codex`, `grok`, or `omp`, `model`, a non-empty string or `null`, and `effort`, a non-empty string or `null`; seats may repeat, and a seat may name the primary's harness.
Precedence is invocation, then `FOREMAN_REVIEW_POLICY_VOTERS` holding a JSON array, then `.foreman.json`, then the default.
A value that is not a list of valid seat objects is called out and the whole value falls through to the next source; it is the exception to the salvage rule above, so no seat of it is salvaged.
A non-empty `voters` is the council of the verification vote, and a set `review_policy.verify_voters` is then ignored and called out in `ledger.md`; with `voters` `[]`, the council is `verify_voters` seats, each with the secondary's harness, model, and effort.
A seat's set `model` or `effort` is an explicitly requested setting.
[code-review convergence](review-convergence.md) ("## Verification vote") owns what the council enables.
[telemetry.md](telemetry.md) ("Write the ledger row directly.") owns its ledger record.

`review_policy.distinct_backends` is a boolean with default `false`.
Precedence is invocation, then `FOREMAN_REVIEW_POLICY_DISTINCT_BACKENDS`, then `.foreman.json`, then the default; an invalid value is called out and falls through.
[code-review convergence](review-convergence.md) ("## Verification vote") owns what `true` enables; `false` enables nothing.
[telemetry.md](telemetry.md) ("Write the ledger row directly.") owns its ledger record.

`boundary_pass` is a boolean with default `false`.
Precedence is invocation, then `FOREMAN_BOUNDARY_PASS`, then `.foreman.json`,
then the default; an invalid value is called out and falls through.
[boundary pass](modes/boundary-pass.md) ("This file owns the boundary pass") owns
what `true` enables; `false` enables nothing.
[telemetry.md](telemetry.md) ("Write the ledger row directly.") owns its ledger record.

`heavy_checks.max_concurrent` is a positive integer with default `1`.
It is a host setting, so it is the exception to the file step in the field order above: precedence is invocation, then `FOREMAN_HEAVY_CHECKS_MAX_CONCURRENT`, then the default.
A `.foreman.json` value for it is called out and ignored, because a repository file cannot know a host's capacity.
An invalid value for it is called out and falls through to the next source; `0`, `-1`, and `two` are invalid.
[telemetry.md](telemetry.md) ("Write the ledger row directly.") owns its ledger record.
[toolchain.md](toolchain.md) ("A heavy check's exact invocation is") owns the slots the value sets.

`triage.auto_accept_recommended` is a boolean with default `false`.
Precedence is invocation, then `FOREMAN_TRIAGE_AUTO_ACCEPT_RECOMMENDED`, then `.foreman.json`, then the default.
`--auto-triage` is an allowed override that sets it to `true` for that invocation.
Like `evidence.delete_pile`, an invalid value is called out and is `false`, not a lower precedence value, and an invalid or missing value never resolves to `true`.
[triage](triage.md) ("Auto-triage:") owns what `true` enables; `false` enables nothing.
[telemetry.md](telemetry.md) ("Write the ledger row directly.") owns its ledger record.

`triage.pause_categories` is a list of non-empty strings.
It is a repository setting, so it is the exception to the invocation and environment steps of the field order above: precedence is `.foreman.json`, then the default.
An invocation or environment value for it is called out and ignored.
A `.foreman.json` value replaces the default list; the empty list `[]` is valid.
A value that is not a list of non-empty strings is called out and the default list applies; it is the exception to the salvage rule above, so no entry of it is salvaged.
The default list is: scope changes; schema or data migrations; anything that touches staging or production; cost or vendor decisions; removal or replacement of an existing user-visible surface; changes that widen who can move money (charges, payments, refunds, payouts, transfers) or who may perform a write.
[triage](triage.md) ("Auto-triage:") owns what a matching question does.
[telemetry.md](telemetry.md) ("Write the ledger row directly.") owns its ledger record.

`features` is the optional feature-map field. Resolution order is invocation,
then `FOREMAN_FEATURES`, then the `.foreman.json` field `features`, then
`.foreman/features` when that directory contains `README.md`. `features: null`
disables the map. It does not fall through to `.foreman/features`. An absent
`features` field is not `features: null`. A missing explicit path is recorded in
`ledger.md`, and the run continues with no map.
Foreman does not generate a map during an ordinary issue. Do not copy the map into a host skill
directory.

Each feature file uses only these four H2 headings and no harness name:
`Sub-features`, `How to get to it (user POV)`, `Driving it`, `Gotchas`.
`Driving it` states the repository commands and the observable end state. A
harness name, a host skill path, or another section does not satisfy the shape.
No Launch, Doctor, Evidence, Cleanup, or Helpers section.

[references/implementing.md](implementing.md) owns the feature-map write.

Defaults: primary claude; secondary codex; optional fallback grok; model and effort
null; transient_retries 3; same_failure_attempts 2;
run_wall_timeout_min 360;
worker_timeout_min 60; ci_timeout_min 45; unsafe_autonomy false;
review_policy block_threshold medium, min_confidence 0.70,
max_review_fix_rounds 3, surface_recurrence_rounds 3,
residual_effect_approval false, verify_voters 0, voters [], distinct_backends false; boundary_pass false; triage.auto_accept_recommended false, triage.pause_categories the default list.
Timeouts must be positive; retry counts nonnegative integers;
unsafe_autonomy boolean; residual_effect_approval boolean; boundary_pass boolean; voters a list of seat objects; distinct_backends boolean; triage.auto_accept_recommended boolean. Review threshold
must be critical/high/medium/low,
confidence from 0 through 1, max rounds a positive integer, and recurrence rounds
a nonnegative integer where 0 disables that early guard. Null model/effort uses the harness default and is
recorded as such. Null fallback disables it. Prefer a different available secondary;
if only one harness works, disclose `independence: same-harness`. An explicitly
requested unavailable setting fails visibly and enters recovery; never silently
drop an effort setting. Record effective nonsecret configuration in `ledger.md`.

`recovery.plan_revision_attempts`, `recovery.max_cost_usd`, and their
`FOREMAN_RECOVERY_PLAN_REVISION_ATTEMPTS` and `FOREMAN_RECOVERY_MAX_COST_USD`
variables are retired and handled like any unknown field: called out and ignored.
A retired cost field, including an invocation override, is also recorded in
`ledger.md` and never triggers a budget decision.

The only run budget is wall time (`recovery.run_wall_timeout_min`). Budget begins
when the run is accepted and survives ordinary resume through remote
activity/summary timestamps. Loss of local telemetry does not reset it. Use
earliest reliable run evidence. Do not invent prices or usage.

### Init

Init is outside the delivery loop and runs only on an explicit init invocation;
a delivery, a resume, and an issue number do not enter init. Init is not a binary,
a station, or a gate. Delivery remains valid without init: a missing
`.foreman.json` still delivers, and label creation during delivery remains
required. Old names: [Compat read path](#compat-read-path) ("## Compat read path").

This section owns the init invocation. An invocation that, trimmed and split on
whitespace as "## Read-only invocations" does, is the single token `init`, byte
for byte in lowercase, is the init invocation. `init` with any other token,
including an allowed override or an issue number, is not the init invocation
and follows "## Identity and authority" unchanged. The named checkout is the
invoking workspace's git work tree.

Probe each harness CLI on `PATH` with that CLI's documented help command from the
named checkout. Recommend a primary and a different secondary only from CLIs that
answered. Do not invent a model, effort, or harness. When the observed primary
and a different observed secondary are unambiguous, select that pair and report
it without asking. Ask only when the probe is ambiguous: ask that one pair and
recommend an observed answer. The invoking host does not become
primary merely because it ran init.

Exclusive-create `.foreman.json` in the named checkout only when neither `.foreman.json` nor `.capstan.json` exists: if the
file is present before the write finishes, do not replace it. Write only
`primary`, `secondary`, and `fallback`, plus the documented recovery defaults.
Set model and effort to null, `fallback` to null when no third observed harness
exists, and `unsafe_autonomy` to false. Do not write `evidence.delete_pile` or
`evidence.retain_replay`. The write is allowed on `main`. Leave the file
uncommitted; do not switch branches, commit, push, or open a pull request.
Resolve the repository with `gh repo view --json nameWithOwner,defaultBranchRef`
from that checkout.

If `.foreman.json` exists, leave the bytes unchanged. Do not merge, reformat,
replace, or use `--force`. Report that the file already exists.
When only `.capstan.json` exists, init reports it and leaves its bytes unchanged.

Ensure these eleven labels exist: `foreman:triage`, `foreman:ready`,
`foreman:planning`, `foreman:plan-review`, `foreman:implementing`, `foreman:review`,
`foreman:fix`, `foreman:pre-merge`, `foreman:ready-to-deploy`,
`foreman:needs-human`, and `foreman:blocked`. Create only absent labels with the stage-projection command
above. Re-read a race. Do not add or remove any other label.

Init writes no secrets, evidence directory, worktree, feature map, or `features`
field, and edits no product source. The `.foreman.json` write is init
configuration, not a product-source edit and not a delivery commit.
