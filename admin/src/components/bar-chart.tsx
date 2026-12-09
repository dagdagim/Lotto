"use client";

import { useId, useState } from "react";

export type Bar = { key: string; label: string; value: number; highlight?: boolean; detail?: string };

/**
 * Single-measure bar chart (inline SVG). One hue for the measure; `highlight`
 * marks the bars that matter against a neutral context colour. Hover/focus
 * shows a tooltip; a visually hidden table carries the same data.
 */
export function BarChart({
  bars,
  height = 200,
  color = "var(--color-vermilion)",
  contextColor = "#8c8578",
  caption,
  xTickEvery = 1,
}: {
  bars: Bar[];
  height?: number;
  color?: string;
  contextColor?: string;
  caption: string;
  xTickEvery?: number;
}) {
  const id = useId();
  // Formatting lives here: functions can't be passed from Server Components.
  const format = (v: number) => numberFormat.format(v);
  const [active, setActive] = useState<number | null>(null);
  const width = 720;
  const pad = { top: 12, right: 8, bottom: 26, left: 48 };
  const innerW = width - pad.left - pad.right;
  const innerH = height - pad.top - pad.bottom;
  const max = Math.max(1, ...bars.map((b) => b.value));
  const step = niceStep(max / 3);
  const top = Math.ceil(max / step) * step;
  const ticks = Array.from({ length: Math.round(top / step) + 1 }, (_, i) => i * step);
  const slot = innerW / Math.max(1, bars.length);
  const gap = 2;
  const barW = Math.max(2, Math.min(36, slot - gap));
  const y = (v: number) => pad.top + innerH - (v / top) * innerH;
  const hasHighlight = bars.some((b) => b.highlight !== undefined);

  const current = active === null ? null : bars[active];
  const tipX = active === null ? 0 : ((pad.left + active * slot + slot / 2) / width) * 100;

  return (
    <figure className="relative">
      <svg viewBox={`0 0 ${width} ${height}`} className="block h-auto w-full" role="img" aria-labelledby={`${id}-cap`}>
        {ticks.map((t) => (
          <g key={t}>
            <line x1={pad.left} x2={width - pad.right} y1={y(t)} y2={y(t)} stroke="var(--color-line)" strokeWidth={1} />
            <text x={pad.left - 8} y={y(t)} dy="0.32em" textAnchor="end" className="fill-fg-3 text-[11px]">
              {format(t)}
            </text>
          </g>
        ))}
        {bars.map((b, i) => {
          const x = pad.left + i * slot + (slot - barW) / 2;
          const h = Math.max(b.value > 0 ? 2 : 0, y(0) - y(b.value));
          const r = Math.min(4, barW / 2, h);
          const fill = hasHighlight && !b.highlight ? contextColor : color;
          return (
            <g key={b.key}>
              {h > 0 && (
                <path
                  d={roundedTop(x, y(0) - h, barW, h, r)}
                  fill={fill}
                  opacity={active === null || active === i ? 1 : 0.45}
                />
              )}
              {i % xTickEvery === 0 && (
                <text x={x + barW / 2} y={height - 8} textAnchor="middle" className="fill-fg-3 text-[11px]">
                  {b.label}
                </text>
              )}
              {/* Hit target: the full column, larger than the mark. */}
              <rect
                x={pad.left + i * slot}
                y={pad.top}
                width={slot}
                height={innerH}
                fill="transparent"
                tabIndex={0}
                aria-label={`${b.label}: ${format(b.value)}`}
                onMouseEnter={() => setActive(i)}
                onMouseLeave={() => setActive(null)}
                onFocus={() => setActive(i)}
                onBlur={() => setActive(null)}
                className="cursor-default outline-none"
              />
            </g>
          );
        })}
        <line x1={pad.left} x2={width - pad.right} y1={y(0)} y2={y(0)} stroke="var(--color-line-strong)" strokeWidth={1} />
      </svg>
      {current && (
        <div
          role="tooltip"
          className="pointer-events-none absolute top-0 z-10 -translate-x-1/2 rounded-[8px] bg-ink px-2.5 py-1.5 text-[12px] whitespace-nowrap text-on-ink shadow-lg"
          style={{ left: `${Math.min(92, Math.max(8, tipX))}%` }}
        >
          <span className="text-on-ink/60">{current.label}</span>{" "}
          <span className="font-semibold">{format(current.value)}</span>
          {current.detail && <span className="block text-on-ink/60">{current.detail}</span>}
        </div>
      )}
      <figcaption id={`${id}-cap`} className="sr-only">
        {caption}
      </figcaption>
      <table className="sr-only">
        <caption>{caption}</caption>
        <tbody>
          {bars.map((b) => (
            <tr key={b.key}>
              <th scope="row">{b.label}</th>
              <td>{format(b.value)}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </figure>
  );
}

const numberFormat = new Intl.NumberFormat("en-US", { maximumFractionDigits: 0 });

function roundedTop(x: number, y: number, w: number, h: number, r: number) {
  return `M${x},${y + h} V${y + r} Q${x},${y} ${x + r},${y} H${x + w - r} Q${x + w},${y} ${x + w},${y + r} V${y + h} Z`;
}

function niceStep(raw: number) {
  if (raw <= 0) return 1;
  const pow = 10 ** Math.floor(Math.log10(raw));
  const n = raw / pow;
  return (n <= 1 ? 1 : n <= 2 ? 2 : n <= 5 ? 5 : 10) * pow;
}
