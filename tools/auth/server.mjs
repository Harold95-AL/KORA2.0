import { createServer } from "node:http";
import { createReadStream, mkdirSync, readFileSync, statSync, writeFileSync } from "node:fs";
import { createCipheriv, createDecipheriv, randomBytes, timingSafeEqual } from "node:crypto";
import { join, resolve, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { DatabaseSync } from "node:sqlite";
import { acceptedStep, enrollmentSecret, passwordHash } from "./credentials.mjs";

const project = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
const publicUrl = process.env.KORA_AUTH_PUBLIC_URL;
const production = Boolean(publicUrl);
if (production && (!publicUrl.startsWith("https://") || !process.env.KORA_AUTH_DATA_DIR)) {
  throw new Error("Configura una URL HTTPS y KORA_AUTH_DATA_DIR sobre un volumen persistente.");
}
if (publicUrl && new URL(publicUrl).origin !== publicUrl) {
  throw new Error("KORA_AUTH_PUBLIC_URL debe contener el origen HTTPS, sin ruta ni barra final.");
}
const data = resolve(process.env.KORA_AUTH_DATA_DIR || join(project, ".local", "kora-auth"));
const game = resolve(process.argv[2] || join(project, "builds", "universidad", "web-mfa"));
const port = Number(process.env.KORA_AUTH_PORT || process.env.PORT || 8787);
const host = production ? "0.0.0.0" : "127.0.0.1";
const origin = publicUrl || `http://${host}:${port}`;
const expectedHost = new URL(origin).host;
const trustProxy = production && process.env.KORA_AUTH_TRUST_PROXY === "1";
const challengeTtl = 5 * 60_000;
const sessionTtl = 4 * 60 * 60_000;
const sessions = new Map();
const challenges = new Map();
const dummySalt = randomBytes(16);
const limitWindow = 60_000;
const submissionLimit = 30;
const submissions = new Map();

mkdirSync(data, { recursive: true, mode: 0o700 });
const keyFile = join(data, "totp-key.bin");
try { writeFileSync(keyFile, randomBytes(32), { flag: "wx", mode: 0o600 }); }
catch (error) { if (error.code !== "EEXIST") throw error; }
const encryptionKey = readFileSync(keyFile);
if (encryptionKey.length !== 32) throw new Error("La clave persistente de MFA no es válida.");
const db = new DatabaseSync(join(data, "accounts.sqlite"));
db.exec(`
  CREATE TABLE IF NOT EXISTS accounts (
    email TEXT PRIMARY KEY,
    salt BLOB NOT NULL,
    password_hash BLOB NOT NULL,
    totp_key BLOB NOT NULL,
    last_step INTEGER NOT NULL
  )
`);
const findAccount = db.prepare("SELECT * FROM accounts WHERE email = ?");
const addAccount = db.prepare("INSERT OR IGNORE INTO accounts VALUES (?, ?, ?, ?, ?)");
const useCode = db.prepare("UPDATE accounts SET last_step = ? WHERE email = ? AND last_step < ?");
const updateLegacySecret = db.prepare("UPDATE accounts SET totp_key = ? WHERE email = ?");

function sealSecret(secret, email) {
  const nonce = randomBytes(12);
  const cipher = createCipheriv("aes-256-gcm", encryptionKey, nonce);
  cipher.setAAD(Buffer.from(email));
  const encrypted = Buffer.concat([cipher.update(secret), cipher.final()]);
  return Buffer.concat([nonce, cipher.getAuthTag(), encrypted]);
}

function openSecret(account) {
  const stored = Buffer.from(account.totp_key);
  const decipher = createDecipheriv("aes-256-gcm", encryptionKey, stored.subarray(0, 12));
  decipher.setAAD(Buffer.from(account.email));
  decipher.setAuthTag(stored.subarray(12, 28));
  return Buffer.concat([decipher.update(stored.subarray(28)), decipher.final()]);
}

// Las primeras cuentas locales guardaban la semilla sin cifrar.
for (const account of db.prepare("SELECT email, totp_key FROM accounts WHERE length(totp_key) = 20").all()) {
  updateLegacySecret.run(sealSecret(account.totp_key, account.email), account.email);
}

function respond(res, status, body, type = "text/html; charset=utf-8") {
  res.writeHead(status, { "Content-Type": type });
  res.end(body);
}

function redirect(res, location) {
  res.writeHead(303, { Location: location });
  res.end();
}

function setCookie(res, name, value, maxAge) {
  res.appendHeader("Set-Cookie", `${name}=${value}; Path=/; Max-Age=${maxAge}; HttpOnly; SameSite=Strict${production ? "; Secure" : ""}`);
}

function cookie(req, name) {
  const prefix = name + "=";
  return (req.headers.cookie || "").split(/;\s*/).find(part => part.startsWith(prefix))?.slice(prefix.length) || "";
}

function startChallenge(req, res, account) {
  challenges.delete(cookie(req, "kora_mfa"));
  const id = randomBytes(32).toString("hex");
  challenges.set(id, { ...account, expires: Date.now() + challengeTtl, attempts: 0 });
  setCookie(res, "kora_mfa", id, challengeTtl / 1000);
  redirect(res, "/verificar");
}

function escapeHtml(value) {
  return String(value).replace(/[&<>"']/g, char => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[char]);
}

function document(title, content, gamePage = false) {
  return `<!doctype html><html lang="es"><meta charset="utf-8">
  <meta name="viewport" content="width=device-width,initial-scale=1">
  <title>${title} · KORA</title><link rel="stylesheet" href="/acceso.css">
  <body class="${gamePage ? "game" : "access"}">${content}</body></html>`;
}

function panel(title, content, error = "") {
  return document(title, `<main><p class="brand">KORA</p><h1>${title}</h1>
    ${error ? `<p class="error" role="alert">${escapeHtml(error)}</p>` : ""}
    ${content}</main>`);
}

function accessPage(enroll, error = "", email = "") {
  const title = enroll ? "Crear cuenta" : "Iniciar sesión";
  return panel(title, `
    <form method="post" action="${enroll ? "/registro" : "/acceso"}">
      <label>Correo<input name="email" type="email" maxlength="254" value="${escapeHtml(email)}" autocomplete="email" required></label>
      <label>Contraseña<input name="password" type="password" ${enroll ? 'minlength="12"' : ''} maxlength="128" autocomplete="${enroll ? "new-password" : "current-password"}" required></label>
      ${enroll ? "<p>Usa al menos 12 caracteres.</p>" : ""}
      <button>${enroll ? "Configurar autenticador" : "Continuar"}</button>
    </form>
    <a href="${enroll ? "/" : "/registro"}">${enroll ? "Volver al ingreso" : "Crear cuenta"}</a>`, error);
}

function verifyPage(challenge, error = "") {
  const enrollment = challenge.secret ? `<p>En tu app autenticadora, añade una cuenta por clave manual. Usa el nombre <strong>KORA</strong> y selecciona «Basada en tiempo».</p>
  <label>Clave de configuración<input readonly value="${escapeHtml(challenge.secret)}" aria-label="Clave de configuración"></label>` : "";
  return panel(challenge.secret ? "Vincular autenticador" : "Segundo factor", `${enrollment}
    <form method="post" action="/verificar">
      <label>Código de la app<input name="code" inputmode="numeric" pattern="[0-9]{6}" maxlength="6" autocomplete="one-time-code" required autofocus></label>
      <button>${challenge.secret ? "Crear cuenta y entrar" : "Entrar a KORA"}</button>
    </form>
    <a href="/">Volver al ingreso</a>`, error);
}

async function readForm(req) {
  if (!req.headers["content-type"]?.startsWith("application/x-www-form-urlencoded")) return null;
  const parts = [];
  let size = 0;
  for await (const part of req) {
    size += part.length;
    if (size > 4096) return null;
    parts.push(part);
  }
  return new URLSearchParams(Buffer.concat(parts).toString("utf8"));
}

function streamFile(res, file, type) {
  let size;
  try { size = statSync(file).size; }
  catch { return respond(res, 404, "Archivo no disponible", "text/plain; charset=utf-8"); }
  res.writeHead(200, { "Content-Type": type, "Content-Length": size });
  const stream = createReadStream(file);
  stream.on("error", () => res.destroy());
  res.once("close", () => stream.destroy());
  stream.pipe(res);
}

let activePasswordChecks = 0;

const gameFiles = new Map([
  ["index.html", "text/html; charset=utf-8"],
  ["index.js", "text/javascript; charset=utf-8"],
  ["index.audio.worklet.js", "text/javascript; charset=utf-8"],
  ["index.audio.position.worklet.js", "text/javascript; charset=utf-8"],
  ["index.wasm", "application/wasm"],
  ["index.pck", "application/octet-stream"],
  ["index.png", "image/png"], ["index.icon.png", "image/png"],
  ["index.apple-touch-icon.png", "image/png"]
]);

async function handle(req, res) {
  res.setHeader("Cache-Control", "no-store");
  res.setHeader("X-Content-Type-Options", "nosniff");
  res.setHeader("Referrer-Policy", "same-origin");
  res.setHeader("Permissions-Policy", "camera=(), microphone=(), geolocation=()");
  res.setHeader("X-Frame-Options", "SAMEORIGIN");
  const route = new URL(req.url, origin).pathname;
  if (req.method === "GET" && route === "/salud") return respond(res, 200, "OK", "text/plain; charset=utf-8");
  if (req.headers.host !== expectedHost) return respond(res, 403, "Host no permitido");
  if (production) res.setHeader("Strict-Transport-Security", "max-age=31536000");
  if (!route.startsWith("/game/")) {
    res.setHeader("Content-Security-Policy", "default-src 'none'; style-src 'self'; img-src 'self'; frame-src 'self'; form-action 'self'; frame-ancestors 'none'; base-uri 'none'");
  }
  const now = Date.now();
  for (const store of [sessions, challenges]) {
    for (const [id, record] of store) if (record.expires <= now) store.delete(id);
  }
  const sessionId = cookie(req, "kora_session");
  const session = sessions.get(sessionId);
  const flow = cookie(req, "kora_mfa");
  const challenge = challenges.get(flow);

  if (req.method === "GET") {
    if (route === "/favicon.ico") return streamFile(res, join(game, "index.icon.png"), "image/png");
    if (route === "/acceso.css") return streamFile(res, join(import.meta.dirname, "acceso.css"), "text/css; charset=utf-8");
    if (route === "/fondo.png") return streamFile(res, join(project, "assets/sprites/backgrounds/kora/level_1_1/ruinas_cristalinas.png"), "image/png");
    if (route.startsWith("/game/")) {
      if (!session) return respond(res, 401, "Inicia sesión para acceder al juego");
      const name = route.slice("/game/".length);
      const type = gameFiles.get(name);
      return type ? streamFile(res, join(game, name), type) : respond(res, 404, "Archivo no disponible");
    }
    if (route === "/jugar") {
      if (!session) return redirect(res, "/");
      return respond(res, 200, document("Jugar", `<header><span>KORA · Sesión verificada</span><form method="post" action="/salir"><button>Cerrar sesión</button></form></header>
        <iframe title="KORA · La memoria de las estrellas" src="/game/index.html" allow="fullscreen; gamepad"></iframe>`, true));
    }
    if (session && ["/", "/registro", "/verificar"].includes(route)) return redirect(res, "/jugar");
    if (route === "/") return respond(res, 200, accessPage(false));
    if (route === "/registro") return respond(res, 200, accessPage(true));
    if (route === "/verificar") return challenge ? respond(res, 200, verifyPage(challenge)) : redirect(res, "/");
    return respond(res, 404, "Página no encontrada");
  }

  if (req.method !== "POST" || req.headers.origin !== origin) return respond(res, 403, "Solicitud no permitida");
  if (route === "/salir") {
    sessions.delete(sessionId);
    challenges.delete(flow);
    setCookie(res, "kora_session", "", 0);
    setCookie(res, "kora_mfa", "", 0);
    return redirect(res, "/");
  }
  if (session) return redirect(res, "/jugar");
  if (!["/acceso", "/registro", "/verificar"].includes(route)) return respond(res, 404, "Página no encontrada");
  for (const [address, window] of submissions) {
    if (window.expires <= now) submissions.delete(address);
  }
  const client = (trustProxy && req.headers["x-kora-client-ip"]) || req.socket.remoteAddress;
  const window = submissions.get(client) ?? { expires: now + limitWindow, count: 0 };
  submissions.set(client, window);
  if (++window.count > submissionLimit) return respond(res, 429, panel("Espera un momento", '<a href="/">Volver al ingreso</a>', "Demasiados intentos. Inténtalo en un minuto."));

  const form = await readForm(req);
  if (!form) return respond(res, 400, "Formulario inválido");
  if (route === "/acceso" || route === "/registro") {
    const enroll = route === "/registro";
    const email = (form.get("email") || "").trim().toLowerCase();
    const password = form.get("password") || "";
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || email.length > 254 || password.length > 128 || password.length < (enroll ? 12 : 1)) {
      return respond(res, 400, accessPage(enroll, "Revisa el correo y la contraseña.", email.slice(0, 254)));
    }
    if (activePasswordChecks >= 4) {
      res.setHeader("Retry-After", "2");
      return respond(res, 503, accessPage(enroll, "El acceso está ocupado. Inténtalo de nuevo en unos segundos.", email));
    }
    activePasswordChecks += 1;
    try {
      const account = findAccount.get(email);
      if (enroll) {
        if (account) return respond(res, 409, accessPage(false, "Ya existe una cuenta para ese correo.", email));
        const salt = randomBytes(16);
        const { bytes, secret } = enrollmentSecret();
        const hash = await passwordHash(password, salt);
        return startChallenge(req, res, { email, salt, passwordHash: hash, bytes, secret });
      }
      const hash = await passwordHash(password, account?.salt || dummySalt);
      if (!account || !timingSafeEqual(hash, account.password_hash)) return respond(res, 401, accessPage(false, "Correo o contraseña incorrectos.", email));
      return startChallenge(req, res, { email });
    } finally {
      activePasswordChecks -= 1;
    }
  }
  if (!challenge || challenges.get(flow) !== challenge || challenge.expires <= Date.now()) {
    return respond(res, 401, accessPage(false, "La verificación venció. Vuelve a iniciar sesión."));
  }
  challenge.attempts += 1;
  const account = challenge.secret ? null : findAccount.get(challenge.email);
  const key = challenge.bytes || (account ? openSecret(account) : null);
  const step = key ? acceptedStep(key, form.get("code") || "", account?.last_step ?? -1) : null;
  if (step === null) {
    if (challenge.attempts < 5) return respond(res, 401, verifyPage(challenge, "Código incorrecto o ya usado. Espera el siguiente código de la app."));
    challenges.delete(flow);
    setCookie(res, "kora_mfa", "", 0);
    return respond(res, 429, accessPage(false, "Se agotaron los intentos. Vuelve a ingresar; si estabas creando una cuenta, repite el registro."));
  }

  const result = challenge.secret
    ? addAccount.run(challenge.email, challenge.salt, challenge.passwordHash, sealSecret(challenge.bytes, challenge.email), step)
    : useCode.run(step, challenge.email, step);
  challenges.delete(flow);
  setCookie(res, "kora_mfa", "", 0);
  if (result.changes !== 1) return respond(res, 409, accessPage(false, "El acceso cambió durante la verificación. Inténtalo de nuevo."));
  const token = randomBytes(32).toString("hex");
  sessions.set(token, { expires: Date.now() + sessionTtl });
  setCookie(res, "kora_session", token, sessionTtl / 1000);
  redirect(res, "/jugar");
}

if (!statOrNull(join(game, "index.html"))) {
  console.error(`Falta la exportación Web en ${game}. Ejecuta JUGAR_CON_MFA.bat.`);
  process.exitCode = 1;
} else {
  const server = createServer((req, res) => {
    handle(req, res).catch(() => {
      if (!res.headersSent) respond(res, 500, panel("Error de acceso", '<a href="/">Volver al ingreso</a>'));
      else res.destroy();
    });
  });
  server.requestTimeout = 10_000;
  server.on("error", error => {
    console.error(`No se pudo iniciar KORA MFA: ${error.code || error.message}`);
    process.exitCode = 1;
  });
  server.listen(port, host, () => console.log(`KORA MFA listo. Abre ${origin}`));
}

function statOrNull(path) {
  try { return statSync(path).isFile(); }
  catch { return false; }
}
