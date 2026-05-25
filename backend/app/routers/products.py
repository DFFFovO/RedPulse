from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from app.database import get_db
from app import models, schemas
from app.auth import get_current_user

router = APIRouter(prefix="/v1/products", tags=["products"])


@router.get("", response_model=list[schemas.ProductOut])
def list_products(current_user: models.User = Depends(get_current_user), db: Session = Depends(get_db)):
    products = db.query(models.Product).filter(models.Product.user_id == current_user.id).all()
    return [_to_out(p) for p in products]


@router.post("", response_model=schemas.ProductOut)
def create_product(
    body: schemas.ProductCreate,
    current_user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    product = models.Product(
        user_id=current_user.id,
        name=body.name,
        product_spec=body.productSpec,
        tone_preference=body.tonePreference,
        selling_points=body.sellingPoints,
        target_audience=body.targetAudience,
        category=body.category,
        price_range=body.priceRange,
        notes=body.notes,
        monitor_keywords=body.monitorKeywords,
    )
    db.add(product)
    db.commit()
    db.refresh(product)
    return _to_out(product)


@router.put("/{product_id}", response_model=schemas.ProductOut)
def update_product(
    product_id: str,
    body: schemas.ProductUpdate,
    current_user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    product = _get_product(product_id, current_user.id, db)
    for field, value in body.model_dump(exclude_none=True).items():
        col = {"productSpec": "product_spec", "tonePreference": "tone_preference",
               "sellingPoints": "selling_points", "targetAudience": "target_audience",
               "priceRange": "price_range", "monitorKeywords": "monitor_keywords"}.get(field, field)
        setattr(product, col, value)
    db.commit()
    db.refresh(product)
    return _to_out(product)


@router.delete("/{product_id}")
def delete_product(
    product_id: str,
    current_user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    product = _get_product(product_id, current_user.id, db)
    db.delete(product)
    db.commit()
    return {"message": "已删除"}


def _get_product(product_id: str, user_id: str, db: Session) -> models.Product:
    p = db.query(models.Product).filter(models.Product.id == product_id, models.Product.user_id == user_id).first()
    if not p:
        raise HTTPException(status_code=404, detail="产品不存在")
    return p


def _to_out(p: models.Product) -> schemas.ProductOut:
    return schemas.ProductOut(
        id=p.id,
        name=p.name,
        tonePreference=p.tone_preference,
        sellingPoints=p.selling_points,
        targetAudience=p.target_audience,
        category=p.category,
        priceRange=p.price_range,
        createdAt=p.created_at,
        updatedAt=p.updated_at,
    )
