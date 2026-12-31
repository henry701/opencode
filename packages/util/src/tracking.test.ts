import { describe, expect, test } from "bun:test"
import { Tracking } from "./tracking.js"

describe("tracking", () => {
  test("recognizes truthy environment switches", () => {
    expect(Tracking.envTruthy("1")).toBe(true)
    expect(Tracking.envTruthy("TRUE")).toBe(true)
    expect(Tracking.envTruthy(" true ")).toBe(true)
    expect(Tracking.envTruthy("0")).toBe(false)
    expect(Tracking.envTruthy(undefined)).toBe(false)
  })

  test("honors Console Do Not Track", () => {
    expect(Tracking.doNotTrack({ DO_NOT_TRACK: "1" })).toBe(true)
    expect(Tracking.doNotTrack({ DO_NOT_TRACK: "true" })).toBe(true)
    expect(Tracking.doNotTrack({ DO_NOT_TRACK: "0" })).toBe(false)
    expect(Tracking.doNotTrack({})).toBe(false)
  })
})
