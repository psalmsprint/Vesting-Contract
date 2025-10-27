// SPDX-License-Identifier: MIT

pragma solidity ^0.8.30;

import {Test} from "forge-std/Test.sol";
import "../src/Vesting.sol";
import {DeployVesting} from "../script/DeployVesting.s.sol";
import {HelperConfig} from "../script/HelperConfig.s.sol";
import {ERC20Mock} from "@openzeppelin/contracts/mocks/token/ERC20Mock.sol";
import {BadDeployer} from "./mocks/BadDeployer.sol";
import {ReentrancyAttacker, MaliciousToken} from "./mocks/Attacker.sol";

contract VestingTest is Test {

	DeployVesting deployer;
	HelperConfig helper;
	Vesting vesting;
	// BadDeployer bad;
	
	address public token;
	address public treasury;
	address beneficiary = makeAddr("beneficiary");
	
	uint256 private constant DURATION = 356 days;
	uint256 private  CLIFF = 30 days;
	uint256 private constant AMOUNT = 10e18;
	uint256 private constant STARTING_BALANCE = 100000e18;
	
	uint256 private start = block.timestamp;
	
	event VestingCreated(address indexed sender, address indexed beneficiary, uint256 amount, uint256 duration);
	event Transfer(address indexed beneficiary, uint256 amount);
	event Release(address indexed beneficiary, uint256 amount, uint256 time);
	event TreasuryTransfer(address indexed treasury, uint256 amount);
	
	function setUp() external {
		deployer = new DeployVesting();
		
		(vesting, helper)= deployer.run();
		
		(
			token,
			treasury
		) = helper.activeNetworkConfig();
		
		ERC20Mock(token).mint(msg.sender, STARTING_BALANCE);
		
	}
	
	modifier createVesting() {
		vm.startPrank(msg.sender);
		ERC20Mock(token).approve(address(vesting), STARTING_BALANCE);
		vesting.createVestingSchedule(beneficiary, AMOUNT, start, CLIFF, DURATION);
		vm.stopPrank();
		_;
	}
	
	//________________________________
	//  Constructor
	//________________________________
	

	function testRevertWhenDeployeWithInvalidToken() public {
	
		BadDeployer bad = new BadDeployer();
		vm.expectRevert("Invalid token address");
		vesting = bad.run();
	}
	
	
	function testRevertWheneployeWithInvalidTresuryAddr() public {
		BadDeployer bad = new BadDeployer();
		vm.expectRevert("Invalid treasury address");
		vesting = bad.deploy();
	}
	
		
	function testRevetWhenPassAtokenWithoutCode() public {
		BadDeployer bad = new BadDeployer();
		vm.expectRevert("Invalid token address");
		vesting = bad.deployer();
	}
	
	
	function testConstructotAssigOwnerProperly() public view{
		assertEq(vesting.owner(), msg.sender);
	}
	
	//________________________________
	// Reentrancy
	//________________________________
	
	function test_FuzzRevertOnReentrancy(uint256 amount) public createVesting {
		vm.assume(amount > 1 && amount < 10);
	
		MaliciousToken malToken = new MaliciousToken(STARTING_BALANCE);
		
		Vesting malVesting = new Vesting(address(malToken), treasury);
		
		ReentrancyAttacker attacker = new ReentrancyAttacker(address(malVesting));
		
		malToken.mint(address(this), STARTING_BALANCE);
		
		vm.prank(address(this));
		malToken.approve(address(malVesting), STARTING_BALANCE);
		
		vm.prank(address(this));
		malVesting.createVestingSchedule(address(attacker), amount, start, CLIFF, DURATION);
		
		malToken.enableAttack(address(malVesting));
		
		vm.warp(block.timestamp + 200 days);
		
		vm.expectRevert(ReentrancyGuard.ReentranceDetected.selector);
		attacker.attack();
		
	}
	
	//________________________________
	// Create Vesting Schedule
	//________________________________
	
	function testRevetWhenBenficiaryIsAddrZero() public {
		vm.expectRevert(Vesting__InvalidAddress.selector);
		vm.prank(msg.sender);
		vesting.createVestingSchedule(address(0), AMOUNT, start, CLIFF, DURATION);
	}
	
	function testRevertWhenARandomUserCallCreateVesting() public {
		vm.prank(beneficiary);
		vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, beneficiary));
		vesting.createVestingSchedule(beneficiary, AMOUNT, start, CLIFF, DURATION);
	} 
	
	function testRevertIfVestingScheduleIsRevoked() public createVesting {
		vm.startPrank(msg.sender);
		vesting.revoke(beneficiary);
		
		vm.expectRevert(Vesting__VestingIsRevoked.selector);
		vesting.createVestingSchedule(beneficiary, AMOUNT, start, CLIFF, DURATION);
		vm.stopPrank();
		
	}
	
	function testRevertWhenHasOngoingSchedule() public createVesting {
		vm.expectRevert(Vesting__HasOnGoingSchedule.selector);
		vm.prank(msg.sender);
		vesting.createVestingSchedule(beneficiary, AMOUNT, start, CLIFF, DURATION);
	}
	
	function testRevertWhenVestingZeroAmount() public {
		address bob = makeAddr("bob");
		
		vm.expectRevert(Vesting__ZeroCantBeVested.selector);
		vm.prank(msg.sender);
		vesting.createVestingSchedule(bob, 0, start, CLIFF, DURATION);
	}
	
	function testRevertWhenCliffIsMoreThanDuration() public {
		vm.prank(msg.sender);
		vm.expectRevert(Vesting__CliffCantBeMoreThanDuration.selector);
		vesting.createVestingSchedule(beneficiary, AMOUNT, start, 400 days, DURATION);
	}
	
	function test_FuzzRevetWhenStartIsLessThanCurrentTime(uint256 time) public {
	
		vm.assume(time > 10 && time < 30);
		time = block.timestamp;
		
		vm.prank(msg.sender);
		vm.expectRevert(Vesting__InvalidStartTime.selector);
		vm.warp(block.timestamp + 1);
		vesting.createVestingSchedule(beneficiary, AMOUNT, time, CLIFF, DURATION);
	}
	
	function test_FuzzOwnerCreatedVestingScheduleAndEmitEvent(uint256 amount) public {
		
		vm.assume(amount > 0.02 ether && amount < 10 ether);
		
		vm.prank(msg.sender);
		ERC20Mock(token).approve(address(vesting), STARTING_BALANCE);
		
		vm.expectEmit(true, true, false, false);
		emit VestingCreated(msg.sender, beneficiary, amount, DURATION);
		
		vm.prank(msg.sender);
		vesting.createVestingSchedule(beneficiary, amount, start, CLIFF, DURATION);
	}
	
	function testCreateVestingSchedule() public createVesting {
		
		assertEq(vesting.getCliff(beneficiary), CLIFF + start);
		assertEq(vesting.getTotalVested(beneficiary), AMOUNT);
		assertEq(vesting.getStart(beneficiary), start);
		assertEq(vesting.getReleased(beneficiary), 0);
		assertEq(vesting.getDuration(beneficiary), DURATION);
		assert(vesting.getRevoked(beneficiary) == false);
		assert(vesting.getSchedule(beneficiary) == true);
	}
	
	//________________________________
	// Releasable Amount
	//________________________________
	
	function test_FuzzReleaseableAmountReturnZeroWhenVestingJustStartedOrNottarted(uint256 startTime) public {
		vm.assume(startTime > 0 && start < 50);
		
		startTime = block.timestamp;
	
		vm.startPrank(msg.sender);
		ERC20Mock(token).approve(address(vesting), STARTING_BALANCE);
		vesting.createVestingSchedule(beneficiary, AMOUNT, startTime, CLIFF, DURATION);
		vm.stopPrank();
		
		uint256 amount = vesting.releasableAmount(beneficiary);
		
		assertEq(amount, 0);
	} 
	
	function test_FuzzReleasAbleAmountReturnZeroWhenIsNotYetCliff(uint256 cliff) public {
		
		vm.assume(cliff > 5 days && cliff < 30 days);
		
		vm.startPrank(msg.sender);
		ERC20Mock(token).approve(address(vesting), STARTING_BALANCE);
		vesting.createVestingSchedule(beneficiary, AMOUNT, start, cliff, DURATION);
		vm.stopPrank();
		
		vm.warp(block.timestamp + 56789);
		
		uint256 expextedReturn = vesting.releasableAmount(beneficiary);
		
		assertEq(expextedReturn, 0);
	}
	
	function test_FuzzReleseableAmountReturnAmountWhenItsDuration(uint256 duration) public {
		vm.assume(duration > 30 days && duration < 365 days);
		
		vm.startPrank(msg.sender);
		ERC20Mock(token).approve(address(vesting), STARTING_BALANCE);
		vesting.createVestingSchedule(beneficiary, AMOUNT, start, CLIFF, duration);
		vm.stopPrank();
		
		vm.warp(block.timestamp + 366 days);
		
		uint256 expextedReturn = vesting.releasableAmount(beneficiary);
		
		assertEq(expextedReturn, AMOUNT);
	}
	
	function test_FuzzReleseableAmountReturnValueWhenCliffIsMeet(uint256 cliff) public {
		vm.assume(cliff > 10 days && cliff < 40 days);
		
		vm.startPrank(msg.sender);
		ERC20Mock(token).approve(address(vesting), STARTING_BALANCE);
		vesting.createVestingSchedule(beneficiary, AMOUNT, start, cliff, DURATION);
		vm.stopPrank();
		
		vm.warp(block.timestamp + 60 days);
		
		uint256 expectedRelease = vesting.releasableAmount(beneficiary);
		uint256 time = block.timestamp - start;
		uint256 vestedportion = (time * AMOUNT) / DURATION;
		
		assertEq(expectedRelease, vestedportion);
	}
	
	//________________________________
	// Release
	//________________________________
	
	function testRevertWhenOwnerTryToRelease() public {
		vm.prank(msg.sender);
		vm.expectRevert(Vesting__NoVestingPeriod.selector);
		vesting.release();
	}
	
	function testReleaseRevertWhenHasNoOngoingSchedule() public createVesting {
		address milly = makeAddr("milly");
		
		vm.prank(milly);
		vm.expectRevert(Vesting__NoVestingPeriod.selector);
		vesting.release();
	}
	
	function testRleaseRevetWhenScheduleIsRevoke() public createVesting {
		vm.prank(msg.sender);
		vesting.revoke(beneficiary);
		
		vm.prank(beneficiary);
		vm.expectRevert(Vesting__VestingIsRevoked.selector);
		vesting.release();
	}
	
	function testReleaseRevertWhenHasNoTokenToCliam() public createVesting {
		vm.prank(beneficiary);
		vm.expectRevert(Vesting__NoTokenToClaim.selector);
		vesting.release();
	}
	
	function testRelaesePassedUpdateBalanceAndEmitEvents() public createVesting {
		vm.warp(block.timestamp + 32 days);
		
		uint256 time = block.timestamp - start;
		uint256 claimable = (time * AMOUNT) / DURATION;
		
		vm.expectEmit(true, false, false, false);
		emit Transfer(beneficiary, claimable);
		
		vm.prank(beneficiary);
		vesting.release();
		
		assertEq(vesting.getReleased(beneficiary), claimable);
		
	}
	
	function test_FuzzRealsea(uint256 amount) public {
		address leao = makeAddr("leao");
		
		vm.assume(amount > 1e15 && amount < 2e18);
		
		vm.startPrank(msg.sender);
		ERC20Mock(token).approve(address(vesting), 20 ether);
		vesting.createVestingSchedule(leao, amount, start, CLIFF, DURATION);
		vm.stopPrank();
		
		vm.warp(block.timestamp + 40 days);
		
		uint256 time = block.timestamp - start;
		uint256 claimable = (time * amount) / DURATION;
		
		vm.prank(leao);
		vesting.release();
		
		assertEq(vesting.getReleased(leao), claimable);
		
	}
	
	
	//________________________________
	// Revoke
	//________________________________
	
	function testRevetWhenVestingHasBeenRevoked() public createVesting {
		vm.warp(block.timestamp + 10 days);
		
		vm.prank(msg.sender);
		vesting.revoke(beneficiary);
		
		vm.prank(msg.sender);
		vm.expectRevert(Vesting__VestingIsRevoked.selector);
		vesting.revoke(beneficiary);
	}
	
	function testRevokeRevertWhenHasNoSchedule() public createVesting{
		address mike = makeAddr("mike");
	
		vm.prank(msg.sender);
		vm.expectRevert(Vesting__NoVestingToRevoke.selector);
		vesting.revoke(mike);
	}
	
	function testRevertWhenARandomUserCalledRevoke() public createVesting {
		vm.prank(beneficiary);
		vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, beneficiary));
		vesting.revoke(beneficiary);
	}
	
	function testRevertWhenMultipleUnknownUserCalledRelease() public createVesting {
		uint256 indexOfAttacker = 20;
		
		for(uint256 i = 0; i < indexOfAttacker; i++){
			address attacker = makeAddr(string(abi.encodePacked("attacker", i)));
			
			vm.prank(attacker);
			vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, attacker));
			vesting.revoke(beneficiary);
		}
	}
	
	function testRevokePassTransferRewardToBeneficiariesAndEmitEvent() public createVesting{
		vm.warp(block.timestamp + 31535999);
		
		uint256 vestedBalance = vesting.vestedAmount(beneficiary);
		uint256 expectedRelease = vestedBalance - vesting.getReleased(beneficiary);
		
		vm.expectEmit(true, false, false, false);
		emit Release(beneficiary, expectedRelease, DURATION);
		
		vm.prank(msg.sender);
		vesting.revoke(beneficiary);
		
		assertEq(vesting.getReleased(beneficiary), expectedRelease);
		assert(vesting.getRevoked(beneficiary) == true);
	}
	
	function testRevokeWhenUserClaimGradually() public createVesting {
		vm.warp(block.timestamp + 33 days);
		
		vm.prank(beneficiary);
		vesting.release();
		
		vm.warp(block.timestamp + 330 days);
		
		vm.prank(msg.sender);
		vesting.revoke(beneficiary);
		
		assert(vesting.getSchedule(beneficiary) == false);
		assertEq(vesting.getReleased(beneficiary), AMOUNT);
		assert(vesting.getRevoked(beneficiary) == true);
	}
	
	function testRevokeTranseferUnvestedTokenToTresury() public createVesting {
		vm.warp(block.timestamp + 90 days);
		
		uint256 time = block.timestamp - start;
		uint256 expectedRelease = (time * AMOUNT) / DURATION;
		uint256 unVested = AMOUNT - expectedRelease;
		
		vm.expectEmit(true, false, false, false);
		emit TreasuryTransfer(treasury, unVested);
		
		vm.prank(msg.sender);
		vesting.revoke(beneficiary);
	}
	
	
	//________________________________
	// Vested AMOUNT
	//________________________________
	
	function testVestedAmountReturnWhenStartIsAtCurrentTime() public {
		
		vm.startPrank(msg.sender);
		ERC20Mock(token).approve(address(vesting), STARTING_BALANCE);
		vesting.createVestingSchedule(beneficiary, AMOUNT, start, CLIFF, DURATION);
		vm.stopPrank();
		
		uint256 expextedReturn = vesting.vestedAmount(beneficiary);
		
		assertEq(expextedReturn, 0);
		
	}
	
	function testVestedAmountReturnWhenCliffIsNotYetMet() public createVesting{
		uint256 expextedReturn = vesting.vestedAmount(beneficiary);
		
		assertEq(expextedReturn, 0);
	}
	
	function testVestedAmountReturnTotalWhenDurationIsMet() public createVesting {
	
		vm.warp(block.timestamp + 365 days);
		
		uint256 expextedReturn = vesting.vestedAmount(beneficiary);
		
		assertEq(expextedReturn, AMOUNT);
		
	}
	
	function testVestedAmountReturnVestedValue() public createVesting{
		vm.warp(block.timestamp + 100 days);
		
		uint256 time = block.timestamp - start;
		uint256 expectedReturn = (time * AMOUNT) / DURATION;
		
		uint256 vested = vesting.vestedAmount(beneficiary);
		
		assertEq(vested, expectedReturn);
		
	}
	
}




	// function testRevertWhenTransferFailed(address tokens) public {
		
	//	address users = makeAddr("users");
		
	//	Vesting vest = new Vesting(token, treasury);
	//	vm.startPrank(address(this));
	//	BadReciever(tokens).mint(address(this), STARTING_BALANCE);
	//	BadReciever(tokens).approve(address(vest), STARTING_BALANCE);
		
	//	vm.expectRevert(Vesting__TransferFailed.selector);
	//	vest.createVestingSchedule(users, AMOUNT, start, CLIFF, DURATION);
	//	vm.stopPrank();
		
	// }