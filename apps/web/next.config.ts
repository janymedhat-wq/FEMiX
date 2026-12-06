import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  transpilePackages: ["@femix/shared-types"],
  // The browser calls /api/femix/*; Next forwards it to the Python API (no CORS needed).
  async rewrites() {
    const api = process.env.FEMIX_API_URL ?? "http://127.0.0.1:8000";
    return [{ source: "/api/femix/:path*", destination: `${api}/:path*` }];
  },
};

export default nextConfig;
