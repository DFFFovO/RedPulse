#!/bin/bash

# RedPulse 数据库 seeding 脚本
# 用于创建示例产品数据

cd "$(dirname "$0")/backend" || exit 1

echo "🚀 运行 RedPulse 数据 seeding..."
python -m app.seed

echo ""
echo "✅ 完成！您现在可以："
echo "  1. 启动 Backend: python -m uvicorn app.main:app --reload"
echo "  2. 使用电话号码登录: 18888888888"
echo "  3. 在 APP 中查看产品列表"
