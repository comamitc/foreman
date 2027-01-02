# Foreman empirical research

This page says how a new idea or request for Foreman gets checked: first against the written principles, then by measurement. It is contributor context and adds no procedure to a delivery. [PRODUCT.md](PRODUCT.md) ("## Goals") holds the numbers to move and [DESIGN.md](DESIGN.md) ("## Principles") holds the principles.

## Take the cheapest step that settles it

Product direction, money, permissions, removing something users see, and irreversible choices go to the maintainer. A test can inform that question but never settles it. For anything else:

1. **Quote a principle.** If one principle rejects every option but one, the question is settled. Quote it in the issue or pull request.
2. **Look at what already happened.** Past deliveries, reviews and event logs often hold the answer. Read a sample by hand; counts alone mislead.
3. **Run a small probe.** When the answer is a fact, such as what a tool prints or whether a check fails on a planted defect, run it once.
4. **Compare two versions.** When the question is whether a change to the rules makes deliveries better, run both versions on the same benchmark cases.
5. **Ask the maintainer** when none of these settles it.

A change that only deletes a repeated sentence needs step 1. A change that removes a safety step needs step 4.

## Comparing two versions

Before the first run, write down and lock with checksums:

- the one difference between the versions, each named by commit;
- the cases, including one where no difference is expected, and why each was picked;
- at least two runs of each case on each version, three when the decision matters;
- what counts as a wrong result, as checks a script can run;
- the decision rule: which numbers mean keep, and which mean change.

During the run, change neither the rule, the checks nor the cases. Run both versions at the same time, in shuffled order, under names that do not say what is tested. Rerun a delivery only when its environment failed, and list it. A stop to ask a question counts as a result.

After the run, apply the rule as written. Then read every stop and every wrong result, and read the code changes without knowing which version made them. Anything noticed only afterwards is an idea for the next test, not a result.

Report the number of runs, the spread, what was not measured, and every result that went against the expectation. An outcome that is the same on both versions at the top of the scale shows no large loss; it does not show that there is none.

## Worked example: is plan review needed for small fixes?

**Idea.** Plan review takes time, and code review follows it anyway. We expected small fixes to go faster without it and lose nothing.

**Setup, 2027-01-01.** Version A was Foreman at `7e86223`. Version B was the same commit without plan review and the planning correction after it, on an unpublished branch at `5fdb4d5`. The maintainer keeps the locked rule, its checksums and the raw runs; they are not in this repository. Six small Python fixes, three runs each on both versions: 36 deliveries. In five cases plan review had found a real problem before. The sixth was the control.

**Rule, locked first.** Keep plan review if any one of these is true:

1. B marks a wrong fix ready in a case where A does not.
2. B finishes at least 2 fewer of its 18 deliveries.
3. A passes at least 4 more of the 12 hardest edge checks.
4. B is less than 10% faster.

**Result.**

| Measure | A, with plan review | B, without |
| --- | --- | --- |
| Finished and correct | 17 of 18 | 17 of 18 |
| Wrong fix marked ready | 0 | 1 |
| Median time | 27.1 min | 26.6 min |
| Fix rounds after code review | 2 | 6 |
| Hardest edge checks passed | 3 of 12 | 6 of 12 |

Conditions 1 and 4 were true, so plan review stays. **The expectation was wrong.** Removing the step saved 1.8%. B also needed three times as many fix rounds, which suggests the work moved to code review instead of going away.

**What reading the runs added.**

- B's wrong fix hangs only when the clock reads about 2^100 seconds, which no real clock does. The rule counted it, so it counts. Condition 4 alone gives the same decision.
- A's one unfinished delivery stopped to ask about a refill rate of 1e-310. Extreme values also caused several fix rounds. That led to the default D1 in [DESIGN.md](DESIGN.md) ("### D1. Cover realistic inputs").
- The three simpler cases were faster without plan review and the other three slower. The rule did not ask that, so it is an idea to test, not a finding.

**Limits.** Three runs for each case is few. The benchmark holds small Python fixes that both versions nearly always get right, so a small loss of quality would not show. It says nothing about larger work.
