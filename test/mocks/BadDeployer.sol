// SPDX-License-Identifier: MIT

pragma solidity ^0.8.30;

import {Vesting} from "../../src/Vesting.sol";
import {Script} from "forge-std/Script.sol";
import {ERC20Mock} from "@openzeppelin/contracts/mocks/token/ERC20Mock.sol";

contract BadDeployer is Script {
	
	function run() external returns (Vesting){
		address tresury = makeAddr("tresury");
	
		vm.startBroadcast();
			Vesting vesting = new Vesting(
				address(0),
				tresury
			);
		vm.stopBroadcast();
		
		return vesting;
	}
	
	function deploy() external returns(Vesting){
		ERC20Mock mock = new ERC20Mock();
		address token = address(mock);
		vm.startBroadcast();
		Vesting vesting = new Vesting(
			token,
			address(0)
		);
		vm.stopBroadcast();
		
		return vesting;
	}
	
	function deployer() external returns(Vesting){
		address token = makeAddr("token");
		address tresury = makeAddr("tresury");
		
		vm.startBroadcast();
		Vesting vesting = new Vesting(
			token,
			tresury
		);
		vm.stopBroadcast();
		
		return vesting;
	}
	
}