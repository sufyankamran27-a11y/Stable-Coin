// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;
import {Test} from "forge-std/Test.sol";
import {CustomStableCoin} from "../src/CustomStableCoin.sol";
import {StableCoinEngine} from "../src/StableCoinEngine.sol";
contract MockFeed {
 uint8 public decimals=8; int256 public answer=2000e8; uint256 public updatedAt=1; uint80 public answeredInRound=1;
 function set(int256 a,uint256 u,uint80 r) external { answer=a; updatedAt=u; answeredInRound=r; }
 function latestRoundData() external view returns(uint80,int256,uint256,uint256,uint80){return(answeredInRound,answer,1,updatedAt,answeredInRound);}
}
contract StableCoinTest is Test {
 CustomStableCoin token; StableCoinEngine engine; MockFeed feed; address treasury=address(0xBEEF); address alice=address(0xA11CE); address bob=address(0xB0B);
 function setUp() public {feed=new MockFeed();token=new CustomStableCoin(address(this));engine=new StableCoinEngine(address(token),address(feed),treasury,address(this));token.setEngine(address(engine));vm.deal(alice,100 ether);}
 function testDepositCollateral() public {vm.prank(alice);engine.depositCollateral{value:2 ether}();assertEq(engine.collateralOf(alice),2 ether);}
 function testMintingAndFee() public {uint256 f=engine.feeInWei();vm.startPrank(alice);engine.depositCollateral{value:2 ether}();engine.mint{value:f}(1000e18);vm.stopPrank();assertEq(token.balanceOf(alice),1000e18);assertEq(engine.debtOf(alice),1000e18);assertEq(treasury.balance,f);}
 function testFeeCalculation() public {assertEq(engine.feeInWei(),0.0005 ether);}
 function testTreasuryReceivesFee() public {uint256 f=engine.feeInWei();vm.prank(alice);engine.depositCollateral{value:1 ether}();vm.prank(alice);engine.mint{value:f}(100e18);assertEq(treasury.balance,f);}
 function testRepayDebt() public {uint256 f=engine.feeInWei();vm.startPrank(alice);engine.depositCollateral{value:2 ether}();engine.mint{value:f}(1000e18);engine.repay(400e18);vm.stopPrank();assertEq(engine.debtOf(alice),600e18);assertEq(token.balanceOf(alice),600e18);}
 function testWithdrawCollateral() public {vm.prank(alice);engine.depositCollateral{value:2 ether}();uint256 b=alice.balance;vm.prank(alice);engine.withdrawCollateral(1 ether);assertEq(alice.balance,b+1 ether);}
 function testInsufficientCollateral() public {vm.prank(alice);engine.depositCollateral{value:1 ether}();uint256 f=engine.feeInWei();vm.expectRevert(abi.encodeWithSelector(StableCoinEngine.PositionUndercollateralized.selector,2000e18,1400e18));vm.prank(alice);engine.mint{value:f}(1400e18);}
 function testInsufficientFeePayment() public {vm.prank(alice);engine.depositCollateral{value:2 ether}();vm.expectRevert(abi.encodeWithSelector(StableCoinEngine.InsufficientFee.selector,0.0005 ether,1));vm.prank(alice);engine.mint{value:1}(100e18);}
 function testUnauthorizedMint() public {vm.expectRevert(abi.encodeWithSelector(CustomStableCoin.UnauthorizedEngine.selector,bob));vm.prank(bob);token.mint(bob,1);}
 function testInvalidPriceFeedResponse() public {feed.set(-1,1,1);vm.expectRevert(StableCoinEngine.InvalidPriceFeed.selector);engine.feeInWei();}
 function testWithdrawalCannotUndercollateralize() public {uint256 f=engine.feeInWei();vm.startPrank(alice);engine.depositCollateral{value:1 ether}();engine.mint{value:f}(500e18);vm.expectRevert(abi.encodeWithSelector(StableCoinEngine.PositionUndercollateralized.selector,200e18,500e18));engine.withdrawCollateral(0.9 ether);vm.stopPrank();}
 function testExtraFeeRefunded() public {vm.prank(alice);engine.depositCollateral{value:2 ether}();uint256 f=engine.feeInWei();uint256 b=alice.balance;vm.prank(alice);engine.mint{value:f+1 ether}(100e18);assertEq(alice.balance,b-f);}
}
