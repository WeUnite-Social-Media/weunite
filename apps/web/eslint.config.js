import reactConfig from "@weunite/eslint-config/react";

export default [
  ...reactConfig,
  {
    files: ["src/**/*.{ts,tsx}"],
    rules: {
      // Logs de depuração não vão para produção; erros e avisos continuam.
      "no-console": ["error", { allow: ["warn", "error"] }],
    },
  },
];
