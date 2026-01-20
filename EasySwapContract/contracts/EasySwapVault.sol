// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";

import {LibTransferSafeUpgradeable, IERC721} from "./libraries/LibTransferSafeUpgradeable.sol";
import {LibOrder, OrderKey} from "./libraries/LibOrder.sol";

import {IEasySwapVault} from "./interface/IEasySwapVault.sol";

/**
 * @title EasySwapVault
 * @notice EasySwap的资产管理合约，用于安全存储ETH和NFT
 * @dev 实现了IEasySwapVault接口，仅允许EasySwapOrderBook合约调用
 */
contract EasySwapVault is IEasySwapVault, OwnableUpgradeable {
    using LibTransferSafeUpgradeable for address;
    using LibTransferSafeUpgradeable for IERC721;

    // OrderBook合约地址
    address public orderBook;
    // 存储每个订单的ETH余额
    mapping(OrderKey => uint256) public ETHBalance;
    // 存储每个订单的NFT余额
    mapping(OrderKey => uint256) public NFTBalance;

    /**
     * @dev 仅允许OrderBook合约调用的修饰器
     */
    modifier onlyEasySwapOrderBook() {
        require(msg.sender == orderBook, "HV: only EasySwap OrderBook");
        _;
    }

    /**
     * @dev 初始化函数
     */
    function initialize() public initializer {
        __Ownable_init(_msgSender());
    }

    /**
     * @dev 设置OrderBook合约地址
     * @param newOrderBook 新的OrderBook合约地址
     */
    function setOrderBook(address newOrderBook) public onlyOwner {
        require(newOrderBook != address(0), "HV: zero address");
        orderBook = newOrderBook;
    }

    /**
     * @dev 获取订单的余额信息
     * @param orderKey 订单的唯一ID
     * @return ETHAmount 订单中的ETH数量
     * @return tokenId 订单中的NFT的tokenId
     */
    function balanceOf(
        OrderKey orderKey
    ) external view returns (uint256 ETHAmount, uint256 tokenId) {
        ETHAmount = ETHBalance[orderKey];
        tokenId = NFTBalance[orderKey];
    }

    /**
     * @dev 为订单存入ETH
     * @param orderKey 订单的唯一ID
     * @param ETHAmount 要存入的ETH数量
     */
    function depositETH(
        OrderKey orderKey,
        uint256 ETHAmount
    ) external payable onlyEasySwapOrderBook {
        require(msg.value >= ETHAmount, "HV: not match ETHAmount");
        ETHBalance[orderKey] += msg.value;
    }

    /**
     * @dev 从订单中提取ETH
     * @param orderKey 订单的唯一ID
     * @param ETHAmount 要提取的ETH数量
     * @param to 接收ETH的地址
     */
    function withdrawETH(
        OrderKey orderKey,
        uint256 ETHAmount,
        address to
    ) external onlyEasySwapOrderBook {
        ETHBalance[orderKey] -= ETHAmount;
        to.safeTransferETH(ETHAmount);
    }

    /**
     * @dev 为订单存入NFT
     * @param orderKey 订单的唯一ID
     * @param from NFT的当前所有者
     * @param collection NFT集合地址
     * @param tokenId NFT的tokenId
     */
    function depositNFT(
        OrderKey orderKey,
        address from,
        address collection,
        uint256 tokenId
    ) external onlyEasySwapOrderBook {
        IERC721(collection).safeTransferNFT(from, address(this), tokenId);

        NFTBalance[orderKey] = tokenId;
    }

    /**
     * @dev 从订单中提取NFT
     * @param orderKey 订单的唯一ID
     * @param to 接收NFT的地址
     * @param collection NFT集合地址
     * @param tokenId NFT的tokenId
     */
    function withdrawNFT(
        OrderKey orderKey,
        address to,
        address collection,
        uint256 tokenId
    ) external onlyEasySwapOrderBook {
        require(NFTBalance[orderKey] == tokenId, "HV: not match tokenId");
        delete NFTBalance[orderKey];

        IERC721(collection).safeTransferNFT(address(this), to, tokenId);
    }

    /**
     * @dev 编辑订单的ETH金额
     * @param oldOrderKey 旧订单的唯一ID
     * @param newOrderKey 新订单的唯一ID
     * @param oldETHAmount 旧的ETH金额
     * @param newETHAmount 新的ETH金额
     * @param to 接收多余ETH的地址
     */
    function editETH(
        OrderKey oldOrderKey,
        OrderKey newOrderKey,
        uint256 oldETHAmount,
        uint256 newETHAmount,
        address to
    ) external payable onlyEasySwapOrderBook {
        ETHBalance[oldOrderKey] = 0;
        if (oldETHAmount > newETHAmount) {
            ETHBalance[newOrderKey] = newETHAmount;
            to.safeTransferETH(oldETHAmount - newETHAmount);
        } else if (oldETHAmount < newETHAmount) {
            require(
                msg.value >= newETHAmount - oldETHAmount,
                "HV: not match newETHAmount"
            );
            ETHBalance[newOrderKey] = msg.value + oldETHAmount;
        } else {
            ETHBalance[newOrderKey] = oldETHAmount;
        }
    }

    /**
     * @dev 编辑订单的NFT
     * @param oldOrderKey 旧订单的唯一ID
     * @param newOrderKey 新订单的唯一ID
     */
    function editNFT(
        OrderKey oldOrderKey,
        OrderKey newOrderKey
    ) external onlyEasySwapOrderBook {
        NFTBalance[newOrderKey] = NFTBalance[oldOrderKey];
        delete NFTBalance[oldOrderKey];
    }

    /**
     * @dev 转移ERC721 NFT
     * @param from NFT的当前所有者
     * @param to 接收NFT的地址
     * @param assets NFT信息
     */
    function transferERC721(
        address from,
        address to,
        LibOrder.Asset calldata assets
    ) external onlyEasySwapOrderBook {
        IERC721(assets.collection).safeTransferNFT(from, to, assets.tokenId);
    }

    /**
     * @dev 批量转移ERC721 NFT
     * @param to 接收NFT的地址
     * @param assets NFT信息数组
     */
    function batchTransferERC721(
        address to,
        LibOrder.NFTInfo[] calldata assets
    ) external {
        for (uint256 i = 0; i < assets.length; ++i) {
            IERC721(assets[i].collection).safeTransferNFT(
                _msgSender(),
                to,
                assets[i].tokenId
            );
        }
    }

    /**
     * @dev 实现ERC721接收接口
     */
    function onERC721Received(
        address,
        address,
        uint256,
        bytes memory
    ) public virtual returns (bytes4) {
        return this.onERC721Received.selector;
    }

    /**
     * @dev 接收ETH的回退函数
     */
    receive() external payable {}

    // 用于存储合约升级所需的间隙
    uint256[50] private __gap;
}
