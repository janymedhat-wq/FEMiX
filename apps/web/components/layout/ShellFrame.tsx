"use client";

import { useCallback, useEffect, useState } from "react";
import { Sidebar } from "./Sidebar";

const STORAGE_KEY = "femix.sidebar.collapsed";

/** Pure layout: a fixed sidebar and a content area that makes room for it. */
export function ShellLayout({
  collapsed,
  animate,
  onToggle,
  children,
}: {
  collapsed: boolean;
  animate: boolean;
  onToggle: () => void;
  children: React.ReactNode;
}) {
  return (
    <div className="min-h-screen">
      <Sidebar collapsed={collapsed} animate={animate} onToggle={onToggle} />
      <main
        className={`min-w-0 ${
          animate ? "transition-[padding-left] duration-300 ease-out motion-reduce:transition-none" : ""
        } ${collapsed ? "pl-[72px]" : "pl-64"}`}
      >
        {children}
      </main>
    </div>
  );
}

/** Holds the collapsed state, remembers it, and defaults to collapsed on narrow screens. */
export function ShellFrame({ children }: { children: React.ReactNode }) {
  const [collapsed, setCollapsed] = useState(false);
  const [ready, setReady] = useState(false);
  const [animate, setAnimate] = useState(false);

  // 1) restore the saved state. `collapsed` and `ready` are set in the same batch, so the
  //    restored layout is committed with transitions still off (no slide-in on load).
  useEffect(() => {
    let stored: string | null = null;
    try {
      stored = window.localStorage.getItem(STORAGE_KEY);
    } catch {
      /* storage can be unavailable (private mode); fall back to the default */
    }
    if (stored === "1" || (stored === null && window.innerWidth < 1024)) setCollapsed(true);
    setReady(true);
  }, []);

  // 2) only after that layout has been painted, switch transitions on
  useEffect(() => {
    if (!ready) return;
    let second = 0;
    const first = window.requestAnimationFrame(() => {
      second = window.requestAnimationFrame(() => setAnimate(true));
    });
    return () => {
      window.cancelAnimationFrame(first);
      window.cancelAnimationFrame(second);
    };
  }, [ready]);

  const toggle = useCallback(() => {
    const next = !collapsed;
    setCollapsed(next);
    try {
      window.localStorage.setItem(STORAGE_KEY, next ? "1" : "0");
    } catch {
      /* ignore */
    }
  }, [collapsed]);

  return (
    <ShellLayout collapsed={collapsed} animate={animate} onToggle={toggle}>
      {children}
    </ShellLayout>
  );
}
