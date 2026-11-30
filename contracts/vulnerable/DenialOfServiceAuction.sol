// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title DenialOfServiceAuction
/// @notice Vulnérable au Denial of Service : un remboursement synchrone bloqué
/// par un destinataire qui rejette l'ETH empêche la mise à jour du meilleur enchérisseur.
contract DenialOfServiceAuction {
    address public highestBidder;
    uint256 public highestBid;

    event NewHighestBid(address indexed bidder, uint256 amount);

    function bid() external payable {
        require(msg.value > highestBid, "Bid too low");

        if (highestBidder != address(0)) {
            (bool ok, ) = payable(highestBidder).call{value: highestBid}("");
            require(ok, "Refund failed");
        }

        highestBidder = msg.sender;
        highestBid = msg.value;
        emit NewHighestBid(msg.sender, msg.value);
    }
}