// SPDX-License-Identifier: MIT 

pragma solidity ^0.8.30;

import {Script} from "forge-std/Script.sol";
import {HelperConfig} from "./HelperConfig.s.sol";
import {Vesting} from "../src/Vesting.sol";

contract DeployVesting is Script {
	function run() external returns(Vesting, HelperConfig){
		HelperConfig helper = new HelperConfig();
		(
			address token,
			address treasury
		) = helper.activeNetworkConfig();
		
		vm.startBroadcast();
		Vesting vesting = new Vesting( 
			token,
			treasury);
		vm.stopBroadcast();
		
		return (vesting, helper);
	}
}