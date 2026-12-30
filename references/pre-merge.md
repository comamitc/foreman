# Pre-merge — coordinator and fresh primary repair workers (write)

Order: base drift/conflicts → CI → required approvals → final mergeability.

1. Fetch the resolved base and remote head. Compare local, remote, and PR heads.
   Preserve human commits. After publication, integrate current base through an
   ordinary merge commit authored by a primary worker, never a rebase/force-push.
   If linear-history policy requires rewriting published or human commits, use
   `authority-required`; do not change policy or rewrite history yourself.
2. Delegate conflicts with both sides' source context and the admitted spec.
   Preserve compatible intent, otherwise follow the spec. Verify the merge,
   the checks ([references/harnesses/shared.md](harnesses/shared.md) ("The coordinator accepts a same-head check record")
   owns whether the coordinator runs one again; the repair worker records each
   check as [templates/result.md](../templates/result.md) ("## Checks") defines
   it; at a Claude write station, [references/harnesses/claude.md](harnesses/claude.md) ("A heavy check at a write station gets no allow entry") owns which declared checks the repair worker runs),
   and clean tree; the coordinator pushes normally.
   That push, and a step 1 comparison that finds a head other than the tier's,
   apply [contract.md](contract.md) "Stage projection" ("Head change:").
   [implementing.md](implementing.md) ("Walkthrough text:") owns the walkthrough
   that a repair result, here or in step 3, returns and what its pack carries for it.
   Any new head or changed
   reviewed diff returns through the confirmation review and ratchet in
   [code-review convergence](review-convergence.md) before completing this station.
3. Read current checks with `gh pr checks PR --repo OWNER/REPO --required --json name,state,bucket,link`
   and all checks with the same command without `--required`. Pending returns
   exit 8. An empty set is not proof of success: corroborate repository requirements
   and GitHub merge state. Inspect logs with `gh run view RUN --repo OWNER/REPO --log-failed`.

   | Failure | Action |
   | --- | --- |
   | flake, supported by logs/history | rerun once per check/head; record rerun in remote evidence |
   | stale base | integrate base before diagnosing the resulting checks |
   | in-diff | fresh primary repairs with logs/spec/plan/diff; rerun original gate |
   | infrastructure | wait/back off with service guidance and re-observe |
   | human capability | exact typed blocker from recovery |

   `gh run rerun RUN --repo OWNER/REPO --failed` reruns eligible failed Actions
   jobs. Observe whether a new attempt already exists after an ambiguous request.
   For another CI provider use its documented authorized interface; do not invent
   a rerun endpoint.

   Wait for pending checks with one background process this run owns:
   `gh pr checks PR --repo OWNER/REPO --required --watch --fail-fast`, without
   `--required` when repository requirements name no required check. The
   remaining `ci_timeout_min` bounds it, as [harnesses/shared.md](harnesses/shared.md) ("can bound a process") states.
   Never run the watch as a foreground call. The coordinator wakes when the
   process exits, on the host's wake signal ([harnesses/shared.md](harnesses/shared.md) ("including a launch probe")).
   On cancel, start no new watch; [recovery](recovery.md) ("Stop/hand off owned processes explicitly on cancel") owns stopping the owned watch.
   A readback after cancel may record evidence; it never leads to a restart.
   The watch's exit status and output are not the result. On every other exit
   (pass, failure, a `--fail-fast` exit, a timeout, an interrupt not caused by
   cancel, or an exit before any required check is reported), read back with
   the two `--json` reads above. When the run is not cancelled and the read
   shows no required check reported yet, corroborate as above. If a check is
   still expected, start `sleep 60; gh pr checks … --watch …` again as one
   background process within the remaining bound. The CI timeout is a
   diagnosis/re-observation boundary, not a human blocker or automatic success.

   CI waits and repair workers: see [telemetry](telemetry.md) ("The attempt table has these columns, in this order").
4. Observe review decision and required approvals. Agent census approval does not
   substitute for required GitHub human review. Missing required approval uses
   `authority-required` with one concrete requested action. Resume on observation.

   Residual-effect approval: when `review_policy.residual_effect_approval`
   resolves to `true` ([contract.md](contract.md) "Configuration"), read the
   published PR with
   `gh api repos/OWNER/REPO/pulls/PR --jq '{body, author: .user.login, head: .head.sha}'`.
   If its Blast Radius reversibility states residual effects or `unknown`, the
   gate applies. A missing reversibility statement counts as `unknown`. Read
   every page of reviews with
   `gh api repos/OWNER/REPO/pulls/PR/reviews --paginate --jq '.[] | {id, state, commit_id, submitted_at, login: .user.login, type: .user.type}'`.
   Order them by `submitted_at`, ties by `id`. For each reviewer `login`, the
   effective review is the latest review whose `state` is `APPROVED` or
   `CHANGES_REQUESTED`. A `DISMISSED` review does not count. A later
   `COMMENTED` review does not revoke an earlier approval. An effective review
   counts only when its `state` is `APPROVED`, its `commit_id` equals the PR
   `head`, its `type` is `User` (a human GitHub account, not a bot), and its
   `login` is not the PR `author`. A head change invalidates an earlier
   approval for this gate. A bot or agent approval does not satisfy it. Until a
   counting approval exists, use `authority-required` with the one requested
   action "approve PR #N at head SHA" and do not project
   `foreman:ready-to-deploy`. Resume when the approval is observed. Step 5
   evaluates this gate again at every live observation. When the field resolves
   to `false`, skip this paragraph and the step 5 re-check.
5. Re-fetch base and query live PR state:

   ```sh
   gh pr view PR --repo OWNER/REPO --json state,isDraft,headRefOid,baseRefOid,baseRefName,mergeable,mergeStateStatus,reviewDecision,statusCheckRollup,url
   ```

   Complete only if the PR is open/non-draft; local reviewed head equals remote
   branch and PR head; resolved base is current and integrated; no conflicts;
   required checks pass; required approvals exist; the residual-effect re-check
   below holds when it applies; and GitHub reports no condition preventing
   immediate merge. Require affirmative `MERGEABLE` and `CLEAN`.
   Withhold readiness for BLOCKED, BEHIND, DIRTY, UNKNOWN, DRAFT, UNSTABLE, pending,
   or an unrecognized status until its actual impediment is resolved. Never bypass
   rules, enable auto-merge, enqueue, or merge to obtain a passing state.
   A `headRefOid` other than the tier's head applies
   [contract.md](contract.md) "Stage projection" ("Head change:").

   Residual-effect re-check: when `review_policy.residual_effect_approval`
   resolves to `true`, every observation with this query, including the final
   completion test and the post-projection live re-read in
   [contract.md](contract.md) "Stage projection", evaluates the step 4
   residual-effect approval again from fresh reads of the PR body and the full
   review list. Do not reuse an earlier read. The re-check holds only when the
   fresh PR `head` equals this query's `headRefOid` and, when the gate applies,
   a counting approval names that `headRefOid`. The re-check fails when the
   fresh `head` differs from this query's `headRefOid`, or when the gate
   applies and no counting approval names that `headRefOid`. A dismissed or
   superseded approval, or a Blast Radius that now states residual effects or
   `unknown`, fails it only through that rule. A failed re-check means the
   live gate no longer holds: remove the pull-request label and read it back
   as step 7 and that section state, and step 4's blocker applies again.
6. Trace each bot claim before telemetry. A comment or review from Bugbot, an
   agentic security review, or any other non-human author is a bot claim, not a
   finding. Trace each claim against the current head and the admitted spec. A
   reachable, in-scope failure is recorded as a finding with severity and
   confidence. A claim that does not survive the trace is dismissed with a
   reason: noise, out of scope, already fixed, or not reproducible on the
   current head. Dismissal is not silence. A dismissed claim does not enter
   fix, does not consume a review-fix round, and does not block
   `foreman:ready-to-deploy`. An undismissed, untraced bot claim blocks ready.
   Do not project ready while a bot thread on the marked pull request has
   neither a trace nor a dismissal. Publish the trace or dismissal on the pull
   request in a comment marked `<!-- foreman:review-disposition owner/repo#N -->`.
   Name the bot comment URL, the head SHA, and either the finding or the
   dismissal reason. A later head change requires
   open bot claims to be traced again. A dismissal that names an older head
   does not cover the new head. A bot approval does not satisfy a required
   approving review. A bot request-changes does not, by itself, satisfy the
   effective-blocker test. Bot claims do not replace the secondary code-review
   census and do not replace round 1. Do not set `unsafe_autonomy`. Do not redo
   the git-metadata grant.

   Newer trusted comments: run this check after every push that reaches
   pre-merge and again immediately before step 7 projects
   `foreman:ready-to-deploy`. Read every page of the comments on the issue and
   on the marked pull request: issue comments with
   `gh api repos/OWNER/REPO/issues/N/comments --paginate`, pull-request
   conversation comments with
   `gh api repos/OWNER/REPO/issues/PR/comments --paginate`, and review comments
   with `gh api repos/OWNER/REPO/pulls/PR/comments --paginate`, each with
   `author_association`, `body`, `html_url`, `created_at`, and `updated_at`.
   Read every page of review bodies with
   `gh api graphql --paginate -f owner=OWNER -f repo=REPO -F pr=PR -f query='query($owner: String!, $repo: String!, $pr: Int!, $endCursor: String) { repository(owner: $owner, name: $repo) { pullRequest(number: $pr) { reviews(first: 100, after: $endCursor) { pageInfo { hasNextPage endCursor } nodes { authorAssociation body url submittedAt lastEditedAt } } } } }'`.
   A review with an empty body is not a comment. Keep a comment only when its
   `author_association` or `authorAssociation` is trusted under
   [security.md](security.md) item 1 and it is newer than the admitted spec:
   its `created_at`, `updated_at`, `submittedAt`, or `lastEditedAt` is later
   than the publication time triage recorded in `ledger.md` for the admitted
   spec ([triage.md](triage.md) "record its GitHub body revision/time").

   A comment is Foreman's own marked artifact, and is excluded, only when its
   first line is exactly `<!-- foreman:KIND owner/repo#N -->` or `<!-- capstan:KIND owner/repo#N -->` for this
   delivery with a KIND that [contract.md](contract.md) "Marked Markdown
   artifacts" lists, and its URL is one this run records as published by
   Foreman, in `ledger.md` or its recorded artifact URLs. A comment that
   quotes a marker anywhere else, or whose URL this run did not publish, is a
   human comment and is checked like any other. The bot claims this step
   traces above are also excluded.
   An answer that "Ready backstop:" below routes on its resume is also excluded at that resume; an answer created or edited after that resume is checked like any other comment.

   A kept comment that adds, changes, or withdraws a requirement, decision, or
   acceptance criterion changes scope: project `foreman:triage` on the issue
   with the [contract.md](contract.md) "Stage projection" commands, and ask
   one round under [triage.md](triage.md) ("An ask is one numbered round of
   the current frontier.") that links the comment. If the marked pull request
   carries `foreman:ready-to-deploy`, remove it and read it back as that
   section states. Do not project `foreman:ready-to-deploy` until the round is
   answered, the spec is republished under [triage.md](triage.md) ("Re-read
   the issue before replacing its body"), and the head is re-planned or
   re-reviewed as the scope-change route requires.

   Scope-change route: an answer that adds, changes, or withdraws a
   requirement, decision, or acceptance criterion is the explicit
   operator-authorized scope change that
   [one-pass planning](plan-convergence.md) requires ("Only an explicit
   operator-authorized scope or architectural change can reopen it"); record
   what that rule names, with the comment URL and the answer URL. With
   auto-triage, a question settled `Ask, auto-accepted` under
   [triage.md](triage.md) ("Auto-triage:") is such an answer: the operator
   authorized it through the resolved `triage.auto_accept_recommended` and
   `triage.pause_categories`, and its answer URL is the round's `auto-answer`
   comment URL. An answer
   that leaves every requirement, decision, and acceptance criterion as it was
   is not that change: the republished spec records the answer, and nothing is
   re-planned or re-reviewed. Route by what changed. An added or changed
   requirement, decision, or acceptance criterion reopens planning for that
   obligation. (a) When it needs a code change, implementing or fix follows,
   and the new head gets the fresh review [contract.md](contract.md) requires
   ("A new head requires fresh review at that head"), in the scope
   [code-review convergence](review-convergence.md) ("## Review ratchet")
   owns. (b) When the planner shows
   that the head already satisfies it with no code change, review re-runs at
   the same head. (c) A withdrawn requirement, decision, or acceptance
   criterion re-reviews only the judgments that depended on it
   ([contract.md](contract.md) "Spec changes invalidate only dependent
   judgments"). In (a) and (b) the review carries the added or changed
   requirement, decision, or acceptance criterion as an open obligation row
   whose acceptance condition is the changed text;
   [review-convergence.md](review-convergence.md)
   ("an obligation admitted since the preceding reviewed head") owns when it
   can block.

   A kept comment that does not change scope, such as an acknowledgement or a
   question the admitted spec already answers, is recorded in `ledger.md` with
   its URL and a one-line disposition, once per edit, and does not block;
   [contract.md](contract.md) "Evidence and reconciliation" names the owner of
   `ledger.md`. An untrusted comment is handled as [security.md](security.md)
   item 1 states and never changes scope.
7. Withhold `foreman:ready-to-deploy`
   while an applicable policy row for a mandatory rule is not `verified`;
   [telemetry.md](telemetry.md) owns the policy row and the mandatory-rule test.
   A non-mandatory row that is not `verified` is disclosed in the summary and
   does not withhold ready. An advisory partition of a missing-evidence finding
   does not set the row to `verified` and does not clear the withhold. Route the
   withhold by the step 3 failure table: evidence or a repair an agent can
   supply is the `in-diff` row, and a rule that needs what only a person can
   supply is the `human capability` row, with the policy row as the blocker
   evidence. A repair that changes the head returns through step 2. The
   withhold is not review exhaustion. It ends only when that mandatory row is
   `verified` at the current head.

   Risk tier: before each ready projection, compute the risk tier `low`,
   `medium`, or `high` for the current PR head from fresh reads, and never
   reuse a tier computed at another head. The tier is decision support for the
   merger. The tier itself withholds nothing except through "Walkthrough:"
   below; "Ready backstop:" below withholds by residual effect at any tier.
   The tier changes no step 4 or step 5 gate and never merges, deploys, or
   enables auto-merge. Its inputs and their owners:
   Blast Radius reversibility and residual effects
   ([implementing.md](implementing.md) ("Reversibility uses three states")),
   from the PR body read with the `gh api` command of
   "Residual-effect approval: when"; contract surfaces
   ([.foreman/vocabulary.md](../.foreman/vocabulary.md) ("**Contract surface**")),
   from the published plan's contract-surface list and the cumulative diff;
   security scope ([security.md](security.md) ("Security scope:")), from the
   cumulative diff and the plan; dependency changes and CI or workflow
   changes, which this rule defines, from
   `git diff --name-only BASE...HEAD`; and diff size, from
   `git diff --shortstat BASE...HEAD`.

   The tier is `high` when any of these holds: Blast Radius names a residual
   effect; its reversibility is `unknown`, where a missing reversibility
   statement counts as `unknown`, as step 4 ("A missing reversibility
   statement counts as `unknown`.") counts it; the diff makes a security-scope
   change; the diff changes a contract surface; or the diff makes a CI or
   workflow change. With no high trigger, the tier is `low` when every changed
   file is a documentation file, and `medium` otherwise. A documentation file
   is one that no run, build, test, or agent loads as instructions or config;
   a file not shown to be one is not one. In Foreman, files under
   `references/`, `templates/`, `.foreman/`, and `SKILL.md` are not
   documentation. A dependency change is a new or changed dependency, such as
   a package manifest, a lockfile, or vendored code; with no high trigger it
   is `medium`. A CI or workflow change is a change to a file that a CI
   service or repository automation reads as configuration, such as a file
   under `.github/workflows/`. Diff size goes in the basis and sets no tier.
   Files under `.foreman/proof/` are documentation files in every repository, including Foreman; this is the one exception to the `.foreman/` rule above.

   In the Blast Radius section of the PR body just read, remove every line
   that begins `Risk tier:` and write one line
   `Risk tier: TIER at HEAD_SHA; basis: BASIS` in place of the first, or at
   the section's end when none existed, where BASIS names each input that set
   the tier and the diff size. Change no other line. When the body has no
   Blast Radius section, add one holding only that line. Write the body from a
   file with `gh pr edit PR --repo OWNER/REPO --body-file FILE` and read it
   back with `gh pr view PR --repo OWNER/REPO --json body`. Success is a
   read-back with exactly one `Risk tier:` line, naming this tier and
   HEAD_SHA, and every other line as written. Otherwise rebuild the body from
   that read-back the same way, write it once more, and read it back again. If
   it still fails, do not project `foreman:ready-to-deploy`; the attempt fails
   as "Failed attempts use shared recovery." states. A merger treats the tier
   label as valid only while HEAD_SHA equals the pull request head. The tier
   line is not a reversibility statement; step 4 does not read it.
   [telemetry.md](telemetry.md) ("risk tier computation") owns the ledger
   record.

   Walkthrough: when the tier is `high`, check the PR body read back above for
   a current walkthrough before any projection below. A current walkthrough
   is one `## Walkthrough` section whose first line is `Head: HEAD_SHA`,
   naming the tier's head, followed by three sections: `### How it works`,
   which explains how the change works; `### Why the checks pass`, which names
   each check that covers a changed behavior, the behavior it proves, and why
   its pass shows that behavior holds; and `### What could still go wrong`,
   which names what the checks do not cover, the remaining risks, and where a
   human should look first. Each section holds one to five sentences or list
   items specific to this diff; generic text such as "CI is green" or "review
   carefully" does not satisfy a section. A walkthrough that is absent, lacks
   a section or a section's prompt, or names another head is missing. A `low`
   or `medium` tier needs no walkthrough. A missing walkthrough withholds
   `foreman:ready-to-deploy` and the tier label; it is evidence an agent
   supplies, the step 3 `in-diff` row, not a human-capability blocker or
   review exhaustion. When any write attempt's result holds a current
   walkthrough under `## PR content`
   ([implementing.md](implementing.md) ("Walkthrough text:")), use the newest
   such one and launch no worker for it. Otherwise Foreman's fresh primary
   repair worker writes it and returns it under `## PR content` with its head unchanged. Put
   the walkthrough in the body in place of any `## Walkthrough` section, or at
   the body's end, changing no other line; write and read back the body with
   the commands, success test, and one retry of the `Risk tier:` line above;
   then check the walkthrough again. When a current walkthrough says that a
   check's pass is not recorded yet, the coordinator replaces that statement
   with the check's recorded result, with the same write and read-back. If
   the second write fails, project neither label; the attempt fails as "Failed attempts use shared recovery." states.

   Door line: before any projection below, at any tier, check the latest PR
   body read back above for the Door line and the `How to revert:` line that
   [implementing.md](implementing.md) ("Door line:") requires. A body with no
   Door line or no `How to revert:` line, or whose `How to revert:` line is
   not directly after its Door line, withholds `foreman:ready-to-deploy` and
   the tier label; a line that does not have the Door shape, such as
   `Door: unknown`, is no Door line. This is evidence an agent supplies, the
   step 3 `in-diff` row, not a human-capability blocker or review exhaustion.
   Foreman's fresh primary repair worker writes each missing line from the
   PR's Blast Radius and the cumulative diff and returns it under
   `## PR content` with its head unchanged. Put a missing Door line directly
   after the last of the `Foreman:` and `Closes` lines and a missing
   `How to revert:` line directly after the Door line. Replace a line that
   begins `Door:` without the Door shape with the Door line instead of adding
   a second one, and move an existing `How to revert:` line that is not
   directly after the Door line to directly after it. Change no other line;
   write and read back the body as "Walkthrough:" states, with its success
   test and one retry; then check both lines again. If the second write
   fails, project neither label; the attempt fails as
   "Failed attempts use shared recovery." states. The Door line is not a
   reversibility statement; step 4 and "Risk tier:" read Blast Radius, not
   the Door line.

   Ready backstop: before any projection below, at any tier and whatever
   `review_policy.residual_effect_approval` resolves to, read the Blast Radius
   of the PR body read back above. When it names a residual effect on refunds,
   payments, or authorization, or the coordinator cannot decide whether a
   named effect is one, withhold `foreman:ready-to-deploy` and the tier label
   unless the admitted spec has a Decisions entry for that effect settled by
   an invoker answer as [triage.md](triage.md) ("An invoker answer is")
   defines it. An `Ask, auto-accepted`, Default, or Evidence settlement does
   not count. With no such entry, ask one round under
   [triage.md](triage.md) ("An ask is one numbered round of the current frontier."),
   with one question per uncovered effect that quotes it and recommends
   accepting it as the head delivers it, and publish it as the question
   blocker that [triage.md](triage.md) ("publish each round as a question blocker")
   states; keep `foreman:pre-merge`, do not project `foreman:ready-to-deploy`,
   and stop as [triage](triage.md) ("Question delivery:") states.
   [triage.md](triage.md) ("Auto-triage:") owns whether auto-triage
   covers this round.
   [telemetry.md](telemetry.md) ("Every Ask round a delivery run asks") owns this round's events.
   On resume, run "Newer trusted comments" before republishing the spec, then
   republish it under
   [triage.md](triage.md) ("Re-read the issue before replacing its body") with
   each answer. Route every answer,
   including an acceptance, by "Scope-change route"; this paragraph adds no
   shortcut. An answer that rejects the effect does not cover it. This
   paragraph runs again before the next projection.

   Only then project
   `foreman:ready-to-deploy` on the issue with the existing stage rules, and
   project it with the tier label on the marked pull request with
   [contract.md](contract.md) "Stage projection"
   ("After a successful ready projection"), through its issue and pull-request
   label read-backs and its live re-read with the step 5 query.
   If the pull-request label is missing, re-add it
   once and read it back as that section states. If the live gate no longer
   holds, remove the pull-request label and read it back as that section states.
   Read `capstan:ready-to-deploy` and `capstan:risk-*` as [contract.md](contract.md) ("## Compat read path") reads them.

   [telemetry.md](telemetry.md) owns the attempt-table field rules and the end-to-end wall.
   [end-of-run.md](end-of-run.md) owns emission and the end-of-run order. After the ready-label read-back,
   follow that order. Stop without merging or deploying.

Technical repair workers use [templates/result.md](../templates/result.md), including
`## Resulting head` and `## Original failure verification`. Failed attempts use shared recovery.

[references/publication.md](publication.md) owns publication.
