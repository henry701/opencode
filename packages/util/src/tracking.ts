export * as Tracking from "./tracking.js"

/** True for the common boolean spellings used by OpenCode environment switches. */
export function envTruthy(value: string | undefined) {
  const normalized = value?.trim().toLowerCase()
  return normalized === "1" || normalized === "true"
}

/**
 * Console Do Not Track (https://consoledonottrack.com/): opt out of outbound telemetry and
 * background metadata fetches without disabling crash recovery or local logs.
 */
export function doNotTrack(env: NodeJS.ProcessEnv = process.env) {
  return envTruthy(env.DO_NOT_TRACK)
}
