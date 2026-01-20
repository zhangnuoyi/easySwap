// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {ContextUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/ContextUpgradeable.sol";
import {EIP712Upgradeable} from "@openzeppelin/contracts-upgradeable/utils/cryptography/EIP712Upgradeable.sol";

import {Price} from "./libraries/RedBlackTreeLibrary.sol";
import {LibOrder, OrderKey} from "./libraries/LibOrder.sol";

/**
 * @title OrderValidator
 * @notice 验证订单参数的有效性
 */
abstract contract OrderValidator is
    Initializable,
    ContextUpgradeable,
    EIP712Upgradeable
{
    // EIP-1271 魔术值
    bytes4 private constant EIP_1271_MAGIC_VALUE = 0x1626ba7e;

    // 取消标记
    uint256 private constant CANCELLED = type(uint256).max;

    // 记录订单填充状态，键是订单哈希，值是填充数量
    // 值为CANCELLED表示订单已取消
    mapping(OrderKey => uint256) public filledAmount;

    /**
     * @dev 初始化函数
     * @param EIP712Name EIP712名称
     * @param EIP712Version EIP712版本
     */
    function __OrderValidator_init(
        string memory EIP712Name,
        string memory EIP712Version
    ) internal onlyInitializing {
        __Context_init();
        __EIP712_init(EIP712Name, EIP712Version);
        __OrderValidator_init_unchained();
    }

    /**
     * @dev 初始化函数（无链式调用）
     */
    function __OrderValidator_init_unchained() internal onlyInitializing {}

    /**
     * @dev 验证订单参数
     * @param order 要验证的订单
     * @param isSkipExpiry 是否跳过过期检查
     */
    function _validateOrder(
        LibOrder.Order memory order,
        bool isSkipExpiry
    ) internal view {
        // 订单必须有创建者
        require(order.maker != address(0), "OVa: miss maker");
        // 订单必须已开始且未过期

        if (!isSkipExpiry) { // 如果为true则跳过过期检查
            require(
                order.expiry == 0 || order.expiry > block.timestamp,
                "OVa: expired"
            );
        }
        // 订单盐值不能为0
        require(order.salt != 0, "OVa: zero salt");

        if (order.side == LibOrder.Side.List) {
            require(
                order.nft.collection != address(0),
                "OVa: unsupported nft asset"
            );
        } else if (order.side == LibOrder.Side.Bid) {
            require(Price.unwrap(order.price) > 0, "OVa: zero price");
        }
    }

    /**
     * @dev 获取订单的填充数量
     * @param orderKey 订单哈希
     * @return orderFilledAmount 订单已完成的填充数量（0表示未填充）
     */
    function _getFilledAmount(
        OrderKey orderKey
    ) internal view returns (uint256 orderFilledAmount) {
        // 获取已完成的填充数量
        orderFilledAmount = filledAmount[orderKey];
        // 已取消的订单不能被匹配
        require(orderFilledAmount != CANCELLED, "OVa: canceled");
    }

    /**
     * @dev 更新订单的填充数量
     * @param newAmount 订单的新填充数量
     * @param orderKey 订单哈希
     */
    function _updateFilledAmount(
        uint256 newAmount,
        OrderKey orderKey
    ) internal {
        require(newAmount != CANCELLED, "OVa: canceled");
        filledAmount[orderKey] = newAmount;
    }

    /**
     * @notice 取消订单
     * @dev 已取消的订单不能重新打开
     * @param orderKey  The hash of the order.
     */
    function _cancelOrder(OrderKey orderKey) internal {
        filledAmount[orderKey] = CANCELLED;
    }

    uint256[50] private __gap;
}
