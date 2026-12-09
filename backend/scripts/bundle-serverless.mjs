// Bundles dist/serverless.js (from `nest build`) into one ES module for Vercel.
// Vercel's function loader refuses require() of ES modules, which CommonJS Nest
// packages (@nestjs/throttler, @nestjs/schedule…) do with ESM-only @nestjs/common;
// inside a bundle there is no such require left.
import { build } from 'esbuild';

await build({
  entryPoints: ['dist/serverless.js'],
  outfile: 'dist/serverless.bundle.mjs',
  bundle: true,
  platform: 'node',
  format: 'esm',
  target: 'node22',
  keepNames: true,
  logLevel: 'warning',
  // Optional packages Nest and pg try to load and fall back from when missing.
  external: [
    'pg-native',
    '@nestjs/microservices',
    '@nestjs/websockets',
    '@nestjs/platform-fastify',
    '@fastify/static',
    'class-transformer',
    'class-validator',
  ],
  // CommonJS dependencies inside the bundle still call require() for Node built-ins.
  banner: { js: "import { createRequire as __createRequire } from 'node:module'; const require = __createRequire(import.meta.url);" },
});
