// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "remix_tests.sol";
import "../contracts/vulnerable/FrontRunningPuzzle.sol";

contract FrontRunningPuzzleTest {
    FrontRunningPuzzle internal puzzle;
    string internal constant SECRET = "open-sesame-123";

    // Required to receive ETH forwarded from the puzzle contract
    receive() external payable {}

    /// #value: 1000000000000000000
    function beforeEach() public payable {
        bytes32 hash = keccak256(abi.encodePacked(SECRET));
        puzzle = new FrontRunningPuzzle{value: msg.value}(hash);
    }

    function testFrontRunStealsBounty() public {
        uint256 balanceBefore = address(this).balance;
        uint256 bounty = address(puzzle).balance;

        Assert.equal(bounty, 1 ether, "Puzzle should start with 1 ETH bounty");
        Assert.equal(puzzle.claimed(), false, "Puzzle should start unclaimed");

        // Attacker observes SECRET from the victim's pending claim tx and front-runs it
        puzzle.claim(SECRET);

        Assert.equal(puzzle.claimed(), true, "Puzzle should now be marked claimed");
        Assert.equal(address(puzzle).balance, 0, "Puzzle bounty should be drained");
        Assert.equal(
            address(this).balance,
            balanceBefore + bounty,
            "Attacker should receive the full bounty"
        );

        // Victim's original claim tx now runs second and reverts
        try puzzle.claim(SECRET) {
            Assert.ok(false, "Victim claim should have reverted due to front-running");
        } catch Error(string memory reason) {
            Assert.equal(reason, "Already claimed", "Expected Already claimed revert");
        }
    }
}
