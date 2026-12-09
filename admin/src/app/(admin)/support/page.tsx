import type { Metadata } from "next";
import Link from "next/link";
import { ActionForm, SubmitButton } from "@/components/forms";
import { Badge, Card, Empty, FilterTabs, PageHeader, Pagination, SearchForm, Select, StatusBadge, Textarea } from "@/components/ui";
import { api } from "@/lib/api";
import { dateTime } from "@/lib/format";
import type { Page, SupportTicket } from "@/lib/types";
import { updateSupport } from "../content-actions";

export const metadata: Metadata = { title: "Support" };

const TABS = [
  { label: "All" },
  { value: "open", label: "Open" },
  { value: "in_progress", label: "In progress" },
  { value: "resolved", label: "Resolved" },
  { value: "closed", label: "Closed" },
];

const CATEGORY: Record<string, string> = {
  paymentIssue: "Payment",
  ticketOrBidIssue: "Ticket / bid",
  winnerOrDelivery: "Winner & delivery",
  accountVerification: "Account",
};

export default async function SupportPage({ searchParams }: PageProps<"/support">) {
  const sp = await searchParams;
  const status = typeof sp.status === "string" ? sp.status : undefined;
  const q = typeof sp.q === "string" ? sp.q : undefined;
  const page = Number(sp.page ?? 1) || 1;
  const params = new URLSearchParams(Object.entries({ status, q, page: String(page) }).filter((e): e is [string, string] => Boolean(e[1])));
  const data = await api<Page<SupportTicket>>(`/admin/support/tickets?${params}`);

  return (
    <>
      <PageHeader eyebrow="Members" title="Support" description="Replies are shown on the member's support screen and sent as a notification." />
      <div className="mb-4 flex flex-wrap items-end justify-between gap-4">
        <FilterTabs base="/support" param="status" current={status} options={TABS} extra={{ q }} />
        <SearchForm placeholder="Code, subject, member" defaultValue={q} hidden={{ status }} />
      </div>
      {data.items.length === 0 ? (
        <Card><Empty title="Inbox zero">No requests match this view.</Empty></Card>
      ) : (
        <div className="space-y-4">
          {data.items.map((t) => (
            <Card key={t.id} className="grid gap-0 lg:grid-cols-[1.2fr_1fr]">
              <div className="border-line p-5 lg:border-r">
                <div className="flex flex-wrap items-center gap-2">
                  <span className="eyebrow">{t.id}</span>
                  <StatusBadge status={t.status} />
                  <Badge tone="sand">{CATEGORY[t.category] ?? t.category}</Badge>
                  {t.referenceCode && <Badge>{t.referenceCode}</Badge>}
                </div>
                <h2 className="mt-2 text-[16px] font-semibold">{t.subject}</h2>
                <p className="mt-1 whitespace-pre-line text-fg-2">{t.description}</p>
                <p className="mt-3 text-[12.5px] text-fg-3">
                  <Link href={`/users/${t.userId}`} className="hover:underline">{t.userName}</Link> · {t.userPhone} · {dateTime(t.createdAt)}
                </p>
              </div>
              <div className="bg-paper/60 p-5">
                {t.adminResponse && (
                  <div className="mb-3 rounded-[10px] border border-line bg-surface p-3">
                    <p className="eyebrow mb-1">Our reply · {dateTime(t.respondedAt)}</p>
                    <p className="whitespace-pre-line text-[13.5px]">{t.adminResponse}</p>
                  </div>
                )}
                <ActionForm action={updateSupport.bind(null, t.id)} className="space-y-2" resetOnSuccess>
                  <Textarea name="adminResponse" placeholder={t.adminResponse ? "Send another reply (replaces the shown reply)" : "Write a reply to the member"} rows={3} aria-label="Reply" />
                  <div className="flex items-center gap-2">
                    <Select name="status" defaultValue={t.status === "open" ? "in_progress" : t.status} className="!h-9 w-40 text-[13px]" aria-label="Status">
                      <option value="open">Open</option>
                      <option value="in_progress">In progress</option>
                      <option value="resolved">Resolved</option>
                      <option value="closed">Closed</option>
                    </Select>
                    <SubmitButton size="sm" variant="primary">Update</SubmitButton>
                  </div>
                </ActionForm>
              </div>
            </Card>
          ))}
        </div>
      )}
      <Pagination page={data.page} pageSize={data.pageSize} total={data.total} base="/support" query={{ status, q }} />
    </>
  );
}
