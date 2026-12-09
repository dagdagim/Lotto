import type { Metadata } from "next";
import Link from "next/link";
import { ActionForm, SubmitButton } from "@/components/forms";
import { Badge, Card, Empty, PageHeader, Select, StatusBadge, Table, Td, Th, Thumb } from "@/components/ui";
import { api } from "@/lib/api";
import { date, etb, num } from "@/lib/format";
import type { Winner } from "@/lib/types";
import { updateWinner } from "../content-actions";

export const metadata: Metadata = { title: "Winners" };

export default async function WinnersPage() {
  const winners = await api<Winner[]>("/admin/winners");
  const pending = winners.filter((w) => w.status === "pending_audit").length;

  return (
    <>
      <PageHeader
        eyebrow="Results"
        title="Winners"
        description="Each settled lot's lowest unique bid. Audit a result before publishing it; the app only shows published winners, and only shows names of members who consented."
      />
      {pending > 0 && (
        <p className="mb-4 rounded-[10px] border border-vermilion/25 bg-vermilion-tint px-3 py-2 text-[13px] text-vermilion-ink">
          {pending} result{pending > 1 ? "s" : ""} waiting for audit.
        </p>
      )}
      <Card>
        {winners.length === 0 ? (
          <Empty title="No settled lots yet" />
        ) : (
          <Table>
            <thead>
              <tr>
                <Th>Lot</Th>
                <Th>Winner</Th>
                <Th className="text-right">Winning bid</Th>
                <Th>Audit &amp; delivery</Th>
                <Th>App</Th>
              </tr>
            </thead>
            <tbody>
              {winners.map((w) => (
                <tr key={w.id} className="align-top">
                  <Td>
                    <Link href={`/auctions/${w.auctionId}`} className="flex items-center gap-3">
                      <Thumb src={w.image} alt="" />
                      <span>
                        <span className="eyebrow block">{w.lotCode} · {date(w.closedAt)}</span>
                        <span className="block max-w-60 truncate font-medium hover:underline">{w.auctionTitle}</span>
                        <span className="text-[12px] text-fg-3">{etb(w.retailValueEtb)} · {num(w.totalVerifiedEntries)} tickets</span>
                      </span>
                    </Link>
                  </Td>
                  <Td>
                    <p className="font-medium">{w.userName ?? "—"}</p>
                    <p className="text-[12px] text-fg-3">{w.userPhone}</p>
                    <p className="mt-1 text-[12px] text-fg-2">
                      Public: {w.publicConsent ? `${w.winnerDisplayLabel} · ${w.winnerCity}` : "Protected Winner"}
                    </p>
                  </Td>
                  <Td className="text-right font-serif text-[22px]">{w.winningAmount}</Td>
                  <Td>
                    <ActionForm action={updateWinner.bind(null, w.id)} className="flex items-center gap-2" messageClassName="max-w-56">
                      <Select name="status" defaultValue={w.status} className="!h-8 w-40 text-[13px]">
                        <option value="pending_audit">Pending audit</option>
                        <option value="audited">Audited</option>
                        <option value="delivered">Delivered</option>
                        <option value="collected">Collected</option>
                      </Select>
                      <SubmitButton size="sm" variant="secondary">Save</SubmitButton>
                    </ActionForm>
                  </Td>
                  <Td>
                    <div className="flex items-center gap-2">
                      {w.published ? <Badge tone="ok">Published</Badge> : <Badge>Hidden</Badge>}
                      <ActionForm action={updateWinner.bind(null, w.id)} messageClassName="max-w-56">
                        <input type="hidden" name="published" value={String(!w.published)} />
                        <SubmitButton size="sm" variant={w.published ? "ghost" : "primary"}>
                          {w.published ? "Unpublish" : "Publish"}
                        </SubmitButton>
                      </ActionForm>
                    </div>
                    <div className="mt-1"><StatusBadge status={w.status} /></div>
                  </Td>
                </tr>
              ))}
            </tbody>
          </Table>
        )}
      </Card>
    </>
  );
}
