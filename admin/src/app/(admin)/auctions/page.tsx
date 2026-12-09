import type { Metadata } from "next";
import Link from "next/link";
import { Badge, ButtonLink, Card, Empty, FilterTabs, PageHeader, SearchForm, StatusBadge, Table, Td, Th, Thumb } from "@/components/ui";
import { api } from "@/lib/api";
import { dateTime, etb, num, relative } from "@/lib/format";
import type { Auction, AuctionStatus } from "@/lib/types";

export const metadata: Metadata = { title: "Auctions" };

const STATUSES: { value?: AuctionStatus; label: string }[] = [
  { label: "All" },
  { value: "live", label: "Live" },
  { value: "upcoming", label: "Upcoming" },
  { value: "queued", label: "Queued" },
  { value: "draft", label: "Drafts" },
  { value: "completed", label: "Completed" },
  { value: "cancelled", label: "Cancelled" },
];

export default async function AuctionsPage({ searchParams }: PageProps<"/auctions">) {
  const sp = await searchParams;
  const status = typeof sp.status === "string" ? sp.status : undefined;
  const q = typeof sp.q === "string" ? sp.q : undefined;
  const query = new URLSearchParams(Object.entries({ status, q }).filter((e): e is [string, string] => Boolean(e[1])));
  const auctions = await api<Auction[]>(`/admin/auctions${query.size ? `?${query}` : ""}`);

  return (
    <>
      <PageHeader
        eyebrow="Catalogue"
        title="Auctions"
        description="Every lot, from draft to settlement. Times are shown in Addis Ababa time."
        actions={<ButtonLink href="/auctions/new" variant="primary">New auction</ButtonLink>}
      />
      <div className="mb-4 flex flex-wrap items-end justify-between gap-4">
        <FilterTabs base="/auctions" param="status" current={status} options={STATUSES} extra={{ q }} />
        <SearchForm placeholder="Search title or lot code" defaultValue={q} hidden={{ status }} />
      </div>
      <Card>
        {auctions.length === 0 ? (
          <Empty title="No auctions here">Try another status, or create a new lot.</Empty>
        ) : (
          <Table>
            <thead>
              <tr>
                <Th>Lot</Th>
                <Th>Status</Th>
                <Th className="text-right">Value</Th>
                <Th className="text-right">Ticket</Th>
                <Th className="text-right">Tickets</Th>
                <Th>Window</Th>
                <Th>Result</Th>
              </tr>
            </thead>
            <tbody>
              {auctions.map((a) => (
                <tr key={a.id} className="hover:bg-paper">
                  <Td>
                    <Link href={`/auctions/${a.id}`} className="flex items-center gap-3">
                      <Thumb src={a.imageUrls[0]} alt="" />
                      <span className="min-w-0">
                        <span className="eyebrow block">
                          {a.lotCode}
                          {a.isSuperBid && <span className="ml-2 text-brass-ink">Super Bid</span>}
                        </span>
                        <span className="block max-w-72 truncate font-medium hover:underline">{a.title}</span>
                      </span>
                    </Link>
                  </Td>
                  <Td>
                    <div className="flex flex-wrap gap-1">
                      <StatusBadge status={a.status} />
                      {a.isAdminFlash && <Badge tone="accent">flash</Badge>}
                      {a.status === "queued" && a.queuePosition && <Badge tone="warn">#{a.queuePosition}</Badge>}
                    </div>
                  </Td>
                  <Td className="text-right">{etb(a.retailValueEtb)}</Td>
                  <Td className="text-right">{etb(a.ticketPriceEtb)}</Td>
                  <Td className="text-right">{num(a.aggregateStats.totalTicketsIssued)}</Td>
                  <Td className="whitespace-nowrap text-fg-2">
                    {a.status === "live" ? (
                      <>Closes {relative(a.closesAt)}</>
                    ) : a.status === "upcoming" ? (
                      <>Opens {relative(a.opensAt)}</>
                    ) : a.status === "queued" ? (
                      <>After current Super Bid</>
                    ) : (
                      <>{dateTime(a.closesAt)}</>
                    )}
                  </Td>
                  <Td className="max-w-56 truncate text-fg-3">{a.winnerSummaryText ?? "—"}</Td>
                </tr>
              ))}
            </tbody>
          </Table>
        )}
      </Card>
    </>
  );
}
