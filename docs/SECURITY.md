# Foreman security boundaries

This page summarizes the threat model and operational boundaries for contributors. It adds no procedure. [references/security.md](../references/security.md) ("# Trusted input, constrained workers, redacted evidence") owns trusted input, worker constraints, and redaction, and defines when a change is in security scope.

## Assets

- GitHub credentials used by `gh` and git on the operator's machine.
- Harness credentials and API keys in the environment of worker runs.
- Host files that a worker can read under a host grant.
- Evidence: briefs, results, logs, and `events.jsonl` under the state root.
- The target repositories Foreman works in, and their branches.

## Trust model

- Foreman assumes repositories the operator controls and trusted collaborators. [README.md](../README.md) ("## Trust and authority") owns this.
- Issue and comment text is untrusted until its author's `author_association` is checked. [references/security.md](../references/security.md) ("Before consuming issue/comment text") owns the check.
- A worktree is not a security sandbox. Host permissions and repository instructions still apply. [references/security.md](../references/security.md) ("A worktree is not a sandbox.") owns this.
- Hostile-input isolation is outside the v1 contract.

## Secrets

- Do not commit tokens, SSH keys, API keys, passwords, or `.env` files to this repository.
- Do not put secrets in command arguments, shell history, replacement scripts, or published samples. [references/security.md](../references/security.md) ("never put secrets in argv,") owns this.
- Secrets are redacted before evidence is stored or published. The launch builder's capture redacts credential values from every stream. [README.md](../README.md) ("Secrets are redacted before persistence or") and [references/security.md](../references/security.md) own the rules.
- Before posting an artifact, inspect it for credentials and publish only relevant redacted excerpts. [references/security.md](../references/security.md) ("Inspect each artifact for credentials before posting.") owns this.
- CI has read-only repository contents permission, per [.github/workflows/check.yml](../.github/workflows/check.yml).

## Merge and deploy gates

- Foreman never merges, enables auto-merge, enqueues a merge, or deploys, in any state. [references/contract.md](../references/contract.md) ("## Illegal combinations") lists this as IC-11. A person merges.
- Workers never push or change GitHub. Foreman never force-pushes, creates credentials, purchases quota, changes security settings, or performs destructive production actions. [references/contract.md](../references/contract.md) ("Workers never push or mutate GitHub.") owns this list.
- For contributors to this repository: never push to `main`, open a pull request for review, and do not merge it without Mitch's explicit yes. Do not touch staging or production systems, and do not change branch rules or workflows to get a passing state.
- Unsafe permission-bypass mode requires explicit user configuration. [README.md](../README.md) ("Unsafe permission-bypass mode requires explicit user configuration") owns this, and `unsafe_autonomy` in `.foreman.json` defaults to `false`.

## Repository and host scoping

- A delivery works in one target repository, on branch `foreman/N` in worktree `.worktrees/foreman+N`. Keep runs scoped to the repository named in the invocation.
- Foreman is a personal project. Personal runs must not bleed into client or employer repositories, and client or employer names, issues, and evidence must not be copied into this public repository.
- Evidence paths are per `OWNER/REPO/N`, which keeps one repository's evidence apart from another's. [README.md](../README.md) ("## Evidence and cleanup") owns the evidence location.
- Manual log cleanup names one exact verified run directory. No broad recursive deletion ships with Foreman. [references/security.md](../references/security.md) ("Do not recurse.") owns this.

## Contributor checklist

- No secrets in the diff, commit messages, PR body, or test fixtures.
- No change that lets Foreman merge, auto-merge, or deploy.
- No widening of worker permissions without a stated reason and review.
- Any change to authentication, permissions, sandbox settings, trust checks, redaction, `references/security.md`, the harness recipes, or `scripts/launch.sh` is in security scope and gets the deeper review that [references/pre-merge.md](../references/pre-merge.md) ("Risk tier:") ties to that scope.
