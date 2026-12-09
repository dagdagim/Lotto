import type { Metadata } from "next";
import { ActionForm, SubmitButton } from "@/components/forms";
import { Card, CardHeader, Empty, Field, Input, PageHeader } from "@/components/ui";
import { api } from "@/lib/api";
import type { AuctionCategory } from "@/lib/types";
import { createAuctionCategory } from "./actions";

export const metadata: Metadata = { title: "Auction categories" };

export default async function AuctionCategoriesPage() {
  const categories = await api<AuctionCategory[]>("/admin/auction-categories");

  return (
    <>
      <PageHeader
        eyebrow="Catalogue"
        title="Auction categories"
        description="Create categories for organizing auction lots. Categories already used by a lot remain available."
      />
      <Card className="mb-6">
        <CardHeader title="Create category" />
        <ActionForm action={createAuctionCategory} className="flex flex-wrap items-end gap-3 p-5" resetOnSuccess>
          <Field label="Category name" className="min-w-60 flex-1">
            <Input name="name" required minLength={2} maxLength={60} placeholder="Home & Coffee" />
          </Field>
          <SubmitButton>Create category</SubmitButton>
        </ActionForm>
      </Card>
      <Card>
        <CardHeader title="Available categories" />
        {categories.length === 0 ? (
          <div className="p-5"><Empty title="No categories yet" /></div>
        ) : (
          <ul className="divide-y divide-line">
            {categories.map((category) => (
              <li key={category.slug} className="flex items-center justify-between gap-4 px-5 py-3">
                <span className="font-medium">{category.name}</span>
                <span className="text-[12px] text-fg-3">{category.slug}</span>
              </li>
            ))}
          </ul>
        )}
      </Card>
    </>
  );
}
