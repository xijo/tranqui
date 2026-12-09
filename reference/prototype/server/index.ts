import express, { type NextFunction, type Request, type Response } from "express";
import { timingSafeEqual } from "node:crypto";
import { join } from "node:path";
import { StreamableHTTPServerTransport } from "@modelcontextprotocol/sdk/server/streamableHttp.js";
import {
  addCards, deleteCard, getCard, listTags, preview, review, searchCards, session, stats, updateCard,
  type Dir, type Mode,
} from "./cards.ts";
import { buildMcpServer } from "./mcp.ts";

const TOKEN = process.env.APP_TOKEN;
if (!TOKEN || TOKEN.length < 16) {
  console.error("APP_TOKEN fehlt oder ist kürzer als 16 Zeichen. Z.B.: APP_TOKEN=$(openssl rand -hex 24)");
  process.exit(1);
}
const PORT = Number(process.env.PORT ?? 3000);

const safeEq = (a: string, b: string) => {
  const x = Buffer.from(a), y = Buffer.from(b);
  return x.length === y.length && timingSafeEqual(x, y);
};
const bearer = (req: Request) => req.headers.authorization?.match(/^Bearer\s+(.+)$/i)?.[1] ?? "";

function auth(req: Request, res: Response, next: NextFunction) {
  if (safeEq(bearer(req), TOKEN!)) return next();
  res.status(401).json({ error: "unauthorized" });
}

const app = express();
app.disable("x-powered-by");
app.use(express.json({ limit: "2mb" }));

// ---------- REST für die PWA ----------
const api = express.Router();
api.use(auth);

const list = (v: unknown) => (typeof v === "string" && v ? v.split(",").map((s) => s.trim()).filter(Boolean) : undefined);
const wrap = (fn: (req: Request, res: Response) => unknown) => (req: Request, res: Response) => {
  try { const out = fn(req, res); if (out !== undefined) res.json(out); }
  catch (e: any) { res.status(400).json({ error: e.message ?? String(e) }); }
};

api.get("/stats", wrap(() => stats()));
api.get("/tags", wrap(() => listTags()));
api.get("/cards", wrap((req) => searchCards({
  q: req.query.q as string | undefined, tags: list(req.query.tags),
  limit: req.query.limit ? Number(req.query.limit) : undefined,
  offset: req.query.offset ? Number(req.query.offset) : undefined,
})));
api.get("/cards/:id", wrap((req, res) => getCard(Number(req.params.id)) ?? void res.status(404).json({ error: "not found" })));
api.post("/cards", wrap((req) => addCards(Array.isArray(req.body) ? req.body : req.body.cards ?? [req.body])));
api.patch("/cards/:id", wrap((req, res) => updateCard(Number(req.params.id), req.body) ?? void res.status(404).json({ error: "not found" })));
api.delete("/cards/:id", wrap((req) => ({ deleted: deleteCard(Number(req.params.id)) })));

api.get("/session", wrap((req) => session({
  mode: (req.query.mode as Mode) ?? "due", tags: list(req.query.tags), dirs: list(req.query.dirs) as Dir[] | undefined,
  limit: req.query.limit ? Number(req.query.limit) : undefined,
  newLimit: req.query.new ? Number(req.query.new) : undefined,
})));
api.get("/items/:id/preview", wrap((req) => preview(Number(req.params.id))));
api.post("/review", wrap((req) => {
  const { item_id, rating, answer, result } = req.body ?? {};
  if (![1, 2, 3, 4].includes(rating)) throw new Error("rating muss 1–4 sein");
  return review(Number(item_id), rating, answer, result);
}));

app.use("/api", api);

// ---------- MCP (Streamable HTTP, stateless) ----------
// Zwei Wege zur Auth:  Authorization: Bearer <APP_TOKEN>  auf /mcp
//                       oder geheime URL /mcp/<APP_TOKEN>  (für Clients ohne Header-Support, z.B. claude.ai-Connector)
async function handleMcp(req: Request, res: Response) {
  const server = buildMcpServer();
  const transport = new StreamableHTTPServerTransport({ sessionIdGenerator: undefined, enableJsonResponse: true });
  res.on("close", () => { transport.close(); server.close(); });
  try {
    await server.connect(transport);
    await transport.handleRequest(req, res, req.body);
  } catch (e) {
    console.error("MCP error", e);
    if (!res.headersSent) res.status(500).json({ jsonrpc: "2.0", error: { code: -32603, message: "internal error" }, id: null });
  }
}
const mcpMethodGuard = (req: Request, res: Response, next: NextFunction) =>
  req.method === "POST" ? next() : res.status(405).set("Allow", "POST").json({ error: "method not allowed" });

app.all("/mcp", mcpMethodGuard, auth, handleMcp);
app.all("/mcp/:secret", mcpMethodGuard, (req, res, next) =>
  safeEq(String(req.params.secret), TOKEN!) ? next() : res.status(404).end(), handleMcp);

// ---------- PWA ----------
app.use(express.static(join(import.meta.dirname, "..", "public"), {
  setHeaders: (res, path) => { if (path.endsWith("sw.js") || path.endsWith(".html")) res.set("Cache-Control", "no-cache"); },
}));

app.listen(PORT, () => console.log(`Vokabeltrainer läuft auf :${PORT}`));
