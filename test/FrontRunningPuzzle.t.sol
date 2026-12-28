// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {FrontRunningPuzzle} from "../contracts/vulnerable/FrontRunningPuzzle.sol";

contract FrontRunningPuzzleTest is Test {
    FrontRunningPuzzle internal puzzle;
    string internal constant SECRET = "open-sesame-123";

    receive() external payable {}

    function setUp() public {
        vm.deal(address(this), 10 ether);
        bytes32 hash = keccak256(abi.encodePacked(SECRET));
        puzzle = new FrontRunningPuzzle{value: 1 ether}(hash);
    }

    function testFrontRunStealsBounty() public {
        uint256 balanceBefore = address(this).balance;
        uint256 bounty = address(puzzle).balance;

        assertEq(bounty, 1 ether, "Puzzle should start with 1 ETH bounty");
        assertEq(puzzle.claimed(), false, "Puzzle should start unclaimed");

        // Attacker front-runs the pending claim and drains the reward
        puzzle.claim(SECRET);

        assertEq(puzzle.claimed(), true, "Puzzle should now be marked claimed");
        assertEq(address(puzzle).balance, 0, "Puzzle bounty should be drained");
        assertEq(
            address(this).balance,
            balanceBefore + bounty,
            "Attacker should receive the full bounty"
        );

        // Second claim attempt reverts because the puzzle is already claimed
        vm.expectRevert("Already claimed");
        puzzle.claim(SECRET);
    }
}
