# 获取 Alchemy API Key 详细指南

## 1. 访问 Alchemy 官网

打开浏览器，访问 [Alchemy 官方网站](https://www.alchemy.com/)。

## 2. 注册/登录账号

### 2.1 新用户注册

如果您还没有 Alchemy 账号，请点击右上角的 "Sign Up" 按钮进行注册：

1. 选择注册方式（邮箱/Google/GitHub）
2. 填写必要的注册信息
3. 完成邮箱验证

### 2.2 现有用户登录

如果您已有 Alchemy 账号，请点击右上角的 "Log In" 按钮登录。

## 3. 创建新应用

登录成功后，按照以下步骤创建新应用：

1. 进入 [Alchemy Dashboard](https://dashboard.alchemy.com/)
2. 点击 "Create App" 按钮
3. 填写应用信息：
   - **App Name**: 为您的应用取一个名称（如 "EasySwap-Sepolia"）
   - **Environment**: 选择 "Development"
   - **Chain**: 选择 "Ethereum"
   - **Network**: 选择 "Sepolia"

   ![Create App](https://i.imgur.com/your_image_link.png)  <!-- 实际操作时请使用真实截图 -->

4. 点击 "Create App" 按钮完成创建

## 4. 获取 API Key

应用创建成功后，您可以在应用详情页面获取 API Key：

1. 在 Dashboard 中找到您刚创建的应用
2. 点击应用名称进入详情页面
3. 在 "Keys" 部分找到 "HTTP" 端点
4. 复制整个 HTTP URL（包含您的 API Key）

   ![API Key](https://i.imgur.com/your_image_link.png)  <!-- 实际操作时请使用真实截图 -->

## 5. 配置到 .env 文件

将获取到的 API Key 配置到您的 `.env` 文件中：

```env
# Sepolia Testnet Configuration
SEPOLIA_ALCHEMY_AK="your_api_key_here"  # 替换为您的 API Key
SEPOLIA_PK_ONE="your_private_key_here"  # 您的钱包私钥
SEPOLIA_PK_TWO="your_private_key_here"  # 可选的第二个钱包私钥
```

**注意事项**：
- 请勿将真实的私钥提交到版本控制系统
- 确保您的钱包在 Sepolia 测试网有足够的 ETH（可从 [Sepolia Faucet](https://sepoliafaucet.com/) 获取）

## 6. 验证配置

配置完成后，您可以运行以下命令验证部署配置：

```bash
npx hardhat run --network sepolia scripts/deploy.js
```

如果配置正确，您将看到合约部署成功的输出信息。

## 7. 获取 Sepolia ETH

如果您的钱包在 Sepolia 测试网没有 ETH，可以通过以下方式获取：

1. [Alchemy Faucet](https://sepoliafaucet.com/) - 需要 Alchemy 账号
2. [Infura Faucet](https://www.infura.io/faucet/sepolia) - 需要 Infura 账号
3. [Coinbase Faucet](https://coinbase.com/faucets/ethereum-sepolia) - 需要 Coinbase 账号

## 常见问题

### Q: API Key 泄露了怎么办？
A: 立即在 Alchemy Dashboard 中重新生成 API Key，旧的 Key 将自动失效。

### Q: 部署时出现 "insufficient funds" 错误怎么办？
A: 确保您的钱包在 Sepolia 测试网有足够的 ETH，可通过上述水龙头获取。

### Q: 部署时出现 "network timeout" 错误怎么办？
A: 检查您的网络连接，或尝试更换其他 RPC 服务提供商（如 Infura）。

## 更多资源

- [Alchemy 官方文档](https://docs.alchemy.com/) 
- [Sepolia 测试网文档](https://ethereum.org/en/developers/docs/networks/sepolia/)
- [Hardhat 官方文档](https://hardhat.org/docs/)