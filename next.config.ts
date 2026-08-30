import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  // better-sqlite3 is a native (Node) module. Next auto-externalizes it, but we
  // declare it explicitly so it's never pulled into the server bundle.
  serverExternalPackages: ["better-sqlite3"],
};

export default nextConfig;
