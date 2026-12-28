// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {FrontRunningPuzzle} from "../contracts/fixed/FrontRunningPuzzle.sol";

contract FrontRunningPuzzleFixedTest is Test {
    FrontRunningPuzzle internal puzzle;
    string internal constant SECRET = "open-sesame-123";
    bytes32 internal constant SALT = bytes32(uint256(0x1234));

    address internal legitUser = address(0xA11CE);
    address internal frontRunner = address(0xB0B);

    receive() external payable {}

    function setUp() public {
        vm.deal(address(this), 10 ether);
        vm.deal(legitUser, 1 ether);
        vm.deal(frontRunner, 1 ether);

        bytes32 solutionHash = keccak256(abi.encodePacked(SECRET));
        puzzle = new FrontRunningPuzzle{value: 1 ether}(solutionHash);
    }

    function testCommitRevealBlocksFrontRunningAndPaysWinner() public {
        bytes32 legitCommit = keccak256(abi.encodePacked(legitUser, SECRET, SALT));

        vm.prank(legitUser);
        puzzle.commit(legitCommit);

        // Front-runner tries to reveal without committing -> reverts
        vm.prank(frontRunner);
        vm.expectRevert("No commitment found");
        puzzle.reveal(SECRET, SALT);

        // Same-block reveal is blocked
        vm.prank(legitUser);
        vm.expectRevert("Wait at least one block to reveal");
        puzzle.reveal(SECRET, SALT);

        // Advance one block and reveal legitimately
        vm.roll(block.number + 1);
        uint256 balanceBefore = legitUser.balance;

        vm.prank(legitUser);
        puzzle.reveal(SECRET, SALT);

        assertTrue(puzzle.claimed());
        assertEq(address(puzzle).balance, 0);
        assertEq(legitUser.balance, balanceBefore + 1 ether);
    }
}
