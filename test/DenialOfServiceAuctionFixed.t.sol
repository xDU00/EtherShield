// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {DenialOfServiceAuction} from "../contracts/fixed/DenialOfServiceAuction.sol";

contract RevertingBidder {
    function placeBid(DenialOfServiceAuction auction) external payable {
        auction.bid{value: msg.value}();
    }
}

contract DenialOfServiceAuctionFixedTest is Test {
    DenialOfServiceAuction internal auction;
    RevertingBidder internal dosBidder;

    address internal legitBidder1 = address(0x1111);
    address internal legitBidder2 = address(0x2222);

    receive() external payable {}

    function setUp() public {
        vm.deal(legitBidder1, 5 ether);
        vm.deal(legitBidder2, 5 ether);
        vm.deal(address(this), 10 ether);

        auction = new DenialOfServiceAuction();
        dosBidder = new RevertingBidder();
    }

    function testPullPaymentPreventsDoSOnNewBids() public {
        vm.prank(legitBidder1);
        auction.bid{value: 1 ether}();

        dosBidder.placeBid{value: 2 ether}(auction);
        assertEq(auction.highestBidder(), address(dosBidder));
        assertEq(auction.highestBid(), 2 ether);
        assertEq(auction.pendingReturns(legitBidder1), 1 ether);

        vm.prank(legitBidder2);
        auction.bid{value: 3 ether}();
        assertEq(auction.highestBidder(), legitBidder2);
        assertEq(auction.highestBid(), 3 ether);
        assertEq(auction.pendingReturns(address(dosBidder)), 2 ether);

        uint256 beforeBal = legitBidder1.balance;
        vm.prank(legitBidder1);
        assertTrue(auction.withdraw());
        assertEq(legitBidder1.balance, beforeBal + 1 ether);
        assertEq(auction.pendingReturns(legitBidder1), 0);

        vm.prank(address(dosBidder));
        vm.expectRevert("Withdraw failed");
        auction.withdraw();
    }
}
