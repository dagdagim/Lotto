"use client";

import { createContext, startTransition, use, useActionState, useEffect, useRef, type ReactNode } from "react";
import { useFormStatus } from "react-dom";
import type { ActionState } from "@/lib/api";
import { buttonClass, cx, type ButtonVariant } from "./ui";

export type FormAction = (state: ActionState, formData: FormData) => Promise<ActionState>;

/** Pending state of the enclosing ActionForm. */
const PendingContext = createContext<boolean | null>(null);

export function SubmitButton({
  children,
  variant = "primary",
  size = "md",
  pendingLabel,
  className,
  confirm,
}: {
  children: ReactNode;
  variant?: ButtonVariant;
  size?: "sm" | "md";
  pendingLabel?: string;
  className?: string;
  confirm?: string;
}) {
  const fromForm = use(PendingContext);
  const status = useFormStatus();
  const pending = fromForm ?? status.pending;
  return (
    <button
      type="submit"
      disabled={pending}
      aria-busy={pending}
      className={cx(buttonClass(variant, size), className)}
      onClick={(e) => {
        if (confirm && !window.confirm(confirm)) e.preventDefault();
      }}
    >
      {pending ? (pendingLabel ?? "Working…") : children}
    </button>
  );
}

export function FormMessage({ state }: { state: ActionState }) {
  if (!state) return null;
  if (state.error) {
    return (
      <p role="alert" className="rounded-[10px] border border-bad/25 bg-bad-tint px-3 py-2 text-[13px] text-bad">
        {state.error}
      </p>
    );
  }
  if (state.message) {
    return (
      <p role="status" className="rounded-[10px] border border-ok/25 bg-ok-tint px-3 py-2 text-[13px] text-ok">
        {state.message}
      </p>
    );
  }
  return null;
}

/**
 * A form bound to a server action, showing its error or success message.
 * Submits through a transition instead of the `action` prop, so React doesn't
 * clear what the admin typed when the server rejects it.
 */
export function ActionForm({
  action,
  children,
  className,
  resetOnSuccess,
  messageClassName,
}: {
  action: FormAction;
  children: ReactNode;
  className?: string;
  resetOnSuccess?: boolean;
  messageClassName?: string;
}) {
  const [state, formAction, pending] = useActionState(action, undefined);
  const ref = useRef<HTMLFormElement>(null);
  useEffect(() => {
    if (resetOnSuccess && state?.ok) ref.current?.reset();
  }, [state, resetOnSuccess]);
  return (
    <PendingContext value={pending}>
      <form
        ref={ref}
        className={className}
        onSubmit={(event) => {
          event.preventDefault();
          const submitter = (event.nativeEvent as SubmitEvent).submitter;
          const data = new FormData(event.currentTarget, submitter);
          startTransition(() => formAction(data));
        }}
      >
        {children}
        {state && (state.error || state.message) && (
          <div className={cx("mt-3", messageClassName)}>
            <FormMessage state={state} />
          </div>
        )}
      </form>
    </PendingContext>
  );
}
