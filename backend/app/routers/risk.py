from fastapi import APIRouter, Depends
from sqlalchemy.orm import Session
from app.database import get_db
from app import models, schemas
from app.auth import get_current_user
from app.services.kimi_service import kimi

router = APIRouter(prefix="/v1", tags=["risk"])


@router.post("/risk-check", response_model=schemas.RiskCheckResponse)
def risk_check(
    body: schemas.RiskCheckRequest,
    current_user: models.User = Depends(get_current_user),
    db: Session = Depends(get_db),
):
    result = kimi.risk_check(body.content)
    risk_words = result["riskWords"]
    safety_score = result["safetyScore"]

    # 当安全分低于70时，自动创建预警记录
    if safety_score < 70 and risk_words:
        word_list = "、".join(w.word for w in risk_words)
        severity = "严重" if safety_score < 40 else "中度"
        alert = models.Alert(
            user_id=current_user.id,
            type="content_risk",
            severity=severity,
            title=f"内容风险预警：发现{len(risk_words)}个违规词",
            description=f"安全评分：{safety_score}分。违规词汇：{word_list}",
            product_id=body.productId,
        )
        db.add(alert)
        db.commit()

    return schemas.RiskCheckResponse(
        riskWords=risk_words,
        safetyScore=safety_score,
        totalChecked=result["totalChecked"],
    )
