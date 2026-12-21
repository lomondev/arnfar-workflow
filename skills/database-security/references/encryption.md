# Encrypting sensitive columns

Disk and backup encryption protect a stolen disk. They do nothing against a leaked query, dump or read-only account. For `restricted` columns, encrypt in the application so the database never holds the key or the plain value.

- Keys come from Vault, 32 random bytes each, one for encryption per version and a separate one for the blind index.
- AES-256-GCM with a fresh random IV per value. Never a fixed IV, never ECB, never a key in the code or in a column.
- `pgcrypto` puts the key in the statement, where logs and `pg_stat_activity` can show it: avoid it for this.
- Changing the column type of existing data is expand and contract (`database-design` `references/scaling.md`).

```ts
import { createCipheriv, createDecipheriv, createHmac, randomBytes } from "node:crypto";

/** 32-byte keys from Vault, one per version; `current` encrypts, older versions only decrypt. */
export type FieldKeys = { current: number; byVersion: ReadonlyMap<number, Buffer> };

function keyOf(keys: FieldKeys, version: number): Buffer {
  const key = keys.byVersion.get(version);
  if (!key || key.length !== 32) throw new Error(`field key version ${version} is missing or not 32 bytes`);
  return key;
}

/** `v<version>.<iv>.<tag>.<ciphertext>`. `aad` binds the value to its row, so it cannot be copied to another. */
export function encryptField(keys: FieldKeys, plain: string, aad: string): string {
  const iv = randomBytes(12);
  const cipher = createCipheriv("aes-256-gcm", keyOf(keys, keys.current), iv, { authTagLength: 16 });
  cipher.setAAD(Buffer.from(aad, "utf8"));
  const body = Buffer.concat([cipher.update(plain, "utf8"), cipher.final()]);
  const parts = [iv, cipher.getAuthTag(), body].map((b) => b.toString("base64url"));
  return `v${keys.current}.${parts.join(".")}`;
}

export function decryptField(keys: FieldKeys, stored: string, aad: string): string {
  const [version, iv, tag, body, ...rest] = stored.split(".");
  if (!version?.startsWith("v") || !iv || !tag || body === undefined || rest.length > 0) {
    throw new Error("encrypted field has an unknown format");
  }
  const decipher = createDecipheriv("aes-256-gcm", keyOf(keys, Number(version.slice(1))), Buffer.from(iv, "base64url"), { authTagLength: 16 });
  decipher.setAAD(Buffer.from(aad, "utf8"));
  decipher.setAuthTag(Buffer.from(tag, "base64url"));
  return Buffer.concat([decipher.update(Buffer.from(body, "base64url")), decipher.final()]).toString("utf8");
}

/** Equality lookup without decrypting: a keyed hash (its own key, not an encryption key). */
export function blindIndex(indexKey: Buffer, value: string): string {
  return createHmac("sha256", indexKey).update(value.normalize("NFKC").trim().toLowerCase()).digest("base64url");
}
```

- `aad`: something that never changes, such as `` `employee.national_id:${hofId}:${employeeId}` ``.
- Store a `*_last4` column when lists need a masked value, so a list never decrypts.
- Search: store `blindIndex(...)` in an indexed column and compare for equality, within the tenant. It shows which rows share a value, so do not use it on columns with few possible values. No sorting or `LIKE` on encrypted columns.
- Rotation: add the new version, set `current`, re-encrypt in batches, then remove the old key. Losing a key loses the data: Vault's backup is part of the database's backup.

Tests: round trip with empty and Lao text; an old version still decrypts; another row's `aad`, a changed ciphertext and a short tag all throw.

## Passwords and tokens

Arnfar apps do not store passwords: CIAM does. A system that must: `Bun.password.hash(value)` (argon2id) and `Bun.password.verify`, never encryption or a plain SHA. API keys and reset tokens: generate 32 random bytes, show once, store only their SHA-256, give them an expiry.
