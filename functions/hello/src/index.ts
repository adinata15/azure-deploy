import {
  app,
  type HttpRequest,
  type HttpResponseInit,
  type InvocationContext,
} from "@azure/functions";
import { CDN_HELLO, FUNCTION_HELLO, HEALTH_OK } from "./messages";

function plainText(body: string): HttpResponseInit {
  return {
    status: 200,
    headers: {
      "content-type": "text/plain; charset=utf-8",
    },
    body,
  };
}

async function functionHello(
  _request: HttpRequest,
  _context: InvocationContext,
): Promise<HttpResponseInit> {
  return plainText(FUNCTION_HELLO);
}

async function cdnHello(
  _request: HttpRequest,
  _context: InvocationContext,
): Promise<HttpResponseInit> {
  return plainText(CDN_HELLO);
}

async function health(
  _request: HttpRequest,
  _context: InvocationContext,
): Promise<HttpResponseInit> {
  return plainText(HEALTH_OK);
}

app.http("function", {
  methods: ["GET"],
  authLevel: "anonymous",
  route: "function",
  handler: functionHello,
});

app.http("cdn", {
  methods: ["GET"],
  authLevel: "anonymous",
  route: "cdn",
  handler: cdnHello,
});

app.http("health", {
  methods: ["GET", "HEAD"],
  authLevel: "anonymous",
  route: "health",
  handler: health,
});
