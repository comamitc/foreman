---
name: verify
description: "Verify a change to the Foreman repository end to end before opening or updating a pull request."
---

# Verify a Foreman change

Use this before opening or updating a pull request on `comamitc/foreman`. It runs the repository's declared check locally, the same command CI runs, and checks the diff and the docs.

Foreman is Markdown plus two shell scripts. There is no package manifest, build step, linter config, or typecheck. The only declared check is the launch builder test suite.

## 1. Confirm the branch

```sh
git branch --show-current
git fetch origin main
git merge-base --is-ancestor origin/main HEAD && echo "up to date with main" || echo "behind main"
```

The branch must not be `main`. [AGENTS.md](../../../AGENTS.md) ("Do not edit `main` in place.") owns this.

## 2. Check the location and tools

```sh
pwd
id -u
awk --version | head -1
bash --version | head -1
```

- The checkout must be outside `/tmp`. Case S8 fails when the repository is under `/tmp`. Clone or copy it somewhere else, for example under your home directory, to run the suite.
- Run as a non-root user. The suite exits 2 with a `SETUP:` line as root.
- `awk` must be GNU awk. With mawk, TS1 and TC5 fail on timing because output is not flushed line by line. On Debian or Ubuntu: `sudo apt-get install -y gawk`, then put a directory holding a symlink named `awk` to `gawk` first on `PATH`.

## 3. Run the declared check, the same step CI runs

CI runs `bash scripts/test-launch.sh` on `ubuntu-latest` after `actions/checkout@v5`, per [.github/workflows/check.yml](../../../.github/workflows/check.yml). Run it locally:

```sh
bash scripts/test-launch.sh; echo "exit=$?"
```

Pass means exit 0, every case printed as `ok CASE`, and a final `PASS` line. A `FAIL CASE: REASON` line is a failure. A `SETUP:` line means the environment is wrong, not the code.

Optional syntax check of the scripts, which CI does not run:

```sh
bash -n scripts/launch.sh && bash -n scripts/test-launch.sh && echo syntax-ok
```

## 4. Check the diff

```sh
git diff --stat origin/main...HEAD
git diff origin/main...HEAD | grep -n $'\u2014' || echo "no em-dashes added"
git diff origin/main...HEAD | grep -nEi '(ghp_|gho_|github_pat_|sk-[a-z0-9]{20}|AKIA[0-9A-Z]{16}|BEGIN [A-Z ]*PRIVATE KEY)' || echo "no secret patterns"
```

- Only the intended files changed.
- No tokens, keys, or secrets.
- If the diff changes owner text that a procedure trace quotes, the trace is updated in the same diff. [CONTRIBUTING.md](../../../CONTRIBUTING.md) ("### Procedure trace refresh") owns this.
- Citations of repository text name a stable anchor that the target holds verbatim. [CONTRIBUTING.md](../../../CONTRIBUTING.md) ("## Rules") owns this.

## 5. Check Markdown links in changed files

```sh
for f in $(git diff --name-only origin/main...HEAD -- '*.md'); do
  d=$(dirname "$f")
  grep -oE '\]\([^)#]+' "$f" | sed 's/^](//' | grep -v '^http' | while read -r p; do
    [ -e "$d/$p" ] || echo "broken link in $f: $p"
  done
done
```

No output means every relative link target exists.

## 6. After pushing, confirm CI

```sh
git push -u origin HEAD
gh pr checks --watch
```

The `test-launch` job must pass on the pushed head. Do not merge the pull request. Merging needs Mitch's explicit yes.
