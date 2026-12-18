---
description: Fix until clean. An independent reviewer reads the diff, each accepted finding becomes a failing test and then a fix, up to 3 rounds; what is left goes in the PR body under "## Não resolvido"
argument-hint: '[base branch, default origin/main]'
disable-model-invocation: true
allowed-tools: Read, Glob, Grep, Edit, Write, Agent, Bash(git:*), Bash(gh:*), Bash(bash:*), Bash(bun:*), Bash(npx:*)
---

# keepwright clean

Self-review that fixes what it finds before a human looks. It reuses what the repo already has: the
reviewer follows `REVIEW.md` and the `pr-review` skill, the fix follows the contract flow (a test that fails on
the old code), and the body is checked by `scripts/validators/validate-pr-fix-rounds.ts`. No new engine, no API key.

Base: `$ARGUMENTS` (default `origin/main`). Work on the branch of the PR, never on `main`.

## Why a command

It edits code and is started by its author, so it is a user command like `/keepwright:review`; `pr-review`
stays read-only in CI.

## The loop (at most 3 rounds)

1. **Reviewer, never the implementer.** Pick one, in this order:
   - the `autoreview` skill with an engine that is not the one that wrote the diff
     (`autoreview --mode branch --base <base> --engine <other>`), when it is installed;
   - otherwise a read-only subagent (`Agent` with a read-only reviewer type such as `reviewer`, or `general-purpose` told not to edit; a fresh context that did
     not write the diff, on a different model when one is available) told to run the `pr-review` procedure on `git diff <base>...HEAD`.
   Both run on the logged-in subscription (Claude Code or Codex login). Never use an API key or a paid service.
2. **Triage each finding** against the real code: accept it only when the current diff introduces it. A
   speculative one is rejected with a reason; a real one outside this PR's scope goes to `## Não resolvido`.
3. **Test first.** Each accepted finding gets a test that fails on the current code. Run it and see it fail.
4. **Then the fix**, small, at the root. Run the test and the repo's proofs (`bash scripts/validators/run-all.sh`,
   the tests of the touched area) and read the output.
5. **Review again** with a fresh reviewer call on the new diff. Findings found again count as the next round.
6. **Stop** when a round returns no accepted finding, or after round 3. Round 4 does not exist.

## The PR body

Add the record to the PR body, before `gh pr create` / `gh pr edit --body`:

```
## Rodadas de revisão
- Rodada 1: 3 achados, 2 aceitos (teste que falhou, depois a correção), 1 rejeitado (motivo).
- Rodada 2: 1 achado aceito, corrigido.

## Não resolvido
- src/pay/retry.ts:42 retry sem teto (fora do escopo deste PR)
```

Rules:

- Any "rodada N" needs a `## Não resolvido` section. Write `Nenhum` under it when nothing is left.
- Never write "limpo", "clean", "sem achados" or "no findings" in the body while that section lists an item. Say
  "N itens em aberto" instead.
- Never mention a round above 3.

Convention, not checked by a machine: one open finding per line, with file and line; each accepted finding had a
test that failed first.

After `gh pr edit --body` the CI check does not rerun by itself (the workflow has no `edited` trigger): push or
reopen to get a fresh run. Check the body before publishing: `bun scripts/validators/validate-pr-fix-rounds.ts --body-file <file>`. CI runs the
same check on every PR (`PR_BODY`).

## Limits

The reviewer's output is advisory and is itself unproven. Say "no accepted findings in the last round",
and only when nothing is left open; it never means that the diff is correct: the repo's tests and the empirical proof still decide.
