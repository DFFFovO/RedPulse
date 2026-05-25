from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from app.database import get_db
from app import models, schemas
from app.auth import get_current_user
from app.services.kimi_service import kimi

router = APIRouter(prefix="/v1", tags=["generation"])


@router.post("/generate", response_model=schemas.GenerationResponse)
def generate_content(
    body: schemas.GenerationRequest,
    current_user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    product = db.query(models.Product).filter(
        models.Product.id == body.productId,
        models.Product.user_id == current_user.id,
    ).first()
    if not product:
        raise HTTPException(status_code=404, detail="产品不存在")

    tone = body.tone or product.tone_preference or "活泼可爱"
    result = kimi.generate_content(product=product, tone=tone, keywords=body.keywords, length=body.lengthPreference)

    # 对生成的文案做风险检测，将安全分一并保存，用于 dashboard 统计
    full_content = result["title"] + "\n" + result["body"]
    risk_result = kimi.risk_check(full_content)
    safety_score = risk_result["safetyScore"]

    db.add(models.GenerationRecord(
        user_id=current_user.id,
        product_id=product.id,
        title=result["title"],
        body=result["body"],
        safety_score=safety_score,
    ))
    db.commit()

    return schemas.GenerationResponse(
        title=result["title"],
        body=result["body"],
        hashtags=result["hashtags"],
        toneUsed=tone,
    )


@router.post("/images/generate", response_model=schemas.ImageGenerateResponse)
def generate_image(
    body: schemas.ImageGenerateRequest,
    current_user: models.User = Depends(get_current_user),
):
    # 图片生成暂用占位图，后续可接入阿里云 DashScope 通义万象
    return schemas.ImageGenerateResponse(images=[
        f"https://picsum.photos/seed/{hash(body.prompt) % 10000}/800/800"
    ])
