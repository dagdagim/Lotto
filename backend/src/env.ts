// Imported first by every entry point: module decorators read process.env
// while the modules are being evaluated.
try {
  process.loadEnvFile();
} catch {
  // No .env file: rely on the real environment (production).
}

const required = ['DATABASE_URL', 'JWT_SECRET'] as const;
for (const name of required) {
  if (!process.env[name]) throw new Error(`Missing required environment variable ${name}`);
}
