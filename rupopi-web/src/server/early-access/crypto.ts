import "server-only";

import { createHash, createHmac, randomBytes } from "node:crypto";

import { pepper } from "./config";

/** Penanda yang tidak bisa dibalik tanpa kunci server. */
export const fingerprint = (scope: string, value: string): string =>
  createHmac("sha256", pepper).update(`${scope}\n${value}`).digest("hex");

/** Titik dan tanda + di Gmail menuju kotak masuk yang sama. */
export function emailKey(email: string): string {
  const [user, domain] = email.split("@") as [string, string];
  const isGmail = domain === "gmail.com" || domain === "googlemail.com";
  const mailbox = user.split("+")[0] || user;
  return fingerprint("email", isGmail ? `${mailbox.replaceAll(".", "")}@gmail.com` : `${mailbox}@${domain}`);
}

export function emailHint(email: string): string {
  const [user, domain] = email.split("@") as [string, string];
  return `${user.slice(0, 2)}${"•".repeat(4)}@${domain}`;
}

/** Tautan pribadi. Yang disimpan hanya hasil acaknya, bukan tautannya. */
export const newToken = (): string => randomBytes(32).toString("base64url");
export const isToken = (value: unknown): value is string =>
  typeof value === "string" && /^[A-Za-z0-9_-]{43}$/.test(value);
export const hashToken = (token: string): string => createHash("sha256").update(token).digest("hex");
