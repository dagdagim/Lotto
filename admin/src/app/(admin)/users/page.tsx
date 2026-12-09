import type { Metadata } from "next";
import Link from "next/link";
import { Card, Empty, FilterTabs, PageHeader, Pagination, SearchForm, StatusBadge, Table, Td, Th } from "@/components/ui";
import { api } from "@/lib/api";
import { date, etb, num } from "@/lib/format";
import type { Page, UserRow } from "@/lib/types";

export const metadata: Metadata = { title: "Users" };

const TABS = [
  { label: "All" },
  { value: "active", label: "Active" },
  { value: "suspended", label: "Suspended" },
  { value: "deleted", label: "Deleted" },
];

export default async function UsersPage({ searchParams }: PageProps<"/users">) {
  const sp = await searchParams;
  const status = typeof sp.status === "string" ? sp.status : undefined;
  const q = typeof sp.q === "string" ? sp.q : undefined;
  const page = Number(sp.page ?? 1) || 1;
  const params = new URLSearchParams(Object.entries({ status, q, page: String(page) }).filter((e): e is [string, string] => Boolean(e[1])));
  const data = await api<Page<UserRow>>(`/admin/users?${params}`);

  return (
    <>
      <PageHeader eyebrow="Members" title="Users" description="App members, their verification status and activity." />
      <div className="mb-4 flex flex-wrap items-end justify-between gap-4">
        <FilterTabs base="/users" param="status" current={status} options={TABS} extra={{ q }} />
        <SearchForm placeholder="Name, phone or email" defaultValue={q} hidden={{ status }} />
      </div>
      <Card>
        {data.items.length === 0 ? (
          <Empty title="No members match" />
        ) : (
          <Table>
            <thead>
              <tr>
                <Th>Member</Th>
                <Th>City</Th>
                <Th>Status</Th>
                <Th>KYC</Th>
                <Th className="text-right">Bids</Th>
                <Th className="text-right">Spent</Th>
                <Th className="text-right">Joined</Th>
              </tr>
            </thead>
            <tbody>
              {data.items.map((u) => (
                <tr key={u.id} className="hover:bg-paper">
                  <Td>
                    <Link href={`/users/${u.id}`} className="font-medium hover:underline">{u.fullName}</Link>
                    <p className="text-[12px] text-fg-3">{u.phoneE164}{u.email ? ` · ${u.email}` : ""}</p>
                  </Td>
                  <Td className="text-fg-2">{u.city}</Td>
                  <Td><StatusBadge status={u.status} /></Td>
                  <Td><StatusBadge status={u.kycStatus} /></Td>
                  <Td className="text-right">{num(u.bids)}</Td>
                  <Td className="text-right">{etb(u.spentEtb)}</Td>
                  <Td className="text-right text-fg-3">{date(u.createdAt)}</Td>
                </tr>
              ))}
            </tbody>
          </Table>
        )}
        <Pagination page={data.page} pageSize={data.pageSize} total={data.total} base="/users" query={{ status, q }} />
      </Card>
    </>
  );
}
