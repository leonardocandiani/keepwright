# AI app on Cloudflare (WhatsApp attendant, reference design)

A skeleton with the wiring points, not a finished product. Pieces are named exactly as the Cloudflare docs
name them (checked 2026-12-18). Numbers that change (prices, limits) are NOT copied here: read them on the
linked page when you decide. Figures for Whisper, Containers and Workers Builds are pending a separate
measurement and are left out on purpose.

## The rule: subscription login vs API key

- **Subscription login (Claude Code or Codex): internal work only.** A session, a review, a PR, a team agent.
- **API key, through the AI Gateway: required for any agent that serves a customer** (the WhatsApp attendant,
  a support bot, a public endpoint that calls a model). The cost per conversation is then measured in the AI
  Gateway log.

Why: Anthropic's terms (code.claude.com/docs/en/legal-and-compliance, read 2026-12-18) say that developers
building products or services on Claude, including with the Agent SDK, "should use API key authentication
through Claude Console or a supported cloud provider", and that Anthropic does not permit routing requests
"through Free, Pro, Max, or Ultra plan credentials on behalf of their users". Re-read the page before you
change anything near this rule.

keepwright enforces it with `scripts/validators/validate-no-subscription-login.ts`. It scans the paths in
`.keepwright/customer-facing.conf` (defaults: `customer-facing/`, `src/customer-facing/`, `src/atendimento/`,
`workers/atendimento/`) for `CLAUDE_CODE_OAUTH_TOKEN`, OAuth-style tokens, the `~/.claude` home, `claude -p`,
and the Agent SDK with neither `ANTHROPIC_API_KEY` nor the AI Gateway route. It starts in `mode observe`
(warns, exit 0); switch to `mode enforce` after the log of a few PRs matches what you would have decided.

## The ten wiring points

| # | Step | Piece and exact name | Where it is wired | Official docs |
|---|---|---|---|---|
| 1 | Webhook: verify the signature, answer 200, enqueue | Hono on the Worker; Queues producer `queues.producers[{binding,queue}]` | `src/index.ts` (`app.post("/webhook")`) | developers.cloudflare.com/queues/configuration/javascript-apis/ |
| 2 | Queue consumer: drop a repeated message by id, store media, hand it to the agent | `queues.consumers[{queue,max_batch_size,max_retries,dead_letter_queue}]`; handler `queue(batch, env, ctx)`; R2 `r2_buckets[{binding,bucket_name}]` | `src/index.ts` (`export default { fetch, queue }`) | same page; developers.cloudflare.com/workers/wrangler/configuration/ |
| 3 | Audio to text | Workers AI binding `ai:{binding:"AI"}`, model `@cf/openai/whisper-large-v3-turbo` (`audio` as base64 or `{body,contentType}`) or `@cf/openai/whisper`. Heavy conversion goes to a Workflow or a Container | `src/transcribe.ts` | developers.cloudflare.com/workers-ai/models/whisper-large-v3-turbo/ |
| 4 | Agent: one Durable Object per phone, history in SQLite, a "human took over" flag (the AI only records) | npm `agents` (0.x, pin the version), class `Agent<Env,State>`, `routeAgentRequest`, `getAgentByName(env.X, phone)`, `this.sql`, `this.setState`; `durable_objects.bindings[{name,class_name}]` and `migrations[{tag,new_sqlite_classes}]` | `src/agent.ts` | developers.cloudflare.com/agents/api-reference/agents-api/ and /routing/ |
| 5 | Knowledge base | AI Search (`ai_search[{binding,instance_name}]`, `.search()`) to start; Vectorize (`vectorize[{binding,index_name}]`) when you need your own cut and ranking | `src/knowledge.ts` | developers.cloudflare.com/ai-search/usage/workers-binding/ |
| 6 | Model | Claude through the AI Gateway: base URL `https://gateway.ai.cloudflare.com/v1/{account_id}/{gateway_id}/anthropic`, key in `x-api-key`, gateway token in `cf-aig-authorization`; the fallback to another model is written in code (Universal endpoint, an array of `{provider,endpoint,headers,query}`) | `src/model.ts` | developers.cloudflare.com/ai-gateway/usage/providers/anthropic/ and /configuration/fallbacks/ |
| 7 | Tools, and human approval for a sensitive action | AI SDK `tool({ needsApproval })` inside `AIChatAgent` (`@cloudflare/ai-chat`). The AI SDK page marks it deprecated in favor of `toolApproval`: check which one your pinned version has | `src/tools.ts` | developers.cloudflare.com/agents/api-reference/chat-agents/ |
| 8 | Human panel on the same Durable Object | WebSocket with hibernation: `this.ctx.acceptWebSocket(ws)`, `webSocketMessage`, `webSocketClose`. Without hibernation the object is billed for the whole connection | `src/agent.ts` | developers.cloudflare.com/durable-objects/best-practices/websockets/ |
| 9 | Routines and long processes | The agent's own schedule or a Cron Trigger (`triggers.crons`); a long process or a wait for a reply is a Workflow (`WorkflowEntrypoint`, `run(event, step)`, `step.do`, `step.sleep`, `step.waitForEvent`; `workflows[{binding,name,class_name}]`) | `src/flow.ts` | developers.cloudflare.com/workflows/build/workers-api/ |
| 10 | Logs | `observability.enabled` (Workers Logs) and the AI Gateway log | `wrangler.jsonc` | developers.cloudflare.com/workers/wrangler/configuration/ |

## Cautions

- The Agents SDK is 0.x (0.37.1 on 2026-12-17): pin the exact version and re-read the API page on every bump.
- A Durable Object handles one message at a time: keep the handler short and move waiting to a Workflow.
- `wrangler rollback` is refused after a Durable Object class lifecycle change and when the target binds an R2
  bucket, KV namespace or queue that no longer exists. Ship those as their own PR on the gold rail.
- AI Search, Workers Logs and Workflows have new billing: read the pricing pages before you size anything.
- The Cloudflare docs show different Whisper prices on the pricing page and on the model pages. Use the pricing page, and measure with real WhatsApp audio in Portuguese before you standardize.
- Not yet verified: when the docs prefer Vectorize over AI Search, the `exports` field syntax that replaces `migrations`, and `webSocketError`.

## Before you standardize (open measurements)

Whisper on real WhatsApp audio in Portuguese; ffmpeg in a Container; PR-to-live time with Workers Builds.
