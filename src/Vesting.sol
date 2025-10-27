// SPDX-License-Identifier: MIT

pragma solidity ^0.8.30;

import {ReentrancyGuard} from "./utils/ReentrancyGuard.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol"; 
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

		//_______________________
		// ERROR 
		//_______________________
		
	error Vesting__CliffCantBeMoreThanDuration();
	error Vesting__HasOnGoingSchedule();
	error Vesting__InvalidStartTime();
	error Vesting__TransferFailed();
	error Vesting__ZeroCantBeVested();
	error Vesting__VestingIsRevoked();
	error Vesting__NoVestingPeriod();
	error Vesting__NoVestingToRevoke();
	error Vesting__ReleaseFailed(
		address beneficiary,
		uint256 claimable,
		uint256 time
	);
	error Vesting__TreasuryTransferFailed();
	error Vesting__InvalidAddress();
	error Vesting__NoTokenToClaim();
	

/*
* @title Vesting Contract
* @author 0xNicos
* @notice this contract distribute token to a beneficiary over time 
* @dev owner set the how and when the token will be released 
*/

contract Vesting is ReentrancyGuard, Ownable {

	// struct 
	struct VestingSchedule {
		uint256 total;
		uint256 released;
		uint256 start;
		uint256 duration;
		uint256 cliff;
		bool revoked;
		bool isScheduled;
	}
	
	//_______________________
	// STATE VARIABLES
	//_______________________
	
	IERC20 private immutable i_token;
	// this is erc20 address note that usct does not return a bool when transfering
	
	address private immutable i_treasury;
	
	mapping(address => VestingSchedule) private s_vestingSchedule;
	// store each beneficiaries vestingSchedule.
	
		//_______________________
		// EVENTS
		//_______________________
		
	event VestingCreated(address indexed sender, address indexed beneficiary, uint256 amount, uint256 duration);
	event Transfer(address indexed beneficiary, uint256 amount);
	event Release(address indexed beneficiary, uint256 amount, uint256 time);
	event TreasuryTransfer(address indexed treasury, uint256 amount);
	
	// constructor
	
	constructor(address token, address treasury) Ownable(msg.sender) {
		
		require(token != address(0),"Invalid token address");
		// ensure a valid token is used to avidod and ensure beneficiary get a valid token.
		
		require(token.code.length > 0, "Invalid token address");
		// ensure token has a code. 
		
		require(treasury != address(0), "Invalid treasury address");
		// ensure a valid treasury address to aviod asset lost
		
		i_token = IERC20(token);
		i_treasury = treasury;
	}
	
		
		///@notice
		///@dev
		///param
	function createVestingSchedule (
		address beneficiary,
		uint256 amount,
		uint256 start,
		uint256 cliff,
		uint256 duration
	) external onlyOwner {
		
		if(beneficiary == address(0)){
			revert Vesting__InvalidAddress();
		}
		// ensure schedule can only be created for real users.
		
		VestingSchedule storage vestingSchedule = s_vestingSchedule[beneficiary];
		// get the vestingSchedule of a user.
		
		if(vestingSchedule.revoked == true){
			revert Vesting__VestingIsRevoked();
		}
		// ensure no vesting can be created for a users whom admin has revoked thier schedule
	
		if(vestingSchedule.isScheduled){
			revert Vesting__HasOnGoingSchedule();
		}
		// ensure all user get one single schulde, prevent against multiple schedule for a user.
		
		if (amount == 0){
			revert Vesting__ZeroCantBeVested();
		}
		// ensure vesting can oly be created with a valid amount, prevent unnecessary creation schedule.
		
		if(cliff > duration){
			revert Vesting__CliffCantBeMoreThanDuration();
		}
		// ensure admin only set a valid cliff not more than the durations.
		
		if(start < block.timestamp){
			revert Vesting__InvalidStartTime();
		}
		// ensure vesting can only be created with a valid time. 
		
		s_vestingSchedule[beneficiary] = VestingSchedule({
			total: amount,
			released: 0,
			start: start,
			duration: duration,
			cliff: start + cliff,
			revoked: false,
			isScheduled: true
		});
		// set the users vesting schedule 
		

		bool success = IERC20(i_token).transferFrom(msg.sender, address(this), amount);
		// transfer the token from the admin or owner to this contract 
			if(success){
				emit VestingCreated (msg.sender, beneficiary, amount, duration);
				// emit VestingCreated for onchain tracking.
			}
			else{
					revert Vesting__TransferFailed();
					// if not success revert the transaction and reset all state.
			}
	}
	
		
		///@notice
		///@dev
		///param
	function releasableAmount(address beneficiary) public view returns (uint256){
		uint256 currentTime = block.timestamp;
		// set the current time.
		
		VestingSchedule memory vestingSchedule = s_vestingSchedule[beneficiary];
		// get a copy of the user vesting schedule for temporary usage.
		
		if( vestingSchedule.start >= currentTime){
			return 0;
		}
		// vesting not yet started or just started return zero
		
		if(vestingSchedule.cliff > currentTime){
			return 0;
		}
		// cliff is not yet reached return zero
		
		if(vestingSchedule.start + vestingSchedule.duration <= currentTime){
			// ensure that the duration has ended.
		
			uint256 totalAmount = vestingSchedule.total - vestingSchedule.released;
			// calculate the remaing amount.
			
			return totalAmount;
			
		}
		
		
		uint256 elapsedTime = currentTime - vestingSchedule.start;
		// caculate the time so far. 
		uint256 vestedPortion = (vestingSchedule.total * elapsedTime) / vestingSchedule.duration;
		// caculate the amount of token allocated.
		uint256 expectedReleased = vestedPortion - vestingSchedule.released;
		// deduct the relased form the total
		
		return expectedReleased;
		// return the amount to be given
	}
	
		
		///@notice
		///@dev
		///param
	function release() external nonReentrant {
		
		VestingSchedule storage vestingSchedule = s_vestingSchedule[msg.sender];
		// get the user Vesting Schedule
		
		if (vestingSchedule.revoked == true){
			revert Vesting__VestingIsRevoked();
		}
		// ensure user schedule is not revoked by admin.
		
		if(!vestingSchedule.isScheduled){
			revert Vesting__NoVestingPeriod();
		}
		// ensure user has a schedule, prevent users with no schedule
		
		uint256 claimable = releasableAmount(msg.sender);
		// get the releasable amount of user.
		
		if(claimable == 0){
			revert Vesting__NoTokenToClaim();
		}
		// ensure user has a token to claim.
		
		 vestingSchedule.released += claimable;
		 // update the released in the struct adding the claimable to it.
		
		bool success = IERC20(i_token).transfer(msg.sender, claimable);
		// user claim the vested token 
			if(success){
				emit Transfer(msg.sender, claimable);
				// ensure an event Transfer is emitted upon success.
			}
			else {
					revert Vesting__TransferFailed();
					// upon failure reert with the error and reset all state
			}
	}
	
		
		///@notice
		///@dev
		///param
	function revoke(address beneficiary) public onlyOwner nonReentrant{
		
		VestingSchedule storage vestingSchedule = s_vestingSchedule[beneficiary];
		// get the vesting schedule of the user.
		
		if(vestingSchedule.revoked == true){
			revert Vesting__VestingIsRevoked();
		}
		// ensure admin as not revoke user vesting schedule.
		// prevent double revoking which will waste gas.
		
		if(vestingSchedule.isScheduled != true){
			revert Vesting__NoVestingToRevoke();
		}
		// ensure user has an active vesting schedule.
		
		uint256 vestedBalance = vestedAmount(beneficiary);
		// get the vested amount.
		
		uint256 claimable = vestedBalance - vestingSchedule.released;
		// calculate the amount availaible for claim.
		
		uint256 unVested = vestingSchedule.total - vestedBalance;
		// calculate the let over.
		
		vestingSchedule.released += claimable;
		// update the user struct adding claimable amoun to user relased
		
		vestingSchedule.isScheduled = false;
		// set the suer schedule to be false.
		
		vestingSchedule.revoked = true;
		// update the user schedule to be revoked.
		
		if(claimable > 0 ){
					
			bool beneficiarySuccess = IERC20(i_token).transfer(beneficiary, claimable);
			// admin release user claimable token
			if(beneficiarySuccess){
				emit Release(beneficiary, claimable, block.timestamp);
				// ensure it is successful and emit an event Release for onchain record.
			}
				else {
						revert Vesting__ReleaseFailed(
							beneficiary,
							claimable,
							block.timestamp
						);
						// if fails throw the error and reset all state
				}
		}
		
		if (unVested > 0){
				
			bool treasurySuccess = IERC20(i_token).transfer(i_treasury, unVested);
			// admin transfer the unVested token to the treasury.
			if(treasurySuccess){
				emit TreasuryTransfer(i_treasury, unVested);
				// ensure it emit TreasuryTransfer if success
			}
			else {
					revert Vesting__TreasuryTransferFailed();
					// enusure it throws the error if fails and reset all state.
			}
		
		}
		

	}
		
		
		///@notice
		///@dev
		///param
	function vestedAmount(address beneficiary) public view returns(uint256){
		VestingSchedule memory vestingSchedule = s_vestingSchedule[beneficiary];
		// get the copy of the user vesting schedule.
		
		uint256 currentTime = block.timestamp;
		// get the current time.
		
		if(vestingSchedule.start >= currentTime){
			return 0;
			// ensure the schedule is active, if not return no token to be vested 
		}
		
		
		if(vestingSchedule.cliff > currentTime){
			return 0;
			// enusre the cliff has been met if not return no token 
		}
		
		if(vestingSchedule.start + vestingSchedule.duration <= currentTime){
			return vestingSchedule.total;
			// enure the duration timestamp is meet, return the total vested amount. 
		}
		
		uint256 elapsedTime = currentTime - vestingSchedule.start;
		// calculate the time vested for.
		
		uint256 vested = (elapsedTime * vestingSchedule.total) / vestingSchedule.duration;
		// calculate the amount vested.
		
		return vested;
		// return the vested amount.
	} 
	
	
	//_______________________
	// Getters
	//_______________________
	
	
	function getCliff(address beneficiary) external view returns (uint256){
		return s_vestingSchedule[beneficiary].cliff;
	}
	
	function getTotalVested(address beneficiary) external view returns(uint256){
		return s_vestingSchedule[beneficiary].total;
	}
	
	function getStart(address beneficiary) external view returns(uint256){
		return s_vestingSchedule[beneficiary].start;
	}
	
	function getReleased(address beneficiary) external view returns(uint256){
		return s_vestingSchedule[beneficiary].released;
	}
	
	function getDuration(address beneficiary) external view returns(uint256){
		return s_vestingSchedule[beneficiary].duration;
	}
	
	function getRevoked(address beneficiary) external view returns(bool){
		return s_vestingSchedule[beneficiary].revoked;
	}
	
	function getSchedule(address beneficiary) external view returns(bool){
		return s_vestingSchedule[beneficiary].isScheduled;
	}
}