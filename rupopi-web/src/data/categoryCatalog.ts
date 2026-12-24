export interface FinanceCategory {
  id: string;
  label: string;
  iconKey:
    | "utensils"
    | "shopping-bag"
    | "car"
    | "receipt"
    | "heart-pulse"
    | "film"
    | "shirt"
    | "graduation-cap"
    | "piggy-bank"
    | "grid"
    | "wallet"
    | "briefcase"
    | "trending-up"
    | "gift"
    | "plus-circle";
  color: string;
  bgTint: string;
  isIncome: boolean;
  keywords: string[];
}

export const EXPENSE_CATEGORIES: FinanceCategory[] = [
  {
    id: "food",
    label: "Makanan & Minuman",
    iconKey: "utensils",
    color: "#FF7A2F",
    bgTint: "#FFF0E6",
    isIncome: false,
    keywords: [
      "kopi", "coffee", "cafe", "resto", "warung", "warteg", "bakso", "mie",
      "nasi", "ayam", "starbucks", "kenangan", "fore", "janji jiwa", "mcd",
      "kfc", "hokben", "mixue", "chatime", "boba", "makan", "minum", "snack",
      "roti", "bakery", "gofood", "grabfood", "shopeefood", "solaria",
    ],
  },
  {
    id: "groceries",
    label: "Belanja Harian",
    iconKey: "shopping-bag",
    color: "#33A8FF",
    bgTint: "#E8F5FF",
    isIncome: false,
    keywords: [
      "indomaret", "alfamart", "alfamidi", "superindo", "hypermart", "transmart",
      "lotte", "carrefour", "hero", "ranch market", "minimarket", "mart",
      "sabun", "shampoo", "beras", "minyak", "gula", "telur", "susu", "indomie",
      "aqua", "le minerale", "tissue", "detergen", "supermarket", "toko",
    ],
  },
  {
    id: "transport",
    label: "Transportasi",
    iconKey: "car",
    color: "#14D6A0",
    bgTint: "#E4FBF4",
    isIncome: false,
    keywords: [
      "pertamina", "spbu", "shell", "bp", "pertalite", "pertamax", "bensin",
      "bbm", "parkir", "tol", "grab", "gojek", "maxim", "bluebird", "kai",
      "kereta", "mrt", "transjakarta", "ojek", "bengkel", "servis",
    ],
  },
  {
    id: "bills",
    label: "Tagihan & Utilitas",
    iconKey: "receipt",
    color: "#D49E00",
    bgTint: "#FEF9E3",
    isIncome: false,
    keywords: [
      "pln", "listrik", "token", "pdam", "air", "wifi", "indihome", "biznet",
      "firstmedia", "telkomsel", "xl", "indosat", "pulsa", "paket data",
      "bpjs", "asuransi", "kos", "kontrakan", "sewa", "iuran",
    ],
  },
  {
    id: "health",
    label: "Kesehatan",
    iconKey: "heart-pulse",
    color: "#FF4D6D",
    bgTint: "#FFEBEF",
    isIncome: false,
    keywords: [
      "apotek", "kimia farma", "k24", "guardian", "watson", "klinik", "rs",
      "rumah sakit", "dokter", "obat", "vitamin", "paracetamol", "lab", "dental",
    ],
  },
  {
    id: "entertainment",
    label: "Hiburan & Langganan",
    iconKey: "film",
    color: "#8B5CF6",
    bgTint: "#F1ECFE",
    isIncome: false,
    keywords: [
      "netflix", "spotify", "youtube", "disney", "xxi", "cgv", "bioskop",
      "apple", "icloud", "steam", "playstation", "game", "konser", "tiket",
    ],
  },
  {
    id: "shopping",
    label: "Belanja & Gaya Hidup",
    iconKey: "shirt",
    color: "#EC4899",
    bgTint: "#FDECF5",
    isIncome: false,
    keywords: [
      "tokopedia", "shopee", "lazada", "blibli", "uniqlo", "zara", "h&m",
      "sepatu", "baju", "elektronik", "gadget", "erafone", "ibox", "ace", "ikea",
    ],
  },
  {
    id: "education",
    label: "Pendidikan",
    iconKey: "graduation-cap",
    color: "#0EA5E9",
    bgTint: "#E7F6FE",
    isIncome: false,
    keywords: [
      "gramedia", "buku", "kursus", "udemy", "coursera", "kampus", "spp",
      "alat tulis", "fotokopi",
    ],
  },
  {
    id: "savings_out",
    label: "Tabungan",
    iconKey: "piggy-bank",
    color: "#18C964",
    bgTint: "#E4F9ED",
    isIncome: false,
    keywords: ["tabungan", "nabung", "deposito", "reksadana", "emas"],
  },
  {
    id: "other_expense",
    label: "Lainnya",
    iconKey: "grid",
    color: "#64748B",
    bgTint: "#F1F5F9",
    isIncome: false,
    keywords: [],
  },
];

export const INCOME_CATEGORIES: FinanceCategory[] = [
  {
    id: "salary",
    label: "Gaji & Honor",
    iconKey: "wallet",
    color: "#18C964",
    bgTint: "#E4F9ED",
    isIncome: true,
    keywords: [],
  },
  {
    id: "freelance",
    label: "Freelance & Proyek",
    iconKey: "briefcase",
    color: "#14D6A0",
    bgTint: "#E4FBF4",
    isIncome: true,
    keywords: [],
  },
  {
    id: "investment",
    label: "Investasi & Dividen",
    iconKey: "trending-up",
    color: "#33A8FF",
    bgTint: "#E8F5FF",
    isIncome: true,
    keywords: [],
  },
  {
    id: "bonus",
    label: "Bonus & Cashback",
    iconKey: "gift",
    color: "#D49E00",
    bgTint: "#FEF9E3",
    isIncome: true,
    keywords: [],
  },
  {
    id: "other_income",
    label: "Pemasukan Lain",
    iconKey: "plus-circle",
    color: "#14D6A0",
    bgTint: "#E4FBF4",
    isIncome: true,
    keywords: [],
  },
];

export const ALL_CATEGORIES: FinanceCategory[] = [
  ...EXPENSE_CATEGORIES,
  ...INCOME_CATEGORIES,
];

export function getCategoryById(id: string): FinanceCategory {
  return (
    ALL_CATEGORIES.find((cat) => cat.id === id) ??
    EXPENSE_CATEGORIES[EXPENSE_CATEGORIES.length - 1]
  );
}

export function inferCategoryFromText(
  rawText: string,
  merchant?: string
): string {
  const normMerchant = (merchant ?? "").toLowerCase();
  if (normMerchant) {
    let bestCat: string | null = null;
    let bestScore = 0;
    for (const cat of EXPENSE_CATEGORIES) {
      let score = 0;
      for (const kw of cat.keywords) {
        if (normMerchant.includes(kw)) score += kw.length;
      }
      if (score > bestScore) {
        bestScore = score;
        bestCat = cat.id;
      }
    }
    if (bestCat) return bestCat;
  }

  const normalized = rawText.toLowerCase();
  let bestCat = "groceries";
  let bestScore = 0;
  for (const cat of EXPENSE_CATEGORIES) {
    let score = 0;
    for (const kw of cat.keywords) {
      if (normalized.includes(kw)) score += 1;
    }
    if (score > bestScore) {
      bestScore = score;
      bestCat = cat.id;
    }
  }
  return bestCat;
}
