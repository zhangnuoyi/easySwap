# EasySwapSync技术方案文档

## 1. 项目概述

EasySwapSync是一个区块链事件同步服务，负责将EasySwap智能合约的事件从区块链同步到数据库，为前端应用提供实时、可靠的数据支持。该服务采用微服务架构，支持多链环境，确保数据的准确性和一致性。

### 1.1 核心功能

- 区块链事件监听与解析
- 订单簿数据同步
- 活动记录生成
- 订单状态管理
- 集合地板价计算与更新
- 多链支持

### 1.2 应用场景

- NFT交易平台的实时数据展示
- 订单状态追踪与管理
- 市场数据分析与统计
- 用户活动记录

## 2. 技术栈

| 技术类别 | 技术选型 | 版本 | 用途 |
|---------|---------|------|------|
| 编程语言 | Go | 1.21 | 服务端开发 |
| 区块链交互 | go-ethereum | 1.12.0 | 以太坊链交互 |
| Web框架 | Gin | 1.9.1 | HTTP API开发 |
| 数据库 | MySQL | - | 数据持久化 |
| 缓存 | Redis | - | 缓存与队列 |
| ORM框架 | GORM | 1.25.2 | 数据库操作 |
| 日志框架 | Zap | 1.25.0 | 日志记录 |
| 配置管理 | Viper | - | 配置文件解析 |
| 命令行框架 | Cobra | - | 命令行工具 |
| 并发控制 | go-zero | 1.5.5 | 并发任务管理 |

## 3. 架构设计

### 3.1 系统架构

EasySwapSync采用分层架构设计，主要分为以下几个层次：

1. **接口层**：提供命令行接口，用于服务的启动和配置
2. **服务层**：核心业务逻辑实现
3. **数据访问层**：数据库和缓存操作
4. **区块链交互层**：与区块链节点的通信

```
┌─────────────────┐
│   命令行接口    │
└─────────────────┘
        │
┌─────────────────┐
│    服务层       │
│  - 订单簿索引器  │
│  - 集合过滤器    │
│  - 订单管理器    │
└─────────────────┘
        │
┌─────────────────┐
│   数据访问层    │
│  - MySQL数据库   │
│  - Redis缓存     │
└─────────────────┘
        │
┌─────────────────┐
│ 区块链交互层    │
│  - EVM客户端     │
└─────────────────┘
        │
┌─────────────────┐
│  区块链节点      │
└─────────────────┘
```

### 3.2 核心组件

#### 3.2.1 订单簿索引器（Orderbook Indexer）

- **功能**：监听区块链上的订单事件，解析并同步到数据库
- **核心流程**：
  1. 轮询获取当前区块高度
  2. 构建日志过滤器，获取指定区块范围的事件
  3. 解析不同类型的事件（LogMake、LogCancel、LogMatch）
  4. 更新数据库中的订单状态和活动记录

#### 3.2.2 集合过滤器（Collection Filter）

- **功能**：过滤需要同步的NFT集合
- **核心流程**：
  1. 从数据库获取需要同步的集合列表
  2. 根据配置过滤集合
  3. 提供集合过滤服务

#### 3.2.3 订单管理器（Order Manager）

- **功能**：管理订单的生命周期，包括过期订单处理和价格更新
- **核心流程**：
  1. 监控过期订单
  2. 更新订单状态
  3. 处理价格更新事件

## 4. 功能模块详细设计

### 4.1 事件同步模块

#### 4.1.1 功能描述

该模块负责从区块链节点监听EasySwap合约的事件，并将事件数据同步到数据库。

#### 4.1.2 实现原理

1. **轮询机制**：定期获取当前区块高度，与上次同步的区块高度比较
2. **批量同步**：每次同步指定数量的区块（默认10个）
3. **事件过滤**：根据合约地址和事件类型过滤日志
4. **事件解析**：使用合约ABI解析事件数据

#### 4.1.3 核心代码

```go
func (s *Service) SyncOrderBookEventLoop() {
    // 获取上次同步的区块高度
    // 轮询获取当前区块高度
    // 批量获取区块链日志
    // 解析并处理不同类型的事件
}
```

### 4.2 事件处理模块

#### 4.2.1 LogMake事件处理

- **功能**：处理订单创建事件
- **处理流程**：
  1. 解析事件数据，获取订单信息
  2. 根据订单类型（买单/卖单）生成相应的订单记录
  3. 创建活动记录
  4. 将订单添加到订单管理队列

#### 4.2.2 LogCancel事件处理

- **功能**：处理订单取消事件
- **处理流程**：
  1. 解析事件数据，获取订单ID
  2. 更新订单状态为已取消
  3. 创建活动记录
  4. 触发价格更新事件

#### 4.2.3 LogMatch事件处理

- **功能**：处理订单匹配事件
- **处理流程**：
  1. 解析事件数据，获取匹配的订单信息
  2. 更新买卖双方订单状态
  3. 创建活动记录
  4. 更新NFT所有者信息
  5. 触发价格更新事件

### 4.3 集合地板价管理模块

#### 4.3.1 功能描述

该模块负责计算和更新NFT集合的地板价（最低价格）。

#### 4.3.2 实现原理

1. **定时计算**：定期查询所有集合的最低挂牌价格
2. **数据存储**：将计算结果存储到数据库
3. **过期清理**：定期清理过期的地板价记录

#### 4.3.3 核心流程

```go
func (s *Service) QueryCollectionsFloorPrice() ([]multi.CollectionFloorPrice, error) {
    // 查询所有活跃的挂牌订单
    // 按集合分组，计算最低价格
    // 返回集合地板价列表
}
```

## 5. 数据库设计

### 5.1 核心表结构

#### 5.1.1 订单表（order）

| 字段名 | 数据类型 | 约束 | 描述 |
|-------|---------|------|------|
| id | BIGINT | PRIMARY KEY, AUTO_INCREMENT | 订单ID |
| order_id | VARCHAR(66) | UNIQUE | 区块链订单ID |
| collection_address | VARCHAR(42) | NOT NULL | NFT集合地址 |
| token_id | VARCHAR(255) | NOT NULL | NFT Token ID |
| order_type | INT | NOT NULL | 订单类型（挂牌/买单） |
| order_status | INT | NOT NULL | 订单状态（活跃/已成交/已取消） |
| price | DECIMAL(30,18) | NOT NULL | 订单价格 |
| maker | VARCHAR(42) | NOT NULL | 订单创建者 |
| taker | VARCHAR(42) | | 订单接受者 |
| expire_time | BIGINT | NOT NULL | 过期时间 |
| event_time | BIGINT | NOT NULL | 事件时间 |
| create_time | DATETIME | NOT NULL | 创建时间 |
| update_time | DATETIME | NOT NULL | 更新时间 |

#### 5.1.2 活动表（activity）

| 字段名 | 数据类型 | 约束 | 描述 |
|-------|---------|------|------|
| id | BIGINT | PRIMARY KEY, AUTO_INCREMENT | 活动ID |
| activity_type | INT | NOT NULL | 活动类型（挂牌/买单/成交/取消） |
| collection_address | VARCHAR(42) | NOT NULL | NFT集合地址 |
| token_id | VARCHAR(255) | NOT NULL | NFT Token ID |
| price | DECIMAL(30,18) | NOT NULL | 活动价格 |
| maker | VARCHAR(42) | NOT NULL | 活动发起者 |
| taker | VARCHAR(42) | | 活动接受者 |
| tx_hash | VARCHAR(66) | NOT NULL | 交易哈希 |
| block_number | BIGINT | NOT NULL | 区块号 |
| event_time | BIGINT | NOT NULL | 事件时间 |
| create_time | DATETIME | NOT NULL | 创建时间 |

#### 5.1.3 NFT项目表（item）

| 字段名 | 数据类型 | 约束 | 描述 |
|-------|---------|------|------|
| id | BIGINT | PRIMARY KEY, AUTO_INCREMENT | 项目ID |
| collection_address | VARCHAR(42) | NOT NULL | NFT集合地址 |
| token_id | VARCHAR(255) | NOT NULL | NFT Token ID |
| owner | VARCHAR(42) | NOT NULL | 所有者地址 |
| create_time | DATETIME | NOT NULL | 创建时间 |
| update_time | DATETIME | NOT NULL | 更新时间 |

#### 5.1.4 集合地板价表（collection_floor_price）

| 字段名 | 数据类型 | 约束 | 描述 |
|-------|---------|------|------|
| id | BIGINT | PRIMARY KEY, AUTO_INCREMENT | ID |
| collection_address | VARCHAR(42) | UNIQUE | NFT集合地址 |
| price | DECIMAL(30,18) | NOT NULL | 地板价 |
| event_time | BIGINT | NOT NULL | 事件时间 |
| create_time | BIGINT | NOT NULL | 创建时间戳 |
| update_time | BIGINT | NOT NULL | 更新时间戳 |

#### 5.1.5 索引状态表（indexed_status）

| 字段名 | 数据类型 | 约束 | 描述 |
|-------|---------|------|------|
| id | BIGINT | PRIMARY KEY, AUTO_INCREMENT | ID |
| chain_id | INT | NOT NULL | 链ID |
| index_type | INT | NOT NULL | 索引类型 |
| last_indexed_block | BIGINT | NOT NULL | 最后索引的区块号 |
| last_indexed_time | BIGINT | NOT NULL | 最后索引的时间 |
| create_time | BIGINT | NOT NULL | 创建时间 |
| update_time | BIGINT | NOT NULL | 更新时间 |

## 6. 配置设计

### 6.1 配置文件结构

EasySwapSync使用TOML格式的配置文件，主要包含以下配置项：

```toml
# 数据库配置
[DB]
Host = "localhost"
Port = 3306
User = "root"
Password = "password"
Name = "easyswap"

# Redis配置
[Kv.Redis]
Host = "localhost:6379"
Type = "node"
Pass = ""

# 链配置
[ChainCfg]
ID = 11155111  # Sepolia链ID
Name = "sepolia"

# 项目配置
[ProjectCfg]
Name = "order_book"

# 合约配置
[ContractCfg]
DexAddress = "0x94cd32cAED0aeeB7f12f6CEc0bFF6467a8D8321f"
VaultAddress = "0x77b8Ca8cDDeB94695b3913bBd7BBEaA119429ef2"
EthAddress = "0x0000000000000000000000000000000000000000"

# Ankr配置
[AnkrCfg]
HttpsUrl = "https://rpc.ankr.com/eth_sepolia"
ApiKey = "your_api_key"

# 日志配置
[Log]
Mode = "file"
Path = "logs"
Level = "info"

# 监控配置
[Monitor]
PprofEnable = true
PprofPort = 6060
```

### 6.2 环境变量支持

EasySwapSync支持通过环境变量覆盖配置文件中的设置，环境变量以`EasySwap`为前缀，使用下划线替换点号。例如：

```
EasySwap_DB_Host=localhost
EasySwap_DB_Port=3306
```

## 7. 部署方案

### 7.1 本地开发环境部署

1. **安装依赖**
   ```bash
   go mod download
   ```

2. **配置数据库**
   ```bash
   docker-compose -f docker-compose-arm64.yml up -d
   ```

3. **配置文件**
   ```bash
   cp config/config_import.toml.template config/config_import.toml
   ```

4. **启动服务**
   ```bash
   go run main.go daemon
   ```

### 7.2 生产环境部署

1. **构建二进制文件**
   ```bash
   make build
   ```

2. **部署服务**
   - 使用systemd管理服务
   - 配置环境变量
   - 设置日志轮转

3. **监控与告警**
   - 集成Prometheus和Grafana
   - 配置日志监控
   - 设置告警规则

## 8. 性能优化

### 8.1 数据库优化

- 使用索引加速查询
- 批量插入减少数据库连接开销
- 合理的表结构设计

### 8.2 区块链交互优化

- 批量获取区块链日志
- 延迟区块处理，避免处理未确认的区块
- 实现缓存机制，减少重复查询

### 8.3 并发优化

- 使用goroutine并发处理事件
- 实现工作池，控制并发数量
- 使用锁和条件变量确保数据一致性

## 9. 错误处理与容错

### 9.1 错误处理策略

- 统一的错误格式
- 详细的错误日志
- 错误重试机制

### 9.2 容错机制

- 断点续传，从上次同步的区块继续
- 数据一致性检查
- 服务自动恢复

## 10. 安全设计

### 10.1 数据安全

- 数据库连接加密
- 敏感数据加密存储
- 定期数据备份

### 10.2 访问控制

- 最小权限原则
- 数据库访问权限控制
- API访问认证

### 10.3 区块链安全

- 验证交易签名
- 防止重放攻击
- 合约地址验证

## 11. 维护与升级

### 11.1 版本管理

- 语义化版本控制
- 详细的版本变更记录
- 向后兼容设计

### 11.2 升级流程

1. 备份数据
2. 停止服务
3. 升级二进制文件
4. 更新配置
5. 启动服务
6. 验证服务状态

## 12. 未来规划

### 12.1 功能扩展

- 支持更多区块链
- 实时数据推送
- 高级数据分析

### 12.2 性能优化

- 分布式部署
- 数据分片
- 更高效的事件处理机制

### 12.3 可靠性提升

- 高可用性设计
- 灾难恢复方案
- 更完善的监控系统

---

**文档生成日期**：2026-01-15
**项目版本**：v1.0.0
**文档作者**：AI助手