# Foreman design principles

This page holds two numbered lists. The principles are for changing Foreman itself: they are contributor context, add no procedure, and each owner they cite stays the source of truth for its rule. The delivery defaults are for triage in every delivery, and this page owns them. Cite an entry by its number and quote it.

## Shape of the product

- Foreman is a Markdown skill package plus one admitted shell program, `scripts/launch.sh`, and its tests in `scripts/test-launch.sh`. See [README.md](../README.md) ("The product is Markdown.").
- Each rule has one owner file. Other files point to the owner instead of restating the rule. [CONTRIBUTING.md](../CONTRIBUTING.md) ("## Rules") lists the authoring rules and their enforcers.
- Configuration lives in the target repository's `.foreman.json`, with precedence invocation, environment, file, defaults. [README.md](../README.md) ("## Configuration") owns the fields.

## Principles

### 1. Clean state transitions

A delivery moves through labeled stages, and each stage change is checked against current GitHub and git facts. Forbidden label and stage combinations are listed once, in [references/contract.md](../references/contract.md) ("## Illegal combinations"). A change that adds or moves a stage must say which facts prove the transition and keep that table correct.

### 2. Idempotent operations

Running the same invocation again resumes the same delivery instead of starting a second one. The branch `foreman/N`, the worktree `.worktrees/foreman+N`, and the marked pull request lookup do not change when the issue title changes. [README.md](../README.md) ("The same invocation resumes.") owns this. Labels are created only when missing, per [references/contract.md](../references/contract.md) ("Create missing labels idempotently:"). A retry or resume keeps each question's ID, per [references/triage.md](../references/triage.md) ("A retry or a resume keeps them"). New writes to GitHub should follow the same pattern: look up what exists before creating it, and never create a duplicate branch, pull request, label, or comment.

### 3. Fast, deterministic CI

CI has one job that runs one declared check, `bash scripts/test-launch.sh`, from [.github/workflows/check.yml](../.github/workflows/check.yml). Keep it that way unless a change needs more. Tests must not depend on timing luck, the clock, the network, or files left by an earlier run. The suite uses fixtures in a temporary directory and stub harnesses, so it runs the same way locally and in CI when the same tools are present. On this repository, `awk` must be GNU awk: with mawk the timing cases TS1 and TC5 fail even though CI passes.

### 4. Clear, plain-English escalations

When a run must stop for a person, it stops once and says what decision is needed, why, what is recommended, and what each option does. It does not hand the person a debugging task. [references/triage.md](../references/triage.md) ("Question delivery:") owns how a question reaches the person.

### 5. Low operator babysitting

Recovery from technical failures is Foreman's job. [references/recovery.md](../references/recovery.md) owns recovery. A change should reduce the number of times an operator has to re-prompt, unblock, or repair a run. Prefer fixing the procedure or its settings over adding an outside watcher.

### 6. Bounded review

Planning and review converge in bounded rounds instead of open-ended loops. [README.md](../README.md) ("Planning follows one fixed sequence:") and [references/review-convergence.md](../references/review-convergence.md) ("## Bounded rounds and recurrence") own those limits.

### 7. Proof over claims

A repaired blocker needs a closure proof: red at the reviewed head, green at the candidate head, and a regression check that bites when the defect is present. [README.md](../README.md) ("pass a coordinator-verified closure proof:") owns this.

## Delivery defaults

[references/triage.md](../references/triage.md) ("Default: the choice is reversible") owns when one of these may settle a question. They say how to carry out a request, never what the product should do.

### D1. Cover realistic inputs

Cover every input that real use can produce, including empty, zero, negative, repeated, late and malformed ones. Do not ask about or block on a value that cannot physically occur, such as a clock reading of 2^100 seconds. If the simplest code does not handle such a value, refuse it where it enters, with the repository's usual error. An input that a stranger can send is realistic, however odd.

### D2. Change only what the issue asks

Behavior the issue does not mention stays as it is. A nearby defect is reported, not fixed.

### D3. Follow the neighbors

When the repository already handles the same kind of case one way, such as an error type, a boundary or a name, do it that way. This does not carry a policy over to a new kind of user or data.

### D4. Add nothing new without need

Prefer what the repository already has over a new dependency, setting, endpoint or option.

### D5. Fail visibly

When input cannot be handled correctly, return the repository's usual error. Do not guess a value or drop data silently. Whether to keep the good part of a partly bad input is a product question, unless the repository already answers it.

## Changing behavior

Change behavior in the owner file and, where the behavior is configurable, in `.foreman.json` defaults or fields. Do not rely on an outside assistant to paper over a Foreman default. When owner text quoted by a procedure trace changes, update the trace in the same diff, per [CONTRIBUTING.md](../CONTRIBUTING.md) ("### Procedure trace refresh"). When no principle settles whether a change is worth making, [RESEARCH.md](RESEARCH.md) ("## Take the cheapest step that settles it") says how to test it.
