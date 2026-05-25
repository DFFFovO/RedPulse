from datetime import datetime
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session
from app.database import get_db
from app import models, schemas
from app.auth import get_current_user

router = APIRouter(prefix="/v1/sync", tags=["sync"])


@router.post("/drafts")
def sync_drafts(
    body: schemas.DraftSyncRequest,
    current_user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    for item in body.drafts:
        existing = db.query(models.Draft).filter(models.Draft.id == item.id).first()
        if existing:
            if item.updatedAt > existing.updated_at:
                existing.title = item.title
                existing.body = item.body
                existing.hashtags = item.hashtags
                existing.updated_at = item.updatedAt
        else:
            db.add(models.Draft(
                id=item.id,
                user_id=current_user.id,
                product_id=item.productId,
                product_name=item.productName,
                title=item.title,
                body=item.body,
                hashtags=item.hashtags,
                is_uploaded=True,
                created_at=item.createdAt,
                updated_at=item.updatedAt,
            ))
    db.commit()
    return {"message": f"同步了 {len(body.drafts)} 条草稿"}


@router.post("/products")
def sync_products(
    body: list[schemas.ProductSyncItem],
    current_user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    for item in body:
        existing = db.query(models.Product).filter(
            models.Product.id == item.id, models.Product.user_id == current_user.id
        ).first()
        if existing:
            if item.updatedAt > existing.updated_at:
                existing.name = item.name
                existing.tone_preference = item.tonePreference or existing.tone_preference
                existing.selling_points = item.sellingPoints or existing.selling_points
                existing.target_audience = item.targetAudience or existing.target_audience
                existing.category = item.category or existing.category
                existing.price_range = item.priceRange or existing.price_range
                existing.notes = item.notes or existing.notes
                existing.updated_at = item.updatedAt
    db.commit()
    return {"message": f"同步了 {len(body)} 个产品"}
