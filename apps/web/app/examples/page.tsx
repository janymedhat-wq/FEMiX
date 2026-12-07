import { redirect } from "next/navigation";

// Examples now live in the Library on the Workspace screen.
export default function ExamplesPage() {
  redirect("/#library");
}
