// SPDX-License-Identifier: MIT

pragma solidity ^0.8.30;

abstract contract ReentrancyGuard {
	
	uint256 private constant ENTERED = 1;
	uint256 private constant NON_ENTERED = 2;
	
	uint256 public s_status = NON_ENTERED;
	
	error ReentranceDetected();
	
	modifier nonReentrant() {
		if (s_status == ENTERED){
			revert ReentranceDetected();
		}
		
		s_status = ENTERED;
		_;
		
		s_status = NON_ENTERED;
	}
}