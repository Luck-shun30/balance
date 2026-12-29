# Evals

Moiety has no AI feature, so there is no model output to grade. What can be wrong is a
**number or label**: the ratio, the totals, a goal's state, an app's name. These evals check
those outputs against answers worked out by hand.

| Part | File |
| --- | --- |
| Golden dataset: 56 example days, 17 app names, each with a reason and the right answer | `golden.json` |
| Mock Screen Time: writes milestones and device reports the way the extensions do | `MockScreenTime` in `GoldenEvalTests.swift` |
| Runner: puts each day into the real code and compares every place that shows the total | `GoldenRunner` |
| 200 random days checked against a simple minute-by-minute counter | `GoldenEvalTests` |

Run them with the unit tests (Cmd-U), or alone:

    xcodebuild test -scheme Balance -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -only-testing:BalanceTests/GoldenEvalTests

The log prints a score for each area, such as `EVAL split time: 8/8`. Any wrong answer fails the run.

## When to add a case

- **A wrong number is reported:** add the day that shows it first, see it fail, then fix the code.
- **A rule changes:** change the answer and its `why` in the same commit.
- Work the answer out by hand. Never copy it from what the app prints.

## What they do not cover

Real Screen Time data, the live report's drawing and haptics need an iPhone. If an AI feature
is added later (for example, suggesting an app's class), reuse this layout: apps with a known
right class, a mock model first, then a score per area with a pass mark.
