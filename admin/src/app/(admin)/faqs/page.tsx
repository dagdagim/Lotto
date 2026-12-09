import type { Metadata } from "next";
import { ActionForm, SubmitButton } from "@/components/forms";
import { Badge, Card, CardHeader, Empty, Field, Input, PageHeader, Textarea } from "@/components/ui";
import { api } from "@/lib/api";
import type { Faq } from "@/lib/types";
import { createFaq, deleteFaq, updateFaq } from "../content-actions";

export const metadata: Metadata = { title: "FAQs" };

function FaqFields({ faq }: { faq?: Faq }) {
  return (
    <div className="grid gap-3 md:grid-cols-[1fr_200px_90px]">
      <Field label="Question" className="md:col-span-1">
        <Input name="question" required minLength={5} defaultValue={faq?.question} />
      </Field>
      <Field label="Category">
        <Input name="category" required minLength={2} defaultValue={faq?.category} placeholder="Payments" />
      </Field>
      <Field label="Order">
        <Input name="sortOrder" type="number" min={0} defaultValue={faq?.sortOrder ?? 0} />
      </Field>
      <Field label="Answer" className="md:col-span-3">
        <Textarea name="answer" required minLength={5} defaultValue={faq?.answer} rows={3} />
      </Field>
      <label className="flex items-center gap-2 text-[13px] text-fg-2">
        <input type="checkbox" name="published" defaultChecked={faq?.published ?? true} className="accent-ink" /> Shown in the app
      </label>
    </div>
  );
}

export default async function FaqsPage() {
  const faqs = await api<Faq[]>("/admin/faqs");
  return (
    <>
      <PageHeader eyebrow="Help centre" title="FAQs" description="Shown on the app's Help & Support screen, in this order." />
      <Card className="mb-6">
        <CardHeader title="Add a question" />
        <ActionForm action={createFaq} className="p-5" resetOnSuccess>
          <FaqFields />
          <div className="mt-4"><SubmitButton>Add FAQ</SubmitButton></div>
        </ActionForm>
      </Card>
      {faqs.length === 0 ? (
        <Card><Empty title="No FAQs yet" /></Card>
      ) : (
        <div className="space-y-3">
          {faqs.map((f) => (
            <Card key={f.id}>
              <details className="group">
                <summary className="flex cursor-pointer list-none items-center justify-between gap-3 px-5 py-4">
                  <span className="min-w-0">
                    <span className="eyebrow mr-2">#{f.sortOrder} · {f.category}</span>
                    <span className="font-medium">{f.question}</span>
                  </span>
                  <span className="flex shrink-0 items-center gap-2">
                    {!f.published && <Badge>Hidden</Badge>}
                    <span className="text-[13px] text-fg-3 group-open:hidden">Edit</span>
                  </span>
                </summary>
                <div className="border-t border-line p-5">
                  <ActionForm action={updateFaq.bind(null, f.id)}>
                    <FaqFields faq={f} />
                    <div className="mt-4 flex gap-2"><SubmitButton>Save</SubmitButton></div>
                  </ActionForm>
                  <ActionForm action={deleteFaq.bind(null, f.id)} className="mt-2">
                    <SubmitButton variant="ghost" size="sm" confirm="Delete this FAQ?">Delete</SubmitButton>
                  </ActionForm>
                </div>
              </details>
            </Card>
          ))}
        </div>
      )}
    </>
  );
}
