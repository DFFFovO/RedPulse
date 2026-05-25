from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles
from app.database import Base, engine
from app.routers import auth, products, generation, risk, alerts, dashboard, wordbank, sync

Base.metadata.create_all(bind=engine)

app = FastAPI(title="RedPulse API", version="1.0.0", docs_url="/docs" if True else None)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(auth.router)
app.include_router(products.router)
app.include_router(generation.router)
app.include_router(risk.router)
app.include_router(alerts.router)
app.include_router(dashboard.router)
app.include_router(wordbank.router)
app.include_router(sync.router)


@app.get("/health")
def health():
    return {"status": "ok"}
