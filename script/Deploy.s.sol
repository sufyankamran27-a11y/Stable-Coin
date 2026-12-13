// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;
import {Script} from "forge-std/Script.sol";
import {CustomStableCoin} from "../src/CustomStableCoin.sol";
import {StableCoinEngine} from "../src/StableCoinEngine.sol";
contract Deploy is Script {
 function run() external returns (CustomStableCoin token, StableCoinEngine engine) {
  address treasury=vm.envAddress("TREASURY_ADDRESS"); address feed=vm.envAddress("CHAINLINK_ETH_USD_FEED"); uint256 key=vm.envUint("PRIVATE_KEY"); address owner=vm.addr(key);
  vm.startBroadcast(key); token=new CustomStableCoin(owner); engine=new StableCoinEngine(address(token),feed,treasury,owner); token.setEngine(address(engine)); vm.stopBroadcast();
 }
}
