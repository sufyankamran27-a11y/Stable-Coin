// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

contract CustomStableCoin is ERC20, Ownable {
    error UnauthorizedEngine(address caller);
    error ZeroAddress();

    address public engine;

    constructor(address initialOwner) ERC20("Custom Stable Coin", "CSC") Ownable(initialOwner) {
        if (initialOwner == address(0)) revert ZeroAddress();
    }

    function setEngine(address newEngine) external onlyOwner {
        if (newEngine == address(0)) revert ZeroAddress();
        engine = newEngine;
    }

    function mint(address to, uint256 amount) external {
        if (msg.sender != engine) revert UnauthorizedEngine(msg.sender);
        _mint(to, amount);
    }

    function burn(address from, uint256 amount) external {
        if (msg.sender != engine) revert UnauthorizedEngine(msg.sender);
        _burn(from, amount);
    }
}
