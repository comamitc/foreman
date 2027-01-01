# Foreman product principles

This page states why Foreman exists and who it serves. It is contributor context for planning and review. It adds no procedure. Where this page and a rule owner differ, the owner wins: [README.md](../README.md), [SKILL.md](../SKILL.md), and the files under `references/`.

## What Foreman is

Foreman takes a trusted GitHub issue and ends at an open pull request that is ready to merge. [README.md](../README.md) ("Issue in, merge-ready PR out.") states the product line. One coordinator delegates to fresh headless workers, records evidence, and recovers from technical failures.

The product is Markdown. Foreman's behavior is a skill procedure that the coordinator executes. [README.md](../README.md) ("The product is Markdown.") owns that constraint and the one admitted exception, the launch builder `scripts/launch.sh`.

Foreman was named Capstan before the public release. See [README.md](../README.md) ("Foreman was named Capstan before the public release.").

## Who it is for

Foreman is Mitch Comardo's personal coding-agent orchestration and triage system. It is a personal project, not client or employer work, and client or employer names, work, and repositories do not belong in Foreman issues, docs, or evidence.

For 2027, Foreman is Mitch's single external project bet, kept alongside `lyric-utils`. Changes should make Foreman more reliable and less dependent on an operator, not add surface area for its own sake.

## Product principles

1. **Foreman ends at a merge-ready PR.** A person decides whether to merge or deploy. [README.md](../README.md) ("Foreman never merges or") owns this boundary.
2. **Foreman handles its own triage.** Technical failures, test failures, code defects, conflicts, and CI diagnosis are agent work. [README.md](../README.md) ("Tests, code defects, conflicts, and CI diagnosis remain agent work.") owns this split.
3. **Only true human decisions reach a person.** Missing credentials, permissions, purchase decisions, required approvals, consequential product choices, and budget decisions are the human actions. [README.md](../README.md) ("produce one typed") owns the list.
4. **Escalations are plain English.** A question to the operator states the decision, its context, the recommended answer, and the effect of each option, and it does not ask the person to find files or debug technical errors. [references/triage.md](../references/triage.md) ("lists each numbered question with") owns the question format, and [references/triage.md](../references/triage.md) ("Do not ask the user to find files or diagnose technical errors.") owns the limit.
5. **Behavior changes live in Foreman's settings.** A change to default behavior, such as default triage answers, belongs in Foreman's own configuration and procedure, for example `.foreman.json` and the owners under `references/`. It does not belong in a workaround in an outside assistant, bot, or supervisor that drives Foreman.
6. **Facts beat memory.** Local evidence and labels help a resume, but current GitHub and git facts win. [README.md](../README.md) ("they cannot overrule current facts.") owns this.
7. **Low operator babysitting.** A run should reach ready-to-deploy, or stop once with a clear human action, without an operator nudging it between stations.

## Goals

Approved 2027-01-01. A change to Foreman should move one of these and worsen none.

| Goal | Now | Target |
| --- | --- | --- |
| Wrong fixes marked ready | 0 of 30 | 0 |
| Product questions correctly asked | 6 of 6 | All |
| Needless stops on bug fixes | 1 of 28 | 0 |
| Median time per fix | About 24 min | 15 min |
| Median cost per delivery | About $12 | $7 |
| Everyday rule text | 52,700 words | 20,000 words |

"Now" comes from benchmark runs of small Python fixes in late December 2026, so it does not describe larger work. The benchmark computes cost from token usage and a price table. A Foreman run records none, per [references/telemetry.md](../references/telemetry.md) ("Foreman captures no cost."). [RESEARCH.md](RESEARCH.md) ("## Comparing two versions") says how to measure a change against these goals.

## Out of scope

- Merging, auto-merge, merge queues, and deployment.
- An installer, wrapper, executable controller, or per-host plugin, except the admitted launch builder. [AGENTS.md](../AGENTS.md) ("Do not add a per-host plugin or marketplace directory.") owns the plugin limit.
- Client or employer work mixed into the personal project.
