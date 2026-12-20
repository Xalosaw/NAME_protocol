// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

contract MockPriceFeed {
    uint8 public immutable decimals = 8;
    int256 public answer = 600_000_000; // $6.00 per BNB
    uint256 public updatedAt = block.timestamp;
    function setAnswer(int256 newAnswer) external { answer = newAnswer; }
    function setUpdatedAt(uint256 newUpdatedAt) external { updatedAt = newUpdatedAt; }
    function latestRoundData() external view returns (uint80, int256, uint256, uint256, uint80) {
        return (1, answer, updatedAt, updatedAt, 1);
    }
}
