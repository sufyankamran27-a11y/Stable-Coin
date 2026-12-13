// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {CustomStableCoin} from "./CustomStableCoin.sol";

interface AggregatorV3Interface {
    function decimals() external view returns (uint8);
    function latestRoundData() external view returns (uint80,int256,uint256,uint256,uint80);
}

contract StableCoinEngine is ReentrancyGuard, Ownable {
    using SafeERC20 for IERC20;
    uint256 public constant MIN_COLLATERAL_RATIO = 150;
    uint256 public constant RATIO_PRECISION = 100;
    uint256 public constant USD_PRECISION = 1e18;

    error ZeroAddress(); error ZeroAmount(); error InvalidPriceFeed(); error PositionUndercollateralized(uint256 collateralValue,uint256 debt);
    error InsufficientDebt(); error InsufficientFee(uint256 required,uint256 provided); error EtherTransferFailed(); error InvalidFeedDecimals(uint8 decimals);

    CustomStableCoin public immutable stableCoin;
    AggregatorV3Interface public immutable priceFeed;
    address public treasury;
    mapping(address => uint256) public collateralOf;
    mapping(address => uint256) public debtOf;
    uint8 public immutable feedDecimals;

    event CollateralDeposited(address indexed user,uint256 amount);
    event CollateralWithdrawn(address indexed user,uint256 amount);
    event Minted(address indexed user,uint256 amount,uint256 feeWei);
    event Repaid(address indexed user,uint256 amount);
    event TreasuryUpdated(address indexed previousTreasury,address indexed newTreasury);

    constructor(address token,address feed,address treasuryAddress,address initialOwner) Ownable(initialOwner) {
        if(token==address(0)||feed==address(0)||treasuryAddress==address(0)||initialOwner==address(0)) revert ZeroAddress();
        stableCoin=CustomStableCoin(token); priceFeed=AggregatorV3Interface(feed); treasury=treasuryAddress;
        uint8 d=AggregatorV3Interface(feed).decimals(); if(d>18) revert InvalidFeedDecimals(d); feedDecimals=d;
    }

    function setTreasury(address next) external onlyOwner { if(next==address(0)) revert ZeroAddress(); emit TreasuryUpdated(treasury,next); treasury=next; }
    function depositCollateral() external payable nonReentrant { if(msg.value==0) revert ZeroAmount(); collateralOf[msg.sender]+=msg.value; emit CollateralDeposited(msg.sender,msg.value); }

    function mint(uint256 amount) external payable nonReentrant {
        if(amount==0) revert ZeroAmount();
        uint256 fee=feeInWei();
        if(msg.value<fee) revert InsufficientFee(fee,msg.value);
        uint256 newDebt=debtOf[msg.sender]+amount;
        _checkRatio(collateralOf[msg.sender],newDebt);
        debtOf[msg.sender]=newDebt;
        stableCoin.mint(msg.sender,amount);
        (bool sent,)=treasury.call{value:fee}(""); if(!sent) revert EtherTransferFailed();
        if(msg.value>fee) { (bool refunded,)=msg.sender.call{value:msg.value-fee}(""); if(!refunded) revert EtherTransferFailed(); }
        emit Minted(msg.sender,amount,fee);
    }

    function repay(uint256 amount) external nonReentrant {
        if(amount==0) revert ZeroAmount(); if(amount>debtOf[msg.sender]) revert InsufficientDebt();
        debtOf[msg.sender]-=amount;
        stableCoin.burn(msg.sender,amount);
        emit Repaid(msg.sender,amount);
    }

    function withdrawCollateral(uint256 amount) external nonReentrant {
        if(amount==0) revert ZeroAmount(); if(amount>collateralOf[msg.sender]) revert ZeroAmount();
        uint256 remaining=collateralOf[msg.sender]-amount;
        _checkRatio(remaining,debtOf[msg.sender]); collateralOf[msg.sender]=remaining;
        (bool sent,)=msg.sender.call{value:amount}(""); if(!sent) revert EtherTransferFailed();
        emit CollateralWithdrawn(msg.sender,amount);
    }

    function feeInWei() public view returns(uint256) { uint256 price=_ethPrice(); return (USD_PRECISION * (10**feedDecimals) + price - 1) / price; }
    function collateralValueUsd(address user) external view returns(uint256) { return _value(collateralOf[user]); }
    function maxMintable(address user) external view returns(uint256) { return _value(collateralOf[user])*RATIO_PRECISION/MIN_COLLATERAL_RATIO-debtOf[user]; }

    function _ethPrice() internal view returns(uint256) { (,int256 answer,,uint256 updatedAt,uint80 answeredInRound)=priceFeed.latestRoundData(); if(answer<=0||updatedAt==0||answeredInRound==0) revert InvalidPriceFeed(); return uint256(answer); }
    function _value(uint256 ethAmount) internal view returns(uint256) { return ethAmount*_ethPrice()/(10**feedDecimals); }
    function _checkRatio(uint256 ethAmount,uint256 debt) internal view { if(debt==0) return; uint256 value=_value(ethAmount); if(value*RATIO_PRECISION<debt*MIN_COLLATERAL_RATIO) revert PositionUndercollateralized(value,debt); }
}
