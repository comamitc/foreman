# Evidence, not control state

At the contract's delivery evidence root, create owner-only `briefs/`, `results/`,
`workers/`, `checks/`, and `events.jsonl`. Create `events.jsonl` at run acceptance of every delivery run, single or batch, including a resume, and append each event when its trigger occurs. A resumed run appends to it. If it was lost, recreate it and record a `telemetry-gap`. A read-only invocation and init are not runs and write no `events.jsonl`. Always write `ledger.md` at
run acceptance and rewrite it at each station end, an interrupted or failed
attempt, a blocker publication, a question delivery outcome, a cancellation, review exhaustion, and
ready-to-deploy, whether or not deletion is enabled. `run.md` is not a second source of
truth. Give attempts unique
human-readable filenames, for example `planning-20260921T120000Z-1.md`. On resume,
append rather than overwrite surviving attempts. Follow security before capture.

Write the ledger row directly. The script writes only the `## Attempts` section. Record delivery
identity, spec revision,
whether the invocation carried `--unattended`,
effective nonsecret configuration with the source of `heavy_checks.max_concurrent`
and the resolved `boundary_pass` with its source,
the resolved `review_policy.verify_voters` with its source,
the resolved `review_policy.voters` with its source, its seats, the number of seats, and the number of distinct harness and model pairs, where a `null` model counts as one value, for each seat, by its seat index, its requested model, its reported model, and its routed backend with that backend's source or `unknown`, as three separate values, where a seat's reported model and routed backend are those of its latest voter attempt or `unknown` before one, and for each voter attempt, with that attempt's seat index, its requested model, its reported model, and its routed backend with that backend's source or `unknown`, as three separate values, and a set `review_policy.verify_voters` that a non-empty `voters` overrides, as ignored, by name and source,
the resolved `review_policy.distinct_backends` with its source,
the resolved `triage.auto_accept_recommended` with its source and the resolved `triage.pause_categories` with its source,
each ignored unknown or retired configuration field or ignored file, environment, or invocation value by name and source (file, environment, or
invocation override) apart from effective configuration and without its value,
each old name whose value was used, as deprecated, and each old name ignored because its Foreman name is present, as ignored ([contract](contract.md) ("## Compat read path")), by name and source and without its value,
budget start, the
resolved deletion switch, and
the attempt table ("## Attempts"). At each risk tier
computation in [pre-merge.md](pre-merge.md) ("Risk tier:"), record in
`ledger.md` the tier, its basis, and the head SHA; a later computation adds a
record.

Also record safety mode, worker sessions, checks and exit
results, head before/after, finding census, recovery hypotheses, label changes,
and evidence paths/remote URLs. [harnesses/shared.md](harnesses/shared.md) owns the probe. A field the harness did not report is `unknown`,
not zero and not an estimate. Do not name a host path.

After its first observed unlocked run, write one line for each heavy check that ran unlocked: ``- unlocked CHECK: ran unlocked because `flock` is not on `PATH` ``. CHECK is the declared invocation. An observed run is that check's entry under a captured result's `## Checks`, or the coordinator's own run. A heavy check the stop skipped writes no line.

Foreman captures no cost. Record no spent, reported, or estimated cost figure or price in `ledger.md`, the summary, a host status line, or a benchmark or improvement comparison, even when the harness reports one.

For planning, record the initial plan, single review, correction launch/outcome,
and full finding handoff into implementing. Record any operator-authorized reopening
with its changed scope/architecture, not a reset caused by technical feedback.
For implementing/fix attempts carrying effective blocking findings, record each closure
gate row's reviewed head, red/green commands and outcomes, bite method, coordinator
verification, and any proxy/incomplete reason that kept the station open.
A closure-gate check outcome is a ledger row before the next review and before
publication: exact head, command, exit, and pass or fail. A proof script path
may be named. The script body is not the record.

Publish these with marked plan/review/activity artifacts for reconstruction after
local loss. Finding censuses retain origin links and separate verified closure,
unresolved/reopened, and genuinely new findings; counts alone are not progress.

## Attempts

This file owns the attempt table. The attempt table has these columns, in this order:

`| Stage | Attempt | Start | End | Worker | Coord | Harness | Tokens |`

`scripts/launch.sh ledger --events FILE --ledger FILE [--version HARNESS=VERSION]...` builds the `## Attempts` section of `ledger.md` from `events.jsonl` and the worker captures: the table, its Total row, the date line, and one usage note per attempt. The coordinator runs it as part of every write of `ledger.md`, a stop at triage with only a question included, passes the version of each harness it launched, and never types or edits that section. The section ends at the first line that is not one of these, and everything else in the file stays as it is. Values the ledger already holds outlive a lost capture. When it exits other than 0 the ledger is unchanged and its message names why. For an attempt the event log no longer holds, append that attempt's events with the values the ledger shows, else `unknown`, with `--time` for each station bound, leaving out a station event whose time is `unknown`, and run it again. A ledger whose table has no `## Attempts` heading gets that heading above the table first. Once `events.jsonl` is deleted the section is final. Each malformed event line it names is one `telemetry-gap`.

- Stage: the stage name from the [contract](contract.md) stage table ("Stage projection"), without `foreman:`. Both planning rows of the stage table are `planning`.
- Attempt: `N` for station attempt N; `rR · N` for review and fix round R, attempt N; `rR · N · vote V` for voter V of the census that review attempt `rR · N` returned, at the station `review`, where V counts that census's voter launches from 1 and a replacement voter takes the next V; `probe read` or `probe write` for a launch probe, followed by ` N` when N > 1, at the station where the probe ran; `correction` for the single planning correction; in pre-merge, `N`, `CI wait N`, and `repair N`. N and R count from 1. A name is used once at a station: a relaunch, a resume, a repeated probe, or a later pre-merge attempt takes the next number, so a delivery's CI waits are `CI wait 1`, `CI wait 2`, and so on.
- Start, End: UTC. The station's start and end as the coordinator observed them, else the worker's process start and exit. A cell carries its date when that date differs from the date of the known cell before it. Reconstruct each time cell as a UTC instant from its own date, else from the current date in table order, which starts as the date line's date. A ledger written before this table shape keeps its full-instant time cells, and is not rewritten.
- Worker: process exit minus process start. `—` with no worker process.
- Coord: End minus Start minus Worker, and in a pre-merge `N` row also minus its `CI wait` and `repair` rows. `not timed` when the coordinator did not observe both bounds.
- Harness: the harness, and the model it reported, else the requested one. `coordinator` with no worker.
- Tokens: every token the harness reported, cached reads included, each counted once. It is a volume measure of the usage workers reported. It is not spend, not a cache-efficiency score, and not proof of equivalent resource use across models or harnesses. When coordinator usage is unavailable, do not describe the Total as complete end-to-end usage. A low cache-read share alone is not evidence of cache invalidation.
- Total: from spec admission, which is the end of the triage attempt before `ready` first starts, to the ready-label read-back or the review-exhaustion decision, and before either, to the latest End. Worker, Coord and Tokens are sums. End-to-end on the date line is the same span. It also covers time between rows, so it can exceed Worker plus Coord, and none of the three substitutes for another.

`unknown` is a value that was not observed. It is never zero or an estimate, and a total that sums one is `unknown`.

The ledger notes keep the raw usage. They use the harness's own names and values. The note of a failed attempt holds its exit and the `failure` of that attempt's `recovery` event. The summary's ordinary narrative and the final message do not copy them.

A pre-merge `N` row spans the station attempt. A `CI wait N` row runs from the first observation with a required check pending to the settled `check` event, and comes from that wait's `tool-call` event. A `repair N` row is the in-diff repair worker ([pre-merge](pre-merge.md)).

## Events

Use these event kinds when their trigger occurs. The last column is the kind's fields; one in parentheses is optional.

| Kind | Trigger | Fields |
| --- | --- | --- |
| run-start / run-resume | accepted invocation or reconstructed continuation | `spec_revision`, `budget_start` |
| station-start | station attempt begins | none |
| station-end | station attempt's completion criterion verified, or the attempt ended without it | `outcome` |
| worker-start | each worker attempt, including corrective attempts | `harness`, `model`, `process_start`, `brief`, (`effort`, `capture`) |
| worker-end | that worker's process exits | `harness`, `model`, `process_start`, `process_exit`, `exit`, `result`, (`effort`, `capture`, `tokens`, `usage`) |
| check | each declared check outcome, coordinator-run or worker-reported | `command`, `head`, `start`, `end`, `exit`, `source`: `coordinator` or `worker` |
| finding-census | plan/code review verdict; policy; blocking/advisory partition at revision/SHAs | `verdict`, `round`, `blocking`, `advisory`, `head` |
| recovery | failure, semantic progress comparison, hypothesis, next attempt | `failure`, `hypothesis`, `next` |
| label-change | observed before/after labels, including projection repair | `before`, `after`: every label of the issue or pull request then, separated by commas |
| blocker / unblock | typed capability or review exhaustion, and observed resume condition | `reason`, `condition` |
| telemetry-gap | missing, malformed, or failed evidence capture | `what`, `error` (redacted) |
| run-end | ready, blocked handoff, cancellation, or decomposition end | `outcome` |
| tool-call | a coordinator worker process, check command, or wait ends; a worker tool call completes | `tool`: `worker`, `check`, or `wait`; `command` or a label; `start`, `end`; and `exit`, or for a wait `outcome`: `settled`, `exited`, `timeout`, or `interrupted` |
| question | each numbered question of an Ask round | `round`, `number`, `text`, `blocker_url` |
| answer | each answer observed | `round`, `number`, `answer_url`, `source`: `comment`, `relay`, or `auto-accepted` |
| question-delivery | each delivery outcome of a question | `round`, `number`, `outcome`: `presented`, `failed`, `handed-off`, or `not-attempted`, and `evidence` |
| artifact | the coordinator creates a branch, worktree, pull request, marked comment, or report | `type`, `ref` |

Every event line is one JSON object with `time`, `kind`, `delivery`, `station`, `attempt`, and its kind's fields. `time` is UTC `YYYY-MM-DDTHH:MM:SS[.ffffff]Z`; `attempt` is the Attempt cell, or `—` outside an attempt. A `check` or `tool-call` line also has `duration_s`, and a `tool-call` line `source`: `coordinator` or `worker`; the script adds both, so do not pass them. A worker's line has the tool's name as `tool`, its `id`, and `error` or `exit` as the harness reported it, and no `command`.

The coordinator writes each of its own lines with `scripts/launch.sh event --events FILE --delivery OWNER/REPO#N --station S --attempt A --kind K NAME=VALUE...`, and never types a JSON line. Pass `unknown` for a value that was not observed, and `--time` when the event's time is not now. Pass a value that holds issue, comment, check-output, or worker text with `--file NAME=PATH`, redacted, never inside a shell command. `model` is the requested model. A failed worker attempt, a probe included, has a `recovery` event at that attempt's station and attempt; the ledger marks a failed probe from it. The `label-change` that adds `foreman:ready-to-deploy` ends the Total. A blocker for review exhaustion has a `reason` that starts with `review-exhausted`. When `event` exits 2, correct the call; when it exits 1, the append failed.

Three writers need no `event` call:
- The run script that [harnesses/shared.md](harnesses/shared.md) ("A run script that `scripts/launch.sh write` writes takes `--capture DIR`") describes writes its worker's `worker-start`, `worker-end` and coordinator `tool-call` events, and appends each worker `tool-call` line when that call completes, during the worker run. The coordinator does not read those lines during the run. A worker call's `start` and `end` are the arrival times of its start and end records in the capture's stream. At worker-end, a `telemetry-error` file in the capture becomes one `telemetry-gap` that cites it. When the run script ended without its `worker-end`, for example after a stop or a timeout, the coordinator writes the missing worker and `tool-call` events, with the exit it observed.
- The coordinator runs each such check with `scripts/launch.sh run-check`: a check it starts that gets a `check` event. That writes the check's `check` and `tool-call` events when the check exits, and exits with its status. `--command` is the exact invocation, never issue or comment text, and `--dir` is the directory it runs in. A `telemetry failed` line on its stderr is one `telemetry-gap`. To stop such a check early, the coordinator sends `run-check` TERM and waits for it to exit; KILL leaves the check running. Its `head` is `"unknown"` when the commit moved during the check.
- `ledger` computes every duration and total.

A Grok or Oh My Pi worker runs on a prose recipe, so the coordinator writes its worker and `tool-call` events, with the process start and exit of the supervisor record. When that record is gone they are `unknown`, and the summary names the gap. Its `tokens` is the harness's own reported total when it reports one, otherwise the sum of the fields whose documented meanings do not overlap, and `unknown` when the overlap cannot be settled. Do not add a session total and the turn totals inside it. Its `usage` is the reported fields as `field=value`. Its tool-call durations are `unknown`, recorded as one `telemetry-gap` per attempt.

Every declared check, coordinator-run or worker-reported, gets a `check` event. The coordinator writes the events of a check it did not start, of a silent-check wait, and of a CI wait. Each wait (a worker wait on a prose recipe, a silent-check wait, or a CI wait) gets a coordinator `tool-call` event when it ends; a CI wait's attempt is `CI wait N`. A worker-reported check's `command`, `head`, and `exit` come from the result's `## Checks`; a field the worker omitted is `unknown`. For its times, pass `--capture DIR`, the worker's capture, in place of `start` and `end`, and `--log LOG` when the result gives that run's log path; the script takes them from the one shell call that ran that command, either exactly or with the shell wrapper Codex records, and with or without the check-log redirect that [templates/brief.md](../templates/brief.md) ("followed by ` > LOG 2>&1`") owns, else `unknown`. An accepted same-head check record ([harnesses/shared.md](harnesses/shared.md) ("The coordinator accepts a same-head check record")) gets its `check` event with `source` `worker`, and no coordinator `check` or `tool-call` event.

Every Ask round a delivery run asks on its issue writes `question` and `answer` events in that delivery's `events.jsonl`, whichever step asks it. Each numbered question of a question blocker writes one `question` event after the blocker reads back. Each question a round auto-accepts writes one after its `auto-answer` comment reads back, with `blocker_url` `none`. `round` and `number` are the values the published comment names, which [triage](triage.md) ("A published round's number counts from 1") owns, and `text` is the question as published. Each answer observed writes one `answer` event with that question's `round` and `number`: `source` is `comment` for a qualifying comment, `relay` for a relay comment, and `auto-accepted` for an auto-accepted question, whose `answer_url` is its `auto-answer` comment URL. A later answer to a question, with its own URL, writes its own `answer` event. A stale answer ([recovery](recovery.md) ("A stale answer is")) writes none. An `answer` event holds no comment text. An `answer` event is written before the ledger records that answer. `event` writes nothing for a repeated observation: an `answer` line with the same `round`, `number`, and `answer_url`. When it fails, the gap rule below applies, the ledger still records the answer, and the next observation appends it. In a recreated `events.jsonl` no earlier line exists: the next observation of each answer writes it once, nothing reconstructs an answer not observed again, and the `telemetry-gap` that recreation records names the loss. A round with no active delivery run, such as the [boundary pass](modes/boundary-pass.md) ("**Ask round.**") round, writes neither event, and that absence is not a `telemetry-gap`.

Every delivered question writes one `question-delivery` event per run when [triage](triage.md) ("Question delivery:") settles its outcome, with the `round` and `number` of its `question` event, or, for a round that "Failed read-back:" leaves unpublished, of its unpublished question, and one `ledger.md` line `Delivery: QUESTION_ID OUTCOME — EVIDENCE`. `evidence` is the tool name and its result status, with the redacted error on `failed`, or the reason on `handed-off` and `not-attempted`; it holds no answer text. The delivery outcome is apart from the blocked state: no outcome adds or removes a label. An auto-accepted question and a round with no active delivery run write no `question-delivery` event. A run that wrote no outcome for a question it held unanswered ended before one, which nothing reconstructs. A cycle round writes these events in each linked delivery's own `events.jsonl`, under that delivery's `round` and `number`: one `question` event for each question of its blocker, one `question-delivery` event with the outcome of the one presentation and `evidence` that names the canonical ID, and one `answer` event with the one answer URL.

The coordinator writes one `artifact` event after it observes each branch, worktree, pull request, marked comment, or report it creates. `type` is `branch`, `worktree`, `pull-request`, `report`, or, for a marked comment, its KIND from [contract](contract.md) ("## Marked Markdown artifacts"). `ref` is the artifact's name or URL. A first push that creates a remote branch is its own `branch` event, with `ref` `REMOTE/BRANCH`. An artifact found rather than created, and an edit of an existing comment, write none. An artifact created after [end of run](end-of-run.md) ("Event cutoff:") applies follows that cutoff, so the marked summary writes no `artifact` event, and the [boundary report](modes/boundary-pass.md) ("Print the boundary report once, as one block after the final message.") writes none.

No validator, parser, helper, or event is needed to choose a station. A failed append or a malformed event is
a telemetry gap under the gap rule below. A remote comment may still publish the
gap. Continue.

[end-of-run.md](end-of-run.md) ("this end-of-run order:") owns the end-of-run order.

Host status line rule: while a run is active, the coordinator posts one line in
the invoking host session when an event-table event occurs. Shape:
`foreman OWNER/REPO#N · STATION · EVENT: FACT`, for example
`foreman owner/repo#N · review · finding-census round 1: 2 blocking, 3 advisory → fix`.
FACT is one observed value from that event's evidence. A value not observed is
`unknown`. No estimates. A blocker line or a typed human decision line ends with
what the operator must do. This rule (#134) narrows #34 decision 3. A `tool-call` event posts no host status line.

Supervision observations follow the same rule: a running worker, a silent-check
wait, and the pre-merge CI wait. An observation posts a line only when it
changes something the line reports. For a worker, that is a new worktree head,
a new commit, or the result file appearing. The line gives elapsed time,
worktree head, new commits since the last line, and whether the result file
exists, for example
`foreman owner/repo#N · implementing · observation: 19m elapsed, head 1a2b3c4, 1 new commit, result absent`.
For a silent-check or CI wait, a snapshot is an observation while the silent
check still runs or a required CI check is still pending. The first snapshot
and each changed check state post an observation line with elapsed time, the
head, and the observed states. The settled outcome is the `check` event: the
silent check exits, or no required CI check is pending. It posts the `check`
line only, not an observation line. A change that is itself an event-table
event posts that event's line only. An unchanged observation posts nothing.
Lines come from observations the coordinator already makes, not from a new
timer. This rule adds no Foreman number or timeout. Workers do
not post status lines.

Same-figures rule: copy the published summary's figures. Do not recompute.
`unknown` stays `unknown`.

Gap rule: a failed event append, a malformed event, a missed status line, a
missed host message, and a write-station commit whose Foreman trailer is missing
or differs from its expected value ([references/harnesses/shared.md](harnesses/shared.md)
("reads back the Foreman trailers") owns the readback) are each a `telemetry-gap`. Record it in `ledger.md` before
the end-of-run order; after that, per its event cutoff. None of these gaps, nor
a gap in the attempt table, blocks a station or a label projection, skips the
GitHub summary, or withholds ready-to-deploy.

## Earlier deliveries and recurrence

This section owns earlier deliveries, their mistake and friction kinds, classes, the recurrence comparison, and the `Recurrence:` line.

Earlier deliveries are this repository's issues whose body carries the marked `spec`, `<!-- foreman:spec owner/repo#N -->` or `<!-- capstan:spec owner/repo#N -->`. List open and closed issues with `gh`, every page, and keep those whose body contains the exact spec marker; do not rely on search to find the marker. Each earlier delivery is read in two kinds:

- Mistakes: actionable findings in marked `plan-review` comments and marked `review` censuses, fix rounds in the attempt table, reverts of a delivery's commits on the integration base, and PR review comments from trusted authors under [security](security.md).
- Friction: (1) pack gaps naming the same file or fact a worker could not reach; (2) repeated permission denials for the same command; (3) read stations hitting their operation ceiling; (4) recovery attempts; (5) evidence checks reported defective. Read them from the `ledger.md` each marked summary publishes verbatim, the local `ledger.md` when its evidence root survives, and the marked station artifacts.

A class is a group of occurrences of one kind that name the same defect. Finding categories are free text: group findings by the defect class they name, whatever the wording; exact category matching is not required. A class counts once it occurred in two or more deliveries, and it cites every occurrence by issue, census, or ledger URL. A source an earlier delivery does not retain is a named limitation, not zero.

The recurrence comparison is in [end-of-run.md](end-of-run.md) ("Recurrence comparison.").

## Ledger, pile, and deletion

This file owns the ledger, deletion, retention, and provenance. [contract.md](contract.md) owns
resolution of `evidence.delete_pile` and owns `evidence.retain_replay`.

`ledger.md` is the retained local record of totals and check outcomes. No switch
suppresses it. The attempt-table field rules above are the ledger row.

This file owns the acceptance ledger row. Other files name this owner. Other
files do not restate the row fields. The row is a ledger row in `ledger.md`.
Always write the row. No switch suppresses the row. Do not add a retention
flag.

The row keeps the criterion identity tied to the spec revision. The row states
`verified`, `unresolved`, or `not-applicable`. The row states the evidence
command or artifact, the applicable head, and the verifier. `not-applicable`
requires a reason. The row joins finding obligations and closure proofs. The
row does not copy the full narrative. The row does not reset review budgets.

Documentation evidence starts with `added`, `updated`, `intentionally unchanged`,
or `unverified`, then the canonical path. Missing, contradictory, or unresolved
evidence stays `unverified`. `unverified` uses row state `unresolved`. The other
three use `verified` only after the named check passes. `intentionally unchanged`
is not `not-applicable`. A result word cannot replace the row.

This file owns the policy row. A policy row is a ledger row in `ledger.md` for
each repository-instruction sentence quoted under `## Rules that apply`, or on a
compact `Rule:` line, in any pack of the delivery. The row is keyed by the
quoted `path:line` at the resolved base SHA. The row states applicability,
`applies` or `not-applicable` with a reason; how the rule was satisfied; the
evidence command, artifact, or review-census entry and the head it applies to;
and `verified`, `unresolved`, or `not-applicable`. Foreman's own policy text in
a pack gets no row. A rule is mandatory when its quoted sentence contains
`must`, `must not`, `shall`, `required`, `never`, `do not`, or `don't`, case-insensitive, as whole words.
The lifecycle paragraph that follows applies to policy rows; for a policy row,
planning also maps applicability.

Planning maps intended checks. Implementation records observed evidence. Review
independently assesses required claims. A planned check is not a passed check.
A changed spec or a changed head invalidates the affected claims. Contradictory
evidence stays `unresolved`. Process exit and result headings cannot certify
correctness.

A structured export is not station-selection authority. This rule is
coordinator-enforced Markdown procedure. It is not server-enforced attestation.
Do not add a schema server or an unsupported security guarantee.

Provenance is part of `ledger.md`. It records revision or digest, nonsecret
configuration, spec revision, initial target SHA, pack identities, harness
version, and reported model identity. A missing harness version or reported
model identity stays `unknown`.
Provenance records three separate model facts for each launch: the requested model, the seat's or role's configured `model` or `null`; the reported model, the provider and model the harness reported, or `unknown`; and the routed backend, the model that served the launch, with its named source, or `unknown`.
A routed backend is evidenced only by a source the coordinator already captures that states the serving model separately from the requested name, and the record names that source.
Neither the requested model nor the reported model is a routed backend by itself, and Foreman reads no router header or router log.
The model fields that [omp](harnesses/omp.md) ("Assistant messages"), [claude](harnesses/claude.md) ("Observed JSON fields of the stream's final `result` event"), and [grok](harnesses/grok.md) ("Observed JSON fields:") name, the reported model/provider and `modelUsage`, are reported models, not routed-backend sources; a routed backend with no named source stays `unknown` and is never inferred.
No switch suppresses provenance. Delivery
identity, run identity, and attempt identity stay distinct. Retention does not
change branch identity. Retention does not change pull-request identity. The
ledger records the resolved `evidence.retain_replay`.

If `run.md` or `events.jsonl` exists, its required facts are already in
`ledger.md` before it may be deleted. Remote marked comments are still
published. Remote progress evidence preserves rerun history across local
deletion. [contract.md](contract.md) ("Loss of local telemetry does not reset
it.") owns the run budget. A missing raw file is `unknown` only when the ledger
does not already contain the number.

The pile is exactly `briefs/`, `results/`, `workers/`, `checks/`, `toolchain/`,
`tooling/`, and `events.jsonl`. It does not include `ledger.md`.
`run.md` is not pile.

A selected bundle is not pile only when the resolved `evidence.retain_replay`
is `true`. When `evidence.retain_replay` is `false`, pile deletion is
unchanged. `evidence.delete_pile: false` does not mark a run replayable.

[modes/improvement.md](modes/improvement.md) ("This file owns the improvement invocation") owns replay selection and consumption, the improvement invocation, review corrections, the no-new-violations guard, and the comment rule. Trigger: the resolved `evidence.retain_replay` is `true`, an improvement invocation consumes replay inputs, or the admitted issue or the text invocation states an improvement invocation.

Do not add a skill or service. Do not add a path for the bundle.

No mid-run deletion. At ready-to-deploy, after the ready-label read-back still
holds, after `ledger.md` is written and read back, and after no worker from
this run is active, and before the ledger digest, delete the named pile paths
only when the resolved switch is `true` and every required ledger field is
present. A successful read-back is not completeness. A missing required field
keeps the pile and the worktree, and the gap is recorded, even when the switch
is `true`. When the switch is `false`, the pile stays and the ledger says
deletion was skipped. Name each deleted path in `ledger.md` and read it back
before the digest. Do not recurse over the evidence root,
`$HOME/.local/state/foreman`, `$HOME/.local/state/capstan`, or any other issue directory. If the ready label
was removed because the live gate no longer holds, do not delete.

The same step may remove only `.worktrees/foreman+N`, or `.worktrees/capstan+N` under [contract](contract.md) ("## Compat read path"), created by this run, and
only when the switch is `true`, the ledger is complete, and the pushed head
equals the ledger head. It does not remove a worktree this run did not create,
and it does not remove the shared checkout. When the switch is `false` or the
ledger is incomplete, the worktree stays.

Before ready-to-deploy, the pile and the worktree stay while a worker is active
or while the attempt's ledger row is unwritten. A manual cleanup before that
point names one verified run directory. Shipping this text does not delete
existing evidence directories.
