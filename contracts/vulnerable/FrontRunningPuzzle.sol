// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract FrontRunningPuzzle {
    bytes32 public immutable solutionHash;
    bool public claimed;

    event BountyFunded(address indexed funder, uint256 amount);
    event BountyClaimed(address indexed winner, uint256 amount);

    constructor(bytes32 _solutionHash) payable {
        require(msg.value > 0, "Bounty must be > 0");
        require(_solutionHash != bytes32(0), "Invalid solution hash");
        solutionHash = _solutionHash;
        emit BountyFunded(msg.sender, msg.value);
    }

    function claim(string calldata solution) external {
        require(!claimed, "Already claimed");
        require(keccak256(abi.encodePacked(solution)) == solutionHash, "Incorrect solution");

        claimed = true;
        uint256 reward = address(this).balance;

        (bool ok, ) = payable(msg.sender).call{value: reward}("");
        require(ok, "Transfer failed");

        emit BountyClaimed(msg.sender, reward);
    }
}
