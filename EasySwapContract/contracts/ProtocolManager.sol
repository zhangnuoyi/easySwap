// SPDX-License-Identifier: MIT

pragma solidity ^0.8.19;

import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {OwnableUpgradeable} from "@openzeppelin/contracts-upgradeable/access/OwnableUpgradeable.sol";

import {LibPayInfo} from "./libraries/LibPayInfo.sol";

/**
 * @title ProtocolManager
 * @notice 协议费用管理器，处理平台费用设置
 */
abstract contract ProtocolManager is
    Initializable,
    OwnableUpgradeable
{
    // 协议费用份额
    uint128 public protocolShare;

    /**
     * @notice 协议费用更新事件
     * @param newProtocolShare 新的协议费用份额
     */
    event LogUpdatedProtocolShare(uint128 indexed newProtocolShare);

    /**
     * @dev 初始化函数
     * @param newProtocolShare 初始协议费用份额
     */
    function __ProtocolManager_init(
        uint128 newProtocolShare
    ) internal onlyInitializing {
        // __Ownable_init(_msgSender());
        __ProtocolManager_init_unchained(
            newProtocolShare
        );
    }

    /**
     * @dev 初始化函数（无链式调用）
     * @param newProtocolShare 初始协议费用份额
     */
    function __ProtocolManager_init_unchained(
        uint128 newProtocolShare
    ) internal onlyInitializing {
        _setProtocolShare(newProtocolShare);
    }

    /**
     * @dev 设置协议费用份额（仅所有者）
     * @param newProtocolShare 新的协议费用份额
     */
    function setProtocolShare(
        uint128 newProtocolShare
    ) external onlyOwner {
        _setProtocolShare(newProtocolShare);
    }

    /**
     * @dev 内部函数：设置协议费用份额
     * @param newProtocolShare 新的协议费用份额
     */
    function _setProtocolShare(uint128 newProtocolShare) internal {
        require(
            newProtocolShare <= LibPayInfo.MAX_PROTOCOL_SHARE,
            "PM: exceed max protocol share"
        );
        protocolShare = newProtocolShare;
        emit LogUpdatedProtocolShare(newProtocolShare);
    }

    // 用于存储合约升级所需的间隙
    uint256[50] private __gap;
}
