import type {
  CantileverParams,
  ModelResponse,
  TensionPlateParams,
  ApiErrorBody,
  ExportFormat,
  HealthResponse,
  PlaneModelDoc,
  SolveResponse,
  ValidateResponse,
} from "@femix/shared-types";

export class ApiRequestError extends Error {
  readonly code: string;
  constructor(code: string, message: string) {
    super(message);
    this.name = "ApiRequestError";
    this.code = code;
  }
}

const UNREACHABLE =
  "Cannot reach the FEMIX API. Install it once with `pip install fastapi uvicorn`, " +
  "then restart `pnpm dev` (the API runs on port 8000).";

/** Browser code talks to the API through the Next.js rewrite at /api/femix. */
export function createClient(base: string) {
  async function send(path: string, body?: unknown): Promise<{ res: Response; text: string }> {
    let res: Response;
    try {
      res = await fetch(`${base}${path}`, {
        method: body === undefined ? "GET" : "POST",
        headers: body === undefined ? undefined : { "Content-Type": "application/json" },
        body: body === undefined ? undefined : JSON.stringify(body),
      });
    } catch {
      throw new ApiRequestError("unreachable", UNREACHABLE);
    }
    const text = await res.text();
    if (!res.ok) {
      let parsed: ApiErrorBody | null = null;
      try {
        parsed = JSON.parse(text) as ApiErrorBody;
      } catch {
        /* not JSON: proxy error page */
      }
      throw new ApiRequestError(
        parsed?.error?.code ?? `http_${res.status}`,
        parsed?.error?.message ?? `The API did not respond correctly (HTTP ${res.status}). ${UNREACHABLE}`,
      );
    }
    return { res, text };
  }

  async function json<T>(path: string, body?: unknown): Promise<T> {
    const { text } = await send(path, body);
    return JSON.parse(text) as T;
  }

  return {
    health: () => json<HealthResponse>("/health"),
    createCantilever: (params: CantileverParams) =>
      json<ModelResponse>("/v1/examples/cantilever", params),
    createTensionPlate: (params: TensionPlateParams) =>
      json<ModelResponse>("/v1/examples/tension-plate", params),
    validateModel: (model: unknown) => json<ValidateResponse>("/v1/models/validate", model),
    solvePlane: (model: PlaneModelDoc) => json<SolveResponse>("/v1/solve/plane", model),
    async exportFile(model: PlaneModelDoc, fmt: ExportFormat): Promise<{ filename: string; text: string }> {
      const { res, text } = await send(`/v1/export/${fmt}`, model);
      const disposition = res.headers.get("Content-Disposition") ?? "";
      const match = /filename="?([^";]+)"?/.exec(disposition);
      return { filename: match?.[1] ?? `femix_${fmt}`, text };
    },
  };
}

export const api = createClient("/api/femix");
