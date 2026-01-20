// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

library LibPayInfo {
    //总份额百分比，10,000 = 100%
    uint128 public constant TOTAL_SHARE = 10000;
    uint128 public constant MAX_PROTOCOL_SHARE = 1000;
    bytes32 public constant TYPE_HASH =
        keccak256("PayInfo(address receiver,uint96 share)");

    struct PayInfo {
        address payable receiver;
        // 资金份额。
        // 基点格式（1个基点=0.01%）。
        uint96 share;
    }

    function hash(PayInfo memory info) internal pure returns (bytes32) {
        return keccak256(abi.encode(TYPE_HASH, info.receiver, info.share));
    }
}
