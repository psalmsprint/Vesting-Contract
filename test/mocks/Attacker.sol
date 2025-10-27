// SPDX-License-Identifier: MIT
pragma solidity ^0.8.30;

import {Vesting} from "../../src/Vesting.sol";

contract ReentrancyAttacker {
    Vesting public vesting;
    uint256 public attackCount;
    
    constructor(address _vesting) {
        vesting = Vesting(_vesting);
    }
    
    function attack() external {
        vesting.release();
    }
    
    // This gets called when tokens are sent
    receive() external payable {
        if (attackCount < 3) {
            attackCount++;
            vesting.release(); // Try to re-enter
        }
    }
}


import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract MaliciousToken is IERC20 {
    
    mapping(address => uint256) private _balances;
    mapping(address => mapping(address => uint256)) private _allowances;
    uint256 private _totalSupply;
    
    address public attackTarget;
    bool public shouldAttack;
    
    constructor(uint256 initialSupply) {
        _totalSupply = initialSupply;
        _balances[msg.sender] = initialSupply;
    }
    
    function enableAttack(address target) external {
        shouldAttack = true;
        attackTarget = target;
    }
    
    function disableAttack() external {
        shouldAttack = false;
    }
    
    function totalSupply() external view override returns (uint256) {
        return _totalSupply;
    }
    
    function balanceOf(address account) external view override returns (uint256) {
        return _balances[account];
    }
    
    function transfer(address to, uint256 amount) external override returns (bool) {
        _transfer(msg.sender, to, amount);
        
        // Attack during transfer
        if (shouldAttack && msg.sender == attackTarget) {
            Vesting(attackTarget).release();
        }
		return true;
	}
    
    function allowance(address owner, address spender) external view override returns (uint256) {
        return _allowances[owner][spender];
    }
    
    function approve(address spender, uint256 amount) external override returns (bool) {
        _approve(msg.sender, spender, amount);
        return true;
    }
    
    function transferFrom(address from, address to, uint256 amount) external override returns (bool) {
        _spendAllowance(from, msg.sender, amount);
        _transfer(from, to, amount);
        
        // Attack during transferFrom too
        if (shouldAttack && msg.sender == attackTarget) {
            (bool success,) = attackTarget.call(abi.encodeWithSignature("release()"));
            success; // silence warning
        }
        
        return true;
    }
    
    function mint(address to, uint256 amount) external {
        _totalSupply += amount;
        _balances[to] += amount;
        emit Transfer(address(0), to, amount);
    }
    
    function _transfer(address from, address to, uint256 amount) internal {
        require(from != address(0), "Transfer from zero");
        require(to != address(0), "Transfer to zero");
        require(_balances[from] >= amount, "Insufficient balance");
        
        _balances[from] -= amount;
        _balances[to] += amount;
        
        emit Transfer(from, to, amount);
    }
    
    function _approve(address owner, address spender, uint256 amount) internal {
        require(owner != address(0), "Approve from zero");
        require(spender != address(0), "Approve to zero");
        
        _allowances[owner][spender] = amount;
        emit Approval(owner, spender, amount);
    }
    
    function _spendAllowance(address owner, address spender, uint256 amount) internal {
        uint256 currentAllowance = _allowances[owner][spender];
        if (currentAllowance != type(uint256).max) {
            require(currentAllowance >= amount, "Insufficient allowance");
            _approve(owner, spender, currentAllowance - amount);
        }
    }
}