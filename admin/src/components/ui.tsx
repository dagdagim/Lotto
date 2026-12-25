import Link from "next/link";
import type { ComponentProps, ReactNode } from "react";

export function cx(...parts: (string | false | null | undefined)[]) {
  return parts.filter(Boolean).join(" ");
}

/**
 * The Geez Bid mark, drawn like the app's NatiBrandMark: an ink tile, an
 * italic serif "G" at Flutter's Alignment(-0.3, 0.12) and the vermilion dot.
 * Pass onInk where it sits on an ink background.
 */
export function BrandMark({ size = 36, onInk = false }: { size?: number; onInk?: boolean }) {
  const glyph = size * 0.78;
  return (
    <span
      aria-hidden
      className={cx(
        "relative inline-block shrink-0 overflow-hidden",
        // On ink backgrounds the tile turns cream, as in the app's dark theme.
        onInk ? "bg-on-ink text-ink" : "bg-ink text-on-ink",
      )}
      style={{ width: size, height: size, borderRadius: size * 0.26 }}
    >
      <span
        className="absolute font-serif italic leading-none"
        style={{
          fontSize: glyph,
          left: "35%",
          top: "56%",
          // Alignment(-0.3, 0.12) puts the box 35% / 56% of the free space
          // in; the margin moves the baseline to where Flutter's height: 1.0
          // puts it (Instrument Serif's ascent is 0.99, descent 0.31).
          transform: "translate(-35%, -56%)",
          marginTop: -glyph * 0.0785,
        }}
      >
        G
      </span>
      <span
        className="absolute rounded-full bg-vermilion"
        style={{ width: size * 0.15, height: size * 0.15, top: size * 0.2, right: size * 0.2 }}
      />
    </span>
  );
}

export function PageHeader({
  eyebrow,
  title,
  description,
  actions,
}: {
  eyebrow?: string;
  title: string;
  description?: ReactNode;
  actions?: ReactNode;
}) {
  return (
    <header className="mb-6 flex flex-wrap items-end justify-between gap-4">
      <div className="min-w-0">
        {eyebrow && <p className="eyebrow mb-1">{eyebrow}</p>}
        <h1 className="font-serif text-[40px] leading-none tracking-[-0.01em]">{title}</h1>
        {description && <p className="mt-2 max-w-2xl text-fg-2">{description}</p>}
      </div>
      {actions && <div className="flex flex-wrap items-center gap-2">{actions}</div>}
    </header>
  );
}

export function Card({ className, ...props }: ComponentProps<"section">) {
  return <section className={cx("rounded-[14px] border border-line bg-surface", className)} {...props} />;
}

export function CardHeader({ title, action, eyebrow }: { title: string; action?: ReactNode; eyebrow?: string }) {
  return (
    <div className="flex items-end justify-between gap-3 border-b border-line px-5 py-4">
      <div>
        {eyebrow && <p className="eyebrow mb-0.5">{eyebrow}</p>}
        <h2 className="font-serif text-[22px] leading-none">{title}</h2>
      </div>
      {action}
    </div>
  );
}

const buttonStyles = {
  primary: "bg-ink text-on-ink hover:bg-ink-2",
  accent: "bg-vermilion text-white hover:bg-vermilion-ink",
  secondary: "border border-line-strong bg-surface text-fg hover:bg-muted",
  ghost: "text-fg-2 hover:bg-muted hover:text-fg",
  danger: "border border-bad/30 bg-bad-tint text-bad hover:bg-bad hover:text-white",
} as const;

export type ButtonVariant = keyof typeof buttonStyles;

export function buttonClass(variant: ButtonVariant = "secondary", size: "sm" | "md" = "md") {
  return cx(
    "inline-flex items-center justify-center gap-1.5 rounded-[10px] font-medium transition-colors disabled:cursor-not-allowed disabled:opacity-50",
    size === "sm" ? "h-8 px-3 text-[13px]" : "h-10 px-4 text-[14px]",
    buttonStyles[variant],
  );
}

export function ButtonLink({
  variant = "secondary",
  size = "md",
  className,
  ...props
}: ComponentProps<typeof Link> & { variant?: ButtonVariant; size?: "sm" | "md" }) {
  return <Link className={cx(buttonClass(variant, size), className)} {...props} />;
}

const tones = {
  neutral: "bg-muted text-fg-2",
  ink: "bg-ink text-on-ink",
  ok: "bg-ok-tint text-ok",
  bad: "bg-bad-tint text-bad",
  warn: "bg-brass-tint text-brass-ink",
  accent: "bg-vermilion-tint text-vermilion-ink",
  sand: "bg-sand text-fg-2",
} as const;
export type Tone = keyof typeof tones;

export function Badge({ tone = "neutral", children, dot }: { tone?: Tone; children: ReactNode; dot?: boolean }) {
  return (
    <span
      className={cx(
        "inline-flex items-center gap-1.5 whitespace-nowrap rounded-[6px] px-2 py-[3px] text-[10.5px] font-semibold uppercase tracking-[0.08em]",
        tones[tone],
      )}
    >
      {dot && <span className="size-1.5 rounded-full bg-current" />}
      {children}
    </span>
  );
}

const STATUS_TONES: Record<string, Tone> = {
  live: "ok",
  upcoming: "sand",
  queued: "warn",
  draft: "neutral",
  completed: "ink",
  cancelled: "bad",
  verified: "ok",
  awaiting_provider: "sand",
  failed: "bad",
  reconciliation_pending: "accent",
  refunded: "neutral",
  CURRENTLY_UNIQUE: "ok",
  DUPLICATE: "bad",
  WON: "warn",
  NOT_WON: "neutral",
  CLOSED_NO_WINNER: "neutral",
  active: "ok",
  suspended: "bad",
  deleted: "neutral",
  open: "accent",
  in_progress: "warn",
  resolved: "ok",
  closed: "neutral",
  pending_audit: "accent",
  audited: "ok",
  delivered: "ok",
  collected: "ok",
  unverified: "neutral",
  pending_review: "warn",
  pending: "accent",
  approved: "ok",
  rejected: "bad",
};

export function StatusBadge({ status }: { status: string }) {
  return (
    <Badge tone={STATUS_TONES[status] ?? "neutral"} dot={status === "live"}>
      {status.replace(/_/g, " ").toLowerCase()}
    </Badge>
  );
}

export function Table({ children }: { children: ReactNode }) {
  return (
    <div className="overflow-x-auto">
      <table className="w-full min-w-[720px] border-collapse text-left">{children}</table>
    </div>
  );
}

export function Th({ children, className }: { children?: ReactNode; className?: string }) {
  return <th className={cx("eyebrow whitespace-nowrap border-b border-line px-4 py-2.5 font-semibold", className)}>{children}</th>;
}

export function Td({ children, className, ...props }: ComponentProps<"td">) {
  return (
    <td className={cx("border-b border-line/70 px-4 py-3 align-middle", className)} {...props}>
      {children}
    </td>
  );
}

export function Empty({ title, children }: { title: string; children?: ReactNode }) {
  return (
    <div className="px-6 py-14 text-center">
      <p className="font-serif text-[24px]">{title}</p>
      {children && <p className="mx-auto mt-1 max-w-md text-fg-3">{children}</p>}
    </div>
  );
}

export function Field({ label, hint, children, className }: { label: string; hint?: ReactNode; children: ReactNode; className?: string }) {
  return (
    <label className={cx("block", className)}>
      <span className="mb-1.5 block text-[12.5px] font-medium text-fg-2">{label}</span>
      {children}
      {hint && <span className="mt-1 block text-[12px] text-fg-3">{hint}</span>}
    </label>
  );
}

export const inputClass =
  "w-full rounded-[10px] border border-line-strong bg-surface px-3 py-2 text-[14px] text-fg placeholder:text-fg-3 focus:border-ink focus:outline-none";

export function Input(props: ComponentProps<"input">) {
  return <input {...props} className={cx(inputClass, "h-10", props.className)} />;
}

export function Textarea(props: ComponentProps<"textarea">) {
  return <textarea {...props} className={cx(inputClass, "min-h-24", props.className)} />;
}

export function Select(props: ComponentProps<"select">) {
  return <select {...props} className={cx(inputClass, "h-10 pr-8", props.className)} />;
}

export function Thumb({ src, alt, size = 44 }: { src?: string; alt: string; size?: number }) {
  return src ? (
    <img src={src} alt={alt} width={size} height={size} className="shrink-0 rounded-[8px] border border-line object-cover" style={{ width: size, height: size }} />
  ) : (
    <span className="block shrink-0 rounded-[8px] bg-muted" style={{ width: size, height: size }} />
  );
}

/** Status / filter tabs driven by a query parameter. */
export function FilterTabs({
  base,
  param,
  current,
  options,
  extra = {},
}: {
  base: string;
  param: string;
  current?: string;
  options: { value?: string; label: string; count?: number }[];
  extra?: Record<string, string | undefined>;
}) {
  return (
    <nav className="flex flex-wrap gap-x-5 gap-y-2 border-b border-line">
      {options.map((o) => {
        const params = new URLSearchParams(Object.entries(extra).filter((e): e is [string, string] => Boolean(e[1])));
        if (o.value) params.set(param, o.value);
        const href = `${base}${params.size ? `?${params}` : ""}`;
        const active = (current ?? "") === (o.value ?? "");
        return (
          <Link
            key={o.label}
            href={href}
            className={cx(
              "-mb-px border-b-2 pb-2.5 text-[13.5px] transition-colors",
              active ? "border-vermilion font-semibold text-fg" : "border-transparent text-fg-3 hover:text-fg",
            )}
          >
            {o.label}
            {o.count !== undefined && <span className="ml-1.5 text-fg-3">{o.count}</span>}
          </Link>
        );
      })}
    </nav>
  );
}

export function Pagination({ page, pageSize, total, base, query }: { page: number; pageSize: number; total: number; base: string; query: Record<string, string | undefined> }) {
  const pages = Math.max(1, Math.ceil(total / pageSize));
  const href = (p: number) => {
    const params = new URLSearchParams(Object.entries(query).filter((e): e is [string, string] => Boolean(e[1])));
    params.set("page", String(p));
    return `${base}?${params}`;
  };
  return (
    <div className="flex items-center justify-between px-4 py-3 text-[13px] text-fg-3">
      <span>
        {total === 0 ? "No results" : `${(page - 1) * pageSize + 1}–${Math.min(page * pageSize, total)} of ${total}`}
      </span>
      <div className="flex gap-2">
        {page > 1 && <ButtonLink size="sm" href={href(page - 1)}>Previous</ButtonLink>}
        {page < pages && <ButtonLink size="sm" href={href(page + 1)}>Next</ButtonLink>}
      </div>
    </div>
  );
}

export function SearchForm({ placeholder, defaultValue, hidden = {} }: { placeholder: string; defaultValue?: string; hidden?: Record<string, string | undefined> }) {
  return (
    <form className="flex gap-2" role="search">
      {Object.entries(hidden).map(([k, v]) => (v ? <input key={k} type="hidden" name={k} value={v} /> : null))}
      <Input name="q" type="search" placeholder={placeholder} defaultValue={defaultValue} className="w-64" aria-label={placeholder} />
      <button className={buttonClass("secondary")}>Search</button>
    </form>
  );
}

export function Stat({ label, value, note, tone }: { label: string; value: ReactNode; note?: ReactNode; tone?: "accent" | "warn" }) {
  return (
    <div className="px-5 py-4">
      <p className="eyebrow">{label}</p>
      <p className={cx("mt-1.5 text-[26px] font-medium leading-none tracking-[-0.02em]", tone === "accent" && "text-vermilion-ink", tone === "warn" && "text-brass-ink")}>
        {value}
      </p>
      {note && <p className="mt-1.5 text-[12.5px] text-fg-3">{note}</p>}
    </div>
  );
}
