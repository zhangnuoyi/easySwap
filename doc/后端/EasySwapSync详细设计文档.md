# EasySwapSync详细设计文档

## 1. 引言

### 1.1 文档目的

本详细设计文档旨在详细描述EasySwapSync系统的各个模块实现细节、数据结构、算法和代码结构，为系统的开发、测试和维护提供具体指导。文档面向开发人员和测试人员，帮助他们理解系统的具体实现方案和代码结构。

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
| 订单键 | 订单的唯一标识符，由合约生成 |
| 盐值 | 用于生成唯一订单键的随机值 |

## 2. 模块详细设计

### 2.1 命令行接口模块

#### 2.1.1 功能描述

命令行接口模块负责处理用户的命令行输入，解析命令行参数，初始化配置和日志系统，并启动相应的服务。该模块使用Cobra框架实现，支持多种命令和参数。

#### 2.1.2 代码结构

```go
// cmd/root.go
package cmd

import (
    "fmt"
    "os"
    "strings"

    "github.com/mitchellh/go-homedir"
    "github.com/spf13/cobra"
    "github.com/spf13/viper"
)

var cfgFile string

// rootCmd represents the base command when called without any subcommands
var rootCmd = &cobra.Command{
    Use:   "sync",
    Short: "root server.",
    Long:  `root server.`,
}

// Execute adds all child commands to the root command and sets flags appropriately.
func Execute() {
    if err := rootCmd.Execute(); err != nil {
        fmt.Println(err)
        os.Exit(1)
    }
    fmt.Println("cfgFile=", cfgFile)
}

func init() {
    cobra.OnInitialize(initConfig)
    flags := rootCmd.PersistentFlags()
    flags.StringVarP(&cfgFile, "config", "c", "./config/config_import.toml", "config file (default is $HOME/.config_import.toml)")
}

// initConfig reads in config file and ENV variables if set.
func initConfig() {
    if cfgFile != "" {
        viper.SetConfigFile(cfgFile)
    } else {
        home, err := homedir.Dir()
        if err != nil {
            fmt.Println(err)
            os.Exit(1)
        }
        viper.AddConfigPath(home)
        viper.SetConfigName("config_import")
    }
    viper.AutomaticEnv()
    viper.SetConfigType("toml")
    viper.SetEnvPrefix("EasySwap")
    replacer := strings.NewReplacer(".", "_")
    viper.SetEnvKeyReplacer(replacer)
    if err := viper.ReadInConfig(); err == nil {
        fmt.Println("Using config file:", viper.ConfigFileUsed())
    } else {
        panic(err)
    }
}
```

```go
// cmd/daemon.go
package cmd

import (
    "context"
    "fmt"
    "net/http"
    "os"
    "os/signal"
    "sync"
    "syscall"

    "github.com/ProjectsTask/EasySwapBase/logger/xzap"
    "github.com/spf13/cobra"
    "go.uber.org/zap"

    "github.com/ProjectsTask/EasySwapSync/service"
    "github.com/ProjectsTask/EasySwapSync/service/config"
)

var DaemonCmd = &cobra.Command{
    Use:   "daemon",
    Short: "sync easy swap order info.",
    Long:  "sync easy swap order info.",
    Run: func(cmd *cobra.Command, args []string) {
        wg := &sync.WaitGroup{}
        wg.Add(1)
        ctx := context.Background()
        ctx, cancel := context.WithCancel(ctx)

        onSyncExit := make(chan error, 1)

        go func() {
            defer wg.Done()

            cfg, err := config.UnmarshalCmdConfig()
            if err != nil {
                xzap.WithContext(ctx).Error("Failed to unmarshal config", zap.Error(err))
                onSyncExit <- err
                return
            }

            _, err = xzap.SetUp(*cfg.Log)
            if err != nil {
                xzap.WithContext(ctx).Error("Failed to set up logger", zap.Error(err))
                onSyncExit <- err
                return
            }

            xzap.WithContext(ctx).Info("sync server start", zap.Any("config", cfg))

            s, err := service.New(ctx, cfg)
            if err != nil {
                xzap.WithContext(ctx).Error("Failed to create sync server", zap.Error(err))
                onSyncExit <- err
                return
            }

            if err := s.Start(); err != nil {
                xzap.WithContext(ctx).Error("Failed to start sync server", zap.Error(err))
                onSyncExit <- err
                return
            }

            if cfg.Monitor.PprofEnable {
                http.ListenAndServe(fmt.Sprintf("0.0.0.0:%d", cfg.Monitor.PprofPort), nil)
            }
        }()

        onSignal := make(chan os.Signal)
        signal.Notify(onSignal, syscall.SIGINT, syscall.SIGTERM)
        select {
        case sig := <-onSignal:
            switch sig {
            case syscall.SIGHUP, syscall.SIGINT, syscall.SIGTERM:
                cancel()
                xzap.WithContext(ctx).Info("Exit by signal", zap.String("signal", sig.String()))
            }
        case err := <-onSyncExit:
            cancel()
            xzap.WithContext(ctx).Error("Exit by error", zap.Error(err))
        }
        wg.Wait()
    },
}

func init() {
    rootCmd.AddCommand(DaemonCmd)
}
```

#### 2.1.3 核心流程

1. **命令行解析流程**：
   - 用户执行命令行命令
   - Cobra框架解析命令和参数
   - 初始化配置文件
   - 加载环境变量
   - 执行相应的命令处理函数

2. **服务启动流程**：
   - 解析配置文件
   - 初始化日志系统
   - 创建服务实例
   - 启动服务
   - 启用监控（如果配置）

### 2.2 配置管理模块

#### 2.2.1 功能描述

配置管理模块负责加载和解析配置文件，支持TOML格式的配置文件和环境变量覆盖。该模块使用Viper框架实现，提供了统一的配置访问接口。

#### 2.2.2 代码结构

```go
// service/config/config.go
package config

import (
    "github.com/spf13/viper"
)

type Config struct {
    DB         gorm.Config         `mapstructure:"db"`
    Kv         struct {
        Redis []RedisConfig        `mapstructure:"redis"`
    }                              `mapstructure:"kv"`
    ChainCfg   ChainConfig         `mapstructure:"chain"`
    ProjectCfg ProjectConfig       `mapstructure:"project"`
    ContractCfg ContractConfig     `mapstructure:"contract"`
    AnkrCfg    AnkrConfig          `mapstructure:"ankr"`
    Log        *LogConfig          `mapstructure:"log"`
    Monitor    MonitorConfig       `mapstructure:"monitor"`
}

type gorm.Config struct {
    Host     string `mapstructure:"host"`
    Port     int    `mapstructure:"port"`
    User     string `mapstructure:"user"`
    Password string `mapstructure:"password"`
    Name     string `mapstructure:"name"`
    Type     string `mapstructure:"type"`
}

type RedisConfig struct {
    Host string `mapstructure:"host"`
    Type string `mapstructure:"type"`
    Pass string `mapstructure:"pass"`
}

type ChainConfig struct {
    ID   int64  `mapstructure:"id"`
    Name string `mapstructure:"name"`
}

type ProjectConfig struct {
    Name string `mapstructure:"name"`
}

type ContractConfig struct {
    DexAddress   string `mapstructure:"dex_address"`
    VaultAddress string `mapstructure:"vault_address"`
    EthAddress   string `mapstructure:"eth_address"`
}

type AnkrConfig struct {
    HttpsUrl string `mapstructure:"https_url"`
    ApiKey   string `mapstructure:"api_key"`
}

type LogConfig struct {
    Mode  string `mapstructure:"mode"`
    Path  string `mapstructure:"path"`
    Level string `mapstructure:"level"`
}

type MonitorConfig struct {
    PprofEnable bool `mapstructure:"pprof_enable"`
    PprofPort   int  `mapstructure:"pprof_port"`
}

// UnmarshalCmdConfig 解析配置文件
func UnmarshalCmdConfig() (*Config, error) {
    viper.SetConfigType("toml")
    viper.SetConfigName("config_import")
    viper.AddConfigPath("./config")
    viper.AutomaticEnv()
    viper.SetEnvPrefix("EasySwap")
    
    if err := viper.ReadInConfig(); err != nil {
        return nil, err
    }
    
    var cfg Config
    if err := viper.Unmarshal(&cfg); err != nil {
        return nil, err
    }
    
    return &cfg, nil
}
```

#### 2.2.3 核心功能

1. **配置文件解析**：支持TOML格式的配置文件
2. **环境变量支持**：支持通过环境变量覆盖配置文件
3. **配置结构定义**：定义了系统所有配置的结构
4. **配置验证**：验证配置的有效性

### 2.3 订单簿索引器模块

#### 2.3.1 功能描述

订单簿索引器模块是系统的核心模块，负责监听区块链上的订单事件，解析事件数据，并将数据同步到数据库。主要处理三种事件：LogMake（订单创建）、LogCancel（订单取消）和LogMatch（订单匹配）。

#### 2.3.2 代码结构

```go
// service/orderbookindexer/service.go
package orderbookindexer

import (
    "context"
    "encoding/hex"
    "fmt"
    "math/big"
    "strings"
    "time"

    "github.com/ProjectsTask/EasySwapBase/chain/chainclient"
    "github.com/ProjectsTask/EasySwapBase/chain/types"
    "github.com/ProjectsTask/EasySwapBase/logger/xzap"
    "github.com/ProjectsTask/EasySwapBase/ordermanager"
    "github.com/ProjectsTask/EasySwapBase/stores/gdb"
    "github.com/ProjectsTask/EasySwapBase/stores/gdb/orderbookmodel/base"
    "github.com/ProjectsTask/EasySwapBase/stores/gdb/orderbookmodel/multi"
    "github.com/ProjectsTask/EasySwapBase/stores/xkv"
    "github.com/ethereum/go-ethereum/accounts/abi"
    "github.com/ethereum/go-ethereum/common"
    "github.com/ethereum/go-ethereum/core/types"
    "github.com/pkg/errors"
    "github.com/shopspring/decimal"
    "github.com/zeromicro/go-zero/core/threading"
    "go.uber.org/zap"
    "gorm.io/gorm"
    "gorm.io/gorm/clause"

    "github.com/ProjectsTask/EasySwapSync/service/comm"
    "github.com/ProjectsTask/EasySwapSync/service/config"
)

const (
    EventIndexType   = 6
    SleepInterval    = 10 // in seconds
    SyncBlockPeriod  = 10
    LogMakeTopic     = "0xfc37f2ff950f95913eb7182357ba3c14df60ef354bc7d6ab1ba2815f249fffe6"
    LogCancelTopic   = "0x0ac8bb53fac566d7afc05d8b4df11d7690a7b27bdc40b54e4060f9b21fb849bd"
    LogMatchTopic    = "0xf629aecab94607bc43ce4aebd564bf6e61c7327226a797b002de724b9944b20e"
    FixForCollection = 0
    FixForItem       = 1
    List             = 0
    Bid              = 1

    HexPrefix   = "0x"
    ZeroAddress = "0x0000000000000000000000000000000000000000"
)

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

type Service struct {
    ctx          context.Context
    cfg          *config.Config
    db           *gorm.DB
    kv           *xkv.Store
    orderManager *ordermanager.OrderManager
    chainClient  chainclient.ChainClient
    chainId      int64
    chain        string
    parsedAbi    abi.ABI
}

var MultiChainMaxBlockDifference = map[string]uint64{
    "eth":        1,
    "optimism":   2,
    "starknet":   1,
    "arbitrum":   2,
    "base":       2,
    "zksync-era": 2,
}

func New(ctx context.Context, cfg *config.Config, db *gorm.DB, xkv *xkv.Store, chainClient chainclient.ChainClient, chainId int64, chain string, orderManager *ordermanager.OrderManager) *Service {
    parsedAbi, _ := abi.JSON(strings.NewReader(contractAbi))
    return &Service{
        ctx:          ctx,
        cfg:          cfg,
        db:           db,
        kv:           xkv,
        orderManager: orderManager,
        chainClient:  chainClient,
        chain:        chain,
        chainId:      chainId,
        parsedAbi:    parsedAbi,
    }
}

func (s *Service) Start() {
    threading.GoSafe(s.SyncOrderBookEventLoop)
    threading.GoSafe(s.UpKeepingCollectionFloorChangeLoop)
}
```

#### 2.3.3 核心方法

1. **SyncOrderBookEventLoop**：事件同步主循环

```go
func (s *Service) SyncOrderBookEventLoop() {
    var indexedStatus base.IndexedStatus
    if err := s.db.WithContext(s.ctx).Table(base.IndexedStatusTableName()).
        Where("chain_id = ? and index_type = ?", s.chainId, EventIndexType).
        First(&indexedStatus).Error; err != nil {
        if errors.Is(err, gorm.ErrRecordNotFound) {
            // 如果记录不存在，自动创建一条
            currentTime := time.Now().Unix()
            if err := s.db.WithContext(s.ctx).Table(base.IndexedStatusTableName()).
                Create(&map[string]interface{}{
                    "chain_id":           s.chainId,
                    "last_indexed_block": 4900000, // 使用配置的起始区块号
                    "last_indexed_time":  currentTime,
                    "index_type":         EventIndexType,
                    "create_time":        currentTime,
                    "update_time":        currentTime,
                }).Error; err != nil {
                xzap.WithContext(s.ctx).Error("failed on create listing index status",
                    zap.Error(err))
                return
            }
            // 重新查询创建的记录
            if err := s.db.WithContext(s.ctx).Table(base.IndexedStatusTableName()).
                Where("chain_id = ? and index_type = ?", s.chainId, EventIndexType).
                First(&indexedStatus).Error; err != nil {
                xzap.WithContext(s.ctx).Error("failed on get listing index status after creation",
                    zap.Error(err))
                return
            }
            xzap.WithContext(s.ctx).Info("created new listing index status",
                zap.Any("indexedStatus", indexedStatus))
        } else {
            xzap.WithContext(s.ctx).Error("failed on get listing index status",
                zap.Error(err))
            return
        }
    }

    lastSyncBlock := uint64(indexedStatus.LastIndexedBlock)
    for {
        select {
        case <-s.ctx.Done():
            xzap.WithContext(s.ctx).Info("SyncOrderBookEventLoop stopped due to context cancellation")
            return
        default:
        }

        currentBlockNum, err := s.chainClient.BlockNumber()
        if err != nil {
            xzap.WithContext(s.ctx).Error("failed on get current block number", zap.Error(err))
            time.Sleep(SleepInterval * time.Second)
            continue
        }

        if lastSyncBlock > currentBlockNum-MultiChainMaxBlockDifference[s.chain] {
            time.Sleep(SleepInterval * time.Second)
            continue
        }

        startBlock := lastSyncBlock
        endBlock := startBlock + SyncBlockPeriod
        if endBlock > currentBlockNum-MultiChainMaxBlockDifference[s.chain] {
            endBlock = currentBlockNum - MultiChainMaxBlockDifference[s.chain]
        }

        query := types.FilterQuery{
            FromBlock: new(big.Int).SetUint64(startBlock),
            ToBlock:   new(big.Int).SetUint64(endBlock),
            Addresses: []string{s.cfg.ContractCfg.DexAddress},
        }

        logs, err := s.chainClient.FilterLogs(s.ctx, query)
        if err != nil {
            xzap.WithContext(s.ctx).Error("failed on get log", zap.Error(err))
            time.Sleep(SleepInterval * time.Second)
            continue
        }

        for _, log := range logs {
            ethLog := log.(ethereumTypes.Log)
            switch ethLog.Topics[0].String() {
            case LogMakeTopic:
                s.handleMakeEvent(ethLog)
            case LogCancelTopic:
                s.handleCancelEvent(ethLog)
            case LogMatchTopic:
                s.handleMatchEvent(ethLog)
            default:
            }
        }

        lastSyncBlock = endBlock + 1
        if err := s.db.WithContext(s.ctx).Table(base.IndexedStatusTableName()).
            Where("chain_id = ? and index_type = ?", s.chainId, EventIndexType).
            Update("last_indexed_block", lastSyncBlock).Error; err != nil {
            xzap.WithContext(s.ctx).Error("failed on update orderbook event sync block number",
                zap.Error(err))
            return
        }

        xzap.WithContext(s.ctx).Info("sync orderbook event ...",
            zap.Uint64("start_block", startBlock),
            zap.Uint64("end_block", endBlock))
    }
}
```

2. **handleMakeEvent**：处理订单创建事件

```go
func (s *Service) handleMakeEvent(log ethereumTypes.Log) {
    var event struct {
        OrderKey [32]byte
        Nft      struct {
            TokenId        *big.Int
            CollectionAddr common.Address
            Amount         *big.Int
        }
        Price  *big.Int
        Expiry uint64
        Salt   uint64
    }

    // 解析事件数据
    err := s.parsedAbi.UnpackIntoInterface(&event, "LogMake", log.Data)
    if err != nil {
        xzap.WithContext(s.ctx).Error("Error unpacking LogMake event:", zap.Error(err))
        return
    }
    
    // 提取索引字段
    side := uint8(new(big.Int).SetBytes(log.Topics[1].Bytes()).Uint64())
    saleKind := uint8(new(big.Int).SetBytes(log.Topics[2].Bytes()).Uint64())
    maker := common.BytesToAddress(log.Topics[3].Bytes())

    var orderType int64
    if side == Bid {
        if saleKind == FixForCollection {
            orderType = multi.CollectionBidOrder
        } else {
            orderType = multi.ItemBidOrder
        }
    } else {
        orderType = multi.ListingOrder
    }
    
    // 创建订单记录
    newOrder := multi.Order{
        CollectionAddress: event.Nft.CollectionAddr.String(),
        MarketplaceId:     multi.MarketOrderBook,
        TokenId:           event.Nft.TokenId.String(),
        OrderID:           HexPrefix + hex.EncodeToString(event.OrderKey[:]),
        OrderStatus:       multi.OrderStatusActive,
        EventTime:         time.Now().Unix(),
        ExpireTime:        int64(event.Expiry),
        CurrencyAddress:   s.cfg.ContractCfg.EthAddress,
        Price:             decimal.NewFromBigInt(event.Price, 0),
        Maker:             maker.String(),
        Taker:             ZeroAddress,
        QuantityRemaining: event.Nft.Amount.Int64(),
        Size:              event.Nft.Amount.Int64(),
        OrderType:         orderType,
        Salt:              int64(event.Salt),
    }
    
    // 保存订单记录
    if err := s.db.WithContext(s.ctx).Table(multi.OrderTableName(s.chain)).Clauses(clause.OnConflict{
        DoNothing: true,
    }).Create(&newOrder).Error; err != nil {
        xzap.WithContext(s.ctx).Error("failed on create order",
            zap.Error(err))
    }
    
    // 获取区块时间
    blockTime, err := s.chainClient.BlockTimeByNumber(s.ctx, big.NewInt(int64(log.BlockNumber)))
    if err != nil {
        xzap.WithContext(s.ctx).Error("failed to get block time", zap.Error(err))
        return
    }
    
    // 创建活动记录
    var activityType int
    if side == Bid {
        if saleKind == FixForCollection {
            activityType = multi.CollectionBid
        } else {
            activityType = multi.ItemBid
        }
    } else {
        activityType = multi.Listing
    }
    newActivity := multi.Activity{
        ActivityType:      activityType,
        Maker:             maker.String(),
        Taker:             ZeroAddress,
        MarketplaceID:     multi.MarketOrderBook,
        CollectionAddress: event.Nft.CollectionAddr.String(),
        TokenId:           event.Nft.TokenId.String(),
        CurrencyAddress:   s.cfg.ContractCfg.EthAddress,
        Price:             decimal.NewFromBigInt(event.Price, 0),
        BlockNumber:       int64(log.BlockNumber),
        TxHash:            log.TxHash.String(),
        EventTime:         int64(blockTime),
    }
    
    // 保存活动记录
    if err := s.db.WithContext(s.ctx).Table(multi.ActivityTableName(s.chain)).Clauses(clause.OnConflict{
        DoNothing: true,
    }).Create(&newActivity).Error; err != nil {
        xzap.WithContext(s.ctx).Warn("failed on create activity",
            zap.Error(err))
    }

    // 将订单添加到订单管理队列
    if err := s.orderManager.AddToOrderManagerQueue(&multi.Order{
        ExpireTime:        newOrder.ExpireTime,
        OrderID:           newOrder.OrderID,
        CollectionAddress: newOrder.CollectionAddress,
        TokenId:           newOrder.TokenId,
        Price:             newOrder.Price,
        Maker:             newOrder.Maker,
    }); err != nil {
        xzap.WithContext(s.ctx).Error("failed on add order to manager queue",
            zap.Error(err),
            zap.String("order_id", newOrder.OrderID))
    }
}
```

3. **handleCancelEvent**：处理订单取消事件

```go
func (s *Service) handleCancelEvent(log ethereumTypes.Log) {
    orderId := HexPrefix + hex.EncodeToString(log.Topics[1].Bytes())
    
    // 更新订单状态
    if err := s.db.WithContext(s.ctx).Table(multi.OrderTableName(s.chain)).
        Where("order_id = ?", orderId).
        Update("order_status", multi.OrderStatusCancelled).Error; err != nil {
        xzap.WithContext(s.ctx).Error("failed on update order status",
            zap.String("order_id", orderId))
        return
    }

    // 查询订单信息
    var cancelOrder multi.Order
    if err := s.db.WithContext(s.ctx).Table(multi.OrderTableName(s.chain)).
        Where("order_id = ?", orderId).
        First(&cancelOrder).Error; err != nil {
        xzap.WithContext(s.ctx).Error("failed on get cancel order",
            zap.Error(err))
        return
    }

    // 获取区块时间
    blockTime, err := s.chainClient.BlockTimeByNumber(s.ctx, big.NewInt(int64(log.BlockNumber)))
    if err != nil {
        xzap.WithContext(s.ctx).Error("failed to get block time", zap.Error(err))
        return
    }
    
    // 创建活动记录
    var activityType int
    if cancelOrder.OrderType == multi.ListingOrder {
        activityType = multi.CancelListing
    } else if cancelOrder.OrderType == multi.CollectionBidOrder {
        activityType = multi.CancelCollectionBid
    } else {
        activityType = multi.CancelItemBid
    }
    newActivity := multi.Activity{
        ActivityType:      activityType,
        Maker:             cancelOrder.Maker,
        Taker:             ZeroAddress,
        MarketplaceID:     multi.MarketOrderBook,
        CollectionAddress: cancelOrder.CollectionAddress,
        TokenId:           cancelOrder.TokenId,
        CurrencyAddress:   s.cfg.ContractCfg.EthAddress,
        Price:             cancelOrder.Price,
        BlockNumber:       int64(log.BlockNumber),
        TxHash:            log.TxHash.String(),
        EventTime:         int64(blockTime),
    }
    
    // 保存活动记录
    if err := s.db.WithContext(s.ctx).Table(multi.ActivityTableName(s.chain)).Clauses(clause.OnConflict{
        DoNothing: true,
    }).Create(&newActivity).Error; err != nil {
        xzap.WithContext(s.ctx).Warn("failed on create activity",
            zap.Error(err))
    }

    // 触发价格更新事件
    if err := ordermanager.AddUpdatePriceEvent(s.kv, &ordermanager.TradeEvent{
        OrderId:        cancelOrder.OrderID,
        CollectionAddr: cancelOrder.CollectionAddress,
        TokenID:        cancelOrder.TokenId,
        EventType:      ordermanager.Cancel,
    }, s.chain); err != nil {
        xzap.WithContext(s.ctx).Error("failed on add update price event",
            zap.Error(err),
            zap.String("type", "cancel"),
            zap.String("order_id", cancelOrder.OrderID))
    }
}
```

4. **handleMatchEvent**：处理订单匹配事件

```go
func (s *Service) handleMatchEvent(log ethereumTypes.Log) {
    var event struct {
        MakeOrder Order
        TakeOrder Order
        FillPrice *big.Int
    }

    // 解析事件数据
    err := s.parsedAbi.UnpackIntoInterface(&event, "LogMatch", log.Data)
    if err != nil {
        xzap.WithContext(s.ctx).Error("Error unpacking LogMatch event:", zap.Error(err))
        return
    }

    // 提取订单ID
    makeOrderId := HexPrefix + hex.EncodeToString(log.Topics[1].Bytes())
    takeOrderId := HexPrefix + hex.EncodeToString(log.Topics[2].Bytes())
    
    var owner string
    var collection string
    var tokenId string
    var from string
    var to string
    var sellOrderId string
    var buyOrder multi.Order
    
    // 根据订单方向处理
    if event.MakeOrder.Side == Bid {
        // 买单，由卖方发起交易撮合
        owner = strings.ToLower(event.MakeOrder.Maker.String())
        collection = event.TakeOrder.Nft.CollectionAddr.String()
        tokenId = event.TakeOrder.Nft.TokenId.String()
        from = event.TakeOrder.Maker.String()
        to = event.MakeOrder.Maker.String()
        sellOrderId = takeOrderId

        // 更新卖方订单状态
        if err := s.db.WithContext(s.ctx).Table(multi.OrderTableName(s.chain)).
            Where("order_id = ?", takeOrderId).
            Updates(map[string]interface{}{
                "order_status":       multi.OrderStatusFilled,
                "quantity_remaining": 0,
                "taker":              to,
            }).Error; err != nil {
            xzap.WithContext(s.ctx).Error("failed on update order status",
                zap.String("order_id", takeOrderId))
            return
        }

        // 查询买方订单信息
        if err := s.db.WithContext(s.ctx).Table(multi.OrderTableName(s.chain)).
            Where("order_id = ?", makeOrderId).
            First(&buyOrder).Error; err != nil {
            xzap.WithContext(s.ctx).Error("failed on get buy order",
                zap.Error(err))
            return
        }
        
        // 更新买方订单数量
        if buyOrder.QuantityRemaining > 1 {
            if err := s.db.WithContext(s.ctx).Table(multi.OrderTableName(s.chain)).
                Where("order_id = ?", makeOrderId).
                Update("quantity_remaining", buyOrder.QuantityRemaining-1).Error; err != nil {
                xzap.WithContext(s.ctx).Error("failed on update order quantity_remaining",
                    zap.String("order_id", makeOrderId))
                return
            }
        } else {
            if err := s.db.WithContext(s.ctx).Table(multi.OrderTableName(s.chain)).
                Where("order_id = ?", makeOrderId).
                Updates(map[string]interface{}{
                    "order_status":       multi.OrderStatusFilled,
                    "quantity_remaining": 0,
                }).Error; err != nil {
                xzap.WithContext(s.ctx).Error("failed on update order status",
                    zap.String("order_id", makeOrderId))
                return
            }
        }
    } else {
        // 卖单，由买方发起交易撮合
        owner = strings.ToLower(event.TakeOrder.Maker.String())
        collection = event.MakeOrder.Nft.CollectionAddr.String()
        tokenId = event.MakeOrder.Nft.TokenId.String()
        from = event.MakeOrder.Maker.String()
        to = event.TakeOrder.Maker.String()
        sellOrderId = makeOrderId

        // 更新卖方订单状态
        if err := s.db.WithContext(s.ctx).Table(multi.OrderTableName(s.chain)).
            Where("order_id = ?", makeOrderId).
            Updates(map[string]interface{}{
                "order_status":       multi.OrderStatusFilled,
                "quantity_remaining": 0,
                "taker":              to,
            }).Error; err != nil {
            xzap.WithContext(s.ctx).Error("failed on update order status",
                zap.String("order_id", makeOrderId))
            return
        }

        // 查询买方订单信息
        if err := s.db.WithContext(s.ctx).Table(multi.OrderTableName(s.chain)).
            Where("order_id = ?", takeOrderId).
            First(&buyOrder).Error; err != nil {
            xzap.WithContext(s.ctx).Error("failed on get buy order",
                zap.Error(err))
            return
        }
        
        // 更新买方订单数量
        if buyOrder.QuantityRemaining > 1 {
            if err := s.db.WithContext(s.ctx).Table(multi.OrderTableName(s.chain)).
                Where("order_id = ?", takeOrderId).
                Update("quantity_remaining", buyOrder.QuantityRemaining-1).Error; err != nil {
                xzap.WithContext(s.ctx).Error("failed on update order quantity_remaining",
                    zap.String("order_id", takeOrderId))
                return
            }
        } else {
            if err := s.db.WithContext(s.ctx).Table(multi.OrderTableName(s.chain)).
                Where("order_id = ?", takeOrderId).
                Updates(map[string]interface{}{
                    "order_status":       multi.OrderStatusFilled,
                    "quantity_remaining": 0,
                }).Error; err != nil {
                xzap.WithContext(s.ctx).Error("failed on update order status",
                    zap.String("order_id", takeOrderId))
                return
            }
        }
    }

    // 获取区块时间
    blockTime, err := s.chainClient.BlockTimeByNumber(s.ctx, big.NewInt(int64(log.BlockNumber)))
    if err != nil {
        xzap.WithContext(s.ctx).Error("failed to get block time", zap.Error(err))
        return
    }
    
    // 创建活动记录
    newActivity := multi.Activity{
        ActivityType:      multi.Sale,
        Maker:             event.MakeOrder.Maker.String(),
        Taker:             event.TakeOrder.Maker.String(),
        MarketplaceID:     multi.MarketOrderBook,
        CollectionAddress: collection,
        TokenId:           tokenId,
        CurrencyAddress:   s.cfg.ContractCfg.EthAddress,
        Price:             decimal.NewFromBigInt(event.FillPrice, 0),
        BlockNumber:       int64(log.BlockNumber),
        TxHash:            log.TxHash.String(),
        EventTime:         int64(blockTime),
    }
    
    // 保存活动记录
    if err := s.db.WithContext(s.ctx).Table(multi.ActivityTableName(s.chain)).Clauses(clause.OnConflict{
        DoNothing: true,
    }).Create(&newActivity).Error; err != nil {
        xzap.WithContext(s.ctx).Warn("failed on create activity",
            zap.Error(err))
    }

    // 更新NFT所有者
    if err := s.db.WithContext(s.ctx).Table(multi.ItemTableName(s.chain)).
        Where("collection_address = ? and token_id = ?", strings.ToLower(collection), tokenId).
        Update("owner", owner).Error; err != nil {
        xzap.WithContext(s.ctx).Error("failed to update item owner",
            zap.Error(err))
        return
    }

    // 触发价格更新事件
    if err := ordermanager.AddUpdatePriceEvent(s.kv, &ordermanager.TradeEvent{
        OrderId:        sellOrderId,
        CollectionAddr: collection,
        EventType:      ordermanager.Buy,
        TokenID:        tokenId,
        From:           from,
        To:             to,
    }, s.chain); err != nil {
        xzap.WithContext(s.ctx).Error("failed on add update price event",
            zap.Error(err),
            zap.String("type", "sale"),
            zap.String("order_id", sellOrderId))
    }
}
```

### 2.4 集合过滤器模块

#### 2.4.1 功能描述

集合过滤器模块负责过滤需要同步的NFT集合，根据配置的链名称和项目名称从数据库中获取需要同步的集合列表。

#### 2.4.2 代码结构

```go
// service/collectionfilter/filter.go
package collectionfilter

import (
    "context"
    "strings"

    "github.com/ProjectsTask/EasySwapBase/stores/gdb"
    "github.com/pkg/errors"
    "gorm.io/gorm"
)

type Filter struct {
    ctx           context.Context
    db            *gorm.DB
    chainName     string
    projectName   string
    collections   map[string]bool
}

func New(ctx context.Context, db *gorm.DB, chainName, projectName string) *Filter {
    return &Filter{
        ctx:         ctx,
        db:          db,
        chainName:   chainName,
        projectName: projectName,
        collections: make(map[string]bool),
    }
}

// PreloadCollections 预加载集合列表
func (f *Filter) PreloadCollections() error {
    // 从数据库获取需要同步的集合列表
    var collections []struct {
        Address string `json:"collection_address"`
    }
    
    // 查询全局集合表
    if err := f.db.WithContext(f.ctx).Table(gdb.GetGlobalCollectionTableName()).
        Select("collection_address").
        Where("chain_name = ? and project_name = ?", f.chainName, f.projectName).
        Scan(&collections).Error; err != nil {
        return errors.Wrap(err, "failed on get global collections")
    }
    
    // 转换为小写并存储到map中
    for _, collection := range collections {
        f.collections[strings.ToLower(collection.Address)] = true
    }
    
    return nil
}

// NeedSync 检查集合是否需要同步
func (f *Filter) NeedSync(collectionAddress string) bool {
    // 检查集合是否在需要同步的列表中
    return f.collections[strings.ToLower(collectionAddress)]
}
```

### 2.5 订单管理器模块

#### 2.5.1 功能描述

订单管理器模块负责管理订单的生命周期，包括过期订单处理、价格更新和订单状态管理。该模块依赖EasySwapBase项目的ordermanager包实现。

#### 2.5.2 核心接口

```go
// ordermanager/order_manager.go
package ordermanager

type TradeEvent struct {
    OrderId        string
    CollectionAddr string
    TokenID        string
    From           string
    To             string
    EventType      int
}

type OrderManager struct {
    ctx         context.Context
    db          *gorm.DB
    kvStore     *xkv.Store
    chainName   string
    projectName string
    queue       *Queue
}

func New(ctx context.Context, db *gorm.DB, kvStore *xkv.Store, chainName, projectName string) *OrderManager {
    return &OrderManager{
        ctx:         ctx,
        db:          db,
        kvStore:     kvStore,
        chainName:   chainName,
        projectName: projectName,
        queue:       NewQueue(),
    }
}

func (om *OrderManager) Start() {
    threading.GoSafe(om.ExpiredOrderCheckLoop)
}

func (om *OrderManager) AddToOrderManagerQueue(order *multi.Order) error {
    // 将订单添加到队列
    return om.queue.Push(order)
}

func (om *OrderManager) ExpiredOrderCheckLoop() {
    // 定期检查过期订单
    ticker := time.NewTicker(time.Minute)
    defer ticker.Stop()
    
    for {
        select {
        case <-om.ctx.Done():
            return
        case <-ticker.C:
            // 处理过期订单
            om.processExpiredOrders()
        }
    }
}

func (om *OrderManager) processExpiredOrders() {
    // 查询过期订单
    var expiredOrders []multi.Order
    currentTime := time.Now().Unix()
    
    if err := om.db.WithContext(om.ctx).Table(multi.OrderTableName(om.chainName)).
        Where("order_status = ? and expire_time < ?", multi.OrderStatusActive, currentTime).
        Find(&expiredOrders).Error; err != nil {
        xzap.WithContext(om.ctx).Error("failed on get expired orders", zap.Error(err))
        return
    }
    
    // 更新过期订单状态
    for _, order := range expiredOrders {
        if err := om.db.WithContext(om.ctx).Table(multi.OrderTableName(om.chainName)).
            Where("order_id = ?", order.OrderID).
            Update("order_status", multi.OrderStatusExpired).Error; err != nil {
            xzap.WithContext(om.ctx).Error("failed on update expired order status",
                zap.Error(err), zap.String("order_id", order.OrderID))
            continue
        }
        
        // 创建活动记录
        var activityType int
        if order.OrderType == multi.ListingOrder {
            activityType = multi.CancelListing
        } else if order.OrderType == multi.CollectionBidOrder {
            activityType = multi.CancelCollectionBid
        } else {
            activityType = multi.CancelItemBid
        }
        
        newActivity := multi.Activity{
            ActivityType:      activityType,
            Maker:             order.Maker,
            Taker:             ZeroAddress,
            MarketplaceID:     multi.MarketOrderBook,
            CollectionAddress: order.CollectionAddress,
            TokenId:           order.TokenId,
            CurrencyAddress:   order.CurrencyAddress,
            Price:             order.Price,
            EventTime:         time.Now().Unix(),
        }
        
        if err := om.db.WithContext(om.ctx).Table(multi.ActivityTableName(om.chainName)).Clauses(clause.OnConflict{
            DoNothing: true,
        }).Create(&newActivity).Error; err != nil {
            xzap.WithContext(om.ctx).Warn("failed on create activity for expired order",
                zap.Error(err), zap.String("order_id", order.OrderID))
        }
        
        // 触发价格更新事件
        if err := AddUpdatePriceEvent(om.kvStore, &TradeEvent{
            OrderId:        order.OrderID,
            CollectionAddr: order.CollectionAddress,
            TokenID:        order.TokenId,
            EventType:      Cancel,
        }, om.chainName); err != nil {
            xzap.WithContext(om.ctx).Error("failed on add update price event for expired order",
                zap.Error(err), zap.String("order_id", order.OrderID))
        }
    }
}
```

## 3. 数据库详细设计

### 3.1 核心表结构

#### 3.1.1 订单表（order）

```sql
CREATE TABLE `order` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `order_id` varchar(66) NOT NULL COMMENT '区块链订单ID',
  `collection_address` varchar(42) NOT NULL COMMENT 'NFT集合地址',
  `token_id` varchar(255) NOT NULL COMMENT 'NFT Token ID',
  `order_type` int NOT NULL COMMENT '订单类型：0-挂牌订单，1-项目买单，2-集合买单',
  `order_status` int NOT NULL COMMENT '订单状态：0-活跃，1-已成交，2-已取消，3-已过期',
  `marketplace_id` int NOT NULL COMMENT '市场ID：0-订单簿',
  `price` decimal(30,18) NOT NULL COMMENT '订单价格',
  `currency_address` varchar(42) NOT NULL COMMENT '货币地址',
  `maker` varchar(42) NOT NULL COMMENT '订单创建者',
  `taker` varchar(42) DEFAULT NULL COMMENT '订单接受者',
  `size` int NOT NULL COMMENT '订单大小',
  `quantity_remaining` int NOT NULL COMMENT '剩余数量',
  `event_time` bigint NOT NULL COMMENT '事件时间',
  `expire_time` bigint NOT NULL COMMENT '过期时间',
  `salt` bigint NOT NULL COMMENT '盐值',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `idx_order_id` (`order_id`),
  KEY `idx_collection_token` (`collection_address`,`token_id`),
  KEY `idx_maker` (`maker`),
  KEY `idx_order_status` (`order_status`),
  KEY `idx_expire_time` (`expire_time`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='订单表';
```

#### 3.1.2 活动表（activity）

```sql
CREATE TABLE `activity` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `activity_type` int NOT NULL COMMENT '活动类型：0-挂牌，1-项目买单，2-集合买单，3-成交，4-取消挂牌，5-取消项目买单，6-取消集合买单',
  `maker` varchar(42) NOT NULL COMMENT '活动发起者',
  `taker` varchar(42) DEFAULT NULL COMMENT '活动接受者',
  `marketplace_id` int NOT NULL COMMENT '市场ID：0-订单簿',
  `collection_address` varchar(42) NOT NULL COMMENT 'NFT集合地址',
  `token_id` varchar(255) NOT NULL COMMENT 'NFT Token ID',
  `currency_address` varchar(42) NOT NULL COMMENT '货币地址',
  `price` decimal(30,18) NOT NULL COMMENT '活动价格',
  `block_number` bigint NOT NULL COMMENT '区块号',
  `tx_hash` varchar(66) NOT NULL COMMENT '交易哈希',
  `event_time` bigint NOT NULL COMMENT '事件时间',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `idx_tx_hash` (`tx_hash`),
  KEY `idx_collection_token` (`collection_address`,`token_id`),
  KEY `idx_activity_type` (`activity_type`),
  KEY `idx_event_time` (`event_time`),
  KEY `idx_maker` (`maker`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='活动表';
```

#### 3.1.3 NFT项目表（item）

```sql
CREATE TABLE `item` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `collection_address` varchar(42) NOT NULL COMMENT 'NFT集合地址',
  `token_id` varchar(255) NOT NULL COMMENT 'NFT Token ID',
  `owner` varchar(42) NOT NULL COMMENT '所有者地址',
  `create_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  `update_time` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `idx_collection_token` (`collection_address`,`token_id`),
  KEY `idx_owner` (`owner`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='NFT项目表';
```

#### 3.1.4 集合地板价表（collection_floor_price）

```sql
CREATE TABLE `collection_floor_price` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `collection_address` varchar(42) NOT NULL COMMENT 'NFT集合地址',
  `price` decimal(30,18) NOT NULL COMMENT '地板价',
  `event_time` bigint NOT NULL COMMENT '事件时间',
  `create_time` bigint NOT NULL COMMENT '创建时间戳',
  `update_time` bigint NOT NULL COMMENT '更新时间戳',
  PRIMARY KEY (`id`),
  UNIQUE KEY `idx_collection` (`collection_address`),
  KEY `idx_event_time` (`event_time`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='集合地板价表';
```

#### 3.1.5 索引状态表（indexed_status）

```sql
CREATE TABLE `indexed_status` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `chain_id` int NOT NULL COMMENT '链ID',
  `index_type` int NOT NULL COMMENT '索引类型',
  `last_indexed_block` bigint NOT NULL COMMENT '最后索引的区块号',
  `last_indexed_time` bigint NOT NULL COMMENT '最后索引的时间',
  `create_time` bigint NOT NULL COMMENT '创建时间',
  `update_time` bigint NOT NULL COMMENT '更新时间',
  PRIMARY KEY (`id`),
  UNIQUE KEY `idx_chain_type` (`chain_id`,`index_type`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci COMMENT='索引状态表';
```

## 4. 接口详细设计

### 4.1 链客户端接口

```go
// chain/chainclient/service.go
package chainclient

import (
    "context"
    "math/big"

    "github.com/ethereum/go-ethereum"
    "github.com/ProjectsTask/EasySwapBase/chain/types"
)

type ChainClient interface {
    // FilterLogs 过滤区块链日志
    FilterLogs(ctx context.Context, q types.FilterQuery) ([]interface{}, error)
    
    // BlockTimeByNumber 获取区块时间
    BlockTimeByNumber(context.Context, *big.Int) (uint64, error)
    
    // Client 获取客户端实例
    Client() interface{}
    
    // CallContract 调用合约
    CallContract(ctx context.Context, msg ethereum.CallMsg, blockNumber *big.Int) ([]byte, error)
    
    // CallContractByChain 按链调用合约
    CallContractByChain(ctx context.Context, param types.CallParam) (interface{}, error)
    
    // BlockNumber 获取当前区块高度
    BlockNumber() (uint64, error)
    
    // BlockWithTxs 获取包含交易的区块
    BlockWithTxs(ctx context.Context, blockNumber uint64) (interface{}, error)
}
```

### 4.2 订单管理器接口

```go
// ordermanager/service.go
package ordermanager

import (
    "context"

    "github.com/ProjectsTask/EasySwapBase/stores/gdb/orderbookmodel/multi"
    "github.com/ProjectsTask/EasySwapBase/stores/xkv"
    "gorm.io/gorm"
)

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

func (om *OrderManager) processExpiredOrders()
```

## 5. 算法详细设计

### 5.1 事件同步算法

#### 5.1.1 功能描述

事件同步算法负责从区块链获取订单事件，并将事件数据同步到数据库。该算法采用轮询机制，定期检查区块链上的新区块，并处理其中的事件。

#### 5.1.2 算法流程

1. **初始化**：
   - 从数据库获取上次同步的区块高度
   - 如果没有记录，创建一条初始记录

2. **轮询循环**：
   - 获取当前区块高度
   - 如果上次同步的区块高度接近当前区块高度，等待一段时间后继续轮询
   - 计算本次同步的起始区块和结束区块
   - 构建日志过滤器，过滤指定区块范围和合约地址的日志
   - 获取区块链日志
   - 遍历处理每条日志
   - 更新上次同步的区块高度

3. **事件处理**：
   - 根据事件类型（LogMake、LogCancel、LogMatch）调用相应的处理函数
   - 解析事件数据
   - 更新数据库中的订单状态和活动记录
   - 触发相关的业务逻辑

#### 5.1.3 时间复杂度

- 轮询循环：O(1)
- 事件处理：O(n)，其中n是每个区块中的事件数量

#### 5.1.4 空间复杂度

- O(n)，其中n是同时处理的事件数量

### 5.2 集合地板价计算算法

#### 5.2.1 功能描述

集合地板价计算算法负责计算每个NFT集合的最低挂牌价格，并定期更新数据库中的地板价记录。

#### 5.2.2 算法流程

1. **初始化**：
   - 设置定时任务，定期执行地板价计算

2. **计算流程**：
   - 查询所有活跃的挂牌订单
   - 按集合分组，计算每组的最低价格
   - 将计算结果存储到数据库
   - 定期清理过期的地板价记录

#### 5.2.3 时间复杂度

- O(n log n)，其中n是所有活跃的挂牌订单数量

#### 5.2.4 空间复杂度

- O(m)，其中m是NFT集合的数量

## 6. 代码结构设计

### 6.1 目录结构

```
EasySwapSync/
├── cmd/                    # 命令行接口
│   ├── root.go            # 根命令
│   └── daemon.go          # 守护进程命令
├── config/                 # 配置文件
│   └── config_import.toml.template # 配置模板
├── db/                     # 数据库相关
│   └── migrations/         # 数据库迁移文件
│       ├── 01_create.sql  # 创建表结构
│       └── initial_data.sql # 初始数据
├── model/                  # 数据模型
│   └── model.go           # 数据库连接管理
├── service/                # 业务逻辑
│   ├── collectionfilter/   # 集合过滤器
│   │   └── filter.go      # 过滤逻辑
│   ├── comm/               # 公共组件
│   │   └── types.go       # 公共类型
│   ├── config/             # 配置管理
│   │   └── config.go      # 配置解析
│   └── orderbookindexer/   # 订单簿索引器
│       └── service.go     # 核心逻辑
├── .gitignore             # Git忽略文件
├── Makefile               # 构建脚本
├── README.md              # 项目说明
├── docker-compose-arm64.yml # Docker配置
├── go.mod                 # Go模块文件
├── go.sum                 # Go依赖校验
└── main.go                # 项目入口
```

### 6.2 命名规范

1. **包名**：使用小写字母，单词之间用下划线分隔
2. **类型名**：使用驼峰命名法，首字母大写
3. **函数名**：使用驼峰命名法，首字母小写
4. **变量名**：使用驼峰命名法，首字母小写
5. **常量名**：使用大写字母，单词之间用下划线分隔
6. **文件名**：使用小写字母，单词之间用下划线分隔

### 6.3 代码风格

1. **缩进**：使用4个空格
2. **括号**：左括号与函数名在同一行，右括号单独一行
3. **行长度**：每行不超过120个字符
4. **注释**：使用GoDoc风格的注释
5. **导入顺序**：标准库、第三方库、本地库

## 7. 测试设计

### 7.1 测试策略

1. **单元测试**：测试单个函数和方法的功能
2. **集成测试**：测试模块之间的交互
3. **端到端测试**：测试整个系统的功能
4. **性能测试**：测试系统的性能和稳定性

### 7.2 测试用例

#### 7.2.1 订单创建事件测试

| 测试用例 | 输入 | 预期输出 |
|----------|------|----------|
| 正常创建订单 | 有效的LogMake事件 | 订单记录和活动记录被创建 |
| 无效事件数据 | 无效的LogMake事件 | 事件被忽略，记录错误日志 |

#### 7.2.2 订单取消事件测试

| 测试用例 | 输入 | 预期输出 |
|----------|------|----------|
| 正常取消订单 | 有效的LogCancel事件 | 订单状态更新为已取消，创建活动记录 |
| 取消不存在的订单 | 无效的订单ID | 忽略事件，记录错误日志 |

#### 7.2.3 订单匹配事件测试

| 测试用例 | 输入 | 预期输出 |
|----------|------|----------|
| 正常匹配订单 | 有效的LogMatch事件 | 订单状态更新为已成交，创建活动记录，更新NFT所有者 |
| 匹配不存在的订单 | 无效的订单ID | 忽略事件，记录错误日志 |

## 8. 部署设计

### 8.1 部署环境

| 组件 | 版本 | 配置 |
|------|------|------|
| Go | 1.21 | 建议2核4G以上 |
| MySQL | 8.0 | 建议4核8G以上 |
| Redis | 6.0 | 建议2核4G以上 |
| 操作系统 | Linux | Ubuntu 20.04或CentOS 7 |

### 8.2 部署步骤

1. **环境准备**：
   - 安装Go 1.21
   - 安装MySQL 8.0
   - 安装Redis 6.0

2. **代码部署**：
   - 克隆代码仓库
   - 安装依赖
   - 编译代码

3. **数据库部署**：
   - 创建数据库
   - 执行数据库迁移
   - 插入初始数据

4. **配置部署**：
   - 复制配置模板
   - 修改配置文件
   - 设置环境变量

5. **服务部署**：
   - 使用systemd管理服务
   - 配置服务启动脚本
   - 启动服务

### 8.3 监控与维护

1. **日志监控**：
   - 配置日志轮转
   - 监控日志文件
   - 设置日志告警

2. **性能监控**：
   - 监控系统资源使用
   - 监控数据库性能
   - 监控Redis性能

3. **服务监控**：
   - 监控服务状态
   - 设置服务自动恢复
   - 配置服务告警

---

**文档生成日期**：2026-01-15
**项目版本**：v1.0.0
**文档作者**：AI助手