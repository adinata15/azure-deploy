import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { CDN_HELLO, FUNCTION_HELLO, HEALTH_OK } from "../src/messages";

describe("hello messages", () => {
  it("returns the function hello body", () => {
    assert.equal(FUNCTION_HELLO, "hello from function");
  });

  it("returns the cdn hello body", () => {
    assert.equal(CDN_HELLO, "hello from cdn");
  });

  it("returns the health body", () => {
    assert.equal(HEALTH_OK, "ok");
  });
});
