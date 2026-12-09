import type { Metadata } from "next";
import { ActionForm, SubmitButton } from "@/components/forms";
import { Card, CardHeader, Field, Input, PageHeader, Select, StatusBadge, Table, Td, Th } from "@/components/ui";
import { api } from "@/lib/api";
import { dateTime } from "@/lib/format";
import type { Admin } from "@/lib/types";
import { createAdmin, updateAdmin } from "../content-actions";

export const metadata: Metadata = { title: "Admin accounts" };

const ROLES = [
  ["super_admin", "Super admin — everything, including admin accounts"],
  ["operator", "Operator — lots, payments, winners, members"],
  ["support", "Support — read access, support inbox, FAQs"],
] as const;

export default async function AdminsPage() {
  const [me, admins] = await Promise.all([api<Admin>("/admin/auth/me"), api<Admin[]>("/admin/admins")]);
  return (
    <>
      <PageHeader eyebrow="Settings" title="Admin accounts" description="Who can sign in to this console, and what they can do." />
      <Card className="mb-6">
        <Table>
          <thead>
            <tr><Th>Admin</Th><Th>Role</Th><Th>Status</Th><Th>Last sign-in</Th><Th className="text-right">Actions</Th></tr>
          </thead>
          <tbody>
            {admins.map((a) => (
              <tr key={a.id}>
                <Td>
                  <p className="font-medium">{a.fullName}{a.id === me.id && <span className="ml-2 text-[12px] text-fg-3">(you)</span>}</p>
                  <p className="text-[12px] text-fg-3">{a.email}</p>
                </Td>
                <Td>
                  <ActionForm action={updateAdmin.bind(null, a.id)} className="flex items-center gap-2">
                    <Select name="role" defaultValue={a.role} className="!h-8 w-36 text-[13px]" disabled={a.id === me.id} aria-label="Role">
                      <option value="super_admin">Super admin</option>
                      <option value="operator">Operator</option>
                      <option value="support">Support</option>
                    </Select>
                    {a.id !== me.id && <SubmitButton size="sm" variant="secondary">Save</SubmitButton>}
                  </ActionForm>
                </Td>
                <Td><StatusBadge status={a.active ? "active" : "suspended"} /></Td>
                <Td className="text-fg-3">{dateTime(a.lastLoginAt)}</Td>
                <Td className="text-right">
                  {a.id !== me.id && (
                    <ActionForm action={updateAdmin.bind(null, a.id)}>
                      <input type="hidden" name="active" value={String(!a.active)} />
                      <SubmitButton size="sm" variant={a.active ? "danger" : "secondary"} confirm={a.active ? `Deactivate ${a.fullName}?` : undefined}>
                        {a.active ? "Deactivate" : "Reactivate"}
                      </SubmitButton>
                    </ActionForm>
                  )}
                </Td>
              </tr>
            ))}
          </tbody>
        </Table>
      </Card>

      <Card className="max-w-2xl">
        <CardHeader title="Add an admin" />
        <ActionForm action={createAdmin} className="space-y-4 p-5" resetOnSuccess>
          <div className="grid gap-4 md:grid-cols-2">
            <Field label="Full name"><Input name="fullName" required minLength={2} /></Field>
            <Field label="Email"><Input name="email" type="email" required /></Field>
          </div>
          <Field label="Role">
            <Select name="role" defaultValue="operator">
              {ROLES.map(([v, l]) => <option key={v} value={v}>{l}</option>)}
            </Select>
          </Field>
          <Field label="Temporary password" hint="At least 10 characters. Share it privately; they can change it later.">
            <Input name="password" type="password" required minLength={10} autoComplete="new-password" />
          </Field>
          <SubmitButton>Create account</SubmitButton>
        </ActionForm>
      </Card>
    </>
  );
}
