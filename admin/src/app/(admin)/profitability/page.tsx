import type { Metadata } from "next";
import Link from "next/link";
import { Badge, Card, CardHeader, Empty, PageHeader, Stat, StatusBadge, Table, Td, Th } from "@/components/ui";
import { api } from "@/lib/api";
import { etb, num } from "@/lib/format";
import type { ProductProfitability } from "@/lib/types";

export const metadata: Metadata = { title: "Profitability" };

export default async function ProfitabilityPage() {
  const products = await api<ProductProfitability[]>("/admin/profitability");
  const revenue = products.reduce((sum, product) => sum + product.verifiedRevenueEtb, 0);
  const refunds = products.reduce((sum, product) => sum + product.refundedEtb, 0);
  const estimatedProfit = products.reduce((sum, product) => sum + (product.estimatedProfitEtb ?? 0), 0);
  const topProduct = products.find((product) => product.estimatedProfitEtb !== null);
  const topProductProfit = topProduct?.estimatedProfitEtb;

  return (
    <>
      <PageHeader
        eyebrow="Money"
        title="Product profitability"
        description="Review verified ticket income, refunds, and estimated profit by auction product."
      />

      <Card className="mb-6 grid grid-cols-2 divide-line lg:grid-cols-4 lg:divide-x [&>*]:border-line max-lg:[&>*:nth-child(-n+2)]:border-b">
        <Stat label="Verified income" value={etb(revenue)} note="Verified payments only" />
        <Stat label="Refunds" value={etb(refunds)} note="Shown separately; excluded from income" />
        <Stat label="Estimated gross profit" value={etb(estimatedProfit)} note="Income less listed product value" />
        <Stat
          label="Top product"
          value={topProduct?.title ?? "—"}
          note={topProductProfit === null || topProductProfit === undefined ? "No verified sales yet" : etb(topProductProfit)}
        />
      </Card>

      <Card>
        <CardHeader eyebrow="By product" title="Income and estimated profit" action={<span className="text-[13px] text-fg-3">{num(products.length)} products</span>} />
        {products.length === 0 ? (
          <Empty title="No sales to report">Products appear here after verified or refunded ticket payments.</Empty>
        ) : (
          <Table>
            <thead>
              <tr>
                <Th>Product</Th>
                <Th>Status</Th>
                <Th className="text-right">Verified income</Th>
                <Th className="text-right">Refunds</Th>
                <Th className="text-right">Listed value</Th>
                <Th className="text-right">Est. profit</Th>
              </tr>
            </thead>
            <tbody>
              {products.map((product) => (
                <tr key={product.id}>
                  <Td>
                    <Link href={`/auctions/${product.id}`} className="font-medium hover:underline">{product.title}</Link>
                    <p className="text-[12px] text-fg-3">{product.lotCode} · {product.category.replace(/_/g, " ")}</p>
                    <p className="text-[12px] text-fg-3">
                      {num(product.verifiedPayments)} verified · {num(product.refundedPayments)} refunded
                    </p>
                  </Td>
                  <Td><StatusBadge status={product.status} /></Td>
                  <Td className="text-right font-medium">{etb(product.verifiedRevenueEtb)}</Td>
                  <Td className="text-right">
                    {product.refundedEtb > 0 ? <Badge tone="warn">{etb(product.refundedEtb)}</Badge> : <span className="text-fg-3">—</span>}
                  </Td>
                  <Td className="text-right">{etb(product.retailValueEtb)}</Td>
                  <Td className={`text-right font-medium ${product.estimatedProfitEtb !== null && product.estimatedProfitEtb < 0 ? "text-vermilion-ink" : ""}`}>
                    {product.estimatedProfitEtb === null ? "—" : etb(product.estimatedProfitEtb)}
                  </Td>
                </tr>
              ))}
            </tbody>
          </Table>
        )}
      </Card>
      <p className="mt-3 text-[12px] text-fg-3">
        Estimated gross profit is verified ticket income minus the product&apos;s listed retail value. It is not accounting profit and excludes fees, delivery, and other costs. Live auctions are in progress; canceled auctions are omitted.
      </p>
    </>
  );
}
