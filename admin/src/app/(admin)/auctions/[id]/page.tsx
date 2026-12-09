import type { Metadata } from "next";
import Link from "next/link";
import { BarChart } from "@/components/bar-chart";
import { ActionForm, SubmitButton } from "@/components/forms";
import { Badge, ButtonLink, Card, CardHeader, Empty, Input, PageHeader, Stat, StatusBadge } from "@/components/ui";
import { api } from "@/lib/api";
import { dateTime, etb, num, relative } from "@/lib/format";
import type { AuctionCategory, AuctionDetail } from "@/lib/types";
import { cancelAuction, closeAuction, deleteAuction, publishAuction, setFlash, updateAuction } from "../actions";
import { AuctionForm } from "../auction-form";

export async function generateMetadata({ params }: PageProps<"/auctions/[id]">): Promise<Metadata> {
  const { id } = await params;
  return { title: `Auction ${id}` };
}

export default async function AuctionPage({ params }: PageProps<"/auctions/[id]">) {
  const { id } = await params;
  const [{ auction: a, stats, distribution, recentBids }, categories] = await Promise.all([
    api<AuctionDetail>(`/admin/auctions/${id}`),
    api<AuctionCategory[]>("/admin/auction-categories"),
  ]);
  const final = a.status === "completed" || a.status === "cancelled";
  const locked = a.aggregateStats.totalTicketsIssued > 0;

  return (
    <>
      <Link href="/auctions" className="mb-3 inline-block text-[13px] text-fg-3 hover:text-fg">← Auctions</Link>
      <PageHeader
        eyebrow={`${a.lotCode}${a.isSuperBid ? " · Super Bid" : ""}`}
        title={a.title}
        description={
          <span className="flex flex-wrap items-center gap-2">
            <StatusBadge status={a.status} />
            {a.isAdminFlash && <Badge tone="accent">Admin flash · {a.flashDurationMinutes} min</Badge>}
            {a.isFeatured && <Badge tone="sand">Featured</Badge>}
            <span className="text-fg-3">
              {a.status === "live" && <>Closes {relative(a.closesAt)} · {dateTime(a.closesAt)}</>}
              {a.status === "upcoming" && <>Opens {relative(a.opensAt)} · {dateTime(a.opensAt)}</>}
              {a.status === "queued" && <>Queue position #{a.queuePosition} · runs {Math.round((a.superRunMinutes ?? 0) / 60)} h once promoted</>}
              {final && <>Closed {dateTime(a.closesAt)}</>}
            </span>
          </span>
        }
      />

      {/* Lifecycle actions */}
      <Card className="mb-6 flex flex-wrap items-start gap-x-8 gap-y-4 p-5">
        {a.status === "draft" && (
          <>
            <ActionForm action={publishAuction.bind(null, a.id)} className="flex items-center gap-2">
              <input type="hidden" name="mode" value="schedule" />
              <SubmitButton variant="primary">Publish on schedule</SubmitButton>
            </ActionForm>
            {a.isSuperBid && (
              <ActionForm action={publishAuction.bind(null, a.id)}>
                <input type="hidden" name="mode" value="queue" />
                <SubmitButton variant="secondary">Add to Super Bid queue</SubmitButton>
              </ActionForm>
            )}
            {!locked && (
              <ActionForm action={deleteAuction.bind(null, a.id)}>
                <SubmitButton variant="danger" confirm="Delete this draft permanently?">Delete draft</SubmitButton>
              </ActionForm>
            )}
          </>
        )}

        {a.status === "live" && (
          <>
            <ActionForm action={closeAuction.bind(null, a.id)}>
              <SubmitButton variant="primary" confirm="Close this lot now and settle the winner? This cannot be undone.">
                Close &amp; settle now
              </SubmitButton>
            </ActionForm>
            <ActionForm action={setFlash.bind(null, a.id)} className="flex items-end gap-2">
              {a.isAdminFlash ? (
                <>
                  <input type="hidden" name="enabled" value="false" />
                  <SubmitButton variant="secondary">End admin flash</SubmitButton>
                </>
              ) : (
                <>
                  <input type="hidden" name="enabled" value="true" />
                  <label className="text-[12.5px] text-fg-2">
                    Flash for
                    <Input name="minutes" type="number" min={5} max={2880} defaultValue={45} className="mt-1 !h-10 w-24" />
                  </label>
                  <SubmitButton variant="accent" confirm="Shorten this lot to the flash window? Its original closing time is restored when the flash ends.">
                    Start flash
                  </SubmitButton>
                </>
              )}
            </ActionForm>
          </>
        )}

        {!final && (
          <ActionForm action={cancelAuction.bind(null, a.id)} className="ml-auto flex items-end gap-2">
            <label className="text-[12.5px] text-fg-2">
              Cancellation reason
              <Input name="reason" required minLength={3} placeholder="Supplier delay" className="mt-1 w-56" />
            </label>
            <SubmitButton variant="danger" confirm="Cancel this lot and refund every ticket sold for it?">
              Cancel &amp; refund
            </SubmitButton>
          </ActionForm>
        )}
        {final && <p className="text-fg-2">{a.winnerSummaryText ?? "This lot is final."}</p>}
      </Card>

      <Card className="mb-6 grid grid-cols-2 lg:grid-cols-4 lg:divide-x lg:divide-line">
        <Stat label="Tickets" value={num(a.aggregateStats.totalTicketsIssued)} note={`${etb(a.ticketPriceEtb)} each · ${num(a.aggregateStats.uniqueParticipantsCount)} members`} />
        <Stat label="Verified revenue" value={etb(stats.revenueEtb)} note={`Prize value ${etb(a.retailValueEtb)}`} />
        <Stat label="Unique amounts" value={num(stats.uniqueAmounts)} note={`of ${num(stats.distinctAmounts)} distinct amounts`} />
        <Stat label="Lowest unique now" value={stats.currentLowestUnique ? `${stats.currentLowestUnique} ETB` : "—"} note="Private: never shown to members" tone="accent" />
      </Card>

      <div className="mb-6 grid items-start gap-6 xl:grid-cols-[1.4fr_1fr]">
        <Card>
          <CardHeader eyebrow="Admin only" title="Bid distribution" action={
            <span className="flex items-center gap-3 text-[12px] text-fg-3">
              <span className="flex items-center gap-1.5"><span className="size-2.5 rounded-[2px] bg-vermilion" />Unique</span>
              <span className="flex items-center gap-1.5"><span className="size-2.5 rounded-[2px] bg-[#8c8578]" />Duplicated</span>
            </span>
          } />
          <div className="px-4 pt-5 pb-3">
            {distribution.length === 0 ? (
              <Empty title="No bids yet" />
            ) : (
              <BarChart
                bars={distribution.slice(0, 40).map((d) => ({
                  key: d.amount,
                  label: d.amount,
                  value: d.count,
                  highlight: d.count === 1,
                  detail: d.count === 1 ? "Unique" : "Duplicated",
                }))}
               
                caption="Number of tickets per bid amount, lowest 40 amounts"
                xTickEvery={Math.max(1, Math.ceil(Math.min(40, distribution.length) / 10))}
              />
            )}
            <p className="mt-2 px-2 text-[12px] text-fg-3">Lowest 40 amounts. Members never see this before paying.</p>
          </div>
        </Card>

        <Card>
          <CardHeader title="Latest tickets" action={<Link href={`/bids?auctionId=${a.id}`} className="text-[13px] text-fg-2 hover:text-fg">All bids →</Link>} />
          {recentBids.length === 0 ? (
            <Empty title="No tickets sold" />
          ) : (
            <ul className="max-h-[360px] overflow-y-auto">
              {recentBids.slice(0, 20).map((b) => (
                <li key={b.id} className="flex items-center justify-between gap-3 border-b border-line/70 px-5 py-2.5 last:border-0">
                  <div className="min-w-0">
                    <Link href={`/users/${b.userId}`} className="block truncate font-medium hover:underline">{b.userName}</Link>
                    <p className="text-[12px] text-fg-3">{b.ticketReference} · {dateTime(b.createdAt)}</p>
                  </div>
                  <div className="flex shrink-0 items-center gap-2">
                    <span className="font-medium">{b.amount}</span>
                    <StatusBadge status={b.status} />
                  </div>
                </li>
              ))}
            </ul>
          )}
        </Card>
      </div>

      {!final ? (
        <Card>
          <CardHeader eyebrow={locked ? "Some fields are locked because tickets were sold" : "Details"} title="Edit lot" />
          <div className="p-6">
            <AuctionForm action={updateAuction.bind(null, a.id, locked)} auction={a} categories={categories} locked={locked} />
          </div>
        </Card>
      ) : (
        <Card className="p-6">
          <p className="eyebrow mb-2">Description</p>
          <p className="max-w-3xl text-fg-2">{a.description || "—"}</p>
          <div className="mt-4 flex gap-3">
            {a.imageUrls.map((src) => (
              <img key={src} src={src} alt="" className="size-24 rounded-[10px] border border-line object-cover" />
            ))}
          </div>
          <div className="mt-5">
            <ButtonLink href={`/bids?auctionId=${a.id}`} size="sm">View all bids</ButtonLink>
          </div>
        </Card>
      )}
    </>
  );
}
