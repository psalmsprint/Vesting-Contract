// SPDX-License-Identifier: MIT

pragma solidity ^0.8.30;

import {Script} from "forge-std/Script.sol";
import {ERC20Mock} from "@openzeppelin/contracts/mocks/token/ERC20Mock.sol";

contract HelperConfig is Script {
	
	struct NetworkConfig{
		address token;
		address treasury;
	}
	
	NetworkConfig public activeNetworkConfig;
	
	constructor() {
		if(block.chainid == 11155111){
			activeNetworkConfig = getSepoliaConfig();
		}
		else { 
			activeNetworkConfig = getOrCreateAnvilConfig(); 
		}
	}
	
	function getSepoliaConfig() public pure returns (NetworkConfig memory){
		NetworkConfig memory sepoliaConfig = NetworkConfig({
			token: 0xfFf9976782d46CC05630D1f6eBAb18b2324d6B14,
			treasury: 0xC7a2e256FF1b3a09eab71f0fD54c0326982De4e9
		});
		
		return sepoliaConfig;
	}
	
	function getOrCreateAnvilConfig() public returns(NetworkConfig memory){
		if(activeNetworkConfig.token != address(0)){
			return activeNetworkConfig;
		}
		
		vm.startBroadcast();
		ERC20Mock mock = new ERC20Mock();
		vm.stopBroadcast();
		
		NetworkConfig memory anvilConfig = NetworkConfig({
			token: address(mock),
			treasury: 0xC7a2e256FF1b3a09eab71f0fD54c0326982De4e9
		});
		
		return anvilConfig;
	}
}