import { ButtonLink } from "@/components/ui";

export default function NotFound() {
  return (
    <main className="mx-auto max-w-lg py-24 text-center">
      <p className="eyebrow">404</p>
      <h1 className="mt-2 font-serif text-[44px] leading-none">Nothing at this address</h1>
      <ButtonLink href="/" variant="primary" className="mt-6">Back to the dashboard</ButtonLink>
    </main>
  );
}
