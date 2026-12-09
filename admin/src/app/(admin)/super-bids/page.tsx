import type { Metadata } from "next";
import Link from "next/link";
import { ActionForm, SubmitButton } from "@/components/forms";
import { ButtonLink, Card, CardHeader, Empty, PageHeader, StatusBadge, Thumb } from "@/components/ui";
import { api } from "@/lib/api";
import { dateTime, etb, num, relative } from "@/lib/format";
import type { Auction } from "@/lib/types";
import { reorderQueue } from "./actions";

export const metadata: Metadata = { title: "Super Bid queue" };

export default async function SuperBidsPage() {
  const lineup = await api<Auction[]>("/admin/super-bids");
  const live = lineup.find((a) => a.status === "live");
  const queue = lineup.filter((a) => a.status === "queued");
  const ids = queue.map((a) => a.id);

  const move = (from: number, to: number) => {
    const next = [...ids];
    const [item] = next.splice(from, 1);
    next.splice(to, 0, item);
    return next.join(",");
  };

  return (
    <>
      <PageHeader
        eyebrow="Headline lot"
        title="Super Bid queue"
        description="Exactly one Super Bid is live at a time. When it closes, the first lot in the queue opens immediately and runs for its set length."
        actions={<ButtonLink href="/auctions/new" variant="primary">Queue a new lot</ButtonLink>}
      />

      <Card className="mb-6 overflow-hidden">
        <div className="bg-ink px-6 py-5 text-on-ink">
          <p className="eyebrow !text-brass-light">Live now</p>
          {live ? (
            <div className="mt-3 flex flex-wrap items-center gap-5">
              <Thumb src={live.imageUrls[0]} alt="" size={84} />
              <div className="min-w-0 flex-1">
                <p className="text-[12px] text-on-ink/50">{live.lotCode}</p>
                <Link href={`/auctions/${live.id}`} className="font-serif text-[30px] leading-tight hover:underline">{live.title}</Link>
                <p className="mt-1 text-[13px] text-on-ink/60">
                  {etb(live.retailValueEtb)} prize · {num(live.aggregateStats.totalTicketsIssued)} tickets · closes {relative(live.closesAt)} ({dateTime(live.closesAt)})
                </p>
              </div>
              <ButtonLink href={`/auctions/${live.id}`} className="!border-on-ink/20 !bg-transparent !text-on-ink hover:!bg-on-ink/10">Manage</ButtonLink>
            </div>
          ) : (
            <p className="mt-2 font-serif text-[26px]">No Super Bid is live.{queue.length ? " The next one opens within a few seconds." : " Queue one to start."}</p>
          )}
        </div>
      </Card>

      <Card>
        <CardHeader eyebrow={`${queue.length} waiting`} title="Up next" />
        {queue.length === 0 ? (
          <Empty title="The queue is empty">Create a Super Bid lot and choose “Join Super Bid queue”, or add a Super Bid draft from its page.</Empty>
        ) : (
          <ol>
            {queue.map((a, i) => (
              <li key={a.id} className="flex flex-wrap items-center gap-4 border-b border-line/70 px-5 py-4 last:border-0">
                <span className="w-8 font-serif text-[28px] leading-none text-brass-ink">{i + 1}</span>
                <Thumb src={a.imageUrls[0]} alt="" size={56} />
                <div className="min-w-0 flex-1">
                  <p className="eyebrow">{a.lotCode}</p>
                  <Link href={`/auctions/${a.id}`} className="font-medium hover:underline">{a.title}</Link>
                  <p className="text-[12.5px] text-fg-3">
                    {etb(a.retailValueEtb)} · runs {Math.round((a.superRunMinutes ?? 0) / 60)} h once live
                  </p>
                </div>
                <StatusBadge status={a.status} />
                <div className="flex gap-1.5">
                  <ActionForm action={reorderQueue}>
                    <input type="hidden" name="ids" value={move(i, i - 1)} />
                    <SubmitButton size="sm" variant="secondary" className={i === 0 ? "invisible" : ""}>
                      Move up
                    </SubmitButton>
                  </ActionForm>
                  <ActionForm action={reorderQueue}>
                    <input type="hidden" name="ids" value={move(i, i + 1)} />
                    <SubmitButton size="sm" variant="secondary" className={i === queue.length - 1 ? "invisible" : ""}>
                      Move down
                    </SubmitButton>
                  </ActionForm>
                </div>
              </li>
            ))}
          </ol>
        )}
      </Card>
    </>
  );
}
