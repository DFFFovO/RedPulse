import random
import string
from datetime import datetime, timedelta
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from app.database import get_db
from app import models, schemas
from app.auth import create_token, decode_token, get_current_user
from app.config import settings

router = APIRouter(prefix="/v1/auth", tags=["auth"])


def _generate_code() -> str:
    return "".join(random.choices(string.digits, k=6))


@router.post("/send-code")
def send_code(body: schemas.SendCodeRequest, db: Session = Depends(get_db)):
    if len(body.phone) != 11 or not body.phone.isdigit():
        raise HTTPException(status_code=400, detail="手机号格式错误")

    code = _generate_code()
    expires_at = datetime.utcnow() + timedelta(minutes=5)

    # 清理该手机号的旧验证码
    db.query(models.SmsCode).filter(
        models.SmsCode.phone == body.phone,
        models.SmsCode.is_used == False,
    ).delete()

    db.add(models.SmsCode(phone=body.phone, code=code, expires_at=expires_at))
    db.commit()

    # 发送短信（已配置阿里云短信时生效）
    _send_sms(body.phone, code)

    if settings.DEBUG:
        return {"message": "验证码已发送", "debug_code": code}
    return {"message": "验证码已发送"}


@router.post("/login", response_model=schemas.LoginResponse)
def login(body: schemas.LoginRequest, db: Session = Depends(get_db)):
    sms_record = (
        db.query(models.SmsCode)
        .filter(
            models.SmsCode.phone == body.phone,
            models.SmsCode.code == body.code,
            models.SmsCode.is_used == False,
            models.SmsCode.expires_at > datetime.utcnow(),
        )
        .first()
    )
    if not sms_record:
        raise HTTPException(status_code=401, detail="验证码错误或已过期")

    sms_record.is_used = True

    user = db.query(models.User).filter(models.User.phone == body.phone).first()
    if not user:
        user = models.User(phone=body.phone, nickname=f"用户{body.phone[-4:]}")
        db.add(user)

    db.commit()
    db.refresh(user)

    token, expires_at = create_token(user.id)
    return schemas.LoginResponse(
        token=token,
        expiresAt=expires_at,
        user=schemas.UserOut(id=user.id, phone=user.phone, nickname=user.nickname, avatar=user.avatar),
    )


@router.post("/refresh", response_model=schemas.RefreshTokenResponse)
def refresh_token(body: schemas.RefreshTokenRequest, db: Session = Depends(get_db)):
    user_id = decode_token(body.token)
    if not user_id:
        raise HTTPException(status_code=401, detail="Token 无效")
    user = db.get(models.User, user_id)
    if not user:
        raise HTTPException(status_code=401, detail="用户不存在")
    token, expires_at = create_token(user.id)
    return schemas.RefreshTokenResponse(token=token, expiresAt=expires_at)


@router.post("/logout")
def logout(current_user: models.User = Depends(get_current_user)):
    return {"message": "已退出登录"}


def _send_sms(phone: str, code: str):
    if not settings.ALIYUN_ACCESS_KEY_ID:
        return
    try:
        from aliyunsdkcore.client import AcsClient
        from aliyunsdkcore.request import CommonRequest
        client = AcsClient(settings.ALIYUN_ACCESS_KEY_ID, settings.ALIYUN_ACCESS_KEY_SECRET, "cn-hangzhou")
        request = CommonRequest()
        request.set_accept_format("json")
        request.set_domain("dysmsapi.aliyuncs.com")
        request.set_method("POST")
        request.set_version("2017-05-25")
        request.set_action_name("SendSms")
        request.add_query_param("PhoneNumbers", phone)
        request.add_query_param("SignName", settings.SMS_SIGN_NAME)
        request.add_query_param("TemplateCode", settings.SMS_TEMPLATE_CODE)
        request.add_query_param("TemplateParam", f'{{"code":"{code}"}}')
        client.do_action_with_exception(request)
    except Exception:
        pass
