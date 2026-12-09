import type { Metadata } from "next";
import Link from "next/link";
import { Badge, buttonClass, Card, Empty, Field, FilterTabs, PageHeader, Pagination, SearchForm, Select, StatusBadge, Table, Td, Th } from "@/components/ui";
import { api } from "@/lib/api";
import { dateTime } from "@/lib/format";
import type { Bid, Page } from "@/lib/types";

export const metadata: Metadata = { title: "Bids" };

const TABS = [
  { label: "All" },
  { value: "currently_unique", label: "Currently unique" },
  { value: "duplicate", label: "Duplicate" },
  { value: "won", label: "Won" },
  { value: "not_won", label: "Not won" },
  { value: "closed_no_winner", label: "No winner" },
];

export default async function BidsPage({ searchParams }: PageProps<"/bids">) {
  const sp = await searchParams;
  const str = (k: string) => (typeof sp[k] === "string" ? (sp[k] as string) : undefined);
  const status = str("status");
  const q = str("q");
  const auctionId = str("auctionId");
  const page = Number(sp.page ?? 1) || 1;
  const sort = str("sort") === "amountDesc" ? "amountDesc" : "amountAsc";
  const pageSizeValue = Number(str("pageSize") ?? 100);
  const pageSize = [25, 50, 100].includes(pageSizeValue) ? pageSizeValue : 100;
  const params = new URLSearchParams(
    Object.entries({ status, q, auctionId, sort, pageSize: String(pageSize), page: String(page) })
      .filter((e): e is [string, string] => Boolean(e[1])),
  );
  const data = await api<Page<Bid>>(`/admin/bids?${params}`);

  return (
    <>
      <PageHeader eyebrow="Ledger" title="Bids" description="Every accepted bid with its ticket. One ticket, one bid." />
      {auctionId && (
        <p className="mb-4 text-[13px] text-fg-2">
          Filtered to one lot · <Link href="/bids" className="underline">Show all lots</Link>
        </p>
      )}
      <p className="mb-4 max-w-3xl text-[13px] text-fg-2">
        Not won means this ticket was not the lowest amount picked exactly once when the lot closed. No winner means no amount was picked exactly once. Times picked counts tickets using the same amount on that lot.
      </p>
      <div className="mb-4 flex flex-wrap items-end justify-between gap-4">
        <FilterTabs base="/bids" param="status" current={status} options={TABS} extra={{ q, auctionId, sort, pageSize: String(pageSize) }} />
        <div className="flex flex-wrap items-end gap-3">
          <SearchForm placeholder="Ticket, member, phone" defaultValue={q} hidden={{ status, auctionId, sort, pageSize: String(pageSize) }} />
          <form action="/bids" className="flex items-end gap-2">
            {status && <input type="hidden" name="status" value={status} />}
            {q && <input type="hidden" name="q" value={q} />}
            {auctionId && <input type="hidden" name="auctionId" value={auctionId} />}
            <Field label="Bid amount order">
              <Select name="sort" defaultValue={sort}>
                <option value="amountAsc">Smallest amount first</option>
                <option value="amountDesc">Largest amount first</option>
              </Select>
            </Field>
            <Field label="Rows">
              <Select name="pageSize" defaultValue={String(pageSize)}>
                <option value="25">25</option>
                <option value="50">50</option>
                <option value="100">100</option>
              </Select>
            </Field>
            <button className={buttonClass("secondary")}>Apply</button>
          </form>
        </div>
      </div>
      <Card>
        {data.items.length === 0 ? (
          <Empty title="No bids match" />
        ) : (
          <Table>
            <thead>
              <tr>
                <Th>Ticket</Th>
                <Th>Member</Th>
                <Th>Lot</Th>
                <Th className="text-right">Amount</Th>
                <Th className="text-right">Times picked in lot</Th>
                <Th>Status</Th>
                <Th className="text-right">Placed</Th>
              </tr>
            </thead>
            <tbody>
              {data.items.map((b) => (
                <tr key={b.id}>
                  <Td className="font-medium">{b.ticketReference}</Td>
                  <Td>
                    <Link href={`/users/${b.userId}`} className="hover:underline">{b.userName}</Link>
                    <p className="text-[12px] text-fg-3">{b.userPhone}</p>
                  </Td>
                  <Td>
                    <Link href={`/auctions/${b.auctionId}`} className="block max-w-60 truncate hover:underline">{b.auctionTitle}</Link>
                    <p className="eyebrow">{b.lotCode}</p>
                  </Td>
                  <Td className="text-right font-medium">{b.amount} ETB</Td>
                  <Td className="text-right tabular-nums">{b.timesPicked}</Td>
                  <Td>
                    <span className="flex flex-wrap gap-1">
                      <StatusBadge status={b.status} />
                      {b.wasPreviouslyUnique && b.status === "DUPLICATE" && <Badge tone="sand">was unique</Badge>}
                    </span>
                  </Td>
                  <Td className="text-right whitespace-nowrap text-fg-3">{dateTime(b.createdAt)}</Td>
                </tr>
              ))}
            </tbody>
          </Table>
        )}
        <Pagination
          page={data.page}
          pageSize={data.pageSize}
          total={data.total}
          base="/bids"
          query={{ status, q, auctionId, sort, pageSize: String(pageSize) }}
        />
      </Card>
    </>
  );
}
