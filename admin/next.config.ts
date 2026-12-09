import type { NextConfig } from "next";

const apiUrl = process.env.NATI_API_URL ?? "http://127.0.0.1:4100";

const nextConfig: NextConfig = {
  // Every admin page reads the session and live data, so pages render per
  // request; Cache Components (and partial prefetching, which needs it) stay off.
  poweredByHeader: false,
  turbopack: {
    // Pin the root: a stray lockfile in the home directory would otherwise be picked.
    root: process.cwd(),
    rules: {
      "*.css": {
        loaders: ["@tailwindcss/turbopack"],
        as: "*.css",
      },
    },
  },
  // Product photos are served by the API; proxy them so they load same-origin.
  async rewrites() {
    return [{ source: "/uploads/:path*", destination: `${apiUrl}/uploads/:path*` }];
  },
  experimental: {
    serverActions: { bodySizeLimit: "8mb" },
  },
};

export default nextConfig;
