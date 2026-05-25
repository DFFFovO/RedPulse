"""
数据库 seeding 脚本 - 添加示例产品数据
"""
from datetime import datetime
from sqlalchemy.orm import Session
from app.database import SessionLocal, engine, Base
from app import models


# 示例产品数据
SAMPLE_PRODUCTS = [
    {
        "name": "智能水杯",
        "product_spec": "高硼硅玻璃杯身，智能温度显示，容量500ml，支持APP蓝牙连接",
        "tone_preference": "科技感、专业、现代",
        "selling_points": "精准温度监测|智能提醒|保温性能强|环保材质",
        "target_audience": "上班族、健身爱好者、办公室工作人群",
        "category": "智能家居",
        "price_range": "99-199元",
        "notes": "主要销售渠道：京东、天猫、抖音"
    },
    {
        "name": "羽绒睡眠枕",
        "product_spec": "100%羽绒填充，真丝枕套，可调节高度，抗菌防螨",
        "tone_preference": "温暖、舒适、亲切",
        "selling_points": "贴身舒适|深度睡眠|透气吸湿|健康护颈",
        "target_audience": "睡眠质量差的人群、颈椎不适者、追求高品质生活的消费者",
        "category": "家纺用品",
        "price_range": "298-498元",
        "notes": "与医学院合作研发，有专业背书"
    },
    {
        "name": "植物精油香薰机",
        "product_spec": "超声波雾化，LED氛围灯，支持4种香油，容量300ml",
        "tone_preference": "舒适、自然、放松",
        "selling_points": "静音设计|智能定时|绿色环保|多色灯光",
        "target_audience": "家庭主妇、瑜伽爱好者、追求生活品质的女性",
        "category": "香薰产品",
        "price_range": "69-129元",
        "notes": "主打家庭场景，适合卧室、客厅、浴室"
    },
    {
        "name": "蓝牙无线耳机Pro",
        "product_spec": "主动降噪ANC、续航12小时、快充30分钟、IP54防水",
        "tone_preference": "年轻、潮酷、高端",
        "selling_points": "专业降噪|高保真音质|超长续航|舒适佩戴",
        "target_audience": "通勤族、音乐爱好者、商务人士、游戏玩家",
        "category": "音频设备",
        "price_range": "399-599元",
        "notes": "与知名音乐人合作推广"
    },
    {
        "name": "折叠式瑜伽垫",
        "product_spec": "天然橡胶材质、防滑纹理、折叠便携、5mm厚度",
        "tone_preference": "健康、活力、自然",
        "selling_points": "易于携带|防滑耐用|环保无味|多色选择",
        "target_audience": "瑜伽爱好者、健身房常客、家庭锻炼人群",
        "category": "运动器材",
        "price_range": "129-189元",
        "notes": "适配各类瑜伽、普拉提、健身课程"
    }
]


def create_sample_user(db: Session) -> models.User:
    """创建或获取示例用户"""
    phone = "18888888888"
    user = db.query(models.User).filter(models.User.phone == phone).first()
    
    if not user:
        user = models.User(
            phone=phone,
            nickname="示例用户",
            avatar="https://via.placeholder.com/150"
        )
        db.add(user)
        db.commit()
        db.refresh(user)
        print(f"✅ 创建示例用户: {user.nickname} (电话: {phone})")
    else:
        print(f"📌 示例用户已存在: {user.nickname}")
    
    return user


def create_sample_products(db: Session, user_id: str) -> None:
    """创建示例产品"""
    existing_count = db.query(models.Product).filter(
        models.Product.user_id == user_id
    ).count()
    
    if existing_count >= len(SAMPLE_PRODUCTS):
        print("✅ 示例产品已存在，跳过创建")
        return
    
    # 删除现有示例产品
    if existing_count > 0:
        db.query(models.Product).filter(
            models.Product.user_id == user_id
        ).delete()
        db.commit()
    
    for product_data in SAMPLE_PRODUCTS:
        product = models.Product(
            user_id=user_id,
            name=product_data["name"],
            product_spec=product_data["product_spec"],
            tone_preference=product_data["tone_preference"],
            selling_points=product_data["selling_points"],
            target_audience=product_data["target_audience"],
            category=product_data["category"],
            price_range=product_data["price_range"],
            notes=product_data["notes"],
            monitor_keywords=[]
        )
        db.add(product)
    
    db.commit()
    print(f"✅ 创建了 {len(SAMPLE_PRODUCTS)} 个示例产品")


def seed_database() -> None:
    """执行数据库 seeding"""
    # 确保表已创建
    Base.metadata.create_all(bind=engine)
    
    db = SessionLocal()
    try:
        print("\n🌱 开始生成示例数据...\n")
        
        # 创建示例用户
        user = create_sample_user(db)
        
        # 创建示例产品
        create_sample_products(db, user.id)
        
        print("\n✨ 数据生成完成！")
        print(f"📊 用户ID: {user.id}")
        print(f"📱 可以登录 APP 查看产品列表\n")
        
    except Exception as e:
        db.rollback()
        print(f"❌ 错误: {str(e)}")
        raise
    finally:
        db.close()


if __name__ == "__main__":
    seed_database()
