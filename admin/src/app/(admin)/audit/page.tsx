import type { Metadata } from "next";
import { Card, Empty, PageHeader, Pagination, Table, Td, Th } from "@/components/ui";
import { api } from "@/lib/api";
import { dateTime } from "@/lib/format";
import type { AuditLog, Page } from "@/lib/types";

export const metadata: Metadata = { title: "Audit log" };

export default async function AuditPage({ searchParams }: PageProps<"/audit">) {
  const sp = await searchParams;
  const page = Number(sp.page ?? 1) || 1;
  const data = await api<Page<AuditLog>>(`/admin/audit-logs?page=${page}&pageSize=50`);
  return (
    <>
      <PageHeader eyebrow="Settings" title="Audit log" description="Every change made from this console, newest first." />
      <Card>
        {data.items.length === 0 ? (
          <Empty title="Nothing recorded yet" />
        ) : (
          <Table>
            <thead>
              <tr><Th>When</Th><Th>Admin</Th><Th>Action</Th><Th>Target</Th><Th>Details</Th></tr>
            </thead>
            <tbody>
              {data.items.map((l) => (
                <tr key={l.id}>
                  <Td className="whitespace-nowrap text-fg-3">{dateTime(l.createdAt)}</Td>
                  <Td>{l.adminName ?? "—"}<p className="text-[12px] text-fg-3">{l.adminEmail}</p></Td>
                  <Td className="font-medium">{l.action}</Td>
                  <Td className="text-fg-2">{l.entityType}{l.entityId ? ` · ${l.entityId}` : ""}</Td>
                  <Td>
                    <code className="block max-w-md truncate text-[12px] text-fg-3">{Object.keys(l.details).length ? JSON.stringify(l.details) : ""}</code>
                  </Td>
                </tr>
              ))}
            </tbody>
          </Table>
        )}
        <Pagination page={data.page} pageSize={data.pageSize} total={data.total} base="/audit" query={{}} />
      </Card>
    </>
  );
}
