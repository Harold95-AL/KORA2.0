import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { mkdtemp, rm, rmdir } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { once } from "node:events";
import { createServer } from "node:net";
import { test } from "node:test";
import { request as httpRequest } from "node:http";
import { acceptedStep, codeAt } from "./credentials.mjs";

test("TOTP matches RFC 6238 and rejects an already consumed time step", () => {
  const key = Buffer.from("12345678901234567890", "ascii");
  assert.equal(codeAt(key, 1, 8), "94287082");
  assert.equal(acceptedStep(key, "287082", -1, 59000), 1);
  assert.equal(acceptedStep(key, "287082", 1, 59000), null);
});

test("The server requires both factors to deliver the Web package", { timeout: 20000 }, async () => {
  const probe = createServer().listen(0, "127.0.0.1");
  await once(probe, "listening");
  const port = probe.address().port;
  await new Promise(resolve => probe.close(resolve));
  const origin = `http://127.0.0.1:${port}`;
  const data = await mkdtemp(join(tmpdir(), "kora-auth-test-"));
  const env = { ...process.env, KORA_AUTH_PORT: String(port), KORA_AUTH_DATA_DIR: data };
  let child;
  let cookies = new Map();
  let requestOrigin = origin;

  async function runServer(publicMode = false) {
    requestOrigin = publicMode ? "https://jugar.kora.example.test" : origin;
    const config = { ...env, KORA_AUTH_PUBLIC_URL: publicMode ? requestOrigin : "" };
    child = spawn(process.execPath, [join(import.meta.dirname, "server.mjs")], { env: config, stdio: ["ignore", "pipe", "pipe"] });
    const [result] = await Promise.race([once(child.stdout, "data"), once(child, "exit")]);
    assert.match(String(result), /KORA MFA listo/);
  }

  async function stopServer() {
    if (!child || child.exitCode !== null || child.signalCode !== null) return;
    child.kill();
    await once(child, "exit");
  }

  async function request(route, body, postOrigin = requestOrigin) {
    const headers = { Host: new URL(requestOrigin).host, Cookie: [...cookies].map(([name, value]) => `${name}=${value}`).join("; ") };
    if (body) headers.Origin = postOrigin;
    const fields = body ? new URLSearchParams(body) : undefined;
    const response = requestOrigin === origin
      ? await fetch(origin + route, { method: body ? "POST" : "GET", headers, redirect: "manual", body: fields })
      : await new Promise((resolve, reject) => {
        if (body) headers["Content-Type"] = "application/x-www-form-urlencoded";
        const outgoing = httpRequest(origin + route, { method: body ? "POST" : "GET", headers }, incoming => {
          const responseHeaders = new Headers();
          for (const [name, values] of Object.entries(incoming.headers)) {
            for (const value of [values].flat()) responseHeaders.append(name, value);
          }
          incoming.resume();
          resolve({ status: incoming.statusCode, headers: responseHeaders });
        });
        outgoing.on("error", reject);
        outgoing.end(fields?.toString());
      });
    for (const entry of response.headers.getSetCookie()) {
      const [name, value] = entry.split(";")[0].split("=");
      if (value) cookies.set(name, value);
      else cookies.delete(name);
    }
    return response;
  }

  const account = { email: "verificacion@example.test", password: "Frase local de prueba 2026" };
  try {
    await runServer();
    assert.equal((await request("/game/index.pck")).status, 401);
    assert.equal((await request("/registro", account, "https://example.test")).status, 403);
    assert.equal((await request("/registro", account)).headers.get("location"), "/verificar");
    const body = await (await request("/verificar")).text();
    const secret = body.match(/value="([A-Z2-7]{32})"/)[1];
    const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567";
    const bits = [...secret].map(char => alphabet.indexOf(char).toString(2).padStart(5, "0")).join("");
    const key = Buffer.from(bits.match(/.{8}/g).map(byte => parseInt(byte, 2)));
    assert.equal((await request("/game/index.wasm")).status, 401);
    assert.equal((await request("/verificar", { code: "abcdef" })).status, 401);
    const nowStep = Math.floor(Date.now() / 30_000);
    const firstCode = codeAt(key, nowStep);
    assert.equal((await request("/verificar", { code: firstCode })).headers.get("location"), "/jugar");
    const game = await request("/game/index.pck");
    assert.equal(game.status, 200);
    await game.body.cancel();
    assert.equal((await request("/salir", {})).status, 303);
    assert.equal((await request("/game/index.html")).status, 401);

    await stopServer();
    cookies = new Map();
    await runServer(true);
    assert.equal((await request("/acceso", { ...account, password: "incorrecta" })).status, 401);
    const validPassword = await request("/acceso", account);
    assert.equal(validPassword.headers.get("location"), "/verificar");
    assert.match(validPassword.headers.get("set-cookie"), /; Secure/);
    assert.equal((await request("/verificar", { code: firstCode })).status, 401);
    const step = Math.max(nowStep + 1, Math.floor(Date.now() / 30_000));
    const validMfa = await request("/verificar", { code: codeAt(key, step) });
    assert.equal(validMfa.headers.get("location"), "/jugar");
    assert.match(validMfa.headers.getSetCookie().find(value => value.startsWith("kora_session=")), /; Secure/);
    assert.equal((await request("/game/index.html")).status, 200);
  } finally {
    await stopServer();
    await rm(join(data, "accounts.sqlite"), { force: true });
    await rm(join(data, "totp-key.bin"), { force: true });
    await rmdir(data);
  }
});
