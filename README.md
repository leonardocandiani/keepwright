<!-- readme-padrao:header -->
<!-- Banner -->
<div align="center">
  <img src="https://capsule-render.vercel.app/api?type=waving&color=0:0d1117,50:1a1a2e,100:00d9ff&height=200&section=header&text=keepwright&fontSize=54&fontColor=ffffff&animation=fadeIn&fontAlignY=36&desc=Quality%20architecture%20for%20any%20git%20repo%2C%20kept%20true&descAlignY=58&descSize=16" alt="keepwright" width="100%" />
</div>

<!-- Typing -->
<div align="center">
  <img src="https://readme-typing-svg.demolab.com?font=JetBrains+Mono&weight=600&size=21&duration=2800&pause=900&color=00d9ff&center=true&vCenter=true&width=840&lines=Quality+architecture+for+any+git+repo%2C+kept+true;Constitution%2C+rules%2C+CI+and+AI+PR+review+in+one+plugin;Derives+your+patterns+and+turns+them+into+validators;Set+up+once%2C+audited+over+time" alt="Quality architecture for any git repo, kept true" />
</div>

<div align="center">

  <br>
  <img src="assets/keepwright-forge.gif" alt="keepwright" width="300" />
  <br><br>

  <p><strong>Set up and keep a high-quality engineering architecture in any git repo.</strong></p>

  <p>
    <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-00d9ff?style=for-the-badge" alt="License: MIT" /></a>
    <a href="https://docs.claude.com/en/docs/claude-code"><img src="https://img.shields.io/badge/Made%20for-Claude%20Code-D97757?style=for-the-badge&logo=anthropic&logoColor=white" alt="Made for: Claude Code" /></a>
    <img src="https://img.shields.io/badge/runtime-Bun%20or%20Node%2018%2B-1a1a2e?style=for-the-badge&logo=bun&logoColor=white" alt="runtime: Bun or Node 18+" />
    <a href="https://github.com/leonardocandiani/keepwright/pulls"><img src="https://img.shields.io/badge/PRs-welcome-1a1a2e?style=for-the-badge" alt="PRs: welcome" /></a>
  </p>

  <p>
    <a href="#requirements">Requirements</a> •
    <a href="#install">Install</a> •
    <a href="#commands">Commands</a> •
    <a href="#workflows">Workflows</a> •
    <a href="#skills-agents">Skills & agents</a> •
    <a href="#cleaning-without-deleting">Cleaning without deleting</a> •
    <a href="#three-layers">Three layers</a> •
    <a href="#license">License</a>
  </p>
</div>

<br>

> **keepwright** is a Claude Code plugin that implants a constitution, structured rules, GitHub Actions with AI PR review, portable validators and git hooks into any repo, then keeps auditing it so the architecture stays true instead of rotting.

> Not affiliated with or endorsed by Anthropic. "Claude" and "Claude Code" are Anthropic trademarks.

## What it is

```yaml
product:  Claude Code plugin for engineering quality architecture
installs: CLAUDE.md constitution · rules/ · validators · git hooks · GitHub Actions
ci:       CI, merge rails (express, standard, gold), automatic merge on green CI, AI review on gold only, continuous deploy with rollback
keeps:    /keepwright:audit, :review, :tidy, :overhaul, :flow against derived patterns
derives:  multi-agent workflows mine your design and writing-voice patterns
runtime:  bun or Node 18+ (npx tsx); hooks in bash; macOS and Linux (WSL on Windows)
auth:     OAuth token from the macOS Keychain, set as a repo secret
license:  MIT
```

<!-- /readme-padrao:header -->

A Claude Code plugin that implants a constitution, structured rules, GitHub
Actions (CI, AI PR review on the risky rail, `@claude` mention, automatic merge on a
green CI, continuous deploy with rollback), portable
validators, and git hooks, detecting your stack and adapting. After setup it
keeps maintaining: it audits the repo and uses multi-agent workflows to derive
your design and writing-voice patterns, then turns them into rules and validators.

## Requirements

A git repository, and `bun` (or Node 18+ with `npx tsx`) for the engine and the
validators. The scaffolded hooks and helper scripts are bash, and
`setup-oauth-secret.sh` reads the macOS Keychain, so **macOS and Linux are the
supported hosts**; on Windows, use WSL. The generated GitHub Actions run on
`ubuntu-latest` by default and do not depend on your machine.

## Install

Run each `/plugin` command on its own: don't paste both at once.

**1. Add the marketplace**

```
/plugin marketplace add leonardocandiani/keepwright
```

**2. Install the plugin**

```
/plugin install keepwright
```

**3. Reload to activate**

```
/reload-plugins
```

Loads keepwright's commands, skills, and agents into the current session, no Claude Code restart needed.

## Commands

| Command | What it does |
|---------|--------------|
| `/keepwright:setup` | Interactive wizard. Detects the stack and installs the full architecture. |
| `/keepwright:audit` | Checks integration coverage of an existing repo against the architecture. |
| `/keepwright:review` | Compares repo state against the patterns derived from your code and docs. |
| `/keepwright:clean` | Fix until clean: an independent reviewer reads the diff, each accepted finding becomes a failing test and then a fix, at most 3 rounds. What is left goes in the PR body under `## Não resolvido`; `validate-pr-fix-rounds.ts` rejects a body that says clean with an open item. Runs on the logged-in subscription. |
| `/keepwright:tidy` | Non-destructive cleanup of a cluttered repo. Proves what is junk, duplicated, orphaned or misplaced through an import graph and git history, then quarantines it into `.attic/` instead of deleting it. Every operation is reversible from a manifest, and the whole run is documented under `.keepwright/tidy/`. |
| `/keepwright:flow` | Measures the fast flow: per merged PR, opened, CI green, merged and live, with the median and p90 per rail. Target: a median of 10 minutes or less from opened to live on the express rail. |
| `/keepwright:overhaul` | Full-repo overhaul orchestrator: parallel recon, a grilling interview, architecture by a frontier model, execution delegated to cheaper models, lessons catalyzed into rules. Every phase emits an artifact in `.overhaul/`, so work resumes across sessions and models. Use it to refactor, modernize, or clean up an existing repo end to end. |

## Workflows

Multi-agent orchestration the commands run under the hood: each fans out parallel agents and synthesizes the result. You normally don't call these directly (the commands trigger them), but they're invocable on their own for advanced use:

| Workflow | What it does | Triggered by |
|----------|--------------|--------------|
| `/keepwright:map-brownfield` | Parallel read-only analysis of a large repo, synthesized into a config enrichment. | `setup` (large repos) |
| `/keepwright:derive-patterns` | Mines the repo's design + writing-voice patterns into rules and validator specs. | `setup`, `review` |
| `/keepwright:verify-setup` | Adversarially verifies a fresh setup in parallel: secrets, equalization, workflow YAML, validators, the P1 to P5 hierarchy. | `audit --deep` |

## Skills & agents

- **Skills**: `keepwright` (the methodology behind the wizard), `pr-review` (the review procedure the CI calls as `/pr-review #N`), `tidy` (non-destructive repo cleanup: scan → charter → plan → apply → report → catalysis, with artifacts under `.keepwright/tidy/`), and `overhaul` (the full-repo overhaul orchestrator: recon → grilling → architect specs → delegated execution → catalysis, with artifacts under `.overhaul/`).
- **Agents**: `design-auditor` and `voice-auditor`: read-only auditors that inspect the repo's design and writing-voice dimensions.

## Cleaning without deleting

`/keepwright:tidy` is the answer to a repo that has silently filled up with
backup files, committed build output, byte-identical duplicates, modules nothing
imports any more, and a root directory nobody can read.

It never deletes. The engine knows exactly three operations, and none of them
destroys bytes: `quarantine` moves a file into `.attic/<date>/` with its original
path preserved, `untrack` drops a path from the index while the file stays on
disk, and `move` relocates a file. It refuses to run on the default branch or on
a dirty tree, and it writes a `MANIFEST.json` holding the exact inverse of every
operation, so `--undo <manifest> --apply` puts the repo back byte for byte.

What makes it more than a filename heuristic is the evidence. `tidy-scan.ts`
builds an import graph over the repo's own sources and walks it from the real
entry points (framework routes with or without `src/`, config and test files,
edge functions, anything with a shebang, anything `package.json` or a CI workflow
executes), then combines that with git history and a textual mention sweep. A
file is only called an orphan when no entry point reaches it, nothing imports it,
and no tracked file even names it. Everything else is reported as a question, not
an action. The scanner is deliberately biased toward calling things used: a false
"still in use" costs a line of output, a false "unused" costs someone their code.

## Three layers

- **Wizard** (`/keepwright:setup`): an interactive command that detects git,
  stack (Node/Deno/Python/etc), Claude config, and existing CI, then installs
  the constitution, rules, workflows, validators, and hooks. Destructive steps
  ask for explicit approval.
- **Engine**: the deterministic part: portable validators and git hooks that
  run the same way on every machine and in CI. No model in the loop, no flaky
  output.
- **Workflows**: multi-agent orchestration that audits an existing repo, derives
  its design and writing-voice patterns, and writes them back as rules and
  validators.

## What it installs

- **Constitution**: `CLAUDE.md` as an equalized index of the rules, with the
  always-loaded invariants inline.
- **Rules**: `.claude/rules/`: invariants, pipeline equalization, the P1 to P5
  epistemic hierarchy, PR flow, lesson catalysis, parallel work streams, safe
  merge, empirical proof before merge, and issue triage.
- **GitHub Actions**: `ci.yml` (type-check, lint, validators), `pr-auto-review.yml`
  (heuristics on every PR, the Claude review over OAuth on the gold rail only),
  `claude-mention.yml` (`@claude` on demand), `pr-auto-merge.yml` (merges on a
  green CI, on every rail), `deploy-main.yml` (the merge starts the deploy, with
  a health proof and an automatic rollback), `issue-triage.yml` (advisory labels
  via free GitHub Models), and a deploy template picked by stack (including
  Cloudflare Workers).
- **Issue triage**: new issues are classified by GitHub Models (free in Actions,
  no secret) and get advisory labels + a summary comment, deterministically. It
  never closes, assigns, or merges (least-privilege by construction, so a prompt
  injection in an issue body cannot reach code or secrets). Ships with issue
  templates and `scripts/seed-labels.sh`. Turn it off with `"issues": { "triage":
  "off" }`.
- **Validators**: portable TypeScript checks: secret scanning, CLAUDE.md sync,
  epistemic-hierarchy gate, empirical-proof gate, webhook-active check.
- **Hooks**: lefthook (pre-commit validators + type-check, conventional
  commit-msg, force-push guard on main) plus structure and TODO generators.

## Auth

The AI workflows use `CLAUDE_CODE_OAUTH_TOKEN`. Run `/install-github-app` and
pick the subscription/OAuth option: it wires the token for you. Without the
secret, the AI jobs skip gracefully. An API key is a documented fallback, not
recommended.

If you need to set the secret by hand, `scripts/setup-oauth-secret.sh
<owner>/<repo>` reads the token from the macOS Keychain or
`CLAUDE_CODE_OAUTH_TOKEN`, validates its shape, and sets it without mangling.

## Fast flow: rails, merge, deploy

A PR is not slow because of its code, it is slow because every PR pays the price of the riskiest one. The
flow below makes the diff pick the price. The control did not go away, it moved from a person's attention
to checks that run on every PR.

| Rail | When | Merge | AI review |
|---|---|---|---|
| **express** | up to 3 files and 150 lines, no risk path | automatic on a green CI | none |
| **standard** | everything else with no risk path | automatic on a green CI | none |
| **gold** | touches a risk path: secrets, auth, payments, sending to a third party, infra, workflows, the gates themselves | automatic on a green CI, with a notice after the merge and the rollback command ready | only when the PR has no verified contract |
| gold, **proof path** | a database migration | only with the label `migration-ok` (proved on a copy first) | as gold |

- **Rails and risk paths** live in `.keepwright/rails.conf`, read by `scripts/classify-diff.sh` (plain bash, any stack). The
  policy is read from the default branch, so a PR that edits it is judged by the version already merged.
- **Merge** is `scripts/automerge.sh` + `scripts/automerge-gate.sh`: a gate that checks every check of the head, ties the
  merge to the SHA the CI tested, updates a branch that is behind, and skips (never errors) when anything is off.
  It does not use `gh pr merge --auto`, which merges at once on a private repository without branch protection
  with required checks. `hold` keeps a PR out, `AUTOMERGE=off` is the kill switch, and `mode observe` in the
  config logs "would merge" without acting: a new rule starts there.
- **Contract** (gold without the AI review): `.keepwright/contracts/<name>.contract` names a strict type check, a schema
  validated at the border, and a risk test that must fail on the old code. `scripts/contract-check.sh` proves it by machine.
- **Deploy**: the merge starts it. `scripts/deploy.sh` restarts only the services the diff touched (paths in
  `.keepwright/deploy.conf.sh`), runs the health proof, and puts the previous version back by itself if the proof fails.
  `--rollback` goes back one deploy, `--dry-run` prints the plan. For a runtime on a machine, `scripts/deploy-watch.sh`
  checks the tip of main every 60 s with `git ls-remote` and runs the same script, with no inbound webhook and no new secret.
- **Measure**: `/keepwright:flow` (or `bash scripts/flow-measure.sh`) shows opened, CI green, merged and live per PR, with the
  median and p90 per rail.
- **Runner**: unchanged. CI keeps the runner the repo already has (self-hosted when it has one) through `CI_RUNS_ON`; the hosted
  runner enters only for a public repo or one inside the free quota, and the setup says so.
- **New project on Cloudflare**: Workers + Hono, Vite + React or HTMX, D1 and Durable Objects, by pointing at the official
  `cloudflare/templates`, plus a `cloudflare-workers` deploy variant (`wrangler deploy`, health proof, `wrangler rollback`).

**Cost rule.** A tool or service that brings a new cost does not enter a keepwright mold without the owner's decision. The molds
only use what runs on the plan the project already pays, and each one lists what it left out for that reason.

Run `/keepwright:audit` to see whether a repo has the three rails: it classifies synthetic diffs with the installed classifier
and reports each rail that is not reachable. Detail in `templates/rules/07-safe-merge.md.template`.

## License

MIT. See [LICENSE](LICENSE) and [AUTHORS.md](AUTHORS.md).

<!-- readme-padrao:footer -->
<br>

---

<div align="center">
  <p><strong>Built by <a href="https://github.com/leonardocandiani">Leonardo Candiani</a></strong> · More projects at <a href="https://github.com/leonardocandiani?tab=repositories">github.com/leonardocandiani</a></p>
  <p>Leonardo Candiani builds AI agents that talk, decide and close deals. Cofounder of SixQuasar, operating Proteauto, SegSmart and IACall end to end.</p>
  <a href="https://leonardocandiani.com.br">
    <img src="https://img.shields.io/badge/-Website-0d1117?style=for-the-badge&logo=safari&logoColor=00d9ff" alt="Website" />
  </a>
  <a href="https://github.com/leonardocandiani">
    <img src="https://img.shields.io/badge/-GitHub-0d1117?style=for-the-badge&logo=github&logoColor=00d9ff" alt="GitHub" />
  </a>
  <a href="https://instagram.com/leonardocandiani">
    <img src="https://img.shields.io/badge/-Instagram-E4405F?style=for-the-badge&logo=instagram&logoColor=white" alt="Instagram" />
  </a>
  <a href="https://youtube.com/@oleonardocandiani">
    <img src="https://img.shields.io/badge/-YouTube-FF0000?style=for-the-badge&logo=youtube&logoColor=white" alt="YouTube" />
  </a>
</div>

<br>

<div align="center">
  <img src="https://capsule-render.vercel.app/api?type=waving&color=0:00d9ff,50:1a1a2e,100:0d1117&height=120&section=footer&text=Thanks%20for%20stopping%20by&fontSize=18&fontColor=ffffff&fontAlignY=72" alt="Thanks for stopping by" width="100%" />
</div>
<!-- /readme-padrao:footer -->
