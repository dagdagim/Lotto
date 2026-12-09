import type { Metadata } from "next";
import Link from "next/link";
import { ActionForm, SubmitButton } from "@/components/forms";
import { Badge, Card, Empty, FilterTabs, Input, PageHeader, Pagination, SearchForm, StatusBadge, Table, Td, Th } from "@/components/ui";
import { api } from "@/lib/api";
import { dateTime, etb } from "@/lib/format";
import type { Page, Payment } from "@/lib/types";
import { refundPayment, retryPayment } from "./actions";

export const metadata: Metadata = { title: "Payments" };

const TABS = [
  { label: "All" },
  { value: "reconciliation_pending", label: "Needs reconciliation" },
  { value: "verified", label: "Verified" },
  { value: "failed", label: "Failed" },
  { value: "refunded", label: "Refunded" },
  { value: "awaiting_provider", label: "Awaiting provider" },
];

export default async function PaymentsPage({ searchParams }: PageProps<"/payments">) {
  const sp = await searchParams;
  const status = typeof sp.status === "string" ? sp.status : undefined;
  const q = typeof sp.q === "string" ? sp.q : undefined;
  const page = Number(sp.page ?? 1) || 1;
  const params = new URLSearchParams(Object.entries({ status, q, page: String(page) }).filter((e): e is [string, string] => Boolean(e[1])));
  const data = await api<Page<Payment>>(`/admin/payments?${params}`);

  return (
    <>
      <PageHeader
        eyebrow="Money"
        title="Payments"
        description="Every ticket payment. A payment in reconciliation was captured but its ticket wasn't issued yet: retry issuance or refund it."
      />
      <div className="mb-4 flex flex-wrap items-end justify-between gap-4">
        <FilterTabs base="/payments" param="status" current={status} options={TABS} extra={{ q }} />
        <SearchForm placeholder="Receipt, provider ref, member" defaultValue={q} hidden={{ status }} />
      </div>
      <Card>
        {data.items.length === 0 ? (
          <Empty title="No payments match" />
        ) : (
          <Table>
            <thead>
              <tr>
                <Th>Receipt</Th>
                <Th>Member</Th>
                <Th>Lot</Th>
                <Th>Bid</Th>
                <Th>Status</Th>
                <Th>Created</Th>
                <Th className="text-right">Actions</Th>
              </tr>
            </thead>
            <tbody>
              {data.items.map((p) => (
                <tr key={p.id} className="align-top">
                  <Td>
                    <p className="font-medium">{p.receiptId}</p>
                    <p className="text-[12px] text-fg-3">
                      {etb(p.amountEtb)} · <Badge tone="sand">{p.method.replace("_", " ")}</Badge>
                    </p>
                    {p.providerReference && <p className="text-[12px] text-fg-3">{p.providerReference}</p>}
                  </Td>
                  <Td>
                    <Link href={`/users/${p.userId}`} className="font-medium hover:underline">{p.userName}</Link>
                    <p className="text-[12px] text-fg-3">{p.userPhone}</p>
                  </Td>
                  <Td>
                    <Link href={`/auctions/${p.auctionId}`} className="block max-w-52 truncate hover:underline">{p.auctionTitle}</Link>
                    <p className="text-[12px] text-fg-3">
                      {p.ticketCount} ticket{p.ticketCount === 1 ? "" : "s"} · bids {p.bidAmounts.join(", ")}
                    </p>
                    {p.ticketReference && p.ticketCount === 1 && <p className="text-[12px] text-fg-3">{p.ticketReference}</p>}
                  </Td>
                  <Td className="font-medium">{p.bidAmount}</Td>
                  <Td>
                    <StatusBadge status={p.status} />
                    {p.failureReason && <p className="mt-1 max-w-48 text-[12px] text-fg-3">{p.failureReason}</p>}
                  </Td>
                  <Td className="whitespace-nowrap text-fg-3">{dateTime(p.createdAt)}</Td>
                  <Td className="text-right">
                    {p.status === "reconciliation_pending" && (
                      <div className="flex flex-col items-end gap-2">
                        <ActionForm action={retryPayment.bind(null, p.id)} messageClassName="max-w-60 text-left">
                          <SubmitButton size="sm" variant="primary">Retry issuance</SubmitButton>
                        </ActionForm>
                        <ActionForm action={refundPayment.bind(null, p.id)} className="flex gap-1.5" messageClassName="max-w-60 text-left">
                          <Input name="reason" required minLength={3} placeholder="Refund reason" className="!h-8 w-36 text-[13px]" />
                          <SubmitButton size="sm" variant="danger" confirm={`Refund this ${etb(p.amountEtb)} payment?`}>Refund</SubmitButton>
                        </ActionForm>
                      </div>
                    )}
                    {(p.status === "failed" || p.status === "awaiting_provider") && !p.ticketReference && (
                      <ActionForm action={refundPayment.bind(null, p.id)} className="flex justify-end gap-1.5" messageClassName="max-w-60 text-left">
                        <Input name="reason" required minLength={3} placeholder="Reason" className="!h-8 w-32 text-[13px]" />
                        <SubmitButton size="sm" variant="secondary" confirm="Mark this payment refunded?">Mark refunded</SubmitButton>
                      </ActionForm>
                    )}
                  </Td>
                </tr>
              ))}
            </tbody>
          </Table>
        )}
        <Pagination page={data.page} pageSize={data.pageSize} total={data.total} base="/payments" query={{ status, q }} />
      </Card>
    </>
  );
}
