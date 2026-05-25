from datetime import datetime, timedelta
from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session
from sqlalchemy import func
from app.database import get_db
from app import models, schemas
from app.auth import get_current_user

router = APIRouter(prefix="/v1", tags=["dashboard"])


@router.get("/dashboard", response_model=schemas.DashboardOut)
def get_dashboard(current_user: models.User = Depends(get_current_user), db: Session = Depends(get_db)):
    uid = current_user.id
    today = datetime.utcnow().replace(hour=0, minute=0, second=0, microsecond=0)

    total_products = db.query(func.count(models.Product.id)).filter(models.Product.user_id == uid).scalar() or 0
    total_generations = db.query(func.count(models.GenerationRecord.id)).filter(models.GenerationRecord.user_id == uid).scalar() or 0
    today_generations = db.query(func.count(models.GenerationRecord.id)).filter(
        models.GenerationRecord.user_id == uid,
        models.GenerationRecord.created_at >= today,
    ).scalar() or 0
    active_alerts = db.query(func.count(models.Alert.id)).filter(
        models.Alert.user_id == uid, models.Alert.is_read == False
    ).scalar() or 0
    # detectionCount：用户历史所有风险检测产生的预警总记录数（type="content_risk"）
    detection_count = db.query(func.count(models.Alert.id)).filter(
        models.Alert.user_id == uid,
        models.Alert.type == "content_risk",
    ).scalar() or 0
    avg_score = db.query(func.avg(models.GenerationRecord.safety_score)).filter(
        models.GenerationRecord.user_id == uid
    ).scalar() or 95.0

    trend = []
    for i in range(6, -1, -1):
        day = today - timedelta(days=i)
        score = db.query(func.avg(models.GenerationRecord.safety_score)).filter(
            models.GenerationRecord.user_id == uid,
            models.GenerationRecord.created_at >= day,
            models.GenerationRecord.created_at < day + timedelta(days=1),
        ).scalar()
        trend.append(schemas.RiskTrendPoint(date=day.strftime("%m-%d"), score=round(score or 95.0, 1)))

    return schemas.DashboardOut(
        totalProducts=total_products,
        totalGenerations=total_generations,
        todayGenerations=today_generations,
        activeAlerts=active_alerts,
        averageSafetyScore=round(float(avg_score), 1),
        riskTrend=trend,
        detectionCount=detection_count,
        recentTrend=trend,
    )
