import json
import os
from fastapi import APIRouter
from fastapi.responses import FileResponse

router = APIRouter(prefix="/v1", tags=["wordbank"])

WORDBANK_PATH = os.path.join(os.path.dirname(__file__), "..", "data", "wordbank.json")


@router.get("/wordbank")
def get_wordbank():
    return FileResponse(WORDBANK_PATH, media_type="application/json")
