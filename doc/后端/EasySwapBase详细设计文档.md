# EasySwapBase 详细设计文档

## 1. 项目概述

EasySwapBase是一个用于构建NFT交易平台的基础库，提供了区块链交互、订单管理、数据存储等核心功能，旨在为开发人员提供快速构建NFT市场所需的基础设施。

### 1.1 项目定位

EasySwapBase作为后端服务的基础组件，主要提供以下功能：
- 区块链客户端抽象与交互
- NFT资产管理与查询
- 订单生命周期管理
- 数据存储与访问
- 日志、重试等通用工具

### 1.2 技术栈

| 类别 | 技术/框架 | 版本 | 用途 |
|------|-----------|------|------|
| 编程语言 | Go | 1.21 | 核心开发语言 |
| 区块链交互 | go-ethereum | v1.12.0 | 以太坊区块链客户端 |
| 数据库ORM | GORM | v1.25.2 | 关系型数据库访问 |
| 数据库驱动 | mysql | v1.5.1 | MySQL数据库连接 |
| 日志框架 | zap | v1.25.0 | 高性能日志记录 |
| 配置管理 | go-zero | v1.5.5 | 配置加载与管理 |
| 数据类型 | decimal | v1.3.1 | 高精度十进制计算 |
| 错误处理 | errors | v0.9.1 | 错误包装与处理 |
| 并发控制 | go-zero/threading | v1.5.5 | 并发安全的线程管理 |

## 2. 模块结构

EasySwapBase采用模块化设计，各个模块之间保持低耦合，便于扩展和维护。项目结构如下：

```
EasySwapBase/
├── chain/              # 区块链交互相关功能
│   ├── chainclient/    # 区块链客户端抽象与实现
│   ├── nftchainservice/ # NFT链上服务
│   └── types/          # 区块链相关数据类型
├── errcode/            # 错误码定义与处理
├── evm/                # EVM相关功能
│   ├── eip/            # EIP标准实现
│   └── erc/            # ERC标准实现
├── kit/                # 通用工具包
│   ├── convert/        # 类型转换工具
│   ├── math/           # 数学计算工具
│   ├── slice/          # 切片操作工具
│   ├── time/           # 时间处理工具
│   └── validator/      # 数据验证工具
├── logger/             # 日志框架
├── ordermanager/       # 订单管理系统
├── retry/              # 重试机制
├── stores/             # 数据存储
│   ├── gdb/            # 关系型数据库访问
│   └── xkv/            # 键值存储访问
└── xhttp/              # HTTP客户端工具
```

## 3. 核心模块实现

### 3.1 区块链客户端模块

区块链客户端模块提供了与不同区块链网络交互的统一接口，支持以太坊、Optimism、Sepolia等EVM兼容链。

#### 3.1.1 接口定义

```go
// chain/chainclient/service.go
package chainclient

import (
	"context"
	"math/big"

	"github.com/ethereum/go-ethereum"
	"github.com/ProjectsTask/EasySwapBase/chain/types"
)

// ChainClient 区块链客户端接口
type ChainClient interface {
	// FilterLogs 根据过滤条件查询日志
	FilterLogs(ctx context.Context, q logTypes.FilterQuery) ([]interface{}, error)
	// BlockTimeByNumber 根据区块号查询区块时间
	BlockTimeByNumber(context.Context, *big.Int) (uint64, error)
	// Client 获取原始客户端
	Client() interface{}
	// CallContract 调用智能合约
	CallContract(ctx context.Context, msg ethereum.CallMsg, blockNumber *big.Int) ([]byte, error)
	// CallContractByChain 根据链参数调用智能合约
	CallContractByChain(ctx context.Context, param logTypes.CallParam) (interface{}, error)
	// BlockNumber 获取当前区块号
	BlockNumber() (uint64, error)
	// BlockWithTxs 根据区块号获取包含交易的区块
	BlockWithTxs(ctx context.Context, blockNumber uint64) (interface{}, error)
}
```

#### 3.1.2 EVM客户端实现

```go
// chain/chainclient/evmclient/service.go
package evmclient

import (
	"context"
	"math/big"

	"github.com/ethereum/go-ethereum"
	"github.com/ethereum/go-ethereum/common"
	"github.com/ethereum/go-ethereum/ethclient"
	"github.com/ProjectsTask/EasySwapBase/chain/types"
)

// Service EVM客户端实现
type Service struct {
	client *ethclient.Client
}

// New 创建EVM客户端实例
func New(nodeUrl string) (*Service, error) {
	client, err := ethclient.Dial(nodeUrl)
	if err != nil {
		return nil, errors.Wrap(err, "failed on create client")
	}
	return &Service{client: client}, nil
}

// FilterLogs 根据过滤条件查询EVM日志
func (s *Service) FilterLogs(ctx context.Context, q logTypes.FilterQuery) ([]interface{}, error) {
	// 转换过滤条件为EVM格式
	var addresses []common.Address
	for _, addr := range q.Addresses {
		addresses = append(addresses, common.HexToAddress(addr))
	}

	var topicsHash [][]common.Hash
	for _, topics := range q.Topics {
		var topicHash []common.Hash
		for _, topic := range topics {
			topicHash = append(topicHash, common.HexToHash(topic))
		}
		topicsHash = append(topicsHash, topicHash)
	}

	// 执行日志查询
	queryParam := ethereum.FilterQuery{
		FromBlock: q.FromBlock,
		ToBlock:   q.ToBlock,
		Addresses: addresses,
		Topics:    topicsHash,
	}

	logs, err := s.client.FilterLogs(ctx, queryParam)
	if err != nil {
		return nil, errors.Wrap(err, "failed on get events")
	}

	// 转换为通用接口类型返回
	var logEvents []interface{}
	for _, log := range logs {
		logEvents = append(logEvents, log)
	}

	return logEvents, nil
}
```

### 3.2 订单管理模块

订单管理模块负责处理NFT交易订单的生命周期，包括订单创建、状态更新、过期处理、价格计算等功能。

#### 3.2.1 核心数据结构

```go
// ordermanager/service.go
package ordermanager

import (
	"github.com/shopspring/decimal"
)

// Order 订单结构
type Order struct {
	orderID        string          // 订单ID
	CollectionAddr string          // 集合地址
	ChainSuffix    string          // 链后缀（如ethw/bsc）
	CycleCount     int64           // 周期计数
	WheelPosition  int64           // 时间轮位置
	Next           *Order          // 下一个订单指针
}

// ListingInfo 列表信息结构
type ListingInfo struct {
	ExpireIn       int64           `json:"expire_in"`       // 过期时间
	OrderId        string          `json:"order_id"`        // 订单ID
	CollectionAddr string          `json:"collection_addr"` // 集合地址
	TokenID        string          `json:"token_id"`        // TokenID
	Price          decimal.Decimal `json:"price"`           // 价格
	Maker          string          `json:"maker"`           // 卖家地址
}
```

#### 3.2.2 订单管理实现

```go
// ordermanager/service.go
package ordermanager

import (
	"context"
	"encoding/json"
	"fmt"
	"sync"
	"time"

	"github.com/pkg/errors"
	"github.com/shopspring/decimal"
	"github.com/zeromicro/go-zero/core/stores/redis"
	"github.com/zeromicro/go-zero/core/threading"
	"go.uber.org/zap"
	"gorm.io/gorm"

	"github.com/ProjectsTask/EasySwapBase/logger/xzap"
	"github.com/ProjectsTask/EasySwapBase/stores/gdb/orderbookmodel/multi"
	"github.com/ProjectsTask/EasySwapBase/stores/xkv"
)

// OrderManager 订单管理器
type OrderManager struct {
	chain        string                 // 链名称
	TimeWheel    [WheelSize]wheel       // 时间轮
	CurrentIndex int64                  // 当前时间轮索引
	collectionOrders map[string]*collectionTradeInfo // 集合订单映射
	collectionListedCh chan string      // 集合列表通道
	project      string                 // 项目名称
	Xkv          *xkv.Store             // 键值存储
	DB           *gorm.DB               // 关系型数据库
	Ctx          context.Context        // 上下文
	Mux          *sync.RWMutex          // 读写锁
}

// New 创建订单管理器实例
func New(ctx context.Context, db *gorm.DB, xkv *xkv.Store, chain string, project string) *OrderManager {
	return &OrderManager{
		chain:              chain,
		Xkv:                xkv,
		DB:                 db,
		Ctx:                ctx,
		Mux:                new(sync.RWMutex),
		collectionOrders:   make(map[string]*collectionTradeInfo),
		collectionListedCh: make(chan string, 1000),
		project:            project,
	}
}

// Start 启动订单管理器
func (om *OrderManager) Start() {
	// 启动监听新订单协程
	threading.GoSafe(om.ListenNewListingLoop)
	// 启动订单过期处理协程
	threading.GoSafe(om.orderExpiryProcess)
	// 启动地板价更新协程
	threading.GoSafe(om.floorPriceProcess)
	// 启动列表计数更新协程
	threading.GoSafe(om.listCountProcess)
}

// ListenNewListingLoop 监听新订单循环
func (om *OrderManager) ListenNewListingLoop() {
	key := GenOrdersCacheKey(om.chain)
	for {
		// 从Redis队列获取新订单
		result, err := om.Xkv.Lpop(key)
		if err != nil || result == "" {
			if err != nil && err != redis.Nil {
				xzap.WithContext(context.Background()).Warn("failed on get order from cache", zap.Error(err), zap.String("result", result))
			}
			time.Sleep(1 * time.Second)
			continue
		}

		// 解析订单信息
		var listing ListingInfo
		if err := json.Unmarshal([]byte(result), &listing); err != nil {
			xzap.WithContext(om.Ctx).Warn("failed on Unmarshal order info", zap.Error(err))
			continue
		}

		// 处理过期订单
		if listing.ExpireIn < time.Now().Unix() {
			xzap.WithContext(om.Ctx).Info("expired activity order", zap.String("order_id", listing.OrderId))

			// 更新订单状态为过期
			if err := om.updateOrdersStatus(listing.OrderId, multi.OrderStatusExpired); err != nil {
				xzap.WithContext(om.Ctx).Error("failed on update activity status", zap.String("order_id", listing.OrderId), zap.Error(err))
			}

			// 添加更新地板价事件
			if err := om.addUpdateFloorPriceEvent(&TradeEvent{
				EventType:      Expired,
				CollectionAddr: listing.CollectionAddr,
				TokenID:        listing.TokenID,
				OrderId:        listing.OrderId,
				From:           listing.Maker,
			}); err != nil {
				xzap.WithContext(om.Ctx).Error("failed on add update floor price event", zap.String("order_id", listing.OrderId), zap.Error(err))
			}
			continue
		}

		// 处理有效订单
		if err := om.addUpdateFloorPriceEvent(&TradeEvent{
			EventType:      Listing,
			CollectionAddr: listing.CollectionAddr,
			TokenID:        listing.TokenID,
			OrderId:        listing.OrderId,
			Price:          listing.Price,
			From:           listing.Maker,
		}); err != nil {
			xzap.WithContext(om.Ctx).Error("failed on push order to update price queue", zap.Error(err), zap.String("order_id", listing.OrderId))
		}

		// 添加到订单过期检查队列
		delaySeconds := listing.ExpireIn - time.Now().Unix()
		if err := om.addToOrderExpiryCheckQueue(delaySeconds, om.chain, listing.OrderId, listing.CollectionAddr); err != nil {
			xzap.WithContext(om.Ctx).Error("failed on push order to expired check queue", zap.Error(err), zap.String("order_id", listing.OrderId))
		}
	}
}
```

### 3.3 数据存储模块

数据存储模块提供了关系型数据库和键值存储的统一访问接口，支持MySQL和Redis等存储系统。

#### 3.3.1 MySQL数据库配置

```go
// stores/gdb/gdb.go
package gdb

import (
	"fmt"
	"time"

	"github.com/pkg/errors"
	"gorm.io/driver/mysql"
	"gorm.io/gorm"
	"gorm.io/gorm/schema"

	timeUtil "github.com/ProjectsTask/EasySwapBase/kit/time"
)

// Config 数据库配置结构
type Config struct {
	User               string `toml:"user" json:"user"`                               // 用户名
	Password           string `toml:"password" json:"password"`                       // 密码
	Host               string `toml:"host" json:"host"`                               // 主机地址
	Port               int    `toml:"port" json:"port"`                               // 端口
	Database           string `toml:"database" json:"database"`                       // 数据库名称
	MaxIdleConns       int    `toml:"max_idle_conns" json:"max_idle_conns"`           // 最大空闲连接数
	MaxOpenConns       int    `toml:"max_open_conns" json:"max_open_conns"`           // 最大打开连接数
	MaxConnMaxLifetime int64  `toml:"max_conn_max_lifetime" json:"max_conn_max_lifetime"` // 连接最大生命周期
	LogLevel           string `toml:"log_level" json:"log_level"`                     // 日志级别
}

// NewDB 创建数据库连接
func NewDB(c *Config) (*gorm.DB, error) {
	if c == nil {
		return nil, errors.New("gdb: illegal gdb configure")
	}

	// 打开数据库连接
	db, err := gorm.Open(mysql.New(c.GetMySQLConfig()), c.GetGormConfig())
	if err != nil {
		return nil, errors.WithMessage(err, "gdb: open database connection err")
	}

	// 配置连接池
	sqlDB, err := db.DB()
	if err != nil {
		return nil, errors.WithMessage(err, "gdb: get database instance err")
	}

	sqlDB.SetMaxIdleConns(c.MaxIdleConns)
	sqlDB.SetMaxOpenConns(c.MaxOpenConns)
	if c.MaxConnMaxLifetime > 0 {
		sqlDB.SetConnMaxLifetime(time.Second * time.Duration(c.MaxConnMaxLifetime))
	}

	return db, nil
}
```

### 3.4 日志模块

日志模块基于zap框架实现，提供了高性能、结构化的日志记录功能，支持多级别日志输出和上下文信息。

```go
// logger/xzap/zaplogger.go
package xzap

import (
	"context"
	"os"

	"go.uber.org/zap"
	"go.uber.org/zap/zapcore"
	"gopkg.in/natefinch/lumberjack.v2"
)

// ZapLogger Zap日志记录器
type ZapLogger struct {
	zapLog *zap.Logger
}

// NewZapLogger 创建Zap日志记录器实例
func NewZapLogger(cfg *Config) *ZapLogger {
	// 配置编码器
	encoderConfig := zapcore.EncoderConfig{
		TimeKey:        "time",
		LevelKey:       "level",
		NameKey:        "logger",
		CallerKey:      "caller",
		FunctionKey:    zapcore.OmitKey,
		MessageKey:     "msg",
		StacktraceKey:  "stacktrace",
		LineEnding:     zapcore.DefaultLineEnding,
		EncodeLevel:    zapcore.LowercaseLevelEncoder,
		EncodeTime:     zapcore.ISO8601TimeEncoder,
		EncodeDuration: zapcore.SecondsDurationEncoder,
		EncodeCaller:   zapcore.ShortCallerEncoder,
	}

	// 配置输出
	var core zapcore.Core
	if cfg.LogPath != "" {
		// 文件输出
		writer := zapcore.AddSync(&lumberjack.Logger{
			Filename:   cfg.LogPath,
			MaxSize:    cfg.MaxSize,
			MaxBackups: cfg.MaxBackups,
			MaxAge:     cfg.MaxAge,
			Compress:   cfg.Compress,
		})
		core = zapcore.NewCore(
			zapcore.NewJSONEncoder(encoderConfig),
			writer,
			zap.NewAtomicLevelAt(cfg.Level),
		)
	} else {
		// 控制台输出
		core = zapcore.NewCore(
			zapcore.NewConsoleEncoder(encoderConfig),
			zapcore.AddSync(os.Stdout),
			zap.NewAtomicLevelAt(cfg.Level),
		)
	}

	// 创建日志记录器
	logger := zap.New(core, zap.AddCaller(), zap.AddCallerSkip(1))
	return &ZapLogger{zapLog: logger}
}
```

## 4. 数据模型

### 4.1 订单相关模型

```go
// stores/gdb/orderbookmodel/multi/order.go
package multi

import (
	"time"

	"github.com/shopspring/decimal"
	"gorm.io/gorm"
)

// Order 订单模型
type Order struct {
	ID                 uint64          `gorm:"column:id;primaryKey;autoIncrement" json:"id"`
	OrderID            string          `gorm:"column:order_id;uniqueIndex;size:64" json:"order_id"`
	CollectionAddress  string          `gorm:"column:collection_address;index;size:64" json:"collection_address"`
	TokenId            string          `gorm:"column:token_id;index;size:32" json:"token_id"`
	Maker              string          `gorm:"column:maker;index;size:64" json:"maker"`
	Taker              string          `gorm:"column:taker;index;size:64" json:"taker"`
	Price              decimal.Decimal `gorm:"column:price;type:decimal(30,18)" json:"price"`
	Status             int32           `gorm:"column:status;index" json:"status"`
	ExpireTime         int64           `gorm:"column:expire_time" json:"expire_time"`
	CreatedAt          time.Time       `gorm:"column:created_at;index" json:"created_at"`
	UpdatedAt          time.Time       `gorm:"column:updated_at" json:"updated_at"`
	DeletedAt          gorm.DeletedAt  `gorm:"column:deleted_at;index" json:"deleted_at"`
}

// TableName 设置表名
func (Order) TableName() string {
	return "orders"
}
```

### 4.2 集合相关模型

```go
// stores/gdb/orderbookmodel/multi/collection.go
package multi

import (
	"time"

	"github.com/shopspring/decimal"
	"gorm.io/gorm"
)

// Collection 集合模型
type Collection struct {
	ID                uint64          `gorm:"column:id;primaryKey;autoIncrement" json:"id"`
	CollectionAddress string          `gorm:"column:collection_address;uniqueIndex;size:64" json:"collection_address"`
	Name              string          `gorm:"column:name;size:255" json:"name"`
	Symbol            string          `gorm:"column:symbol;size:32" json:"symbol"`
	Description       string          `gorm:"column:description;type:text" json:"description"`
	Image             string          `gorm:"column:image;type:text" json:"image"`
	FloorPrice        decimal.Decimal `gorm:"column:floor_price;type:decimal(30,18)" json:"floor_price"`
	ListedCount       int64           `gorm:"column:listed_count" json:"listed_count"`
	TotalSupply       int64           `gorm:"column:total_supply" json:"total_supply"`
	CreatedAt         time.Time       `gorm:"column:created_at;index" json:"created_at"`
	UpdatedAt         time.Time       `gorm:"column:updated_at" json:"updated_at"`
	DeletedAt         gorm.DeletedAt  `gorm:"column:deleted_at;index" json:"deleted_at"`
}

// TableName 设置表名
func (Collection) TableName() string {
	return "collections"
}
```

## 5. 核心功能流程

### 5.1 新订单处理流程

```mermaid
flowchart TD
    A[从Redis获取新订单] --> B{订单是否过期?}
    B -->|是| C[更新订单状态为过期]
    B -->|否| D[添加到地板价更新队列]
    D --> E[添加到订单过期检查队列]
    C --> F[更新集合地板价]
    E --> G[等待订单过期]
    G --> H{订单是否过期?}
    H -->|是| C
    H -->|否| I[继续等待]
```

### 5.2 订单过期处理流程

```mermaid
flowchart TD
    A[时间轮检查当前位置] --> B{是否有过期订单?}
    B -->|是| C[遍历过期订单列表]
    C --> D[更新订单状态为过期]
    D --> E[从时间轮中移除订单]
    E --> F[更新集合地板价]
    F --> G[更新集合列表计数]
    B -->|否| H[时间轮索引+1]
    H --> A
```

### 5.3 区块链日志过滤流程

```mermaid
flowchart TD
    A[创建过滤查询] --> B[转换地址格式]
    B --> C[转换事件主题]
    C --> D[执行区块链日志查询]
    D --> E[转换日志格式]
    E --> F[返回日志结果]
```

## 6. 接口与使用示例

### 6.1 区块链客户端使用示例

```go
package main

import (
	"context"
	"fmt"

	"github.com/ProjectsTask/EasySwapBase/chain/chainclient"
)

func main() {
	// 创建区块链客户端
	client, err := chainclient.New(1, "https://mainnet.infura.io/v3/YOUR_API_KEY")
	if err != nil {
		fmt.Printf("Failed to create chain client: %v\n", err)
		return
	}

	// 获取当前区块号
	blockNum, err := client.BlockNumber()
	if err != nil {
		fmt.Printf("Failed to get block number: %v\n", err)
		return
	}

	fmt.Printf("Current block number: %d\n", blockNum)
}
```

### 6.2 订单管理器使用示例

```go
package main

import (
	"context"
	"fmt"

	"github.com/ProjectsTask/EasySwapBase/ordermanager"
	"github.com/ProjectsTask/EasySwapBase/stores/gdb"
	"github.com/ProjectsTask/EasySwapBase/stores/xkv"
)

func main() {
	// 创建数据库配置
	dbConfig := &gdb.Config{
		User:     "root",
		Password: "password",
		Host:     "localhost",
		Port:     3306,
		Database: "easy_swap",
	}

	// 创建数据库连接
	db, err := gdb.NewDB(dbConfig)
	if err != nil {
		fmt.Printf("Failed to create database connection: %v\n", err)
		return
	}

	// 创建Redis配置
	kvConfig := &xkv.Config{
		Addr:     "localhost:6379",
		Password: "",
		DB:       0,
	}

	// 创建Redis客户端
	kvClient, err := xkv.NewKV(kvConfig)
	if err != nil {
		fmt.Printf("Failed to create Redis client: %v\n", err)
		return
	}

	// 创建订单管理器
	ctx := context.Background()
	orderManager := ordermanager.New(ctx, db, kvClient, "eth", "EasySwap")

	// 启动订单管理器
	orderManager.Start()

	fmt.Println("Order manager started successfully")
}
```

### 6.3 日志记录器使用示例

```go
package main

import (
	"context"

	"go.uber.org/zap"

	"github.com/ProjectsTask/EasySwapBase/logger/xzap"
)

func main() {
	// 创建日志配置
	logConfig := &xzap.Config{
		LogPath:    "/var/log/easy_swap.log",
		Level:      zap.InfoLevel,
		MaxSize:    100,
		MaxBackups: 3,
		MaxAge:     28,
		Compress:   true,
	}

	// 创建日志记录器
	logger := xzap.NewZapLogger(logConfig)

	// 记录日志
	ctx := context.Background()
	logger.Info(ctx, "Application started", zap.String("version", "1.0.0"))
	logger.Error(ctx, "Something went wrong", zap.Error(errors.New("test error")))
}
```

## 7. 部署与配置

### 7.1 数据库配置

```toml
[database]
user = "root"
password = "password"
host = "localhost"
port = 3306
database = "easy_swap"
max_idle_conns = 10
max_open_conns = 100
max_conn_max_lifetime = 3600
log_level = "warn"
```

### 7.2 Redis配置

```toml
[redis]
addr = "localhost:6379"
password = ""
db = 0
```

### 7.3 日志配置

```toml
[logger]
log_path = "/var/log/easy_swap.log"
level = "info"
max_size = 100
max_backups = 3
max_age = 28
compress = true
```

## 8. 性能优化

### 8.1 数据库优化

- 使用连接池管理数据库连接，避免频繁创建和销毁连接
- 为查询频繁的字段创建索引，提高查询效率
- 使用批量操作减少数据库交互次数
- 合理设置查询超时时间，避免长时间阻塞

### 8.2 缓存策略

- 使用Redis缓存热点数据，减少数据库访问
- 实现缓存失效机制，确保数据一致性
- 使用本地缓存减少网络开销

### 8.3 并发控制

- 使用并发安全的数据结构，避免竞态条件
- 合理使用锁机制，减少锁竞争
- 使用协程池管理并发任务，控制资源使用

### 8.4 日志优化

- 使用异步日志记录，避免阻塞主流程
- 合理设置日志级别，减少不必要的日志输出
- 实现日志轮转，避免日志文件过大

## 9. 安全考虑

### 9.1 输入验证

- 对所有外部输入进行严格验证，防止注入攻击
- 使用参数化查询，避免SQL注入
- 验证区块链地址格式，确保有效性

### 9.2 错误处理

- 不暴露敏感错误信息给客户端
- 实现错误日志记录，便于问题排查
- 使用错误包装，保留完整的错误链

### 9.3 权限控制

- 实现最小权限原则，限制数据库用户权限
- 对敏感操作进行权限验证
- 使用安全的密码存储方式

### 9.4 数据加密

- 对敏感数据进行加密存储
- 使用HTTPS加密网络传输
- 实现数据传输的完整性校验

## 10. 总结

EasySwapBase是一个功能完善、设计合理的NFT交易平台基础库，提供了区块链交互、订单管理、数据存储等核心功能。通过模块化设计和清晰的接口定义，便于开发人员快速构建和扩展NFT交易平台。

该库具有以下特点：
- 模块化设计，低耦合高内聚
- 支持多种EVM兼容链
- 高性能的订单管理系统
- 完善的日志和错误处理
- 灵活的配置和部署选项

EasySwapBase为开发人员提供了坚实的基础，可以快速构建安全、可靠、高性能的NFT交易平台。