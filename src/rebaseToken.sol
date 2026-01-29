// SPDX-License-Identifier:MIT
pragma solidity ^0.8.24;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

contract rebaseToken is ERC20, Ownable, AccessControl {
    error RebaseToken__InterestRateCanOnlyDecrease(uint256 oldInterestRate, uint256 newInterestRate);
    event InterestRateSet(uint256 newInterestRate);

    uint256 private constant PRECISION_FACTOR = 1e18; // represent 100%
    uint256 private sInterestRate = 5e10; // means when 5e18/1e18
    bytes32 private constant MINT_ADMIN_ROLE = keccak256("MINT_ADMIN_ROLE");
    mapping(address => uint256) private sUserInterestRate; // track user interestRate
    mapping(address => uint256) private sUserLastUpdateTimestamp; // near to say user balance

    constructor() ERC20("Rebase", "RBS") Ownable(msg.sender) {}

    function grantMintAndBurnRole(address account) external onlyOwner {
        _grantRole(MINT_ADMIN_ROLE, account);
    }

    function setInterestRate(uint256 newInterestRate) external onlyOwner {
        // Interest in this contract will only decrease,this makes early adopters earn the most
        if (newInterestRate >= sInterestRate) {
            revert RebaseToken__InterestRateCanOnlyDecrease(sInterestRate, newInterestRate);
        }

        sInterestRate = newInterestRate;
        emit InterestRateSet(newInterestRate);
    }

    function mint(address _to, uint256 amount) external onlyRole(MINT_ADMIN_ROLE) {
        _mintAccruedInterest(_to);
        sUserInterestRate[_to] = sInterestRate;
        _mint(_to, amount);
    }

    function burn(address from, uint256 amount) external onlyRole(MINT_ADMIN_ROLE) {
        _mintAccruedInterest(from);
        _burn(from, amount);
    }

    function _mintAccruedInterest(address user) internal {
        uint256 previousBalance = super.balanceOf(user);
        uint256 currentBalance = balanceOf(user);
        uint256 balanceIncrease = currentBalance - previousBalance;

        sUserLastUpdateTimestamp[user] = block.timestamp;
        _mint(user, balanceIncrease);
    }

    function transfer(address recipient, uint256 amount) public override returns (bool) {
        _mintAccruedInterest(msg.sender);
        _mintAccruedInterest(recipient);

        if (amount == type(uint256).max) {
            amount = balanceOf(msg.sender);
        }
        if (balanceOf(recipient) == 0) {
            sUserInterestRate[recipient] = sUserInterestRate[msg.sender];
        }

        return super.transfer(recipient, amount);
    }

    function transferFrom(address from, address recipient, uint256 amount) public override returns (bool) {
        _mintAccruedInterest(from);
        _mintAccruedInterest(recipient);
        if (amount == type(uint256).max) {
            amount = balanceOf(from);
        }

        if (balanceOf(recipient) == 0) {
            sUserInterestRate[recipient] = sUserInterestRate[from];
        }

        return super.transferFrom(from, recipient, amount);
    }

    /////////////////////get and view functions  ///////////////////////////

    function balanceOf(address _user) public view override returns (uint256) {
        uint256 principalBalance = super.balanceOf(_user);

        uint256 growthFactor = _calculateUserAccumulatedInterestSinceLastUpdate(_user);

        return principalBalance * growthFactor / PRECISION_FACTOR;
    }
    /**
     * @notice get user balance with out additional interest
     */

    function principalBalanceOf(address user) external view returns (uint256) {
        return super.balanceOf(user);
    }

    function _calculateUserAccumulatedInterestSinceLastUpdate(address user)
        internal
        view
        returns (uint256 linearInterestFactor)
    {
        uint256 timeDifference = block.timestamp - sUserLastUpdateTimestamp[user];
        linearInterestFactor = (sUserInterestRate[user] * timeDifference) + PRECISION_FACTOR;
    }

    /**
     * @notice get the whole contract interest Rate
     */

    function getInterestRate() external view returns (uint256) {
        return sInterestRate;
    }

    // We'll provide a public view function to allow anyone to query a user's locked-in interest rate.
    function getUserInterestRate(address user) external view returns (uint256) {
        return sUserInterestRate[user];
    }
}

// thanks to caira
