# AI app on Cloudflare (WhatsApp attendant, reference design)

A skeleton with the wiring points, not a finished product. Pieces are named exactly as the Cloudflare docs
name them (checked 2026-12-18). Numbers that change (prices, limits) are NOT copied here: read them on the
linked page when you decide.

## Cost rule

**A tool or service that brings a new cost does not enter this mold without the owner's decision.** The mold
only uses what runs on the plan the project already pays, or what is billed by use that is already paid today
(the model through the AI Gateway, the Workers and D1 and Queues and R2 and Durable Objects of the existing plan,
the transcription that already runs on Groq). A piece that would add a bill is listed under "Left out on
purpose" with its reason, and comes back only with a written decision. The same rule is in `README.md` of the
plugin and in `CONTRIBUTING.md`.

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

## The wiring points

| # | Step | Piece and exact name | Where it is wired | Official docs |
|---|---|---|---|---|
| 1 | Webhook: verify the signature, answer 200, enqueue | Hono on the Worker; Queues producer `queues.producers[{binding,queue}]` | `src/index.ts` (`app.post("/webhook")`) | developers.cloudflare.com/queues/configuration/javascript-apis/ |
| 2 | Queue consumer: drop a repeated message by id, store media, hand it to the agent | `queues.consumers[{queue,max_batch_size,max_retries,dead_letter_queue}]`; handler `queue(batch, env, ctx)`; R2 `r2_buckets[{binding,bucket_name}]` | `src/index.ts` (`export default { fetch, queue }`) | same page; developers.cloudflare.com/workers/wrangler/configuration/ |
| 3 | Audio to text | **Groq** (the transcription that already runs today), called from the consumer with its key as a secret | `src/transcribe.ts` | the project's current Groq integration |
| 4 | Agent: one Durable Object per phone, history in SQLite, a "human took over" flag (the AI only records) | npm `agents` (0.x, pin the version), class `Agent<Env,State>`, `routeAgentRequest`, `getAgentByName(env.X, phone)`, `this.sql`, `this.setState`; `durable_objects.bindings[{name,class_name}]` and `migrations[{tag,new_sqlite_classes}]` | `src/agent.ts` | developers.cloudflare.com/agents/api-reference/agents-api/ and /routing/ |
| 5 | Knowledge base | The source the project already has, read from D1 (`d1_databases[{binding,database_name,database_id}]`) or from the existing system, until the owner decides on a search product | `src/knowledge.ts` | developers.cloudflare.com/d1/ |
| 6 | Model | Claude through the AI Gateway: base URL `https://gateway.ai.cloudflare.com/v1/{account_id}/{gateway_id}/anthropic`, key in `x-api-key`, gateway token in `cf-aig-authorization`; the fallback to another model is written in code (Universal endpoint, an array of `{provider,endpoint,headers,query}`) | `src/model.ts` | developers.cloudflare.com/ai-gateway/usage/providers/anthropic/ and /configuration/fallbacks/ |
| 7 | Tools, and human approval for a sensitive action | AI SDK `tool({ needsApproval })` inside `AIChatAgent` (`@cloudflare/ai-chat`). The AI SDK page marks it deprecated in favor of `toolApproval`: check which one your pinned version has | `src/tools.ts` | developers.cloudflare.com/agents/api-reference/chat-agents/ |
| 8 | Human panel on the same Durable Object | WebSocket with hibernation: `this.ctx.acceptWebSocket(ws)`, `webSocketMessage`, `webSocketClose`. Without hibernation the object is billed for the whole connection | `src/agent.ts` | developers.cloudflare.com/durable-objects/best-practices/websockets/ |
| 9 | Routines and long processes | The agent's own schedule or a Cron Trigger (`triggers.crons`); a long process is a message on the queue, retried by the consumer | `wrangler.jsonc`, `src/index.ts` | developers.cloudflare.com/queues/ |
| 10 | Log | The AI Gateway log (cost per conversation) and `wrangler tail` while debugging | none | developers.cloudflare.com/ai-gateway/ |

## Left out on purpose (new cost, needs the owner's decision)

| Piece | Why it is out |
|---|---|
| Whisper on Workers AI (`@cf/openai/whisper*`) | It is a new bill for work Groq already does. |
| Containers (ffmpeg conversion) | A new service with its own bill. |
| AI Search | Billing started 2026-12-01. |
| Vectorize | A new paid index; a search product comes back only with a decision. |
| Workflows | New billing for the long processes the queue already covers. |
| Workers Logs (`observability.enabled`) | New billing; the AI Gateway log and `wrangler tail` cover the need. |

## Cautions

- The Agents SDK is 0.x (0.37.1 on 2026-12-17): pin the exact version and re-read the API page on every bump.
- A Durable Object handles one message at a time: keep the handler short and move waiting to the queue.
- `wrangler rollback` is refused after a Durable Object class lifecycle change and when the target binds an R2
  bucket, KV namespace or queue that no longer exists. Ship those as their own PR on the gold rail.
- Not yet verified in the docs: the `exports` field syntax that replaces `migrations`, and `webSocketError`.
