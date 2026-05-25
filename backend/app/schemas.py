from datetime import datetime
from pydantic import BaseModel


# ---- Auth ----

class SendCodeRequest(BaseModel):
    phone: str

class LoginRequest(BaseModel):
    phone: str
    code: str

class UserOut(BaseModel):
    id: str
    phone: str
    nickname: str | None
    avatar: str | None

class LoginResponse(BaseModel):
    token: str
    expiresAt: datetime
    user: UserOut

class RefreshTokenRequest(BaseModel):
    token: str

class RefreshTokenResponse(BaseModel):
    token: str
    expiresAt: datetime


# ---- Product ----

class ProductCreate(BaseModel):
    name: str
    productSpec: str = ""
    tonePreference: str = "活泼可爱"
    sellingPoints: str = ""
    targetAudience: str = ""
    category: str = ""
    priceRange: str = ""
    notes: str = ""
    monitorKeywords: list[str] = []

class ProductUpdate(BaseModel):
    name: str | None = None
    productSpec: str | None = None
    tonePreference: str | None = None
    sellingPoints: str | None = None
    targetAudience: str | None = None
    category: str | None = None
    priceRange: str | None = None
    notes: str | None = None
    monitorKeywords: list[str] | None = None

class ProductOut(BaseModel):
    id: str
    name: str
    tonePreference: str | None
    sellingPoints: str | None
    targetAudience: str | None
    category: str | None
    priceRange: str | None
    createdAt: datetime
    updatedAt: datetime

    class Config:
        from_attributes = True


# ---- Generation ----

class GenerationRequest(BaseModel):
    productId: str
    tone: str | None = None
    keywords: list[str] | None = None
    lengthPreference: str | None = None

class GenerationResponse(BaseModel):
    title: str
    body: str
    hashtags: list[str]
    toneUsed: str | None


# ---- Risk Check ----

class RiskCheckRequest(BaseModel):
    content: str
    productId: str | None = None

class RiskWord(BaseModel):
    word: str
    category: str
    position: int

class RiskCheckResponse(BaseModel):
    riskWords: list[RiskWord]
    safetyScore: int
    totalChecked: int


# ---- Image Generation ----

class ImageGenerateRequest(BaseModel):
    prompt: str
    style: str | None = None
    count: int | None = 1

class ImageGenerateResponse(BaseModel):
    images: list[str]


# ---- Alert ----

class AlertOut(BaseModel):
    id: str
    type: str
    severity: str
    title: str
    description: str
    productId: str | None
    isRead: bool
    createdAt: datetime

    class Config:
        from_attributes = True


# ---- Dashboard ----

class RiskTrendPoint(BaseModel):
    date: str
    score: float

class DashboardOut(BaseModel):
    totalProducts: int
    totalGenerations: int
    todayGenerations: int
    activeAlerts: int
    averageSafetyScore: float
    riskTrend: list[RiskTrendPoint]
    # iOS 端兼容字段
    detectionCount: int          # 总检测次数（等同于 activeAlerts 数量的来源表：alerts 总记录数）
    recentTrend: list[RiskTrendPoint]  # 近7日趋势（同 riskTrend 的别名）


# ---- Sync ----

class DraftSyncItem(BaseModel):
    id: str
    title: str
    body: str
    hashtags: list[str] | None
    productId: str
    productName: str
    createdAt: datetime
    updatedAt: datetime

class DraftSyncRequest(BaseModel):
    drafts: list[DraftSyncItem]

class ProductSyncItem(BaseModel):
    id: str
    name: str
    tonePreference: str | None
    sellingPoints: str | None
    targetAudience: str | None
    category: str | None
    priceRange: str | None
    notes: str | None
    updatedAt: datetime
