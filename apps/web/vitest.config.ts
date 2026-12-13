import path from "node:path";
import { defineConfig } from "vitest/config";

// The API sends date-only fields (LocalDate) as "YYYY-MM-DD". Bugs with those
// only show up west of UTC, so tests run in the users' timezone.
process.env.TZ = "America/Sao_Paulo";

export default defineConfig({
  resolve: {
    alias: {
      "@": path.resolve(__dirname, "./src"),
    },
  },
  test: {
    include: ["src/**/*.test.ts"],
    environment: "node",
  },
});
