// `vitest/config`, not `vite` — the plain Vite config type has no `test` key.
import { defineConfig } from "vitest/config";
import react from "@vitejs/plugin-react";
import path from "node:path";

// Deliberately does NOT load vite-plugin-ruby: that plugin expects a Rails
// request cycle and rewrites entrypoint paths, which breaks component tests.
export default defineConfig({
  plugins: [react()],
  resolve: {
    // NOT `new URL(...).pathname` — that percent-encodes, so a directory with a
    // space in its name resolves to "CODE%20bookface" and every import fails.
    alias: { "~": path.resolve(import.meta.dirname, "app/frontend") },
  },
  test: {
    environment: "jsdom",
    globals: true,
    setupFiles: ["./app/frontend/test/setup.ts"],
    include: ["app/frontend/**/*.test.{ts,tsx}"],
  },
});
