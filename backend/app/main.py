from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.core.config import settings
from app.routers import auth, subscriptions, tiffin

app = FastAPI(title="Tiffin Service API", version="1.0.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_list,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(auth.router)
app.include_router(tiffin.router)
app.include_router(subscriptions.router)


@app.get("/health", tags=["meta"])
def health():
    return {"status": "ok"}
