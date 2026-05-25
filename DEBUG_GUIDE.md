# RedPulse APP 调试指南

## 🔍 症状诊断

**问题：很多地方都点不动**

### 常见原因和解决方案

---

## ✅ 问题1：产品编辑/删除按钮无响应（已修复）

**原因：** `isLoading` 状态在成功保存时未被重置为 `false`，导致按钮被禁用

**修复状态：** ✅ 已修复
- ProductEditView.swift - saveProduct() 函数
- ProductEditView.swift - deleteProduct() 函数

**影响范围：**
- 添加产品时"保存"按钮无响应
- 编辑产品时"保存"按钮无响应  
- 删除产品时"删除"按钮无响应

---

## 🔧 问题2：Backend 连接问题

**症状：** 网络请求超时导致 UI 冻结

### 检查项：

#### 1️⃣ 验证 Backend 是否运行

```bash
# 检查 Backend 是否已启动
curl -s http://localhost:8000/health

# 应该返回：{"status":"ok"}
```

#### 2️⃣ 启动 Backend

```bash
cd backend
python -m uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

#### 3️⃣ 检查 APIClient 配置

在 `Core/Network/APIClient.swift` 中：
- Debug 模式：`http://localhost:8000`
- Release 模式：检查你的生产环境 URL

#### 4️⃣ 验证认证 Token

登录后，检查 Keychain 中是否存储了有效的 Token：
```swift
// 在 AuthService.swift 中验证
let token = KeychainManager.loadAccessToken()
print("Current Token: \(token ?? "nil")")
```

---

## 🔧 问题3：SwiftData/CoreData 问题

**症状：** 产品列表为空或无法编辑

### 检查项：

#### 1️⃣ 确认产品数据是否存在

在 ProductLibraryView 中添加调试日志：
```swift
.onAppear {
    service.configure(with: modelContext)
    service.fetchProducts()
    print("✅ Products loaded: \(products.count)")
}
```

#### 2️⃣ 测试数据生成

运行 seeding 脚本添加示例数据：
```bash
bash seed.sh
```

---

## 🔧 问题4：手势识别问题

**症状：** 点击卡片、长按、滑动等操作无响应

### 检查项：

#### 1️⃣ 验证 contentShape 配置

在 ProductLibraryView 中，确保 `contentShape(Rectangle())` 正确使用：
```swift
ProductCardView(...)
    .contentShape(Rectangle())  // 扩展点击区域
    .onTapGesture {
        editingProduct = product
        showEditSheet = true
    }
```

#### 2️⃣ 检查 NavigationStack 嵌套

确保没有多层 NavigationStack 嵌套导致的事件冲突

#### 3️⃣ 验证 .disabled 状态

检查 Button 是否被意外 `.disabled(true)`：
```bash
grep -n "\.disabled" Features/Product/ProductLibraryView.swift
grep -n "\.disabled" Features/Product/ProductEditView.swift
```

---

## 🧪 调试步骤

### 第一步：基础检查

```bash
# 1. 检查编译是否成功
# 在 Xcode 中 Cmd+B 编译

# 2. 查看是否有编译警告
# 在 Xcode Issue Navigator 中检查

# 3. 清除构建缓存
# Xcode > Product > Clean Build Folder (Cmd+Shift+K)
```

### 第二步：网络诊断

```bash
# 1. Backend 健康检查
curl -v http://localhost:8000/health

# 2. 检查认证端点
curl -X POST http://localhost:8000/v1/auth/send-code \
  -H "Content-Type: application/json" \
  -d '{"phone":"18888888888"}'

# 3. 查看 app 网络日志
# 在 UIApplicationDelegate 中启用 URLSession 日志
```

### 第三步：UI 状态调试

在 ProductLibraryView 添加调试信息：
```swift
VStack {
    Text("Debug Info")
        .font(.caption)
    Text("Products: \(products.count)")
    Text("ShowSheet: \(showEditSheet)")
    Text("SelectedProduct: \(editingProduct?.name ?? "nil")")
}
.padding()
.background(Color.yellow.opacity(0.2))
```

---

## 📋 完整测试清单

- [ ] 启动 Backend（./start_backend.sh）
- [ ] 清除 APP 缓存和数据
- [ ] 重新编译运行 APP
- [ ] 使用电话号码 `18888888888` 登录（无需真实验证码）
- [ ] 查看产品列表是否显示
- [ ] 尝试添加新产品
- [ ] 尝试编辑现有产品
- [ ] 尝试删除产品
- [ ] 测试其他标签页功能
- [ ] 检查是否有 Console 错误

---

## 🚀 快速修复流程

```bash
# 1. 清除所有构建
cd /Users/dengting/Desktop/个人Vibe Coding/RedPulse
rm -rf build/ .build/

# 2. 启动 Backend
cd backend && python -m uvicorn app.main:app --reload &

# 3. 在 Xcode 中：
# - Product > Clean Build Folder (Cmd+Shift+K)
# - Product > Build (Cmd+B)
# - Product > Run (Cmd+R)
```

---

## 📞 如果问题仍未解决

请收集以下信息：

1. **Xcode Console 输出** - 复制所有错误信息
2. **NetwoRK 日志** - 启用网络请求日志
3. **具体操作步骤** - 哪个按钮点不动
4. **错误信息截图** - 如有 Toast 提示

---

## 最后更新

- ✅ 修复了 ProductEditView 中 `isLoading` 状态管理问题
- 📝 已生成本调试指南
