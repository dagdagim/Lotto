import type { Metadata } from "next";
import { ActionForm, SubmitButton } from "@/components/forms";
import { BrandMark, Field, Input } from "@/components/ui";
import { login } from "./actions";

export const metadata: Metadata = { title: "Sign in" };

export default async function LoginPage({ searchParams }: PageProps<"/login">) {
  const params = await searchParams;
  const next = typeof params.next === "string" ? params.next : "/";
  const expired = params.expired === "1";

  return (
    <main className="grid min-h-screen lg:grid-cols-[1.1fr_1fr]">
      <section className="relative hidden overflow-hidden bg-ink p-12 text-on-ink lg:flex lg:flex-col lg:justify-between">
        <div className="flex items-center gap-3">
          <BrandMark size={40} onInk />
          <span className="text-[15px] font-medium tracking-wide">Geez Bid</span>
        </div>
        <div>
          <p className="eyebrow !text-brass-light">Operations console</p>
          <h1 className="mt-3 max-w-lg font-serif text-[64px] leading-[0.95] tracking-[-0.02em]">
            Every lot, every ticket, <em className="text-vermilion">accounted for.</em>
          </h1>
          <p className="mt-5 max-w-md text-[15px] leading-relaxed text-on-ink/60">
            Schedule lots and the Super Bid queue, reconcile payments, audit winners and answer members — all from one place.
          </p>
        </div>
        <p className="text-[12px] text-on-ink/40">Lowest unique bid wins · bids 0.01–99.99 ETB</p>
      </section>

      <section className="flex items-center justify-center p-6 sm:p-12">
        <div className="w-full max-w-sm">
          <div className="mb-8 flex items-center gap-3 lg:hidden">
            <BrandMark size={36} />
            <span className="font-medium">Geez Bid Admin</span>
          </div>
          <h2 className="font-serif text-[40px] leading-none">Sign in</h2>
          <p className="mt-2 text-fg-2">Admin and operator accounts only.</p>
          {expired && (
            <p role="status" className="mt-5 rounded-[10px] border border-line-strong bg-sand px-3 py-2 text-[13px] text-fg-2">
              Your session ended. Sign in again to continue.
            </p>
          )}
          <ActionForm action={login} className="mt-7 space-y-4">
            <input type="hidden" name="next" value={next} />
            <Field label="Email">
              <Input name="email" type="email" autoComplete="username" required autoFocus />
            </Field>
            <Field label="Password">
              <Input name="password" type="password" autoComplete="current-password" required />
            </Field>
            <SubmitButton className="w-full" pendingLabel="Signing in…">
              Sign in
            </SubmitButton>
          </ActionForm>
        </div>
      </section>
    </main>
  );
}
