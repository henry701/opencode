export * as ConfigCompaction from "./compaction.js"

import { Schema } from "effect"
import { NonNegativeInt, optional } from "../schema.js"

export class Keep extends Schema.Class<Keep>("Config.Compaction.Keep")({
  tokens: NonNegativeInt.pipe(optional),
}) {}

/** A share of the model's window such as "20%" or "12.5%", from 1% up to but not including 100%. */
export const Percent = Schema.String.check(Schema.isPattern(/^([1-9]\d?(\.\d+)?)%$/u)).annotate({
  identifier: "Config.Compaction.Percent",
})
export type Percent = typeof Percent.Type

export class Idle extends Schema.Class<Idle>("Config.Compaction.Idle")({
  after: Schema.DurationFromString.pipe(optional).annotate({
    description:
      "How long after the last response to prepare an idle summary. Defaults to 90% of the model's prompt cache lifetime.",
  }),
  min_context: Schema.Union([Percent, NonNegativeInt]).pipe(optional).annotate({
    description:
      'Only prepare an idle summary when the last prompt used more than this share of the model\'s context window, such as "50%". A token count is also accepted (default: 200k tokens).',
  }),
}) {}

export class Info extends Schema.Class<Info>("Config.Compaction")({
  auto: Schema.Boolean.pipe(optional),
  background: Schema.Boolean.pipe(optional).annotate({
    description:
      "Write the summary in the background as the session nears automatic compaction, so it does not wait for one (default: true). A summary that is never used still costs tokens.",
  }),
  keep: Keep.pipe(optional),
  buffer: Schema.Union([Percent, NonNegativeInt]).pipe(optional).annotate({
    description:
      'Room kept free below the model\'s context window before automatic compaction, as a share of the window from "1%" to "99%", such as "20%" to compact at 80% full. A token count is also accepted.',
  }),
  idle: Idle.pipe(optional).annotate({
    description:
      "Prepare a summary for idle sessions before the prompt cache expires (requires experimental.idle_compaction).",
  }),
}) {}
