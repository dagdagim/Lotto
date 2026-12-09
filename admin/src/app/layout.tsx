import type { Metadata } from "next";
import { Instrument_Serif, Outfit } from "next/font/google";
import "./globals.css";

const outfit = Outfit({ variable: "--font-outfit", subsets: ["latin"] });
const instrument = Instrument_Serif({
  variable: "--font-instrument",
  subsets: ["latin"],
  weight: "400",
  style: ["normal", "italic"],
});

export const metadata: Metadata = {
  title: { default: "Nati Lotto Admin", template: "%s · Nati Lotto Admin" },
  description: "Operations console for Nati Lotto auctions.",
  robots: { index: false, follow: false },
};

export default function RootLayout({ children }: LayoutProps<"/">) {
  return (
    // Browser extensions (LanguageTool, password managers, antivirus) stamp
    // attributes onto <html>/<body> before React hydrates. This only silences
    // attribute mismatches on these two tags, not on anything inside them.
    <html
      lang="en"
      className={`${outfit.variable} ${instrument.variable} h-full antialiased`}
      suppressHydrationWarning
    >
      <body className="min-h-full bg-paper font-sans text-[14px] text-fg" suppressHydrationWarning>
        {children}
      </body>
    </html>
  );
}
