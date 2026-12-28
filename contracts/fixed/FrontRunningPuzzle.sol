// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

contract FrontRunningPuzzle {
    struct Commitment {
        bytes32 hash;
        uint256 blockNumber;
    }

    bytes32 public immutable solutionHash;
    bool public claimed;
    mapping(address => Commitment) public commitments;

    event BountyFunded(address indexed funder, uint256 amount);
    event SolutionCommitted(address indexed committer, bytes32 commitHash, uint256 blockNumber);
    event BountyClaimed(address indexed winner, uint256 amount);

    constructor(bytes32 _solutionHash) payable {
        require(msg.value > 0, "Bounty must be > 0");
        require(_solutionHash != bytes32(0), "Invalid solution hash");
        solutionHash = _solutionHash;
        emit BountyFunded(msg.sender, msg.value);
    }

    function commit(bytes32 commitHash) external {
        require(!claimed, "Already claimed");
        require(commitHash != bytes32(0), "Invalid commitment");

        commitments[msg.sender] = Commitment({
            hash: commitHash,
            blockNumber: block.number
        });

        emit SolutionCommitted(msg.sender, commitHash, block.number);
    }

    function reveal(string calldata solution, bytes32 salt) external {
        require(!claimed, "Already claimed");

        Commitment memory userCommit = commitments[msg.sender];
        require(userCommit.hash != bytes32(0), "No commitment found");
        require(block.number > userCommit.blockNumber, "Wait at least one block to reveal");
        require(
            keccak256(abi.encodePacked(msg.sender, solution, salt)) == userCommit.hash,
            "Invalid commitment"
        );
        require(keccak256(abi.encodePacked(solution)) == solutionHash, "Incorrect solution");

        delete commitments[msg.sender];
        claimed = true;
        uint256 reward = address(this).balance;

        emit BountyClaimed(msg.sender, reward);

        (bool ok, ) = payable(msg.sender).call{value: reward}("");
        require(ok, "Transfer failed");
    }
}
