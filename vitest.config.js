import { defineConfig } from "vitest/config"

export default defineConfig({
  test: {
    environment: "jsdom",
    globals: true,
    include: ["test/javascript/**/*.test.js"]
  },
  resolve: {
    alias: {
      "controllers": "/app/javascript/controllers",
      "channels": "/app/javascript/channels"
    }
  }
})
