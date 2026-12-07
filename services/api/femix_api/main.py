"""FastAPI wiring. All logic lives in service.py (framework-free, unit tested)."""
from fastapi import Body, FastAPI, Response
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from . import service

app = FastAPI(title="FEMIX API", version=service.API_VERSION)

# The web app normally reaches us through a Next.js rewrite; CORS covers direct access.
app.add_middleware(
    CORSMiddleware,
    allow_origins=["http://localhost:3000", "http://127.0.0.1:3000"],
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.exception_handler(service.ApiError)
async def api_error_handler(_request, exc: service.ApiError):
    return JSONResponse(status_code=exc.status, content=exc.to_dict())


@app.get("/health")
def health():
    return service.health()


@app.post("/v1/examples/cantilever")
def example_cantilever(params: dict | None = Body(default=None)):
    return service.make_cantilever(params)


@app.post("/v1/examples/tension-plate")
def example_tension_plate(params: dict | None = Body(default=None)):
    return service.make_tension_plate(params)


@app.post("/v1/models/validate")
def validate_model(model: dict = Body(...)):
    return service.validate_model(model)


@app.post("/v1/solve/plane")
def solve_plane(model: dict = Body(...)):
    return service.solve_plane(model)


@app.post("/v1/export/{fmt}")
def export_file(fmt: str, model: dict = Body(...)):
    name, media, text = service.export_file(model, fmt)
    return Response(
        content=text,
        media_type=media,
        headers={"Content-Disposition": f'attachment; filename="{name}"'},
    )
