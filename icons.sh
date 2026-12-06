#!/usr/bin/env bash
# FEMIX icons.sh: fix oversized icons.
#  - Icons now carry explicit width/height (an SVG without a size stretches to
#    fill its container whenever a CSS class fails to apply)
#  - globals.css gets explicit Tailwind scan roots
#  - clears the Next.js cache (apps/web/.next, regenerated on next start)
#  - prints a Tailwind install check
# Run from the project root:  bash icons.sh
set -euo pipefail
cd "$(dirname "$0")"

BACKUP=".femix-backup/icons-$(date +%Y%m%d-%H%M%S)"

write_file() {
  local f="$1" tmp
  tmp="$(mktemp)"
  cat > "$tmp"
  mkdir -p "$(dirname "$f")"
  if [ -f "$f" ]; then
    if cmp -s "$tmp" "$f"; then
      rm -f "$tmp"; echo "  =  $f (unchanged)"; return
    fi
    mkdir -p "$BACKUP/$(dirname "$f")"
    cp "$f" "$BACKUP/$f"
    echo "  ~  $f (updated, backup kept)"
  else
    echo "  +  $f"
  fi
  mv "$tmp" "$f"
}

echo "Applying icons fix..."
write_file 'apps/web/app/globals.css' <<'__FEMIX_EOF__'
@import "tailwindcss";

/* Explicit scan roots (relative to this file) so utilities are generated
   regardless of the working directory or .gitignore. */
@source "../app";
@source "../components";
@source "../lib";

:root {
  --background: #ffffff;
  --foreground: #0f172a;
}

body {
  background: var(--background);
  color: var(--foreground);
  font-family: system-ui, -apple-system, "Segoe UI", Roboto, sans-serif;
}
__FEMIX_EOF__
write_file 'apps/web/components/layout/Icon.tsx' <<'__FEMIX_EOF__'
import type { IconName } from "@/lib/nav";

const PATHS: Record<IconName, string> = {
  plus: "M12 5v14M5 12h14",
  folder: "M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z",
  cube: "M12 3l8 4.5v9L12 21l-8-4.5v-9L12 3zM12 12l8-4.5M12 12v9M12 12L4 7.5",
  upload: "M12 16V4m0 0l-4 4m4-4l4 4M4 20h16",
  download: "M12 4v12m0 0l-4-4m4 4l4-4M4 20h16",
  mesh: "M3 3h18v18H3zM3 12h18M12 3v18M3 3l18 18",
  layers: "M12 3l9 5-9 5-9-5 9-5zM3 13l9 5 9-5",
  load: "M12 3v13m0 0l-4-4m4 4l4-4M5 21h14",
  play: "M7 4l13 8-13 8z",
  chart: "M4 20h16M7 16v-5M12 16V6M17 16v-8",
  check: "M5 13l4 4L19 7",
  book: "M5 4h10a3 3 0 0 1 3 3v13H8a3 3 0 0 1-3-3V4zM5 17a3 3 0 0 1 3-3h10",
  gear: "M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM19 12h2M3 12h2M12 3v2M12 19v2M5.6 5.6L7 7M17 17l1.4 1.4M18.4 5.6L17 7M7 17l-1.4 1.4",
};

/**
 * Icons carry explicit width/height attributes so they stay 16px even if a CSS
 * class fails to load (an SVG with no size stretches to fill its container).
 */
export function Icon({
  name,
  size = 16,
  className = "",
}: {
  name: IconName;
  size?: number;
  className?: string;
}) {
  return (
    <svg
      viewBox="0 0 24 24"
      width={size}
      height={size}
      fill="none"
      stroke="currentColor"
      strokeWidth={1.8}
      strokeLinecap="round"
      strokeLinejoin="round"
      aria-hidden="true"
      className={["shrink-0", className].filter(Boolean).join(" ")}
    >
      <path d={PATHS[name]} />
    </svg>
  );
}
__FEMIX_EOF__

rm -rf apps/web/.next
echo "  -  apps/web/.next cleared"

echo
echo "Tailwind check:"
if [ -f apps/web/node_modules/tailwindcss/package.json ]; then
  echo "  tailwindcss          $(node -p "require('./apps/web/node_modules/tailwindcss/package.json').version")"
else
  echo "  tailwindcss          NOT FOUND in apps/web -> run: pnpm install"
fi
if [ -f apps/web/node_modules/@tailwindcss/postcss/package.json ]; then
  echo "  @tailwindcss/postcss $(node -p "require('./apps/web/node_modules/@tailwindcss/postcss/package.json').version")"
else
  echo "  @tailwindcss/postcss NOT FOUND in apps/web -> run: pnpm install"
fi
if [ -f apps/web/postcss.config.mjs ]; then echo "  postcss.config.mjs   present"; else echo "  postcss.config.mjs   MISSING"; fi

echo
echo "Now: stop the dev server (Ctrl+C), run  pnpm dev  and hard-refresh the page (Ctrl+Shift+R)."
echo "If pnpm install ever printed 'Ignored build scripts', run:  pnpm approve-builds"
