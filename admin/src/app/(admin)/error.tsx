"use client";

import { buttonClass } from "@/components/ui";

export default function AdminError({ error, reset }: { error: Error & { digest?: string }; reset: () => void }) {
  const unreachable = error.message.includes("not reachable");
  return (
    <div className="mx-auto max-w-lg py-20 text-center">
      <p className="eyebrow">Something went wrong</p>
      <h1 className="mt-2 font-serif text-[40px] leading-none">{unreachable ? "The API is offline" : "This page couldn't load"}</h1>
      <p className="mt-3 text-fg-2">
        {unreachable ? "Start the Nati Lotto backend (npm run start:dev in /backend) and try again." : error.message || "Please try again."}
      </p>
      <button onClick={reset} className={`${buttonClass("primary")} mt-6`}>Try again</button>
    </div>
  );
}
