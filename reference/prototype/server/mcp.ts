import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { z } from "zod";
import { addCards, deleteCard, getCard, listTags, searchCards, stats, updateCard, weakCards } from "./cards.ts";

const json = (data: unknown) => ({ content: [{ type: "text" as const, text: JSON.stringify(data, null, 2) }] });

const cardSchema = z.object({
  es: z.string().describe(
    "Spanische Seite. Vokabel: Wort/Phrase mit Artikel bei Substantiven ('el coche'). Alternativen mit '; ' trennen ('el coche; el carro'). " +
    "Lückentext: ganzer spanischer Satz, Lücken in {{…}}, alternative Lösungen mit | ('Yo {{tengo}} dos hermanos.', 'Ella {{es|está}} …')."
  ),
  de: z.string().describe("Deutsche Seite. Vokabel: Übersetzung (Alternativen mit '; '). Lückentext: Übersetzung des ganzen Satzes."),
  hint: z.string().optional().describe("Kurzer Hinweis, der beim Abfragen sichtbar ist, z.B. '(tener)' oder 'unregelmäßig, 1. Pers. Sg.'"),
  notes: z.string().optional().describe("Notiz, die erst nach dem Antworten gezeigt wird (Grammatik, Eselsbrücke)."),
  tags: z.array(z.string()).optional().describe("Tags, kleingeschrieben mit Bindestrich, z.B. ['lektion-4','verb','unregelmaessig']"),
  directions: z.array(z.enum(["es_de", "de_es"])).optional().describe("Nur Vokabeln: abzufragende Richtungen, Default beide."),
});

export function buildMcpServer() {
  const server = new McpServer(
    { name: "vokabeltrainer", version: "0.1.0" },
    {
      instructions:
        "Spanisch-Vokabeltrainer (Lernender: Deutsch-Muttersprachler, Niveau A1). " +
        "Vor dem Anlegen mit list_tags vorhandene Tags prüfen und wiederverwenden. Duplikate (gleiche es-Seite) werden übersprungen. " +
        "Für Verben/Grammatik lieber Lückentexte mit {{…}} anlegen als nackte Vokabeln; Satzbeispiele kurz und A1-tauglich halten.",
    },
  );

  server.registerTool("add_cards", {
    title: "Karten hinzufügen",
    description: "Legt eine oder mehrere Karten an. Art wird automatisch erkannt: enthält 'es' {{…}}, ist es ein Lückentext, sonst eine Vokabel (beidseitig abgefragt).",
    inputSchema: { cards: z.array(cardSchema).min(1).max(200) },
  }, async ({ cards }) => {
    const res = addCards(cards);
    return json({
      created: res.created.map((c) => ({ id: c.id, kind: c.kind, es: c.es, de: c.de, tags: c.tags })),
      skipped_duplicates: res.skipped,
    });
  });

  server.registerTool("search_cards", {
    title: "Karten suchen",
    description: "Sucht Karten per Freitext (es/de/notes) und/oder Tags. Gut, um Duplikate zu vermeiden oder Karten zum Bearbeiten zu finden.",
    inputSchema: {
      q: z.string().optional(), tags: z.array(z.string()).optional(),
      kind: z.enum(["vocab", "cloze"]).optional(), limit: z.number().int().max(200).optional(),
    },
    annotations: { readOnlyHint: true },
  }, async (args) => json(searchCards(args)));

  server.registerTool("list_tags", {
    title: "Tags auflisten",
    description: "Alle Tags mit Anzahl Karten, plus Gesamtstatistik (fällig, neu, heute geübt).",
    inputSchema: {},
    annotations: { readOnlyHint: true },
  }, async () => json({ tags: listTags(), stats: stats() }));

  server.registerTool("get_weak_cards", {
    title: "Schwache Karten",
    description: "Karten, die oft falsch beantwortet wurden (Lapses, hohe Schwierigkeit), inkl. der letzten falschen Antworten. Nutze das, um gezielt neue Übungen (z.B. Lückentexte zur selben Verbform) zu erstellen oder Fehler zu erklären.",
    inputSchema: { limit: z.number().int().max(100).optional(), tags: z.array(z.string()).optional() },
    annotations: { readOnlyHint: true },
  }, async (args) => json(weakCards(args)));

  server.registerTool("update_card", {
    title: "Karte ändern",
    description: "Ändert Felder einer Karte (nur übergebene Felder). tags ersetzt die Tag-Liste komplett. suspended=true pausiert die Karte.",
    inputSchema: {
      id: z.number().int(),
      es: z.string().optional(), de: z.string().optional(), hint: z.string().nullable().optional(),
      notes: z.string().nullable().optional(), tags: z.array(z.string()).optional(), suspended: z.boolean().optional(),
      directions: z.array(z.enum(["es_de", "de_es"])).optional(),
    },
  }, async ({ id, ...patch }) => {
    const card = updateCard(id, patch);
    return card ? json(card) : { isError: true, content: [{ type: "text" as const, text: `Karte ${id} nicht gefunden` }] };
  });

  server.registerTool("delete_card", {
    title: "Karte löschen",
    description: "Löscht eine Karte inklusive Lernfortschritt.",
    inputSchema: { id: z.number().int() },
    annotations: { destructiveHint: true },
  }, async ({ id }) => {
    const card = getCard(id);
    if (!card) return { isError: true, content: [{ type: "text" as const, text: `Karte ${id} nicht gefunden` }] };
    deleteCard(id);
    return json({ deleted: { id, es: card.es, de: card.de } });
  });

  return server;
}
