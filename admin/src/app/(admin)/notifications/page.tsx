import type { Metadata } from "next";
import { ActionForm, SubmitButton } from "@/components/forms";
import { Card, Field, Input, PageHeader, Select, Textarea } from "@/components/ui";
import { api } from "@/lib/api";
import type { Auction } from "@/lib/types";
import { broadcast } from "../content-actions";

export const metadata: Metadata = { title: "Broadcast" };

export default async function BroadcastPage() {
  const live = await api<Auction[]>("/admin/auctions?status=live");
  return (
    <>
      <PageHeader eyebrow="Members" title="Broadcast" description="Sends an in-app notification to every active member, or only to the participants of one lot." />
      <Card className="max-w-2xl p-6">
        <ActionForm action={broadcast} className="space-y-4" resetOnSuccess>
          <Field label="Title">
            <Input name="title" required minLength={3} maxLength={120} placeholder="New lots land Friday" />
          </Field>
          <Field label="Message" hint="Up to 500 characters.">
            <Textarea name="body" required minLength={3} maxLength={500} rows={4} placeholder="Fresh drops open Friday at 6 PM EAT. Set a reminder." />
          </Field>
          <div className="grid gap-4 md:grid-cols-2">
            <Field label="Type">
              <Select name="type" defaultValue="delivery_update">
                <option value="delivery_update">General update</option>
                <option value="auction_closing_soon">Closing soon</option>
                <option value="results_available">Results available</option>
                <option value="winner_announced">Winner announced</option>
              </Select>
            </Field>
            <Field label="Audience">
              <Select name="auctionId" defaultValue="">
                <option value="">All active members</option>
                {live.map((a) => (
                  <option key={a.id} value={a.id}>Participants of {a.lotCode} · {a.title}</option>
                ))}
              </Select>
            </Field>
          </div>
          <SubmitButton confirm="Send this notification now?">Send notification</SubmitButton>
        </ActionForm>
      </Card>
    </>
  );
}
