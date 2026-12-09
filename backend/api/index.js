// Vercel function: every route is rewritten here (vercel.json).
// `npm run build:vercel` compiles src/ and bundles src/serverless.ts into
// dist/serverless.bundle.mjs; see scripts/bundle-serverless.mjs.
export { default } from '../dist/serverless.bundle.mjs';
