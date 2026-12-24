"use client";

import React from "react";
import {
  Briefcase,
  Car,
  Film,
  Gift,
  GraduationCap,
  HeartPulse,
  LayoutGrid,
  PiggyBank,
  PlusCircle,
  Receipt,
  Shirt,
  ShoppingBag,
  TrendingUp,
  Utensils,
  Wallet,
} from "lucide-react";

import { getCategoryById, type FinanceCategory } from "@/data";

interface CategoryIconProps {
  categoryId: string;
  size?: "sm" | "md" | "lg";
  walletDotColor?: string;
  monochrome?: boolean;
}

export function renderCategoryGlyph(
  iconKey: FinanceCategory["iconKey"],
  className: string
) {
  switch (iconKey) {
    case "utensils":
      return <Utensils className={className} />;
    case "shopping-bag":
      return <ShoppingBag className={className} />;
    case "car":
      return <Car className={className} />;
    case "receipt":
      return <Receipt className={className} />;
    case "heart-pulse":
      return <HeartPulse className={className} />;
    case "film":
      return <Film className={className} />;
    case "shirt":
      return <Shirt className={className} />;
    case "graduation-cap":
      return <GraduationCap className={className} />;
    case "piggy-bank":
      return <PiggyBank className={className} />;
    case "wallet":
      return <Wallet className={className} />;
    case "briefcase":
      return <Briefcase className={className} />;
    case "trending-up":
      return <TrendingUp className={className} />;
    case "gift":
      return <Gift className={className} />;
    case "plus-circle":
      return <PlusCircle className={className} />;
    default:
      return <LayoutGrid className={className} />;
  }
}

export function CategoryIcon({
  categoryId,
  size = "md",
  walletDotColor,
  monochrome = false,
}: CategoryIconProps) {
  const cat = getCategoryById(categoryId);
  const boxClass =
    size === "sm"
      ? "w-8 h-8 rounded-xl"
      : size === "lg"
        ? "w-12 h-12 rounded-2xl"
        : "w-10 h-10 rounded-[14px]";
  const iconClass =
    size === "sm" ? "w-4 h-4" : size === "lg" ? "w-5 h-5" : "w-[18px] h-[18px]";

  return (
    <div
      className={[
        "relative flex items-center justify-center shrink-0",
        boxClass,
      ].join(" ")}
      style={{
        backgroundColor: monochrome ? "#F1F3EE" : cat.bgTint,
        color: monochrome ? "#111315" : cat.color,
      }}
    >
      {renderCategoryGlyph(cat.iconKey, iconClass)}
      {walletDotColor && (
        <span
          className="absolute -bottom-0.5 -right-0.5 w-3 h-3 rounded-full border-2 border-white"
          style={{ backgroundColor: walletDotColor }}
        />
      )}
    </div>
  );
}
