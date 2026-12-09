import type { Metadata } from "next";
import Link from "next/link";
import { Card, PageHeader } from "@/components/ui";
import { api } from "@/lib/api";
import type { AuctionCategory } from "@/lib/types";
import { createAuction } from "../actions";
import { AuctionForm } from "../auction-form";

export const metadata: Metadata = { title: "New auction" };

export default async function NewAuctionPage() {
  const categories = await api<AuctionCategory[]>("/admin/auction-categories");

  return (
    <>
      <Link href="/auctions" className="mb-3 inline-block text-[13px] text-fg-3 hover:text-fg">← Auctions</Link>
      <PageHeader eyebrow="Catalogue" title="New auction" description="You set the ticket price for this lot; bids run from 0.01 to 99.99 ETB. The lot code is assigned automatically." />
      <Card className="p-6">
        <AuctionForm action={createAuction} categories={categories} />
      </Card>
    </>
  );
}
