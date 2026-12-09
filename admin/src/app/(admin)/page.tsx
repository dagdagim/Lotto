import Link from "next/link";
import { BarChart } from "@/components/bar-chart";
import { Badge, ButtonLink, Card, CardHeader, Empty, PageHeader, Stat, StatusBadge, Table, Td, Th } from "@/components/ui";
import { api } from "@/lib/api";
import { dateTime, etb, num, relative } from "@/lib/format";
import type { Dashboard, ProductProfitability } from "@/lib/types";

export default async function DashboardPage() {
  const [d, products] = await Promise.all([
    api<Dashboard>("/admin/dashboard"),
    api<ProductProfitability[]>("/admin/profitability"),
  ]);
  const k = d.kpis;
  const topProducts = products
    .filter((p): p is ProductProfitability & { estimatedProfitEtb: number } => p.estimatedProfitEtb !== null)
    .slice(0, 5);
  const days = d.revenueByDay.map((r) => ({
    key: r.day,
    label: new Date(`${r.day}T00:00:00Z`).toLocaleDateString("en-GB", { day: "numeric", month: "short", timeZone: "UTC" }),
    value: r.revenueEtb,
    detail: `${num(r.tickets)} tickets`,
  }));
  const fortnight = d.revenueByDay.reduce((s, r) => s + r.revenueEtb, 0);

  return (
    <>
      <PageHeader
        eyebrow={new Date().toLocaleDateString("en-GB", { weekday: "long", day: "numeric", month: "long", timeZone: "Africa/Addis_Ababa" })}
        title="Today at Nati Lotto"
        actions={<ButtonLink href="/auctions/new" variant="primary">New auction</ButtonLink>}
      />

      {(k.pendingReconciliation > 0 || k.winnersPendingAudit > 0 || k.openSupportTickets > 0) && (
        <div className="mb-6 flex flex-wrap gap-2">
          {k.pendingReconciliation > 0 && (
            <Link href="/payments?status=reconciliation_pending" className="rounded-[10px] border border-vermilion/30 bg-vermilion-tint px-3 py-2 text-[13px] text-vermilion-ink hover:border-vermilion">
              {k.pendingReconciliation} payment{k.pendingReconciliation > 1 ? "s" : ""} waiting for reconciliation →
            </Link>
          )}
          {k.winnersPendingAudit > 0 && (
            <Link href="/winners" className="rounded-[10px] border border-brass/30 bg-brass-tint px-3 py-2 text-[13px] text-brass-ink hover:border-brass">
              {k.winnersPendingAudit} winner{k.winnersPendingAudit > 1 ? "s" : ""} to audit →
            </Link>
          )}
          {k.openSupportTickets > 0 && (
            <Link href="/support?status=open" className="rounded-[10px] border border-line-strong bg-surface px-3 py-2 text-[13px] text-fg-2 hover:border-ink">
              {k.openSupportTickets} open support request{k.openSupportTickets > 1 ? "s" : ""} →
            </Link>
          )}
        </div>
      )}

      <Card className="mb-6 grid grid-cols-2 divide-line lg:grid-cols-4 lg:divide-x [&>*]:border-line max-lg:[&>*:nth-child(-n+2)]:border-b">
        <Stat label="Revenue today" value={etb(k.revenueTodayEtb)} note={`${num(k.ticketsToday)} tickets sold`} />
        <Stat label="Revenue all time" value={etb(k.revenueTotalEtb)} note="Verified payments only" />
        <Stat label="Live lots" value={k.liveAuctions} note={`${k.queuedSuperBids} Super Bid${k.queuedSuperBids === 1 ? "" : "s"} queued`} />
        <Stat label="Active members" value={num(k.activeUsers)} note={`${k.newUsersToday} joined today`} />
      </Card>

      <Card className="mb-6">
        <CardHeader
          eyebrow="Income less listed product value"
          title="Most profitable products"
          action={<Link href="/profitability" className="text-[13px] text-fg-2 hover:text-fg">Full report →</Link>}
        />
        {topProducts.length === 0 ? (
          <Empty title="No verified product sales yet">Profitability appears after ticket payments are verified.</Empty>
        ) : (
          <>
            <Table>
              <thead>
                <tr>
                  <Th>Rank</Th>
                  <Th>Product</Th>
                  <Th className="text-right">Verified income</Th>
                  <Th className="text-right">Listed value</Th>
                  <Th className="text-right">Est. gross profit</Th>
                </tr>
              </thead>
              <tbody>
                {topProducts.map((product, index) => (
                  <tr key={product.id}>
                    <Td className="text-fg-3">{index + 1}</Td>
                    <Td>
                      <Link href={`/auctions/${product.id}`} className="font-medium hover:underline">{product.title}</Link>
                      <p className="text-[12px] text-fg-3">{product.lotCode}</p>
                    </Td>
                    <Td className="text-right">{etb(product.verifiedRevenueEtb)}</Td>
                    <Td className="text-right">{etb(product.retailValueEtb)}</Td>
                    <Td className="text-right font-medium">{etb(product.estimatedProfitEtb)}</Td>
                  </tr>
                ))}
              </tbody>
            </Table>
            <p className="px-5 py-3 text-[12px] text-fg-3">
              Estimate excludes payment fees, delivery, and other costs. Live auctions are still in progress.
            </p>
          </>
        )}
      </Card>

      <div className="grid items-start gap-6 xl:grid-cols-[1.6fr_1fr]">
        <Card>
          <CardHeader eyebrow="Last 14 days" title="Verified revenue" action={<span className="text-[13px] text-fg-3">{etb(fortnight)} in total</span>} />
          <div className="px-4 pt-5 pb-3">
            <BarChart bars={days} caption="Verified ticket revenue per day in ETB, last 14 days" xTickEvery={2} />
          </div>
        </Card>

        <Card>
          <CardHeader eyebrow="Live" title="Closing next" action={<Link href="/auctions?status=live" className="text-[13px] text-fg-2 hover:text-fg">All live →</Link>} />
          {d.closingSoon.length === 0 ? (
            <Empty title="Nothing live">Publish a lot to open bidding.</Empty>
          ) : (
            <ul>
              {d.closingSoon.map((a) => (
                <li key={a.id} className="border-b border-line/70 last:border-0">
                  <Link href={`/auctions/${a.id}`} className="flex items-center justify-between gap-3 px-5 py-3 hover:bg-paper">
                    <div className="min-w-0">
                      <p className="eyebrow">
                        {a.lotCode}
                        {a.isSuperBid && <span className="ml-2 text-brass-ink">Super Bid</span>}
                        {a.isAdminFlash && <span className="ml-2 text-vermilion-ink">Flash</span>}
                      </p>
                      <p className="truncate font-medium">{a.title}</p>
                    </div>
                    <div className="shrink-0 text-right">
                      <p className="font-medium">{relative(a.closesAt)}</p>
                      <p className="text-[12px] text-fg-3">{num(a.ticketsIssued)} tickets</p>
                    </div>
                  </Link>
                </li>
              ))}
            </ul>
          )}
        </Card>
      </div>

      <Card className="mt-6">
        <CardHeader title="Latest payments" action={<Link href="/payments" className="text-[13px] text-fg-2 hover:text-fg">All payments →</Link>} />
        <Table>
          <thead>
            <tr>
              <Th>Receipt</Th>
              <Th>Member</Th>
              <Th>Lot</Th>
              <Th>Method</Th>
              <Th>Status</Th>
              <Th className="text-right">When</Th>
            </tr>
          </thead>
          <tbody>
            {d.recentPayments.map((p) => (
              <tr key={p.id}>
                <Td className="font-medium">{p.receiptId}</Td>
                <Td>{p.userName}</Td>
                <Td className="max-w-56 truncate">{p.auctionTitle}</Td>
                <Td><Badge tone="sand">{p.method.replace("_", " ")}</Badge></Td>
                <Td><StatusBadge status={p.status} /></Td>
                <Td className="text-right text-fg-3">{dateTime(p.createdAt)}</Td>
              </tr>
            ))}
          </tbody>
        </Table>
      </Card>
    </>
  );
}
