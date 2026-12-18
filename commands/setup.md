---
description: Set up (or re-apply) the keepwright quality architecture in this repo through an interactive wizard
argument-hint: '[--mode setup|audit|maintain]'
disable-model-invocation: true
allowed-tools: Read, Glob, Grep, Write, Edit, Bash(bun:*), Bash(git:*), Bash(gh:*), AskUserQuestion, Workflow
---

# keepwright setup

You are running the **keepwright** setup wizard in the user's CURRENT repository.
Drive it interactively but lean on the deterministic engine for the mechanical
work. You provide judgment and interaction; the scripts copy templates and
substitute placeholders; the workflows do the heavy parallel analysis.

Raw arguments: `$ARGUMENTS`

## Detected defaults (already run)

!`bun "${CLAUDE_PLUGIN_ROOT}/scripts/detect.ts" 2>/dev/null || echo '{"_error":"detector failed — bun missing? run setup manually"}'`

Treat the JSON above as **defaults**, not the final config.

**Stop here if `isGitRepo` is `false`.** Say so plainly and offer `git init`.
Everything below assumes git: the worker agent is installed with
`isolation: worktree` and cannot spawn without a repository, the hooks have
nothing to attach to, and the workflows have nothing to run on. Installing into
a directory that is not a repo produces a setup that looks complete and works
nowhere.

## Steps

1. **Map (large/existing repos only).** If the repo is non-trivial — lots of
   files, real code, unclear layers — enrich the defaults by running the
   brownfield mapping workflow (multi-agent, costs tokens; SKIP for small/empty
   repos): invoke the **Workflow** tool with
   `scriptPath: "${CLAUDE_PLUGIN_ROOT}/workflows/map-brownfield.js"` and merge its
   returned `stack`/`layers`/`deploy`/`criticalFiles`/`derivedPatterns` into the
   defaults.

2. **Wizard.** Use **AskUserQuestion** to let the user confirm/adjust, with the
   detected value pre-selected as the recommended option. Only ask about choices
   that detection left genuinely ambiguous:
   - **Stack** — confirm detected or correct it
   - **Deploy**: vercel | supabase-functions | docker-ghcr | npm-publish | static-pages | cloudflare-workers | none
     (`cloudflare-workers` is detected from a `wrangler.toml|json|jsonc` at the root)
   - **Runner**: keep the runner the repo already uses (self-hosted when it has one); never switch it
     to save time. The hosted runner enters only when the repo is public or fits the free quota, and that
     is stated to the user. Either way every job reads `runs-on` from the repository variable
     `CI_RUNS_ON` and falls back to `ubuntu-latest` when it is unset. For self-hosted, bring the runner
     up with `scripts/setup-self-hosted-runner.sh` and finish with the
     `gh variable set CI_RUNS_ON ...` line it prints; deleting the variable
     sends the repo back to GitHub-hosted runners without a PR.
   - **Auth** — oauth (subscription token, no metered cost) | apikey (pay per use)
   - **Critical files / custom validators** — optional, multi-select

3. **Write config.** Write the finalized config to `keepwright.config.json` at the
   repo root, conforming to `${CLAUDE_PLUGIN_ROOT}/schema/keepwright.config.schema.json`.
   Set `language` so GENERATED artifacts match the maintainer's language, while
   the plugin's own text stays English. Detection reads `language` from
   `~/.claude/settings.json`, a field Claude Code does not populate by default,
   so it usually comes back empty: when it does, ASK, rather than silently
   defaulting to English in a repo whose docs are written in another language.

4. **Apply (deterministic, creates files + git).** Confirm with the user first
   (this writes the constitution, rules, workflows, validators, hooks). Then run:
   `bun "${CLAUDE_PLUGIN_ROOT}/scripts/apply.ts" keepwright.config.json`
   The engine runs an anti-secret scan before writing. Report the
   created/skipped/updated summary it prints.

5. **Auth (Claude ↔ GitHub).** Tell the user to run **`/install-github-app`** in
   this repo and choose **subscription / OAuth** when prompted — that installs the
   GitHub App AND sets the `CLAUDE_CODE_OAUTH_TOKEN` secret in one step, replacing
   the old manual ritual. Fallback if the secret must be set by hand:
   `bash scripts/setup-oauth-secret.sh <owner>/<repo>`.
   Then, if issue triage is enabled (the default), seed its labels once:
   `bash scripts/seed-labels.sh <owner>/<repo>` (deterministic; the triage
   workflow itself never creates labels — see `.claude/rules/09-issue-triage.md`).

5b. **Fast flow (rails, merge, deploy).** The apply step installed the three merge rails
   (`scripts/classify-diff.sh` + `.keepwright/rails.conf`), the merge job and the deploy hooks.
   Fill the project's own parts with the user:
   - **Risk paths** in `.keepwright/rails.conf`: show the defaults (secrets, auth, payments, sending to a
     third party, infra, workflows, the gates) and add the project's own (`risk <word> <ERE>`), plus the
     `proof` path for database migrations.
   - **Observe first.** The config ships with `mode observe`: the merge job decides and logs
     "would merge" without merging. Run a few PRs, compare with what you would have decided, then set
     `mode enforce`.
   - **Branch protection.** Check it: `gh api repos/<owner>/<repo>/branches/<default>/protection`. A private
     repo on the free plan has none, and there `gh pr merge --auto` merges at once without waiting for the
     CI. keepwright therefore uses its own gate. `--auto` is only an option when the protection requires
     the checks.
   - **`AUTOMERGE_TOKEN`** (optional PAT in a repository secret): without it a merge by `GITHUB_TOKEN` starts no
     `push` workflow (the job dispatches the deploy workflow by hand) and a branch that is behind is not updated.
   - **Labels**: `bash scripts/seed-labels.sh <owner>/<repo>` creates `hold` and `migration-ok`.
   - **Deploy hooks** in `.keepwright/deploy.conf.sh`: `hook_install`, `hook_restart`, `hook_health` and the
     `SERVICES` paths, then `DEPLOY_CONFIGURED=1`. For a runtime on a machine, run `scripts/deploy-watch.sh`
     there (every 60 s, same script). Try it first with `bash scripts/deploy.sh --dry-run`.
   - **Customer-facing agent?** List its folders in `.keepwright/customer-facing.conf`: those files must use an
     API key through the AI Gateway, never a subscription login (observe mode until measured).

5c. **New project from scratch: Cloudflare mold.** For a repo with no code yet, offer the molds in
   `${CLAUDE_PLUGIN_ROOT}/templates/cloudflare/README.md` and default to the base mold (Workers + Hono,
   Vite + React or HTMX, D1 and Durable Objects; Rust only for a measured bottleneck). Do not copy
   Cloudflare's code: point at the official template, for example
   `npm create cloudflare@latest -- my-app --template=cloudflare/templates/vite-react-template`, then
   return to step 2 with `deploy: cloudflare-workers`. The second option is the **AI app mold**
   (`templates/cloudflare/ai-app/`: a skeleton with the wiring points of a WhatsApp attendant, and the rule
   that a customer-facing agent uses an API key through the AI Gateway). Check any Cloudflare name in the
   current docs before you write it. **Cost rule: a tool or service that brings a new cost does not enter a
   mold without the owner's decision**; the molds list what they left out for that reason.

6. **Derive patterns (optional, repos with real code).** Run the derive-patterns
   workflow (`scriptPath: "${CLAUDE_PLUGIN_ROOT}/workflows/derive-patterns.js"`) to
   mine the repo's design + writing voice and generate rules + validator specs.
   Write the returned rules into `.claude/rules/` and validator specs into
   `scripts/validators/`, then re-equalize CLAUDE.md (every rule needs a pointer).

7. **Verify.** Run the verify-setup workflow
   (`scriptPath: "${CLAUDE_PLUGIN_ROOT}/workflows/verify-setup.js"`) for adversarial
   parallel verification. Fix any `critical` issue before finishing.

8. **Smoke + catalog.** Optionally open a trivial test PR to confirm CI + AI
   review + auto-merge end-to-end, then catalog the run as `docs/lessons/L-000`.

## Rules of engagement

- **git is a precondition, not a detail.** Never run the apply step in a
  directory where `isGitRepo` is false.
- **English** for everything keepwright outputs about itself. **Generated
  artifacts** (CLAUDE.md prose, rule docs, messages) follow the user's `language`.
- Be **decisive** on technical defaults; only ask the user about genuine choices.
- The apply step is **idempotent** — safe to re-run; it reports what it skipped.
- Never proceed past step 4 without explicit confirmation (it touches git).
