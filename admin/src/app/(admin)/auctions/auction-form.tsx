"use client";

import { useRef, useState, useTransition } from "react";
import { ActionForm, SubmitButton, type FormAction } from "@/components/forms";
import { buttonClass, Field, Input, Select, Textarea, cx } from "@/components/ui";
import type { Auction, AuctionCategory, Spec } from "@/lib/types";
import { uploadImage } from "./actions";

/** How many tickets cover the prize, so the price can be sanity-checked while typing. */
function BreakEven({ retail, price }: { retail: string; price: string }) {
  const value = Number(retail.replace(/,/g, ""));
  const each = Number(price);
  const ready = value > 0 && each >= 1;
  return (
    <div className="flex flex-col justify-end rounded-[10px] border border-line bg-paper px-3 py-2.5 text-[13px]" aria-live="polite">
      <span className="eyebrow">Tickets to cover the prize</span>
      <span className="mt-0.5 font-medium tabular-nums">
        {ready ? `${Math.ceil(value / each).toLocaleString("en-US")} tickets at ${each.toLocaleString("en-US")} ETB` : "Enter the value and price"}
      </span>
    </div>
  );
}

function localInput(date: Date) {
  return new Date(date.getTime() + 3 * 3600_000).toISOString().slice(0, 16);
}

export function AuctionForm({
  action,
  auction,
  categories,
  locked = false,
}: {
  action: FormAction;
  auction?: Auction;
  categories: AuctionCategory[];
  /** Tickets were sold: value, category and opening time can't change. */
  locked?: boolean;
}) {
  const [images, setImages] = useState<string[]>(auction?.imageUrls ?? []);
  const [specs, setSpecs] = useState<Spec[]>(auction?.specs.length ? auction.specs : [{ label: "", value: "" }]);
  const [superBid, setSuperBid] = useState(auction?.isSuperBid ?? false);
  const [retail, setRetail] = useState(String(auction?.retailValueEtb ?? ""));
  const [price, setPrice] = useState(String(auction?.ticketPriceEtb ?? 50));
  const [uploadError, setUploadError] = useState<string | null>(null);
  const [uploading, startUpload] = useTransition();
  const fileRef = useRef<HTMLInputElement>(null);

  const now = new Date();
  const defaults = {
    opensAt: auction ? localInput(new Date(auction.opensAt)) : localInput(now),
    closesAt: auction ? localInput(new Date(auction.closesAt)) : localInput(new Date(now.getTime() + 3 * 24 * 3600_000)),
  };

  function onFiles(files: FileList | null) {
    if (!files?.length) return;
    setUploadError(null);
    startUpload(async () => {
      for (const file of Array.from(files)) {
        const fd = new FormData();
        fd.set("file", file);
        const res = await uploadImage(fd);
        if (res.url) setImages((prev) => [...prev, res.url!]);
        else setUploadError(res.error ?? "Upload failed.");
      }
      if (fileRef.current) fileRef.current.value = "";
    });
  }

  return (
    <ActionForm action={action} className="space-y-8">
      <input type="hidden" name="images" value={JSON.stringify(images)} />
      <input type="hidden" name="specs" value={JSON.stringify(specs)} />

      <section className="grid gap-5 md:grid-cols-2">
        <Field label="Title" className="md:col-span-2">
          <Input name="title" required minLength={3} maxLength={120} defaultValue={auction?.title} placeholder="2026 BYD Tang Flagship EV SUV" />
        </Field>
        <Field label="Subtitle" className="md:col-span-2">
          <Input name="subtitle" maxLength={160} defaultValue={auction?.subtitle} placeholder="AWD Dual-Motor • 7-Seat • 530 km Range" />
        </Field>
        <Field label="Category" hint={locked ? "Locked after tickets are sold." : undefined}>
          <Select name="category" defaultValue={auction?.category ?? "electronics"} disabled={locked}>
            {categories.map((category) => (
              <option key={category.slug} value={category.slug}>{category.name}</option>
            ))}
          </Select>
        </Field>
        <Field label="Retail value (ETB)" hint={locked ? "Locked after tickets are sold." : undefined}>
          <Input name="retailValueEtb" inputMode="numeric" required pattern="[0-9,]+" value={retail} onChange={(e) => setRetail(e.target.value)} disabled={locked} placeholder="285000" />
        </Field>
        <Field
          label="Ticket price (ETB)"
          hint={locked ? "Locked after tickets are sold: everyone in a draw pays the same." : "What members pay for one ticket, which carries one bid."}
        >
          <Input name="ticketPriceEtb" type="number" required min={1} max={10000} step={1} value={price} onChange={(e) => setPrice(e.target.value)} disabled={locked} />
        </Field>
        <BreakEven retail={retail} price={price} />
        <Field label="Description" className="md:col-span-2">
          <Textarea name="description" maxLength={4000} defaultValue={auction?.description} rows={4} />
        </Field>
        <Field label="Condition">
          <Input name="condition" maxLength={120} defaultValue={auction?.condition} placeholder="Brand New, Factory Sealed" />
        </Field>
        <Field label="Warranty">
          <Input name="warrantySummary" maxLength={200} defaultValue={auction?.warrantySummary} placeholder="1-Year Official Warranty" />
        </Field>
      </section>

      <section>
        <p className="eyebrow mb-3">Photos</p>
        <div className="flex flex-wrap gap-3">
          {images.map((src, i) => (
            <figure key={src + i} className="group relative">
              <img src={src} alt={`Photo ${i + 1}`} className="size-28 rounded-[10px] border border-line object-cover" />
              {i === 0 && <span className="absolute bottom-1.5 left-1.5 rounded-[5px] bg-ink/80 px-1.5 text-[10px] font-semibold text-on-ink uppercase">Cover</span>}
              <button
                type="button"
                onClick={() => setImages((prev) => prev.filter((_, j) => j !== i))}
                className="absolute top-1.5 right-1.5 rounded-[6px] bg-surface/95 px-1.5 text-[12px] text-bad shadow-sm"
                aria-label={`Remove photo ${i + 1}`}
              >
                Remove
              </button>
            </figure>
          ))}
          <label className={cx("flex size-28 cursor-pointer flex-col items-center justify-center rounded-[10px] border border-dashed border-line-strong text-center text-[12.5px] text-fg-3 hover:border-ink hover:text-fg", uploading && "opacity-60")}>
            {uploading ? "Uploading…" : <>Add photo<span className="text-[11px]">JPEG · PNG · WebP</span></>}
            <input ref={fileRef} type="file" accept="image/jpeg,image/png,image/webp" multiple className="sr-only" onChange={(e) => onFiles(e.target.files)} disabled={uploading} />
          </label>
        </div>
        {uploadError && <p role="alert" className="mt-2 text-[13px] text-bad">{uploadError}</p>}
      </section>

      <section>
        <p className="eyebrow mb-3">Specifications</p>
        <div className="space-y-2">
          {specs.map((s, i) => (
            <div key={i} className="flex gap-2">
              <Input aria-label="Spec label" placeholder="Storage" value={s.label} onChange={(e) => setSpecs((p) => p.map((x, j) => (j === i ? { ...x, label: e.target.value } : x)))} className="max-w-48" />
              <Input aria-label="Spec value" placeholder="512GB NVMe SSD" value={s.value} onChange={(e) => setSpecs((p) => p.map((x, j) => (j === i ? { ...x, value: e.target.value } : x)))} />
              <button type="button" className={buttonClass("ghost")} onClick={() => setSpecs((p) => p.filter((_, j) => j !== i))} aria-label="Remove spec">
                ✕
              </button>
            </div>
          ))}
        </div>
        <button type="button" className={cx(buttonClass("secondary", "sm"), "mt-3")} onClick={() => setSpecs((p) => [...p, { label: "", value: "" }])}>
          Add specification
        </button>
      </section>

      <section className="grid gap-5 md:grid-cols-2">
        <Field label="Opens (Addis Ababa time)" hint={locked ? "Locked after tickets are sold." : undefined}>
          <Input name="opensAt" type="datetime-local" required defaultValue={defaults.opensAt} disabled={locked} />
        </Field>
        <Field label="Closes (Addis Ababa time)">
          <Input name="closesAt" type="datetime-local" required defaultValue={defaults.closesAt} />
        </Field>
        {locked && <input type="hidden" name="opensAt" value={defaults.opensAt} />}
        <label className="flex items-start gap-3 rounded-[10px] border border-line bg-paper p-3">
          <input type="checkbox" name="isFeatured" defaultChecked={auction?.isFeatured} className="mt-1 accent-ink" />
          <span>
            <span className="font-medium">Featured</span>
            <span className="block text-[12.5px] text-fg-3">Shown first in “Live right now”.</span>
          </span>
        </label>
        <label className="flex items-start gap-3 rounded-[10px] border border-brass/40 bg-brass-tint/50 p-3">
          <input type="checkbox" name="isSuperBid" checked={superBid} onChange={(e) => setSuperBid(e.target.checked)} className="mt-1 accent-brass" />
          <span>
            <span className="font-medium">Super Bid</span>
            <span className="block text-[12.5px] text-fg-3">Headline lot. Only one runs at a time; others wait in the queue.</span>
          </span>
        </label>
        {superBid && (
          <Field label="Run length when promoted (hours)" hint="Used when this lot leaves the queue. Leave empty to use the open → close window.">
            <Input name="superRunHours" type="number" min={1} step="0.5" defaultValue={auction?.superRunMinutes ? auction.superRunMinutes / 60 : undefined} placeholder="72" />
          </Field>
        )}
      </section>

      {!auction && (
        <section>
          <p className="eyebrow mb-3">When saved</p>
          <div className="grid gap-2 md:grid-cols-3">
            {[
              ["draft", "Save as draft", "Hidden until you publish it."],
              ["schedule", "Schedule", "Goes live at the opening time."],
              ["queue", "Join Super Bid queue", "Opens when the current Super Bid closes."],
            ].map(([value, label, hint], i) => (
              <label key={value} className="flex cursor-pointer items-start gap-3 rounded-[10px] border border-line bg-surface p-3 has-checked:border-ink">
                <input type="radio" name="mode" value={value} defaultChecked={i === 0} className="mt-1 accent-ink" />
                <span>
                  <span className="font-medium">{label}</span>
                  <span className="block text-[12.5px] text-fg-3">{hint}</span>
                </span>
              </label>
            ))}
          </div>
        </section>
      )}

      <div className="flex items-center gap-3 border-t border-line pt-5">
        <SubmitButton pendingLabel="Saving…">{auction ? "Save changes" : "Create auction"}</SubmitButton>
        {uploading && <span className="text-[13px] text-fg-3">Wait for photos to finish uploading.</span>}
      </div>
    </ActionForm>
  );
}
