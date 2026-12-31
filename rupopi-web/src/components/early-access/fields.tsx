"use client";

import React, { useId } from "react";
import { Check } from "lucide-react";

import type { Choice } from "@/lib/early-access/options";

export function FieldError({ id, children }: Readonly<{ id: string; children?: string }>) {
  return (
    <p id={id} role={children ? "alert" : undefined} className="text-[15px] font-semibold text-danger-text empty:hidden">
      {children}
    </p>
  );
}

interface ChoicesProps {
  legend: string;
  hint?: string;
  choices: readonly Choice[];
  value: readonly string[];
  /** 1 berarti pilihan tunggal. */
  max?: number;
  columns?: 1 | 2;
  error?: string;
  onChange: (value: string[]) => void;
}

/** Pilihan yang bisa ditekan di seluruh barisnya. Tetap radio dan checkbox asli. */
export function Choices({ legend, hint, choices, value, max = 1, columns = 1, error, onChange }: Readonly<ChoicesProps>) {
  const id = useId();
  const isSingle = max === 1;
  const isFull = !isSingle && value.length >= max;

  const toggle = (picked: string) => {
    if (isSingle) onChange([picked]);
    else if (value.includes(picked)) onChange(value.filter((v) => v !== picked));
    else if (!isFull) onChange([...value, picked]);
  };

  return (
    <fieldset
      aria-describedby={`${id}-error`}
      data-invalid={error ? "" : undefined}
      tabIndex={-1}
      className="flex min-w-0 flex-col gap-3 focus:outline-none"
    >
      <legend className="float-left mb-3 w-full text-pretty text-[18px] font-bold leading-snug">
        {legend}
        {hint && <span className="mt-1 block text-[15px] font-medium text-ink-soft">{hint}</span>}
      </legend>
      <div className={`grid gap-2 ${columns === 2 ? "grid-cols-2" : ""}`}>
        {choices.map((c) => {
          const isOn = value.includes(c.value);
          return (
            <label
              key={c.value}
              className={[
                "flex min-h-[52px] cursor-pointer items-center justify-between rounded-[16px] py-2.5 text-[16px] font-semibold transition-colors duration-150",
                "has-[:focus-visible]:outline-3 has-[:focus-visible]:outline-offset-2 has-[:focus-visible]:outline-ink-main",
                columns === 2 ? "gap-1.5 px-3.5" : "gap-3 px-4",
                isOn ? "bg-rupi text-night" : "bg-mist text-ink-main",
                isFull && !isOn ? "cursor-default text-ink-soft" : "",
              ].join(" ")}
            >
              <input
                type={isSingle ? "radio" : "checkbox"}
                name={id}
                value={c.value}
                checked={isOn}
                aria-disabled={isFull && !isOn ? true : undefined}
                onChange={() => toggle(c.value)}
                className="sr-only"
              />
              <span>
                {c.label}
                {c.hint && (
                  <span className={`block text-[14px] font-medium ${isOn ? "text-night/75" : "text-ink-soft"}`}>
                    {c.hint}
                  </span>
                )}
              </span>
              <Check className={`size-4 shrink-0 ${isOn ? "" : "invisible"}`} strokeWidth={3.5} aria-hidden />
            </label>
          );
        })}
      </div>
      <FieldError id={`${id}-error`}>{error}</FieldError>
    </fieldset>
  );
}

interface TextFieldProps extends Omit<React.InputHTMLAttributes<HTMLInputElement>, "onChange" | "value"> {
  label: string;
  hint?: string;
  value: string;
  error?: string;
  onChange: (value: string) => void;
}

export function TextField({ label, hint, value, error, onChange, ...rest }: Readonly<TextFieldProps>) {
  const id = useId();
  return (
    <div className="flex flex-col gap-2">
      <label htmlFor={id} className="text-[18px] font-bold leading-snug">
        {label}
      </label>
      {hint && (
        <p id={`${id}-hint`} className="-mt-1 text-[15px] font-medium text-ink-soft">
          {hint}
        </p>
      )}
      <input
        {...rest}
        id={id}
        value={value}
        onChange={(e) => onChange(e.target.value)}
        aria-invalid={error ? true : undefined}
        data-invalid={error ? "" : undefined}
        aria-describedby={`${hint ? `${id}-hint ` : ""}${id}-error`}
        className="min-h-[56px] w-full rounded-[16px] bg-mist px-4 text-[17px] font-medium text-ink-main placeholder:text-ink-soft/70 focus:outline-3 focus:outline-ink-main aria-invalid:outline-2 aria-invalid:outline-danger-text"
      />
      <FieldError id={`${id}-error`}>{error}</FieldError>
    </div>
  );
}

/** Kotak centang untuk persetujuan. Tidak pernah tercentang sendiri. */
export function Consent({
  checked,
  error,
  onChange,
  children,
}: Readonly<{ checked: boolean; error?: string; onChange: (checked: boolean) => void; children: React.ReactNode }>) {
  const id = useId();
  return (
    <div className="flex flex-col gap-2">
      <label className="flex cursor-pointer items-start gap-3.5 py-1 text-[16px] font-medium leading-relaxed">
        <span className="relative mt-0.5 grid size-7 shrink-0 place-items-center">
          <input
            type="checkbox"
            checked={checked}
            onChange={(e) => onChange(e.target.checked)}
            aria-invalid={error ? true : undefined}
            aria-describedby={`${id}-error`}
            data-invalid={error ? "" : undefined}
            className="peer absolute inset-0 cursor-pointer appearance-none rounded-[9px] bg-mist ring-2 ring-ink-main/35 checked:bg-rupi checked:ring-rupi focus-visible:outline-3 focus-visible:outline-offset-4 focus-visible:outline-ink-main"
          />
          <Check className="pointer-events-none relative size-4 text-night opacity-0 peer-checked:opacity-100" strokeWidth={3.5} aria-hidden />
        </span>
        <span>{children}</span>
      </label>
      <FieldError id={`${id}-error`}>{error}</FieldError>
    </div>
  );
}
