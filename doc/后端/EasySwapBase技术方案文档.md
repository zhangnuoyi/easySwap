# EasySwapBase技术方案文档

## 1. 项目概述

EasySwapBase是一个区块链应用基础库，为EasySwap生态系统中的各个服务提供底层支持。该库提供了区块链交互、订单管理、数据存储、工具函数等核心功能，旨在提高开发效率，确保系统的一致性和可维护性。

### 1.1 核心功能

- 区块链客户端抽象与实现
- NFT元数据获取与解析
- 订单生命周期管理
- 数据存储接口与实现
- 工具函数库
- 错误处理机制
- 日志系统

### 1.2 应用场景

- NFT交易平台
- 区块链数据同步服务
- 加密货币钱包应用
- 区块链数据分析工具

## 2. 技术栈

| 技术类别 | 技术选型 | 版本 | 用途 |
|---------|---------|------|------|
| 编程语言 | Go | 1.21 | 库开发 |
| 区块链交互 | go-ethereum | 1.12.0 | 以太坊链交互 |
| 数据库 | MySQL | - | 数据持久化 |
| ORM框架 | GORM | 1.25.2 | 数据库操作 |
| 缓存 | Redis | - | 缓存与队列 |
| 日志框架 | Zap | 1.25.0 | 日志记录 |
| 分布式追踪 | OpenTelemetry | 1.16.0 | 系统监控 |
| 测试框架 | Testify | 1.8.4 | 单元测试 |
| 验证框架 | Validator | 10.15.0 | 数据验证 |

## 3. 架构设计

### 3.1 系统架构

EasySwapBase采用模块化架构设计，主要包含以下几个核心模块：

1. **区块链交互模块**：提供与区块链节点的通信接口
2. **NFT服务模块**：提供NFT元数据获取与解析功能
3. **订单管理模块**：提供订单生命周期管理功能
4. **数据存储模块**：提供数据库和缓存的访问接口
5. **工具库模块**：提供各种工具函数
6. **错误处理模块**：提供统一的错误处理机制
7. **日志模块**：提供日志记录功能

```
┌─────────────────┐
│   区块链交互模块   │
│  - 链客户端接口   │
│  - EVM客户端实现  │
└─────────────────┘
        │
┌─────────────────┐
│   NFT服务模块     │
│  - 元数据获取     │
│  - 合约交互       │
└─────────────────┘
        │
┌─────────────────┐
│   订单管理模块     │
│  - 订单创建       │
│  - 订单取消       │
│  - 订单匹配       │
│  - 过期处理       │
└─────────────────┘
        │
┌─────────────────┐
│   数据存储模块     │
│  - 数据库接口     │
│  - 缓存接口       │
└─────────────────┘
        │
┌─────────────────┐
│   工具库模块       │
│  - 数学函数       │
│  - 时间函数       │
│  - 字符串处理     │
└─────────────────┘
        │
┌─────────────────┐
│   错误处理模块     │
│  - 错误定义       │
│  - 错误转换       │
│  - 错误拦截       │
└─────────────────┘
        │
┌─────────────────┐
│   日志模块         │
│  - 日志接口       │
│  - Zap实现        │
└─────────────────┘
```

### 3.2 核心组件

#### 3.2.1 链客户端

- **功能**：提供统一的区块链交互接口，支持多种区块链网络
- **设计思路**：采用接口抽象，支持不同区块链的实现
- **核心接口**：FilterLogs、BlockTimeByNumber、CallContract等

#### 3.2.2 NFT服务

- **功能**：提供NFT元数据获取、解析和验证功能
- **设计思路**：支持多种NFT标准（ERC721）
- **核心接口**：GetMetadata、ValidateNFT、TransferNFT等

#### 3.2.3 订单管理器

- **功能**：管理订单的生命周期，包括创建、取消、匹配和过期处理
- **设计思路**：采用队列机制，异步处理订单事件
- **核心接口**：CreateOrder、CancelOrder、MatchOrder、ProcessExpiredOrders等

#### 3.2.4 数据存储

- **功能**：提供数据库和缓存的访问接口
- **设计思路**：采用接口抽象，支持不同存储引擎的实现
- **核心接口**：Save、Get、Update、Delete等

## 4. 功能模块详细设计

### 4.1 区块链交互模块

#### 4.1.1 功能描述

区块链交互模块提供与区块链节点的通信接口，支持获取区块数据、交易数据、日志数据和调用合约等功能。

#### 4.1.2 模块结构

```
chain/
├── chainclient/         # 链客户端
│   ├── service.go      # 客户端接口
│   └── evmclient/      # EVM客户端实现
│       └── service.go  # 实现代码
├── constants.go        # 常量定义
└── types/              # 类型定义
    ├── call.go         # 调用参数类型
    └── log.go          # 日志类型
```

#### 4.1.3 核心接口

```go
type ChainClient interface {
    // 过滤区块链日志
    FilterLogs(ctx context.Context, q logTypes.FilterQuery) ([]interface{}, error)
    
    // 获取区块时间
    BlockTimeByNumber(context.Context, *big.Int) (uint64, error)
    
    // 获取客户端实例
    Client() interface{}
    
    // 调用合约
    CallContract(ctx context.Context, msg ethereum.CallMsg, blockNumber *big.Int) ([]byte, error)
    
    // 按链调用合约
    CallContractByChain(ctx context.Context, param logTypes.CallParam) (interface{}, error)
    
    // 获取当前区块高度
    BlockNumber() (uint64, error)
    
    // 获取包含交易的区块
    BlockWithTxs(ctx context.Context, blockNumber uint64) (interface{}, error)
}
```

### 4.2 NFT服务模块

#### 4.2.1 功能描述

NFT服务模块提供NFT元数据获取、解析和验证功能，支持ERC721标准的NFT。

#### 4.2.2 模块结构

```
chain/nftchainservice/
├── bind_erc721/        # ERC721绑定
│   ├── contract.go     # 合约绑定代码
│   └── erc721.abi      # ERC721 ABI
├── contract.go         # 合约接口
├── metadata.go         # 元数据处理
├── service.go          # 服务实现
├── transferevent.go    # 转账事件处理
└── types.go            # 类型定义
```

#### 4.2.3 核心接口

```go
type NFTChainService interface {
    // 获取NFT元数据
    GetMetadata(ctx context.Context, contractAddress, tokenId string) (*Metadata, error)
    
    // 验证NFT所有权
    ValidateNFT(ctx context.Context, contractAddress, tokenId, owner string) (bool, error)
    
    // 获取NFT所有者
    GetOwner(ctx context.Context, contractAddress, tokenId string) (string, error)
    
    // 获取NFT名称
    GetName(ctx context.Context, contractAddress string) (string, error)
    
    // 获取NFT符号
    GetSymbol(ctx context.Context, contractAddress string) (string, error)
    
    // 获取NFT总数
    GetTotalSupply(ctx context.Context, contractAddress string) (uint64, error)
}
```

### 4.3 订单管理模块

#### 4.3.1 功能描述

订单管理模块提供订单生命周期管理功能，包括订单创建、取消、匹配和过期处理。

#### 4.3.2 模块结构

```
ordermanager/
├── expiredorder.go     # 过期订单处理
├── floorprice.go       # 地板价计算
├── listcount.go        # 列表计数
├── queue.go            # 订单队列
├── service.go          # 服务实现
```

#### 4.3.3 核心接口

```go
type OrderManager struct {
    ctx         context.Context
    db          *gorm.DB
    kvStore     *xkv.Store
    chainName   string
    projectName string
    queue       *Queue
}

func New(ctx context.Context, db *gorm.DB, kvStore *xkv.Store, chainName, projectName string) *OrderManager

func (om *OrderManager) Start()

func (om *OrderManager) AddToOrderManagerQueue(order *multi.Order) error

func (om *OrderManager) ExpiredOrderCheckLoop()
```

### 4.4 数据存储模块

#### 4.4.1 功能描述

数据存储模块提供数据库和缓存的访问接口，支持MySQL和Redis等存储引擎。

#### 4.4.2 模块结构

```
stores/
├── gdb/                # 关系型数据库
│   ├── gdb.go          # 数据库接口
│   ├── logger.go       # 日志记录
│   └── orderbookmodel/ # 订单簿模型
│       ├── base/       # 基础模型
│       └── multi/      # 多链模型
└── xkv/                # 键值存储
    └── xkv.go          # 键值存储接口
```

#### 4.4.3 核心接口

```go
type Store interface {
    // 保存数据
    Save(ctx context.Context, data interface{}) error
    
    // 获取数据
    Get(ctx context.Context, id interface{}, data interface{}) error
    
    // 更新数据
    Update(ctx context.Context, data interface{}) error
    
    // 删除数据
    Delete(ctx context.Context, data interface{}) error
    
    // 查询数据
    Find(ctx context.Context, query interface{}, data interface{}) error
}
```

### 4.5 工具库模块

#### 4.5.1 功能描述

工具库模块提供各种工具函数，包括数学函数、时间函数、字符串处理、数组处理等。

#### 4.5.2 模块结构

```
kit/
├── convert/            # 类型转换
│   └── convert.go     # 转换函数
├── math/               # 数学函数
│   └── math.go        # 数学函数
├── slice/              # 数组处理
│   └── slice.go       # 数组函数
├── time/               # 时间处理
│   └── time.go        # 时间函数
└── validator/          # 数据验证
    └── validator.go    # 验证函数
```

#### 4.5.3 核心功能

- **类型转换**：提供不同类型之间的转换功能
- **数学函数**：提供高精度数学计算功能
- **数组处理**：提供数组操作功能
- **时间处理**：提供时间格式化和计算功能
- **数据验证**：提供数据验证功能

### 4.6 错误处理模块

#### 4.6.1 功能描述

错误处理模块提供统一的错误处理机制，包括错误定义、错误转换和错误拦截。

#### 4.6.2 模块结构

```
errcode/
├── errcode.go          # 错误定义
├── errcode_test.go     # 错误测试
├── interceptor.go      # 错误拦截
└── interceptor_test.go # 拦截测试
```

#### 4.6.3 核心功能

- **错误定义**：定义系统中的错误代码和错误信息
- **错误转换**：提供不同错误类型之间的转换功能
- **错误拦截**：提供错误拦截和处理功能

### 4.7 日志模块

#### 4.7.1 功能描述

日志模块提供日志记录功能，支持不同的日志级别和输出格式。

#### 4.7.2 模块结构

```
logger/
├── common.go           # 公共函数
├── context.go          # 上下文日志
├── logger.go           # 日志接口
└── xzap/               # Zap实现
    ├── context.go      # 上下文日志实现
    ├── options.go      # 配置选项
    └── zaplogger.go    # Zap日志实现
```

#### 4.7.3 核心功能

- **多级别日志**：支持debug、info、warn、error等日志级别
- **上下文日志**：支持在上下文中记录日志
- **结构化日志**：支持JSON格式的结构化日志
- **日志轮转**：支持日志文件的自动轮转

## 5. 数据模型设计

### 5.1 核心数据模型

#### 5.1.1 NFT元数据模型

```go
type Metadata struct {
    Name        string          `json:"name"`
    Description string          `json:"description"`
    Image       string          `json:"image"`
    Attributes  []Attribute     `json:"attributes,omitempty"`
    ExternalURL string          `json:"external_url,omitempty"`
    AnimationURL string         `json:"animation_url,omitempty"`
}

type Attribute struct {
    TraitType string      `json:"trait_type"`
    Value     interface{} `json:"value"`
    MaxValue  interface{} `json:"max_value,omitempty"`
}
```

#### 5.1.2 订单模型

```go
type Order struct {
    ID                 int64           `json:"id" gorm:"primaryKey;autoIncrement"`
    OrderID            string          `json:"order_id" gorm:"uniqueIndex"`
    CollectionAddress  string          `json:"collection_address" gorm:"index"`
    TokenID            string          `json:"token_id" gorm:"index"`
    OrderType          int             `json:"order_type"`
    OrderStatus        int             `json:"order_status" gorm:"index"`
    MarketplaceID      int             `json:"marketplace_id"`
    Price              decimal.Decimal `json:"price" gorm:"type:decimal(30,18)"`
    CurrencyAddress    string          `json:"currency_address"`
    Maker              string          `json:"maker" gorm:"index"`
    Taker              string          `json:"taker"`
    Size               int             `json:"size"`
    QuantityRemaining  int             `json:"quantity_remaining"`
    EventTime          int64           `json:"event_time"`
    ExpireTime         int64           `json:"expire_time" gorm:"index"`
    Salt               int64           `json:"salt"`
    CreateTime         time.Time       `json:"create_time" gorm:"default:CURRENT_TIMESTAMP"`
    UpdateTime         time.Time       `json:"update_time" gorm:"default:CURRENT_TIMESTAMP;autoUpdateTime"`
}
```

#### 5.1.3 活动模型

```go
type Activity struct {
    ID                int64           `json:"id" gorm:"primaryKey;autoIncrement"`
    ActivityType      int             `json:"activity_type" gorm:"index"`
    Maker             string          `json:"maker" gorm:"index"`
    Taker             string          `json:"taker"`
    MarketplaceID     int             `json:"marketplace_id"`
    CollectionAddress string          `json:"collection_address" gorm:"index"`
    TokenID           string          `json:"token_id" gorm:"index"`
    CurrencyAddress   string          `json:"currency_address"`
    Price             decimal.Decimal `json:"price" gorm:"type:decimal(30,18)"`
    BlockNumber       int64           `json:"block_number"`
    TxHash            string          `json:"tx_hash" gorm:"uniqueIndex"`
    EventTime         int64           `json:"event_time" gorm:"index"`
    CreateTime        time.Time       `json:"create_time" gorm:"default:CURRENT_TIMESTAMP"`
    UpdateTime        time.Time       `json:"update_time" gorm:"default:CURRENT_TIMESTAMP;autoUpdateTime"`
}
```

#### 5.1.4 NFT项目模型

```go
type Item struct {
    ID                int64     `json:"id" gorm:"primaryKey;autoIncrement"`
    CollectionAddress string    `json:"collection_address" gorm:"index"`
    TokenID           string    `json:"token_id" gorm:"index"`
    Owner             string    `json:"owner" gorm:"index"`
    CreateTime        time.Time `json:"create_time" gorm:"default:CURRENT_TIMESTAMP"`
    UpdateTime        time.Time `json:"update_time" gorm:"default:CURRENT_TIMESTAMP;autoUpdateTime"`
}
```

## 6. 部署与集成

### 6.1 安装与使用

1. **安装依赖**
   ```bash
   go get github.com/ProjectsTask/EasySwapBase
   ```

2. **导入包**
   ```go
   import "github.com/ProjectsTask/EasySwapBase/chain/chainclient"
   import "github.com/ProjectsTask/EasySwapBase/ordermanager"
   ```

3. **使用示例**
   ```go
   // 创建链客户端
   chainClient, err := chainclient.New(chain.SepoliaChainID, "https://rpc.ankr.com/eth_sepolia")
   if err != nil {
       log.Fatal(err)
   }
   
   // 创建订单管理器
   orderManager := ordermanager.New(ctx, db, kvStore, "sepolia", "order_book")
   orderManager.Start()
   ```

### 6.2 集成建议

1. **依赖管理**：使用Go Modules管理依赖
2. **配置管理**：使用环境变量或配置文件管理配置
3. **日志配置**：配置适当的日志级别和输出格式
4. **错误处理**：统一处理库返回的错误
5. **性能优化**：合理使用缓存和批量操作

## 7. 性能优化

### 7.1 区块链交互优化

- 批量获取区块链数据
- 实现缓存机制，减少重复查询
- 使用异步调用，提高并发性能

### 7.2 数据库优化

- 使用索引加速查询
- 批量操作减少数据库连接开销
- 合理的表结构设计
- 使用事务确保数据一致性

### 7.3 内存优化

- 合理使用内存池
- 避免内存泄漏
- 优化数据结构

## 8. 安全设计

### 8.1 数据安全

- 敏感数据加密存储
- 数据库连接加密
- 定期数据备份

### 8.2 接口安全

- 输入验证
- 防止SQL注入
- 防止重放攻击
- 权限控制

### 8.3 区块链安全

- 验证交易签名
- 防止合约重入攻击
- 验证合约地址

## 9. 测试与质量保证

### 9.1 测试策略

- **单元测试**：测试单个函数和方法
- **集成测试**：测试模块之间的交互
- **性能测试**：测试系统的性能和稳定性
- **安全测试**：测试系统的安全性

### 9.2 测试覆盖率

- 单元测试覆盖率：≥80%
- 集成测试覆盖率：≥60%
- 关键功能测试覆盖率：100%

### 9.3 代码质量

- 使用静态分析工具检查代码质量
- 遵循Go语言编码规范
- 定期进行代码审查

## 10. 维护与升级

### 10.1 版本管理

- 语义化版本控制
- 详细的版本变更记录
- 向后兼容设计

### 10.2 升级流程

1. 发布新版本
2. 更新依赖
3. 测试集成
4. 部署到生产环境

### 10.3 技术支持

- 提供详细的文档
- 建立问题跟踪系统
- 定期发布更新

## 11. 未来规划

1. **扩展区块链支持**：支持更多区块链网络
2. **增强NFT功能**：支持更多NFT标准
3. **优化性能**：提高系统性能和稳定性
4. **添加新功能**：根据业务需求添加新功能
5. **完善文档**：提高文档质量和覆盖率

---

**文档生成日期**：2026-01-15
**项目版本**：v1.0.0
**文档作者**：AI助手