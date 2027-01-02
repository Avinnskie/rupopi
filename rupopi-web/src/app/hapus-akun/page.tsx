import type { Metadata } from "next";

import { gabarito } from "@/app/fonts/gabarito";
import { DeleteAccountTemplate } from "@/components/templates";

export const metadata: Metadata = {
  title: "Hapus Akun & Data",
  description:
    "Panduan dan formulir web resmi untuk menghapus akun beserta seluruh data cloud Rupopi secara permanen.",
  alternates: { canonical: "/hapus-akun/" },
};

export default function DeleteAccountPage() {
  return (
    <div className={gabarito.variable}>
      <DeleteAccountTemplate />
    </div>
  );
}
