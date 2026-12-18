# Cloudflare molds for new projects

`/keepwright:setup` offers these when the repo is new. Nothing here is copied from Cloudflare: each mold
points at the official template and says what keepwright adds on top (rails, merge, deploy, rollback).
Every name below was checked against the Cloudflare docs on 2026-12-18; Cloudflare moves fast, so re-check
a name in the linked page before you rely on it.

## Cost rule

A tool or service that brings a new cost does not enter a mold without the owner's decision. The molds use what runs on
the plan the project already pays; whatever would add a bill is listed as left out, with the reason.

## Base mold (default)

| Layer | Default | Leave it only when |
|---|---|---|
| API and webhook | TypeScript with Hono on a Worker, D1 and Queues | a task exceeds the Worker CPU limit |
| Heavy logic | a small Rust Worker called by service binding | a measured bottleneck exists; without one it stays TypeScript |
| UI | Vite with React, or HTMX for a simple panel, served by the Worker | never |
| Database | D1; a Durable Object with SQLite for concurrent writes per conversation or account | Hyperdrive with Postgres, only while a system is still leaving Supabase |

Start from the official template instead of copying it:

```
npm create cloudflare@latest -- my-app --template=cloudflare/templates/vite-react-template
```

Other official folders in `github.com/cloudflare/templates`: `d1-template`, `hello-world-do-template`
(Durable Objects), `react-router-hono-fullstack-template`, `workflows-starter-template`.

Then run `/keepwright:setup` in the new repo: stack `cloudflare-workers` is detected from `wrangler.jsonc`,
and the deploy workflow `deploy/cloudflare-workers.yml` (`wrangler deploy` on push to main, health proof,
`wrangler rollback` when the proof fails) is installed.

## AI app mold (second option)

An AI agent that answers customers, built only on Cloudflare. Skeleton and wiring points: `ai-app/`.
