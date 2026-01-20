# EasySwapSync概要设计文档

## 1. 引言

### 1.1 文档目的

本概要设计文档旨在详细描述EasySwapSync系统的整体架构、模块划分、核心流程和接口定义，为系统的详细设计、开发和测试提供指导。文档面向开发人员、测试人员和系统维护人员，帮助他们理解系统的设计思路和实现方案。

### 1.2 术语定义

| 术语 | 解释 |
|------|------|
| NFT | Non-Fungible Token，非同质化代币 |
| EVM | Ethereum Virtual Machine，以太坊虚拟机 |
| ABI | Application Binary Interface，应用程序二进制接口 |
| LogMake | 订单创建事件 |
| LogCancel | 订单取消事件 |
| LogMatch | 订单匹配事件 |
| 地板价 | 某个NFT集合中最低的挂牌价格 |
| 链ID | 区块链网络的唯一标识符 |
| 区块高度 | 区块链上区块的顺序编号 |

## 2. 系统架构设计

### 2.1 整体架构

EasySwapSync采用分层架构设计，主要分为以下几个层次：

1. **接口层**：提供命令行接口，用于服务的启动和配置
2. **业务逻辑层**：实现核心业务逻辑，包括事件监听、解析和处理
3. **数据访问层**：与数据库和缓存交互，实现数据的持久化和缓存
4. **区块链交互层**：与区块链节点通信，获取区块链数据和发送交易

```
┌─────────────────┐
│   命令行接口层   │
│  - root命令      │
│  - daemon命令    │
└─────────────────┘
        │
┌─────────────────┐
│   业务逻辑层     │
│  - 订单簿索引器   │
│  - 集合过滤器     │
│  - 订单管理器     │
└─────────────────┘
        │
┌─────────────────┐
│   数据访问层     │
│  - MySQL访问     │
│  - Redis访问     │
└─────────────────┘
        │
┌─────────────────┐
│  区块链交互层    │
│  - EVM客户端     │
└─────────────────┘
        │
┌─────────────────┐
│  外部系统接口    │
│  - 区块链节点    │
│  - 数据库服务    │
│  - 缓存服务      │
└─────────────────┘
```

### 2.2 模块划分

EasySwapSync系统主要包含以下核心模块：

| 模块 | 主要职责 | 对应文件位置 |
|------|----------|--------------|
| 命令行接口模块 | 处理用户输入和启动服务 | cmd/ |
| 配置管理模块 | 加载和解析配置文件 | service/config/ |
| 订单簿索引器模块 | 监听和处理区块链事件 | service/orderbookindexer/ |
| 集合过滤器模块 | 过滤需要同步的NFT集合 | service/collectionfilter/ |
| 订单管理器模块 | 管理订单的生命周期 | 依赖EasySwapBase的ordermanager包 |
| 数据访问模块 | 与数据库和缓存交互 | model/ |
| 区块链交互模块 | 与区块链节点通信 | 依赖EasySwapBase的chainclient包 |

## 3. 核心模块设计

### 3.1 命令行接口模块

#### 3.1.1 功能描述

该模块负责处理用户的命令行输入，解析命令行参数，初始化配置和日志系统，并启动相应的服务。

#### 3.1.2 模块结构

```go
// cmd/root.go
func Execute() // 命令执行入口
func init() // 初始化命令行参数
func initConfig() // 初始化配置文件

// cmd/daemon.go
var DaemonCmd = &cobra.Command{} // daemon命令定义
```

#### 3.1.3 核心流程

```
┌─────────────────┐
│  用户执行命令    │
└─────────────────┘
        │
┌─────────────────┐
│  Execute()      │
└─────────────────┘
        │
┌─────────────────┐
│  initConfig()   │
└─────────────────┘
        │
┌─────────────────┐
│  解析命令行参数   │
└─────────────────┘
        │
┌─────────────────┐
│  初始化日志系统   │
└─────────────────┘
        │
┌─────────────────┐
│  创建服务实例     │
└─────────────────┘
        │
┌─────────────────┐
│  启动服务        │
└─────────────────┘
```

### 3.2 配置管理模块

#### 3.2.1 功能描述

该模块负责加载和解析配置文件，支持TOML格式的配置文件和环境变量覆盖。

#### 3.2.2 数据结构

```go
// service/config/config.go
type Config struct {
    DB         gorm.Config         // 数据库配置
    Kv         struct {
        Redis []RedisConfig        // Redis配置
    }                              // 缓存配置
    ChainCfg   ChainConfig         // 链配置
    ProjectCfg ProjectConfig       // 项目配置
    ContractCfg ContractConfig     // 合约配置
    AnkrCfg    AnkrConfig          // Ankr配置
    Log        *LogConfig          // 日志配置
    Monitor    MonitorConfig       // 监控配置
}

// 链配置
type ChainConfig struct {
    ID   int64  // 链ID
    Name string // 链名称
}

// 项目配置
type ProjectConfig struct {
    Name string // 项目名称
}

// 合约配置
type ContractConfig struct {
    DexAddress   string // DEX合约地址
    VaultAddress string // Vault合约地址
    EthAddress   string // ETH地址
}

// Ankr配置
type AnkrConfig struct {
    HttpsUrl string // HTTPs URL
    ApiKey   string // API密钥
}

// 日志配置
type LogConfig struct {
    Mode  string // 日志模式
    Path  string // 日志路径
    Level string // 日志级别
}

// 监控配置
type MonitorConfig struct {
    PprofEnable bool // 是否启用pprof
    PprofPort   int  // pprof端口
}
```

#### 3.2.3 核心接口

```go
// 解析配置文件
func UnmarshalCmdConfig() (*Config, error)

// 加载配置文件
func LoadConfig() (*Config, error)
```

### 3.3 订单簿索引器模块

#### 3.3.1 功能描述

该模块是系统的核心模块，负责监听区块链上的订单事件，解析事件数据，并将数据同步到数据库。主要处理三种事件：LogMake（订单创建）、LogCancel（订单取消）和LogMatch（订单匹配）。

#### 3.3.2 模块结构

```go
// service/orderbookindexer/service.go
type Service struct {
    ctx          context.Context       // 上下文
    cfg          *config.Config        // 配置
    db           *gorm.DB              // 数据库连接
    kv           *xkv.Store            // 缓存
    orderManager *ordermanager.OrderManager // 订单管理器
    chainClient  chainclient.ChainClient // 链客户端
    chainId      int64                 // 链ID
    chain        string                // 链名称
    parsedAbi    abi.ABI               // 合约ABI
}
```

#### 3.3.3 核心接口

```go
// 创建订单簿索引器实例
func New(ctx context.Context, cfg *config.Config, db *gorm.DB, xkv *xkv.Store, chainClient chainclient.ChainClient, chainId int64, chain string, orderManager *ordermanager.OrderManager) *Service

// 启动订单簿索引器
func (s *Service) Start()

// 同步订单簿事件循环
func (s *Service) SyncOrderBookEventLoop()

// 处理订单创建事件
func (s *Service) handleMakeEvent(log ethereumTypes.Log)

// 处理订单取消事件
func (s *Service) handleCancelEvent(log ethereumTypes.Log)

// 处理订单匹配事件
func (s *Service) handleMatchEvent(log ethereumTypes.Log)
```

#### 3.3.4 核心流程

```
┌─────────────────┐
│  SyncOrderBookEventLoop() │
└─────────────────┘
        │
┌─────────────────┐
│ 获取上次同步区块高度 │
└─────────────────┘
        │
┌─────────────────┐
│ 轮询当前区块高度   │
└─────────────────┘
        │
┌─────────────────┐
│ 构建日志过滤器     │
└─────────────────┘
        │
┌─────────────────┐
│ 获取区块链日志     │
└─────────────────┘
        │
┌─────────────────┐
│ 遍历处理日志       │
└─────────────────┘
        │
┌─────────────────┐
│ 按事件类型处理     │
└─────────────────┘
        │
┌─────────────────┐
├─ handleMakeEvent()
├─ handleCancelEvent()
└─ handleMatchEvent()
```

### 3.4 集合过滤器模块

#### 3.4.1 功能描述

该模块负责过滤需要同步的NFT集合，根据配置的链名称和项目名称从数据库中获取需要同步的集合列表。

#### 3.4.2 模块结构

```go
// service/collectionfilter/filter.go
type Filter struct {
    ctx           context.Context // 上下文
    db            *gorm.DB        // 数据库连接
    chainName     string          // 链名称
    projectName   string          // 项目名称
    collections   map[string]bool // 集合列表
}
```

#### 3.4.3 核心接口

```go
// 创建集合过滤器实例
func New(ctx context.Context, db *gorm.DB, chainName, projectName string) *Filter

// 预加载集合列表
func (f *Filter) PreloadCollections() error

// 检查集合是否需要同步
func (f *Filter) NeedSync(collectionAddress string) bool
```

### 3.5 订单管理器模块

#### 3.5.1 功能描述

该模块负责管理订单的生命周期，包括过期订单处理、价格更新和订单状态管理。该模块依赖EasySwapBase项目的ordermanager包实现。

#### 3.5.2 核心接口

```go
// 创建订单管理器实例
func New(ctx context.Context, db *gorm.DB, kvStore *xkv.Store, chainName, projectName string) *OrderManager

// 启动订单管理器
func (om *OrderManager) Start()

// 将订单添加到管理队列
func (om *OrderManager) AddToOrderManagerQueue(order *multi.Order) error

// 处理过期订单
func (om *OrderManager) ExpiredOrderCheckLoop()
```

### 3.6 数据访问模块

#### 3.6.1 功能描述

该模块负责与数据库和缓存交互，实现数据的持久化和缓存。主要包含数据库连接管理、表结构定义和数据操作接口。

#### 3.6.2 模块结构

```go
// model/model.go
type DB struct {
    *gorm.DB
}
```

#### 3.6.3 核心接口

```go
// 创建数据库连接
func NewDB(cfg *config.DBConfig) *DB

// 自动迁移表结构
func (db *DB) AutoMigrate() error
```

## 4. 数据结构设计

### 4.1 事件数据结构

```go
// LogMake事件结构
type LogMakeEvent struct {
    OrderKey [32]byte
    Side     uint8
    SaleKind uint8
    Maker    common.Address
    Nft      struct {
        TokenId        *big.Int
        CollectionAddr common.Address
        Amount         *big.Int
    }
    Price  *big.Int
    Expiry uint64
    Salt   uint64
}

// LogCancel事件结构
type LogCancelEvent struct {
    OrderKey [32]byte
    Maker    common.Address
}

// LogMatch事件结构
type LogMatchEvent struct {
    MakeOrder Order
    TakeOrder Order
    FillPrice *big.Int
}

// Order结构
type Order struct {
    Side     uint8
    SaleKind uint8
    Maker    common.Address
    Nft      struct {
        TokenId        *big.Int
        CollectionAddr common.Address
        Amount         *big.Int
    }
    Price  *big.Int
    Expiry uint64
    Salt   uint64
}
```

### 4.2 数据库表结构

#### 4.2.1 订单表（order）

| 字段名 | 数据类型 | 约束 | 描述 |
|-------|---------|------|------|
| id | BIGINT | PRIMARY KEY, AUTO_INCREMENT | 订单ID |
| order_id | VARCHAR(66) | UNIQUE | 区块链订单ID |
| collection_address | VARCHAR(42) | NOT NULL | NFT集合地址 |
| token_id | VARCHAR(255) | NOT NULL | NFT Token ID |
| order_type | INT | NOT NULL | 订单类型（0: ListingOrder, 1: ItemBidOrder, 2: CollectionBidOrder） |
| order_status | INT | NOT NULL | 订单状态（0: OrderStatusActive, 1: OrderStatusFilled, 2: OrderStatusCancelled） |
| price | DECIMAL(30,18) | NOT NULL | 订单价格 |
| maker | VARCHAR(42) | NOT NULL | 订单创建者 |
| taker | VARCHAR(42) | | 订单接受者 |
| quantity_remaining | INT | NOT NULL | 剩余数量 |
| size | INT | NOT NULL | 订单大小 |
| expire_time | BIGINT | NOT NULL | 过期时间 |
| event_time | BIGINT | NOT NULL | 事件时间 |
| salt | BIGINT | NOT NULL | 盐值 |
| create_time | DATETIME | NOT NULL | 创建时间 |
| update_time | DATETIME | NOT NULL | 更新时间 |

#### 4.2.2 活动表（activity）

| 字段名 | 数据类型 | 约束 | 描述 |
|-------|---------|------|------|
| id | BIGINT | PRIMARY KEY, AUTO_INCREMENT | 活动ID |
| activity_type | INT | NOT NULL | 活动类型（0: Listing, 1: ItemBid, 2: CollectionBid, 3: Sale, 4: CancelListing, 5: CancelItemBid, 6: CancelCollectionBid） |
| maker | VARCHAR(42) | NOT NULL | 活动发起者 |
| taker | VARCHAR(42) | | 活动接受者 |
| marketplace_id | INT | NOT NULL | 市场ID（0: MarketOrderBook） |
| collection_address | VARCHAR(42) | NOT NULL | NFT集合地址 |
| token_id | VARCHAR(255) | NOT NULL | NFT Token ID |
| currency_address | VARCHAR(42) | NOT NULL | 货币地址 |
| price | DECIMAL(30,18) | NOT NULL | 活动价格 |
| block_number | BIGINT | NOT NULL | 区块号 |
| tx_hash | VARCHAR(66) | NOT NULL | 交易哈希 |
| event_time | BIGINT | NOT NULL | 事件时间 |
| create_time | DATETIME | NOT NULL | 创建时间 |
| update_time | DATETIME | NOT NULL | 更新时间 |
```

#### 4.2.3 NFT项目表（item）

| 字段名 | 数据类型 | 约束 | 描述 |
|-------|---------|------|------|
| id | BIGINT | PRIMARY KEY, AUTO_INCREMENT | 项目ID |
| collection_address | VARCHAR(42) | NOT NULL | NFT集合地址 |
| token_id | VARCHAR(255) | NOT NULL | NFT Token ID |
| owner | VARCHAR(42) | NOT NULL | 所有者地址 |
| create_time | DATETIME | NOT NULL | 创建时间 |
| update_time | DATETIME | NOT NULL | 更新时间 |
```

## 5. 接口设计

### 5.1 外部接口

EasySwapSync主要通过命令行接口与外部交互：

```bash
# 启动同步服务
go run main.go daemon

# 使用指定配置文件
go run main.go daemon -c config/config_import.toml
```

### 5.2 内部接口

#### 5.2.1 链客户端接口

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

#### 5.2.2 订单管理器接口

```go
type OrderManager interface {
    // 启动订单管理器
    Start()
    
    // 将订单添加到管理队列
    AddToOrderManagerQueue(order *multi.Order) error
    
    // 处理过期订单
    ExpiredOrderCheckLoop()
}
```

## 6. 流程设计

### 6.1 服务启动流程

```
┌─────────────────┐
│ 用户执行go run main.go daemon │
└─────────────────┘
        │
┌─────────────────┐
│ cmd.Execute()   │
└─────────────────┘
        │
┌─────────────────┐
│ initConfig()    │
└─────────────────┘
        │
┌─────────────────┐
│ 解析配置文件     │
└─────────────────┘
        │
┌─────────────────┐
│ 初始化日志系统   │
└─────────────────┘
        │
┌─────────────────┐
│ service.New()   │
└─────────────────┘
        │
┌─────────────────┐
│ 创建数据库连接   │
└─────────────────┘
        │
┌─────────────────┐
│ 创建集合过滤器   │
└─────────────────┘
        │
┌─────────────────┐
│ 创建订单管理器   │
└─────────────────┘
        │
┌─────────────────┐
│ 创建链客户端     │
└─────────────────┘
        │
┌─────────────────┐
│ 创建订单簿索引器  │
└─────────────────┘
        │
┌─────────────────┐
│ service.Start() │
└─────────────────┘
        │
┌─────────────────┐
├─ 预加载集合列表   │
├─ 启动订单簿索引器  │
└─ 启动订单管理器   │
```

### 6.2 事件同步流程

```
┌─────────────────┐
│ SyncOrderBookEventLoop() │
└─────────────────┘
        │
┌─────────────────┐
│ 获取上次同步区块高度 │
└─────────────────┘
        │
┌─────────────────┐
│ 轮询当前区块高度   │
└─────────────────┘
        │
┌─────────────────┐
│ 构建日志过滤器     │
│ - FromBlock     │
│ - ToBlock       │
│ - Addresses     │
└─────────────────┘
        │
┌─────────────────┐
│ 获取区块链日志     │
└─────────────────┘
        │
┌─────────────────┐
│ 遍历处理日志       │
└─────────────────┘
        │
┌─────────────────┐
│ 按事件类型分发     │
└─────────────────┘
        │
┌─────────────────┐
├─ 处理LogMake事件  │
├─ 处理LogCancel事件 │
└─ 处理LogMatch事件  │
        │
┌─────────────────┐
│ 更新同步区块高度   │
└─────────────────┘
```

### 6.3 LogMake事件处理流程

```
┌─────────────────┐
│ handleMakeEvent() │
└─────────────────┘
        │
┌─────────────────┐
│ 解析事件数据     │
└─────────────────┘
        │
┌─────────────────┐
│ 确定订单类型     │
│ - 买单/卖单      │
│ - 集合/项目       │
└─────────────────┘
        │
┌─────────────────┐
│ 创建订单记录     │
└─────────────────┘
        │
┌─────────────────┐
│ 创建活动记录     │
└─────────────────┘
        │
┌─────────────────┐
│ 添加到订单管理队列 │
└─────────────────┘
```

### 6.4 LogMatch事件处理流程

```
┌─────────────────┐
│ handleMatchEvent() │
└─────────────────┘
        │
┌─────────────────┐
│ 解析事件数据     │
└─────────────────┘
        │
┌─────────────────┐
│ 确定订单角色     │
│ - 买单/卖单      │
└─────────────────┘
        │
┌─────────────────┐
│ 更新订单状态     │
│ - 卖方订单       │
│ - 买方订单       │
└─────────────────┘
        │
┌─────────────────┐
│ 创建活动记录     │
└─────────────────┘
        │
┌─────────────────┐
│ 更新NFT所有者    │
└─────────────────┘
        │
┌─────────────────┐
│ 触发价格更新事件  │
└─────────────────┘
```

## 7. 部署与运维设计

### 7.1 部署架构

EasySwapSync采用单实例部署模式，与数据库和缓存服务分离，可以部署在容器或物理服务器上。

### 7.2 监控设计

系统提供以下监控功能：

1. **pprof性能监控**：通过HTTP接口提供CPU、内存、goroutine等性能指标
2. **日志监控**：详细记录系统运行状态和错误信息
3. **指标监控**：可以集成Prometheus和Grafana，监控系统的关键指标

### 7.3 容错设计

1. **断点续传**：记录上次同步的区块高度，服务重启后从断点继续同步
2. **错误重试**：对区块链查询失败的操作进行重试
3. **数据一致性**：使用事务确保数据库操作的原子性
4. **自动恢复**：服务异常终止后，通过系统管理工具自动重启

## 8. 安全设计

### 8.1 数据安全

1. **数据库加密**：使用SSL加密数据库连接
2. **敏感数据保护**：对私钥等敏感数据进行加密存储
3. **访问控制**：严格控制数据库用户的访问权限

### 8.2 接口安全

1. **输入验证**：对所有外部输入进行严格验证
2. **防止SQL注入**：使用参数化查询
3. **防止重放攻击**：验证交易的唯一性

### 8.3 系统安全

1. **最小权限原则**：服务运行使用最小权限用户
2. **防火墙配置**：限制不必要的网络访问
3. **定期更新**：定期更新依赖库和系统补丁

## 9. 后续工作计划

1. **详细设计**：根据本概要设计文档，编写详细设计文档
2. **代码实现**：按照设计文档实现各个模块
3. **单元测试**：编写单元测试，确保代码质量
4. **集成测试**：进行系统集成测试，验证模块间的交互
5. **性能测试**：测试系统的性能和稳定性
6. **部署上线**：将系统部署到生产环境
7. **运维监控**：建立系统监控和告警机制

---

**文档生成日期**：2026-01-15
**项目版本**：v1.0.0
**文档作者**：AI助手