import type { Metadata } from "next";
import Link from "next/link";
import { ActionForm, SubmitButton } from "@/components/forms";
import { Card, CardHeader, Empty, PageHeader, Select, StatusBadge, Table, Td, Th } from "@/components/ui";
import { api } from "@/lib/api";
import { date, dateTime } from "@/lib/format";
import type { UserDetail } from "@/lib/types";
import { updateUser } from "../actions";

export const metadata: Metadata = { title: "Member" };

export default async function UserPage({ params }: PageProps<"/users/[id]">) {
  const { id } = await params;
  const { user: u, bids, payments, supportTickets } = await api<UserDetail>(`/admin/users/${id}`);
  const deleted = u.status === "deleted";

  return (
    <>
      <Link href="/users" className="mb-3 inline-block text-[13px] text-fg-3 hover:text-fg">← Users</Link>
      <PageHeader
        eyebrow={`Member since ${date(u.createdAt)}`}
        title={u.fullName}
        description={
          <span className="flex flex-wrap items-center gap-2">
            <StatusBadge status={u.status} />
            <StatusBadge status={u.kycStatus} />
            <span className="text-fg-3">
              {u.phoneE164}
              {u.phoneVerified ? " (verified)" : ""} · {u.email ?? "no email"} · {u.city}
            </span>
          </span>
        }
      />

      <div className="mb-6 grid gap-6 lg:grid-cols-[1fr_1.4fr]">
        <Card className="p-5">
          <p className="eyebrow mb-3">Account controls</p>
          {deleted ? (
            <p className="text-fg-2">This account was deleted by its owner. Personal data is anonymised; tickets are kept for audit.</p>
          ) : (
            <div className="space-y-4">
              <ActionForm action={updateUser.bind(null, u.id)} className="flex items-end gap-2">
                <label className="flex-1 text-[12.5px] text-fg-2">
                  Identity (KYC)
                  <Select name="kycStatus" defaultValue={u.kycStatus} className="mt-1">
                    <option value="unverified">Unverified</option>
                    <option value="pending_review">Pending review</option>
                    <option value="verified">Verified</option>
                  </Select>
                </label>
                <SubmitButton variant="secondary">Save</SubmitButton>
              </ActionForm>
              <ActionForm action={updateUser.bind(null, u.id)}>
                <input type="hidden" name="status" value={u.status === "active" ? "suspended" : "active"} />
                {u.status === "active" ? (
                  <SubmitButton variant="danger" confirm={`Suspend ${u.fullName}? They will be signed out immediately.`}>Suspend account</SubmitButton>
                ) : (
                  <SubmitButton variant="primary">Reactivate account</SubmitButton>
                )}
              </ActionForm>
            </div>
          )}
          <dl className="mt-5 grid grid-cols-2 gap-3 border-t border-line pt-4 text-[13px]">
            <dt className="text-fg-3">Winner name public</dt>
            <dd>{u.winnerPublicConsent ? "Yes" : "No"}</dd>
            <dt className="text-fg-3">Password sign-in</dt>
            <dd>{u.hasPassword ? "Enabled" : "Phone only"}</dd>
            <dt className="text-fg-3">Last seen</dt>
            <dd>{dateTime(u.lastSeenAt)}</dd>
          </dl>
        </Card>

        <Card>
          <CardHeader title="Payments" eyebrow={`${payments.length} total`} />
          {payments.length === 0 ? (
            <Empty title="No payments" />
          ) : (
            <div className="max-h-80 overflow-y-auto">
              <Table>
                <tbody>
                  {payments.map((p) => (
                    <tr key={p.id}>
                      <Td className="font-medium">{p.receiptId}</Td>
                      <Td className="max-w-44 truncate text-fg-2">{p.auctionTitle}</Td>
                      <Td>{p.bidAmount}</Td>
                      <Td><StatusBadge status={p.status} /></Td>
                      <Td className="text-right whitespace-nowrap text-fg-3">{dateTime(p.createdAt)}</Td>
                    </tr>
                  ))}
                </tbody>
              </Table>
            </div>
          )}
        </Card>
      </div>

      <div className="grid gap-6 lg:grid-cols-2">
        <Card>
          <CardHeader title="Bids" eyebrow={`${bids.length} total`} />
          {bids.length === 0 ? (
            <Empty title="No bids" />
          ) : (
            <Table>
              <thead>
                <tr><Th>Ticket</Th><Th>Lot</Th><Th className="text-right">Amount</Th><Th>Status</Th></tr>
              </thead>
              <tbody>
                {bids.map((b) => (
                  <tr key={b.id}>
                    <Td className="font-medium">{b.ticketReference}</Td>
                    <Td><Link href={`/auctions/${b.auctionId}`} className="block max-w-48 truncate hover:underline">{b.auctionTitle}</Link></Td>
                    <Td className="text-right">{b.amount}</Td>
                    <Td><StatusBadge status={b.status} /></Td>
                  </tr>
                ))}
              </tbody>
            </Table>
          )}
        </Card>
        <Card>
          <CardHeader title="Support requests" />
          {supportTickets.length === 0 ? (
            <Empty title="No requests" />
          ) : (
            <ul>
              {supportTickets.map((t) => (
                <li key={t.id} className="border-b border-line/70 px-5 py-3 last:border-0">
                  <div className="flex items-center justify-between gap-2">
                    <Link href={`/support?q=${t.id}`} className="font-medium hover:underline">{t.id} · {t.subject}</Link>
                    <StatusBadge status={t.status} />
                  </div>
                  <p className="mt-0.5 text-[12px] text-fg-3">{dateTime(t.createdAt)}</p>
                </li>
              ))}
            </ul>
          )}
        </Card>
      </div>
    </>
  );
}
