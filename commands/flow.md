---
description: Measure the fast flow, per rail: opened, CI green, merged and live, with the median and p90
argument-hint: '[--days 7]'
disable-model-invocation: true
allowed-tools: Bash(bash:*), Bash(gh:*), Read
---

# keepwright flow

Report how long PRs take in THIS repo, from opened to live, per merge rail (express, standard, gold).

## Measurement (already run)

!`bash scripts/flow-measure.sh $ARGUMENTS 2>&1 || echo "flow-measure failed: is scripts/flow-measure.sh installed? run /keepwright:setup"`

Sources: `gh` for the PRs and their checks, and the deploy times from the deploy log
(`<state dir>/deploy.log`, written by `scripts/deploy.sh`) plus the successful runs of the deploy workflow.

## Steps

1. Show the table above as is, then one sentence: is the **express rail median from opened to live 10 minutes or less**?
2. Name the slowest stage per rail (`open>green`, `green>merge`, `merge>live`) and what usually causes it:
   - `open>green` is the CI (runner queue, a slow job, a flaky test);
   - `green>merge` is the merge job (a check still pending, `hold`, a branch behind and no `AUTOMERGE_TOKEN`);
   - `merge>live` is the deploy (a slow hook, no deploy workflow, a `no_live` count above zero).
3. A `no_live` above zero means PRs that merged with no deploy after them: say whether that is expected (a docs repo) or a gap.
4. Do not change anything. Offer the one fix that moves the median the most.

English for keepwright's own output.
