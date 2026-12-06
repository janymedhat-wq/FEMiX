import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  transpilePackages: ["@femix/shared-types"],
};

export default nextConfig;
