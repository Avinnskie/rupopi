import type { Metadata } from "next";

import { gabarito } from "@/app/fonts/gabarito";
import { PrivacyPolicyTemplate } from "@/components/templates";
import { contact, operator } from "@/server/early-access/config";

export const metadata: Metadata = {
  title: "Kebijakan Privasi",
  description:
    "Kebijakan privasi aplikasi Rupopi untuk Android dan iPhone PWA (app.rupopi.com), mencakup penyimpanan data, scan struk lokal, analitik bebas-PII, dan hak penghapusan akun.",
  alternates: { canonical: "/privasi/" },
};

export default function PrivacyPage() {
  return (
    <div className={gabarito.variable}>
      <PrivacyPolicyTemplate operator={operator} contact={contact} />
    </div>
  );
}
