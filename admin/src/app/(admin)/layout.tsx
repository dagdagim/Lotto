import { MobileNav, SideNav } from "@/components/nav";
import { BrandMark } from "@/components/ui";
import { api } from "@/lib/api";
import type { Admin, Dashboard } from "@/lib/types";
import { logout } from "../login/actions";

export default async function AdminLayout({ children }: LayoutProps<"/">) {
  const [me, dash] = await Promise.all([
    api<Admin>("/admin/auth/me"),
    api<Dashboard>("/admin/dashboard").catch(() => null),
  ]);
  const k = dash?.kpis;
  const groups = [
    {
      title: "Overview",
      items: [{ href: "/", label: "Dashboard" }],
    },
    {
      title: "Lots",
      items: [
        { href: "/auctions", label: "Auctions" },
        { href: "/auction-categories", label: "Categories" },
        { href: "/super-bids", label: "Super Bid queue" },
        { href: "/winners", label: "Winners", badge: k?.winnersPendingAudit },
      ],
    },
    {
      title: "Money",
      items: [
        { href: "/deposits", label: "Wallet deposits", badge: k?.pendingDeposits },
        { href: "/payments", label: "Payments", badge: k?.pendingReconciliation },
        { href: "/profitability", label: "Profitability" },
        { href: "/bids", label: "Bids" },
      ],
    },
    {
      title: "Members",
      items: [
        { href: "/users", label: "Users" },
        { href: "/support", label: "Support", badge: k?.openSupportTickets },
        { href: "/notifications", label: "Broadcast" },
        { href: "/faqs", label: "FAQs" },
      ],
    },
    ...(me.role === "super_admin"
      ? [{ title: "Settings", items: [{ href: "/admins", label: "Admin accounts" }, { href: "/audit", label: "Audit log" }] }]
      : []),
  ];

  return (
    <div className="flex min-h-screen">
      <aside className="sticky top-0 hidden h-screen w-60 shrink-0 flex-col bg-ink px-3 py-5 text-on-ink md:flex">
        <div className="mb-7 flex items-center gap-2.5 px-3">
          <BrandMark size={30} onInk />
          <div className="leading-tight">
            <p className="text-[14px] font-medium">Geez Bid</p>
            <p className="text-[11px] text-on-ink/50">Operations</p>
          </div>
        </div>
        <div className="flex-1 overflow-y-auto">
          <SideNav groups={groups} />
        </div>
        <div className="mt-4 border-t border-on-ink/10 px-3 pt-4">
          <p className="truncate text-[13px] font-medium">{me.fullName}</p>
          <p className="truncate text-[11.5px] text-on-ink/50">
            {me.email} · {me.role.replace("_", " ")}
          </p>
          <form action={logout} className="mt-3">
            <button className="text-[12.5px] text-on-ink/60 underline-offset-4 hover:text-on-ink hover:underline">Sign out</button>
          </form>
        </div>
      </aside>
      <div className="min-w-0 flex-1">
        <header className="flex items-center justify-between border-b border-line bg-surface px-4 py-3 md:hidden">
          <div className="flex items-center gap-2">
            <BrandMark size={26} />
            <span className="font-medium">Geez Bid Admin</span>
          </div>
          <form action={logout}>
            <button className="text-[13px] text-fg-2">Sign out</button>
          </form>
        </header>
        <MobileNav groups={groups} />
        <main className="mx-auto max-w-[1240px] px-5 py-8 md:px-10">{children}</main>
      </div>
    </div>
  );
}
