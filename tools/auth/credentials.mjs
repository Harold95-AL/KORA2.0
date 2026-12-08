import { createHmac, randomBytes, scrypt, timingSafeEqual } from "node:crypto";
import { promisify } from "node:util";

const alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567";
const deriveKey = promisify(scrypt);

export function enrollmentSecret() {
  const bytes = randomBytes(20);
  let secret = "";
  for (let index = 0; index < bytes.length; index += 5) {
    const bits = bytes.readUIntBE(index, 5);
    for (let shift = 35; shift >= 0; shift -= 5) {
      secret += alphabet[Math.floor(bits / 2 ** shift) % 32];
    }
  }
  return { bytes, secret };
}

export function codeAt(key, step, digits = 6) {
  const counter = Buffer.alloc(8);
  counter.writeBigUInt64BE(BigInt(step));
  const mac = createHmac("sha1", key).update(counter).digest();
  const offset = mac.at(-1) & 15;
  const code = (mac.readUInt32BE(offset) & 0x7fffffff) % 10 ** digits;
  return String(code).padStart(digits, "0");
}

export function acceptedStep(key, code, previousStep, now = Date.now()) {
  if (!/^\d{6}$/.test(code)) return null;
  const step = Math.floor(now / 30_000);
  for (const candidate of [step, step - 1, step + 1]) {
    if (candidate > previousStep && timingSafeEqual(Buffer.from(codeAt(key, candidate)), Buffer.from(code))) {
      return candidate;
    }
  }
  return null;
}

export function passwordHash(password, salt) {
  return deriveKey(password, salt, 64, { N: 32768, r: 8, p: 1, maxmem: 64 * 1024 * 1024 });
}
