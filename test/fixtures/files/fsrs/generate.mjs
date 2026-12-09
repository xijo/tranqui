// Generates golden.json for test/models/scheduler_test.rb with ts-fsrs (the prototype's scheduler), fuzz off.
//   npm install --prefix /tmp/tsfsrs ts-fsrs@5.4.2
//   NODE_PATH=/tmp/tsfsrs/node_modules node test/fixtures/files/fsrs/generate.mjs > test/fixtures/files/fsrs/golden.json
import { createRequire } from "node:module";
const { createEmptyCard, fsrs, generatorParameters } = createRequire(import.meta.url)("ts-fsrs");

// 09:00 UTC is 10:00 in Berlin, so UTC and local day boundaries agree.
const start = "2026-01-05T09:00:00.000Z";
const sequences = {
  good_on_time: [[3, 0], [3, "due"], [3, "due"], [3, "due"], [3, "due"], [3, "due"]],
  again_then_good: [[1, 0], [1, "due"], [3, "due"], [3, "due"], [3, "due"], [1, "due"], [3, "due"], [3, "due"]],
  hard_easy_mix: [[2, 0], [2, "due"], [4, "due"], [2, "due"], [4, "due"], [3, "due"]],
  easy_first: [[4, 0], [4, "due"], [4, "due"], [4, "due"]],
  late_and_early: [[3, 0], [3, "due"], [3, "due"], [3, "+30d"], [2, "+1d"], [1, "+90d"], [3, "due"], [3, "due"]],
  lapse_heavy: [[3, 0], [3, "due"], [3, "due"], [1, "due"], [1, "due"], [2, "due"], [3, "due"], [1, "+5d"], [3, "due"], [3, "due"]],
};

const f = fsrs(generatorParameters({ enable_fuzz: false, request_retention: 0.9 }));
const out = { start, sequences: {} };
for (const [name, steps] of Object.entries(sequences)) {
  let now = new Date(start), card = createEmptyCard(now);
  out.sequences[name] = steps.map(([rating, when]) => {
    if (when === "due") now = new Date(card.due);
    else if (typeof when === "string") now = new Date(now.getTime() + parseInt(when.slice(1)) * 86400000);
    const preview = f.repeat(card, now);
    card = f.next(card, now, rating).card;
    return {
      at: now.toISOString(), rating,
      preview: Object.fromEntries([1, 2, 3, 4].map((g) => [g, preview[g].card.due.toISOString()])),
      due: card.due.toISOString(), stability: card.stability, difficulty: card.difficulty, state: card.state,
      scheduled_days: card.scheduled_days, learning_steps: card.learning_steps, reps: card.reps, lapses: card.lapses,
    };
  });
}
console.log(JSON.stringify(out, null, 1));
