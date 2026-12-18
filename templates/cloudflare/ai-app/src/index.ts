// Skeleton: the order of the wiring points of README.md. Each WIRE comment names the step and the doc to read.
import { Hono } from "hono";

type Env = {
  INBOX: Queue;
  MEDIA: R2Bucket;
  AI: Ai;
  CONVERSATION: DurableObjectNamespace;
  WEBHOOK_SECRET: string;
  AI_GATEWAY_URL: string; // https://gateway.ai.cloudflare.com/v1/<account_id>/<gateway_id>/anthropic
  ANTHROPIC_API_KEY: string; // an API key, never a subscription login (see README, the rule)
  CF_AIG_TOKEN: string;
};

const app = new Hono<{ Bindings: Env }>();

app.post("/webhook", async (c) => {
  // WIRE 1: verify the provider signature with c.env.WEBHOOK_SECRET, then answer 200 at once.
  const body = await c.req.json();
  await c.env.INBOX.send(body);
  return c.text("ok", 200);
});

export default {
  fetch: app.fetch,
  async queue(batch: MessageBatch<unknown>, env: Env): Promise<void> {
    for (const msg of batch.messages) {
      // WIRE 2: drop a repeated message by its id, store media in env.MEDIA, then hand it to the agent of that phone.
      // WIRE 3: audio goes to env.AI.run("@cf/openai/whisper-large-v3-turbo", { audio: <base64> }).
      // WIRE 4: const agent = await getAgentByName(env.CONVERSATION, <phone>); await agent.<method>(msg.body);
      msg.ack();
    }
  },
};

// WIRE 4 and 8: export class Conversation extends Agent<Env, State> { ... } with this.sql, this.setState and hibernating WebSockets.
// WIRE 9: export class LongFlow extends WorkflowEntrypoint<Env, Params> { async run(event, step) { ... } }
