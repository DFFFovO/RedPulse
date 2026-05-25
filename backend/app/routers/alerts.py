from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from app.database import get_db
from app import models, schemas
from app.auth import get_current_user

router = APIRouter(prefix="/v1/alerts", tags=["alerts"])


@router.get("", response_model=list[schemas.AlertOut])
def list_alerts(current_user: models.User = Depends(get_current_user), db: Session = Depends(get_db)):
    alerts = (
        db.query(models.Alert)
        .filter(models.Alert.user_id == current_user.id)
        .order_by(models.Alert.created_at.desc())
        .limit(50)
        .all()
    )
    return [_to_out(a) for a in alerts]


@router.patch("/{alert_id}/read")
def mark_read(
    alert_id: str,
    current_user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    alert = db.query(models.Alert).filter(
        models.Alert.id == alert_id, models.Alert.user_id == current_user.id
    ).first()
    if not alert:
        raise HTTPException(status_code=404, detail="预警不存在")
    alert.is_read = True
    db.commit()
    return {"message": "已标记为已读"}


def _to_out(a: models.Alert) -> schemas.AlertOut:
    return schemas.AlertOut(
        id=a.id,
        type=a.type,
        severity=a.severity,
        title=a.title,
        description=a.description,
        productId=a.product_id,
        isRead=a.is_read,
        createdAt=a.created_at,
    )
