import { AnalysisProvider } from "@/components/analysis/AnalysisProvider";
import { ShellFrame } from "./ShellFrame";

export function AppShell({ children }: { children: React.ReactNode }) {
  return (
    <AnalysisProvider>
      <ShellFrame>{children}</ShellFrame>
    </AnalysisProvider>
  );
}
