"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { cx } from "./ui";

export type NavItem = { href: string; label: string; badge?: number };

export function SideNav({ groups }: { groups: { title: string; items: NavItem[] }[] }) {
  const pathname = usePathname();
  return (
    <nav aria-label="Admin" className="space-y-6">
      {groups.map((g) => (
        <div key={g.title}>
          <p className="eyebrow mb-1.5 px-3 !text-on-ink/40">{g.title}</p>
          <ul className="space-y-0.5">
            {g.items.map((item) => {
              const active = item.href === "/" ? pathname === "/" : pathname.startsWith(item.href);
              return (
                <li key={item.href}>
                  <Link
                    href={item.href}
                    aria-current={active ? "page" : undefined}
                    className={cx(
                      "relative flex items-center justify-between rounded-[8px] px-3 py-2 text-[13.5px] transition-colors",
                      active ? "bg-on-ink/10 font-medium text-on-ink" : "text-on-ink/60 hover:bg-on-ink/5 hover:text-on-ink",
                    )}
                  >
                    {active && <span className="absolute top-2 bottom-2 left-0 w-[2.5px] rounded-full bg-vermilion" />}
                    {item.label}
                    {item.badge ? (
                      <span className="rounded-[5px] bg-vermilion px-1.5 text-[11px] font-semibold text-white">{item.badge}</span>
                    ) : null}
                  </Link>
                </li>
              );
            })}
          </ul>
        </div>
      ))}
    </nav>
  );
}

/** Horizontal, scrollable navigation for small screens. */
export function MobileNav({ groups }: { groups: { title: string; items: NavItem[] }[] }) {
  const pathname = usePathname();
  const items = groups.flatMap((g) => g.items);
  return (
    <nav aria-label="Admin" className="flex gap-1 overflow-x-auto border-b border-line bg-surface px-3 py-2 md:hidden">
      {items.map((item) => {
        const active = item.href === "/" ? pathname === "/" : pathname.startsWith(item.href);
        return (
          <Link
            key={item.href}
            href={item.href}
            aria-current={active ? "page" : undefined}
            className={cx(
              "shrink-0 rounded-[8px] px-3 py-1.5 text-[13px] whitespace-nowrap",
              active ? "bg-ink font-medium text-on-ink" : "text-fg-2 hover:bg-muted",
            )}
          >
            {item.label}
            {item.badge ? <span className="ml-1.5 rounded-[4px] bg-vermilion px-1 text-[10.5px] font-semibold text-white">{item.badge}</span> : null}
          </Link>
        );
      })}
    </nav>
  );
}
