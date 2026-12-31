# Issue delivery

## Sub-features
- Delivery from an issue URL, or from an issue number that resolves in the current checkout.
- Resume: the same invocation resumes the delivery.
- Overrides in the invocation, such as the worker roles or a wall budget.
- Triage questions; [triage](../../references/triage.md) ("An ask is one numbered round of the current frontier.") owns them. Each round is a question blocker on the issue: [triage](../../references/triage.md) ("publish each round as a question blocker") owns its publication and [recovery](../../references/recovery.md) ("A question blocker's resume condition") owns its resume. [triage](../../references/triage.md) ("Question delivery:") owns how each round reaches the person.
- Stage labels from `foreman:triage` to `foreman:ready-to-deploy`, and the `foreman:blocked` overlay.
- Optional `.foreman.json` configuration; [README](../../README.md) ("Configuration") lists the fields.
- Opt-in residual-effect approval; [pre-merge](../../references/pre-merge.md) owns it.
- Opt-in boundary pass; [boundary pass](../../references/modes/boundary-pass.md) ("## Triggers") owns when it runs.
- Opt-in auto-triage and its `foreman:needs-human` label; [triage](../../references/triage.md) ("Auto-triage:") owns both.
- Risk tier labels `foreman:risk-low`, `foreman:risk-medium`, and `foreman:risk-high`; [pre-merge](../../references/pre-merge.md) ("Risk tier:") owns which one applies and [contract](../../references/contract.md) ("## Stage projection") owns their projection.
- High-tier walkthrough in the pull-request body; [pre-merge](../../references/pre-merge.md) ("Walkthrough:") owns it and [implementing](../../references/implementing.md) ("Walkthrough text:") owns who writes it.
- Visual proof in the pull-request Verification section; [implementing](../../references/implementing.md) ("Visual proof:") owns it.
- Behavior diff in the pull-request body; [implementing](../../references/implementing.md) ("Behavior diff:") owns it.
- Door line and `How to revert:` line in the pull-request body; [implementing](../../references/implementing.md) ("Door line:") owns them and [pre-merge](../../references/pre-merge.md) ("Door line:") owns their pre-merge check.
- Evidence section in the pull-request body; [implementing](../../references/implementing.md) ("Evidence section:") owns it.
- Divergence line in the pull-request body; [implementing](../../references/implementing.md) ("Divergence line:") owns it.
- Local evidence under `${XDG_STATE_HOME:-$HOME/.local/state}/foreman/OWNER/REPO/N/` by default.
- Events and the ledger: [telemetry](../../references/telemetry.md) ("Create `events.jsonl` at run acceptance") owns the events file and the ledger.
- Action timeline: [timeline](../../references/modes/timeline.md) ("This file owns the timeline invocation") owns its view.
- Review-noise rollup in the ledger and the issue summary; [end of run](../../references/end-of-run.md) ("Review-noise rollup.") owns it.
- Review files ([vocabulary](../vocabulary.md) ("**Review file**")): [pack](../../references/pack.md) ("each nested `REVIEW.md`") owns which are quoted, [code-review convergence](../../references/review-convergence.md) ("A review file can add review depth") owns what one can change, and [end of run](../../references/end-of-run.md) ("suggest a review-file line for the target repository") owns the suggested line on a recurring review finding class.
- Opt-in verification vote and its council; [code-review convergence](../../references/review-convergence.md) ("## Verification vote") owns the vote, and [contract](../../references/contract.md) ("`review_policy.voters` is a list of seat objects") owns the seats, and [contract](../../references/contract.md) ("`review_policy.distinct_backends` is a boolean") owns its opt-in distinct-backend requirement field.

## How to get to it (user POV)
Install Foreman as [README](../../README.md) ("Install and invoke") describes, then invoke it explicitly from the host's skill menu.
Frontmatter disables model invocation; if a host version ignores invocation metadata, verify its discovery behavior before use.
Prerequisites are git, authenticated `gh` with repository write access, and configured harness CLIs on `PATH`.

## Driving it
Invocation: invoke Foreman with the issue URL `https://github.com/OWNER/REPO/issues/N`, or with `N` from a checkout of that repository.
End state: an open PR from branch `foreman/N` whose body has the line `Foreman: OWNER/REPO#N`, and the issue labeled `foreman:ready-to-deploy`, meaning GitHub says the PR can merge immediately.
Other stops: `foreman:blocked` with reason `review-exhausted` (see [code-review convergence](../../references/review-convergence.md): "## Bounded rounds and recurrence", "## Coordinator-evidence findings", "## Verification vote"); a question blocker that asks a triage round on the issue (see [triage](../../references/triage.md): "publish each round as a question blocker"); one typed human action for missing credentials, permissions, purchase decisions, required approvals, a prerequisite to merge, consequential product choices, or budget decisions; a decomposition end after filing child issues, with no pull request (see [decomposition](../../references/modes/decomposition.md): "**Decomposition end.**"); or user cancellation.
The work happens in the worktree `.worktrees/foreman+N` of the target repository.
Repository check: `bash scripts/test-launch.sh` tests the coordinator's launch builder `scripts/launch.sh`; CI runs that check from [.github/workflows/check.yml](../../.github/workflows/check.yml).

## Gotchas
- Foreman never merges or deploys; `foreman:ready-to-deploy` is the live gate, not a deploy step.
- Deliveries started under the `capstan` names: [contract](../../references/contract.md) ("## Compat read path") owns them.
- Run only one coordinator per issue at a time.
- A run with no person at the session takes `--unattended`; [contract](../../references/contract.md) ("`--unattended` is an allowed override") owns it.
- Changing the issue title does not change the branch, the worktree, or the marked PR lookup.
- Issues by authors other than OWNER, MEMBER, or COLLABORATOR need confirmation; untrusted comments are excluded by default.
- A worktree is not a security sandbox.
- Removing or replacing a user-visible surface is asked in the run even when the issue states it; [triage](../../references/triage.md) ("removes or replaces an existing user-visible surface") owns that rule.
- Authority widening and the ready backstop: [triage](../../references/triage.md) ("If a visited decision is an authority widening") owns the forced Ask, and [pre-merge](../../references/pre-merge.md) ("Ready backstop:") owns the ready withhold.
- With residual-effect approval on, GitHub forbids approving your own PR, so a solo repository needs a second human account.
- Triage runs a prototype instead of asking when running something answers a node; [triage](../../references/triage.md) ("settle it as Evidence by running a prototype") owns that rule.
- The initial plan carries the touched files' recent history as evidence; [planning](../../references/planning.md) ("runs the history sweep once") owns that rule.
- Check scripts that a plan writes are built to one rule; [planning](../../references/planning.md) ("A check script the plan writes") owns that rule.
- Design comparisons in plans: [planning](../../references/planning.md) ("Those designs are compared at equal reuse") owns that rule.
- Bite timing for evidence checks the initial plan writes: [pack](../../references/pack.md) ("An evidence check the initial plan writes") owns that rule.
- Per-item plants when an evidence check claims to preserve an inventory or a set of cases: [pack](../../references/pack.md) ("When an evidence check claims to preserve an inventory or a set of cases") owns that rule.
- Real-run evidence checklist: [pack](../../references/pack.md) ("Real-run evidence checklist") owns that rule.
- Review findings in the coordinator's own evidence: [code-review convergence](../../references/review-convergence.md) ("## Coordinator-evidence findings") owns that rule.
- Citations in plans and packs: [pack](../../references/pack.md) ("Citation rule") owns that rule.
- Pack check: [pack](../../references/pack.md) ("Pack check:") owns the rule, and [shared harness](../../references/harnesses/shared.md) ("The coordinator runs the pack check") owns when it runs.
- Owners of changed rule sentences: [CONTRIBUTING.md](../../CONTRIBUTING.md) ("**Section contradiction.**") owns the authoring obligation and review's comparison; [planning](../../references/planning.md) ("lists the owners that") owns the plan's owner list, and [pack](../../references/pack.md) ("states a rule on a behavior those criteria change") owns the planning pack's owner entries.
- Sentences a plan adds outside their rule owner: [plan template](../../templates/plan.md) ("## Sentences outside their rule owner") owns the plan's list, and [CONTRIBUTING.md](../../CONTRIBUTING.md) ("**Restated rule.**") owns review's comparison.
- Base cases and changed evidence checks in the bite: [pack](../../references/pack.md) ("A check group whose planned assertion requires") owns that rule.
- Later-round code-review Candidate and its fallback to the cumulative diff: [pack](../../references/pack.md) ("A code-review pack for round 2 and later instead carries") owns that rule.
- Contract surfaces and their callers: [pack](../../references/pack.md) ("refers to that contract surface") owns the pack caller search and ("cannot settle a surface's callers") its gap line, [planning](../../references/planning.md) ("each contract surface the plan changes") owns the plan's caller list and ("A plan that changes a contract surface includes") the type check, [review](../../references/review.md) ("each caller the pack names for a contract surface") owns the reviewer's caller check, and [finding resolution](../../references/findings.md) ("the gate also requires the coordinator's own green run") owns the closure type check.
- Shared red runs in implementing: [implementing](../../references/implementing.md) ("One run of a check is the red observation") owns that rule.
- A delivery's summary discloses finding classes and friction that recurred in two or more earlier deliveries and suggests the correction mode; [telemetry](../../references/telemetry.md) ("This section owns earlier deliveries") owns that rule.
- A spec dependency can stop a delivery before it starts; [contract](../../references/contract.md) ("## Start condition") owns that rule.
- Illegal combinations of stage, label, start, and Foreman action: [contract](../../references/contract.md) ("## Illegal combinations") owns the table and when the coordinator checks it.
- Cross-repository requests: [triage](../../references/triage.md) ("A criterion that is not verifiable in this repository is an Ask") owns the criterion rule; [contract](../../references/contract.md) ("## Start condition") owns dependencies.
- Post-merge checks: [triage](../../references/triage.md) ("Visit every stated outcome as a node") owns the classification; [end of run](../../references/end-of-run.md) ("`## Post-merge checks` section contains that section copied verbatim") owns the ready-to-deploy summary heading.
- Trusted comments after the spec: [pre-merge](../../references/pre-merge.md) ("Newer trusted comments") owns the check.
- Codex read launches: [Codex adapter](../../references/harnesses/codex.md) ("The read recipe, for kinds") owns the recipe, and ("owns the Codex read-station result rule") owns the read-station result rule.
- Claude read launches: [Claude adapter](../../references/harnesses/claude.md) ("For read stations use") owns the read recipe, and ("Allowlist probe evidence") owns the commands its allowlist does not constrain.
- Shell commands at every station, write-station evidence-check runs, check logs, and identical reruns: [brief template](../../templates/brief.md) ("## Worker constraints") owns that rule.
- Denied spec publish: [triage](../../references/triage.md) ("A denied spec publish is a host permission refusal") owns that rule.
- Denied coordinator steps: [recovery](../../references/recovery.md) ("## Denied coordinator step") owns the outcome; [Claude adapter](../../references/harnesses/claude.md) ("## Claude Code host") owns the host command shapes and the optional operator settings.
- Probe capture: [shared harness](../../references/harnesses/shared.md) ("A run script that `scripts/launch.sh write` writes takes `--capture DIR`") owns how a run script captures its run.
- Coordinator waits: [shared harness](../../references/harnesses/shared.md) ("including a launch probe") owns the worker-launch and launch-probe wait, and ("The coordinator runs a silent check") owns the silent-check wait; [pre-merge](../../references/pre-merge.md) ("Wait for pending checks with one background process") owns the CI wait.
- Worker check records: [shared harness](../../references/harnesses/shared.md) ("The coordinator accepts a same-head check record") owns when the coordinator accepts a write worker's declared-check record instead of running the check again.
- Heavy checks: [planning](../../references/planning.md) ("Mark each declared check heavy or not heavy") owns the mark and the check order, ("the plan declares a targeted test") owns targeted tests, and ("A plan item's verification command is never a heavy check") owns item verification; [toolchain](../../references/toolchain.md) ("A heavy check's exact invocation is") owns the heavy-check lock and its slots; [contract](../../references/contract.md) ("`heavy_checks.max_concurrent` is a positive integer") owns the heavy-check concurrency setting; [Claude adapter](../../references/harnesses/claude.md) ("A heavy check at a write station gets no allow entry") owns which heavy checks a Claude write station leaves to the coordinator.
