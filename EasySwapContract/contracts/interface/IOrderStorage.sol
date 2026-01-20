// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import {OrderKey, Price, LibOrder} from "../libraries/LibOrder.sol";

/**
 * @title 订单存储接口
 * @notice 提供订单数据的存储和查询功能
 */
interface IOrderStorage {
    // 只读函数
    
    /**
     * @notice 根据条件获取订单列表
     * @param collection NFT集合地址
     * @param tokenId NFT的tokenId
     * @param side 订单类型（买单/卖单）
     * @param saleKind 销售类型
     * @param count 返回订单数量
     * @param price 价格参数
     * @param firstOrderKey 起始订单ID
     * @return resultOrders 订单列表
     * @return nextOrderKey 下一个订单ID
     */
    function getOrders(
        address collection,
        uint256 tokenId,
        LibOrder.Side side,
        LibOrder.SaleKind saleKind,
        uint256 count,
        Price price,
        OrderKey firstOrderKey
    )
        external
        view
        returns (LibOrder.Order[] memory resultOrders, OrderKey nextOrderKey);

    /**
     * @notice 获取最佳订单（根据价格最优）
     * @param collection NFT集合地址
     * @param tokenId NFT的tokenId
     * @param listBid 订单类型（买单/卖单）
     * @param saleKind 销售类型
     * @return orderResult 最佳订单
     */
    function getBestOrder(
        address collection,
        uint256 tokenId,
        LibOrder.Side listBid,
        LibOrder.SaleKind saleKind
    ) external view returns (LibOrder.Order memory orderResult);
    
    // 写入函数（待实现）
}
