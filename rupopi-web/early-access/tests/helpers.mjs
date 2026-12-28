/** Semua tes lewat HTTP, sama seperti browser, ke server yang memakai emulator. */
export const BASE = process.env.BASE_URL ?? "http://localhost:3111";
const PROJECT = process.env.GCLOUD_PROJECT ?? "demo-rupopi-early";
const FIRESTORE = `http://${process.env.FIRESTORE_EMULATOR_HOST}`;
const AUTH = `http://${process.env.FIREBASE_AUTH_EMULATOR_HOST}`;
export const DOCUMENTS = `${FIRESTORE}/v1/projects/${PROJECT}/databases/(default)/documents`;

if (!process.env.FIRESTORE_EMULATOR_HOST || !PROJECT.startsWith("demo-")) {
  throw new Error("Tes ini hanya boleh jalan di emulator.");
}

let nextIp = 0;
/** Tiap pemanggil dianggap datang dari alamat berbeda, kecuali diminta sama. */
export const newIp = () => `10.${(nextIp >> 16) & 255}.${(nextIp >> 8) & 255}.${nextIp++ & 255}`;

export async function call(path, body, { method = "POST", ip = newIp(), headers = {} } = {}) {
  const response = await fetch(BASE + path, {
    method,
    headers: { "Content-Type": "application/json", Origin: BASE, "X-Forwarded-For": ip, ...headers },
    body: method === "GET" ? undefined : typeof body === "string" ? body : JSON.stringify(body),
  });
  const text = await response.text();
  let data = null;
  try {
    data = JSON.parse(text);
  } catch {
    // Halaman HTML.
  }
  return { status: response.status, data, text, cookies: response.headers.getSetCookie(), headers: response.headers };
}

export const newToken = () => Buffer.from(crypto.getRandomValues(new Uint8Array(32))).toString("base64url");

let person = 0;
export const newEmail = () => `peserta${Date.now()}x${person++}@contoh.test`;

export const answers = (changes = {}) => ({
  adult: true,
  platform: "android",
  method: "notes",
  frequency: "1-2",
  obstacles: ["forget"],
  features: ["receipt", "safe"],
  commitment: "yes",
  interview: null,
  nickname: "Sari",
  email: newEmail(),
  noticeVersion: NOTICE_VERSION,
  ...changes,
});
export const NOTICE_VERSION = process.env.NOTICE_VERSION ?? "2026-12-28.1";

export const register = (changes, { manageToken = newToken(), envelope = {}, ...options } = {}) => {
  const body = { answers: answers(changes), manageToken, website: "", elapsedMs: 30_000, ...envelope };
  return call("/api/early-access/register/", body, options).then((r) => ({ ...r, body, manageToken }));
};

/** Data mentah di emulator, dibaca sebagai pemilik database. */
export async function stored(collection) {
  const response = await fetch(`${DOCUMENTS}/${collection}?pageSize=1000`, { headers: { Authorization: "Bearer owner" } });
  const { documents = [] } = await response.json();
  return documents.map((d) => ({ id: d.name.split("/").pop(), raw: JSON.stringify(d.fields), fields: d.fields }));
}
export const findStored = async (email) =>
  (await stored("registrations")).find((r) => r.fields.email.stringValue === email);

export const patch = (collection, id, fields) => {
  const mask = Object.keys(fields)
    .map((f) => `updateMask.fieldPaths=${f}`)
    .join("&");
  return fetch(`${DOCUMENTS}/${collection}/${id}?${mask}`, {
    method: "PATCH",
    headers: { Authorization: "Bearer owner", "Content-Type": "application/json" },
    body: JSON.stringify({ fields }),
  });
};

export async function wipe() {
  await fetch(`${FIRESTORE}/emulator/v1/projects/${PROJECT}/databases/(default)/documents`, { method: "DELETE" });
}

export const wipeAccounts = () =>
  fetch(`${AUTH}/emulator/v1/projects/${PROJECT}/accounts`, { method: "DELETE", headers: { Authorization: "Bearer owner" } });

/** Token Google palsu dari emulator Auth. */
export async function googleToken(email, { provider = "google.com", verified = true } = {}) {
  const url =
    provider === "google.com"
      ? `${AUTH}/identitytoolkit.googleapis.com/v1/accounts:signInWithIdp?key=x`
      : `${AUTH}/identitytoolkit.googleapis.com/v1/accounts:signUp?key=x`;
  const claims = JSON.stringify({ sub: `g-${email}`, email, email_verified: verified });
  const body =
    provider === "google.com"
      ? {
          postBody: `id_token=${encodeURIComponent(claims)}&providerId=google.com`,
          requestUri: "http://localhost",
          returnSecureToken: true,
        }
      : { email, password: "hanya-untuk-tes", returnSecureToken: true };
  const response = await fetch(url, { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(body) });
  const data = await response.json();
  if (!data.idToken) throw new Error(JSON.stringify(data));
  return data.idToken;
}

export async function signIn(email = "admin@contoh.test") {
  const result = await call("/api/admin/session/", { idToken: await googleToken(email) });
  return { ...result, cookie: result.cookies.map((c) => c.split(";")[0]).join("; ") };
}

export const admin = (cookie) => ({
  act: (id, body) => call(`/api/admin/registrations/${id}/`, body, { headers: { Cookie: cookie } }),
  quota: (body) => call("/api/admin/quota/", body, { headers: { Cookie: cookie } }),
});
