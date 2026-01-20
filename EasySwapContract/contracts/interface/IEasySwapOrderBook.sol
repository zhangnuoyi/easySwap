// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import {OrderKey, Price, LibOrder} from "../libraries/LibOrder.sol";

interface IEasySwapOrderBook {
    /**
     * @notice 创建多个订单并转移相关资产。
     * @dev 如果Side=List（挂单），您需要先授权EasySwapOrderBook合约（创建List订单会将NFT转移到订单池）。
     * @dev 如果Side=Bid（出价），您需要传递{value}参数：出价价格（同样，创建Bid订单会将ETH转移到订单池）。
     * @dev order.maker必须是msg.sender。
     * @dev order.price不能为0。
     * @dev order.expiry必须大于block.timestamp，或者为0。
     * @dev order.salt不能为0。
     * @param newOrders 多个订单结构数据。
     * @return newOrderKeys 按顺序返回订单的唯一ID，如果ID为空，则对应的订单未正确创建。
     */
    function makeOrders(
        LibOrder.Order[] calldata newOrders
    ) external payable returns (OrderKey[] memory newOrderKeys);

    /**
     * @notice 根据订单键取消多个订单。
     * @param orderKeys 要取消的订单键数组。
     * @return successes 指示每个取消操作成功与否的布尔值数组。
     */
    function cancelOrders(
        OrderKey[] calldata orderKeys
    ) external returns (bool[] memory successes);

    /**
     * @notice 根据订单键编辑多个订单。
     * @dev newOrder的saleKind、side、maker和nft必须与oldOrderKey对应的订单匹配，否则将被跳过；只能修改价格。
     * @dev newOrder的expiry和salt可以重新生成。
     * @param editDetails 旧订单键和新订单信息的编辑详情
     * @return newOrderKeys 按顺序返回订单的唯一ID，如果ID为空，则对应的订单未正确编辑。
     */
    function editOrders(
        LibOrder.EditDetail[] calldata editDetails
    ) external payable returns (OrderKey[] memory newOrderKeys);

    function matchOrder(
        LibOrder.Order calldata sellOrder,
        LibOrder.Order calldata buyOrder
    ) external payable;

    /**
     * @dev 原子性地匹配多个订单。
     * @dev 如果购买NFT，使用"有效的sellOrder订单"并构建一个匹配的buyOrder订单进行订单匹配：
     * @dev    buyOrder.side = Bid, buyOrder.saleKind = FixedPriceForItem, buyOrder.maker = msg.sender,
     * @dev    nft和price值与sellOrder相同，buyOrder.expiry > block.timestamp，buyOrder.salt != 0；
     * @dev 如果出售NFT，使用"有效的buyOrder订单"并构建一个匹配的sellOrder订单进行订单匹配：
     * @dev    sellOrder.side = List, sellOrder.saleKind = FixedPriceForItem, sellOrder.maker = msg.sender,
     * @dev    nft和price值与buyOrder相同，sellOrder.expiry > block.timestamp，sellOrder.salt != 0；
     * @param matchDetails 包含要匹配的卖单和买单详情的`MatchDetail`结构体数组。
     * @return successes 指示每个匹配操作成功与否的布尔值数组。
     */
    function matchOrders(
        LibOrder.MatchDetail[] calldata matchDetails
    ) external payable returns (bool[] memory successes);
}
