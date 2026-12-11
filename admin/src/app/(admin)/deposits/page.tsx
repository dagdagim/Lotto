import type { Metadata } from "next";
import Link from "next/link";
import { ActionForm, SubmitButton } from "@/components/forms";
import { Badge, Card, Empty, FilterTabs, Input, PageHeader, Pagination, SearchForm, StatusBadge, Table, Td, Th } from "@/components/ui";
import { api } from "@/lib/api";
import { dateTime, etb } from "@/lib/format";
import type { Deposit, Page } from "@/lib/types";
import { approveDeposit, rejectDeposit } from "./actions";

export const metadata: Metadata = { title: "Wallet deposits" };

const TABS = [
  { value: "pending", label: "Waiting for review" },
  { value: "approved", label: "Approved" },
  { value: "rejected", label: "Rejected" },
  { value: "all", label: "All" },
];

const CHANNEL = { telebirr: "Telebirr 0916466693", cbe: "CBE 1000281513536" } as const;

export default async function DepositsPage({ searchParams }: PageProps<"/deposits">) {
  const sp = await searchParams;
  const tab = typeof sp.status === "string" ? sp.status : "pending";
  const status = tab === "all" ? undefined : tab;
  const q = typeof sp.q === "string" ? sp.q : undefined;
  const page = Number(sp.page ?? 1) || 1;
  const params = new URLSearchParams(Object.entries({ status, q, page: String(page) }).filter((e): e is [string, string] => Boolean(e[1])));
  const data = await api<Page<Deposit>>(`/admin/wallet/deposits?${params}`);

  return (
    <>
      <PageHeader
        eyebrow="Money"
        title="Wallet deposits"
        description="Members send money to Telebirr 0916466693 or CBE 1000281513536 and claim it here. Check the transfer arrived in that account, then approve the amount that arrived: it goes straight to the member's wallet."
      />
      <div className="mb-4 flex flex-wrap items-end justify-between gap-4">
        <FilterTabs base="/deposits" param="status" current={tab} options={TABS} extra={{ q }} />
        <SearchForm placeholder="Transaction ID, member, phone" defaultValue={q} hidden={{ status: tab }} />
      </div>
      <Card>
        {data.items.length === 0 ? (
          <Empty title={tab === "pending" ? "No deposits waiting" : "No deposits match"} />
        ) : (
          <Table>
            <thead>
              <tr>
                <Th>Member</Th>
                <Th>Sent to</Th>
                <Th>Amount</Th>
                <Th>Proof</Th>
                <Th>Status</Th>
                <Th>Submitted</Th>
                <Th className="text-right">Review</Th>
              </tr>
            </thead>
            <tbody>
              {data.items.map((d) => (
                <tr key={d.id} className="align-top">
                  <Td>
                    <Link href={`/users/${d.userId}`} className="font-medium hover:underline">{d.userName}</Link>
                    <p className="text-[12px] text-fg-3">{d.userPhone}</p>
                    <p className="text-[12px] text-fg-3">Wallet {etb(d.userBalanceEtb)}</p>
                  </Td>
                  <Td>
                    <Badge tone={d.channel === "telebirr" ? "sand" : "ink"}>{d.channel === "cbe" ? "CBE" : "Telebirr"}</Badge>
                    <p className="mt-1 text-[12px] text-fg-3">{CHANNEL[d.channel]}</p>
                  </Td>
                  <Td>
                    <p className="font-medium">{etb(d.amountEtb)}</p>
                    {d.approvedAmountEtb !== null && d.approvedAmountEtb !== d.amountEtb && (
                      <p className="text-[12px] text-fg-3">credited {etb(d.approvedAmountEtb)}</p>
                    )}
                  </Td>
                  <Td>
                    {d.transactionId && <p className="font-mono text-[13px]">{d.transactionId}</p>}
                    {d.hasScreenshot && (
                      <a href={`/deposits/${d.id}/screenshot`} target="_blank" rel="noreferrer" className="mt-1 inline-block">
                        <img src={`/deposits/${d.id}/screenshot`} alt={`Transfer screenshot from ${d.userName}`} className="h-20 w-20 rounded-[8px] border border-line object-cover" />
                      </a>
                    )}
                  </Td>
                  <Td>
                    <StatusBadge status={d.status} />
                    {d.rejectionReason && <p className="mt-1 max-w-48 text-[12px] text-fg-3">{d.rejectionReason}</p>}
                  </Td>
                  <Td className="whitespace-nowrap text-fg-3">
                    {dateTime(d.createdAt)}
                    {d.reviewedAt && <p className="text-[12px]">reviewed {dateTime(d.reviewedAt)}</p>}
                  </Td>
                  <Td className="text-right">
                    {d.status === "pending" && (
                      <div className="flex flex-col items-end gap-2">
                        <ActionForm action={approveDeposit.bind(null, d.id)} className="flex items-center gap-1.5" messageClassName="max-w-60 text-left">
                          <Input
                            name="amountEtb"
                            type="number"
                            min={1}
                            step="0.01"
                            defaultValue={d.amountEtb}
                            aria-label="Amount that arrived (ETB)"
                            className="!h-8 w-24 text-[13px]"
                          />
                          <SubmitButton size="sm" variant="primary" confirm={`Credit this amount to ${d.userName}'s wallet? Only approve after you see the money in the account.`}>
                            Approve
                          </SubmitButton>
                        </ActionForm>
                        <ActionForm action={rejectDeposit.bind(null, d.id)} className="flex gap-1.5" messageClassName="max-w-60 text-left">
                          <Input name="reason" required minLength={3} placeholder="Reason" className="!h-8 w-36 text-[13px]" />
                          <SubmitButton size="sm" variant="danger" confirm="Reject this deposit?">Reject</SubmitButton>
                        </ActionForm>
                      </div>
                    )}
                  </Td>
                </tr>
              ))}
            </tbody>
          </Table>
        )}
        <Pagination page={data.page} pageSize={data.pageSize} total={data.total} base="/deposits" query={{ status: tab, q }} />
      </Card>
    </>
  );
}
